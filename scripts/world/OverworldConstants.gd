class_name OverworldConstants
extends RefCounted

# ── Scala mondo ──────────────────────────────────────────────────────────────
const OVERWORLD_TILE_SIZE_M : int = 100   # metri per tile overworld
const CHUNK_SIZE_TILES      : int = 128   # tiles per lato di un chunk
const SKELETON_CELL_TO_TILE : int = 10    # 1 skeleton cell = 10×10 overworld tile
const WORLD_WIDTH_TILES     : int = 12000 # 1200 km / 100m
const WORLD_HEIGHT_TILES    : int = 12000 # 1200 km / 100m
const SKELETON_WIDTH_CELLS  : int = 1200
const SKELETON_HEIGHT_CELLS : int = 1200

# ── Distanze chiave ──────────────────────────────────────────────────────────
const MIN_MAJOR_PLACE_KM    : int = 30
const MIN_MAJOR_PLACE_TILES : int = 300   # 30 km
const MIN_DUNGEON_TILES     : int = 300   # 30 km tra dungeon/rovine

# ── Stagioni ─────────────────────────────────────────────────────────────────
const DAYS_PER_SEASON : int = 90   # 360 giorni / 4 = 90

enum Season { PRIMAVERA = 0, ESTATE = 1, AUTUNNO = 2, INVERNO = 3 }

const SEASON_KEYS : Array[String] = [
	"TIME_SEASON_PRIMAVERA",
	"TIME_SEASON_ESTATE",
	"TIME_SEASON_AUTUNNO",
	"TIME_SEASON_INVERNO",
]

# Offset temperatura per stagione (sommato al temperature_target dell'ecoregione)
const SEASON_TEMP_OFFSETS : Array[int] = [
	0,    # Primavera
	20,   # Estate
	-5,   # Autunno
	-25,  # Inverno
]

# ── Meteo ────────────────────────────────────────────────────────────────────
enum Weather { SERENO = 0, PIOGGIA = 1, TEMPESTA = 2, NEVE = 3 }

const WEATHER_KEYS : Array[String] = [
	"WEATHER_SERENO",
	"WEATHER_PIOGGIA",
	"WEATHER_TEMPESTA",
	"WEATHER_NEVE",
]

# Modificatori costo movimento (×1.0 base)
const WEATHER_MOVE_MULT : Array[float] = [
	1.0,   # Sereno
	1.2,   # Pioggia
	1.5,   # Tempesta
	1.4,   # Neve
]

# Offset temperatura per condizione meteo (sommato al target)
const WEATHER_TEMP_OFFSETS : Array[int] = [
	0,    # Sereno
	-5,   # Pioggia
	-15,  # Tempesta
	-20,  # Neve
]

# Riduzione raggio FOW per meteo (sottratto al raggio base)
const WEATHER_FOW_PENALTY : Array[int] = [
	0,    # Sereno
	0,    # Pioggia (nessun effetto)
	5,    # Tempesta -5
	3,    # Neve -3
]

# Auto-travel continua o si ferma su questo meteo
const WEATHER_STOPS_AUTOTRAVEL : Array[bool] = [
	false,  # Sereno
	false,  # Pioggia
	true,   # Tempesta
	true,   # Neve
]

# Persistenza meteo da un giorno al successivo (70% di mantenere lo stesso)
const WEATHER_PERSISTENCE : float = 0.70

# Pesi probabilità meteo per stagione (Primavera/Estate/Autunno/Inverno)
# Ogni array: [Sereno, Pioggia, Tempesta, Neve] — somma 100
const WEATHER_WEIGHTS_BY_SEASON : Array = [
	[55, 35, 10, 0],   # Primavera
	[75, 15,  8, 2],   # Estate (2% neve solo su mountain_peak)
	[40, 45, 15, 0],   # Autunno
	[35, 35, 20, 10],  # Inverno (10% neve solo su mountain/highlands/forest)
]

# Ecoregioni dove cade la neve in inverno (altrimenti scala a Pioggia)
const SNOW_ALLOWED_ECOREGIONS : Array[String] = [
	"mountain", "mountain_peak", "highlands", "forest", "dense_forest",
]

# ── Ecoregioni ───────────────────────────────────────────────────────────────
enum Ecoregion {
	SEA = 0,
	COAST = 1,
	PLAINS = 2,
	RIVERLAND = 3,
	HILLS = 4,
	FOREST = 5,
	DENSE_FOREST = 6,
	WETLANDS = 7,
	HIGHLANDS = 8,
	MOUNTAIN = 9,
	MOUNTAIN_PEAK = 10,
	DRY_HILLS = 11,
}

