extends Node

# id → {type, params}
var _definitions: Dictionary = {}
# id → MapData  (generated on first access or pre-baked, then cached)
var _cache: Dictionary = {}
# id → LocationState
var _states: Dictionary = {}
# id → MapData  (pre-baked floors from procedural generation)
var _prebuilt: Dictionary = {}


func clear() -> void:
	_definitions.clear()
	_cache.clear()
	_states.clear()
	_prebuilt.clear()


func register(id: String, type: String, params: Dictionary) -> void:
	_definitions[id] = {"type": type, "params": params.duplicate(true)}
	_cache.erase(id)


## Store a fully-generated MapData directly, bypassing generator.
## Used for procedurally generated dungeon floors whose layout must persist across sessions.
func register_prebuilt(id: String, data: MapData) -> void:
	_prebuilt[id] = data
	_cache[id] = data
	_definitions[id] = {"type": "prebuilt", "params": {}}


func get_or_generate(id: String) -> MapData:
	if _cache.has(id):
		return _cache[id] as MapData
	# [redesign-v2 Fase 9] IDs "loc_<site_id>" → generano local map stub on-demand
	# anche se mai registrate (i Site del WorldData non si auto-registrano).
	if id.begins_with("loc_") and not _definitions.has(id):
		var site_id: String = id.substr(4)
		var data: MapData = _generate_local_map_stub(id, site_id)
		_cache[id] = data
		# Auto-register cosi' save/load la trovano. Type custom per scene routing.
		_definitions[id] = {"type": "local_map_stub", "params": {"site_id": site_id}}
		return data
	# [redesign-v2 Fase 11] IDs "dungeon_<site_id>_floor_<n>" → genera tutto il
	# dungeon on demand al primo accesso del floor 1 (o qualsiasi piano). Tutti
	# i piani vengono prebuilt+registered. Lazy = no costo all'inizio della partita.
	if id.begins_with("dungeon_") and "_floor_" in id and not _definitions.has(id):
		var sep_idx: int = id.find("_floor_")
		var dungeon_prefix: String = id.substr(0, sep_idx)   # "dungeon_<site_id>"
		_generate_site_dungeon(dungeon_prefix)
		if _cache.has(id):
			return _cache[id] as MapData
		push_error("LocationRegistry: failed to lazy-generate " + id)
		return null
	if not _definitions.has(id):
		push_error("LocationRegistry: unknown location: " + id)
		return null
	var def: Dictionary = _definitions[id] as Dictionary
	var type: String = str(def["type"])
	if type == "prebuilt":
		# Should be in _cache already if register_prebuilt was called; fallback to _prebuilt
		if _prebuilt.has(id):
			_cache[id] = _prebuilt[id]
			return _prebuilt[id] as MapData
		push_error("LocationRegistry: prebuilt data missing for: " + id)
		return null
	if type == "local_map_stub":
		# Re-generate (cheap stub) ogni volta che il cache lo richiede.
		var site_id: String = str((def["params"] as Dictionary).get("site_id", id.substr(4)))
		var data: MapData = _generate_local_map_stub(id, site_id)
		_cache[id] = data
		return data
	var p: Dictionary = (def["params"] as Dictionary).duplicate(true)
	p["id"] = id
	var data2: MapData = _generate(type, p)
	_cache[id] = data2
	return data2


# [redesign-v2 Fase 10] Dispatcher per site_type: city / settlement /
# dungeon_entrance / wild_site. Ogni tipo ha un layout templated procedurale
# diverso.
# [redesign-v2 Fase 16i] Se il Site ha `local_map_template` corrispondente a
# un id in CustomTemplateRegistry, carica il template handcrafted (JSON dal
# CityBuilder) invece del fallback procedurale.
func _generate_local_map_stub(map_id: String, site_id: String) -> MapData:
	var site: Site = WorldData.get_site_by_id(site_id) if WorldData.is_initialized else null
	var site_type: String = site.site_type if site != null else "wild"

	# [16i] Manual template lookup
	if site != null and site.local_map_template != "":
		var template: Dictionary = CustomTemplateRegistry.get_template_by_id(site.local_map_template)
		if not template.is_empty():
			return _load_manual_template(map_id, site_id, site, template)

	match site_type:
		"city":             return _gen_city_template(map_id, site_id, site)
		"settlement":       return _gen_settlement_template(map_id, site_id, site)
		"dungeon_entrance": return _gen_dungeon_entrance_template(map_id, site_id, site)
		_:                  return _gen_wild_template(map_id, site_id, site)


