class_name WorldGenerator
extends RefCounted
# [redesign-v2 Fase 7] Generatore deterministico dell'overworld v2 (300×300).
# Pipeline 8-step. Target tempo: <2 secondi.
# Vedi plan_overworld_system.md.

const _OvConsts = preload("res://scripts/world/OverworldConstants.gd")
const _SiteCls  = preload("res://scripts/world/Site.gd")

# ── Seeds per fase (XOR con world_seed per determinismo) ─────────────────────
const SEED_SHAPE:  int = 0x5DA0_5E01
const SEED_ELEV:   int = 0xE1E0_AC30
const SEED_RIVERS: int = 0x91FE_2503
const SEED_MOIST:  int = 0x5021_91A5
const SEED_POWERS: int = 0xC0E0_25D1
const SEED_SITES:  int = 0xA0C0_E351
const SEED_ROADS:  int = 0x20AD_5CD2

# ── Parametri ────────────────────────────────────────────────────────────────
const N_POWER_CENTERS:    int = 4   # 1 cattedra + 3 signorie
const N_SETTLEMENTS:      int = 20
const N_DUNGEON_ENTRANCES: int = 10
const N_WILD_SITES:       int = 25
const N_RIVERS_MIN:       int = 3
const N_RIVERS_MAX:       int = 5
const MIN_SITE_DIST:      int = 12  # tile minimi tra site (esclusi cities)
const MIN_CITY_DIST:      int = 35  # tile minimi tra power centers

const RIDGE_NORTH_Y_FRAC: float = 0.20   # dorsale al 20% dall'alto

# ── Faction IDs ───────────────────────────────────────────────────────────────
const FACTION_CATTEDRA: String = "cattedra_canone"
const FACTION_ALMERICI: String = "signoria_almerici"
const FACTION_VALTIERI: String = "signoria_valtieri"
const FACTION_MALCORVI: String = "signoria_malcorvi"


# ── Entry point ───────────────────────────────────────────────────────────────

static func generate(seed: int) -> void:
	var t0: int = Time.get_ticks_msec()
	WorldData.initialize(seed)

	print("[WorldGenerator] step 1/8: shape mask…")
	_step_shape(seed ^ SEED_SHAPE)

	print("[WorldGenerator] step 2/8: elevation…")
	_step_elevation(seed ^ SEED_ELEV)

	print("[WorldGenerator] step 3/8: rivers…")
	_step_rivers(seed ^ SEED_RIVERS)

	print("[WorldGenerator] step 4/8: ecoregions…")
	_step_ecoregions(seed ^ SEED_MOIST)

	print("[WorldGenerator] step 5/8: power centers…")
	var power_centers: Array = _step_power_centers(seed ^ SEED_POWERS)

	print("[WorldGenerator] step 6/8: voronoi…")
	_step_voronoi(power_centers)

	print("[WorldGenerator] step 7/8: sites…")
	_step_sites(seed ^ SEED_SITES, power_centers)

	print("[WorldGenerator] step 8/8: roads…")
	_step_roads(seed ^ SEED_ROADS)

	var t1: int = Time.get_ticks_msec()
	print("[WorldGenerator] done in %d ms — %d sites" % [t1 - t0, WorldData.sites.size()])


# ── Helper: index conversion ─────────────────────────────────────────────────

static func _idx(x: int, y: int) -> int:
	return y * _OvConsts.WORLD_SIZE_TILES + x


static func _in_bounds(x: int, y: int) -> bool:
	var w: int = _OvConsts.WORLD_SIZE_TILES
	return x >= 0 and y >= 0 and x < w and y < w


# ═══════════════════════════════════════════════════════════════════════════
# STEP 1 — Shape mask (land/sea + coast)
# ═══════════════════════════════════════════════════════════════════════════
# Genera una forma di "regione costiera": mare a sud, terra a nord.
# Noise + bias direzionale; smoothing finale per eliminare isolette.

