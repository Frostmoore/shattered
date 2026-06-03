class_name FloorGenerator

## Generates a single dungeon floor.
## Returns a Dictionary: { "data": MapData, "entrance_pos": Vector2i, "exit_pos": Vector2i }
## The MapData transitions[0]/[1] hanno target vuoti — li riempie LocationRegistry.
##
## [dungeon-redesign] Pipeline a fasi (SPD-style), STESSA firma/return:
##   INITIALIZE (sizing) → BUILD (Loop/Bsp) → tag special (RoomInitializer)
##   → PAINT (BasePainter) → SHIM (Rect2i + indici dai ruoli) → Content → Enemy
##   → DoorPlacer (porte sulle connessioni).
## Pipeline puramente seeded (usa solo `rng`) → persistenza/determinismo nel mondo.

static func generate(rng: RandomNumberGenerator, floor_num: int, total_floors: int, player_level: int = 1, enemy_balance: Dictionary = {}) -> Dictionary:
	# ── D.4 Quest dungeon? template handcrafted opt-in via enemy_balance["template"] ─
	var template_id: String = str(enemy_balance.get("template", ""))
	var template: Dictionary = TemplateBuilder.load_template(template_id) if template_id != "" else {}
	var theme_id: String = str(enemy_balance.get("theme", "cave"))

	# ── SIZE (dal template se fisso, altrimenti rolled) ───────────────────────
	var width: int
	var height: int
	if not template.is_empty():
		var tb: Vector2i = TemplateBuilder.bounds(template)
		width = tb.x
		height = tb.y
	else:
		var size: Dictionary = GameBalance.roll_dungeon_size(rng, player_level)
		width  = int(size["width"])
		height = int(size["height"])

	# ── D.2 Level feeling (sempre rollato; size-mult SOLO per procedurale) ────
	var feeling: String = DungeonFeeling.roll(rng, floor_num, total_floors)
	if template.is_empty():
		var fmult: float = DungeonFeeling.size_mult(feeling)
		if fmult != 1.0:
			width  = clampi(roundi(float(width) * fmult), width, 160)
			height = clampi(roundi(float(height) * fmult), height, 124)

	# ── BUILD (template fisso, oppure builder per tema; fallback Loop→Bsp) ────
	var built: Dictionary
	var builder_name: String
	if not template.is_empty():
		built = TemplateBuilder.build(rng, Vector2i(width, height), template)
		builder_name = "template"
	else:
		# INITIALIZE: sizing params delle stanze (rolled con rng).
		var room_variance: int = rng.randi_range(-GameBalance.ROOM_RNG_VARIANCE, GameBalance.ROOM_RNG_VARIANCE)
		var room_min: int = maxi(2, rng.randi_range(GameBalance.ROOM_MIN_SIZE_LO, GameBalance.ROOM_MIN_SIZE_HI) + room_variance)
		var room_max: int = maxi(rng.randi_range(GameBalance.ROOM_MAX_SIZE_LO, GameBalance.ROOM_MAX_SIZE_HI) + room_variance, room_min + 2)
		var params: Dictionary = {
			"room_min":     room_min,
			"room_max":     room_max,
			"bsp_min_leaf": room_max + GameBalance.BSP_LEAF_EXTRA,
			"loop_frac":    rng.randf_range(GameBalance.CORRIDOR_LOOP_MIN, GameBalance.CORRIDOR_LOOP_MAX),
		}
		built = _build(rng, Vector2i(width, height), params, DungeonTheme.builder_for(theme_id))
		builder_name = str(built.get("builder", "?"))
	var rooms: Array[DungeonRoom] = built["rooms"]
	var connections: Array[DungeonConnection] = built["connections"]
	var role_map: Dictionary = built["role_to_room_id"]

	# ── INITIALIZE 2: tag dei tipi special (uniforme per ogni builder) ────────
	RoomInitializer.tag_specials(rng, rooms, role_map, floor_num)
	# [E.4] Vault forzato su questo floor (deciso a livello-dungeon in LocationRegistry,
	# così la chiave sta su un floor precedente). Stanza foglia non critica → off-path.
	if int(enemy_balance.get("vault_floor", -1)) == floor_num:
		_force_vault_room(rng, rooms)
	# [E.3/E.4] connessioni delle stanze secret→SECRET, vault→LOCKED (DoorPlacer le legge).
	_mark_special_connections(rooms, connections)

	# ── PAINT (scava muri + registra corridor_cells) ──────────────────────────
	var wall_set: Dictionary = BasePainter.paint(rooms, connections, width, height)

	var data := MapData.new()
	data.type   = "dungeon"
	data.width  = width
	data.height = height

	# ── SHIM: Array[Rect2i] + indici dai ruoli; rooms come `rooms_meta` ───────
	var rects: Array[Rect2i] = []
	for r: DungeonRoom in rooms:
		rects.append(r.rect)
	var entrance_idx: int = int(role_map["entrance"])
	var boss_idx: int     = int(role_map["boss"])
	var exit_idx: int      = int(role_map["exit"])

	# ── CONTENT (scale/falò/chest; chest garantite nelle treasure room) ───────
	ContentPlacer.place(rng, data, rects, entrance_idx, boss_idx, exit_idx, floor_num, total_floors, player_level, rooms, feeling)

	# ── ENEMIES (usa archetype_hint dalle stanze, se presente) ────────────────
	EnemyPlacer.place(rng, data, rects, entrance_idx, boss_idx, exit_idx, floor_num, total_floors, enemy_balance, rooms)

	# ── DOORS (dopo content/enemy → evita celle occupate) ─────────────────────
	DoorPlacer.place(data, rooms, connections)

	# ── PROPS (D.3): altari (shrine) + iscrizioni/tombe per tema, testo bakato ─
	# `flavor_used` vive in enemy_balance → dedup dei testi per-dungeon (cross-floor).
	if not enemy_balance.has("flavor_used"):
		enemy_balance["flavor_used"] = {}
	PropPlacer.place(rng, data, rooms, theme_id, floor_num, enemy_balance["flavor_used"] as Dictionary)

	# ── [E.4] Chiave del vault su un floor PRECEDENTE (cross-floor, anti-softlock) ─
	if int(enemy_balance.get("vault_key_floor", -1)) == floor_num:
		_place_vault_key(rng, data, rooms, str(enemy_balance.get("vault_key_id", "chiave_vault")), floor_num)

	# ── Convert wall_set to MapData.walls + border ────────────────────────────
	for pos: Variant in wall_set:
		data.walls.append(pos as Vector2i)
	_assert_border(data, width, height)

	# ── Torce sui muri delle stanze (sorgenti di luce + sprite) ───────────────
	# DEVE stare DOPO il popolamento di data.walls (altrimenti i candidati-muro
	# sono vuoti e non si piazza nessuna torcia) e PRIMA di ThemePainter (così le
	# posizioni torcia entrano in `occ` e la voragine non ci si scava sotto).
	_place_torches(rng, data, rooms, floor_num)

	# [C.2] Tile-grid tematico — dopo che `walls` è finalizzato (incl. bordo).
	# (può aggiungere voragini bloccanti a `data.walls`.)
	ThemePainter.paint(rng, data, theme_id, rooms, feeling)

	var entrance_pos: Vector2i = (data.transitions[0]["position"] as Vector2i)
	var exit_pos: Vector2i     = (data.transitions[1]["position"] as Vector2i)
	data.player_start = entrance_pos

	# [dungeon-redesign] Metadati di generazione per DungeonViewer/DungeonValidator.
	data.metadata["dungeon_gen"] = {
		"builder":         builder_name,
		"theme":           theme_id,
		"feeling":         feeling,
		"rooms":           _rooms_meta(rooms),
		"role_to_room_id": role_map.duplicate(true),
		"connections":     _connections_meta(connections),
	}
	data.metadata["minimap_enabled"] = true   # [minimap] HUD la mostra nei dungeon

	return {
		"data":         data,
		"entrance_pos": entrance_pos,
		"exit_pos":     exit_pos,
	}