# [redesign-v2 Fase 16i] Carica un template handcrafted dal JSON via CityGenerator,
# poi override id/type/metadata + transitions per integrarsi col flusso overworld.
# Le 4 uscite ai bordi NON vengono aggiunte: l'utente disegna a mano i muri lungo
# il bordo dove non vuole far uscire il player. L'exit avviene quando il player
# tenta di muoversi fuori bounds (vedi Player._try_move 16i).
func _load_manual_template(map_id: String, site_id: String, site: Site, template: Dictionary) -> MapData:
	const _CityGen = preload("res://scripts/world/generators/CityGenerator.gd")
	var data: MapData = _CityGen._from_json(template, 0)
	data.id = map_id
	data.type = _STUB_TYPE
	# Player start: se il template ha uno spawn_point lo usa già (in _from_json);
	# altrimenti default center.
	if data.player_start == Vector2i.ZERO:
		data.player_start = Vector2i(int(data.width * 0.5), int(data.height * 0.5))
	# Metadata: identifica come manuale (utile per debug/save) ma usa lo stesso
	# pattern dei stub procedurali per il resto.
	data.metadata["site_id"]       = site_id
	data.metadata["site_type"]     = site.site_type
	data.metadata["city_id"]       = map_id
	data.metadata["manual"]        = true
	data.metadata["template_id"]   = str(template.get("id", ""))
	if not data.metadata.has("signoria"):
		data.metadata["signoria"] = site.faction_id
	# Per il flag stub: false perché è handcrafted (non procedurale)
	data.metadata["stub"] = false
	return data


# ── Helper comuni ─────────────────────────────────────────────────────────────

const _STUB_TYPE: String = "local_map_stub"


func _site_overworld_target(site: Site) -> Vector2i:
	return site.position if site != null else Vector2i.ZERO


func _site_display_name(site: Site, site_id: String) -> String:
	return site.display_name if site != null else site_id


# [redesign-v2 Fase 16i] _add_4_exits no-op: il trigger verde non è più usato.
# L'exit avviene quando il player tenta di muoversi fuori dai bounds della
# local map (Player._exit_to_overworld). I muri del template a mano definiscono
# i lati dove non si può uscire.
func _add_4_exits(_data: MapData, _site: Site) -> void:
	pass


# ═══════════════════════════════════════════════════════════════════════════
# CITY template — 50x50, 4 buildings (case interne), 1 save point, 6 NPC,
# 2 vendor (placeholder), 4 uscite.
# ═══════════════════════════════════════════════════════════════════════════

func _gen_city_template(map_id: String, site_id: String, site: Site) -> MapData:
	var data := MapData.new()
	data.id = map_id
	data.type = _STUB_TYPE
	data.width = 50
	data.height = 50
	data.player_start = Vector2i(25, 25)
	# [16i] Border walls rimossi: bordo aperto → exit OOB. L'utente disegnerà
	# i muri sui lati chiusi nei template handcrafted del CityBuilder.
	pass

	# 4 "case" disposte attorno alla piazza centrale (8x6 ognuna)
	data.add_blocked_rect(Vector2i( 8,  8), Vector2i(8, 6))
	data.add_blocked_rect(Vector2i(34,  8), Vector2i(8, 6))
	data.add_blocked_rect(Vector2i( 8, 36), Vector2i(8, 6))
	data.add_blocked_rect(Vector2i(34, 36), Vector2i(8, 6))

	# Save point al centro (fontana / piazza)
	data.add_entity("save_point", "sp_" + site_id, Vector2i(25, 25), {"label": "Piazza"})

	# NPC sparsi (placeholder — dialogue_id ancora generico)
	var faction_id: String = site.faction_id if site != null else "cattedra_canone"
	var npc_positions: Array = [
		Vector2i(20, 20), Vector2i(30, 20),
		Vector2i(20, 30), Vector2i(30, 30),
		Vector2i(25, 18), Vector2i(25, 32),
	]
	for i in npc_positions.size():
		var pos: Vector2i = npc_positions[i]
		data.add_entity("npc", "%s_npc_%d" % [site_id, i], pos, {
			"id":               "city_npc_%d" % i,
			"name":             "Cittadino",
			"dialogue_id":      "village_npc_01",
			"primary_faction_id": faction_id,
		})

	# [redesign-v2 Fase 14] Delegato delle Camere: apre la bacheca commissioni
	data.add_entity("npc", "%s_questboard" % site_id, Vector2i(25, 15), {
		"id":                 "quest_board_npc",
		"name":               "Delegato delle Camere",
		"dialogue_id":        "village_npc_01",
		"primary_faction_id": "corporazione_camere",
		"quest_board":        true,
	})

	# [redesign-v2 Fase 13] Vendor crafter: Fabbro (armi) + Armaiolo (armature)
	data.add_entity("npc", "%s_blacksmith" % site_id, Vector2i(18, 25), {
		"id":                 "blacksmith",
		"name":               "Fabbro",
		"dialogue_id":        "village_npc_01",
		"primary_faction_id": faction_id,
		"crafter_type":       "blacksmith",
	})
	data.add_entity("npc", "%s_armorer" % site_id, Vector2i(32, 25), {
		"id":                 "armorer",
		"name":               "Armaiolo",
		"dialogue_id":        "village_npc_01",
		"primary_faction_id": faction_id,
		"crafter_type":       "armorer",
	})

	_add_4_exits(data, site)
	data.metadata = {
		"name":      _site_display_name(site, site_id),
		"site_id":   site_id,
		"site_type": "city",
		"signoria":  faction_id,
		"city_id":   map_id,
		"stub":      true,
	}
	return data


