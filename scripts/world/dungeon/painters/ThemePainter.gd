class_name ThemePainter
## [dungeon-redesign C] Riempie `MapData.tile_layers` (base + overlay) col
## vocabolario City Builder, secondo il tema. Cosmetico per pavimenti/decor;
## le voragini (chasm) e i muri interni sono BLOCCANTI → aggiunti a `data.walls`.
##
## [C-refine 2] Acqua e vegetazione usano l'algoritmo PATCH di Shattered Pixel
## Dungeon (noise seeding + N passi di cellular-automata "majority smoothing"):
## fonde le celle isolate in BLOB connessi organici; la variante (look) di ogni
## cella dipende dai vicini nel blob → gradiente profondo/basso (acqua) e
## fitto/rado (vegetazione), come l'HIGH_GRASS di SPD.
##
## [C-refine 3] (feedback in-game #3) acqua/chasm erano troppo rari/sparsi:
##  • TUTTI i temi hanno acqua e una probabilità di chasm (anche tower);
##  • fill più alti + smoothing alto → blob più ampi e coesi (meno "sparso");
##  • chasm più frequente, su stanze anche MEDIE (≥6×6, fallback ≥5×5), 1-3 pit;
##  • NUOVO: muri interni "non portanti" — divisori con UN varco che separano la
##    stanza per renderla più difficile (connettività garantita da check locale).
## Valori sempre ≤255 (categoria ≤15).

const CAT_VINE := 10
const CAT_WATER := 13
const CAT_CHASM := 7


# tema → palette + parametri patch.
#   floor/wall = liste [cat,var] (primo = primario, _pick_opt sceglie).
#   *_fill = frazione di pavimento coperta dal blob; *_smooth = passi di clustering
#   (più alto = blob più grandi/coesi). debris_* = scatter leggero. chasm = prob. pit.
static func _theme(theme_id: String) -> Dictionary:
	match theme_id:
		"cave":
			return {
				"floor": [[0, 0], [0, 4]], "wall": [[1, 3], [1, 1]],
				"water_fill": 0.28, "water_smooth": 5,
				"vine_fill": 0.22, "vine_smooth": 5,
				"debris_cat": 11, "debris_density": 0.04, "chasm": 0.90,
			}
		"crypt":
			return {
				"floor": [[0, 1], [0, 4]], "wall": [[1, 2]],
				"water_fill": 0.14, "water_smooth": 5,
				"vine_fill": 0.16, "vine_smooth": 5,
				"debris_cat": 12, "debris_density": 0.07, "chasm": 0.75,
			}
		"ruin":
			return {
				"floor": [[0, 2], [0, 0]], "wall": [[1, 1], [2, 0]],
				"water_fill": 0.20, "water_smooth": 5,
				"vine_fill": 0.30, "vine_smooth": 4,
				"debris_cat": 11, "debris_density": 0.06, "chasm": 0.60,
			}
		"tower":
			return {
				"floor": [[0, 1]], "wall": [[1, 0]],
				"water_fill": 0.10, "water_smooth": 5,
				"vine_fill": 0.12, "vine_smooth": 5,
				"debris_cat": 15, "debris_density": 0.04, "chasm": 0.30,
			}
		_:
			return {
				"floor": [[0, 1]], "wall": [[1, 0]],
				"water_fill": 0.10, "water_smooth": 5,
				"vine_fill": 0.10, "vine_smooth": 5,
				"debris_cat": 11, "debris_density": 0.04, "chasm": 0.25,
			}


