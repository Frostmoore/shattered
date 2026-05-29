extends Node
# WorldGenerator v2: 400×400, Priority-Flood drainage, flow-accumulation rivers,
# multi-blob shape, multi-ridge elevation. See .claude/plan_worldgen_v2.md.

signal progress_updated(label: String, fraction: float)
signal generation_finished()

const _OvConsts = preload("res://scripts/world/OverworldConstants.gd")
const _SiteCls  = preload("res://scripts/world/Site.gd")

# ── Seeds per fase (XOR con world_seed per determinismo) ─────────────────────
const SEED_SHAPE:   int = 0x5DA0_5E01
const SEED_ELEV:    int = 0xE1E0_AC30
const SEED_PFLOOD:  int = 0x91FE_2503
const SEED_RIVERS:  int = 0x77BB_FE05
const SEED_MOIST:   int = 0x5021_91A5
const SEED_POWERS:  int = 0xC0E0_25D1
const SEED_SITES:   int = 0xA0C0_E351
const SEED_ROADS:   int = 0x20AD_5CD2

# ── Parametri generali ────────────────────────────────────────────────────────
# [redesign-v2 Fase 16g] Counters scalati 1.78× per mappa 400×400 (vs 300×300).
# Cities restano 4 (signorie fisse). MIN_SITE_DIST aumentato per spread reale.
const N_POWER_CENTERS:     int = 4
const N_SETTLEMENTS:       int = 36
const N_DUNGEON_ENTRANCES: int = 33
const N_WILD_SITES:        int = 40
const MIN_SITE_DIST:       int = 20
const MIN_CITY_DIST:       int = 90
# [redesign-v2 Fase 16i] Settlements/wild/dungeon devono stare almeno questo
# range dai power center (capitali) per non sembrare loro sobborghi.
const MIN_SETTLEMENT_FROM_CITY: int = 30

# ── Shape v2 ─────────────────────────────────────────────────────────────────
const N_BLOBS_MIN:          int   = 2
const N_BLOBS_MAX:          int   = 4
const BLOB_RADIUS_MIN_FRAC: float = 0.20
const BLOB_RADIUS_MAX_FRAC: float = 0.35
const ISLAND_BLOB_CHANCE:   float = 0.40
const ISLAND_RADIUS_MIN:    float = 0.05
const ISLAND_RADIUS_MAX:    float = 0.10
const WARP_AMPLITUDE:       float = 25.0
const DETAIL_NOISE_AMP:     float = 0.30

# ── Elevation v2 ─────────────────────────────────────────────────────────────
# [redesign-v2 Fase 16g] Più ridges, bonus più alto → più area montagna/peak.
const N_RIDGES_MIN:           int   = 3
const N_RIDGES_MAX:           int   = 5
const RIDGE_INFLUENCE_RADIUS: float = 30.0
const RIDGE_BONUS_WEIGHT:     float = 0.70
const BASE_ELEV:              float = 0.20
const COAST_ELEV_CAP:         float = 0.12
# [redesign-v2 Fase 16j] Domain warp sui ridge: il punto valutato viene distorto
# da FastNoiseLite prima del calcolo distanza. Le polilinee dritte diventano
# curve organiche → effetto "disegnate a pennarello".
const RIDGE_WARP_AMPLITUDE:   float = 12.0
const RIDGE_WARP_FREQUENCY:   float = 0.05

# ── Priority-Flood ────────────────────────────────────────────────────────────
const PF_EPS: float = 1e-5

# ── Lake detection ────────────────────────────────────────────────────────────
const LAKE_DEPTH_MIN: float = 0.02
const LAKE_MIN_AREA:  int   = 8

# ── Rivers ────────────────────────────────────────────────────────────────────
# [redesign-v2 Fase 16g] Soglie alzate per ridurre densità fiumi (era 80/400 troppo
# basso per mappa 160k tile).
const RIVER_THRESHOLD:     int = 250
const BIG_RIVER_THRESHOLD: int = 1000

# ── Faction IDs ───────────────────────────────────────────────────────────────
const FACTION_CATTEDRA: String = "cattedra_canone"
const FACTION_ALMERICI: String = "signoria_almerici"
const FACTION_VALTIERI: String = "signoria_valtieri"
const FACTION_MALCORVI: String = "signoria_malcorvi"

# ── Loading screen step labels ────────────────────────────────────────────────
const STEP_PROGRESS: Array = [
	{"label": "Inizializzazione…",          "frac": 0.00},
	{"label": "Costa e continente…",        "frac": 0.07},
	{"label": "Catene montuose…",           "frac": 0.19},
	{"label": "Riempimento depressioni…",   "frac": 0.36},
	{"label": "Formazione laghi…",          "frac": 0.38},
	{"label": "Direzioni di flusso…",       "frac": 0.42},
	{"label": "Accumulo fiumi…",            "frac": 0.52},
	{"label": "Tracciamento fiumi…",        "frac": 0.54},
	{"label": "Ecoregioni…",               "frac": 0.66},
	{"label": "Centri di potere…",         "frac": 0.70},
	{"label": "Confini delle signorie…",   "frac": 0.89},
	{"label": "Insediamenti…",             "frac": 0.93},
	{"label": "Strade e ponti…",           "frac": 1.00},
]

# ── Stato transiente (rilasciato dopo generate()) ────────────────────────────
var _flow_dir:          PackedInt32Array
var _flow_accum:        PackedFloat32Array
var _lake_clusters:     Array
var _pf_elevation_orig: PackedFloat32Array
var _pf_was_filled:     PackedByteArray


# ── MinHeap binario (priority = float, value = int) ──────────────────────────
class MinHeap:
	var _data: Array = []

	func push(priority: float, val: int) -> void:
		_data.append([priority, val])
		_sift_up(_data.size() - 1)

	func pop() -> Array:
		var n: int = _data.size()
		if n == 0:
			return [-1.0, -1]
		var top: Array = _data[0].duplicate()
		_data[0] = _data[n - 1]
		_data.resize(n - 1)
		if not _data.is_empty():
			_sift_down(0)
		return top

	func is_empty() -> bool:
		return _data.is_empty()

	func _sift_up(idx: int) -> void:
		while idx > 0:
			var parent: int = (idx - 1) / 2
			if _less(idx, parent):
				var tmp: Array = _data[idx].duplicate()
				_data[idx] = _data[parent]
				_data[parent] = tmp
				idx = parent
			else:
				break

	func _sift_down(idx: int) -> void:
		var n: int = _data.size()
		while true:
			var smallest: int = idx
			var l: int = 2 * idx + 1
			var r: int = 2 * idx + 2
			if l < n and _less(l, smallest):
				smallest = l
			if r < n and _less(r, smallest):
				smallest = r
			if smallest == idx:
				break
			var tmp: Array = _data[idx].duplicate()
			_data[idx] = _data[smallest]
			_data[smallest] = tmp
			idx = smallest

	# tie-break on value (int) per determinismo
	func _less(a: int, b: int) -> bool:
		var pa: float = float(_data[a][0])
		var pb: float = float(_data[b][0])
		if pa != pb:
			return pa < pb
		return int(_data[a][1]) < int(_data[b][1])


# ═══════════════════════════════════════════════════════════════════════════════
# ENTRY POINT — coroutine async con progress signals
# ═══════════════════════════════════════════════════════════════════════════════

func generate(world_seed: int) -> void:
	var t0: int = Time.get_ticks_msec()
	WorldData.initialize(world_seed)
	_emit_step(0)
	await get_tree().process_frame

	_step_shape(world_seed ^ SEED_SHAPE)
	_emit_step(1)
	await get_tree().process_frame

	_step_elevation(world_seed ^ SEED_ELEV)
	_emit_step(2)
	await get_tree().process_frame

	_step_priority_flood()
	_emit_step(3)
	await get_tree().process_frame

	_step_lake_detection()
	_emit_step(4)
	await get_tree().process_frame

	_step_flow_direction()
	_emit_step(5)
	await get_tree().process_frame

	_step_flow_accumulation()
	_emit_step(6)
	await get_tree().process_frame

	_step_rivers_v2()
	_emit_step(7)
	await get_tree().process_frame

	_step_ecoregions(world_seed ^ SEED_MOIST)
	_emit_step(8)
	await get_tree().process_frame

	var power_centers: Array = _step_power_centers(world_seed ^ SEED_POWERS)
	_emit_step(9)
	await get_tree().process_frame

	_step_voronoi(power_centers)
	_emit_step(10)
	await get_tree().process_frame

	_step_sites(world_seed ^ SEED_SITES, power_centers)
	_emit_step(11)
	await get_tree().process_frame

	# [redesign-v2 Fase 16g] Bridges integrati in _step_roads: i ponti vengono
	# piazzati esattamente sui tile river attraversati dal road A*.
	_step_roads(world_seed ^ SEED_ROADS)
	_emit_step(12)

	# Rilascia stato transiente
	_flow_dir          = PackedInt32Array()
	_flow_accum        = PackedFloat32Array()
	_lake_clusters     = []
	_pf_elevation_orig = PackedFloat32Array()
	_pf_was_filled     = PackedByteArray()

	print("[WorldGenerator] done in %d ms — %d sites" % [Time.get_ticks_msec() - t0, WorldData.sites.size()])
	generation_finished.emit()


