extends Node

const SAVE_DIR: String = "user://saves/"


func get_world_path(world_name: String) -> String:
	return SAVE_DIR + world_name + "/world.json"


# [redesign-v2 Fase 6] Path al file binario WorldData (overworld v2).
func get_world_data_path(world_name: String) -> String:
	return SAVE_DIR + world_name + "/world_data.bin"


func generate_new_world(world_name: String, world_seed: int = -1) -> void:
	LocationRegistry.clear()
	GameState.world_name = world_name
	var gen_seed: int = world_seed if world_seed >= 0 else randi()
	GameState.world_seed = gen_seed

	# [redesign-v2 Fase 16f] LoadingScreen modale durante generazione async.
	var loading: Node = load("res://scripts/ui/LoadingScreen.gd").new()
	get_tree().root.add_child(loading)
	loading.call("show_with_seed", gen_seed)
	WorldGenerator.progress_updated.connect(loading.on_progress)
	WorldGenerator.generation_finished.connect(loading.on_finished)

	# Pipeline v2 asincrona: await garantisce che lo spawn avvenga dopo il completamento.
	await WorldGenerator.generate(gen_seed)

	# [redesign-v2 Fase 11] Dungeon non più hardcoded a "dungeon_01": ogni
	# dungeon_entrance site ha il proprio dungeon dedicato, generato lazy al
	# primo ingresso (LocationRegistry._generate_site_dungeon). Rimossi tutti
	# i blocchi che pre-generavano dungeon_01 e calcolavano overworld_return_pos.

	# Default GameBalance values per persistenza (saved with the world).
	# (Verranno aggiornati nei singoli dungeon a generazione lazy.)
	var meta_rng: RandomNumberGenerator = RandomNumberGenerator.new()
	meta_rng.seed = gen_seed ^ 0x9E3779B9
	var player_level: int = GameState.level
	var enemy_balance: Dictionary = GameBalance.roll_enemy_balance(meta_rng, player_level)
	GameState.danger_rating = int(enemy_balance.get("danger_rating", 1))
	GameState.budget_curve  = str(enemy_balance.get("budget_curve", "rising"))

	# Register overworld (Fase 8: gli unici metadata usati da OverworldMap sono
	# minimap_enabled; il resto è legacy).
	LocationRegistry.register("overworld", "overworld", {
		"minimap_enabled": true,
	})

	print("World '%s' generated (seed: %d)" % [world_name, seed])


# [redesign-v2 Fase 11] _generate_dungeon_floors e _link_floor_transitions
# rimosse — la logica è ora in LocationRegistry._generate_site_dungeon, che
# genera dungeon lazy per ogni dungeon_entrance site invece di un unico
# dungeon_01 hardcoded.


func _read_character_timestamps(world_name: String) -> Dictionary:
	var path: String = get_world_path(world_name)
	if not FileAccess.file_exists(path):
		return {}
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if not file:
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if not parsed is Dictionary:
		return {}
	var meta: Variant = (parsed as Dictionary).get("meta", {})
	if not meta is Dictionary:
		return {}
	var ts: Variant = (meta as Dictionary).get("character_timestamps", {})
	if ts is Dictionary:
		return (ts as Dictionary).duplicate()
	return {}


func get_world_max_minutes(world_name: String) -> int:
	var path: String = get_world_path(world_name)
	if not FileAccess.file_exists(path):
		return 0
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if not file:
		return 0
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if not parsed is Dictionary:
		return 0
	var meta: Variant = (parsed as Dictionary).get("meta", {})
	if not meta is Dictionary:
		return 0
	var meta_dict: Dictionary = meta as Dictionary
	# New format: per-character timestamps
	var ts: Variant = meta_dict.get("character_timestamps", null)
	if ts is Dictionary and not (ts as Dictionary).is_empty():
		var max_min: int = 0
		for v: Variant in (ts as Dictionary).values():
			max_min = maxi(max_min, int(v))
		return max_min
	# Backward compat: old scalar world_max_minutes
	return int(meta_dict.get("world_max_minutes", 0))


