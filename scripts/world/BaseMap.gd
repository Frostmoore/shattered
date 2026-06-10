extends Node2D
class_name BaseMap

var map_id: String = ""
var map_type: String = ""
var map_width: int = 0
var map_height: int = 0
# Dictionary (Vector2i → true) for O(1) walkability lookup
var _blocked_tiles: Dictionary = {}
var _transitions: Array[Dictionary] = []
var _entities: Array = []
var _entity_uids: Dictionary = {}        # entity node → spawn uid string
# [E.1] uid → { key: value } stato per-uid caricato dal LocationState, applicato in
# `_add_entity` su nodi con `apply_state()` (es. segrete scoperte, vault sbloccati).
var _loaded_entity_states: Dictionary = {}
# [E.3] porte segrete sulla mappa, per la scoperta passiva per prossimità.
var _secret_doors: Array = []
var _save_point_positions: Array[Vector2i] = []
var _map_data: MapData = null            # kept for enemy respawn
# [perf] pos → Door per _is_opaque O(1) nel LOS (evita get_entity_at O(entità) per passo).
var _door_at: Dictionary = {}
var _player: Player = null
var _corpses: Array[Dictionary] = []     # {pos: Vector2i, color: Color}
var _corpse_loot: Dictionary = {}        # Vector2i → Array of drop Dictionaries

# ── Light sources ─────────────────────────────────────────────────────────────
var _light_sources: Array[Dictionary] = []  # [{pos: Vector2i, radius: int}]
var _lights_active: bool = false             # true during sera/notte

# ── Fog of War ────────────────────────────────────────────────────────────────
# _visible_tiles: transient per-frame visibility (0 = not in FOV, 1 = in FOV)
# _seen_tiles:    persistent memory (0 = never seen, 1 = seen before)
# Both are flat arrays: index = y * map_width + x
var _visible_tiles: PackedByteArray = PackedByteArray()
var _seen_tiles: PackedByteArray = PackedByteArray()


func _ready() -> void:
	_add_renderer()
	_spawn_player()
	_setup_turn_manager()
	EventBus.player_moved.connect(_on_player_moved)
	EventBus.day_slot_changed.connect(_on_day_slot_changed)
	_on_day_slot_changed(TimeManager.get_slot())
	_on_player_moved(GameState.player_position)


# Called by WorldManager BEFORE add_child so _ready() sees populated data.
func populate(data: MapData, state: LocationState) -> void:
	map_id    = data.id
	map_type  = data.type
	map_width  = data.width
	map_height = data.height
	_map_data  = data

	_blocked_tiles = {}
	_door_at = {}
	for wall: Vector2i in data.walls:
		_blocked_tiles[wall] = true

	_transitions = []
	for t: Dictionary in data.transitions:
		_transitions.append(t.duplicate(true))

	# Init fog arrays
	var tile_count: int = map_width * map_height
	_visible_tiles.resize(tile_count)
	_visible_tiles.fill(0)
	_seen_tiles.resize(tile_count)
	_seen_tiles.fill(0)

	var dead_uids: Array[String] = []
	var open_door_uids: Array[String] = []
	var saved_positions: Dictionary = {}

	if state != null:
		dead_uids       = state.dead_entity_uids
		open_door_uids  = state.open_entity_uids
		saved_positions = state.entity_positions
		_loaded_entity_states = state.entity_states   # [E.1] stato per-uid → apply_state in _add_entity
		# Restore fog of war
		if state.fog_of_war.size() == tile_count:
			_seen_tiles = state.fog_of_war.duplicate()
		# Restore corpses
		for cdef: Variant in state.corpse_defs:
			var d: Dictionary = cdef as Dictionary
			var raw_col: Variant = d.get("color", [])
			var col: Color = Color(0.35, 0.10, 0.06, 1.0)
			if raw_col is Array and (raw_col as Array).size() >= 4:
				var ca: Array = raw_col as Array
				col = Color(float(ca[0]), float(ca[1]), float(ca[2]), float(ca[3]))
			_corpses.append({"pos": Vector2i(int(d.get("x", 0)), int(d.get("y", 0))), "color": col})

	for def: Dictionary in data.entity_defs:
		var uid: String = def.get("uid", "")
		var kind: String = def.get("kind", "")
		if kind == "save_point":
			var raw: Dictionary = def.get("pos", {"x": 0, "y": 0}) as Dictionary
			_save_point_positions.append(Vector2i(int(raw.get("x", 0)), int(raw.get("y", 0))))
			continue
		if dead_uids.has(uid):
			continue
		var spawn_pos: Variant = saved_positions.get(uid, null)
		if spawn_pos is Dictionary:
			var sp: Dictionary = spawn_pos as Dictionary
			var overridden: Dictionary = def.duplicate(true)
			overridden["pos"] = {"x": int(sp.get("x", 0)), "y": int(sp.get("y", 0))}
			_spawn_entity(overridden, uid, open_door_uids)
		else:
			_spawn_entity(def, uid, open_door_uids)

	# FOV bypass: if this dungeon floor has been deposited by a Cartografi member,
	# reveal the entire floor for all future characters (world-persistent).
	if WorldState.has_registered_map(map_id):
		_seen_tiles.fill(1)

	_inject_world_persistent_entities()


