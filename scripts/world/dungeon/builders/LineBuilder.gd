class_name LineBuilder
## [dungeon-redesign C.3] Builder LINEARE (snake) per tower/crypt: una catena di
## stanze che serpeggia attraverso la griglia di macro-celle (boustrophedon).
## entrance al primo capo, exit all'ultimo, boss appena prima dell'exit → discesa
## lineare. Niente loop. Riusa gli helper di placement di `LoopBuilder`.
## Stessa interfaccia: build(rng, bounds, params) -> {rooms, connections, role_to_room_id}.


static func build(rng: RandomNumberGenerator, bounds: Vector2i, params: Dictionary) -> Dictionary:
	var w: int = bounds.x
	var h: int = bounds.y
	var room_min: int = int(params.get("room_min", 4))

	var cols: int = clampi(int(float(w) / 20.0), 3, 6)
	var rows: int = clampi(int(float(h) / 18.0), 3, 5)
	var cw: int = int(float(w) / float(cols))
	var ch: int = int(float(h) / float(rows))

	# Ordine a serpentina (riga 0 →, riga 1 ←, …): celle consecutive sempre adiacenti.
	var order: Array[Vector2i] = []
	for y: int in range(rows):
		if y % 2 == 0:
			for x: int in range(cols):
				order.append(Vector2i(x, y))
		else:
			for x: int in range(cols - 1, -1, -1):
				order.append(Vector2i(x, y))

	var rooms: Array[DungeonRoom] = []
	for gc: Vector2i in order:
		var rid: int = rooms.size()
		rooms.append(DungeonRoom.new(rid, LoopBuilder._room_in_cell(rng, gc, cw, ch, room_min, w, h)))

	var connections: Array[DungeonConnection] = []
	for i: int in range(rooms.size() - 1):
		LoopBuilder._connect(rooms, connections, i, i + 1)

	var entrance_idx: int = 0
	var exit_idx: int = rooms.size() - 1
	var boss_idx: int = rooms.size() - 2
	if boss_idx <= entrance_idx or boss_idx == exit_idx:
		boss_idx = clampi(rooms.size() / 2, 0, rooms.size() - 1)

	rooms[entrance_idx].role = "entrance"; rooms[entrance_idx].type = DungeonRoom.Type.ENTRANCE
	rooms[exit_idx].role     = "exit";     rooms[exit_idx].type     = DungeonRoom.Type.EXIT
	rooms[boss_idx].role     = "boss";     rooms[boss_idx].type     = DungeonRoom.Type.BOSS

	return {
		"rooms":           rooms,
		"connections":     connections,
		"role_to_room_id": {"entrance": entrance_idx, "boss": boss_idx, "exit": exit_idx},
	}