static func _step_shape(phase_seed: int) -> void:
	var w: int = _OvConsts.WORLD_SIZE_TILES
	var noise := FastNoiseLite.new()
	noise.seed = phase_seed
	noise.frequency = 0.012
	noise.fractal_octaves = 3

	var land_mask := PackedByteArray()
	land_mask.resize(_OvConsts.WORLD_TOTAL_TILES)

	# Costruisco una land mask iniziale con bias direzionale.
	# Asse di terra: il valore "land_bias" cresce muovendosi verso nord.
	# La costa esce naturalmente nella fascia centro-sud.
	for y in w:
		var north_bias: float = 1.0 - float(y) / float(w)   # 1.0 a y=0 (nord), 0.0 a y=w-1 (sud)
		# Forzo terra a nord, mare a sud
		var land_bias: float = north_bias * 1.4 - 0.4    # → [-0.4 .. 1.0]
		for x in w:
			var n: float = noise.get_noise_2d(float(x), float(y))   # -1..1
			# Bordi est/ovest: leggero pinch verso mare
			var edge_x: float = abs(float(x) - float(w) * 0.5) / float(w * 0.5)  # 0 al centro, 1 ai bordi
			var edge_penalty: float = edge_x * edge_x * 0.20
			var v: float = land_bias + n * 0.55 - edge_penalty
			land_mask[y * w + x] = 1 if v > 0.0 else 0

	# Smoothing 3×3 majority per 2 pass — elimina isolette e tendril.
	for pass_i in 2:
		var smoothed := land_mask.duplicate()
		for y in range(1, w - 1):
			for x in range(1, w - 1):
				var count: int = 0
				for dy in [-1, 0, 1]:
					for dx in [-1, 0, 1]:
						count += int(land_mask[(y + dy) * w + (x + dx)])
				smoothed[y * w + x] = 1 if count >= 5 else 0
		land_mask = smoothed

	# Scrivi nella WorldData.ecoregion come PLAINS (placeholder) o SEA.
	for y in w:
		for x in w:
			var i: int = y * w + x
			WorldData.ecoregion[i] = _OvConsts.Ecoregion.PLAINS if land_mask[i] == 1 else _OvConsts.Ecoregion.SEA

	# Mark coast cells (land adiacente a sea, 4-conn).
	for y in w:
		for x in w:
			var i: int = y * w + x
			if WorldData.ecoregion[i] == _OvConsts.Ecoregion.SEA:
				continue
			var is_coast: bool = false
			for off in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
				var nx: int = x + off.x
				var ny: int = y + off.y
				if not _in_bounds(nx, ny):
					continue
				if WorldData.ecoregion[ny * w + nx] == _OvConsts.Ecoregion.SEA:
					is_coast = true
					break
			if is_coast:
				WorldData.flags[i] = WorldData.flags[i] | WorldData.FLAG_COAST


# ═══════════════════════════════════════════════════════════════════════════
# STEP 2 — Elevation
# ═══════════════════════════════════════════════════════════════════════════
# Gradient nord (alto) → sud (basso) + noise + dorsale principale.

static func _step_elevation(phase_seed: int) -> void:
	var w: int = _OvConsts.WORLD_SIZE_TILES
	var noise_lo := FastNoiseLite.new()
	noise_lo.seed = phase_seed
	noise_lo.frequency = 0.008
	noise_lo.fractal_octaves = 3

	var noise_hi := FastNoiseLite.new()
	noise_hi.seed = phase_seed ^ 0x77AA_BB44
	noise_hi.frequency = 0.025
	noise_hi.fractal_octaves = 4

	var ridge_y: float = float(w) * RIDGE_NORTH_Y_FRAC

	for y in w:
		var dist_to_ridge: float = abs(float(y) - ridge_y) / float(w)
		# Gradient nord/sud: 1.0 al ridge_y, decresce verso sud
		var grad: float = clampf(1.0 - float(y) / float(w) * 0.9, 0.0, 1.0)
		# Ridge bonus: alto vicino alla dorsale
		var ridge_bonus: float = clampf(1.0 - dist_to_ridge * 4.5, 0.0, 1.0)
		for x in w:
			var i: int = y * w + x
			if WorldData.ecoregion[i] == _OvConsts.Ecoregion.SEA:
				WorldData.elevation[i] = 0.0
				continue
			var n_lo: float = (noise_lo.get_noise_2d(float(x), float(y)) + 1.0) * 0.5  # 0..1
			var n_hi: float = (noise_hi.get_noise_2d(float(x), float(y)) + 1.0) * 0.5
			var noise_mix: float = n_lo * 0.6 + n_hi * 0.4
			# Combinazione: base = grad * 0.35 + ridge_bonus * 0.55 + noise * 0.25
			var elev: float = grad * 0.30 + ridge_bonus * 0.60 + noise_mix * 0.30
			# Coast forzata bassa
			if (WorldData.flags[i] & WorldData.FLAG_COAST) != 0:
				elev = minf(elev, 0.12)
			WorldData.elevation[i] = clampf(elev, 0.02, 1.0)


# ═══════════════════════════════════════════════════════════════════════════
# STEP 3 — Rivers
# ═══════════════════════════════════════════════════════════════════════════
# Pick 3-5 sources ad alta quota, trace steepest descent fino a sea/coast.

