class_name OverworldMap
extends BaseMap
# [redesign-v2 Fase 8] Overworld v2: 300×300 tile da WorldData, FOW bitmask
# globale, FOV circolare semplice raggio 12.
# Override di populate/is_blocked_tile/is_tile_seen/is_tile_visible per
# leggere direttamente da WorldData invece che da MapData/_blocked_tiles
# (allocare 90k Dictionary entries sarebbe sprecone).

const _OvConsts = preload("res://scripts/world/OverworldConstants.gd")
const _SiteCls  = preload("res://scripts/world/Site.gd")

const FOV_RADIUS_OW: int = 18

# [redesign-v2 Fase 16h] Random encounter durante esplorazione overworld.
# 1.5% chance/step di triggerare un wild site (bandit/creature/ruins). Cooldown
# 12 step per evitare back-to-back. No trigger se il player è già su un site.
# [16j] Min 5 tile da qualsiasi site esistente (no encounter "incollati" a
# settlement/city/wild/dungeon).
const RANDOM_ENCOUNTER_CHANCE: float           = 0.015
const RANDOM_ENCOUNTER_COOLDOWN_STEPS: int     = 12
const RANDOM_ENCOUNTER_MIN_DIST_FROM_SITE: int = 5

var _encounter_cooldown: int = RANDOM_ENCOUNTER_COOLDOWN_STEPS


# ── Override: populate ────────────────────────────────────────────────────────

func populate(_data: MapData, _state: LocationState) -> void:
	map_id    = "overworld"
	map_type  = "overworld"
	map_width  = _OvConsts.WORLD_SIZE_TILES
	map_height = _OvConsts.WORLD_SIZE_TILES
	_map_data  = null   # nessun MapData reale per l'overworld

	# Skip allocazione _blocked_tiles (overrideremo is_blocked_tile).
	# Skip allocazione _visible_tiles/_seen_tiles per 90k cells
	# (overrideremo is_tile_seen/is_tile_visible).

	# [redesign-v2 Fase 8 hotfix2] Usa player_position esistente se valida (load di
	# save), altrimenti spawn iniziale alla cattedra (new game).
	var cur: Vector2i = GameState.player_position
	var needs_spawn: bool = not WorldData.is_initialized \
			or not WorldData.in_bounds(cur.x, cur.y) \
			or not WorldData.is_walkable(cur.x, cur.y)
	if needs_spawn:
		var spawn: Vector2i = _find_initial_spawn()
		if spawn != Vector2i(-1, -1):
			GameState.player_position = spawn

	# Reveal area iniziale (utile sia per new game sia per load — è idempotente)
	if WorldData.is_initialized:
		WorldData.reveal_around(GameState.player_position.x, GameState.player_position.y, FOV_RADIUS_OW)


func _find_initial_spawn() -> Vector2i:
	if not WorldData.is_initialized:
		return Vector2i(int(_OvConsts.WORLD_SIZE_TILES * 0.5), int(_OvConsts.WORLD_SIZE_TILES * 0.5))
	# Preferisci la cattedra (city con faction_id = cattedra_canone)
	for s in WorldData.sites:
		var site: Site = s as Site
		if site.site_type == _SiteCls.TYPE_CITY and site.faction_id == "cattedra_canone":
			return site.position
	# Fallback: prima city
	for s in WorldData.sites:
		var site: Site = s as Site
		if site.site_type == _SiteCls.TYPE_CITY:
			return site.position
	# Fallback finale: centro
	return Vector2i(int(_OvConsts.WORLD_SIZE_TILES * 0.5), int(_OvConsts.WORLD_SIZE_TILES * 0.5))


# ── Override: walkability + FOW ────────────────────────────────────────────────

func is_blocked_tile(pos: Vector2i) -> bool:
	return not WorldData.is_walkable(pos.x, pos.y)


