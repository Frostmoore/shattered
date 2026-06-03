class_name LoopBuilder
## [dungeon-redesign B.2] Builder a topologia ad ANELLO (loop) + branch.
##
## Approccio a griglia di macro-celle: ogni stanza vive in una cella disgiunta
## → nessuna sovrapposizione per costruzione. Le celle di bordo formano un
## **anello** (il main path ciclico); le celle interne ospitano i **branch**.
## Entrance e exit ai capi opposti dell'anello; boss su una foglia (branch) o,
## in mancanza, su una stanza dell'anello lontana dall'entrance.
##
## Stessa interfaccia di BspBuilder:
##   build(rng, bounds, params) -> {rooms, connections, role_to_room_id}
## NON scava (lo fa il BasePainter dalle connessioni). `id` = indice nell'array.


static func build(rng: RandomNumberGenerator, bounds: Vector2i, params: Dictionary) -> Dictionary:
	var w: int = bounds.x
	var h: int = bounds.y
	var room_min: int = int(params.get("room_min", 4))

	var cols: int = clampi(int(float(w) / 20.0), 3, 6)
	var rows: int = clampi(int(float(h) / 18.0), 3, 5)
	var cw: int = int(float(w) / float(cols))
	var ch: int = int(float(h) / float(rows))

	var rooms: Array[DungeonRoom] = []
	var connections: Array[DungeonConnection] = []
	var cell_to_room: Dictionary = {}   # Vector2i(grid) → room id

	# ── Anello: celle di bordo in ordine ciclico ──────────────────────────────
	var ring_cells: Array = _ring_cells(cols, rows)
	var ring_ids: Array[int] = []
	for gc_v: Variant in ring_cells:
		var gc: Vector2i = gc_v as Vector2i
		var rid: int = rooms.size()
		rooms.append(DungeonRoom.new(rid, _room_in_cell(rng, gc, cw, ch, room_min, w, h)))
		cell_to_room[gc] = rid
		ring_ids.append(rid)

	# Connetti consecutivi → ciclo chiuso.
	for i: int in range(ring_ids.size()):
		_connect(rooms, connections, ring_ids[i], ring_ids[(i + 1) % ring_ids.size()])

	# ── Branch: sottoinsieme delle celle interne, connesse a una cella adiacente ─
	var interior: Array = _interior_cells(cols, rows)
	_shuffle(rng, interior)
	var n_branch: int = 0
	if interior.size() > 0:
		n_branch = rng.randi_range(int(ceil(float(interior.size()) * 0.5)), interior.size())
	for k: int in range(n_branch):
		var gc: Vector2i = interior[k] as Vector2i
		var rid: int = rooms.size()
		rooms.append(DungeonRoom.new(rid, _room_in_cell(rng, gc, cw, ch, room_min, w, h)))
		cell_to_room[gc] = rid
		var nb: int = _adjacent_placed(gc, cell_to_room)
		_connect(rooms, connections, rid, nb if nb >= 0 else ring_ids[0])

	# ── Ruoli ─────────────────────────────────────────────────────────────────
	var entrance_idx: int = ring_ids[0]
	var exit_idx: int = ring_ids[ring_ids.size() / 2]
	var boss_idx: int = _pick_boss(rooms, entrance_idx, exit_idx)

	rooms[entrance_idx].role = "entrance"; rooms[entrance_idx].type = DungeonRoom.Type.ENTRANCE
	rooms[exit_idx].role     = "exit";     rooms[exit_idx].type     = DungeonRoom.Type.EXIT
	rooms[boss_idx].role     = "boss";     rooms[boss_idx].type     = DungeonRoom.Type.BOSS

	return {
		"rooms":           rooms,
		"connections":     connections,
		"role_to_room_id": {"entrance": entrance_idx, "boss": boss_idx, "exit": exit_idx},
	}


# ── Helpers ───────────────────────────────────────────────────────────────────