# [dungeon-redesign C.1] Valore tile più in alto (z-index) per la cella, o -1 se
# non ci sono tile_layers (→ il renderer usa il tema binario). Layer 0 = base
# (sempre reale); layer >0 = overlay (0 = trasparente).
func get_top_tile(x: int, y: int) -> int:
	if _map_data == null or _map_data.tile_layers.is_empty():
		return -1
	var idx: int = y * map_width + x
	for li: int in range(_map_data.tile_layers.size() - 1, -1, -1):
		var layer: PackedByteArray = _map_data.tile_layers[li]
		if idx < 0 or idx >= layer.size():
			continue
		var v: int = layer[idx]
		if li == 0 or v != 0:
			return v
	return -1


# [sprite] Valore del SOLO layer base (terreno: pavimenti/muri/voragine); -1 se assente.
func get_base_tile(x: int, y: int) -> int:
	if _map_data == null or _map_data.tile_layers.is_empty():
		return -1
	var layer: PackedByteArray = _map_data.tile_layers[0]
	var idx: int = y * map_width + x
	if idx < 0 or idx >= layer.size():
		return -1
	return layer[idx]


# [local map] valore-tile INT della cella (cat*16+var) dalla griglia City Builder; -1 se
# nessuno. Supporta cat 16 (>255), a differenza di get_base_tile (byte).
func get_cell_value(x: int, y: int) -> int:
	if _map_data == null or _map_data.tiles_int.is_empty():
		return -1
	var idx: int = y * map_width + x
	if idx < 0 or idx >= _map_data.tiles_int.size():
		return -1
	return _map_data.tiles_int[idx]


# [local map] valore-tile INT del layer OVERLAY (decorazione cat 10-16); -1 = nessuna.
func get_overlay_value(x: int, y: int) -> int:
	if _map_data == null or _map_data.tiles_overlay_int.is_empty():
		return -1
	var idx: int = y * map_width + x
	if idx < 0 or idx >= _map_data.tiles_overlay_int.size():
		return -1
	return _map_data.tiles_overlay_int[idx]


