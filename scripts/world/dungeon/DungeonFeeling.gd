class_name DungeonFeeling
## [dungeon-redesign D.2] "Level feelings" stile Shattered Pixel Dungeon: una
## sensazione per-floor (seeded) che modula SOLO la generazione (gen-time) e viene
## annunciata al giocatore quando entra nel piano. **Nessuna trappola** (scelta di
## design esplicita). Deterministica: rollata da `rng` in `FloorGenerator`, salvata
## in `metadata["dungeon_gen"]["feeling"]` → persistente per costruzione.

const NONE := "none"
const LARGE := "large"       # sale più vaste, più bottino
const LUSH := "lush"         # vegetazione invadente
const FLOODED := "flooded"   # acqua ovunque
const DARK := "dark"         # piano morto e pericoloso (più voragini, meno verde)


## Roll pesato. "none" è il caso comune; il piano del boss non ha feeling (arena pulita).
static func roll(rng: RandomNumberGenerator, floor_num: int, total_floors: int) -> String:
	if floor_num >= total_floors:
		return NONE
	var pool: Array = [[NONE, 50], [LARGE, 14], [LUSH, 12], [FLOODED, 12], [DARK, 12]]
	var tw: int = 0
	for p: Variant in pool:
		tw += int((p as Array)[1])
	var roll_v: int = rng.randi_range(0, tw - 1)
	var acc: int = 0
	for p: Variant in pool:
		var pa: Array = p as Array
		acc += int(pa[1])
		if roll_v < acc:
			return str(pa[0])
	return NONE


## Moltiplicatore dimensione mappa (LARGE = +15%).
static func size_mult(feeling: String) -> float:
	return 1.15 if feeling == LARGE else 1.0


## Chest extra garantite (LARGE = +1).
static func chest_bonus(feeling: String) -> int:
	return 1 if feeling == LARGE else 0


## Moltiplicatore copertura acqua (FLOODED).
static func water_mult(feeling: String) -> float:
	return 1.7 if feeling == FLOODED else 1.0


## Moltiplicatore copertura vegetazione (LUSH su, DARK giù).
static func vine_mult(feeling: String) -> float:
	if feeling == LUSH:
		return 1.6
	if feeling == DARK:
		return 0.5
	return 1.0


## Bonus probabilità voragine (DARK).
static func chasm_bonus(feeling: String) -> float:
	return 0.2 if feeling == DARK else 0.0


## Testo annunciato al giocatore entrando nel piano ("" = nessun annuncio).
static func announce(feeling: String) -> String:
	match feeling:
		LARGE:
			return "Questo luogo è insolitamente vasto…"
		LUSH:
			return "Una vegetazione rigogliosa ha invaso queste sale."
		FLOODED:
			return "L'acqua stagnante ha sommerso questo piano."
		DARK:
			return "Un'oscurità opprimente grava su questo luogo."
		_:
			return ""
