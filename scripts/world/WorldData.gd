extends Node
# [redesign-v2 Fase 6] WorldData — storage piatto dell'overworld v2 (300×300).
# Tutto in RAM (~720 KB totali). Nessun chunk streaming.
# Vedi plan_overworld_system.md.

const _OvConsts = preload("res://scripts/world/OverworldConstants.gd")
const _SiteScript = preload("res://scripts/world/Site.gd")

# ── Format binario ────────────────────────────────────────────────────────────
const MAGIC_BYTES:     Array = [0x57, 0x44, 0x41, 0x54]  # "WDAT"
const FORMAT_VERSION:  int   = 2  # v2: 400×400 + LAKE eco + FLAG_BIG_RIVER + FLAG_BRIDGE

# ── Flag bits (ecoregion tile flags) ──────────────────────────────────────────
const FLAG_RIVER:     int = 1
const FLAG_COAST:     int = 2
const FLAG_ROAD:      int = 4
const FLAG_LAKE:      int = 8
const FLAG_BIG_RIVER: int = 16
const FLAG_BRIDGE:    int = 32

# ── Stato ─────────────────────────────────────────────────────────────────────
var is_initialized: bool = false
var world_seed: int = 0

# Storage piatto (indicizzato come y * WORLD_SIZE_TILES + x).
# Tutti dimensionati a WORLD_TOTAL_TILES (90.000) dopo initialize().
var ecoregion: PackedByteArray    = PackedByteArray()    # indice in _OvConsts.Ecoregion (0..12)
var elevation: PackedFloat32Array = PackedFloat32Array() # 0.0..1.0
var flags:     PackedByteArray    = PackedByteArray()    # bitmask FLAG_RIVER/COAST/ROAD/LAKE
var power_id:  PackedByteArray    = PackedByteArray()    # 0=nessuno, 1+ = signoria index

# Sites: Array di Site (~50-70 entries dopo generation)
var sites: Array[Site] = []

# FOW bitmask globale (1 bit/tile). Dimensione = FOW_BYTES (20.000 byte).
var world_revealed_tiles: PackedByteArray = PackedByteArray()


# ── Lifecycle ─────────────────────────────────────────────────────────────────

# Alloca arrays vuoti (tutti zero). Da chiamare quando si crea un nuovo mondo.
# La generation procedurale (Fase 7) popolerà i dati.
func initialize(seed_val: int) -> void:
	world_seed = seed_val
	var n: int = _OvConsts.WORLD_TOTAL_TILES

	ecoregion.resize(n)
	ecoregion.fill(_OvConsts.Ecoregion.SEA)
	elevation.resize(n)
	elevation.fill(0.0)
	flags.resize(n)
	flags.fill(0)
	power_id.resize(n)
	power_id.fill(0)

	sites = []

	world_revealed_tiles.resize(_OvConsts.FOW_BYTES)
	world_revealed_tiles.fill(0)

	is_initialized = true


# Reset a stato non-inizializzato (es. uscita al menu).
func reset() -> void:
	is_initialized = false
	world_seed = 0
	ecoregion.clear()
	elevation.clear()
	flags.clear()
	power_id.clear()
	sites.clear()
	world_revealed_tiles.clear()


# ── Coordinate / accessor base ────────────────────────────────────────────────

# Conversione (x, y) → indice piatto. Nessun bounds check (responsabilità del caller).
func idx(x: int, y: int) -> int:
	return y * _OvConsts.WORLD_SIZE_TILES + x


func in_bounds(x: int, y: int) -> bool:
	return x >= 0 and y >= 0 \
			and x < _OvConsts.WORLD_SIZE_TILES \
			and y < _OvConsts.WORLD_SIZE_TILES


# Restituisce un Dictionary con tutti i dati del tile (None-safe).
func get_tile(x: int, y: int) -> Dictionary:
	if not is_initialized or not in_bounds(x, y):
		return {
			"ecoregion": _OvConsts.Ecoregion.SEA,
			"elevation": 0.0,
			"flags":     0,
			"power_id":  0,
			"site_id":   "",
		}
	var i: int = idx(x, y)
	return {
		"ecoregion": ecoregion[i],
		"elevation": elevation[i],
		"flags":     flags[i],
		"power_id":  power_id[i],
		"site_id":   _site_id_at(Vector2i(x, y)),
	}


# Walkability v2: SEA/LAKE/MOUNTAIN_PEAK sempre impassable.
# RIVER impassable a meno che non abbia FLAG_BRIDGE.
# [16g.1] DENSE_FOREST è walkable (ostacola movimento via cost ma non blocca).
func is_walkable(x: int, y: int) -> bool:
	if not is_initialized or not in_bounds(x, y):
		return false
	var i: int = idx(x, y)
	var eco: int = ecoregion[i]
	if eco == _OvConsts.Ecoregion.SEA \
			or eco == _OvConsts.Ecoregion.LAKE \
			or eco == _OvConsts.Ecoregion.MOUNTAIN_PEAK:
		return false
	var f: int = flags[i]
	if (f & FLAG_RIVER) != 0 and (f & FLAG_BRIDGE) == 0:
		return false
	return true


# ── Sites ─────────────────────────────────────────────────────────────────────