static func _step_rivers(phase_seed: int) -> void:
	var w: int = _OvConsts.WORLD_SIZE_TILES
	var rng := RandomNumberGenerator.new()
	rng.seed = phase_seed
	var n_rivers: int = rng.randi_range(N_RIVERS_MIN, N_RIVERS_MAX)

	# Trova candidati source: tile con elevation > 0.65 in fascia nord (y < w*0.4)
	var sources: Array[Vector2i] = []
	var attempts: int = 0
	while sources.size() < n_rivers and attempts < 200:
		attempts += 1
		var sx: int = rng.randi_range(20, w - 20)
		var sy: int = rng.randi_range(int(float(w) * RIDGE_NORTH_Y_FRAC) - 10, int(float(w) * RIDGE_NORTH_Y_FRAC) + 25)
		sy = clampi(sy, 5, w - 5)
		if WorldData.ecoregion[sy * w + sx] == _OvConsts.Ecoregion.SEA:
			continue
		if WorldData.elevation[sy * w + sx] < 0.55:
			continue
		# Distanza minima 25 tile dagli altri source
		var too_close: bool = false
		for s in sources:
			if (s - Vector2i(sx, sy)).length() < 25.0:
				too_close = true
				break
		if too_close:
			continue
		sources.append(Vector2i(sx, sy))

	# Trace ogni source con steepest descent (8-conn), max 600 step.
	for src in sources:
		var x: int = src.x
		var y: int = src.y
		var visited: Dictionary = {}
		for step in 600:
			var i: int = y * w + x
			if WorldData.ecoregion[i] == _OvConsts.Ecoregion.SEA:
				break
			if visited.has(i):
				break  # loop interno
			visited[i] = true
			WorldData.flags[i] = WorldData.flags[i] | WorldData.FLAG_RIVER

			# Trova il vicino con elevation più bassa
			var best_nx: int = -1
			var best_ny: int = -1
			var best_elev: float = WorldData.elevation[i]
			for dy in [-1, 0, 1]:
				for dx in [-1, 0, 1]:
					if dx == 0 and dy == 0:
						continue
					var nx: int = x + dx
					var ny: int = y + dy
					if not _in_bounds(nx, ny):
						continue
					var ne: float = WorldData.elevation[ny * w + nx]
					if ne < best_elev:
						best_elev = ne
						best_nx = nx
						best_ny = ny
			if best_nx < 0:
				# Bloccato in un pit: termina (creiamo lake se area piatta)
				break
			x = best_nx
			y = best_ny


# ═══════════════════════════════════════════════════════════════════════════
# STEP 4 — Ecoregions
# ═══════════════════════════════════════════════════════════════════════════
# Compute moisture (distance from sea + rivers + noise) → classify per
# elev × moisture × flags. Lookup semplificato.

