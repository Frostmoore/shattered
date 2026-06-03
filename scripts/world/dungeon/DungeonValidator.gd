class_name DungeonValidator
## [dungeon-redesign A.2] Validazioni minime + metriche su un floor (`MapData`).
##   validate(data) -> Array[String]  (vuoto = nessuna violazione)
##   metrics(data)  -> Dictionary
## Legge `data.metadata["dungeon_gen"]` (ruoli/stanze) prodotto da FloorGenerator.
## La validazione completa (special raggiungibili, chiavi anti-softlock, …) arriva
## in Macro-F; qui copriamo gli invarianti fondamentali.


static func validate(data: MapData) -> Array:
	var issues: Array = []
	var w: int = data.width
	var h: int = data.height

	var walls: Dictionary = {}
	for v: Vector2i in data.walls:
		walls[v] = true

	if data.transitions.size() < 2:
		issues.append("transitions < 2 (manca scala up/down)")
		return issues

	var entrance: Vector2i = data.transitions[0]["position"] as Vector2i
	var exit_p: Vector2i   = data.transitions[1]["position"] as Vector2i

	if not _is_floor(entrance, walls, w, h):
		issues.append("entrance non su floor: %s" % entrance)
	if not _is_floor(exit_p, walls, w, h):
		issues.append("exit non su floor: %s" % exit_p)

	# Entità: su floor valido e non sopra una scala.
	var trans_pos: Dictionary = {}
	for t: Dictionary in data.transitions:
		var tp: Variant = t.get("position")
		if tp is Vector2i:
			trans_pos[tp as Vector2i] = true
	for ent: Dictionary in data.entity_defs:
		var ekind: String = str(ent.get("kind", ""))
		if ekind == "torch" or ekind == "light_source":
			continue   # montati sui MURI di proposito → esenti dal check "su floor"
		var raw: Dictionary = ent.get("pos", {}) as Dictionary
		var p := Vector2i(int(raw.get("x", -1)), int(raw.get("y", -1)))
		var uid: String = str(ent.get("uid", "?"))
		if not _is_floor(p, walls, w, h):
			issues.append("entity '%s' non su floor: %s" % [uid, p])
		if trans_pos.has(p):
			issues.append("entity '%s' sopra una scala: %s" % [uid, p])

	# Connettività: BFS dall'entrance sulle celle floor.
	var reachable: Dictionary = _flood(entrance, walls, w, h)
	if not reachable.has(exit_p):
		issues.append("exit NON raggiungibile dall'entrance")
	var boss_pos: Vector2i = _boss_pos(data)
	if boss_pos != Vector2i(-1, -1) and not reachable.has(boss_pos):
		issues.append("boss NON raggiungibile dall'entrance")

	# Stanze: dentro i bordi + nessuna sovrapposizione (dal metadata).
	var meta: Dictionary = data.metadata.get("dungeon_gen", {}) as Dictionary
	var rects: Array[Rect2i] = []
	for rm_v: Variant in meta.get("rooms", []) as Array:
		var rr: Array = (rm_v as Dictionary).get("rect", []) as Array
		if rr.size() == 4:
			var rect := Rect2i(int(rr[0]), int(rr[1]), int(rr[2]), int(rr[3]))
			rects.append(rect)
			if rect.position.x < 1 or rect.position.y < 1 \
					or rect.position.x + rect.size.x > w - 1 \
					or rect.position.y + rect.size.y > h - 1:
				issues.append("stanza fuori bordo: %s" % rect)
	for i: int in range(rects.size()):
		for j: int in range(i + 1, rects.size()):
			if rects[i].intersects(rects[j]):
				issues.append("stanze sovrapposte: %d ∩ %d" % [i, j])

	# [F.1] Special rooms raggiungibili nel grafo statico (catch stanza murata).
	for rm_v: Variant in meta.get("rooms", []) as Array:
		var rm: Dictionary = rm_v as Dictionary
		var role: String = str(rm.get("role", ""))
		if role == "treasure" or role == "guard" or role == "shrine" or role == "secret" or role == "vault":
			var rr: Array = rm.get("rect", []) as Array
			if rr.size() == 4 and not _room_reachable(rr, reachable):
				issues.append("special '%s' non raggiungibile dall'entrance" % role)

	# [F.1] ANTI-SOFTLOCK: la critical path è key-free. Tratto le porte LOCKED e le
	# SECRET (non scoperte) come muri → entrance→exit e entrance→boss devono restare
	# raggiungibili senza aprire nulla di chiuso/segreto.
	var hard_blocked: Dictionary = walls.duplicate()
	for ent: Dictionary in data.entity_defs:
		var k: String = str(ent.get("kind", ""))
		if k == "secret_door" or (k == "door" and bool((ent.get("params", {}) as Dictionary).get("locked", false))):
			var raw: Dictionary = ent.get("pos", {}) as Dictionary
			hard_blocked[Vector2i(int(raw.get("x", -1)), int(raw.get("y", -1)))] = true
	if hard_blocked.size() > walls.size():
		var reach_nokey: Dictionary = _flood(entrance, hard_blocked, w, h)
		if not reach_nokey.has(exit_p):
			issues.append("ANTI-SOFTLOCK: exit richiede una porta locked/secret (critical path non key-free)")
		if boss_pos != Vector2i(-1, -1) and not reach_nokey.has(boss_pos):
			issues.append("ANTI-SOFTLOCK: boss richiede una porta locked/secret")

	# [F.1] Nessuna chiave (vault_key) dentro una stanza segreta.
	var secret_rects: Array[Rect2i] = []
	for rm_v2: Variant in meta.get("rooms", []) as Array:
		var rm2: Dictionary = rm_v2 as Dictionary
		if str(rm2.get("role", "")) == "secret":
			var rr2: Array = rm2.get("rect", []) as Array
			if rr2.size() == 4:
				secret_rects.append(Rect2i(int(rr2[0]), int(rr2[1]), int(rr2[2]), int(rr2[3])))
	if not secret_rects.is_empty():
		for ent: Dictionary in data.entity_defs:
			if str(ent.get("kind", "")) == "vault_key":
				var raw: Dictionary = ent.get("pos", {}) as Dictionary
				var kp := Vector2i(int(raw.get("x", -1)), int(raw.get("y", -1)))
				for sr: Rect2i in secret_rects:
					if sr.has_point(kp):
						issues.append("ANTI-SOFTLOCK: chiave dentro una stanza segreta %s" % kp)

	return issues