# ═══════════════════════════════════════════════════════════════════════════
# SETTLEMENT template — 30x30, 2 buildings, save point, 3 NPC, 1 vendor,
# 4 uscite. Più piccolo della city ma giocabile.
# ═══════════════════════════════════════════════════════════════════════════

func _gen_settlement_template(map_id: String, site_id: String, site: Site) -> MapData:
	var data := MapData.new()
	data.id = map_id
	data.type = _STUB_TYPE
	data.width = 30
	data.height = 30
	data.player_start = Vector2i(15, 15)
	# [16i] Border walls rimossi: bordo aperto → exit OOB. L'utente disegnerà
	# i muri sui lati chiusi nei template handcrafted del CityBuilder.
	pass

	# 2 case interne
	data.add_blocked_rect(Vector2i( 6,  6), Vector2i(6, 5))
	data.add_blocked_rect(Vector2i(18, 18), Vector2i(6, 5))

	# Save point centro
	data.add_entity("save_point", "sp_" + site_id, Vector2i(15, 15), {"label": "Fontana"})

	# NPCs
	var faction_id: String = site.faction_id if site != null else ""
	var npc_positions: Array = [
		Vector2i(10, 12), Vector2i(20, 12), Vector2i(15, 22),
	]
	for i in npc_positions.size():
		var pos: Vector2i = npc_positions[i]
		data.add_entity("npc", "%s_npc_%d" % [site_id, i], pos, {
			"id":               "settlement_npc_%d" % i,
			"name":             "Abitante",
			"dialogue_id":      "village_npc_01",
			"primary_faction_id": faction_id,
		})

	# [redesign-v2 Fase 13] Settlement ha solo 1 fabbro (no armaiolo separato)
	data.add_entity("npc", "%s_blacksmith" % site_id, Vector2i(12, 18), {
		"id":                 "blacksmith",
		"name":               "Fabbro del villaggio",
		"dialogue_id":        "village_npc_01",
		"primary_faction_id": faction_id,
		"crafter_type":       "blacksmith",
	})

	_add_4_exits(data, site)
	data.metadata = {
		"name":      _site_display_name(site, site_id),
		"site_id":   site_id,
		"site_type": "settlement",
		"signoria":  faction_id,
		"city_id":   map_id,
		"stub":      true,
	}
	return data


# ═══════════════════════════════════════════════════════════════════════════
# DUNGEON ENTRANCE template — 20x20, una "stair down" centrale che porta
# al dungeon procedurale esistente. 4 uscite verso overworld. No NPC.
# ═══════════════════════════════════════════════════════════════════════════

func _gen_dungeon_entrance_template(map_id: String, site_id: String, site: Site) -> MapData:
	var data := MapData.new()
	data.id = map_id
	data.type = _STUB_TYPE
	data.width = 20
	data.height = 20
	# Spawn DIVERSO dalla tile della scala così il player può camminarci sopra
	data.player_start = Vector2i(10, 5)
	# [16i] Border walls rimossi: bordo aperto → exit OOB. L'utente disegnerà
	# i muri sui lati chiusi nei template handcrafted del CityBuilder.
	pass

	# [redesign-v2 Fase 11] Stair down centrale → dungeon dedicato per questo site.
	# Lazy generation: la prima volta che il player ci entra, LocationRegistry
	# genera tutti i floor del dungeon. Sentinel target (-1, -1) = usa
	# MapData.player_start del floor 1 (entrance_pos).
	var dungeon_floor1_id: String = "dungeon_%s_floor_1" % site_id
	data.add_transition(Vector2i(10, 10), dungeon_floor1_id, "dungeon", Vector2i(-1, -1))

	# Uscite ai bordi (no center perché c'è la scala)
	_add_4_exits(data, site)
	data.metadata = {
		"name":      _site_display_name(site, site_id),
		"site_id":   site_id,
		"site_type": "dungeon_entrance",
		"stub":      true,
	}
	return data