func _spawn_entity(def: Dictionary, uid: String, open_door_uids: Array[String] = []) -> void:
	var kind: String       = def.get("kind", "")
	var raw_pos: Dictionary = def.get("pos", {"x": 0, "y": 0}) as Dictionary
	var pos: Vector2i      = Vector2i(int(raw_pos.get("x", 0)), int(raw_pos.get("y", 0)))
	var params: Dictionary = def.get("params", {}) as Dictionary

	match kind:
		"enemy":
			var scene: PackedScene = load("res://scenes/entities/Enemy.tscn")
			var enemy: Enemy = scene.instantiate()
			enemy.setup(params)
			if params.has("detection_range"):
				enemy.detection_range = int(params["detection_range"])
			_add_entity(enemy, pos, uid)

		"npc":
			var scene: PackedScene = load("res://scenes/entities/NPC.tscn")
			var npc: NPC = scene.instantiate()
			npc.setup(params)
			_add_entity(npc, pos, uid)

		"door":
			var door: Door = Door.new()
			var door_params: Dictionary = params.duplicate(true)
			door_params["uid"] = uid
			door_params["open"] = open_door_uids.has(uid)
			door.setup(door_params)
			_add_entity(door, pos, uid)

		"chest":
			var chest: Chest = Chest.new()
			var chest_params: Dictionary = params.duplicate(true)
			chest_params["uid"] = uid
			chest.setup(chest_params)
			_add_entity(chest, pos, uid)

		# [dungeon-redesign D.3] props testuali read-only (altare/iscrizione/tomba)
		"altar", "inscription", "tomb":
			var prop: LoreProp = LoreProp.new()
			prop.prop_kind = kind
			prop.setup(params)
			_add_entity(prop, pos, uid)

		# [dungeon-redesign E.2] props rompibili (barile/cassa)
		"barrel", "crate":
			var br: Breakable = Breakable.new()
			br.setup(params)
			br.prop_kind  = kind
			br.entity_uid = uid
			_add_entity(br, pos, uid)

		# [dungeon-redesign E.3] porta segreta (finto muro → scoperta passiva)
		"secret_door":
			var sd: SecretDoor = SecretDoor.new()
			sd.setup(params)
			sd.door_uid = uid
			_add_entity(sd, pos, uid)
			_secret_doors.append(sd)

		# [dungeon-redesign E.4] chiave del vault (raccogli con interact → inventario)
		"vault_key":
			var vk: VaultKey = VaultKey.new()
			var vkp: Dictionary = params.duplicate()
			vkp["uid"] = uid
			vk.setup(vkp)
			_add_entity(vk, pos, uid)

		"post_station":
			var ps: Node = (load("res://scripts/entities/PostStation.gd") as GDScript).new()
			ps.call("setup", params)
			_add_entity(ps, pos, uid)

		"ambulatorio":
			var amb: Node = (load("res://scripts/entities/Ambulatorio.gd") as GDScript).new()
			amb.call("setup", params)
			_add_entity(amb, pos, uid)

		# [dungeon-redesign] torce dei dungeon = sorgenti di luce montate sui muri
		# (la sprite la disegna MapRenderer; qui registriamo solo la luce).
		"light_source", "torch":
			var raw_col: Array = params.get("color", [1.0, 0.82, 0.20]) as Array
			var lc: Color = Color(float(raw_col[0]), float(raw_col[1]), float(raw_col[2]))
			_light_sources.append({"pos": pos, "radius": int(params.get("radius", 3)), "color": lc})

		"plant", "well", "port", "item":
			var lp: LocalProp = LocalProp.new()
			lp.prop_kind = kind
			lp.setup(params)
			_add_entity(lp, pos, uid)

		"save_point", "spawn_point", "event_trigger", "exit":
			pass  # handled elsewhere or editor-only

		_:
			push_error("BaseMap: unknown entity kind: " + kind)


