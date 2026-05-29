class_name OverworldMap
extends BaseMap
# [redesign-v2 Fase 8] Overworld v2: 300×300 tile da WorldData, FOW bitmask
# globale, FOV circolare semplice raggio 12.
# Override di populate/is_blocked_tile/is_tile_seen/is_tile_visible per
# leggere direttamente da WorldData invece che da MapData/_blocked_tiles
# (allocare 90k Dictionary entries sarebbe sprecone).

const _OvConsts = preload("res://scripts/world/OverworldConstants.gd")
const _SiteCls  = preload("res://scripts/world/Site.gd")

const FOV_RADIUS_OW: int = 12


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

