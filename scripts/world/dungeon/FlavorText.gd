class_name FlavorText
## [dungeon-redesign D.3] Pool di testi "flavor" per props read-only
## (altari/iscrizioni/tombe). I file sono EDITABILI: `data/dungeon/flavor_text/<cat>.json`
## con forma {"texts": ["...", ...]}. La selezione è **seeded** (dal `rng` del floor)
## e **senza ripetizioni** entro lo stesso dungeon (il set `used` è condiviso fra i
## floor via `enemy_balance`). Il testo scelto viene **bakato** nei params dell'entità
## alla generazione → persistente e deterministico per costruzione.

const _DIR := "res://data/dungeon/flavor_text/"

static var _cache: Dictionary = {}   # category → Array[String]


## Carica (e cachea) i testi di una categoria. [] se il file manca/è malformato.
static func _load(category: String) -> Array:
	if _cache.has(category):
		return _cache[category] as Array
	var out: Array = []
	var path: String = _DIR + category + ".json"
	if FileAccess.file_exists(path):
		var f := FileAccess.open(path, FileAccess.READ)
		if f != null:
			var parsed: Variant = JSON.parse_string(f.get_as_text())
			f.close()
			if parsed is Dictionary and (parsed as Dictionary).has("texts"):
				for t: Variant in ((parsed as Dictionary)["texts"] as Array):
					out.append(str(t))
			elif parsed is Array:
				for t: Variant in (parsed as Array):
					out.append(str(t))
	if out.is_empty():
		push_warning("FlavorText: nessun testo per categoria '%s' (%s)" % [category, path])
	_cache[category] = out
	return out


## Sceglie un testo della categoria, evitando quelli già in `used` (dedup per dungeon).
## Quando il pool si esaurisce, azzera il dedup di quella categoria (consente ripetizioni
## solo dopo aver usato TUTTI i testi). Marca lo scelto in `used`. "" se categoria vuota.
static func pick(rng: RandomNumberGenerator, category: String, used: Dictionary) -> String:
	var texts: Array = _load(category)
	if texts.is_empty():
		return ""
	var used_cat: Dictionary = used.get(category, {}) as Dictionary
	var avail: Array = []
	for t: Variant in texts:
		if not used_cat.has(t):
			avail.append(t)
	if avail.is_empty():
		used_cat = {}   # esauriti → reset dedup di questa categoria
		avail = texts.duplicate()
	var chosen: String = str(avail[rng.randi_range(0, avail.size() - 1)])
	used_cat[chosen] = true
	used[category] = used_cat
	return chosen