func _emit_step(step_idx: int) -> void:
	var entry: Dictionary = STEP_PROGRESS[step_idx]
	progress_updated.emit(str(entry["label"]), float(entry["frac"]))


# ── Helper ────────────────────────────────────────────────────────────────────

func _idx(x: int, y: int) -> int:
	return y * _OvConsts.WORLD_SIZE_TILES + x


func _in_bounds(x: int, y: int) -> bool:
	var w: int = _OvConsts.WORLD_SIZE_TILES
	return x >= 0 and y >= 0 and x < w and y < w


static func _point_segment_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab: Vector2 = b - a
	var len2: float = ab.length_squared()
	if len2 < 1e-9:
		return p.distance_to(a)
	var t: float = clampf((p - a).dot(ab) / len2, 0.0, 1.0)
	return p.distance_to(a + ab * t)


# ═══════════════════════════════════════════════════════════════════════════════
# STEP 1 — Shape mask v2 (multi-blob radial + domain warp)
# ═══════════════════════════════════════════════════════════════════════════════

func _step_shape(phase_seed: int) -> void:
	var w: int = _OvConsts.WORLD_SIZE_TILES
	var n: int = _OvConsts.WORLD_TOTAL_TILES
	var rng := RandomNumberGenerator.new()
	rng.seed = phase_seed

	# Genera blob principali
	var n_blobs: int = rng.randi_range(N_BLOBS_MIN, N_BLOBS_MAX)
	var blobs: Array = []
	for _i: int in n_blobs:
		var bx: float = rng.randf_range(0.20, 0.80) * float(w)
		var by: float = rng.randf_range(0.20, 0.80) * float(w)
		var br: float = rng.randf_range(BLOB_RADIUS_MIN_FRAC, BLOB_RADIUS_MAX_FRAC) * float(w)
		blobs.append({"pos": Vector2(bx, by), "radius": br})

	# Blob isola opzionale
	if rng.randf() < ISLAND_BLOB_CHANCE:
		for _try: int in 20:
			var ix: float = rng.randf_range(0.10, 0.90) * float(w)
			var iy: float = rng.randf_range(0.10, 0.90) * float(w)
			var ir: float = rng.randf_range(ISLAND_RADIUS_MIN, ISLAND_RADIUS_MAX) * float(w)
			var min_d: float = INF
			for b: Variant in blobs:
				var bd: Dictionary = b as Dictionary
				min_d = minf(min_d, Vector2(ix - (bd["pos"] as Vector2).x, iy - (bd["pos"] as Vector2).y).length() - float(bd["radius"]))
			if min_d > ir + 15.0:
				blobs.append({"pos": Vector2(ix, iy), "radius": ir})
				break

	# Noise layers
	var warp_x := FastNoiseLite.new()
	warp_x.seed = phase_seed ^ 0xA1
	warp_x.frequency = 0.008
	warp_x.fractal_octaves = 2

	var warp_y := FastNoiseLite.new()
	warp_y.seed = phase_seed ^ 0xB2
	warp_y.frequency = 0.008
	warp_y.fractal_octaves = 2

	var detail := FastNoiseLite.new()
	detail.seed = phase_seed ^ 0xC3
	detail.frequency = 0.020
	detail.fractal_octaves = 3

	var land_mask := PackedByteArray()
	land_mask.resize(n)

	for y: int in w:
		for x: int in w:
			var wx: float = float(x) + warp_x.get_noise_2d(float(x), float(y)) * WARP_AMPLITUDE
			var wy: float = float(y) + warp_y.get_noise_2d(float(x), float(y)) * WARP_AMPLITUDE
			var max_inside: float = -INF
			for b: Variant in blobs:
				var bd: Dictionary = b as Dictionary
				var bp: Vector2 = bd["pos"] as Vector2
				var br: float = float(bd["radius"])
				var d: float = Vector2(wx - bp.x, wy - bp.y).length() / br
				var inside: float = 1.0 - d
				if inside > max_inside:
					max_inside = inside
			var dn: float = detail.get_noise_2d(float(x), float(y))
			var score: float = max_inside + dn * DETAIL_NOISE_AMP
			land_mask[y * w + x] = 1 if score > 0.0 else 0

	# 1 smoothing pass (meno del v1 → costa più frattale)
	var smoothed: PackedByteArray = land_mask.duplicate()
	for y: int in range(1, w - 1):
		for x: int in range(1, w - 1):
			var count: int = 0
			for dy: int in [-1, 0, 1]:
				for dx: int in [-1, 0, 1]:
					count += int(land_mask[(y + dy) * w + (x + dx)])
			smoothed[y * w + x] = 1 if count >= 5 else 0
	land_mask = smoothed

	# Scrivi PLAINS/SEA
	for y: int in w:
		for x: int in w:
			var i: int = y * w + x
			WorldData.ecoregion[i] = _OvConsts.Ecoregion.PLAINS if land_mask[i] == 1 else _OvConsts.Ecoregion.SEA

	# Marca coast (FLAG_COAST: terra adiacente a mare 4-conn)
	for y: int in w:
		for x: int in w:
			var i: int = y * w + x
			if WorldData.ecoregion[i] == _OvConsts.Ecoregion.SEA:
				continue
			for off: Vector2i in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
				var nx: int = x + off.x
				var ny: int = y + off.y
				if not _in_bounds(nx, ny):
					continue
				if WorldData.ecoregion[ny * w + nx] == _OvConsts.Ecoregion.SEA:
					WorldData.flags[i] = WorldData.flags[i] | WorldData.FLAG_COAST
					break


# ═══════════════════════════════════════════════════════════════════════════════
# STEP 2 — Elevation v2 (multi-ridge polyline)
# ═══════════════════════════════════════════════════════════════════════════════

func _step_elevation(phase_seed: int) -> void:
	var w: int = _OvConsts.WORLD_SIZE_TILES
	var rng := RandomNumberGenerator.new()
	rng.seed = phase_seed

	# Raccoglie celle land interne (non coast) come candidati per le spine
	var land_cells: Array = []
	for y: int in range(10, w - 10):
		for x: int in range(10, w - 10):
			var i: int = y * w + x
			if WorldData.ecoregion[i] == _OvConsts.Ecoregion.PLAINS \
					and (WorldData.flags[i] & WorldData.FLAG_COAST) == 0:
				land_cells.append(Vector2i(x, y))

	# Genera spine come polilinee random-walk
	var ridges: Array = []
	var n_ridges: int = rng.randi_range(N_RIDGES_MIN, N_RIDGES_MAX)
	for _r: int in n_ridges:
		if land_cells.is_empty():
			break
		var cp_count: int = rng.randi_range(3, 5)
		var ridge_pts: Array = []
		var p0: Vector2i = land_cells[rng.randi_range(0, land_cells.size() - 1)]
		ridge_pts.append(Vector2(float(p0.x), float(p0.y)))
		var prev_angle: float = rng.randf_range(0.0, TAU)
		for k: int in range(1, cp_count):
			var prev: Vector2 = ridge_pts[-1] as Vector2
			var angle: float = prev_angle + rng.randf_range(-0.7, 0.7)
			prev_angle = angle
			var length: float = rng.randf_range(30.0, 50.0)
			var nx: float = clampf(prev.x + cos(angle) * length, 0.0, float(w - 1))
			var ny: float = clampf(prev.y + sin(angle) * length, 0.0, float(w - 1))
			ridge_pts.append(Vector2(nx, ny))
		ridges.append(ridge_pts)

	var noise_lo := FastNoiseLite.new()
	noise_lo.seed = phase_seed ^ 0x10
	noise_lo.frequency = 0.008
	noise_lo.fractal_octaves = 3

	var noise_hi := FastNoiseLite.new()
	noise_hi.seed = phase_seed ^ 0x20
	noise_hi.frequency = 0.025
	noise_hi.fractal_octaves = 4

	# [16j] Ridge domain warp: due noise indipendenti per displace XY del punto
	# valutato. Le polilinee ridges restano dritte ma "vedute" da un campo curvo.
	var ridge_warp_x := FastNoiseLite.new()
	ridge_warp_x.seed = phase_seed ^ 0x30
	ridge_warp_x.frequency = RIDGE_WARP_FREQUENCY
	ridge_warp_x.fractal_octaves = 3

	var ridge_warp_y := FastNoiseLite.new()
	ridge_warp_y.seed = phase_seed ^ 0x40
	ridge_warp_y.frequency = RIDGE_WARP_FREQUENCY
	ridge_warp_y.fractal_octaves = 3

	for y: int in w:
		for x: int in w:
			var i: int = y * w + x
			if WorldData.ecoregion[i] == _OvConsts.Ecoregion.SEA:
				WorldData.elevation[i] = 0.0
				continue

			# [16j] Punto distorto da domain warp: la distanza a un ridge segment
			# diventa "ondulata" → effetto pennarello/freehand.
			var wx_off: float = ridge_warp_x.get_noise_2d(float(x), float(y)) * RIDGE_WARP_AMPLITUDE
			var wy_off: float = ridge_warp_y.get_noise_2d(float(x), float(y)) * RIDGE_WARP_AMPLITUDE
			var pv: Vector2 = Vector2(float(x) + wx_off, float(y) + wy_off)

			# Distanza minima a qualsiasi segmento di spina
			var min_dist: float = INF
			for ridge: Variant in ridges:
				var rpts: Array = ridge as Array
				for seg: int in range(rpts.size() - 1):
					var d: float = _point_segment_dist(pv, rpts[seg] as Vector2, rpts[seg + 1] as Vector2)
					if d < min_dist:
						min_dist = d

			var ridge_bonus: float = clampf(1.0 - min_dist / RIDGE_INFLUENCE_RADIUS, 0.0, 1.0)
			# Smoothstep cubico: dorsali più marcate al centro
			ridge_bonus = ridge_bonus * ridge_bonus * (3.0 - 2.0 * ridge_bonus)

			var n_lo: float = (noise_lo.get_noise_2d(float(x), float(y)) + 1.0) * 0.5
			var n_hi: float = (noise_hi.get_noise_2d(float(x), float(y)) + 1.0) * 0.5
			var noise_mix: float = n_lo * 0.6 + n_hi * 0.4

			var elev: float = BASE_ELEV + ridge_bonus * RIDGE_BONUS_WEIGHT + noise_mix * 0.25
			if (WorldData.flags[i] & WorldData.FLAG_COAST) != 0:
				elev = minf(elev, COAST_ELEV_CAP)
			WorldData.elevation[i] = clampf(elev, 0.02, 1.0)