# Override: BaseMap.is_walkable controlla _blocked_tiles (vuoto su overworld).
# Delega a WorldData.is_walkable per coerenza con is_blocked_tile.
func is_walkable(pos: Vector2i) -> bool:
	return WorldData.is_walkable(pos.x, pos.y)


func is_tile_seen(pos: Vector2i) -> int:
	return 1 if WorldData.is_tile_revealed(pos.x, pos.y) else 0


func is_tile_visible(pos: Vector2i) -> int:
	var p: Vector2i = GameState.player_position
	var dx: int = pos.x - p.x
	var dy: int = pos.y - p.y
	return 1 if dx * dx + dy * dy <= FOV_RADIUS_OW * FOV_RADIUS_OW else 0


# Override: niente transition al base level (le transition al sito vengono
# gestite dal site interaction in Fase 9). Per ora ritorna null.
func get_transition_at(_pos: Vector2i) -> Variant:
	return null


func has_save_point_at(_pos: Vector2i) -> bool:
	return false


# ── Player move hook ──────────────────────────────────────────────────────────

func _on_player_moved(pos: Vector2i) -> void:
	if not WorldData.is_initialized:
		return
	# Reveal area attorno
	WorldData.reveal_around(pos.x, pos.y, FOV_RADIUS_OW)
	# Update current_ecoregion + current_signoria_id
	if WorldData.in_bounds(pos.x, pos.y):
		var tile: Dictionary = WorldData.get_tile(pos.x, pos.y)
		var eco_idx: int = int(tile["ecoregion"])
		var new_eco: String = _OvConsts.ECOREGION_NAMES[eco_idx]
		if new_eco != GameState.current_ecoregion:
			var old_eco: String = GameState.current_ecoregion
			GameState.current_ecoregion = new_eco
			EventBus.ecoregion_changed.emit(old_eco, new_eco)

		var pid: int = int(tile["power_id"])
		var new_sig: String = _faction_for_pid(pid)
		if new_sig != GameState.current_signoria_id:
			var old_sig: String = GameState.current_signoria_id
			GameState.current_signoria_id = new_sig
			EventBus.signoria_changed.emit(old_sig, new_sig)

		# [redesign-v2 Fase 8 hotfix] Site discovery: scopre tutti i siti entro
		# FOV_RADIUS_OW dal player (non solo quello esatto sotto i piedi).
		# Così settlement/dungeon/wild diventano visibili man mano che esplori.
		var fov2: int = FOV_RADIUS_OW * FOV_RADIUS_OW
		for s_v in WorldData.sites:
			var s: Site = s_v as Site
			if s.discovered:
				continue
			var dx: int = s.position.x - pos.x
			var dy: int = s.position.y - pos.y
			if dx * dx + dy * dy <= fov2:
				s.discovered = true
				EventBus.location_revealed.emit(s.id)

	# [redesign-v2 Fase 16h] Random encounter check
	_check_random_encounter(pos)


# ── Random encounters (Fase 16h) ──────────────────────────────────────────────

func _check_random_encounter(pos: Vector2i) -> void:
	if _encounter_cooldown > 0:
		_encounter_cooldown -= 1
		return
	# No encounter se siamo già su un site (city/settlement/dungeon/wild).
	if WorldData.get_site_at(pos) != null:
		return
	# [16j] No encounter "incollati" a un site esistente.
	if _too_close_to_existing_site(pos, RANDOM_ENCOUNTER_MIN_DIST_FROM_SITE):
		return
	if randf() >= RANDOM_ENCOUNTER_CHANCE:
		return
	_encounter_cooldown = RANDOM_ENCOUNTER_COOLDOWN_STEPS
	# Deferred: change_map fa queue_free su questo nodo. Lascia che il
	# _try_move/turn flow del Player completi prima della transition.
	call_deferred("_trigger_random_encounter", pos)