func _inject_world_persistent_entities() -> void:
	# Post stations placed by Compagnia Ponti members
	for s_v: Variant in WorldState.get_post_stations_for_map(map_id):
		var s: Dictionary = s_v as Dictionary
		var uid: String   = str(s.get("uid", "pstation_%d_%d" % [int(s.get("x", 0)), int(s.get("y", 0))]))
		if _is_uid_spawned(uid):
			continue
		_spawn_entity({
			"kind":   "post_station",
			"pos":    {"x": int(s.get("x", 0)), "y": int(s.get("y", 0))},
			"params": {"uid": uid},
		}, uid)

	# Ambulatorio opened by Congregazione Officine members
	if WorldState.has_service(map_id, "ambulatorio"):
		var uid: String   = "ambulatorio_" + map_id
		if not _is_uid_spawned(uid):
			var svc: Dictionary = WorldState.get_service(map_id, "ambulatorio")
			_spawn_entity({
				"kind":   "ambulatorio",
				"pos":    {"x": int(svc.get("x", 5)), "y": int(svc.get("y", 5))},
				"params": {"uid": uid},
			}, uid)


func _is_uid_spawned(uid: String) -> bool:
	for v: Variant in _entity_uids.values():
		if str(v) == uid:
			return true
	return false


# Save current location state to registry (called by WorldManager before freeing).
func save_location_state() -> void:
	if map_id == "":
		return
	var state := LocationState.new()
	state.location_id = map_id
	state.visited = true
	# [E.1] Carry-forward dello stato per-uid generico (marks fatte durante il gioco);
	# i nodi vivi lo rinfrescano sotto (fonte di verità all'uscita).
	var prev: LocationState = LocationRegistry.get_state(map_id)
	if prev != null:
		state.entity_states = prev.entity_states.duplicate(true)

	for entity_node: Variant in _entity_uids:
		var uid: String = str(_entity_uids[entity_node])
		if not is_instance_valid(entity_node):
			state.dead_entity_uids.append(uid)
			continue
		var e: Node = entity_node as Node
		if e == null:
			continue
		# [E.1] stato per-uid generico dai nodi vivi (segrete scoperte, vault sbloccati…).
		if e.has_method("get_persistent_state"):
			var est: Dictionary = e.call("get_persistent_state")
			if est.is_empty():
				state.entity_states.erase(uid)
			else:
				state.entity_states[uid] = est
		# Doors: track open state
		if e is Door:
			if (e as Door).is_open:
				state.open_entity_uids.append(uid)
			continue
		# Chests: is_dead = true means looted — save as dead so they don't respawn
		if e is Chest:
			if e.get("is_dead") == true:
				state.dead_entity_uids.append(uid)
			continue
		if e.get("is_dead") == true:
			state.dead_entity_uids.append(uid)
		else:
			var pos: Variant = e.get("grid_position")
			if pos is Vector2i:
				state.entity_positions[uid] = {"x": (pos as Vector2i).x, "y": (pos as Vector2i).y}

	# Persist fog of war
	state.fog_of_war = _seen_tiles.duplicate()

	# Persist corpses
	for corpse: Dictionary in _corpses:
		var cpos: Vector2i = corpse["pos"] as Vector2i
		var ccol: Color    = corpse["color"] as Color
		state.corpse_defs.append({
			"x": cpos.x, "y": cpos.y,
			"color": [ccol.r, ccol.g, ccol.b, ccol.a],
		})

	LocationRegistry.set_state(map_id, state)


func add_corpse(pos: Vector2i, color: Color, loot_drops: Array = []) -> void:
	_corpses.append({"pos": pos, "color": color})
	if not loot_drops.is_empty():
		_corpse_loot[pos] = loot_drops.duplicate(true)


func has_corpse_at(pos: Vector2i) -> bool:
	for c: Dictionary in _corpses:
		if c.get("pos") == pos:
			return true
	return false


func get_corpse_loot_at(pos: Vector2i) -> Array:
	return _corpse_loot.get(pos, []) as Array


func set_corpse_loot_at(pos: Vector2i, items: Array) -> void:
	_corpse_loot[pos] = items


func clear_corpse_loot_at(pos: Vector2i) -> void:
	_corpse_loot.erase(pos)


func _add_renderer() -> void:
	var renderer: Node2D = load("res://scripts/world/MapRenderer.gd").new()
	renderer.name = "MapRenderer"
	add_child(renderer)


