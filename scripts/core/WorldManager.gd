extends Node

const BASE_tile_size: int = 16
var tile_size: int = 16


func _ready() -> void:
	_update_tile_size()
	EventBus.settings_changed.connect(_update_tile_size)


func _update_tile_size(_ignore: Variant = null) -> void:
	tile_size = int(BASE_tile_size * SettingsManager.zoom_level)

const TYPE_SCENES: Dictionary = {
	"overworld":       "res://scenes/world/OverworldMap.tscn",
	"village":         "res://scenes/world/VillageMap.tscn",
	"dungeon":         "res://scenes/world/DungeonMap.tscn",
	"building":        "res://scenes/world/BuildingMap.tscn",
	# [redesign-v2 Fase 9] Stub local map riusa la scena village (BaseMap base).
	"local_map_stub":  "res://scenes/world/VillageMap.tscn",
}

var _current_map_node: BaseMap = null
var _map_container: Node = null


func init(container: Node) -> void:
	_map_container = container


func change_map(location_id: String, spawn_position: Vector2i) -> void:
	if not LocationRegistry.has_location(location_id):
		push_error("WorldManager: unknown location: " + location_id)
		return

	# [redesign-v2 Fase 10 hotfix3] Cattura previous map_id PRIMA di sovrascrivere.
	# Necessario per riscrivere dinamicamente la stair UP del dungeon floor 1
	# quando l'utente entra da una stub di dungeon_entrance.
	var prev_map_id: String = GameState.current_map_id

	# Save state and unload current map.
	if _current_map_node != null and is_instance_valid(_current_map_node):
		TurnManager.deactivate()
		_current_map_node.save_location_state()
		_current_map_node.queue_free()
		_current_map_node = null

	GameState.current_map_id  = location_id

	var data: MapData       = LocationRegistry.get_or_generate(location_id)
	_rewrite_dungeon_exit_if_from_stub(location_id, data, prev_map_id)
	# [redesign-v2 Fase 10 hotfix] Se spawn_position è il sentinel (-1, -1),
	# usa il MapData.player_start del template. Cosi' i caller non devono
	# conoscere la dimensione/layout di ogni template per fare l'entry.
	if spawn_position == Vector2i(-1, -1):
		GameState.player_position = data.player_start
	else:
		GameState.player_position = spawn_position
	GameState.current_location_faction_id = str(data.metadata.get("signoria", ""))
	var state: LocationState = LocationRegistry.get_state(location_id)

	_update_city_id(location_id, data)

	var scene_path: String = TYPE_SCENES.get(data.type, "")
	if scene_path == "":
		push_error("WorldManager: no scene for type: " + data.type)
		return

	var scene: PackedScene = load(scene_path)
	_current_map_node = scene.instantiate() as BaseMap
	# Inject data BEFORE entering the tree so _ready() can use it.
	_current_map_node.populate(data, state)
	_map_container.add_child(_current_map_node)

	EventBus.map_changed.emit(location_id)


func _update_city_id(location_id: String, data: MapData) -> void:
	match data.type:
		"village", "city":
			var prev_city: String = GameState.current_city_id
			if prev_city != "" and prev_city != location_id:
				_on_leave_city(prev_city)
			GameState.current_city_id = location_id
			if CrimeSystem.is_crime_active(location_id):
				CrimeSystem.spawn_guards_debug(CrimeSystem.CRIME_GUARD_COUNT)
		"building":
			var meta_city: String = str(data.metadata.get("city_id", ""))
			if meta_city != "":
				GameState.current_city_id = meta_city
			# [redesign-v2 Fase 5] Safe house refuge rimosso (TSN archiviata).
		"dungeon", "overworld", _:
			var prev_city: String = GameState.current_city_id
			if prev_city != "":
				_on_leave_city(prev_city)
			GameState.current_city_id = ""


func _on_leave_city(city_id: String) -> void:
	if CrimeSystem.is_crime_active(city_id):
		CrimeSystem.apply_post_crime_rep_on_flee()


# [redesign-v2 Fase 10 hotfix3] Quando l'utente entra nel dungeon floor 1 da
# una stub di dungeon_entrance (es. "loc_dungeon_X_Y"), riscrive
# dinamicamente il target_position della stair UP del floor 1 in modo che
# l'uscita dal dungeon riporti al site.position sull'overworld.
#
# Senza questo, il floor 1 UP punta a overworld_return_pos hardcoded (17, 14)
# settato in WorldSaveManager.generate_new_world (legacy del vecchio overworld).
func _rewrite_dungeon_exit_if_from_stub(location_id: String, data: MapData,
		prev_map_id: String) -> void:
	if data == null:
		return
	if not location_id.ends_with("_floor_1"):
		return
	if not prev_map_id.begins_with("loc_"):
		return
	if not WorldData.is_initialized:
		return
	var prev_site_id: String = prev_map_id.substr(4)
	var prev_site: Site = WorldData.get_site_by_id(prev_site_id)
	if prev_site == null:
		return
	# transitions[0] = stair UP del piano (per convenzione FloorGenerator)
	if data.transitions.size() == 0:
		return
	var t: Dictionary = data.transitions[0]
	if str(t.get("target_id", "")) != "overworld":
		return
	t["target_position"] = prev_site.position
	print("[WorldManager] dungeon UP rewritten to site %s @ %s" % [
		prev_site_id, str(prev_site.position)])


func discard_current_map() -> void:
	if _current_map_node != null and is_instance_valid(_current_map_node):
		TurnManager.deactivate()
		_current_map_node.queue_free()
		_current_map_node = null


func get_current_map() -> BaseMap:
	return _current_map_node


func world_to_grid(world_pos: Vector2) -> Vector2i:
	return Vector2i(floori(world_pos.x / tile_size), floori(world_pos.y / tile_size))


func grid_to_world(grid_pos: Vector2i) -> Vector2:
	return Vector2(grid_pos.x * tile_size + tile_size / 2.0,
				   grid_pos.y * tile_size + tile_size / 2.0)
