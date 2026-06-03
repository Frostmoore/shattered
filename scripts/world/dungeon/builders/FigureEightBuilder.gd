class_name FigureEightBuilder
## [dungeon-redesign F.2] Topologia a "8": DUE anelli (loop) impilati verticalmente,
## connessi da una sola "vita" (un bridge centrale). Riusa la macchina a griglia di
## LoopBuilder (`_room_in_cell`/`_connect`/`_adjacent_placed`/`_pick_boss`/`_shuffle`)
## → stanze in macro-celle disgiunte = nessuna sovrapposizione per costruzione.
##
## Le due metà usano righe disgiunte ([0,midR) e [midR,rows)) → anelli disgiunti;
## il bridge (porta NORMALE) è l'unico collegamento → sta sulla critical path, ma
## non è locked/secret (compatibile con l'anti-softlock; vault/segrete vanno sulle
## foglie dei branch, mai sul bridge).
##
## Stessa interfaccia degli altri builder:
##   build(rng, bounds, params) -> {rooms, connections, role_to_room_id}

static func build(rng: RandomNumberGenerator, bounds: Vector2i, params: Dictionary) -> Dictionary:
	var w: int = bounds.x
	var h: int = bounds.y
	var room_min: int = int(params.get("room_min", 4))

	var cols: int = clampi(int(float(w) / 20.0), 3, 5)
	var rows: int = clampi(int(float(h) / 15.0), 4, 6)   # ≥4: due anelli da ≥2 righe
	var cw: int = int(float(w) / float(cols))
	var ch: int = int(float(h) / float(rows))
	var mid_r: int = rows / 2                              # top:[0,mid_r) bottom:[mid_r,rows)

	var rooms: Array[DungeonRoom] = []
	var connections: Array[DungeonConnection] = []
	var cell_to_room: Dictionary = {}

	# ── Due anelli (superiore + inferiore) ────────────────────────────────────
	var top_ids: Array[int] = _place_ring(rng, rooms, connections, cell_to_room, _sub_ring(cols, 0, mid_r), cw, ch, room_min, w, h)
	var bot_ids: Array[int] = _place_ring(rng, rooms, connections, cell_to_room, _sub_ring(cols, mid_r, rows), cw, ch, room_min, w, h)

	# ── Vita dell'8: bridge centrale fra le due metà ──────────────────────────
	var cx: int = cols / 2
	var a: int = int(cell_to_room.get(Vector2i(cx, mid_r - 1), top_ids[0]))
	var b: int = int(cell_to_room.get(Vector2i(cx, mid_r), bot_ids[0]))
	LoopBuilder._connect(rooms, connections, a, b)

	# ── Branch dalle celle interne di ciascuna metà ───────────────────────────
	var interior: Array = _interior_cells(cols, 0, mid_r)
	interior.append_array(_interior_cells(cols, mid_r, rows))
	LoopBuilder._shuffle(rng, interior)
	var n_branch: int = 0
	if interior.size() > 0:
		n_branch = rng.randi_range(int(ceil(float(interior.size()) * 0.4)), interior.size())
	for k: int in range(n_branch):
		var gc: Vector2i = interior[k] as Vector2i
		var rid: int = rooms.size()
		rooms.append(DungeonRoom.new(rid, LoopBuilder._room_in_cell(rng, gc, cw, ch, room_min, w, h)))
		cell_to_room[gc] = rid
		var nb: int = LoopBuilder._adjacent_placed(gc, cell_to_room)
		LoopBuilder._connect(rooms, connections, rid, nb if nb >= 0 else top_ids[0])

	# ── Ruoli: entrance nel loop superiore, exit nell'inferiore (capi opposti) ─
	var entrance_idx: int = top_ids[0]
	var exit_idx: int = bot_ids[bot_ids.size() / 2]
	var boss_idx: int = LoopBuilder._pick_boss(rooms, entrance_idx, exit_idx)

	rooms[entrance_idx].role = "entrance"; rooms[entrance_idx].type = DungeonRoom.Type.ENTRANCE
	rooms[exit_idx].role     = "exit";     rooms[exit_idx].type     = DungeonRoom.Type.EXIT
	rooms[boss_idx].role     = "boss";     rooms[boss_idx].type     = DungeonRoom.Type.BOSS

	return {
		"rooms":           rooms,
		"connections":     connections,
		"role_to_room_id": {"entrance": entrance_idx, "boss": boss_idx, "exit": exit_idx},
	}


# ── Helpers ───────────────────────────────────────────────────────────────────

## Celle di bordo del sotto-rettangolo [row_start, row_end) × [0, cols), in ordine ciclico.
static func _sub_ring(cols: int, row_start: int, row_end: int) -> Array:
	var out: Array = []
	for x: int in range(cols):
		out.append(Vector2i(x, row_start))
	for y: int in range(row_start + 1, row_end):
		out.append(Vector2i(cols - 1, y))
	for x: int in range(cols - 2, -1, -1):
		out.append(Vector2i(x, row_end - 1))
	for y: int in range(row_end - 2, row_start, -1):
		out.append(Vector2i(0, y))
	return out


## Celle interne (non di bordo) del sotto-rettangolo [row_start, row_end) × [0, cols).
static func _interior_cells(cols: int, row_start: int, row_end: int) -> Array:
	var out: Array = []
	for y: int in range(row_start + 1, row_end - 1):
		for x: int in range(1, cols - 1):
			out.append(Vector2i(x, y))
	return out


## Piazza le stanze di un anello (celle disgiunte) e le connette in ciclo chiuso.
static func _place_ring(rng: RandomNumberGenerator, rooms: Array[DungeonRoom], connections: Array[DungeonConnection], cell_to_room: Dictionary, ring: Array, cw: int, ch: int, room_min: int, w: int, h: int) -> Array[int]:
	var ids: Array[int] = []
	for gc_v: Variant in ring:
		var gc: Vector2i = gc_v as Vector2i
		if cell_to_room.has(gc):
			ids.append(int(cell_to_room[gc]))
			continue
		var rid: int = rooms.size()
		rooms.append(DungeonRoom.new(rid, LoopBuilder._room_in_cell(rng, gc, cw, ch, room_min, w, h)))
		cell_to_room[gc] = rid
		ids.append(rid)
	for i: int in range(ids.size()):
		LoopBuilder._connect(rooms, connections, ids[i], ids[(i + 1) % ids.size()])
	return ids