static func _step_ecoregions(phase_seed: int) -> void:
	var w: int = _OvConsts.WORLD_SIZE_TILES
	var n: int = _OvConsts.WORLD_TOTAL_TILES

	# Distance from sea (BFS multi-source).
	var dist_sea: PackedInt32Array = _bfs_distance_from_flag(true, false)
	# Distance from river/lake.
	var dist_river: PackedInt32Array = _bfs_distance_from_flag(false, true)

	var noise := FastNoiseLite.new()
	noise.seed = phase_seed
	noise.frequency = 0.025
	noise.fractal_octaves = 3

	for y in w:
		for x in w:
			var i: int = y * w + x
			if WorldData.ecoregion[i] == _OvConsts.Ecoregion.SEA:
				continue
			# Compute moisture 0..1
			var ds: float = clampf(float(dist_sea[i]) / 60.0, 0.0, 1.0)   # 0 vicino mare, 1 lontano
			var dr: float = clampf(float(dist_river[i]) / 30.0, 0.0, 1.0) # 0 sul fiume, 1 lontano
			var sea_moist: float = 1.0 - ds
			var river_moist: float = 1.0 - dr
			var noise_moist: float = (noise.get_noise_2d(float(x), float(y)) + 1.0) * 0.5
			var moisture: float = clampf(0.20 + 0.40 * sea_moist + 0.40 * river_moist + 0.15 * noise_moist, 0.0, 1.0)

			var elev: float = WorldData.elevation[i]
			var f: int = WorldData.flags[i]

			# Classify
			var eco: int = _OvConsts.Ecoregion.PLAINS
			if (f & WorldData.FLAG_COAST) != 0:
				eco = _OvConsts.Ecoregion.COAST
			elif (f & WorldData.FLAG_RIVER) != 0:
				eco = _OvConsts.Ecoregion.RIVERLAND
			elif elev > 0.88:
				eco = _OvConsts.Ecoregion.MOUNTAIN_PEAK
			elif elev > 0.70:
				eco = _OvConsts.Ecoregion.MOUNTAIN
			elif elev > 0.55:
				eco = _OvConsts.Ecoregion.HIGHLANDS
			elif elev > 0.38:
				# Banda hills: moisture decide
				if moisture > 0.65:
					eco = _OvConsts.Ecoregion.FOREST
				elif moisture < 0.30:
					eco = _OvConsts.Ecoregion.DRY_HILLS
				else:
					eco = _OvConsts.Ecoregion.HILLS
			else:
				# Banda plains
				if elev < 0.15 and moisture > 0.70:
					eco = _OvConsts.Ecoregion.WETLANDS
				elif moisture > 0.65:
					eco = _OvConsts.Ecoregion.FOREST
				elif moisture < 0.25:
					eco = _OvConsts.Ecoregion.DRY_HILLS
				else:
					eco = _OvConsts.Ecoregion.PLAINS

			WorldData.ecoregion[i] = eco

	# Dense forest pass: forest cells con >=6 vicini forest → dense_forest
	var snapshot: PackedByteArray = WorldData.ecoregion.duplicate()
	for y in range(1, w - 1):
		for x in range(1, w - 1):
			var i: int = y * w + x
			if snapshot[i] != _OvConsts.Ecoregion.FOREST:
				continue
			var fc: int = 0
			for dy in [-1, 0, 1]:
				for dx in [-1, 0, 1]:
					if dx == 0 and dy == 0:
						continue
					if snapshot[(y + dy) * w + (x + dx)] == _OvConsts.Ecoregion.FOREST:
						fc += 1
			if fc >= 6:
				WorldData.ecoregion[i] = _OvConsts.Ecoregion.DENSE_FOREST


# BFS multi-source da tutte le cell con flag specificato.
# from_sea=true → sources sono tile SEA. from_river=true → sources sono FLAG_RIVER|FLAG_LAKE.
static func _bfs_distance_from_flag(from_sea: bool, from_river: bool) -> PackedInt32Array:
	var w: int = _OvConsts.WORLD_SIZE_TILES
	var n: int = _OvConsts.WORLD_TOTAL_TILES
	var dist := PackedInt32Array()
	dist.resize(n)
	for i in n:
		dist[i] = 99999
	var queue: PackedInt32Array = PackedInt32Array()
	for y in w:
		for x in w:
			var i: int = y * w + x
			var source: bool = false
			if from_sea and WorldData.ecoregion[i] == _OvConsts.Ecoregion.SEA:
				source = true
			elif from_river and (WorldData.flags[i] & (WorldData.FLAG_RIVER | WorldData.FLAG_LAKE)) != 0:
				source = true
			if source:
				dist[i] = 0
				queue.append(i)
	var head: int = 0
	while head < queue.size():
		var idx: int = queue[head]
		head += 1
		var ix: int = idx % w
		var iy: int = idx / w
		var d_next: int = dist[idx] + 1
		for off in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
			var nx: int = ix + off.x
			var ny: int = iy + off.y
			if nx < 0 or ny < 0 or nx >= w or ny >= w:
				continue
			var nidx: int = ny * w + nx
			if dist[nidx] > d_next:
				dist[nidx] = d_next
				queue.append(nidx)
	return dist


# ═══════════════════════════════════════════════════════════════════════════
# STEP 5 — Power centers
# ═══════════════════════════════════════════════════════════════════════════
# 4 entry: cattedra + 3 signorie. Score-based + Poisson disk.