# ═══════════════════════════════════════════════════════════════════════════
# WILD template — 25x25, area aperta con qualche ostacolo, 4 uscite.
# Niente NPC/save (è una zona selvatica). In futuro: spawn nemici loot.
# ═══════════════════════════════════════════════════════════════════════════

# [redesign-v2 Fase 12] Wild dispatcher per sub-type (site.local_map_template):
# - "bandit_camp"    → _gen_bandit_camp
# - "creature_lair"  → _gen_creature_lair
# - "surface_ruins"  → _gen_surface_ruins
# - "" o sconosciuto → fallback _gen_wild_generic (vecchio stub)
func _gen_wild_template(map_id: String, site_id: String, site: Site) -> MapData:
	var sub_type: String = site.local_map_template if site != null else ""
	match sub_type:
		"bandit_camp":   return _gen_bandit_camp(map_id, site_id, site)
		"creature_lair": return _gen_creature_lair(map_id, site_id, site)
		"surface_ruins": return _gen_surface_ruins(map_id, site_id, site)
	return _gen_wild_generic(map_id, site_id, site)


# Seed deterministico da site_id (riproducibile)
func _wild_seed(site_id: String) -> int:
	var world_seed: int = GameState.world_seed if GameState.world_seed > 0 else 0
	return world_seed ^ (site_id.hash() & 0x7FFFFFFF)


# Helper: piazza N enemy in posizioni random non sovrapposte
func _scatter_enemies(data: MapData, rng: RandomNumberGenerator,
		count: int, enemy_id: String, x_min: int, x_max: int,
		y_min: int, y_max: int, placed: Dictionary) -> void:
	var attempts: int = 0
	var i: int = 0
	while i < count and attempts < 100:
		attempts += 1
		var x: int = rng.randi_range(x_min, x_max)
		var y: int = rng.randi_range(y_min, y_max)
		var p := Vector2i(x, y)
		if placed.has(p):
			continue
		placed[p] = true
		var uid: String = "%s_e_%d" % [enemy_id, i]
		data.add_entity("enemy", uid, p, {
			"id":             enemy_id,
			"detection_range": 5,
		})
		i += 1


# ─── Bandit camp ────────────────────────────────────────────────────────────
# 30×30, alcune tende come muri, 4-6 bandit + 1-2 kobold/goblin, 4 uscite.
func _gen_bandit_camp(map_id: String, site_id: String, site: Site) -> MapData:
	var data := MapData.new()
	data.id = map_id
	data.type = _STUB_TYPE
	data.width = 30
	data.height = 30
	data.player_start = Vector2i(15, 25)   # spawn vicino al sud per non finire dentro al campo
	# [16i] Border walls rimossi: bordo aperto → exit OOB. L'utente disegnerà
	# i muri sui lati chiusi nei template handcrafted del CityBuilder.
	pass

	var rng := RandomNumberGenerator.new()
	rng.seed = _wild_seed(site_id)

	# "Tende": 3 piccoli rect 3x3 sparsi nel campo (zona nord)
	for tent_v in [Vector2i(8, 8), Vector2i(18, 8), Vector2i(13, 14)]:
		var t: Vector2i = tent_v as Vector2i
		data.add_blocked_rect(t, Vector2i(3, 3))

	# Bandits (4-6) e qualche kobold sussidiario (1-2)
	var placed: Dictionary = {}
	placed[data.player_start] = true
	var bandit_count: int = rng.randi_range(4, 6)
	var kobold_count: int = rng.randi_range(1, 2)
	_scatter_enemies(data, rng, bandit_count, "bandit", 5, 24, 4, 18, placed)
	_scatter_enemies(data, rng, kobold_count, "kobold", 5, 24, 4, 18, placed)

	# 1 chest con loot misero del campo
	for pos_v in [Vector2i(15, 10), Vector2i(8, 18)]:
		var p: Vector2i = pos_v as Vector2i
		if not placed.has(p):
			data.add_entity("chest", "%s_chest" % site_id, p, {})
			placed[p] = true
			break

	_add_4_exits(data, site)
	data.metadata = {
		"name":      _site_display_name(site, site_id),
		"site_id":   site_id,
		"site_type": "wild",
		"sub_type":  "bandit_camp",
		"stub":      true,
	}
	return data