func _spawn_player() -> void:
	var player_scene: PackedScene = load("res://scenes/entities/Player.tscn")
	_player = player_scene.instantiate()
	add_child(_player)
	_player.grid_position = GameState.player_position
	_player.snap_to_grid()
	var cam := Camera2D.new()
	cam.enabled = true
	cam.zoom = Vector2.ONE
	_player.add_child(cam)
	EventBus.settings_changed.connect(_on_settings_changed)


func _on_settings_changed() -> void:
	if _player == null or not is_instance_valid(_player):
		return
	var cam: Camera2D = _player.get_node_or_null("Camera2D")
	if cam != null:
		cam.zoom = Vector2.ONE
	for child: Node in get_children():
		if child is Entity:
			(child as Entity).refresh_visual_size()


func _setup_turn_manager() -> void:
	var enemies: Array = []
	for e: Variant in _entities:
		if is_instance_valid(e) and e is Enemy:
			enemies.append(e)
	if enemies.size() > 0:
		TurnManager.activate(enemies)
	else:
		TurnManager.deactivate()


# ── Walkability ───────────────────────────────────────────────────────────────

func is_walkable(pos: Vector2i) -> bool:
	if pos.x < 0 or pos.y < 0 or pos.x >= map_width or pos.y >= map_height:
		return false
	return not _blocked_tiles.has(pos)


func is_blocked_tile(pos: Vector2i) -> bool:
	return _blocked_tiles.has(pos)


# ── Entity queries ────────────────────────────────────────────────────────────

func get_entity_at(pos: Vector2i) -> Node:
	if _player != null and _player.grid_position == pos and not _player.is_dead:
		return _player
	for e: Variant in _entities:
		if not is_instance_valid(e):
			continue
		var entity: Node = e as Node
		if entity != null and entity.grid_position == pos and not entity.is_dead:
			return entity
	return null


func get_transition_at(pos: Vector2i) -> Variant:
	for t: Dictionary in _transitions:
		if t["position"] == pos:
			return t
	return null


func get_player() -> Player:
	return _player


func has_save_point_at(pos: Vector2i) -> bool:
	return _save_point_positions.has(pos)


func get_entity_uid(entity: Node) -> String:
	return str(_entity_uids.get(entity, ""))


# Called by Door when opened — persists open state without a full save
func mark_door_open(uid: String) -> void:
	var state: LocationState = LocationRegistry.get_state(map_id)
	if state == null:
		state = LocationState.new()
		state.location_id = map_id
		state.visited = true
		LocationRegistry.set_state(map_id, state)
	if not state.open_entity_uids.has(uid):
		state.open_entity_uids.append(uid)


# Called by Chest when looted — marks uid so it is excluded on next load
func mark_entity_dead_for_save(uid: String) -> void:
	var state: LocationState = LocationRegistry.get_state(map_id)
	if state == null:
		state = LocationState.new()
		state.location_id = map_id
		state.visited = true
		LocationRegistry.set_state(map_id, state)
	if not state.dead_entity_uids.has(uid):
		state.dead_entity_uids.append(uid)


# [E.1] API GENERICA di stato per-uid: persiste subito nel registry (sopravvive
# a re-entry e a un save a metà mappa). `destroyed` delega al meccanismo esistente
# (dead_entity_uids → l'entità non viene ricreata); ogni altra chiave finisce in
# `entity_states` → applicata in spawn via `apply_state()` (entità ricreata nello
# stato giusto). Chiamata da props rompibili (E.2), segrete (E.3), vault (E.4).
func mark_entity_state(uid: String, key: String, value: Variant) -> void:
	if uid == "":
		return
	var state: LocationState = LocationRegistry.get_state(map_id)
	if state == null:
		state = LocationState.new()
		state.location_id = map_id
		state.visited = true
		LocationRegistry.set_state(map_id, state)
	if key == "destroyed" and bool(value):
		if not state.dead_entity_uids.has(uid):
			state.dead_entity_uids.append(uid)
		return
	if not state.entity_states.has(uid):
		state.entity_states[uid] = {}
	(state.entity_states[uid] as Dictionary)[key] = value