static func paint(rng: RandomNumberGenerator, data: MapData, theme_id: String, rooms: Array[DungeonRoom], feeling: String = "") -> void:
	var w: int = data.width
	var h: int = data.height
	var n: int = w * h
	var th: Dictionary = _theme(theme_id)
	# [D.2] il level feeling modula acqua/vegetazione/voragine.
	th["water_fill"] = float(th["water_fill"]) * DungeonFeeling.water_mult(feeling)
	th["vine_fill"]  = float(th["vine_fill"]) * DungeonFeeling.vine_mult(feeling)
	th["chasm"]      = clampf(float(th["chasm"]) + DungeonFeeling.chasm_bonus(feeling), 0.0, 1.0)
	var floor_opts: Array = th["floor"] as Array
	var wall_opts: Array = th["wall"] as Array

	var blocked: Dictionary = {}
	for wpos: Vector2i in data.walls:
		blocked[wpos] = true

	# scale: sempre pulite (no overlay sopra). Le entità (casse/nemici) NON sono
	# escluse dall'overlay perché renderizzano SOPRA (z-index).
	var stairs: Dictionary = {}
	for t: Dictionary in data.transitions:
		var tp: Variant = t.get("position")
		if tp is Vector2i:
			stairs[tp as Vector2i] = true
	# occ = scale + entità (per chasm: non si scava sotto a cassa/nemico/porta).
	var occ: Dictionary = stairs.duplicate()
	for ent: Dictionary in data.entity_defs:
		var ep: Dictionary = ent.get("pos", {}) as Dictionary
		occ[Vector2i(int(ep.get("x", -1)), int(ep.get("y", -1)))] = true
	# protected = occ + i 4-vicini (per i muri interni: non sigillare porte/scale).
	var protected: Dictionary = occ.duplicate()
	for k: Vector2i in occ.keys():
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			protected[k + d] = true

	var base: PackedByteArray = PackedByteArray()
	base.resize(n)
	var overlay: PackedByteArray = PackedByteArray()
	overlay.resize(n)

	# 1) terreno base: muro o pavimento (varianti per non essere "tutto grigio").
	for y: int in range(h):
		for x: int in range(w):
			var idx: int = y * w + x
			if blocked.has(Vector2i(x, y)):
				var wo: Array = _pick_opt(rng, wall_opts)
				base[idx] = int(wo[0]) * 16 + int(wo[1])
			else:
				var fo: Array = _pick_opt(rng, floor_opts)
				base[idx] = int(fo[0]) * 16 + int(fo[1])

	var used: Dictionary = {}   # stanze già usate per chasm / muri interni (non condividerle)

	# 2) VORAGINI — blob bloccanti irregolari in 1-3 stanze grandi/medie, inset.
	if float(th["chasm"]) > 0.0 and rng.randf() < float(th["chasm"]):
		_carve_chasm(rng, data, rooms, base, overlay, blocked, occ, used)
		if rng.randf() < 0.6:
			_carve_chasm(rng, data, rooms, base, overlay, blocked, occ, used)
		if rng.randf() < 0.3:
			_carve_chasm(rng, data, rooms, base, overlay, blocked, occ, used)

	# 3) MURI INTERNI "non portanti" — divisori con un varco (connettività garantita).
	_add_interior_walls(rng, data, rooms, base, blocked, protected, wall_opts, used)

	# 4) ACQUA — blob organici (patch SPD), variante = profondità (vicini).
	if float(th["water_fill"]) > 0.0:
		var lake: PackedByteArray = _patch(rng, w, h, float(th["water_fill"]), int(th["water_smooth"]))
		_apply_blob(lake, overlay, blocked, stairs, w, h, CAT_WATER, 7, 4)

	# 5) VEGETAZIONE / rampicanti — blob organici, variante = densità (vicini).
	if float(th["vine_fill"]) > 0.0:
		var veg: PackedByteArray = _patch(rng, w, h, float(th["vine_fill"]), int(th["vine_smooth"]))
		_apply_blob(veg, overlay, blocked, stairs, w, h, CAT_VINE, 6, 3)

	# 6) DETRITI (ossa/macerie/cenere) — scatter leggero su pavimento nudo.
	var debris_cat: int = int(th["debris_cat"])
	var debris_density: float = float(th["debris_density"])
	if debris_cat >= 0 and debris_density > 0.0:
		for y: int in range(h):
			for x: int in range(w):
				var idx: int = y * w + x
				var p := Vector2i(x, y)
				if blocked.has(p) or stairs.has(p) or overlay[idx] != 0:
					continue
				if rng.randf() < debris_density:
					overlay[idx] = debris_cat * 16 + rng.randi_range(0, 2)

	data.tile_layers = [base, overlay]