# ─── Creature lair ──────────────────────────────────────────────────────────
# 30×30, layout aperto, 3-5 creature in base all'ecoregione del sito.
func _gen_creature_lair(map_id: String, site_id: String, site: Site) -> MapData:
	var data := MapData.new()
	data.id = map_id
	data.type = _STUB_TYPE
	data.width = 30
	data.height = 30
	data.player_start = Vector2i(15, 25)
	# [16i] Border walls rimossi: bordo aperto → exit OOB. L'utente disegnerà
	# i muri sui lati chiusi nei template handcrafted del CityBuilder.
	pass

	var rng := RandomNumberGenerator.new()
	rng.seed = _wild_seed(site_id)

	# Layout: alcuni "macigni" sparsi come ostacoli (1-tile walls random)
	for i in 10:
		var ox: int = rng.randi_range(5, 24)
		var oy: int = rng.randi_range(4, 18)
		var op := Vector2i(ox, oy)
		if op != data.player_start:
			data.walls.append(op)

	# Pool nemici per ecoregione (lookup da site.position su WorldData)
	var enemy_pool: Array = _lair_enemy_pool_for_site(site)
	var count: int = rng.randi_range(3, 5)
	var placed: Dictionary = {}
	placed[data.player_start] = true
	for i in count:
		var enemy_id: String = str(enemy_pool[rng.randi() % enemy_pool.size()])
		_scatter_enemies(data, rng, 1, enemy_id, 5, 24, 4, 18, placed)

	_add_4_exits(data, site)
	data.metadata = {
		"name":      _site_display_name(site, site_id),
		"site_id":   site_id,
		"site_type": "wild",
		"sub_type":  "creature_lair",
		"stub":      true,
	}
	return data


# Pool nemici per lair, in base all'ecoregione del sito sull'overworld.
func _lair_enemy_pool_for_site(site: Site) -> Array:
	if site == null or not WorldData.is_initialized:
		return ["spider", "rat"]
	var eco_idx: int = int(WorldData.ecoregion[site.position.y * _OvConsts_WORLD_SIZE() + site.position.x])
	var ECO_NAMES: Array = OverworldConstants.ECOREGION_NAMES
	var eco: String = str(ECO_NAMES[eco_idx])
	match eco:
		"mountain", "mountain_peak", "highlands":
			return ["bat", "spider", "giant_spider"]
		"forest", "dense_forest":
			return ["spider", "giant_spider", "bat"]
		"wetlands":
			return ["slime", "zombie", "rat"]
		"dry_hills":
			return ["spider", "skeleton", "rat"]
	return ["rat", "spider"]


func _OvConsts_WORLD_SIZE() -> int:
	return OverworldConstants.WORLD_SIZE_TILES


# [dungeon-redesign C.3] Ecoregione del sito (per scegliere il tema del dungeon).
func _site_ecoregion(site_id: String) -> String:
	if not WorldData.is_initialized:
		return ""
	var site: Site = WorldData.get_site_by_id(site_id)
	if site == null:
		return ""
	var idx: int = site.position.y * _OvConsts_WORLD_SIZE() + site.position.x
	if idx < 0 or idx >= WorldData.ecoregion.size():
		return ""
	var eco_enum: int = int(WorldData.ecoregion[idx])
	var names: Array = OverworldConstants.ECOREGION_NAMES
	if eco_enum >= 0 and eco_enum < names.size():
		return str(names[eco_enum])
	return ""