# ═══════════════════════════════════════════════════════════════════════════════
# STEP 4 — Priority-Flood + Epsilon (Barnes 2014)
# Garantisce che ogni tile abbia percorso downhill al mare.
# ═══════════════════════════════════════════════════════════════════════════════

func _step_priority_flood() -> void:
	var w: int = _OvConsts.WORLD_SIZE_TILES
	var n: int = _OvConsts.WORLD_TOTAL_TILES

	_pf_elevation_orig = WorldData.elevation.duplicate()
	_pf_was_filled = PackedByteArray()
	_pf_was_filled.resize(n)
	_pf_was_filled.fill(0)

	var closed := PackedByteArray()
	closed.resize(n)
	closed.fill(0)

	var open_heap := MinHeap.new()
	var pit_queue := PackedInt32Array()
	var pit_head: int = 0

	# Push tutte le celle SEA come outlet iniziali
	for i: int in n:
		if WorldData.ecoregion[i] == _OvConsts.Ecoregion.SEA:
			open_heap.push(WorldData.elevation[i], i)
			closed[i] = 1

	while not open_heap.is_empty() or pit_head < pit_queue.size():
		var c_idx: int
		if pit_head < pit_queue.size():
			c_idx = pit_queue[pit_head]
			pit_head += 1
		else:
			var entry: Array = open_heap.pop()
			c_idx = int(entry[1])

		var cx: int = c_idx % w
		var cy: int = c_idx / w

		for off: Vector2i in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
			var nx: int = cx + off.x
			var ny: int = cy + off.y
			if nx < 0 or ny < 0 or nx >= w or ny >= w:
				continue
			var n_idx: int = ny * w + nx
			if closed[n_idx] != 0:
				continue
			closed[n_idx] = 1
			if WorldData.elevation[n_idx] <= WorldData.elevation[c_idx]:
				# depressione: alza di +ε sopra il vicino
				WorldData.elevation[n_idx] = WorldData.elevation[c_idx] + PF_EPS
				_pf_was_filled[n_idx] = 1
				pit_queue.append(n_idx)
			else:
				open_heap.push(WorldData.elevation[n_idx], n_idx)


# ═══════════════════════════════════════════════════════════════════════════════
# STEP 5 — Lake detection (bacini riempiti significativi → LAKE)
# ═══════════════════════════════════════════════════════════════════════════════

func _step_lake_detection() -> void:
	var w: int = _OvConsts.WORLD_SIZE_TILES
	var n: int = _OvConsts.WORLD_TOTAL_TILES

	var lake_candidate := PackedByteArray()
	lake_candidate.resize(n)
	lake_candidate.fill(0)

	for i: int in n:
		if WorldData.ecoregion[i] == _OvConsts.Ecoregion.SEA:
			continue
		if _pf_was_filled[i] == 0:
			continue
		if (WorldData.elevation[i] - _pf_elevation_orig[i]) >= LAKE_DEPTH_MIN:
			lake_candidate[i] = 1

	var visited := PackedByteArray()
	visited.resize(n)
	visited.fill(0)
	_lake_clusters = []

	for start: int in n:
		if lake_candidate[start] == 0 or visited[start] != 0:
			continue
		var cluster: Array = []
		var queue := PackedInt32Array()
		queue.append(start)
		var qhead: int = 0
		while qhead < queue.size():
			var c: int = queue[qhead]
			qhead += 1
			if visited[c] != 0:
				continue
			visited[c] = 1
			cluster.append(c)
			var cx: int = c % w
			var cy: int = c / w
			for off: Vector2i in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
				var nx: int = cx + off.x
				var ny: int = cy + off.y
				if nx < 0 or ny < 0 or nx >= w or ny >= w:
					continue
				var n_idx: int = ny * w + nx
				if lake_candidate[n_idx] != 0 and visited[n_idx] == 0:
					queue.append(n_idx)
		if cluster.size() >= LAKE_MIN_AREA:
			_lake_clusters.append(cluster)

	for cluster: Variant in _lake_clusters:
		for c_idx: Variant in (cluster as Array):
			WorldData.ecoregion[int(c_idx)] = _OvConsts.Ecoregion.LAKE
			WorldData.flags[int(c_idx)] = WorldData.flags[int(c_idx)] | WorldData.FLAG_LAKE

	# Rilascia snapshot PF
	_pf_elevation_orig = PackedFloat32Array()
	_pf_was_filled = PackedByteArray()


# ═══════════════════════════════════════════════════════════════════════════════
# STEP 6 — Flow direction D8 (steepest descent 8-vicini)
# ═══════════════════════════════════════════════════════════════════════════════

func _step_flow_direction() -> void:
	var w: int = _OvConsts.WORLD_SIZE_TILES
	var n: int = _OvConsts.WORLD_TOTAL_TILES
	const DIAG_COST: float = 1.4142135

	_flow_dir = PackedInt32Array()
	_flow_dir.resize(n)
	_flow_dir.fill(-1)

	for i: int in n:
		var eco: int = WorldData.ecoregion[i]
		if eco == _OvConsts.Ecoregion.SEA or eco == _OvConsts.Ecoregion.LAKE:
			continue
		var cx: int = i % w
		var cy: int = i / w
		var ce: float = WorldData.elevation[i]
		var best_slope: float = 0.0
		var best_n: int = -1
		for dy: int in [-1, 0, 1]:
			for dx: int in [-1, 0, 1]:
				if dx == 0 and dy == 0:
					continue
				var nx: int = cx + dx
				var ny: int = cy + dy
				if nx < 0 or ny < 0 or nx >= w or ny >= w:
					continue
				var n_idx: int = ny * w + nx
				var ne: float = WorldData.elevation[n_idx]
				if ne >= ce:
					continue
				var dist: float = DIAG_COST if (dx != 0 and dy != 0) else 1.0
				var slope: float = (ce - ne) / dist
				if slope > best_slope:
					best_slope = slope
					best_n = n_idx
		_flow_dir[i] = best_n


# ═══════════════════════════════════════════════════════════════════════════════
# STEP 7 — Flow accumulation (topological sort per elevation desc)
# ═══════════════════════════════════════════════════════════════════════════════

func _step_flow_accumulation() -> void:
	var n: int = _OvConsts.WORLD_TOTAL_TILES

	_flow_accum = PackedFloat32Array()
	_flow_accum.resize(n)
	_flow_accum.fill(1.0)

	# Sort land cells per elevation decrescente
	var indices: Array = []
	for i: int in n:
		var eco: int = WorldData.ecoregion[i]
		if eco != _OvConsts.Ecoregion.SEA and eco != _OvConsts.Ecoregion.LAKE:
			indices.append(i)
	indices.sort_custom(func(a: int, b: int) -> bool:
		return WorldData.elevation[a] > WorldData.elevation[b]
	)

	# Versa accumulo verso valle
	for i: Variant in indices:
		var ii: int = int(i)
		var target: int = _flow_dir[ii]
		if target != -1:
			_flow_accum[target] += _flow_accum[ii]