# Mapping enum ↔ stringa per persistenza/serialization
const ECOREGION_NAMES : Array[String] = [
	"sea", "coast", "plains", "riverland", "hills",
	"forest", "dense_forest", "wetlands", "highlands",
	"mountain", "mountain_peak", "dry_hills",
]

const ECOREGION_LOCALE_KEYS : Array[String] = [
	"ECOREGION_SEA", "ECOREGION_COAST", "ECOREGION_PLAINS", "ECOREGION_RIVERLAND",
	"ECOREGION_HILLS", "ECOREGION_FOREST", "ECOREGION_DENSE_FOREST", "ECOREGION_WETLANDS",
	"ECOREGION_HIGHLANDS", "ECOREGION_MOUNTAIN", "ECOREGION_MOUNTAIN_PEAK", "ECOREGION_DRY_HILLS",
]

# Ecoregioni impassabili (sea richiede nave; altre sono ostacoli geografici)
const IMPASSABLE_ECOREGIONS : Array[String] = [
	"sea", "dense_forest", "mountain_peak",
]

# Tempo movimento per tile (minuti, a piedi, su strada=plains base)
# Le ecoregioni impassabili NON sono qui (gestite separatamente)
const OVERWORLD_TILE_COST : Dictionary = {
	"plains":    5,
	"coast":     5,
	"riverland": 6,
	"hills":     7,
	"forest":    8,
	"highlands": 10,
	"wetlands":  12,
	"mountain":  15,
	"dry_hills": 7,
}

# Moltiplicatore strada (applicato se il tile è marcato road=true)
const ROAD_MOVE_MULT : float = 0.8

# Target temperatura per ecoregione (modello equilibrio NeedsManager)
const ECOREGION_TEMP_TARGETS : Dictionary = {
	"plains":         0,
	"coast":         10,
	"riverland":      5,
	"hills":         -5,
	"forest":       -10,
	"dense_forest": -15,
	"wetlands":      20,
	"highlands":    -25,
	"mountain":     -40,
	"mountain_peak":-60,
	"dry_hills":     35,
	"sea":          -15,
}

# Approach rate per ecoregione (NeedsManager._get_approach_rate)
const ECOREGION_APPROACH_RATE : Dictionary = {
	"plains":         0.006,
	"coast":          0.006,
	"riverland":      0.006,
	"hills":          0.006,
	"forest":         0.006,
	"dense_forest":   0.006,
	"wetlands":       0.007,
	"highlands":      0.008,
	"mountain":       0.010,
	"mountain_peak":  0.012,
	"dry_hills":      0.008,
	"sea":            0.007,
}

# Modificatore raggio FOW per ecoregione (sommato al base 15)
const ECOREGION_FOW_MOD : Dictionary = {
	"plains":         0,
	"coast":          0,
	"riverland":      0,
	"hills":         -2,
	"forest":        -5,
	"dense_forest":  -8,
	"wetlands":      -5,
	"highlands":      3,
	"mountain":       5,
	"mountain_peak":  8,
	"dry_hills":      3,
	"sea":            0,
}

# Caratteri ASCII per rendering
const ECOREGION_CHARS : Dictionary = {
	"plains":         ".",
	"coast":          ".",
	"riverland":      "~",
	"hills":          "n",
	"forest":         "T",
	"dense_forest":   "#",
	"wetlands":       "%",
	"highlands":      "^",
	"mountain":       "M",
	"mountain_peak":  "▲",
	"dry_hills":      "\"",
	"sea":            "~",
}

# Colori rendering per ecoregione (palette giorno)
const ECOREGION_COLORS : Dictionary = {
	"plains":         Color(0.55, 0.70, 0.35),
	"coast":          Color(0.75, 0.75, 0.45),
	"riverland":      Color(0.30, 0.55, 0.70),
	"hills":          Color(0.60, 0.55, 0.35),
	"forest":         Color(0.13, 0.45, 0.13),
	"dense_forest":   Color(0.08, 0.28, 0.08),
	"wetlands":       Color(0.30, 0.45, 0.20),
	"highlands":      Color(0.50, 0.50, 0.35),
	"mountain":       Color(0.60, 0.60, 0.60),
	"mountain_peak":  Color(0.40, 0.40, 0.40),
	"dry_hills":      Color(0.65, 0.55, 0.30),
	"sea":            Color(0.15, 0.35, 0.70),
}