# ─── Surface ruins ──────────────────────────────────────────────────────────
# 25×25, alcune mura "rotte" + 3-4 chest, 1-2 nemici scheletro/zombie (rare).
func _gen_surface_ruins(map_id: String, site_id: String, site: Site) -> MapData:
	var data := MapData.new()
	data.id = map_id
	data.type = _STUB_TYPE
	data.width = 25
	data.height = 25
	data.player_start = Vector2i(12, 20)
	# [16i] Border walls rimossi: bordo aperto → exit OOB. L'utente disegnerà
	# i muri sui lati chiusi nei template handcrafted del CityBuilder.
	pass

	var rng := RandomNumberGenerator.new()
	rng.seed = _wild_seed(site_id)

	# Mura "rotte" — frammenti di mura sparsi (pattern di rovina)
	# Pseudo-rect con buchi
	for x in range(5, 12):
		if rng.randf() > 0.3:
			data.walls.append(Vector2i(x, 6))
	for x in range(13, 20):
		if rng.randf() > 0.3:
			data.walls.append(Vector2i(x, 6))
	for y in range(7, 14):
		if rng.randf() > 0.3:
			data.walls.append(Vector2i(5, y))
		if rng.randf() > 0.3:
			data.walls.append(Vector2i(19, y))

	# 3-4 chest (loot abbondante = compensa low combat)
	var placed: Dictionary = {}
	placed[data.player_start] = true
	var chest_positions: Array = [
		Vector2i( 8, 10), Vector2i(16, 10),
		Vector2i(12, 13), Vector2i( 8, 17), Vector2i(16, 17),
	]
	var chest_count: int = rng.randi_range(3, 4)
	for i in chest_count:
		var p: Vector2i = chest_positions[i] as Vector2i
		if not placed.has(p):
			data.add_entity("chest", "%s_chest_%d" % [site_id, i], p, {})
			placed[p] = true

	# 1-2 nemici "rovina" (skeleton/zombie)
	var undead_count: int = rng.randi_range(1, 2)
	var undead_pool: Array = ["skeleton", "zombie"]
	for i in undead_count:
		var pick: String = str(undead_pool[rng.randi() % undead_pool.size()])
		_scatter_enemies(data, rng, 1, pick, 5, 19, 7, 17, placed)

	_add_4_exits(data, site)
	data.metadata = {
		"name":      _site_display_name(site, site_id),
		"site_id":   site_id,
		"site_type": "wild",
		"sub_type":  "surface_ruins",
		"stub":      true,
	}
	return data


# ─── Wild generic fallback ──────────────────────────────────────────────────
func _gen_wild_generic(map_id: String, site_id: String, site: Site) -> MapData:
	var data := MapData.new()
	data.id = map_id
	data.type = _STUB_TYPE
	data.width = 25
	data.height = 25
	data.player_start = Vector2i(12, 12)
	# [16i] Border walls rimossi: bordo aperto → exit OOB. L'utente disegnerà
	# i muri sui lati chiusi nei template handcrafted del CityBuilder.
	pass

	# Qualche "albero" / ostacolo random per dare carattere
	for p_v in [Vector2i(6, 8), Vector2i(18, 8), Vector2i(6, 18), Vector2i(18, 18),
			Vector2i(12, 6), Vector2i(12, 18)]:
		data.walls.append(p_v as Vector2i)

	_add_4_exits(data, site)
	data.metadata = {
		"name":      _site_display_name(site, site_id),
		"site_id":   site_id,
		"site_type": "wild",
		"sub_type":  "generic",
		"stub":      true,
	}
	return data


# ═══════════════════════════════════════════════════════════════════════════
# [redesign-v2 Fase 11] Per-site dungeon generation (lazy)
# ═══════════════════════════════════════════════════════════════════════════
# Quando il player entra per la prima volta in un dungeon_<site_id>_floor_<n>,
# genera TUTTI i floor del dungeon (multi-piano via FloorGenerator esistente)
# con seed deterministico derivato da world_seed + site_id.
# Tutti i floor vengono register_prebuilt → cached + serializzati al save.
# Floor 1 stair UP target = "loc_<site_id>" (stub di origine, alla tile (10,10)
# che è la posizione della scala down dentro la stub di dungeon_entrance).

const _STUB_STAIR_DOWN_POS: Vector2i = Vector2i(10, 10)