# ═══════════════════════════════════════════════════════════════════════════════
# STEP 8 — Rivers v2 (threshold + lake outflow)
# ═══════════════════════════════════════════════════════════════════════════════

func _step_rivers_v2() -> void:
	var n: int = _OvConsts.WORLD_TOTAL_TILES

	# 8a. Marca river/big_river per soglia accumulo
	# [redesign-v2 Fase 16g] Thickening rimosso: distinzione big/normal è già visiva
	# tramite colore (BIG_RIVER_COLOR più saturo), non serve raddoppiare i tile.
	for i: int in n:
		var eco: int = WorldData.ecoregion[i]
		if eco == _OvConsts.Ecoregion.SEA or eco == _OvConsts.Ecoregion.LAKE:
			continue
		if _flow_accum[i] >= BIG_RIVER_THRESHOLD:
			WorldData.flags[i] = WorldData.flags[i] | WorldData.FLAG_RIVER | WorldData.FLAG_BIG_RIVER
		elif _flow_accum[i] >= RIVER_THRESHOLD:
			WorldData.flags[i] = WorldData.flags[i] | WorldData.FLAG_RIVER

	# 8c. Lake outflow: garantisce river in uscita da ogni lago
	for cluster: Variant in _lake_clusters:
		var outlet_idx: int = _find_lake_outlet(cluster as Array)
		if outlet_idx != -1:
			var oeco: int = WorldData.ecoregion[outlet_idx]
			if oeco != _OvConsts.Ecoregion.SEA:
				WorldData.flags[outlet_idx] = WorldData.flags[outlet_idx] | WorldData.FLAG_RIVER


func _find_lake_outlet(cluster: Array) -> int:
	var w: int = _OvConsts.WORLD_SIZE_TILES
	var best_idx: int = -1
	var best_elev: float = INF
	for c_idx_v: Variant in cluster:
		var c_idx: int = int(c_idx_v)
		var cx: int = c_idx % w
		var cy: int = c_idx / w
		for off: Vector2i in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
			var nx: int = cx + off.x
			var ny: int = cy + off.y
			if nx < 0 or ny < 0 or nx >= w or ny >= w:
				continue
			var n_idx: int = ny * w + nx
			if WorldData.ecoregion[n_idx] == _OvConsts.Ecoregion.LAKE:
				continue
			var ne: float = WorldData.elevation[n_idx]
			if ne < best_elev:
				best_elev = ne
				best_idx = n_idx
	return best_idx


# ═══════════════════════════════════════════════════════════════════════════════
# STEP 9 — Ecoregions (LAKE-aware: non sovrascrive LAKE)
# ═══════════════════════════════════════════════════════════════════════════════

func _step_ecoregions(phase_seed: int) -> void:
	var w: int = _OvConsts.WORLD_SIZE_TILES

	var dist_sea: PackedInt32Array    = _bfs_distance_from_flag(true, false)
	var dist_river: PackedInt32Array  = _bfs_distance_from_flag(false, true)

	# [redesign-v2 Fase 16g] Due noise: medium-scale + large-scale "clima".
	# Aumenta peso del noise nella moisture per più varietà ecologica
	# (prima 0.15 → quasi tutto PLAINS/FOREST; ora 0.40 → fasce dry/wet visibili).
	var noise := FastNoiseLite.new()
	noise.seed = phase_seed ^ 0xF0
	noise.frequency = 0.025
	noise.fractal_octaves = 3

	var biome_noise := FastNoiseLite.new()
	biome_noise.seed = phase_seed ^ 0xB10
	biome_noise.frequency = 0.005  # large-scale: bande regionali ~200 tile
	biome_noise.fractal_octaves = 2

	for y: int in w:
		for x: int in w:
			var i: int = y * w + x
			var eco: int = WorldData.ecoregion[i]
			if eco == _OvConsts.Ecoregion.SEA or eco == _OvConsts.Ecoregion.LAKE:
				continue

			var ds: float        = clampf(float(dist_sea[i]) / 60.0, 0.0, 1.0)
			var dr: float        = clampf(float(dist_river[i]) / 30.0, 0.0, 1.0)
			var sea_moist: float = 1.0 - ds
			var riv_moist: float = 1.0 - dr
			var n_moist: float   = (noise.get_noise_2d(float(x), float(y)) + 1.0) * 0.5
			var b_moist: float   = (biome_noise.get_noise_2d(float(x), float(y)) + 1.0) * 0.5
			# Moisture bilanciato: sea+river contano meno (0.30+0.30), noise locali
			# 0.25, biome 0.30 → bande climatiche distinguibili.
			var moisture: float  = clampf(0.10 + 0.30 * sea_moist + 0.30 * riv_moist + 0.25 * n_moist + 0.30 * b_moist - 0.25, 0.0, 1.0)

			var elev: float = WorldData.elevation[i]
			var f: int      = WorldData.flags[i]
			var new_eco: int = _OvConsts.Ecoregion.PLAINS

			if (f & WorldData.FLAG_COAST) != 0:
				new_eco = _OvConsts.Ecoregion.COAST
			elif (f & WorldData.FLAG_RIVER) != 0:
				new_eco = _OvConsts.Ecoregion.RIVERLAND
			# [redesign-v2 Fase 16g] Soglie abbassate per più mountain/peak area.
			elif elev > 0.80:
				new_eco = _OvConsts.Ecoregion.MOUNTAIN_PEAK
			elif elev > 0.62:
				new_eco = _OvConsts.Ecoregion.MOUNTAIN
			elif elev > 0.48:
				new_eco = _OvConsts.Ecoregion.HIGHLANDS
			elif elev > 0.34:
				if moisture > 0.62:
					new_eco = _OvConsts.Ecoregion.FOREST
				elif moisture < 0.38:
					new_eco = _OvConsts.Ecoregion.DRY_HILLS
				else:
					new_eco = _OvConsts.Ecoregion.HILLS
			else:
				if elev < 0.15 and moisture > 0.68:
					new_eco = _OvConsts.Ecoregion.WETLANDS
				elif moisture > 0.62:
					new_eco = _OvConsts.Ecoregion.FOREST
				elif moisture < 0.35:
					new_eco = _OvConsts.Ecoregion.DRY_HILLS
				else:
					new_eco = _OvConsts.Ecoregion.PLAINS

			WorldData.ecoregion[i] = new_eco

	# Dense forest pass: forest con ≥6 vicini forest → DENSE_FOREST
	var snapshot: PackedByteArray = WorldData.ecoregion.duplicate()
	for y: int in range(1, w - 1):
		for x: int in range(1, w - 1):
			var i: int = y * w + x
			if snapshot[i] != _OvConsts.Ecoregion.FOREST:
				continue
			var fc: int = 0
			for dy: int in [-1, 0, 1]:
				for dx: int in [-1, 0, 1]:
					if dx == 0 and dy == 0:
						continue
					if snapshot[(y + dy) * w + (x + dx)] == _OvConsts.Ecoregion.FOREST:
						fc += 1
			if fc >= 6:
				WorldData.ecoregion[i] = _OvConsts.Ecoregion.DENSE_FOREST


# BFS multi-source per distanza da SEA o da river/lake.
# Usato per moisture in ecoregions e per lake-bonus in power centers.
func _bfs_distance_from_flag(from_sea: bool, from_river: bool) -> PackedInt32Array:
	var w: int = _OvConsts.WORLD_SIZE_TILES
	var n: int = _OvConsts.WORLD_TOTAL_TILES
	var dist := PackedInt32Array()
	dist.resize(n)
	for i: int in n:
		dist[i] = 99999
	var queue := PackedInt32Array()
	for y: int in w:
		for x: int in w:
			var i: int = y * w + x
			var source: bool = false
			if from_sea and WorldData.ecoregion[i] == _OvConsts.Ecoregion.SEA:
				source = true
			elif from_river and (
				(WorldData.flags[i] & (WorldData.FLAG_RIVER | WorldData.FLAG_LAKE)) != 0
				or WorldData.ecoregion[i] == _OvConsts.Ecoregion.LAKE
			):
				source = true
			if source:
				dist[i] = 0
				queue.append(i)
	var head: int = 0
	while head < queue.size():
		var cur_idx: int = queue[head]
		head += 1
		var ix: int = cur_idx % w
		var iy: int = cur_idx / w
		var d_next: int = dist[cur_idx] + 1
		for off: Vector2i in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
			var nx: int = ix + off.x
			var ny: int = iy + off.y
			if nx < 0 or ny < 0 or nx >= w or ny >= w:
				continue
			var nidx: int = ny * w + nx
			if dist[nidx] > d_next:
				dist[nidx] = d_next
				queue.append(nidx)
	return dist