func save_world(world_name: String) -> void:
	var dir: String = SAVE_DIR + world_name + "/"
	DirAccess.make_dir_recursive_absolute(dir)
	var path: String = get_world_path(world_name)
	var timestamps: Dictionary = _read_character_timestamps(world_name)
	if GameState.character_name != "":
		timestamps[GameState.character_name] = GameState.total_minutes
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file:
		var world_data: Dictionary = {
			"meta": {
				"world_seed":           GameState.world_seed,
				"danger_rating":        GameState.danger_rating,
				"budget_curve":         GameState.budget_curve,
				"character_timestamps": timestamps,
			},
			"locations":   LocationRegistry.serialize_definitions(),
			"world_state": WorldState.serialize(),
		}
		file.store_string(JSON.stringify(world_data, "\t"))
		file.close()
		print("World saved to ", path)
	else:
		push_error("WorldSaveManager: cannot write: " + path)

	# [redesign-v2 Fase 6] Salva WorldData in binario separato (~720 KB).
	if WorldData.is_initialized:
		var wd_path: String = get_world_data_path(world_name)
		WorldData.save_to_file(wd_path)


func load_world(world_name: String) -> bool:
	var path: String = get_world_path(world_name)
	if not FileAccess.file_exists(path):
		push_error("WorldSaveManager: world file not found: " + path)
		return false
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if not file:
		push_error("WorldSaveManager: cannot read: " + path)
		return false
	var text: String = file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(text)
	if not parsed is Dictionary:
		push_error("WorldSaveManager: invalid JSON in world file")
		return false
	var world_data: Dictionary = parsed as Dictionary

	# Support both old format (flat locations dict) and new format (meta + locations)
	var locations: Variant = world_data.get("locations", null)
	if locations == null:
		locations = world_data
	else:
		var meta: Dictionary = world_data.get("meta", {}) as Dictionary
		GameState.world_seed    = int(meta.get("world_seed", 0))
		GameState.danger_rating = int(meta.get("danger_rating", 1))
		GameState.budget_curve  = str(meta.get("budget_curve", "rising"))

	GameState.world_name = world_name
	LocationRegistry.deserialize_definitions(locations as Dictionary)

	var raw_ws: Variant = world_data.get("world_state", {})
	if raw_ws is Dictionary:
		WorldState.deserialize(raw_ws as Dictionary)
	else:
		WorldState.reset()

	# [redesign-v2 Fase 6] Carica WorldData se presente; altrimenti reset.
	# Save vecchi pre-Fase 6 non hanno world_data.bin: WorldData resta non-inizializzato.
	var wd_path: String = get_world_data_path(world_name)
	if FileAccess.file_exists(wd_path):
		if not WorldData.load_from_file(wd_path):
			# Version mismatch (e.g. v1 save loaded with v2 code): reset.
			# Caller può rilevare via !WorldData.is_initialized e rigenerare.
			WorldData.reset()
	else:
		WorldData.reset()

	print("World loaded from ", path)
	return true


func has_world(world_name: String) -> bool:
	return FileAccess.file_exists(get_world_path(world_name))


func delete_world(world_name: String) -> void:
	var dir_path: String = SAVE_DIR + world_name + "/"
	var dir: DirAccess = DirAccess.open(dir_path)
	if dir == null:
		return
	dir.list_dir_begin()
	var fname: String = dir.get_next()
	while fname != "":
		if not dir.current_is_dir():
			DirAccess.remove_absolute(dir_path + fname)
		fname = dir.get_next()
	dir.list_dir_end()
	DirAccess.remove_absolute(dir_path.trim_suffix("/"))
	print("World deleted: ", world_name)


func list_worlds() -> Array[String]:
	var worlds: Array[String] = []
	var dir: DirAccess = DirAccess.open(SAVE_DIR)
	if dir == null:
		return worlds
	dir.list_dir_begin()
	var entry: String = dir.get_next()
	while entry != "":
		if dir.current_is_dir() and not entry.begins_with("."):
			if FileAccess.file_exists(SAVE_DIR + entry + "/world.json"):
				worlds.append(entry)
		entry = dir.get_next()
	dir.list_dir_end()
	worlds.sort()
	return worlds