# ── Enemy respawn ─────────────────────────────────────────────────────────────

func respawn_non_boss_enemies() -> void:
	if _map_data == null:
		return
	var dead_node_keys: Array = []
	var uids_to_respawn: Array[String] = []

	for entity_node: Variant in _entity_uids:
		var uid: String = str(_entity_uids[entity_node])
		var node_is_dead: bool = not is_instance_valid(entity_node)
		if not node_is_dead:
			var e: Node = entity_node as Node
			if e == null or e.get("is_dead") != true:
				continue
		for def: Dictionary in _map_data.entity_defs:
			if def.get("uid", "") != uid or def.get("kind", "") != "enemy":
				continue
			dead_node_keys.append(entity_node)
			var p: Dictionary = def.get("params", {}) as Dictionary
			if not bool(p.get("boss", false)):
				uids_to_respawn.append(uid)
			break

	for key: Variant in dead_node_keys:
		_entity_uids.erase(key)

	for uid: String in uids_to_respawn:
		for def: Dictionary in _map_data.entity_defs:
			if def.get("uid", "") == uid:
				_spawn_entity(def, uid)
				break

	if uids_to_respawn.size() > 0:
		_setup_turn_manager()

	_corpses.clear()
	var renderer: Node = get_node_or_null("MapRenderer")
	if renderer != null:
		renderer.queue_redraw()


func _add_entity(entity: Node, pos: Vector2i, uid: String = "") -> void:
	_entities.append(entity)
	if entity is Door:
		_door_at[pos] = entity   # [perf] _is_opaque LOS O(1)
	if uid != "":
		_entity_uids[entity] = uid
	add_child(entity)
	entity.grid_position = pos
	entity.snap_to_grid()
	# [E.1] applica lo stato per-uid salvato (segrete scoperte, vault sbloccati, …).
	if uid != "" and _loaded_entity_states.has(uid) and entity.has_method("apply_state"):
		entity.call("apply_state", (_loaded_entity_states[uid] as Dictionary))


# ── Fog of War / Field of View ────────────────────────────────────────────────

func _on_player_moved(_pos: Vector2i) -> void:
	if map_width == 0 or map_height == 0:
		return
	_compute_fov(GameState.player_position, _get_player_fov_radius())
	_reveal_secret_doors_near(GameState.player_position)


# [E.3] Scoperta passiva delle porte segrete: rivela quelle entro RADIUS dal player.
const SECRET_REVEAL_RADIUS: int = 1

func _reveal_secret_doors_near(ppos: Vector2i) -> void:
	for sd: Variant in _secret_doors:
		if not is_instance_valid(sd) or bool(sd.get("discovered")):
			continue
		var dp: Vector2i = sd.grid_position
		if absi(dp.x - ppos.x) <= SECRET_REVEAL_RADIUS and absi(dp.y - ppos.y) <= SECRET_REVEAL_RADIUS:
			sd.call("reveal")


func toggle_lights() -> void:
	_lights_active = not _lights_active
	_compute_fov(GameState.player_position, _get_player_fov_radius())
	var renderer: Node = get_node_or_null("MapRenderer")
	if renderer:
		renderer.queue_redraw()


func _on_day_slot_changed(slot: String) -> void:
	_lights_active = slot == "sera" or slot == "notte"
	_compute_fov(GameState.player_position, _get_player_fov_radius())


func _get_player_fov_radius() -> int:
	# [local map] FOV piu ampio (21) nelle local map (citta/villaggi/wild) che nei dungeon.
	var base: int = 21 if map_type in ["village", "city", "building", "local_map_stub"] else GameBalance.FOV_RADIUS
	var tm: Node = get_node_or_null("/root/TimeManager")
	if tm != null:
		base = roundi(float(base) * float(tm.call("get_vision_modifier", map_type)))
	# [redesign-v2 Fase 4] needs_modifiers vision_penalty rimosso
	return maxi(1, base)