func _bfs_distance_from_lake() -> PackedInt32Array:
	var w: int = _OvConsts.WORLD_SIZE_TILES
	var n: int = _OvConsts.WORLD_TOTAL_TILES
	var dist := PackedInt32Array()
	dist.resize(n)
	for i: int in n:
		dist[i] = 99999
	var queue := PackedInt32Array()
	for i: int in n:
		if WorldData.ecoregion[i] == _OvConsts.Ecoregion.LAKE:
			dist[i] = 0
			queue.append(i)
	var head: int = 0
	while head < queue.size():
		var cur_idx: int = queue[head]
		head += 1
		var ix: int = cur_idx % w
		var iy: int = cur_idx / w
		var d_next: int = dist[cur_idx] + 1
		for off: Vector2i in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
			var nx: int = ix + off.x
			var ny: int = iy + off.y
			if nx < 0 or ny < 0 or nx >= w or ny >= w:
				continue
			var nidx: int = ny * w + nx
			if dist[nidx] > d_next:
				dist[nidx] = d_next
				queue.append(nidx)
	return dist


# ═══════════════════════════════════════════════════════════════════════════════
# STEP 10 — Power centers (con bonus near-lake)
# ═══════════════════════════════════════════════════════════════════════════════

func _step_power_centers(phase_seed: int) -> Array:
	var w: int = _OvConsts.WORLD_SIZE_TILES
	var half: int = w / 2
	var rng := RandomNumberGenerator.new()
	rng.seed = phase_seed

	var dist_sea: PackedInt32Array  = _bfs_distance_from_flag(true, false)
	var dist_lake: PackedInt32Array = _bfs_distance_from_lake()

	# [redesign-v2 Fase 16i] Manual capitals override: se CustomTemplateRegistry
	# ha almeno una capital, usa SOLO quelle (niente fallback procedurale per
	# signorie mancanti — scelta utente).
	if CustomTemplateRegistry.has_any_capital():
		return _place_manual_capitals(rng, dist_sea, dist_lake)

	# [redesign-v2 Fase 16g] Quadrant-based picking: 1 city per quadrante (NW/NE/SW/SE)
	# Garantisce spread reale invece di sortire per centroide (che addensava al centro).
	var by_quadrant: Array = [[], [], [], []]

	for y: int in range(8, w - 8):
		for x: int in range(8, w - 8):
			var i: int = y * w + x
			var eco: int = WorldData.ecoregion[i]
			if eco == _OvConsts.Ecoregion.SEA \
					or eco == _OvConsts.Ecoregion.LAKE \
					or eco == _OvConsts.Ecoregion.MOUNTAIN_PEAK \
					or eco == _OvConsts.Ecoregion.DENSE_FOREST \
					or eco == _OvConsts.Ecoregion.MOUNTAIN \
					or eco == _OvConsts.Ecoregion.WETLANDS:
				continue
			if not WorldData.is_walkable(x, y):
				continue
			var score: float = 0.0
			match eco:
				_OvConsts.Ecoregion.PLAINS:    score = 4.0
				_OvConsts.Ecoregion.RIVERLAND: score = 3.0
				_OvConsts.Ecoregion.HILLS:     score = 2.0
				_OvConsts.Ecoregion.COAST:     score = 1.5
				_OvConsts.Ecoregion.FOREST:    score = 0.5
				_OvConsts.Ecoregion.HIGHLANDS: score = 0.5
				_OvConsts.Ecoregion.DRY_HILLS: score = 1.0
			if (WorldData.flags[i] & WorldData.FLAG_RIVER) != 0:
				score += 2.0
			if dist_sea[i] > 30:
				score += 1.5
			if dist_lake[i] <= 5:
				score += 1.5
			var edge_pen: float = max(0.0, 50.0 - float(min(x, min(y, min(w - x, w - y))))) * 0.02
			score -= edge_pen
			score += rng.randf() * 0.3
			if score > 1.5:
				var qi: int = (1 if x >= half else 0) + (2 if y >= half else 0)
				(by_quadrant[qi] as Array).append({"pos": Vector2i(x, y), "score": score})

	# Ordina ciascun quadrante per score desc
	for qi: int in 4:
		(by_quadrant[qi] as Array).sort_custom(func(a: Variant, b: Variant) -> bool:
			return (a as Dictionary)["score"] > (b as Dictionary)["score"]
		)

	# Picking: 1 per quadrante, MIN_CITY_DIST come constraint inter-quadrante
	var picked: Array = []
	for qi: int in 4:
		var quad: Array = by_quadrant[qi] as Array
		var found: bool = false
		for c: Variant in quad:
			var pos: Vector2i = (c as Dictionary)["pos"] as Vector2i
			var too_close: bool = false
			for p: Variant in picked:
				if (pos - ((p as Dictionary)["pos"] as Vector2i)).length() < float(MIN_CITY_DIST):
					too_close = true
					break
			if not too_close:
				picked.append(c)
				found = true
				break
		# Fallback se MIN_CITY_DIST troppo restrittivo: rilascia a 0.7×
		if not found:
			for c: Variant in quad:
				var pos: Vector2i = (c as Dictionary)["pos"] as Vector2i
				var too_close: bool = false
				for p: Variant in picked:
					if (pos - ((p as Dictionary)["pos"] as Vector2i)).length() < float(MIN_CITY_DIST) * 0.7:
						too_close = true
						break
				if not too_close:
					picked.append(c)
					break

	# Faction assignment ordine fisso NW=Cattedra, NE=Almerici, SW=Valtieri, SE=Malcorvi
	var factions: Array = [FACTION_CATTEDRA, FACTION_ALMERICI, FACTION_VALTIERI, FACTION_MALCORVI]

	var result: Array = []
	for pid: int in picked.size():
		var p: Dictionary = picked[pid] as Dictionary
		var fid: String = factions[pid] if pid < factions.size() else ""
		result.append({
			"id": pid + 1,
			"position": p["pos"],
			"faction_id": fid,
			"local_map_template": "",  # procedurale, nessun template manuale
		})
	return result


# [redesign-v2 Fase 16i] Posiziona le capitali manuali (definite nel CityBuilder
# con location_type="city" + capital=true). Una per signoria, MIN_CITY_DIST tra
# di esse. Ogni Site city avrà local_map_template = id del template JSON.
func _place_manual_capitals(rng: RandomNumberGenerator,
		dist_sea: PackedInt32Array, dist_lake: PackedInt32Array) -> Array:
	var w: int = _OvConsts.WORLD_SIZE_TILES

	# Costruisci tutti i candidati con score (no quadrant constraint)
	var candidates: Array = []
	for y: int in range(8, w - 8):
		for x: int in range(8, w - 8):
			var i: int = y * w + x
			var eco: int = WorldData.ecoregion[i]
			if eco == _OvConsts.Ecoregion.SEA \
					or eco == _OvConsts.Ecoregion.LAKE \
					or eco == _OvConsts.Ecoregion.MOUNTAIN_PEAK \
					or eco == _OvConsts.Ecoregion.DENSE_FOREST \
					or eco == _OvConsts.Ecoregion.MOUNTAIN \
					or eco == _OvConsts.Ecoregion.WETLANDS:
				continue
			if not WorldData.is_walkable(x, y):
				continue
			var score: float = 0.0
			match eco:
				_OvConsts.Ecoregion.PLAINS:    score = 4.0
				_OvConsts.Ecoregion.RIVERLAND: score = 3.0
				_OvConsts.Ecoregion.HILLS:     score = 2.0
				_OvConsts.Ecoregion.COAST:     score = 1.5
				_OvConsts.Ecoregion.FOREST:    score = 0.5
				_OvConsts.Ecoregion.HIGHLANDS: score = 0.5
				_OvConsts.Ecoregion.DRY_HILLS: score = 1.0
			if (WorldData.flags[i] & WorldData.FLAG_RIVER) != 0:
				score += 2.0
			if dist_sea[i] > 30:
				score += 1.5
			if dist_lake[i] <= 5:
				score += 1.5
			var edge_pen: float = max(0.0, 50.0 - float(min(x, min(y, min(w - x, w - y))))) * 0.02
			score -= edge_pen
			score += rng.randf() * 0.3
			if score > 1.5:
				candidates.append({"pos": Vector2i(x, y), "score": score})

	candidates.sort_custom(func(a: Variant, b: Variant) -> bool:
		return (a as Dictionary)["score"] > (b as Dictionary)["score"]
	)

	# Ordine fisso delle signorie (mantiene determinismo)
	var sig_order: Array = [FACTION_CATTEDRA, FACTION_ALMERICI, FACTION_VALTIERI, FACTION_MALCORVI]
	var result: Array = []
	var placed_positions: Array = []
	var next_pid: int = 1

	for sig: String in sig_order:
		var template: Dictionary = CustomTemplateRegistry.get_capital_for_signoria(sig)
		if template.is_empty():
			continue  # signoria senza capital manuale → skippata (scelta utente)
		var chosen: Vector2i = Vector2i(-1, -1)
		for c: Variant in candidates:
			var pos: Vector2i = (c as Dictionary)["pos"] as Vector2i
			var too_close: bool = false
			for pp: Variant in placed_positions:
				if (pos - (pp as Vector2i)).length() < float(MIN_CITY_DIST):
					too_close = true
					break
			if not too_close:
				chosen = pos
				break
		if chosen == Vector2i(-1, -1):
			# Fallback: rilascia MIN_CITY_DIST a 0.6×
			for c: Variant in candidates:
				var pos: Vector2i = (c as Dictionary)["pos"] as Vector2i
				var too_close: bool = false
				for pp: Variant in placed_positions:
					if (pos - (pp as Vector2i)).length() < float(MIN_CITY_DIST) * 0.6:
						too_close = true
						break
				if not too_close:
					chosen = pos
					break
		if chosen == Vector2i(-1, -1):
			push_warning("[WorldGenerator] no spot for capital signoria '%s'" % sig)
			continue
		placed_positions.append(chosen)
		result.append({
			"id": next_pid,
			"position": chosen,
			"faction_id": sig,
			"local_map_template": str(template.get("id", "")),
		})
		next_pid += 1

	return result