func _generate_site_dungeon(dungeon_prefix: String) -> void:
	# dungeon_prefix = "dungeon_<site_id>"
	var site_id: String = dungeon_prefix.substr(8)   # rimuovo "dungeon_"
	var stub_id: String = "loc_" + site_id

	# Seed deterministico: world_seed XOR hash(site_id)
	var world_seed: int = GameState.world_seed
	var dungeon_seed: int = world_seed ^ (site_id.hash() & 0x7FFFFFFF)

	var player_level: int = GameState.level

	var meta_rng := RandomNumberGenerator.new()
	meta_rng.seed = dungeon_seed ^ 0x9E3779B9

	var floor_count: int = GameBalance.roll_floor_count(meta_rng, player_level)
	var enemy_balance: Dictionary = GameBalance.roll_enemy_balance(meta_rng, player_level)

	# Pressure budgets (stessa logica di WorldSaveManager)
	var danger_rating: int  = int(enemy_balance.get("danger_rating", 1))
	var budget_curve: String = str(enemy_balance.get("budget_curve", "rising"))
	var total: int      = GameBalance.total_pressure_budget(danger_rating, floor_count)
	var boss_res: int   = roundi(float(total) * GameBalance.BOSS_RESERVE_RATIO)
	var elite_res: int  = roundi(float(total) * GameBalance.ELITE_RESERVE_RATIO)
	var available: int  = total - boss_res - elite_res
	var budgets: Array[int] = GameBalance.floor_pressure_budgets(available, floor_count, budget_curve, meta_rng)
	enemy_balance["floor_budgets"]           = budgets
	enemy_balance["total_pressure_budget"]   = total
	enemy_balance["boss_pressure_reserved"]  = boss_res
	enemy_balance["elite_pressure_reserved"] = elite_res

	# [dungeon-redesign C.3] Tema del dungeon (per-dungeon) + bias nemici per tema.
	var eco_name: String = _site_ecoregion(site_id)
	var theme: String = DungeonTheme.resolve(meta_rng, eco_name, danger_rating)
	enemy_balance["theme"]             = theme
	enemy_balance["ecoregion"]         = eco_name
	enemy_balance["enemy_family_bias"] = DungeonTheme.family_bias(theme)

	# [E.4] Vault + chiave cross-floor (1 per dungeon, opzionale). Il vault sta su un
	# floor j≥2 (foglia off-path) e la chiave su un floor i<j → la chiave si trova
	# SEMPRE prima della porta (anti-softlock). Deterministico (meta_rng).
	if floor_count >= 2 and meta_rng.randf() < 0.6:
		var vault_floor: int = meta_rng.randi_range(2, floor_count)
		var key_floor: int   = meta_rng.randi_range(1, vault_floor - 1)
		enemy_balance["vault_floor"]     = vault_floor
		enemy_balance["vault_key_floor"] = key_floor
		enemy_balance["vault_key_id"]    = "chiave_vault"

	# Genera tutti i floor
	var floors: Array = []
	var floor_rng := RandomNumberGenerator.new()
	for i: int in floor_count:
		floor_rng.seed = dungeon_seed + i * GameBalance.FLOOR_SEED_STRIDE
		var result: Dictionary = FloorGenerator.generate(floor_rng, i + 1, floor_count, player_level, enemy_balance)
		(result["data"] as MapData).id = "%s_floor_%d" % [dungeon_prefix, i + 1]
		floors.append(result)

	# Link transitions tra i floor + UP/DOWN agli estremi
	for i: int in floor_count:
		var floor_data: MapData = floors[i]["data"] as MapData

		# transitions[0] = stair UP
		if i == 0:
			# Floor 1 UP → stub di origine alla tile (10, 10) (posizione della
			# scala down del dungeon_entrance). Il player può scendere di nuovo
			# o uscire dalla stub via altre transition cardinali.
			floor_data.transitions[0]["target_id"]       = stub_id
			floor_data.transitions[0]["target_type"]     = "local_map_stub"
			floor_data.transitions[0]["target_position"] = _STUB_STAIR_DOWN_POS
		else:
			var prev_id: String     = "%s_floor_%d" % [dungeon_prefix, i]
			var prev_exit: Vector2i = floors[i - 1]["exit_pos"] as Vector2i
			floor_data.transitions[0]["target_id"]       = prev_id
			floor_data.transitions[0]["target_type"]     = "dungeon"
			floor_data.transitions[0]["target_position"] = prev_exit

		# transitions[1] = stair DOWN
		if i == floor_count - 1:
			# Ultimo floor: DOWN ritorna anche al stub (no piani sotto).
			# Visivamente sembra una scala chiusa ma funzionale come exit.
			floor_data.transitions[1]["target_id"]       = stub_id
			floor_data.transitions[1]["target_type"]     = "local_map_stub"
			floor_data.transitions[1]["target_position"] = _STUB_STAIR_DOWN_POS
		else:
			var next_id: String          = "%s_floor_%d" % [dungeon_prefix, i + 2]
			var next_entrance: Vector2i  = floors[i + 1]["entrance_pos"] as Vector2i
			floor_data.transitions[1]["target_id"]       = next_id
			floor_data.transitions[1]["target_type"]     = "dungeon"
			floor_data.transitions[1]["target_position"] = next_entrance

	# Register tutti i floor come prebuilt
	for i: int in floor_count:
		var floor_id: String = "%s_floor_%d" % [dungeon_prefix, i + 1]
		register_prebuilt(floor_id, floors[i]["data"] as MapData)

	print("[LocationRegistry] generated dungeon %s with %d floors" % [dungeon_prefix, floor_count])


