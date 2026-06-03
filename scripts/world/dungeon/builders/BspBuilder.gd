class_name BspBuilder
## [dungeon-redesign A.1] Builder legacy: incapsula RoomPlacer (BSP) +
## CorridorBuilder (MST/loop) e produce il GRAFO del floor:
##   { "rooms": Array[DungeonRoom], "connections": Array[DungeonConnection],
##     "role_to_room_id": { "entrance": id, "boss": id, "exit": id } }
##
## NON scava i muri: lo fa il BasePainter a partire da rooms+connections.
## Resta come fallback quando i builder SPD-style (LoopBuilder…) falliranno.
##
## In Fase A `DungeonRoom.id` coincide con l'indice nell'array, così gli indici
## entrance/boss/exit derivati dai ruoli sono direttamente usabili dallo shim
## Array[Rect2i] verso EnemyPlacer/ContentPlacer (invariati).


static func build(rng: RandomNumberGenerator, bounds: Vector2i, params: Dictionary) -> Dictionary:
	var width: int  = bounds.x
	var height: int = bounds.y
	var room_min: int     = int(params.get("room_min", 4))
	var room_max: int     = int(params.get("room_max", 9))
	var bsp_min_leaf: int = int(params.get("bsp_min_leaf", room_max + 6))
	var loop_frac: float  = float(params.get("loop_frac", 0.2))

	# BSP placement (stessa logica/ordine rng del vecchio FloorGenerator).
	var rects: Array[Rect2i] = RoomPlacer.place_rooms(rng, width, height, room_min, room_max, bsp_min_leaf)
	if rects.is_empty():
		rects.append(Rect2i(2, 2, width - 4, height - 4))

	# Connessioni (consuma rng nei loop extra → subito dopo place_rooms, come prima).
	var edges: Array = CorridorBuilder.compute_edges(rng, rects, loop_frac)

	# Wrap in DungeonRoom (id = indice).
	var rooms: Array[DungeonRoom] = []
	for i: int in range(rects.size()):
		rooms.append(DungeonRoom.new(i, rects[i]))

	# Connessioni + neighbour_ids.
	var connections: Array[DungeonConnection] = []
	for e: Variant in edges:
		var pair: Array = e as Array
		var a: int = int(pair[0])
		var b: int = int(pair[1])
		connections.append(DungeonConnection.new(a, b))
		if not rooms[a].neighbour_ids.has(b):
			rooms[a].neighbour_ids.append(b)
		if not rooms[b].neighbour_ids.has(a):
			rooms[b].neighbour_ids.append(a)

	# Ruoli (come oggi): entrance = stanza 0, boss = più lontana, exit = seconda più lontana.
	var entrance_idx: int = 0
	var boss_idx: int     = _farthest_room(rects, entrance_idx)
	var exit_idx: int     = _second_farthest_room(rects, entrance_idx, boss_idx)

	rooms[entrance_idx].role = "entrance"; rooms[entrance_idx].type = DungeonRoom.Type.ENTRANCE
	rooms[boss_idx].role     = "boss";     rooms[boss_idx].type     = DungeonRoom.Type.BOSS
	rooms[exit_idx].role     = "exit";     rooms[exit_idx].type     = DungeonRoom.Type.EXIT

	return {
		"rooms":           rooms,
		"connections":     connections,
		"role_to_room_id": {"entrance": entrance_idx, "boss": boss_idx, "exit": exit_idx},
	}


static func _farthest_room(rooms: Array[Rect2i], from_idx: int) -> int:
	var from_center: Vector2i = rooms[from_idx].position + Vector2i(rooms[from_idx].size.x / 2, rooms[from_idx].size.y / 2)
	var best_dist: float = 0.0
	var best_idx: int = (from_idx + 1) % rooms.size()
	for i: int in range(rooms.size()):
		if i == from_idx:
			continue
		var c: Vector2i = rooms[i].position + Vector2i(rooms[i].size.x / 2, rooms[i].size.y / 2)
		var d: float = float(from_center.distance_to(c))
		if d > best_dist:
			best_dist = d
			best_idx  = i
	return best_idx


static func _second_farthest_room(rooms: Array[Rect2i], from_idx: int, exclude_idx: int) -> int:
	var from_center: Vector2i = rooms[from_idx].position + Vector2i(rooms[from_idx].size.x / 2, rooms[from_idx].size.y / 2)
	var best_dist: float = 0.0
	var best_idx: int = -1
	for i: int in range(rooms.size()):
		if i == from_idx or i == exclude_idx:
			continue
		var c: Vector2i = rooms[i].position + Vector2i(rooms[i].size.x / 2, rooms[i].size.y / 2)
		var d: float = float(from_center.distance_to(c))
		if d > best_dist:
			best_dist = d
			best_idx  = i
	if best_idx == -1:
		# Fewer than 3 rooms: exit falls back to boss room
		best_idx = exclude_idx
	return best_idx