# ═══════════════════════════════════════════════════════════════════════════════
# STEP 11a — Voronoi cost-weighted (con MinHeap Dijkstra, LAKE impassable)
# ═══════════════════════════════════════════════════════════════════════════════

func _step_voronoi(power_centers: Array) -> void:
	var w: int = _OvConsts.WORLD_SIZE_TILES
	var n: int = _OvConsts.WORLD_TOTAL_TILES

	var dist := PackedFloat32Array()
	dist.resize(n)
	for i: int in n:
		dist[i] = 1e9

	var heap := MinHeap.new()

	for pc: Variant in power_centers:
		var pcd: Dictionary = pc as Dictionary
		var pos: Vector2i = pcd["position"] as Vector2i
		var pidx: int = pos.y * w + pos.x
		dist[pidx] = 0.0
		WorldData.power_id[pidx] = int(pcd["id"])
		heap.push(0.0, pidx)

	while not heap.is_empty():
		var entry: Array = heap.pop()
		var cd: float = float(entry[0])
		var ci: int   = int(entry[1])
		if cd > dist[ci]:
			continue
		var cpid: int = int(WorldData.power_id[ci])
		var cx: int = ci % w
		var cy: int = ci / w
		for off: Vector2i in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
			var nx: int = cx + off.x
			var ny: int = cy + off.y
			if nx < 0 or ny < 0 or nx >= w or ny >= w:
				continue
			var nidx: int = ny * w + nx
			var ncost: float = _voronoi_cost(WorldData.ecoregion[nidx])
			if ncost >= 1e8:
				continue
			var nd: float = cd + ncost
			if nd < dist[nidx]:
				dist[nidx] = nd
				WorldData.power_id[nidx] = cpid
				heap.push(nd, nidx)


func _voronoi_cost(eco: int) -> float:
	match eco:
		_OvConsts.Ecoregion.SEA:           return 1e9
		_OvConsts.Ecoregion.LAKE:          return 1e9
		_OvConsts.Ecoregion.MOUNTAIN_PEAK: return 1e9
		_OvConsts.Ecoregion.PLAINS:        return 1.0
		_OvConsts.Ecoregion.COAST:         return 1.0
		_OvConsts.Ecoregion.RIVERLAND:     return 1.0
		_OvConsts.Ecoregion.HILLS:         return 2.0
		_OvConsts.Ecoregion.DRY_HILLS:     return 2.0
		_OvConsts.Ecoregion.FOREST:        return 2.5
		_OvConsts.Ecoregion.DENSE_FOREST:  return 4.0
		_OvConsts.Ecoregion.HIGHLANDS:     return 4.0
		_OvConsts.Ecoregion.WETLANDS:      return 5.0
		_OvConsts.Ecoregion.MOUNTAIN:      return 8.0
	return 1.0


# ═══════════════════════════════════════════════════════════════════════════════
# STEP 11b — Sites (filtro is_walkable: esclude LAKE + RIVER-senza-bridge)
# ═══════════════════════════════════════════════════════════════════════════════

func _step_sites(phase_seed: int, power_centers: Array) -> void:
	var w: int = _OvConsts.WORLD_SIZE_TILES
	var rng := RandomNumberGenerator.new()
	rng.seed = phase_seed

	# ── Cities sui power centers (safety: sposta se impassabile) ──────────────
	for pc: Variant in power_centers:
		var pcd: Dictionary = pc as Dictionary
		var pos: Vector2i = pcd["position"] as Vector2i
		if not WorldData.is_walkable(pos.x, pos.y):
			pos = _nearest_walkable(pos, 5)
		var fid: String = str(pcd["faction_id"])
		var pid: int = int(pcd["id"])
		var s := _SiteCls.new()
		s.id = "city_%d" % pid
		s.position = pos
		s.site_type = _SiteCls.TYPE_CITY
		s.local_map_template = str(pcd.get("local_map_template", ""))
		s.faction_id = fid
		# [16i] Se ha un template manuale, usa il display_name dal template
		var cap_tpl: Dictionary = CustomTemplateRegistry.get_capital_for_signoria(fid)
		s.display_name = str(cap_tpl.get("name", _city_name_for_faction(fid))) if not cap_tpl.is_empty() else _city_name_for_faction(fid)
		WorldData.add_site(s)

	var dist_lake: PackedInt32Array = _bfs_distance_from_lake()
	var settlement_candidates: Array = _collect_walkable_with_score(dist_lake)

	# ── Settlements: prima manuali, poi procedurali fino a N_SETTLEMENTS ──────
	var settlements_placed: int = _place_manual_settlements(power_centers, settlement_candidates)

	settlement_candidates.shuffle()
	for c: Variant in settlement_candidates:
		if settlements_placed >= N_SETTLEMENTS:
			break
		var pos: Vector2i = (c as Dictionary)["pos"] as Vector2i
		if _too_close_to_any_site(pos, MIN_SITE_DIST):
			continue
		if _too_close_to_capital(pos, power_centers, MIN_SETTLEMENT_FROM_CITY):
			continue
		var pid: int = int(WorldData.power_id[pos.y * w + pos.x])
		var fid: String = _faction_for_power_id(pid, power_centers)
		var s := _SiteCls.new()
		s.id = "settlement_%d_%d" % [pos.x, pos.y]
		s.position = pos
		s.site_type = _SiteCls.TYPE_SETTLEMENT
		s.faction_id = fid
		s.display_name = "Insediamento"
		WorldData.add_site(s)
		settlements_placed += 1

	# ── Dungeon entrances: prima manuali, poi procedurali ─────────────────────
	var dungeon_placed: int = _place_manual_dungeon_entrances(power_centers)

	var dungeon_candidates: Array = _collect_wild_candidates(["forest", "mountain", "highlands", "dry_hills"])
	dungeon_candidates.shuffle()
	for pos_v: Variant in dungeon_candidates:
		if dungeon_placed >= N_DUNGEON_ENTRANCES:
			break
		var pos: Vector2i = pos_v as Vector2i
		if _too_close_to_any_site(pos, MIN_SITE_DIST):
			continue
		if _too_close_to_capital(pos, power_centers, MIN_SETTLEMENT_FROM_CITY):
			continue
		var pid: int = int(WorldData.power_id[pos.y * w + pos.x])
		var fid: String = _faction_for_power_id(pid, power_centers)
		var s := _SiteCls.new()
		s.id = "dungeon_%d_%d" % [pos.x, pos.y]
		s.position = pos
		s.site_type = _SiteCls.TYPE_DUNGEON_ENTRANCE
		s.faction_id = fid
		s.display_name = "Ingresso"
		WorldData.add_site(s)
		dungeon_placed += 1

	# ── Wild: prima manuali (per sub_type), poi procedurali ───────────────────
	var wild_placed: int = _place_manual_wilds(power_centers, settlement_candidates)

	settlement_candidates.shuffle()
	for c: Variant in settlement_candidates:
		if wild_placed >= N_WILD_SITES:
			break
		var pos: Vector2i = (c as Dictionary)["pos"] as Vector2i
		if _too_close_to_any_site(pos, 8):
			continue
		var pid: int = int(WorldData.power_id[pos.y * w + pos.x])
		var fid: String = _faction_for_power_id(pid, power_centers)
		var s := _SiteCls.new()
		s.id = "wild_%d_%d" % [pos.x, pos.y]
		s.position = pos
		s.site_type = _SiteCls.TYPE_WILD
		s.faction_id = fid
		var eco_name: String = _OvConsts.ECOREGION_NAMES[int(WorldData.ecoregion[pos.y * w + pos.x])]
		var sub_type: String = _pick_wild_subtype(eco_name, rng)
		s.local_map_template = sub_type
		s.display_name = _wild_display_name(sub_type)
		WorldData.add_site(s)
		wild_placed += 1

	print("[WorldGenerator]   %d cities + %d settlements + %d dungeons + %d wild" % [
		power_centers.size(), settlements_placed, dungeon_placed, wild_placed
	])