static func _step_power_centers(phase_seed: int) -> Array:
	var w: int = _OvConsts.WORLD_SIZE_TILES
	var rng := RandomNumberGenerator.new()
	rng.seed = phase_seed

	# Score ogni tile candidato.
	# +4 plains, +3 riverland, +2 hills, +1.5 coast, +0.5 forest. -∞ sea/peak/dense.
	# +bonus interno (dist da mare > 30 tile), penalty bordo mappa.
	var dist_sea: PackedInt32Array = _bfs_distance_from_flag(true, false)
	var candidates: Array = []

	for y in range(8, w - 8):
		for x in range(8, w - 8):
			var i: int = y * w + x
			var eco: int = WorldData.ecoregion[i]
			if eco == _OvConsts.Ecoregion.SEA \
					or eco == _OvConsts.Ecoregion.MOUNTAIN_PEAK \
					or eco == _OvConsts.Ecoregion.DENSE_FOREST \
					or eco == _OvConsts.Ecoregion.MOUNTAIN \
					or eco == _OvConsts.Ecoregion.WETLANDS:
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
			# Bonus river vicino
			if (WorldData.flags[i] & WorldData.FLAG_RIVER) != 0:
				score += 2.0
			# Bonus interno (lontano dal mare)
			if dist_sea[i] > 30:
				score += 1.5
			# Penalty bordo
			var edge_pen: float = max(0.0, 50.0 - float(min(x, min(y, min(w - x, w - y))))) * 0.02
			score -= edge_pen
			# Jitter random per spezzare ties
			score += rng.randf() * 0.3
			if score > 1.5:
				candidates.append({"pos": Vector2i(x, y), "score": score})

	# Sort score desc
	candidates.sort_custom(func(a, b): return a["score"] > b["score"])

	# Pick greedy best-first con Poisson disk.
	var picked: Array = []
	for c in candidates:
		if picked.size() >= N_POWER_CENTERS:
			break
		var pos: Vector2i = c["pos"]
		var too_close: bool = false
		for p in picked:
			if (pos - (p["pos"] as Vector2i)).length() < MIN_CITY_DIST:
				too_close = true
				break
		if not too_close:
			picked.append(c)

	# Fallback: se non riesco a piazzarne 4, riduci min dist
	if picked.size() < N_POWER_CENTERS:
		picked.clear()
		for c in candidates:
			if picked.size() >= N_POWER_CENTERS:
				break
			var pos: Vector2i = c["pos"]
			var too_close: bool = false
			for p in picked:
				if (pos - (p["pos"] as Vector2i)).length() < float(MIN_CITY_DIST) * 0.7:
					too_close = true
					break
			if not too_close:
				picked.append(c)

	# Assegna power_id e faction_id.
	# id 1 = cattedra (più vicino al centroide della mainland)
	# id 2..4 = signorie (Almerici, Valtieri, Malcorvi)
	var factions: Array = [FACTION_CATTEDRA, FACTION_ALMERICI, FACTION_VALTIERI, FACTION_MALCORVI]

	# Centroide mainland
	var land_count: int = 0
	var sum_x: int = 0
	var sum_y: int = 0
	for y in w:
		for x in w:
			if WorldData.ecoregion[y * w + x] != _OvConsts.Ecoregion.SEA:
				sum_x += x
				sum_y += y
				land_count += 1
	var cx: float = float(sum_x) / max(1.0, float(land_count))
	var cy: float = float(sum_y) / max(1.0, float(land_count))

	# Pick centro più vicino al centroide → cattedra
	picked.sort_custom(func(a, b):
		var pa: Vector2i = a["pos"]
		var pb: Vector2i = b["pos"]
		var da: float = (Vector2(pa.x - cx, pa.y - cy)).length()
		var db: float = (Vector2(pb.x - cx, pb.y - cy)).length()
		return da < db
	)

	# Ora picked[0] = cattedra; picked[1..3] = signorie
	var result: Array = []
	for idx in picked.size():
		var p: Dictionary = picked[idx]
		var fid: String = factions[idx] if idx < factions.size() else ""
		result.append({
			"id": idx + 1,
			"position": p["pos"],
			"faction_id": fid,
		})

	return result


# ═══════════════════════════════════════════════════════════════════════════
# STEP 6 — Voronoi cost-weighted
# ═══════════════════════════════════════════════════════════════════════════
# Dijkstra multi-source con costo per ecoregione. Scrive WorldData.power_id.

static func _step_voronoi(power_centers: Array) -> void:
	var w: int = _OvConsts.WORLD_SIZE_TILES
	var n: int = _OvConsts.WORLD_TOTAL_TILES

	var dist: PackedFloat32Array = PackedFloat32Array()
	dist.resize(n)
	var cost_field: PackedFloat32Array = PackedFloat32Array()
	cost_field.resize(n)
	for i in n:
		dist[i] = 1e9
		cost_field[i] = _voronoi_cost(WorldData.ecoregion[i])

	# Heap come (priority, idx) — implementato come Array di Dictionary.
	# Per 90k cells anche un binary heap basico va bene.
	var heap: Array = []

	for pc in power_centers:
		var pos: Vector2i = pc["position"]
		var idx: int = pos.y * w + pos.x
		dist[idx] = 0.0
		WorldData.power_id[idx] = int(pc["id"])
		heap.append({"d": 0.0, "i": idx})

	while heap.size() > 0:
		# Pop min (linear scan — sufficiente per 90k entries)
		var min_idx: int = 0
		for j in range(1, heap.size()):
			if heap[j]["d"] < heap[min_idx]["d"]:
				min_idx = j
		var cur: Dictionary = heap[min_idx]
		heap.remove_at(min_idx)
		var cd: float = cur["d"]
		var ci: int = cur["i"]
		if cd > dist[ci]:
			continue
		var cpid: int = WorldData.power_id[ci]
		var cx: int = ci % w
		var cy: int = ci / w
		for off in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
			var nx: int = cx + off.x
			var ny: int = cy + off.y
			if nx < 0 or ny < 0 or nx >= w or ny >= w:
				continue
			var nidx: int = ny * w + nx
			var ncost: float = cost_field[nidx]
			if ncost >= 1e8:
				continue  # impassabile
			var nd: float = cd + ncost
			if nd < dist[nidx]:
				dist[nidx] = nd
				WorldData.power_id[nidx] = cpid
				heap.append({"d": nd, "i": nidx})


