class_name PropPlacer
## [dungeon-redesign D.3] Piazza props testuali READ-ONLY (altari/iscrizioni/tombe)
## con flavor-text bakato nei params (deterministico/persistente). Altari nelle
## shrine room (content_tag "altar"); iscrizioni/tombe sparse per tema in stanze
## non critiche. Chiamato da `FloorGenerator` DOPO Content/Enemy/Door → evita celle
## occupate. Riusa gli helper di `ContentPlacer` (un solo owner del "free tile").

static func place(rng: RandomNumberGenerator, data: MapData, rooms_meta: Array, theme_id: String, floor_num: int, flavor_used: Dictionary) -> void:
	if rooms_meta.is_empty():
		return
	var occupied: Dictionary = ContentPlacer._occupied(data)

	# 1) Altari nelle shrine room.
	for i: int in range(rooms_meta.size()):
		var rm: DungeonRoom = rooms_meta[i] as DungeonRoom
		if rm == null:
			continue
		if rm.content_tags.has("altar") or rm.role == "shrine":
			_place_one(rng, data, rm.rect, occupied, "altar", "altars", floor_num, i, flavor_used)

	# 1b) [E.2] Props ROMPIBILI (barili/casse) in stanze non critiche — bump-to-break.
	var brk_eligible: Array[int] = []
	for i: int in range(rooms_meta.size()):
		var rm: DungeonRoom = rooms_meta[i] as DungeonRoom
		if rm == null:
			continue
		if rm.role == "entrance" or rm.role == "boss" or rm.role == "exit":
			continue
		brk_eligible.append(i)
	for i: int in range(brk_eligible.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp: int = brk_eligible[i]
		brk_eligible[i] = brk_eligible[j]
		brk_eligible[j] = tmp
	var brk_count: int = rng.randi_range(2, 5)
	var brk_placed: int = 0
	for idx: int in brk_eligible:
		if brk_placed >= brk_count:
			break
		var rm: DungeonRoom = rooms_meta[idx] as DungeonRoom
		var bkind: String = "crate" if rng.randf() < 0.5 else "barrel"
		var bpos: Vector2i = ContentPlacer._free_tile_in_room(rm.rect, occupied)
		if bpos == Vector2i(-1, -1):
			continue
		data.add_entity(bkind, "%s_f%d_%d" % [bkind, floor_num, idx], bpos, {"prop_kind": bkind})
		occupied[bpos] = true
		brk_placed += 1

	# 2) Iscrizioni / tombe sparse per tema (in stanze non critiche, non shrine).
	var kind: String
	var cat: String
	var count: int
	match theme_id:
		"crypt":
			kind = "tomb"; cat = "tombs"; count = rng.randi_range(2, 3)
		"cave":
			kind = "inscription"; cat = "inscriptions"; count = rng.randi_range(0, 1)
		_:
			kind = "inscription"; cat = "inscriptions"; count = rng.randi_range(1, 2)
	if count <= 0:
		return

	var eligible: Array[int] = []
	for i: int in range(rooms_meta.size()):
		var rm: DungeonRoom = rooms_meta[i] as DungeonRoom
		if rm == null:
			continue
		if rm.role == "entrance" or rm.role == "boss" or rm.role == "exit" or rm.role == "shrine":
			continue
		eligible.append(i)
	# shuffle (Fisher-Yates) per scegliere stanze casuali
	for i: int in range(eligible.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp: int = eligible[i]
		eligible[i] = eligible[j]
		eligible[j] = tmp

	var placed: int = 0
	for idx: int in eligible:
		if placed >= count:
			break
		var rm: DungeonRoom = rooms_meta[idx] as DungeonRoom
		if _place_one(rng, data, rm.rect, occupied, kind, cat, floor_num, idx, flavor_used):
			placed += 1


## Piazza un prop in una cella libera della stanza; ritorna true se piazzato.
static func _place_one(rng: RandomNumberGenerator, data: MapData, rect: Rect2i, occupied: Dictionary, kind: String, cat: String, floor_num: int, idx: int, flavor_used: Dictionary) -> bool:
	var pos: Vector2i = ContentPlacer._free_tile_in_room(rect, occupied)
	if pos == Vector2i(-1, -1):
		return false
	var text: String = FlavorText.pick(rng, cat, flavor_used)
	data.add_entity(kind, "%s_f%d_%d" % [kind, floor_num, idx], pos, {"prop_kind": kind, "text": text})
	occupied[pos] = true
	return true