# ── [16i] Manual placement helpers ────────────────────────────────────────────

# Posiziona i settlement manuali da CustomTemplateRegistry. Se il template ha
# signoria, cerca un tile su power_id corrispondente; altrimenti su qualunque.
# Ritorna il count piazzato.
func _place_manual_settlements(power_centers: Array, candidates: Array) -> int:
	var w: int = _OvConsts.WORLD_SIZE_TILES
	var manuals: Array = CustomTemplateRegistry.get_all_settlements()
	if manuals.is_empty():
		return 0
	var placed: int = 0
	for template_v: Variant in manuals:
		var template: Dictionary = template_v as Dictionary
		var want_sig: String = str(template.get("signoria", ""))
		var want_pid: int = _power_id_for_signoria(want_sig, power_centers) if want_sig != "" else -1
		var chosen: Vector2i = Vector2i(-1, -1)
		for c: Variant in candidates:
			var pos: Vector2i = (c as Dictionary)["pos"] as Vector2i
			if _too_close_to_any_site(pos, MIN_SITE_DIST):
				continue
			if _too_close_to_capital(pos, power_centers, MIN_SETTLEMENT_FROM_CITY):
				continue
			var pid_here: int = int(WorldData.power_id[pos.y * w + pos.x])
			if want_pid >= 0 and pid_here != want_pid:
				continue
			chosen = pos
			break
		if chosen == Vector2i(-1, -1):
			push_warning("[WorldGenerator] no spot for manual settlement '%s'" % str(template.get("id", "")))
			continue
		var pid_final: int = int(WorldData.power_id[chosen.y * w + chosen.x])
		var s := _SiteCls.new()
		s.id = "settlement_manual_%s" % str(template.get("id", ""))
		s.position = chosen
		s.site_type = _SiteCls.TYPE_SETTLEMENT
		s.local_map_template = str(template.get("id", ""))
		s.faction_id = want_sig if want_sig != "" else _faction_for_power_id(pid_final, power_centers)
		s.display_name = str(template.get("name", "Insediamento"))
		WorldData.add_site(s)
		placed += 1
	return placed


# Posiziona i dungeon entrance manuali. Stessa logica dei settlement ma su
# candidates dei wild_candidates (forest/mountain/highlands).
func _place_manual_dungeon_entrances(power_centers: Array) -> int:
	var w: int = _OvConsts.WORLD_SIZE_TILES
	var manuals: Array = CustomTemplateRegistry.get_all_dungeon_entrances()
	if manuals.is_empty():
		return 0
	var candidates: Array = _collect_wild_candidates(["forest", "mountain", "highlands", "dry_hills"])
	candidates.shuffle()
	var placed: int = 0
	for template_v: Variant in manuals:
		var template: Dictionary = template_v as Dictionary
		var chosen: Vector2i = Vector2i(-1, -1)
		for pos_v: Variant in candidates:
			var pos: Vector2i = pos_v as Vector2i
			if _too_close_to_any_site(pos, MIN_SITE_DIST):
				continue
			if _too_close_to_capital(pos, power_centers, MIN_SETTLEMENT_FROM_CITY):
				continue
			chosen = pos
			break
		if chosen == Vector2i(-1, -1):
			push_warning("[WorldGenerator] no spot for manual dungeon '%s'" % str(template.get("id", "")))
			continue
		var pid: int = int(WorldData.power_id[chosen.y * w + chosen.x])
		var s := _SiteCls.new()
		s.id = "dungeon_manual_%s" % str(template.get("id", ""))
		s.position = chosen
		s.site_type = _SiteCls.TYPE_DUNGEON_ENTRANCE
		s.local_map_template = str(template.get("id", ""))
		s.faction_id = _faction_for_power_id(pid, power_centers)
		s.display_name = str(template.get("name", "Ingresso"))
		WorldData.add_site(s)
		placed += 1
	return placed


# Posiziona i wild manuali (bandit/creature/ruins). Faction auto dal power_id
# del tile (scelta utente: no campo signoria per i wild).
func _place_manual_wilds(power_centers: Array, candidates: Array) -> int:
	var w: int = _OvConsts.WORLD_SIZE_TILES
	var placed: int = 0
	for sub_type: String in ["bandit_camp", "creature_lair", "surface_ruins"]:
		var manuals: Array = CustomTemplateRegistry.get_wilds_for_subtype(sub_type)
		for template_v: Variant in manuals:
			var template: Dictionary = template_v as Dictionary
			var chosen: Vector2i = Vector2i(-1, -1)
			for c: Variant in candidates:
				var pos: Vector2i = (c as Dictionary)["pos"] as Vector2i
				if _too_close_to_any_site(pos, 8):
					continue
				chosen = pos
				break
			if chosen == Vector2i(-1, -1):
				push_warning("[WorldGenerator] no spot for manual wild '%s'" % str(template.get("id", "")))
				continue
			var pid: int = int(WorldData.power_id[chosen.y * w + chosen.x])
			var s := _SiteCls.new()
			s.id = "wild_manual_%s" % str(template.get("id", ""))
			s.position = chosen
			s.site_type = _SiteCls.TYPE_WILD
			# local_map_template = sub_type per fallback procedurale del local map,
			# OPPURE template.id se carichiamo direttamente. Per ora usiamo l'id del
			# template manuale, e LocationRegistry distingue manual vs sub_type.
			s.local_map_template = str(template.get("id", sub_type))
			s.faction_id = _faction_for_power_id(pid, power_centers)
			s.display_name = str(template.get("name", _wild_display_name(sub_type)))
			WorldData.add_site(s)
			placed += 1
	return placed


func _too_close_to_capital(pos: Vector2i, power_centers: Array, min_dist: int) -> bool:
	var md2: int = min_dist * min_dist
	for pc: Variant in power_centers:
		var pcp: Vector2i = (pc as Dictionary)["position"] as Vector2i
		var dx: int = pos.x - pcp.x
		var dy: int = pos.y - pcp.y
		if dx * dx + dy * dy < md2:
			return true
	return false


func _power_id_for_signoria(sig: String, power_centers: Array) -> int:
	for pc: Variant in power_centers:
		if str((pc as Dictionary)["faction_id"]) == sig:
			return int((pc as Dictionary)["id"])
	return -1


func _collect_walkable_with_score(dist_lake: PackedInt32Array) -> Array:
	var w: int = _OvConsts.WORLD_SIZE_TILES
	var arr: Array = []
	for y: int in range(5, w - 5):
		for x: int in range(5, w - 5):
			var i: int = y * w + x
			if not WorldData.is_walkable(x, y):
				continue
			var eco: int = WorldData.ecoregion[i]
			if eco == _OvConsts.Ecoregion.MOUNTAIN \
					or eco == _OvConsts.Ecoregion.WETLANDS \
					or eco == _OvConsts.Ecoregion.DENSE_FOREST:
				continue
			var score: float = 1.0
			if (WorldData.flags[i] & WorldData.FLAG_RIVER) != 0:
				score += 1.0
			if dist_lake[i] <= 5:
				score += 1.0
			arr.append({"pos": Vector2i(x, y), "score": score})
	arr.sort_custom(func(a: Variant, b: Variant) -> bool:
		return (a as Dictionary)["score"] > (b as Dictionary)["score"]
	)
	return arr


func _collect_wild_candidates(eco_names: Array) -> Array:
	var w: int = _OvConsts.WORLD_SIZE_TILES
	var arr: Array = []
	for y: int in range(5, w - 5):
		for x: int in range(5, w - 5):
			if not WorldData.is_walkable(x, y):
				continue
			var eco: int = WorldData.ecoregion[y * w + x]
			var eco_name: String = _OvConsts.ECOREGION_NAMES[eco]
			if eco_name in eco_names:
				arr.append(Vector2i(x, y))
	return arr


func _too_close_to_any_site(pos: Vector2i, min_dist: int) -> bool:
	var md2: int = min_dist * min_dist
	for s: Site in WorldData.sites:
		var dx: int = pos.x - s.position.x
		var dy: int = pos.y - s.position.y
		if dx * dx + dy * dy < md2:
			return true
	return false


func _nearest_walkable(center: Vector2i, radius: int) -> Vector2i:
	for r: int in range(1, radius + 1):
		for dy: int in range(-r, r + 1):
			for dx: int in range(-r, r + 1):
				if abs(dx) != r and abs(dy) != r:
					continue
				var nx: int = center.x + dx
				var ny: int = center.y + dy
				if WorldData.is_walkable(nx, ny):
					return Vector2i(nx, ny)
	return center