static func _voronoi_cost(eco: int) -> float:
	match eco:
		_OvConsts.Ecoregion.SEA:           return 1e9   # impassabile per voronoi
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


# ═══════════════════════════════════════════════════════════════════════════
# STEP 7 — Sites placement
# ═══════════════════════════════════════════════════════════════════════════
# Cities sui power centers + Poisson per settlement/dungeon/wild.

static func _step_sites(phase_seed: int, power_centers: Array) -> void:
	var w: int = _OvConsts.WORLD_SIZE_TILES
	var rng := RandomNumberGenerator.new()
	rng.seed = phase_seed

	# 7a. Cities: 1 per power center (la cattedra è una "city" speciale per ora)
	for pc in power_centers:
		var pos: Vector2i = pc["position"]
		var fid: String   = str(pc["faction_id"])
		var pid: int      = int(pc["id"])
		var site_id: String = "city_%d" % pid
		var s := _SiteCls.new()
		s.id = site_id
		s.position = pos
		s.site_type = _SiteCls.TYPE_CITY
		s.local_map_template = ""  # placeholder
		s.faction_id = fid
		s.display_name = _city_name_for_faction(fid)
		WorldData.add_site(s)

	# 7b. Settlements: Poisson + scoring per ecoregione.
	var settlement_candidates: Array = _collect_walkable_with_score()
	settlement_candidates.shuffle()  # randomizza prima del filtro
	var settlements_placed: int = 0
	for c in settlement_candidates:
		if settlements_placed >= N_SETTLEMENTS:
			break
		var pos: Vector2i = c["pos"]
		if _too_close_to_any_site(pos, MIN_SITE_DIST):
			continue
		var pid: int = WorldData.power_id[pos.y * w + pos.x]
		var fid: String = _faction_for_power_id(pid, power_centers)
		var s := _SiteCls.new()
		s.id = "settlement_%d_%d" % [pos.x, pos.y]
		s.position = pos
		s.site_type = _SiteCls.TYPE_SETTLEMENT
		s.faction_id = fid
		s.display_name = "Insediamento"
		WorldData.add_site(s)
		settlements_placed += 1

	# 7c. Dungeon entrances: in ecoregioni "wild" (forest, mountain, highlands, dry_hills)
	var dungeon_placed: int = 0
	var dungeon_candidates: Array = _collect_wild_candidates(["forest", "mountain", "highlands", "dry_hills"])
	dungeon_candidates.shuffle()
	for pos_v in dungeon_candidates:
		if dungeon_placed >= N_DUNGEON_ENTRANCES:
			break
		var pos: Vector2i = pos_v as Vector2i
		if _too_close_to_any_site(pos, MIN_SITE_DIST):
			continue
		var pid: int = WorldData.power_id[pos.y * w + pos.x]
		var fid: String = _faction_for_power_id(pid, power_centers)
		var s := _SiteCls.new()
		s.id = "dungeon_%d_%d" % [pos.x, pos.y]
		s.position = pos
		s.site_type = _SiteCls.TYPE_DUNGEON_ENTRANCE
		s.faction_id = fid
		s.display_name = "Ingresso"
		WorldData.add_site(s)
		dungeon_placed += 1

	# 7d. Wild sites: sparsi in qualsiasi ecoregione walkable
	var wild_placed: int = 0
	settlement_candidates.shuffle()  # riusa candidati
	for c in settlement_candidates:
		if wild_placed >= N_WILD_SITES:
			break
		var pos: Vector2i = c["pos"]
		if _too_close_to_any_site(pos, 8):  # distanza minore per wild
			continue
		var pid: int = WorldData.power_id[pos.y * w + pos.x]
		var fid: String = _faction_for_power_id(pid, power_centers)
		var s := _SiteCls.new()
		s.id = "wild_%d_%d" % [pos.x, pos.y]
		s.position = pos
		s.site_type = _SiteCls.TYPE_WILD
		s.faction_id = fid
		# [redesign-v2 Fase 12] Sub-type wild basato su ecoregione + jitter:
		# - bandit_camp: ecoregioni "abitabili" (plains/hills/forest/dry_hills)
		# - creature_lair: ecoregioni selvagge (mountain/highlands/wetlands/dense_forest)
		# - surface_ruins: ovunque, probabilità minore
		var eco_name: String = _OvConsts.ECOREGION_NAMES[int(WorldData.ecoregion[pos.y * w + pos.x])]
		var sub_type: String = _pick_wild_subtype(eco_name, rng)
		s.local_map_template = sub_type
		s.display_name = _wild_display_name(sub_type)
		WorldData.add_site(s)
		wild_placed += 1

	print("[WorldGenerator]   %d cities + %d settlements + %d dungeons + %d wild" % [
		power_centers.size(), settlements_placed, dungeon_placed, wild_placed
	])