# Carattere e colore per overlay strada (sovrapposto al tile)
const ROAD_CHAR  : String = "="
const ROAD_COLOR : Color  = Color(0.70, 0.65, 0.45)

# Carattere e colore per overlay fiume (sovrapposto al tile)
const RIVER_CHAR : String = "~"
const RIVER_COLOR: Color  = Color(0.25, 0.50, 0.85)

# ── Encounter rate ───────────────────────────────────────────────────────────
# Chance base in percentuale per tile calpestato (moltiplicata per modifier notte)
const ENCOUNTER_CHANCES : Dictionary = {
	"plains":     3,
	"coast":      3,
	"riverland":  4,
	"hills":      6,
	"forest":     10,
	"highlands":  8,
	"mountain":   12,
	"wetlands":   10,
	"dry_hills":  8,
	# sea, dense_forest, mountain_peak: impassabili → no encounter
}

# Ecoregioni "pericolose" → ×2.0 encounter di notte
const DANGEROUS_NIGHT_ECOREGIONS : Array[String] = [
	"mountain", "highlands", "forest", "wetlands", "dry_hills",
]

# ── Day phase ────────────────────────────────────────────────────────────────
enum DayPhase { DAY = 0, SUNSET = 1, NIGHT = 2 }

# ── Mount ────────────────────────────────────────────────────────────────────
const MOUNT_NONE     : String = ""
const MOUNT_MULO     : String = "mulo"
const MOUNT_CAVALLO  : String = "cavallo"
const MOUNT_CARRETTO : String = "carretto"

const MOUNT_LOCALE_KEYS : Dictionary = {
	"":         "MOUNT_NONE",
	"mulo":     "MOUNT_MULO",
	"cavallo":  "MOUNT_CAVALLO",
	"carretto": "MOUNT_CARRETTO",
}

# Moltiplicatore tempo movimento (×1.0 = piedi base)
const MOUNT_MULT : Dictionary = {
	"":         1.0,
	"mulo":     0.5,
	"cavallo":  0.33,
	"carretto": 0.5,
}

# Ecoregioni permesse per ogni mount (["*"] = ovunque tranne mountain_peak)
const MOUNT_ALLOWED_ECOS : Dictionary = {
	"":         ["*"],
	"mulo":     ["*"],
	"cavallo":  ["plains", "coast", "hills", "riverland"],
	"carretto": ["plains", "coast", "riverland"],
}

# ── FOW (Fog Of War) ─────────────────────────────────────────────────────────
const FOW_BASE_RADIUS : int = 15
# Raggio per il reveal_region (mappa regionale): 50×50 tile = raggio 25
const REGIONAL_MAP_RADIUS : int = 25

# ── Day cycle (overworld day phase) ──────────────────────────────────────────
# Ore in cui il giorno cambia fase (notte → giorno alle 6:00, giorno → tramonto alle 18:00, ecc.)
const HOUR_DAY_START    : int = 6   # 06:00
const HOUR_SUNSET_START : int = 18  # 18:00
const HOUR_NIGHT_START  : int = 21  # 21:00

# Modificatore encounter notte per ecoregioni pericolose
const NIGHT_ENCOUNTER_MULT : float = 2.0

# Modificatore encounter tramonto (universale)
const SUNSET_ENCOUNTER_MULT : float = 1.5

# ── Helper statici ───────────────────────────────────────────────────────────

static func ecoregion_index(name: String) -> int:
	return ECOREGION_NAMES.find(name)

static func ecoregion_name(idx: int) -> String:
	if idx < 0 or idx >= ECOREGION_NAMES.size():
		return ""
	return ECOREGION_NAMES[idx]

static func is_impassable(eco: String) -> bool:
	return eco in IMPASSABLE_ECOREGIONS

static func mount_allowed_in(mount: String, eco: String) -> bool:
	var allowed: Array = MOUNT_ALLOWED_ECOS.get(mount, ["*"])
	if "*" in allowed:
		return eco != "mountain_peak"
	return eco in allowed

static func effective_mount_mult(mount: String, eco: String) -> float:
	if mount == "":
		return 1.0
	if not mount_allowed_in(mount, eco):
		return 1.0  # fallback piedi
	return float(MOUNT_MULT.get(mount, 1.0))

static func is_dangerous_night_eco(eco: String) -> bool:
	return eco in DANGEROUS_NIGHT_ECOREGIONS

static func snow_allowed_in(eco: String) -> bool:
	return eco in SNOW_ALLOWED_ECOREGIONS
