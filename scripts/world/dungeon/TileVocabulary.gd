class_name TileVocabulary
## [dungeon-redesign C] Vocabolario tile condiviso col City Builder.
## value = categoria*16 + variante. Qui: (cat,var) → glyph/colore ASCII (la
## grafica futura userà lo stesso `value`). La COLLISIONE NON dipende da qui:
## resta in `BaseMap._blocked_tiles` (da `walls`). `BLOCKED_CATS` è informativo
## (i painter mettono categorie bloccanti SOLO sui muri / chasm).
##
## [C-refine] Le VARIANTI di floor/wall codificano LOOK diversi (colore) → i temi
## scelgono varianti diverse per non essere "tutti grigi". Aggiunte acqua (13),
## rampicanti/muschio (10), chasm (7, voragine bloccante).

const CAT_FLOOR     := 0
const CAT_WALL_ST   := 1
const CAT_WALL_WD   := 2
const CAT_FENCE     := 3
const CAT_BARRICADE := 4
const CAT_PATH      := 5
const CAT_SOLCO     := 6
const CAT_CHASM     := 7   # buca/voragine — bloccante (il painter la mette nei `walls`)

const BLOCKED_CATS: Array[int] = [1, 2, 3, 4, 7]


static func category(value: int) -> int:
	return value >> 4


static func variant(value: int) -> int:
	return value & 0xF


static func is_blocked_cat(value: int) -> bool:
	return BLOCKED_CATS.has(value >> 4)


## value (cat*16+var) → [glyph: String, color: Color].
static func render(value: int) -> Array:
	var cat: int = value >> 4
	var v: int = value & 0xF
	match cat:
		CAT_FLOOR:
			match v:
				0: return [".", Color(0.40, 0.33, 0.24)]   # terra
				1: return [".", Color(0.40, 0.40, 0.44)]   # pietra
				2: return [",", Color(0.32, 0.44, 0.28)]   # muschioso
				3: return [".", Color(0.55, 0.48, 0.34)]   # sabbia
				4: return ["·", Color(0.25, 0.24, 0.27)]   # crepato/scuro
				_: return [".", Color(0.38, 0.36, 0.32)]
		CAT_WALL_ST:
			match v:
				1: return ["#", Color(0.36, 0.50, 0.36)]   # pietra muschiosa
				2: return ["▓", Color(0.30, 0.29, 0.35)]   # scura/crepata
				3: return ["#", Color(0.46, 0.37, 0.29)]   # roccia (cava)
				_: return ["#", Color(0.55, 0.55, 0.62)]   # pietra grigia
		CAT_WALL_WD:
			return ["#", Color(0.52, 0.40, 0.24)]          # muro di legno
		CAT_FENCE:
			return ["\"", Color(0.50, 0.42, 0.26)]
		CAT_BARRICADE:
			return ["X", Color(0.50, 0.38, 0.22)]
		CAT_PATH:
			return [":", Color(0.50, 0.45, 0.34)]
		CAT_SOLCO:
			return ["=", Color(0.46, 0.40, 0.26)]
		CAT_CHASM:   # voragine — variante: 0 vuoto profondo, 1 bordo/rim
			match v:
				1: return ["▒", Color(0.17, 0.17, 0.25)]   # bordo crollante (rim)
				_: return ["▓", Color(0.06, 0.06, 0.10)]   # vuoto profondo
		10:   # rampicanti / muschio — variante = densità (0 fitto … 2 rado)
			match v:
				0: return ["\"", Color(0.18, 0.50, 0.16)]  # vegetazione fitta
				1: return [",", Color(0.30, 0.58, 0.28)]    # media
				_: return ["'", Color(0.44, 0.66, 0.40)]    # rada
		11:   # macerie / rocce
			return [_pick(["%", "*", "°"], v), Color(0.50, 0.47, 0.42)]
		12:   # ossa / detriti
			return [_pick([",", "·", "\""], v), Color(0.80, 0.78, 0.68)]
		13:   # acqua — variante = profondità (0 profonda … 2 bassa/riva)
			match v:
				0: return ["≈", Color(0.15, 0.29, 0.51)]   # acqua profonda
				1: return ["~", Color(0.24, 0.44, 0.64)]    # media
				_: return ["~", Color(0.38, 0.58, 0.77)]    # bassa / riva
		14:   # fungo / cristallo
			return ["♣", Color(0.40, 0.78, 0.66)]
		15:   # cenere / crepe
			return [_pick(["·", "."], v), Color(0.42, 0.40, 0.36)]
	return ["?", Color(1, 0, 1)]


static func _pick(arr: Array, i: int) -> String:
	return str(arr[i % arr.size()])