static func _collect_walkable_with_score() -> Array:
	var w: int = _OvConsts.WORLD_SIZE_TILES
	var arr: Array = []
	for y in range(5, w - 5):
		for x in range(5, w - 5):
			var i: int = y * w + x
			if not WorldData.is_walkable(x, y):
				continue
			var eco: int = WorldData.ecoregion[i]
			# Skip eco non-insediabili
			if eco == _OvConsts.Ecoregion.MOUNTAIN or eco == _OvConsts.Ecoregion.WETLANDS:
				continue
			arr.append({"pos": Vector2i(x, y)})
	return arr


static func _collect_wild_candidates(eco_names: Array) -> Array:
	var w: int = _OvConsts.WORLD_SIZE_TILES
	var arr: Array = []
	for y in range(5, w - 5):
		for x in range(5, w - 5):
			var i: int = y * w + x
			if not WorldData.is_walkable(x, y):
				continue
			var eco: int = WorldData.ecoregion[i]
			var name: String = _OvConsts.ECOREGION_NAMES[eco]
			if name in eco_names:
				arr.append(Vector2i(x, y))
	return arr


static func _too_close_to_any_site(pos: Vector2i, min_dist: int) -> bool:
	var md2: int = min_dist * min_dist
	for s: Site in WorldData.sites:
		var dx: int = pos.x - s.position.x
		var dy: int = pos.y - s.position.y
		if dx * dx + dy * dy < md2:
			return true
	return false


static func _city_name_for_faction(fid: String) -> String:
	match fid:
		FACTION_CATTEDRA: return "Sede del Canone"
		FACTION_ALMERICI: return "Castello Almerici"
		FACTION_VALTIERI: return "Borgo Valtieri"
		FACTION_MALCORVI: return "Rocca Malcorvi"
	return "Capoluogo"


static func _faction_for_power_id(pid: int, power_centers: Array) -> String:
	for pc in power_centers:
		if int(pc["id"]) == pid:
			return str(pc["faction_id"])
	return ""


# [redesign-v2 Fase 12 hotfix] Wild sub-type bilanciato.
# - 20% surface_ruins (qualunque ecoregione, "rovine sparse" rare)
# - Restante 80%: bandit vs lair pesato per ecoregione.
#   plains/coast/riverland → bias bandit (75%)
#   hills/dry_hills        → bandit (60%)
#   forest                 → bandit (40%)
#   dense_forest/highlands → lair (15% bandit)
#   wetlands               → lair (10% bandit)
static func _pick_wild_subtype(eco_name: String, rng: RandomNumberGenerator) -> String:
	if rng.randf() < 0.20:
		return "surface_ruins"
	var bandit_bias: float = 0.50
	match eco_name:
		"plains", "coast", "riverland":
			bandit_bias = 0.75
		"hills", "dry_hills":
			bandit_bias = 0.60
		"forest":
			bandit_bias = 0.40
		"dense_forest", "highlands":
			bandit_bias = 0.15
		"wetlands", "mountain", "mountain_peak":
			bandit_bias = 0.10
	if rng.randf() < bandit_bias:
		return "bandit_camp"
	return "creature_lair"


static func _wild_display_name(sub_type: String) -> String:
	match sub_type:
		"bandit_camp":    return "Accampamento Fuorilegge"
		"creature_lair":  return "Tana di Bestie"
		"surface_ruins":  return "Rovine"
	return "Sito Selvaggio"