func _too_close_to_existing_site(pos: Vector2i, min_dist: int) -> bool:
	var md2: int = min_dist * min_dist
	for s_v in WorldData.sites:
		var s: Site = s_v as Site
		var dx: int = pos.x - s.position.x
		var dy: int = pos.y - s.position.y
		if dx * dx + dy * dy < md2:
			return true
	return false


func _trigger_random_encounter(pos: Vector2i) -> void:
	if not WorldData.is_initialized or not WorldData.in_bounds(pos.x, pos.y):
		return
	var i: int = WorldData.idx(pos.x, pos.y)
	var eco_name: String = _OvConsts.ECOREGION_NAMES[int(WorldData.ecoregion[i])]
	var sub_type: String = _pick_encounter_subtype(eco_name)
	var pid: int = int(WorldData.power_id[i])
	var s := Site.new()
	s.id = "encounter_%d_%d" % [pos.x, pos.y]
	s.position = pos
	s.site_type = Site.TYPE_WILD
	s.local_map_template = sub_type
	s.faction_id = _faction_for_pid(pid)
	s.display_name = _encounter_display_name(sub_type)
	s.discovered = true
	WorldData.add_site(s)
	EventBus.location_revealed.emit(s.id)
	WorldManager.change_map(s.get_local_map_id(), Vector2i(-1, -1))


# Weighted picker a 3 vie: tutti i sub_type spawnano ovunque, solo con pesi
# diversi per ecoregion. Evita il "monopolio" di un sub_type in una zona.
# Stessa logica di WorldGenerator._pick_wild_subtype (vedi commento lì).
func _pick_encounter_subtype(eco_name: String) -> String:
	var weights: Dictionary
	match eco_name:
		"plains", "coast", "riverland":
			weights = {"bandit_camp": 50, "creature_lair": 25, "surface_ruins": 25}
		"hills", "dry_hills":
			weights = {"bandit_camp": 45, "creature_lair": 30, "surface_ruins": 25}
		"forest":
			weights = {"bandit_camp": 30, "creature_lair": 45, "surface_ruins": 25}
		"dense_forest", "highlands":
			weights = {"bandit_camp": 20, "creature_lair": 55, "surface_ruins": 25}
		"wetlands", "mountain", "mountain_peak":
			weights = {"bandit_camp": 15, "creature_lair": 60, "surface_ruins": 25}
		_:
			weights = {"bandit_camp": 33, "creature_lair": 33, "surface_ruins": 34}
	var r: int = randi() % 100
	var acc: int = 0
	for key: String in ["bandit_camp", "creature_lair", "surface_ruins"]:
		acc += int(weights[key])
		if r < acc:
			return key
	return "creature_lair"


func _encounter_display_name(sub_type: String) -> String:
	match sub_type:
		"bandit_camp":   return "Accampamento Fuorilegge"
		"creature_lair": return "Tana di Bestie"
		"surface_ruins": return "Rovine"
	return "Sito Selvaggio"


func _faction_for_pid(pid: int) -> String:
	if pid <= 0:
		return ""
	var s: Site = WorldData.get_site_by_id("city_%d" % pid)
	return s.faction_id if s != null else ""


# Override: niente FOV array-based (usiamo WorldData), niente light sources.
func _on_day_slot_changed(slot: String) -> void:
	_lights_active = false
	_unused(slot)


func _unused(_v: Variant) -> void:
	pass


# Override: _compute_fov non fa nulla su overworld (no _visible_tiles allocato).
func _compute_fov(_origin: Vector2i, _radius: int) -> void:
	pass


func _get_player_fov_radius() -> int:
	return FOV_RADIUS_OW


# [redesign-v2 Fase 8 hotfix] Sync visuale del Player + camera dopo fast travel.
func sync_player_to_position(pos: Vector2i) -> void:
	if _player == null or not is_instance_valid(_player):
		return
	_player.grid_position = pos
	if _player.has_method("snap_to_grid"):
		_player.snap_to_grid()