## [F.1] Validazione CROSS-FLOOR di un dungeon completo (lista di MapData in ordine).
## Verifica l'anti-softlock della chiave del vault: ogni floor con una porta LOCKED
## deve avere una `vault_key` su un floor PRECEDENTE.
static func validate_dungeon(floors: Array) -> Array:
	var issues: Array = []
	for j: int in range(floors.size()):
		var data: MapData = floors[j] as MapData
		if data == null:
			continue
		var has_locked: bool = false
		for ent: Dictionary in data.entity_defs:
			if str(ent.get("kind", "")) == "door" and bool((ent.get("params", {}) as Dictionary).get("locked", false)):
				has_locked = true
				break
		if not has_locked:
			continue
		var key_found: bool = false
		for i: int in range(j):
			for ent: Dictionary in (floors[i] as MapData).entity_defs:
				if str(ent.get("kind", "")) == "vault_key":
					key_found = true
					break
			if key_found:
				break
		if not key_found:
			issues.append("ANTI-SOFTLOCK cross-floor: vault LOCKED su floor %d senza chiave su un floor precedente" % (j + 1))
	return issues


static func metrics(data: MapData) -> Dictionary:
	var w: int = data.width
	var h: int = data.height
	var walls: Dictionary = {}
	for v: Vector2i in data.walls:
		walls[v] = true

	var walkable: int = 0
	for y: int in range(h):
		for x: int in range(w):
			if not walls.has(Vector2i(x, y)):
				walkable += 1

	var meta: Dictionary = data.metadata.get("dungeon_gen", {}) as Dictionary
	var rooms_n: int = (meta.get("rooms", []) as Array).size()
	var conns_n: int = (meta.get("connections", []) as Array).size()

	var enemies: int = 0
	var chests: int = 0
	for ent: Dictionary in data.entity_defs:
		match str(ent.get("kind", "")):
			"enemy": enemies += 1
			"chest": chests += 1

	var path_len: int = -1
	if data.transitions.size() >= 2:
		var entrance: Vector2i = data.transitions[0]["position"] as Vector2i
		var exit_p: Vector2i   = data.transitions[1]["position"] as Vector2i
		path_len = _bfs_dist(entrance, exit_p, walls, w, h)

	var total: int = w * h
	return {
		"size":            Vector2i(w, h),
		"rooms":           rooms_n,
		"connections":     conns_n,
		"walkable":        walkable,
		"wall_floor_ratio": float(total - walkable) / float(maxi(1, walkable)),
		"enemies":         enemies,
		"chests":          chests,
		"entrance_exit_path": path_len,
	}


