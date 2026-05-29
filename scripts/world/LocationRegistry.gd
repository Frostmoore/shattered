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
# diverso. Non sono ancora "veri" template handcrafted .tscn ma sono ricchi
# abbastanza per testare il gameplay loop. Sostituire con file JSON via
# city_builder addon in fasi future.
func _generate_local_map_stub(map_id: String, site_id: String) -> MapData:
	var site: Site = WorldData.get_site_by_id(site_id) if WorldData.is_initialized else null
	var site_type: String = site.site_type if site != null else "wild"
	match site_type:
		"city":             return _gen_city_template(map_id, site_id, site)
		"settlement":       return _gen_settlement_template(map_id, site_id, site)
		"dungeon_entrance": return _gen_dungeon_entrance_template(map_id, site_id, site)
		_:                  return _gen_wild_template(map_id, site_id, site)


# ── Helper comuni ─────────────────────────────────────────────────────────────

const _STUB_TYPE: String = "local_map_stub"


func _site_overworld_target(site: Site) -> Vector2i:
	return site.position if site != null else Vector2i.ZERO


func _site_display_name(site: Site, site_id: String) -> String:
	return site.display_name if site != null else site_id


# Aggiunge 4 transizioni di uscita (nord/sud/est/ovest) verso l'overworld.
# pos_center_y e pos_center_x sono indipendenti per supportare mappe non quadrate.
func _add_4_exits(data: MapData, site: Site) -> void:
	var w: int = data.width
	var h: int = data.height
	var target: Vector2i = _site_overworld_target(site)
	var cx: int = int(w * 0.5)
	var cy: int = int(h * 0.5)
	data.add_transition(Vector2i(cx, 1),     "overworld", "overworld", target)
	data.add_transition(Vector2i(cx, h - 2), "overworld", "overworld", target)
	data.add_transition(Vector2i(1, cy),     "overworld", "overworld", target)
	data.add_transition(Vector2i(w - 2, cy), "overworld", "overworld", target)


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
	data.add_border_walls()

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

	# Vendor placeholder (1 fabbro + 1 generico)
	data.add_entity("npc", "%s_vendor_blacksmith" % site_id, Vector2i(18, 25), {
		"id":               "vendor_blacksmith",
		"name":             "Fabbro",
		"dialogue_id":      "village_npc_01",
		"primary_faction_id": faction_id,
	})
	data.add_entity("npc", "%s_vendor_general" % site_id, Vector2i(32, 25), {
		"id":               "vendor_general",
		"name":             "Mercante",
		"dialogue_id":      "village_npc_01",
		"primary_faction_id": faction_id,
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
	data.add_border_walls()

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

	# Vendor placeholder (1 generico)
	data.add_entity("npc", "%s_vendor" % site_id, Vector2i(12, 18), {
		"id":               "vendor_settlement",
		"name":             "Mercante locale",
		"dialogue_id":      "village_npc_01",
		"primary_faction_id": faction_id,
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
	data.add_border_walls()

	# Stair down centrale → dungeon procedurale floor 1.
	# Riusiamo il dungeon "dungeon_01" generato in WorldSaveManager.generate_new_world.
	# Sentinel target (-1, -1) → WorldManager userà MapData.player_start del floor 1
	# (settato a entrance_pos da FloorGenerator) invece di hardcoded (2, 2) che
	# spesso cade su un muro.
	data.add_transition(Vector2i(10, 10), "dungeon_01_floor_1", "dungeon", Vector2i(-1, -1))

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

func _gen_wild_template(map_id: String, site_id: String, site: Site) -> MapData:
	var data := MapData.new()
	data.id = map_id
	data.type = _STUB_TYPE
	data.width = 25
	data.height = 25
	data.player_start = Vector2i(12, 12)
	data.add_border_walls()

	# Qualche "albero" / ostacolo random per dare carattere
	for p_v in [Vector2i(6, 8), Vector2i(18, 8), Vector2i(6, 18), Vector2i(18, 18),
			Vector2i(12, 6), Vector2i(12, 18)]:
		data.walls.append(p_v as Vector2i)

	_add_4_exits(data, site)
	data.metadata = {
		"name":      _site_display_name(site, site_id),
		"site_id":   site_id,
		"site_type": "wild",
		"stub":      true,
	}
	return data


func _generate(type: String, params: Dictionary) -> MapData:
	match type:
		"overworld": return OverworldGenerator.generate(params)
		"village":   return VillageGenerator.generate(params)
		"city":      return CityGenerator.generate(params)
		"dungeon":   return DungeonGenerator.generate(params)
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