## Celle di bordo in ordine ciclico orario (top → right → bottom → left).
static func _ring_cells(cols: int, rows: int) -> Array:
	var out: Array = []
	for x: int in range(cols):
		out.append(Vector2i(x, 0))
	for y: int in range(1, rows):
		out.append(Vector2i(cols - 1, y))
	for x: int in range(cols - 2, -1, -1):
		out.append(Vector2i(x, rows - 1))
	for y: int in range(rows - 2, 0, -1):
		out.append(Vector2i(0, y))
	return out


static func _interior_cells(cols: int, rows: int) -> Array:
	var out: Array = []
	for y: int in range(1, rows - 1):
		for x: int in range(1, cols - 1):
			out.append(Vector2i(x, y))
	return out


## Rettangolo-stanza dentro la macro-cella, con margine ≥1 (celle disgiunte →
## stanze mai sovrapposte) e dentro i bordi mappa [1, w-2]×[1, h-2].
static func _room_in_cell(rng: RandomNumberGenerator, gc: Vector2i, cw: int, ch: int, room_min: int, w: int, h: int) -> Rect2i:
	var x0: int = gc.x * cw
	var y0: int = gc.y * ch
	var bx0: int = maxi(x0 + 1, 1)
	var by0: int = maxi(y0 + 1, 1)
	var bx1: int = mini(x0 + cw - 1, w - 2)   # ultima colonna usabile (inclusa)
	var by1: int = mini(y0 + ch - 1, h - 2)
	var box_w: int = bx1 - bx0 + 1
	var box_h: int = by1 - by0 + 1
	if box_w < 2 or box_h < 2:
		return Rect2i(bx0, by0, maxi(1, box_w), maxi(1, box_h))
	var lo_w: int = clampi(room_min - 1, 2, box_w)
	var lo_h: int = clampi(room_min - 1, 2, box_h)
	var rw: int = rng.randi_range(lo_w, box_w)
	var rh: int = rng.randi_range(lo_h, box_h)
	var rx: int = bx0 + rng.randi_range(0, box_w - rw)
	var ry: int = by0 + rng.randi_range(0, box_h - rh)
	return Rect2i(rx, ry, rw, rh)


static func _connect(rooms: Array[DungeonRoom], connections: Array[DungeonConnection], a: int, b: int) -> void:
	if a == b or a < 0 or b < 0:
		return
	if rooms[a].neighbour_ids.has(b):
		return
	connections.append(DungeonConnection.new(a, b))
	rooms[a].neighbour_ids.append(b)
	rooms[b].neighbour_ids.append(a)


## Restituisce l'id di una stanza già piazzata in una cella adiacente (4-dir), o -1.
static func _adjacent_placed(gc: Vector2i, cell_to_room: Dictionary) -> int:
	for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var n: Vector2i = gc + d
		if cell_to_room.has(n):
			return int(cell_to_room[n])
	return -1


## Boss: preferisci una foglia (1 connessione) non entrance/exit, la più lontana
## dall'entrance; altrimenti la stanza non entrance/exit più lontana.
static func _pick_boss(rooms: Array[DungeonRoom], entrance_idx: int, exit_idx: int) -> int:
	var ec: Vector2i = rooms[entrance_idx].center()
	var best_leaf: int = -1
	var best_leaf_d: float = -1.0
	var best_any: int = -1
	var best_any_d: float = -1.0
	for r: DungeonRoom in rooms:
		if r.id == entrance_idx or r.id == exit_idx:
			continue
		var d: float = float(ec.distance_to(r.center()))
		if d > best_any_d:
			best_any_d = d
			best_any = r.id
		if r.neighbour_ids.size() <= 1 and d > best_leaf_d:
			best_leaf_d = d
			best_leaf = r.id
	if best_leaf >= 0:
		return best_leaf
	if best_any >= 0:
		return best_any
	return exit_idx   # fallback estremo (pochissime stanze)


static func _shuffle(rng: RandomNumberGenerator, arr: Array) -> void:
	for i: int in range(arr.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp: Variant = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp
