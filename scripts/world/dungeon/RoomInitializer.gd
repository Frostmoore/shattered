class_name RoomInitializer
## [dungeon-redesign B.1] Fase "Initialize" (adattata).
##
## Nel modello SPD l'Initialize crea gli oggetti-stanza e il Builder li posiziona.
## Qui i builder creano/posizionano le stanze (BSP dallo spazio, Loop dalla
## griglia) e impostano i ruoli entrance/boss/exit; `tag_specials()` taggа poi
## alcune stanze NON-critiche come tipi speciali (treasure/guard), con una piccola
## "economia di spawn" (rarità, max per floor, preferenza per le foglie/branch).
##
## Chiamata da `FloorGenerator` dopo il Build, in modo uniforme per ogni builder.

# Definizioni dei tipi di stanza speciali assegnabili (Macro-B + D.1).
# (vault/secret arriveranno nella macro-fase E.)
static func _special_defs() -> Array:
	return [
		{
			"key": "treasure", "type": DungeonRoom.Type.TREASURE,
			"archetype_hint": "", "content_tags": ["guaranteed_chest"],
			"weight": 3, "max_per_floor": 2, "leaf_only": true,
		},
		{
			"key": "guard", "type": DungeonRoom.Type.GUARD,
			"archetype_hint": "bastion", "content_tags": [],
			"weight": 2, "max_per_floor": 1, "leaf_only": false,
		},
		# [D.1] Shrine: stanza con un altare (flavor-text in D.3); su foglia/branch.
		{
			"key": "shrine", "type": DungeonRoom.Type.SHRINE,
			"archetype_hint": "", "content_tags": ["altar"],
			"weight": 2, "max_per_floor": 1, "leaf_only": true,
		},
		# [E.3] Secret: stanza dietro una porta SEGRETA (scoperta passiva). SOLO
		# ricompense (guaranteed_chest), MAI chiavi/progressione (anti-softlock). Foglia.
		{
			"key": "secret", "type": DungeonRoom.Type.SECRET,
			"archetype_hint": "", "content_tags": ["guaranteed_chest"],
			"weight": 1, "max_per_floor": 1, "leaf_only": true, "strict_offpath": true,
		},
	]


## Tagga alcune stanze non-critiche come special. Modifica `rooms` in-place.
static func tag_specials(rng: RandomNumberGenerator, rooms: Array[DungeonRoom], role_map: Dictionary, _floor_num: int) -> void:
	var protected: Dictionary = {
		int(role_map.get("entrance", -1)): true,
		int(role_map.get("boss", -1)):     true,
		int(role_map.get("exit", -1)):     true,
	}
	var by_id: Dictionary = {}
	var eligible: Array[int] = []
	for r: DungeonRoom in rooms:
		by_id[r.id] = r
		if not protected.has(r.id):
			eligible.append(r.id)
	if eligible.is_empty():
		return

	# [D.1] Critical path (entrance→exit, entrance→boss): le special la evitano
	# (preferendo i rami laterali). Rilassato sotto se il layout è lineare/senza branch.
	var crit: Dictionary = _critical_path(rooms, role_map)

	# Quota: ~1 special ogni 5 stanze eleggibili, +50% di una extra, cap a 3.
	var quota: int = clampi(int(floor(float(eligible.size()) / 5.0)) + (1 if rng.randf() < 0.5 else 0), 0, 3)
	if quota <= 0:
		return

	var defs: Array = _special_defs()
	var placed_per_type: Dictionary = {}
	var used: Dictionary = {}

	for _i: int in range(quota):
		# Pick pesato fra i tipi con capacità residua.
		var pool: Array = []
		var tw: int = 0
		for s_v: Variant in defs:
			var s: Dictionary = s_v as Dictionary
			if int(placed_per_type.get(s["key"], 0)) < int(s["max_per_floor"]):
				pool.append(s)
				tw += int(s["weight"])
		if pool.is_empty() or tw <= 0:
			break
		var roll: int = rng.randi_range(0, tw - 1)
		var acc: int = 0
		var chosen: Dictionary = pool[0] as Dictionary
		for s_v: Variant in pool:
			var s: Dictionary = s_v as Dictionary
			acc += int(s["weight"])
			if roll < acc:
				chosen = s
				break

		# Candidate (relax a cascata): preferisci fuori-critical-path E foglia;
		# poi molla off-path; poi molla anche leaf → garantisce un piazzamento.
		# `strict_offpath` (segrete): NON rilassa off-path → se manca un ramo, salta.
		var leaf_req: bool = bool(chosen["leaf_only"])
		var strict: bool = bool(chosen.get("strict_offpath", false))
		var cand: Array[int] = _pick_candidates(eligible, used, by_id, crit, leaf_req, true)
		if cand.is_empty() and strict:
			continue   # [E.3] segreta mai sulla critical path: nessun ramo → non piazzarla
		if cand.is_empty():
			cand = _pick_candidates(eligible, used, by_id, crit, leaf_req, false)
		if cand.is_empty():
			cand = _pick_candidates(eligible, used, by_id, crit, false, false)
		if cand.is_empty():
			break

		var pick_id: int = cand[rng.randi_range(0, cand.size() - 1)]
		var picked: DungeonRoom = by_id[pick_id] as DungeonRoom
		picked.type = int(chosen["type"])
		picked.role = str(chosen["key"])
		picked.archetype_hint = str(chosen["archetype_hint"])
		var tags: Array[String] = []
		for t_v: Variant in (chosen["content_tags"] as Array):
			tags.append(str(t_v))
		picked.content_tags = tags
		used[pick_id] = true
		placed_per_type[chosen["key"]] = int(placed_per_type.get(chosen["key"], 0)) + 1


## Candidati eleggibili filtrati: opzionalmente solo foglie e/o solo fuori-critical-path.
static func _pick_candidates(eligible: Array[int], used: Dictionary, by_id: Dictionary, crit: Dictionary, require_leaf: bool, require_offpath: bool) -> Array[int]:
	var out: Array[int] = []
	for rid: int in eligible:
		if used.has(rid):
			continue
		if require_offpath and crit.has(rid):
			continue
		var room: DungeonRoom = by_id[rid] as DungeonRoom
		if require_leaf and room.neighbour_ids.size() > 1:
			continue
		out.append(rid)
	return out


## Insieme delle stanze sulla critical path: unione dei cammini minimi
## entrance→exit e entrance→boss sul grafo delle stanze (neighbour_ids).
static func _critical_path(rooms: Array[DungeonRoom], role_map: Dictionary) -> Dictionary:
	var adj: Dictionary = {}
	for r: DungeonRoom in rooms:
		adj[r.id] = r.neighbour_ids
	var e: int = int(role_map.get("entrance", -1))
	var path: Dictionary = {}
	for target_key: String in ["exit", "boss"]:
		var t: int = int(role_map.get(target_key, -1))
		for rid: int in _bfs_path(adj, e, t):
			path[rid] = true
	return path


## Cammino minimo (lista di id) start→goal via BFS sul grafo `adj`; [] se irraggiungibile.
static func _bfs_path(adj: Dictionary, start: int, goal: int) -> Array[int]:
	if start < 0 or goal < 0:
		return []
	var prev: Dictionary = {start: start}
	var queue: Array[int] = [start]
	var head: int = 0
	while head < queue.size():
		var cur: int = queue[head]
		head += 1
		if cur == goal:
			break
		for nb_v: Variant in adj.get(cur, []):
			var nb: int = int(nb_v)
			if not prev.has(nb):
				prev[nb] = cur
				queue.append(nb)
	if not prev.has(goal):
		return []
	var out: Array[int] = []
	var c: int = goal
	while c != start:
		out.append(c)
		c = int(prev[c])
	out.append(start)
	return out