func _compute_fov(origin: Vector2i, radius: int) -> void:
	_visible_tiles.fill(0)
	_cast_fov_from(origin, radius)
	if _lights_active:
		for ls: Dictionary in _light_sources:
			_cast_fov_from(ls["pos"] as Vector2i, int(ls["radius"]))


func _cast_fov_from(origin: Vector2i, radius: int) -> void:
	for dy: int in range(-radius, radius + 1):
		for dx: int in range(-radius, radius + 1):
			if dx * dx + dy * dy > radius * radius:
				continue
			var target: Vector2i = origin + Vector2i(dx, dy)
			if target.x < 0 or target.y < 0 or target.x >= map_width or target.y >= map_height:
				continue
			if _has_line_of_sight(origin, target):
				var idx: int = target.y * map_width + target.x
				_visible_tiles[idx] = 1
				_seen_tiles[idx] = 1


func _has_line_of_sight(from: Vector2i, to: Vector2i) -> bool:
	if from == to:
		return true
	# Bresenham walk; intermediate tiles (not 'from', not 'to') must be transparent
	var x0: int = from.x;  var y0: int = from.y
	var x1: int = to.x;    var y1: int = to.y
	var dx: int = abs(x1 - x0);  var sx: int = 1 if x0 < x1 else -1
	var dy: int = abs(y1 - y0);  var sy: int = 1 if y0 < y1 else -1
	var err: int = dx - dy
	var cx: int = x0;  var cy: int = y0
	var max_steps: int = dx + dy + 2  # safety cap

	for _step: int in range(max_steps):
		var e2: int = 2 * err
		if e2 > -dy:
			err -= dy
			cx += sx
		if e2 < dx:
			err += dx
			cy += sy
		if cx == x1 and cy == y1:
			return true  # reached destination unobstructed
		if _is_opaque(Vector2i(cx, cy)):
			return false
	return true


func _is_opaque(pos: Vector2i) -> bool:
	if _blocked_tiles.has(pos):
		return true
	if GameBalance.FOV_DOORS_BLOCK_SIGHT:
		var d: Variant = _door_at.get(pos)
		if d != null and is_instance_valid(d) and not (d as Door).is_open:
			return true
	return false


## Public LOS check for external systems (e.g. CrimeSystem witness detection).
## Closed doors block LOS; open doors do not.
func has_line_of_sight(from: Vector2i, to: Vector2i) -> bool:
	return _has_line_of_sight(from, to)


## Returns 1 if tile is currently in FOV, 0 otherwise.
func is_tile_visible(pos: Vector2i) -> int:
	if pos.x < 0 or pos.y < 0 or pos.x >= map_width or pos.y >= map_height:
		return 0
	return int(_visible_tiles[pos.y * map_width + pos.x])


## Returns 1 if tile has ever been seen (fog-of-war memory), 0 otherwise.
func is_tile_seen(pos: Vector2i) -> int:
	if pos.x < 0 or pos.y < 0 or pos.x >= map_width or pos.y >= map_height:
		return 0
	return int(_seen_tiles[pos.y * map_width + pos.x])


# [M2b] Rivela un tile (FOW + FOV transient). Usato dagli effect reveal.
func reveal_tile(pos: Vector2i) -> void:
	if pos.x < 0 or pos.y < 0 or pos.x >= map_width or pos.y >= map_height:
		return
	var idx: int = pos.y * map_width + pos.x
	_seen_tiles[idx]    = 1
	_visible_tiles[idx] = 1


# [M2b] Rivela l'intera mappa (FOW permanente).
func reveal_all_tiles() -> void:
	_seen_tiles.fill(1)
	_visible_tiles.fill(1)