func _generate(type: String, params: Dictionary) -> MapData:
	match type:
		"overworld": return OverworldGenerator.generate(params)
		"village":   return VillageGenerator.generate(params)
		"city":      return CityGenerator.generate(params)
		"building":  return BuildingGenerator.generate(params)
		_:
			push_error("LocationRegistry: unknown type: " + type)
			return MapData.new()


func set_state(id: String, state: LocationState) -> void:
	_states[id] = state


func get_state(id: String) -> LocationState:
	return _states.get(id, null) as LocationState


func has_location(id: String) -> bool:
	if _definitions.has(id):
		return true
	# [redesign-v2 Fase 9] loc_<site_id> stubs auto-generabili on-demand se il
	# sito esiste in WorldData. Risponde true cosi' WorldManager.change_map
	# procede a chiamare get_or_generate().
	if id.begins_with("loc_") and WorldData.is_initialized:
		return WorldData.get_site_by_id(id.substr(4)) != null
	# [redesign-v2 Fase 11] dungeon_<site_id>_floor_<n> auto-generabili al
	# primo accesso (via _generate_site_dungeon). Risponde true cosi'
	# WorldManager.change_map procede.
	if id.begins_with("dungeon_") and "_floor_" in id and WorldData.is_initialized:
		var sep_idx: int = id.find("_floor_")
		var site_id: String = id.substr(8, sep_idx - 8)   # tra "dungeon_" e "_floor_"
		return WorldData.get_site_by_id(site_id) != null
	return false


# ── Serialization ─────────────────────────────────────────────────────────────

func serialize_definitions() -> Dictionary:
	var locs: Dictionary = {}
	for id: String in _definitions:
		var def: Dictionary = _definitions[id] as Dictionary
		if str(def["type"]) == "prebuilt" and _prebuilt.has(id):
			locs[id] = {
				"type":    "prebuilt",
				"params":  {},
				"mapdata": (_prebuilt[id] as MapData).serialize()
			}
		else:
			locs[id] = def.duplicate(true)
	return {"locations": locs}


func serialize_states() -> Dictionary:
	var states: Dictionary = {}
	for id: String in _states:
		states[id] = (_states[id] as LocationState).serialize()
	return states


func deserialize_definitions(data: Dictionary) -> void:
	_definitions.clear()
	_cache.clear()
	_prebuilt.clear()
	var raw_locs: Variant = data.get("locations", {})
	if not raw_locs is Dictionary:
		return
	for id: Variant in (raw_locs as Dictionary):
		var loc: Dictionary = (raw_locs as Dictionary)[id] as Dictionary
		var loc_type: String = str(loc.get("type", ""))
		if loc_type == "prebuilt":
			var raw_md: Variant = loc.get("mapdata", {})
			if raw_md is Dictionary:
				var md: MapData = MapData.from_dict(raw_md as Dictionary)
				register_prebuilt(str(id), md)
		else:
			register(
				str(id),
				loc_type,
				loc.get("params", {}) as Dictionary
			)


func deserialize_states(data: Dictionary) -> void:
	_states.clear()
	for id: Variant in data:
		var sd: Dictionary = (data as Dictionary)[id] as Dictionary
		_states[str(id)] = LocationState.deserialize(sd)


func clear_states() -> void:
	_states.clear()


## Remove dead non-boss enemy UIDs from all unloaded dungeon floors so they respawn on next visit.
## Called when the player uses a save point.
func respawn_non_boss_enemies_in_unloaded_floors(exclude_map_id: String) -> void:
	for raw_id: Variant in _states:
		var map_id: String = str(raw_id)
		if map_id == exclude_map_id:
			continue
		if not _prebuilt.has(map_id):
			continue
		var state: LocationState = _states[map_id] as LocationState
		if state == null or state.dead_entity_uids.is_empty():
			continue
		var map_data: MapData = _prebuilt[map_id] as MapData
		if map_data == null:
			continue
		# Index boss UIDs from the prebuilt entity definitions
		var boss_uids: Dictionary = {}
		for def: Dictionary in map_data.entity_defs:
			var uid: String = str(def.get("uid", ""))
			var params: Dictionary = def.get("params", {}) as Dictionary
			if bool(params.get("boss", false)):
				boss_uids[uid] = true
		# Retain only boss UIDs in the dead list; regular enemies will respawn
		var kept: Array[String] = []
		for uid: String in state.dead_entity_uids:
			if boss_uids.has(uid):
				kept.append(uid)
		state.dead_entity_uids = kept
		state.corpse_defs.clear()
