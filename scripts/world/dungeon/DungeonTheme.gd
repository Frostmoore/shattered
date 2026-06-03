class_name DungeonTheme
## [dungeon-redesign C.3] Risolve il TEMA del dungeon (per-dungeon, non per-floor)
## da ecoregione overworld + danger + random (seeded). Il tema decide painter,
## builder preferito e bias del pool nemici. Risolto UNA volta in
## `LocationRegistry._generate_site_dungeon` e passato in `enemy_balance`.

const THEMES: Array[String] = ["cave", "crypt", "ruin", "tower"]


## Temi preferiti per ecoregione (fallback: tutti).
static func _eco_pool(eco: String) -> Array[String]:
	match eco:
		"wetlands", "swamp", "marsh":
			return ["crypt", "cave"]
		"forest", "dense_forest", "woodland", "plains", "grassland":
			return ["cave", "ruin"]
		"mountain", "peak", "highlands", "dry_hills", "hills":
			return ["cave", "tower"]
		"desert", "badlands", "savanna":
			return ["ruin", "tower"]
		"snow", "tundra", "taiga":
			return ["crypt", "tower"]
	return THEMES


static func resolve(rng: RandomNumberGenerator, ecoregion: String, _danger: int) -> String:
	var pool: Array[String] = _eco_pool(ecoregion.to_lower())
	if pool.is_empty():
		pool = THEMES
	return pool[rng.randi_range(0, pool.size() - 1)]


## Builder preferito per tema (con fallback in FloorGenerator._build).
static func builder_for(theme_id: String) -> String:
	match theme_id:
		"tower", "crypt":
			return "line"
		_:
			return "loop"


## Famiglie nemiche preferite per tema (bias additivo; fallback al pool pieno
## se vuoto). I `family` reali sono quelli di `EnemyRegistry`.
static func family_bias(theme_id: String) -> Array[String]:
	match theme_id:
		"crypt":
			return ["non_morti"]
		"cave":
			return ["bestie"]
		"ruin":
			return ["fuorilegge", "costrutti"]
		"tower":
			return ["aberrazioni", "costrutti"]
	return []
