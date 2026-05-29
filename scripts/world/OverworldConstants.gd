class_name OverworldConstants
extends RefCounted

# [redesign-v2 Fase 4] File ripulito.
# Rimossi: SKELETON_*, WORLD_*_TILES (verranno sostituiti in Fase 6/7 con 300×300),
#   OVERWORLD_TILE_COST, ROAD_MOVE_MULT, ECOREGION_TEMP_TARGETS,
#   ECOREGION_APPROACH_RATE, ECOREGION_FOW_MOD, ENCOUNTER_CHANCES,
#   DANGEROUS_NIGHT_ECOREGIONS, MOUNT_*, NIGHT_ENCOUNTER_MULT,
#   SUNSET_ENCOUNTER_MULT, WEATHER_MOVE_MULT, WEATHER_TEMP_OFFSETS,
#   WEATHER_FOW_PENALTY, WEATHER_STOPS_AUTOTRAVEL, SEASON_TEMP_OFFSETS,
#   SNOW_ALLOWED_ECOREGIONS, IMPASSABLE_ECOREGIONS,
#   is_impassable/mount_allowed_in/effective_mount_mult/is_dangerous_night_eco/snow_allowed_in.

# ── Scala mondo ──────────────────────────────────────────────────────────────
const OVERWORLD_TILE_SIZE_M : int = 100   # metri per tile (cosmetico)

# [redesign-v2 Fase 16a] Overworld v2 = 400×400 tile (160.000 tile, tutto in RAM).
const WORLD_SIZE_TILES   : int = 400
const WORLD_TOTAL_TILES  : int = 160_000  # WORLD_SIZE_TILES * WORLD_SIZE_TILES
# FOW bitmask: 1 bit/tile = WORLD_TOTAL_TILES / 8 = 20.000 byte
const FOW_BYTES          : int = 20_000

# Legacy WORLD_*_TILES per FOW bitmask GameState (verrà sostituito in Fase 8 con WORLD_SIZE_TILES).
const WORLD_WIDTH_TILES  : int = 12000
const WORLD_HEIGHT_TILES : int = 12000

# ── Distanze chiave ──────────────────────────────────────────────────────────
const MIN_MAJOR_PLACE_KM    : int = 30
const MIN_MAJOR_PLACE_TILES : int = 10    # ridotto per overworld v2 300×300 (~3-5km)

# ── Stagioni ─────────────────────────────────────────────────────────────────
const DAYS_PER_SEASON : int = 90   # 360 giorni / 4 = 90

enum Season { PRIMAVERA = 0, ESTATE = 1, AUTUNNO = 2, INVERNO = 3 }

const SEASON_KEYS : Array[String] = [
	"TIME_SEASON_PRIMAVERA",
	"TIME_SEASON_ESTATE",
	"TIME_SEASON_AUTUNNO",
	"TIME_SEASON_INVERNO",
]

# ── Meteo (display only) ─────────────────────────────────────────────────────
enum Weather { SERENO = 0, PIOGGIA = 1, TEMPESTA = 2, NEVE = 3 }

const WEATHER_KEYS : Array[String] = [
	"WEATHER_SERENO",
	"WEATHER_PIOGGIA",
	"WEATHER_TEMPESTA",
	"WEATHER_NEVE",
]

# Persistenza meteo da un giorno al successivo (70% di mantenere lo stesso)
const WEATHER_PERSISTENCE : float = 0.70

# Pesi probabilità meteo per stagione (Primavera/Estate/Autunno/Inverno)
# Ogni array: [Sereno, Pioggia, Tempesta, Neve] — somma 100
const WEATHER_WEIGHTS_BY_SEASON : Array = [
	[55, 35, 10, 0],   # Primavera
	[75, 15,  8, 2],   # Estate
	[40, 45, 15, 0],   # Autunno
	[35, 35, 20, 10],  # Inverno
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
	LAKE = 12,
}

# Mapping enum ↔ stringa per persistenza/serialization
const ECOREGION_NAMES : Array[String] = [
	"sea", "coast", "plains", "riverland", "hills",
	"forest", "dense_forest", "wetlands", "highlands",
	"mountain", "mountain_peak", "dry_hills", "lake",
]

const ECOREGION_LOCALE_KEYS : Array[String] = [
	"ECOREGION_SEA", "ECOREGION_COAST", "ECOREGION_PLAINS", "ECOREGION_RIVERLAND",
	"ECOREGION_HILLS", "ECOREGION_FOREST", "ECOREGION_DENSE_FOREST", "ECOREGION_WETLANDS",
	"ECOREGION_HIGHLANDS", "ECOREGION_MOUNTAIN", "ECOREGION_MOUNTAIN_PEAK", "ECOREGION_DRY_HILLS",
	"ECOREGION_LAKE",
]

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
	"lake":           "~",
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
	"lake":           Color(0.20, 0.40, 0.65),
}

# Carattere e colore per overlay strada (sovrapposto al tile)
const ROAD_CHAR  : String = "="
const ROAD_COLOR : Color  = Color(0.70, 0.65, 0.45)

# Carattere e colore per overlay fiume (sovrapposto al tile)
const RIVER_CHAR : String = "~"
const RIVER_COLOR: Color  = Color(0.25, 0.50, 0.85)

# Big river (FLAG_BIG_RIVER): più saturo del normale
const BIG_RIVER_CHAR  : String = "~"
const BIG_RIVER_COLOR : Color  = Color(0.15, 0.40, 0.85)

# Bridge overlay (FLAG_BRIDGE): sostituisce il char del fiume
const BRIDGE_CHAR  : String = "="
const BRIDGE_COLOR : Color  = Color(0.55, 0.40, 0.20)

# ── Day phase ────────────────────────────────────────────────────────────────
enum DayPhase { DAY = 0, SUNSET = 1, NIGHT = 2 }

# Ore di transizione fase giorno
const HOUR_DAY_START    : int = 6   # 06:00
const HOUR_SUNSET_START : int = 18  # 18:00
const HOUR_NIGHT_START  : int = 21  # 21:00

# ── FOW (Fog Of War) ─────────────────────────────────────────────────────────
const FOW_BASE_RADIUS : int = 15

# ── Helper statici ───────────────────────────────────────────────────────────

static func ecoregion_index(name: String) -> int:
	return ECOREGION_NAMES.find(name)

static func ecoregion_name(idx: int) -> String:
	if idx < 0 or idx >= ECOREGION_NAMES.size():
		return ""
	return ECOREGION_NAMES[idx]