## Applica un blob (patch booleano) come overlay `cat`, variante per vicini-8 nel
## blob: ≥hi → 0 (profonda/fitta), ≥mid → 1, altrimenti 2 (bassa/rada). Solo su
## pavimento, non sopra le scale, non sovrascrive overlay esistente (acqua > veg).
static func _apply_blob(patch: PackedByteArray, overlay: PackedByteArray, blocked: Dictionary, stairs: Dictionary, w: int, h: int, cat: int, hi: int, mid: int) -> void:
	for y: int in range(h):
		for x: int in range(w):
			var idx: int = y * w + x
			if patch[idx] == 0:
				continue
			var p := Vector2i(x, y)
			if blocked.has(p) or stairs.has(p) or overlay[idx] != 0:
				continue
			var cnt: int = _neighbours8(patch, x, y, w, h)
			var variant: int = 0 if cnt >= hi else (1 if cnt >= mid else 2)
			overlay[idx] = cat * 16 + variant


## Conta i vicini-8 ON nel patch (per il gradiente di variante).
static func _neighbours8(patch: PackedByteArray, x: int, y: int, w: int, h: int) -> int:
	var c: int = 0
	for dy: int in range(-1, 2):
		for dx: int in range(-1, 2):
			if dx == 0 and dy == 0:
				continue
			var nx: int = x + dx
			var ny: int = y + dy
			if nx < 0 or nx >= w or ny < 0 or ny >= h:
				continue
			if patch[ny * w + nx] == 1:
				c += 1
	return c


## Port fedele di Shattered Pixel Dungeon `Patch.generate(w,h,fill,clustering,true)`:
## seeding random a `fill`, poi `clustering` passi di majority-smoothing 3×3
## (cella ON se 2*count ≥ neighbours, sé inclusa), infine forza la copertura totale
## verso `fill` crescendo/restringendo i blob esistenti. Output: PackedByteArray 0/1.
static func _patch(rng: RandomNumberGenerator, w: int, h: int, fill: float, clustering: int) -> PackedByteArray:
	var length: int = w * h
	var off: PackedByteArray = PackedByteArray()
	off.resize(length)
	var target_on: int = roundi(float(length) * fill)
	var f: float = fill
	if clustering > 0:
		f += (0.5 - f) * 0.5
	for i: int in range(length):
		off[i] = 1 if rng.randf() < f else 0

	for _pass: int in range(clustering):
		var nxt: PackedByteArray = PackedByteArray()
		nxt.resize(length)
		for y: int in range(h):
			for x: int in range(w):
				var pos: int = x + y * w
				var count: int = 0
				var neigh: int = 0
				if y > 0:
					if x > 0:
						count += off[pos - w - 1]
						neigh += 1
					count += off[pos - w]
					neigh += 1
					if x < w - 1:
						count += off[pos - w + 1]
						neigh += 1
				if x > 0:
					count += off[pos - 1]
					neigh += 1
				count += off[pos]
				neigh += 1
				if x < w - 1:
					count += off[pos + 1]
					neigh += 1
				if y < h - 1:
					if x > 0:
						count += off[pos + w - 1]
						neigh += 1
					count += off[pos + w]
					neigh += 1
					if x < w - 1:
						count += off[pos + w + 1]
						neigh += 1
				nxt[pos] = 1 if (2 * count >= neigh) else 0
		off = nxt

	if mini(w, h) > 2:
		var on_count: int = 0
		for i: int in range(length):
			on_count += off[i]
		var diff: int = on_count - target_on
		var growing: bool = diff < 0
		var gval: int = 1 if growing else 0
		var offsets: Array[int] = [-w - 1, -w, -w + 1, -1, 0, 1, w - 1, w, w + 1]
		var guard: int = 0
		var max_guard: int = length * 4
		while diff != 0 and guard < max_guard:
			guard += 1
			var cell: int = rng.randi_range(1, w - 2) + rng.randi_range(1, h - 2) * w
			var tries: int = 0
			while off[cell] != gval and tries * 10 < length:
				cell = rng.randi_range(1, w - 2) + rng.randi_range(1, h - 2) * w
				tries += 1
			for o: int in offsets:
				if diff == 0:
					break
				var c2: int = cell + o
				if off[c2] != gval:
					off[c2] = gval
					diff += 1 if growing else -1
	return off