# ═══════════════════════════════════════════════════════════════════════════════
# STEP 11c — Roads + Bridges (A* MST; river-crossing del path → FLAG_BRIDGE)
# [redesign-v2 Fase 16g] Ponti non più piazzati a priori vicino ai siti, ma
# esattamente dove l'A* attraversa un fiume → niente ponti orfani, niente città
# isolate da fiumi senza ponte.
# ═══════════════════════════════════════════════════════════════════════════════

func _step_roads(_phase_seed: int) -> void:
	var w: int = _OvConsts.WORLD_SIZE_TILES

	var cities: Array = []
	for s: Site in WorldData.sites:
		if s.site_type == _SiteCls.TYPE_CITY:
			cities.append(s.position)
	if cities.size() < 2:
		return

	var edges: Array = []
	for i: int in cities.size():
		for j: int in range(i + 1, cities.size()):
			var p1: Vector2i = cities[i] as Vector2i
			var p2: Vector2i = cities[j] as Vector2i
			var d: float = Vector2(float(p1.x - p2.x), float(p1.y - p2.y)).length()
			edges.append({"a": i, "b": j, "w": d})
	edges.sort_custom(func(a: Variant, b: Variant) -> bool:
		return float((a as Dictionary)["w"]) < float((b as Dictionary)["w"])
	)

	var parent := PackedInt32Array()
	parent.resize(cities.size())
	for i: int in cities.size():
		parent[i] = i
	var mst_edges: Array = []
	for e: Variant in edges:
		var ed: Dictionary = e as Dictionary
		var ra: int = _uf_find(parent, int(ed["a"]))
		var rb: int = _uf_find(parent, int(ed["b"]))
		if ra != rb:
			parent[ra] = rb
			mst_edges.append(e)
			if mst_edges.size() == cities.size() - 1:
				break

	# [redesign-v2 Fase 16g] Path A* attraversa river con costo alto ma non bloccante;
	# i tile river attraversati ricevono FLAG_BRIDGE oltre a FLAG_ROAD.
	for e: Variant in mst_edges:
		var ed: Dictionary = e as Dictionary
		var from: Vector2i = cities[int(ed["a"])] as Vector2i
		var to: Vector2i   = cities[int(ed["b"])] as Vector2i
		var path: Array = _astar_road(from, to)
		for pos_v: Variant in path:
			var pos: Vector2i = pos_v as Vector2i
			var i: int = pos.y * w + pos.x
			var existing: int = WorldData.flags[i]
			var new_flags: int = existing | WorldData.FLAG_ROAD
			# Se il tile è river senza bridge, piazzane uno qui: la road ci passa sopra.
			if (existing & WorldData.FLAG_RIVER) != 0 and (existing & WorldData.FLAG_BRIDGE) == 0:
				new_flags = new_flags | WorldData.FLAG_BRIDGE
			WorldData.flags[i] = new_flags


func _uf_find(parent: PackedInt32Array, x: int) -> int:
	while parent[x] != x:
		parent[x] = parent[parent[x]]
		x = parent[x]
	return x


func _astar_road(from: Vector2i, to: Vector2i) -> Array:
	var w: int = _OvConsts.WORLD_SIZE_TILES
	var n: int = _OvConsts.WORLD_TOTAL_TILES
	var g := PackedFloat32Array()
	g.resize(n)
	var came_from := PackedInt32Array()
	came_from.resize(n)
	for i: int in n:
		g[i] = 1e9
		came_from[i] = -1
	var from_idx: int = from.y * w + from.x
	var to_idx: int   = to.y * w + to.x
	g[from_idx] = 0.0
	var heap := MinHeap.new()
	heap.push(0.0, from_idx)
	var closed := PackedByteArray()
	closed.resize(n)

	while not heap.is_empty():
		var entry: Array = heap.pop()
		var ci: int = int(entry[1])
		if closed[ci] == 1:
			continue
		closed[ci] = 1
		if ci == to_idx:
			break
		var cx: int = ci % w
		var cy: int = ci / w
		for off: Vector2i in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
			var nx: int = cx + off.x
			var ny: int = cy + off.y
			if nx < 0 or ny < 0 or nx >= w or ny >= w:
				continue
			var nidx: int = ny * w + nx
			if closed[nidx] == 1:
				continue
			var ncost: float = _road_cost(WorldData.ecoregion[nidx], WorldData.flags[nidx])
			if ncost >= 1e8:
				continue
			if (WorldData.flags[nidx] & WorldData.FLAG_ROAD) != 0:
				ncost *= 0.3
			var ng: float = g[ci] + ncost
			if ng < g[nidx]:
				g[nidx] = ng
				came_from[nidx] = ci
				var h: float = float(abs(nx - to.x) + abs(ny - to.y))
				heap.push(ng + h, nidx)

	var path: Array = []
	var cur_i: int = to_idx
	while cur_i != -1 and cur_i != from_idx:
		path.append(Vector2i(cur_i % w, cur_i / w))
		cur_i = came_from[cur_i]
	if cur_i == from_idx:
		path.append(from)
	path.reverse()
	return path


func _road_cost(eco: int, flags: int) -> float:
	# [redesign-v2 Fase 16g] Fiume senza ponte: costo alto ma traversabile.
	# L'A* preferirà ponti esistenti / passaggi naturali, ma se deve attraversare
	# (es. città isolate da un fiume) lo fa e _step_roads piazza FLAG_BRIDGE.
	if (flags & WorldData.FLAG_RIVER) != 0:
		if (flags & WorldData.FLAG_BRIDGE) != 0:
			return 1.0
		return 8.0  # costo "attraversare fiume e costruire ponte"
	match eco:
		_OvConsts.Ecoregion.SEA:           return 1e9
		_OvConsts.Ecoregion.LAKE:          return 1e9
		_OvConsts.Ecoregion.MOUNTAIN_PEAK: return 1e9
		_OvConsts.Ecoregion.DENSE_FOREST:  return 5.0
		_OvConsts.Ecoregion.PLAINS:        return 1.0
		_OvConsts.Ecoregion.COAST:         return 1.0
		_OvConsts.Ecoregion.RIVERLAND:     return 1.2
		_OvConsts.Ecoregion.HILLS:         return 1.5
		_OvConsts.Ecoregion.DRY_HILLS:     return 1.5
		_OvConsts.Ecoregion.FOREST:        return 2.0
		_OvConsts.Ecoregion.HIGHLANDS:     return 3.0
		_OvConsts.Ecoregion.WETLANDS:      return 4.0
		_OvConsts.Ecoregion.MOUNTAIN:      return 6.0
	return 1.0


# ── Nomi e helper ─────────────────────────────────────────────────────────────

func _city_name_for_faction(fid: String) -> String:
	match fid:
		FACTION_CATTEDRA: return "Sede del Canone"
		FACTION_ALMERICI: return "Castello Almerici"
		FACTION_VALTIERI: return "Borgo Valtieri"
		FACTION_MALCORVI: return "Rocca Malcorvi"
	return "Capoluogo"


func _faction_for_power_id(pid: int, power_centers: Array) -> String:
	for pc: Variant in power_centers:
		if int((pc as Dictionary)["id"]) == pid:
			return str((pc as Dictionary)["faction_id"])
	return ""


# [redesign-v2 Fase 16h.1] Weighted picker a 3 vie: tutti i sub_type spawnano
# ovunque, solo con pesi differenti per ecoregion. Niente più "monopolio" di un
# sub_type in una zona (es. solo creature_lair in foresta).
func _pick_wild_subtype(eco_name: String, rng: RandomNumberGenerator) -> String:
	var weights: Dictionary
	match eco_name:
		"plains", "coast", "riverland":
			weights = {"bandit_camp": 50, "creature_lair": 25, "surface_ruins": 25}
		"hills", "dry_hills":
			weights = {"bandit_camp": 45, "creature_lair": 30, "surface_ruins": 25}
		"forest":
			weights = {"bandit_camp": 30, "creature_lair": 45, "surface_ruins": 25}
		"dense_forest", "highlands":
			weights = {"bandit_camp": 20, "creature_lair": 55, "surface_ruins": 25}
		"wetlands", "mountain", "mountain_peak":
			weights = {"bandit_camp": 15, "creature_lair": 60, "surface_ruins": 25}
		_:
			weights = {"bandit_camp": 33, "creature_lair": 33, "surface_ruins": 34}
	var r: int = rng.randi_range(0, 99)
	var acc: int = 0
	for key: String in ["bandit_camp", "creature_lair", "surface_ruins"]:
		acc += int(weights[key])
		if r < acc:
			return key
	return "creature_lair"


func _wild_display_name(sub_type: String) -> String:
	match sub_type:
		"bandit_camp":   return "Accampamento Fuorilegge"
		"creature_lair": return "Tana di Bestie"
		"surface_ruins": return "Rovine"
	return "Sito Selvaggio"