# ── Builder selection ─────────────────────────────────────────────────────────

## Prova LoopBuilder; se l'output non è valido (raro), ripiega su BspBuilder.
static func _build(rng: RandomNumberGenerator, bounds: Vector2i, params: Dictionary, pref: String = "loop") -> Dictionary:
	if pref == "line":
		var bl: Dictionary = LineBuilder.build(rng, bounds, params)
		if _build_ok(bl):
			bl["builder"] = "line"
			return bl
	# [F.2] Varietà topologica: i temi "loop" usano talvolta la figura a "8".
	if pref == "figure8" or (pref != "line" and rng.randf() < 0.35):
		var bf: Dictionary = FigureEightBuilder.build(rng, bounds, params)
		if _build_ok(bf):
			bf["builder"] = "figure8"
			return bf
	var built: Dictionary = LoopBuilder.build(rng, bounds, params)
	if _build_ok(built):
		built["builder"] = "loop"
		return built
	built = BspBuilder.build(rng, bounds, params)
	built["builder"] = "bsp"
	return built


static func _build_ok(built: Dictionary) -> bool:
	var rooms: Array = built.get("rooms", []) as Array
	if rooms.size() < 3:
		return false
	var role: Dictionary = built.get("role_to_room_id", {}) as Dictionary
	if not (role.has("entrance") and role.has("boss") and role.has("exit")):
		return false
	var e: int = int(role["entrance"]); var b: int = int(role["boss"]); var x: int = int(role["exit"])
	return e != b and b != x and e != x


# [E.4] Converte una stanza FOGLIA non critica in vault (porta LOCKED via
# _mark_special_connections; chest garantita via content_tag). Foglia ⇒ off-path
# ⇒ il vault è OPZIONALE (la critical path non lo attraversa → niente softlock).
static func _force_vault_room(rng: RandomNumberGenerator, rooms: Array[DungeonRoom]) -> void:
	# Preferisci una FOGLIA standard; in mancanza, converti una foglia già-reward
	# (treasure/guard/shrine) — resta off-path. MAI entrance/boss/exit/secret.
	var cands: Array[DungeonRoom] = []
	var fallback: Array[DungeonRoom] = []
	for r: DungeonRoom in rooms:
		if r.neighbour_ids.size() != 1:
			continue
		if r.role == "standard":
			cands.append(r)
		elif r.role == "treasure" or r.role == "guard" or r.role == "shrine":
			fallback.append(r)
	var pool: Array[DungeonRoom] = cands if not cands.is_empty() else fallback
	if pool.is_empty():
		return
	var room: DungeonRoom = pool[rng.randi_range(0, pool.size() - 1)]
	room.role = "vault"
	room.type = DungeonRoom.Type.VAULT
	room.archetype_hint = ""
	if not room.content_tags.has("guaranteed_chest"):
		room.content_tags.append("guaranteed_chest")


# [E.4] Piazza la chiave del vault in una stanza NON critica, NON segreta, NON vault
# (apertamente raggiungibile → la chiave si trova sempre prima della porta).
static func _place_vault_key(rng: RandomNumberGenerator, data: MapData, rooms: Array[DungeonRoom], key_id: String, floor_num: int) -> void:
	var eligible: Array[DungeonRoom] = []
	for r: DungeonRoom in rooms:
		if r.role == "entrance" or r.role == "exit" or r.role == "boss" or r.role == "secret" or r.role == "vault":
			continue
		eligible.append(r)
	if eligible.is_empty():
		return
	var room: DungeonRoom = eligible[rng.randi_range(0, eligible.size() - 1)]
	var pos: Vector2i = ContentPlacer._free_tile_in_room(room.rect, ContentPlacer._occupied(data))
	if pos == Vector2i(-1, -1):
		return
	data.add_entity("vault_key", "vaultkey_f%d" % floor_num, pos, {"key_id": key_id})


# Piazza torce (sorgenti di luce) sui MURI adiacenti al bordo interno delle stanze.
# 0-2 per stanza. Deterministico (rng del floor) → persistito in entity_defs.
static func _place_torches(rng: RandomNumberGenerator, data: MapData, rooms: Array[DungeonRoom], floor_num: int) -> void:
	var walls: Dictionary = {}
	for w: Vector2i in data.walls:
		walls[w] = true
	for ri: int in range(rooms.size()):
		var rect: Rect2i = rooms[ri].rect
		var cands: Array[Vector2i] = []
		for x: int in range(rect.position.x, rect.position.x + rect.size.x):
			_torch_cand(walls, cands, Vector2i(x, rect.position.y - 1))
			_torch_cand(walls, cands, Vector2i(x, rect.position.y + rect.size.y))
		for y: int in range(rect.position.y, rect.position.y + rect.size.y):
			_torch_cand(walls, cands, Vector2i(rect.position.x - 1, y))
			_torch_cand(walls, cands, Vector2i(rect.position.x + rect.size.x, y))
		if cands.is_empty():
			continue
		var n: int = 1
		if rect.size.x * rect.size.y >= 64 and rng.randf() < 0.6:
			n = 2
		if rng.randf() < 0.2:
			n = 0
		for i: int in range(cands.size() - 1, 0, -1):
			var j: int = rng.randi_range(0, i)
			var tmp: Vector2i = cands[i]
			cands[i] = cands[j]
			cands[j] = tmp
		for k: int in range(mini(n, cands.size())):
			data.add_entity("torch", "torch_f%d_%d_%d" % [floor_num, ri, k], cands[k], {"radius": 4, "color": [1.0, 0.7, 0.3]})


static func _torch_cand(walls: Dictionary, cands: Array[Vector2i], cell: Vector2i) -> void:
	if walls.has(cell) and not cands.has(cell):
		cands.append(cell)


# [E.3/E.4] Imposta door_type sulle connessioni verso stanze secret (SECRET) e
# vault (LOCKED) → DoorPlacer piazzerà la porta giusta (segreta/chiusa a chiave).
static func _mark_special_connections(rooms: Array[DungeonRoom], connections: Array[DungeonConnection]) -> void:
	var role_by_id: Dictionary = {}
	for r: DungeonRoom in rooms:
		role_by_id[r.id] = r.role
	for c: DungeonConnection in connections:
		var ra: String = str(role_by_id.get(c.from_room_id, ""))
		var rb: String = str(role_by_id.get(c.to_room_id, ""))
		if ra == "secret" or rb == "secret":
			c.door_type = DungeonConnection.DoorType.SECRET
		elif ra == "vault" or rb == "vault":
			c.door_type = DungeonConnection.DoorType.LOCKED


# ── Metadata helpers (tipi semplici, save-safe) ───────────────────────────────

static func _rooms_meta(rooms: Array[DungeonRoom]) -> Array:
	var out: Array = []
	for r: DungeonRoom in rooms:
		out.append({
			"id":         r.id,
			"role":       r.role,
			"type":       r.type,
			"rect":       [r.rect.position.x, r.rect.position.y, r.rect.size.x, r.rect.size.y],
			"neighbours": r.neighbour_ids.duplicate(),
		})
	return out


static func _connections_meta(connections: Array[DungeonConnection]) -> Array:
	var out: Array = []
	for c: DungeonConnection in connections:
		out.append({"from": c.from_room_id, "to": c.to_room_id, "door_type": c.door_type})
	return out


static func _assert_border(data: MapData, width: int, height: int) -> void:
	var wall_dict: Dictionary = {}
	for w: Vector2i in data.walls:
		wall_dict[w] = true

	for x: int in range(width):
		if not wall_dict.has(Vector2i(x, 0)):
			data.walls.append(Vector2i(x, 0))
		if not wall_dict.has(Vector2i(x, height - 1)):
			data.walls.append(Vector2i(x, height - 1))
	for y: int in range(1, height - 1):
		if not wall_dict.has(Vector2i(0, y)):
			data.walls.append(Vector2i(0, y))
		if not wall_dict.has(Vector2i(width - 1, y)):
			data.walls.append(Vector2i(width - 1, y))