## Sceglie un'opzione [cat,var] dalla lista: primaria 78%, altrimenti random.
static func _pick_opt(rng: RandomNumberGenerator, opts: Array) -> Array:
	if opts.size() <= 1 or rng.randf() < 0.78:
		return opts[0] as Array
	return opts[rng.randi_range(1, opts.size() - 1)] as Array


## Scava una voragine ORGANICA (cat 7, bloccante) dentro UNA stanza grande/media non
## critica: blob irregolare (patch) confinato a una regione inset di 2 dai bordi —
## così resta SEMPRE una cornice percorribile di 2 celle tutt'attorno e niente si
## disconnette. Salta celle con entità/scale. Marca il bordo (rim, variante 1).
static func _carve_chasm(rng: RandomNumberGenerator, data: MapData, rooms: Array[DungeonRoom], base: PackedByteArray, overlay: PackedByteArray, blocked: Dictionary, occ: Dictionary, used: Dictionary) -> void:
	var cands: Array[DungeonRoom] = _chasm_cands(rooms, used, 6)
	if cands.is_empty():
		cands = _chasm_cands(rooms, used, 5)
	if cands.is_empty():
		return
	var room: DungeonRoom = cands[rng.randi_range(0, cands.size() - 1)]
	used[room.id] = true

	var rect: Rect2i = room.rect
	var inset: int = 2
	var rw: int = rect.size.x - inset * 2
	var rh: int = rect.size.y - inset * 2
	if rw < 2 or rh < 2:
		return
	var rx: int = rect.position.x + inset
	var ry: int = rect.position.y + inset

	# Fossa SOLIDA: ellisse piena dentro la regione inset → area connessa con
	# "nero al centro + bordo" (l'autotile sceglie i tile dai vicini). NIENTE patch
	# sparso (dava celle isolate → tile 1×1). La cornice inset di 2 resta percorribile.
	var ax: float = float(rw) / 2.0
	var ay: float = float(rh) / 2.0
	var carved: Dictionary = {}
	for yy: int in range(rh):
		for xx: int in range(rw):
			var nx: float = (float(xx) + 0.5 - ax) / ax
			var ny: float = (float(yy) + 0.5 - ay) / ay
			if nx * nx + ny * ny > 1.0:
				continue   # fuori dall'ellisse
			var p := Vector2i(rx + xx, ry + yy)
			if occ.has(p) or blocked.has(p):
				continue
			carved[p] = true
	if carved.is_empty():
		return

	for p: Vector2i in carved:
		data.walls.append(p)
		blocked[p] = true
		base[p.y * data.width + p.x] = CAT_CHASM * 16   # cat 7 (l'autotile fa bordo/centro)
		overlay[p.y * data.width + p.x] = 0


static func _chasm_cands(rooms: Array[DungeonRoom], used: Dictionary, min_dim: int) -> Array[DungeonRoom]:
	var cands: Array[DungeonRoom] = []
	for r: DungeonRoom in rooms:
		if used.has(r.id):
			continue
		if r.role != "entrance" and r.role != "boss" and r.role != "exit" and r.rect.size.x >= min_dim and r.rect.size.y >= min_dim:
			cands.append(r)
	return cands