func add_site(s: Site) -> void:
	sites.append(s)


func get_site_by_id(site_id: String) -> Site:
	for s: Site in sites:
		if s.id == site_id:
			return s
	return null


func get_site_at(pos: Vector2i) -> Site:
	for s: Site in sites:
		if s.position == pos:
			return s
	return null


func _site_id_at(pos: Vector2i) -> String:
	var s: Site = get_site_at(pos)
	return s.id if s != null else ""


# ── FOW (Fog Of War) ──────────────────────────────────────────────────────────

func is_tile_revealed(x: int, y: int) -> bool:
	if not is_initialized or not in_bounds(x, y):
		return false
	var i: int = y * _OvConsts.WORLD_SIZE_TILES + x
	var byte_idx: int = i >> 3       # / 8
	var bit_idx:  int = i & 7        # % 8
	return (world_revealed_tiles[byte_idx] & (1 << bit_idx)) != 0


func set_tile_revealed(x: int, y: int) -> void:
	if not is_initialized or not in_bounds(x, y):
		return
	var i: int = y * _OvConsts.WORLD_SIZE_TILES + x
	var byte_idx: int = i >> 3
	var bit_idx:  int = i & 7
	world_revealed_tiles[byte_idx] = world_revealed_tiles[byte_idx] | (1 << bit_idx)


# Rivela un'area circolare attorno a (cx, cy) di raggio (in tile). Per ora
# bounding-box check semplice; FOV real-time (line-of-sight) può venire dopo.
func reveal_around(cx: int, cy: int, radius: int) -> void:
	var r2: int = radius * radius
	for dy: int in range(-radius, radius + 1):
		var ny: int = cy + dy
		if ny < 0 or ny >= _OvConsts.WORLD_SIZE_TILES:
			continue
		for dx: int in range(-radius, radius + 1):
			var nx: int = cx + dx
			if nx < 0 or nx >= _OvConsts.WORLD_SIZE_TILES:
				continue
			if dx * dx + dy * dy <= r2:
				set_tile_revealed(nx, ny)


# ── Serializzazione binaria ───────────────────────────────────────────────────
#
# Layout file `world_data.bin`:
#   4 byte MAGIC ("WDAT")
#   4 byte FORMAT_VERSION (u32)
#   8 byte world_seed (i64)
#   WORLD_TOTAL_TILES byte: ecoregion
#   WORLD_TOTAL_TILES × 4 byte: elevation (Float32)
#   WORLD_TOTAL_TILES byte: flags
#   WORLD_TOTAL_TILES byte: power_id
#   FOW_BYTES byte: world_revealed_tiles
#   4 byte: sites_count (u32)
#   sites_count × variabile: JSON di ogni Site (preceduto da u32 length)

func save_to_file(path: String) -> bool:
	if not is_initialized:
		push_warning("WorldData.save_to_file: skipping (not initialized)")
		return false
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_error("WorldData.save_to_file: cannot open " + path)
		return false
	f.store_buffer(PackedByteArray(MAGIC_BYTES))
	f.store_32(FORMAT_VERSION)
	f.store_64(world_seed)
	f.store_buffer(ecoregion)
	f.store_buffer(elevation.to_byte_array())
	f.store_buffer(flags)
	f.store_buffer(power_id)
	f.store_buffer(world_revealed_tiles)
	f.store_32(sites.size())
	for s: Site in sites:
		var json_str: String = JSON.stringify(s.to_dict())
		var bytes: PackedByteArray = json_str.to_utf8_buffer()
		f.store_32(bytes.size())
		if bytes.size() > 0:
			f.store_buffer(bytes)
	f.close()
	return true


func load_from_file(path: String) -> bool:
	if not FileAccess.file_exists(path):
		push_warning("WorldData.load_from_file: file not found " + path)
		return false
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("WorldData.load_from_file: cannot open " + path)
		return false
	var magic: PackedByteArray = f.get_buffer(4)
	if magic != PackedByteArray(MAGIC_BYTES):
		push_error("WorldData.load_from_file: bad magic")
		f.close()
		return false
	var version: int = f.get_32()
	if version != FORMAT_VERSION:
		push_warning("WorldData.load_from_file: version %d != %d, world will be regenerated" % [version, FORMAT_VERSION])
		f.close()
		return false
	world_seed = f.get_64()
	var n: int = _OvConsts.WORLD_TOTAL_TILES
	ecoregion = f.get_buffer(n)
	var elev_bytes: PackedByteArray = f.get_buffer(n * 4)
	elevation = elev_bytes.to_float32_array()
	flags    = f.get_buffer(n)
	power_id = f.get_buffer(n)
	world_revealed_tiles = f.get_buffer(_OvConsts.FOW_BYTES)
	var sites_count: int = f.get_32()
	sites.clear()
	for i: int in sites_count:
		var blob_size: int = f.get_32()
		if blob_size <= 0:
			continue
		var bytes: PackedByteArray = f.get_buffer(blob_size)
		var text: String = bytes.get_string_from_utf8()
		var parsed: Variant = JSON.parse_string(text)
		if parsed is Dictionary:
			sites.append(_SiteScript.from_dict(parsed as Dictionary))
	f.close()
	is_initialized = true
	return true