# ── helpers ───────────────────────────────────────────────────────────────────

static func _is_floor(p: Vector2i, walls: Dictionary, w: int, h: int) -> bool:
	return p.x >= 0 and p.y >= 0 and p.x < w and p.y < h and not walls.has(p)


## True se ALMENO una cella della stanza (rect [x,y,w,h]) è nel set raggiungibile.
static func _room_reachable(rr: Array, reachable: Dictionary) -> bool:
	for yy: int in range(int(rr[1]), int(rr[1]) + int(rr[3])):
		for xx: int in range(int(rr[0]), int(rr[0]) + int(rr[2])):
			if reachable.has(Vector2i(xx, yy)):
				return true
	return false


static func _flood(start: Vector2i, walls: Dictionary, w: int, h: int) -> Dictionary:
	var seen: Dictionary = {}
	if not _is_floor(start, walls, w, h):
		return seen
	var queue: Array[Vector2i] = [start]
	seen[start] = true
	var dirs := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	while not queue.is_empty():
		var cur: Vector2i = queue.pop_back()
		for d: Vector2i in dirs:
			var n: Vector2i = cur + d
			if not seen.has(n) and _is_floor(n, walls, w, h):
				seen[n] = true
				queue.append(n)
	return seen


static func _bfs_dist(start: Vector2i, goal: Vector2i, walls: Dictionary, w: int, h: int) -> int:
	if not _is_floor(start, walls, w, h) or not _is_floor(goal, walls, w, h):
		return -1
	var dist: Dictionary = {start: 0}
	var queue: Array[Vector2i] = [start]
	var head: int = 0
	var dirs := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	while head < queue.size():
		var cur: Vector2i = queue[head]
		head += 1
		if cur == goal:
			return int(dist[cur])
		for d: Vector2i in dirs:
			var n: Vector2i = cur + d
			if not dist.has(n) and _is_floor(n, walls, w, h):
				dist[n] = int(dist[cur]) + 1
				queue.append(n)
	return -1


static func _boss_pos(data: MapData) -> Vector2i:
	# 1) entità boss esplicita
	for ent: Dictionary in data.entity_defs:
		var params: Dictionary = ent.get("params", {}) as Dictionary
		if bool(params.get("boss", false)):
			var raw: Dictionary = ent.get("pos", {}) as Dictionary
			return Vector2i(int(raw.get("x", -1)), int(raw.get("y", -1)))
	# 2) centro della boss room dal metadata
	var meta: Dictionary = data.metadata.get("dungeon_gen", {}) as Dictionary
	var role: Dictionary = meta.get("role_to_room_id", {}) as Dictionary
	if role.has("boss"):
		var bid: int = int(role["boss"])
		for rm_v: Variant in meta.get("rooms", []) as Array:
			var rm: Dictionary = rm_v as Dictionary
			if int(rm.get("id", -1)) == bid:
				var rr: Array = rm.get("rect", []) as Array
				if rr.size() == 4:
					return Vector2i(int(rr[0]) + int(rr[2]) / 2, int(rr[1]) + int(rr[3]) / 2)
	return Vector2i(-1, -1)
