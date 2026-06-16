class_name ContentPlacer

## Places non-enemy content: stairs, save point, chests.
## [dungeon-redesign B] Le PORTE non sono più qui → `DoorPlacer` (un solo
## proprietario). `rooms_meta` (Array[DungeonRoom] parallelo a `rooms`) abilita
## i `content_tags` (es. `guaranteed_chest` nelle TreasureRoom).

static func place(
	rng: RandomNumberGenerator,
	data: MapData,
	rooms: Array[Rect2i],
	entrance_idx: int,
	boss_idx: int,
	exit_idx: int,
	floor_num: int,
	total_floors: int,
	player_level: int = 1,
	rooms_meta: Array = [],
	feeling: String = ""
) -> void:
	var entrance_room: Rect2i = rooms[entrance_idx]
	var exit_room: Rect2i     = rooms[exit_idx]

	var entrance_center: Vector2i = entrance_room.position + Vector2i(entrance_room.size.x / 2, entrance_room.size.y / 2)
	var exit_center: Vector2i     = exit_room.position     + Vector2i(exit_room.size.x / 2,     exit_room.size.y / 2)

	# Stair UP (return to previous floor or overworld) — in entrance room
	data.transitions.append({
		"position":        entrance_center,
		"target_id":       "",
		"target_type":     "overworld",
		"target_position": Vector2i.ZERO,
		"stair_type":      "up",
	})

	# Stair DOWN — in exit room, separate from boss
	var down_target_type: String = "overworld" if floor_num == total_floors else "dungeon"
	data.transitions.append({
		"position":        exit_center,
		"target_id":       "",
		"target_type":     down_target_type,
		"target_position": Vector2i.ZERO,
		"stair_type":      "down",
	})

	# Save point: only on floors 1–2 before the boss.
	# Never on floor 1 unless the dungeon is too short to have any other pre-boss floor.
	var floors_before_boss: int = total_floors - floor_num
	var place_save: bool = (floors_before_boss >= 1 and floors_before_boss <= 2)
	if floor_num == 1 and total_floors > 2:
		place_save = false
	if place_save:
		var save_eligible: Array[int] = []
		for i: int in range(rooms.size()):
			if i != entrance_idx and i != boss_idx and i != exit_idx:
				save_eligible.append(i)
		# Stanza dedicata se c'è; altrimenti fallback alla entrance room (dungeon piccoli).
		var save_room_idx: int = save_eligible[rng.randi_range(0, save_eligible.size() - 1)] if not save_eligible.is_empty() else entrance_idx
		var save_room: Rect2i = rooms[save_room_idx]
		# Evita di piazzare il falò sopra una scala o un'entità già presente.
		var save_pos: Vector2i = _free_tile_in_room(save_room, _occupied(data))
		if save_pos != Vector2i(-1, -1):
			data.add_entity("save_point", "save_point_f%d" % floor_num, save_pos, {"label": "Falò"})

	# ── Chest garantite nelle TreasureRoom (content_tags) ─────────────────────
	var treasure_done: Dictionary = {}
	for i: int in range(rooms.size()):
		if i >= rooms_meta.size():
			break
		var rm: DungeonRoom = rooms_meta[i] as DungeonRoom
		if rm != null and rm.content_tags.has("guaranteed_chest"):
			var cpos: Vector2i = _free_tile_in_room(rooms[i], _occupied(data))
			if cpos != Vector2i(-1, -1):
				data.add_entity("chest", "chest_f%d_%d" % [floor_num, i], cpos, {})
				treasure_done[i] = true

	# ── Chest "normali": conteggio level-weighted, in stanze non critiche ─────
	var chest_target: int = GameBalance.roll_chest_count(rng, player_level) + DungeonFeeling.chest_bonus(feeling)
	if chest_target > 0:
		var chest_eligible: Array[int] = []
		for i: int in range(rooms.size()):
			if i != entrance_idx and i != boss_idx and i != exit_idx and not treasure_done.has(i):
				chest_eligible.append(i)
		# Fisher-Yates shuffle so chest rooms are random
		for i: int in range(chest_eligible.size() - 1, 0, -1):
			var j: int = rng.randi_range(0, i)
			var tmp: int = chest_eligible[i]
			chest_eligible[i] = chest_eligible[j]
			chest_eligible[j] = tmp
		var to_place: int = mini(chest_target, chest_eligible.size())
		for ci: int in range(to_place):
			var room_idx: int = chest_eligible[ci]
			var room: Rect2i = rooms[room_idx]
			var chest_pos: Vector2i = Vector2i(
				rng.randi_range(room.position.x, room.position.x + room.size.x - 1),
				rng.randi_range(room.position.y, room.position.y + room.size.y - 1)
			)
			data.add_entity("chest", "chest_f%d_%d" % [floor_num, room_idx], chest_pos, {})

	# ── [balance B6] Quota MINIMA di cure per piano: 2 consumabili curativi a
	# terra (raccoglibili), di fascia adeguata al livello — il budget di
	# sostenibilità (T4) può contarci sempre, indipendentemente dal roll chest.
	var heal_id: String = _floor_heal_id(player_level)
	var heal_rooms: Array[int] = []
	for i: int in range(rooms.size()):
		if i != entrance_idx and i != boss_idx:
			heal_rooms.append(i)
	for h: int in range(2):
		if heal_rooms.is_empty():
			break
		var hr: Rect2i = rooms[heal_rooms[rng.randi_range(0, heal_rooms.size() - 1)]]
		var hpos: Vector2i = _free_tile_in_room(hr, _occupied(data))
		if hpos != Vector2i(-1, -1):
			data.add_entity("item", "heal_f%d_%d" % [floor_num, h], hpos, {"item_id": heal_id, "qty": 1})


## [balance B6] Cura garantita di fascia: l'id segue il gating min_level delle
## cure ibride (B3) così l'item è sempre rilevante al livello del piano.
static func _floor_heal_id(player_level: int) -> String:
	if player_level >= 35:
		return "elisir_immortale_r"
	if player_level >= 20:
		return "distillato_vitalita"
	if player_level >= 10:
		return "elisir_vitale"
	if player_level >= 4:
		return "benda_rinforzata"
	return "benda_pulita"


## Insieme delle celle occupate (scale + entità già piazzate).
static func _occupied(data: MapData) -> Dictionary:
	var occupied: Dictionary = {}
	for trans: Dictionary in data.transitions:
		var tp: Variant = trans.get("position")
		if tp is Vector2i:
			occupied[tp as Vector2i] = true
	for ent: Dictionary in data.entity_defs:
		var ep: Dictionary = ent.get("pos", {}) as Dictionary
		occupied[Vector2i(int(ep.get("x", -1)), int(ep.get("y", -1)))] = true
	return occupied


## Cella libera dentro la stanza (centro se libero, altrimenti scan), evitando
## le posizioni in `occupied`. Vector2i(-1, -1) se nessuna cella è libera.
static func _free_tile_in_room(room: Rect2i, occupied: Dictionary) -> Vector2i:
	var center: Vector2i = room.position + Vector2i(room.size.x / 2, room.size.y / 2)
	if not occupied.has(center):
		return center
	for y: int in range(room.position.y, room.position.y + room.size.y):
		for x: int in range(room.position.x, room.position.x + room.size.x):
			var p := Vector2i(x, y)
			if not occupied.has(p):
				return p
	return Vector2i(-1, -1)