## Aggiunge muri interni "non portanti" alle stanze standard: un divisore lineare
## (orizzontale o verticale) che attraversa la stanza lasciando UN varco → separa
## la stanza in due ambienti per renderla più difficile. Salta porte/scale/entità
## (e i loro vicini) così non sigilla nessun accesso, e verifica con una BFS locale
## che l'interno resti connesso PRIMA di confermare (sicuro per costruzione).
static func _add_interior_walls(rng: RandomNumberGenerator, data: MapData, rooms: Array[DungeonRoom], base: PackedByteArray, blocked: Dictionary, protected: Dictionary, wall_opts: Array, used: Dictionary) -> void:
	var w: int = data.width
	for room: DungeonRoom in rooms:
		if used.has(room.id):
			continue
		if room.role == "entrance" or room.role == "boss" or room.role == "exit":
			continue
		var rect: Rect2i = room.rect
		var ix0: int = rect.position.x + 1
		var iy0: int = rect.position.y + 1
		var ix1: int = rect.position.x + rect.size.x - 2
		var iy1: int = rect.position.y + rect.size.y - 2
		var iw: int = ix1 - ix0 + 1
		var ih: int = iy1 - iy0 + 1
		if iw < 4 and ih < 4:
			continue
		if rng.randf() > 0.5:
			continue

		# orientamento: serve dimensione ≥4 per lasciare ≥1 cella per lato + linea.
		var can_h: bool = ih >= 4
		var can_v: bool = iw >= 4
		var horizontal: bool
		if can_h and can_v:
			horizontal = rng.randf() < 0.5
		else:
			horizontal = can_h

		# celle candidate del divisore (con UN varco), saltando le protette.
		var cells: Array[Vector2i] = []
		var gap_w: int = rng.randi_range(1, 2)
		if horizontal:
			var my: int = rng.randi_range(iy0 + 1, iy1 - 1)
			var gx: int = rng.randi_range(ix0, max(ix0, ix1 - gap_w + 1))
			for x: int in range(ix0, ix1 + 1):
				if x >= gx and x < gx + gap_w:
					continue
				var p := Vector2i(x, my)
				if protected.has(p) or blocked.has(p):
					continue
				cells.append(p)
		else:
			var cx: int = rng.randi_range(ix0 + 1, ix1 - 1)
			var gy: int = rng.randi_range(iy0, max(iy0, iy1 - gap_w + 1))
			for y: int in range(iy0, iy1 + 1):
				if y >= gy and y < gy + gap_w:
					continue
				var p := Vector2i(cx, y)
				if protected.has(p) or blocked.has(p):
					continue
				cells.append(p)

		if cells.size() < 2:
			continue

		# check connettività locale: simula i muri e verifica che l'interno resti 1 componente.
		var sim: Dictionary = {}
		for c: Vector2i in cells:
			sim[c] = true
		if not _interior_connected(rect, blocked, sim):
			continue

		# commit
		for c: Vector2i in cells:
			data.walls.append(c)
			blocked[c] = true
			var wo: Array = _pick_opt(rng, wall_opts)
			base[c.y * w + c.x] = int(wo[0]) * 16 + int(wo[1])
		used[room.id] = true


## BFS locale: le celle-pavimento interne alla stanza (escludendo `blocked` ed
## `extra` muri simulati) formano una sola componente connessa? (4-dir).
static func _interior_connected(rect: Rect2i, blocked: Dictionary, extra: Dictionary) -> bool:
	var ix0: int = rect.position.x + 1
	var iy0: int = rect.position.y + 1
	var ix1: int = rect.position.x + rect.size.x - 2
	var iy1: int = rect.position.y + rect.size.y - 2
	var free: Dictionary = {}
	var start: Vector2i = Vector2i(-1, -1)
	for y: int in range(iy0, iy1 + 1):
		for x: int in range(ix0, ix1 + 1):
			var p := Vector2i(x, y)
			if blocked.has(p) or extra.has(p):
				continue
			free[p] = true
			if start.x < 0:
				start = p
	if free.is_empty():
		return true
	var seen: Dictionary = {start: true}
	var stack: Array[Vector2i] = [start]
	while not stack.is_empty():
		var cur: Vector2i = stack.pop_back()
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nb: Vector2i = cur + d
			if seen.has(nb) or not free.has(nb):
				continue
			seen[nb] = true
			stack.append(nb)
	return seen.size() == free.size()