# ═══════════════════════════════════════════════════════════════════════════
# STEP 8 — Roads
# ═══════════════════════════════════════════════════════════════════════════
# MST Kruskal tra le cities + A* cost-weighted per ogni edge. Mark FLAG_ROAD.

static func _step_roads(_phase_seed: int) -> void:
	var w: int = _OvConsts.WORLD_SIZE_TILES

	var cities: Array = []
	for s: Site in WorldData.sites:
		if s.site_type == _SiteCls.TYPE_CITY:
			cities.append(s.position)
	if cities.size() < 2:
		return

	# Build all edges (n choose 2)
	var edges: Array = []
	for i in cities.size():
		for j in range(i + 1, cities.size()):
			var p1: Vector2i = cities[i]
			var p2: Vector2i = cities[j]
			var d: float = Vector2(p1.x - p2.x, p1.y - p2.y).length()
			edges.append({"a": i, "b": j, "w": d})
	edges.sort_custom(func(a, b): return a["w"] < b["w"])

	# MST Kruskal con Union-Find
	var parent: PackedInt32Array = PackedInt32Array()
	parent.resize(cities.size())
	for i in cities.size():
		parent[i] = i
	var mst_edges: Array = []
	for e in edges:
		var ra: int = _uf_find(parent, int(e["a"]))
		var rb: int = _uf_find(parent, int(e["b"]))
		if ra != rb:
			parent[ra] = rb
			mst_edges.append(e)
			if mst_edges.size() == cities.size() - 1:
				break

	# Trace A* per ogni MST edge
	for e in mst_edges:
		var from: Vector2i = cities[int(e["a"])]
		var to: Vector2i   = cities[int(e["b"])]
		var path: Array = _astar_road(from, to)
		for pos_v in path:
			var pos: Vector2i = pos_v as Vector2i
			var i: int = pos.y * w + pos.x
			WorldData.flags[i] = WorldData.flags[i] | WorldData.FLAG_ROAD


static func _uf_find(parent: PackedInt32Array, x: int) -> int:
	while parent[x] != x:
		parent[x] = parent[parent[x]]   # path compression
		x = parent[x]
	return x


# A* cost-weighted su 300×300. Heap come Array di Dictionary {f, idx}.
static func _astar_road(from: Vector2i, to: Vector2i) -> Array:
	var w: int = _OvConsts.WORLD_SIZE_TILES
	var n: int = _OvConsts.WORLD_TOTAL_TILES
	var g: PackedFloat32Array = PackedFloat32Array()
	g.resize(n)
	var came_from: PackedInt32Array = PackedInt32Array()
	came_from.resize(n)
	for i in n:
		g[i] = 1e9
		came_from[i] = -1
	var from_idx: int = from.y * w + from.x
	var to_idx: int = to.y * w + to.x
	g[from_idx] = 0.0
	var open_heap: Array = [{"f": 0.0, "i": from_idx}]
	var closed: PackedByteArray = PackedByteArray()
	closed.resize(n)

	while open_heap.size() > 0:
		# Pop min (linear scan per semplicità — 300×300 ce la fa)
		var min_idx: int = 0
		for j in range(1, open_heap.size()):
			if open_heap[j]["f"] < open_heap[min_idx]["f"]:
				min_idx = j
		var cur: Dictionary = open_heap[min_idx]
		open_heap.remove_at(min_idx)
		var ci: int = cur["i"]
		if closed[ci] == 1:
			continue
		closed[ci] = 1
		if ci == to_idx:
			break
		var cx: int = ci % w
		var cy: int = ci / w
		for off in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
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
			# Convergence bonus: se il vicino è già road, costo dimezzato
			if (WorldData.flags[nidx] & WorldData.FLAG_ROAD) != 0:
				ncost *= 0.3
			var ng: float = g[ci] + ncost
			if ng < g[nidx]:
				g[nidx] = ng
				came_from[nidx] = ci
				var h: float = abs(nx - to.x) + abs(ny - to.y)
				open_heap.append({"f": ng + h, "i": nidx})

	# Reconstruct path
	var path: Array = []
	var cur_i: int = to_idx
	while cur_i != -1 and cur_i != from_idx:
		path.append(Vector2i(cur_i % w, cur_i / w))
		cur_i = came_from[cur_i]
	if cur_i == from_idx:
		path.append(from)
	path.reverse()
	return path


static func _road_cost(eco: int, _flag: int) -> float:
	match eco:
		_OvConsts.Ecoregion.SEA:           return 1e9
		_OvConsts.Ecoregion.MOUNTAIN_PEAK: return 1e9
		_OvConsts.Ecoregion.DENSE_FOREST:  return 1e9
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
