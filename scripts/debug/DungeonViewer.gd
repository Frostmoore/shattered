extends CanvasLayer
# [dungeon-redesign A.2] Visualizzatore debug di un dungeon generato.
# Rigenera da seed (come il WorldViewer dell'overworld), permette di sfogliare i
# piani e mostra una render a celle (muri/pavimento/scale/nemici/chest/...).
# Replica il setup pressure-budget di LocationRegistry per una preview standalone.
# Gira IN-GAME (autoload presenti) → è la verifica runtime della Macro-fase A.

const CELL := 6

const COL_BG    := Color(0.05, 0.05, 0.07)
const COL_WALL  := Color(0.11, 0.11, 0.15)
const COL_FLOOR := Color(0.32, 0.32, 0.37)
const COL_UP    := Color(0.30, 0.90, 0.42)   # scala su / entrance
const COL_DOWN  := Color(0.30, 0.78, 0.92)   # scala giù / exit
const COL_ENEMY := Color(0.95, 0.55, 0.20)
const COL_BOSS  := Color(0.95, 0.20, 0.20)
const COL_CHEST := Color(0.95, 0.80, 0.25)
const COL_SAVE  := Color(0.32, 0.52, 1.00)
const COL_DOOR  := Color(0.70, 0.50, 0.30)
const COL_LORE   := Color(0.80, 0.74, 0.50)   # altare/iscrizione/tomba (D.3)
const COL_BREAK  := Color(0.58, 0.42, 0.24)   # barile/cassa (E.2)
const COL_SECRET := Color(0.85, 0.45, 0.95)   # porta segreta (E.3) — risalta nel viewer
const COL_VKEY   := Color(0.98, 0.88, 0.25)   # chiave vault (E.4)
const COL_VAULT  := Color(0.95, 0.30, 0.65)   # porta vault locked (E.4)

var _floors: Array = []          # Array di { data, entrance_pos, exit_pos }
var _floor_idx: int = 0
var _texture: ImageTexture = null
var _tex_rect: TextureRect = null
var _info_lbl: Label = null
var _floor_lbl: Label = null
var _seed_input: LineEdit = null


func _ready() -> void:
	layer = 50
	_build_ui()


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = Color(COL_BG.r, COL_BG.g, COL_BG.b, 0.96)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(bg)

	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.offset_left = 20; root.offset_top = 20; root.offset_right = -20; root.offset_bottom = -20
	root.add_theme_constant_override("separation", 6)
	add_child(root)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 6)
	root.add_child(header)

	var title := Label.new()
	title.text = "Dungeon Viewer"
	title.add_theme_font_size_override("font_size", 16)
	title.add_theme_color_override("font_color", Color(0.85, 0.85, 1.0))
	header.add_child(title)

	var seed_lbl := Label.new()
	seed_lbl.text = "  Seed:"
	header.add_child(seed_lbl)

	_seed_input = LineEdit.new()
	_seed_input.text = "12345"
	_seed_input.custom_minimum_size.x = 120
	header.add_child(_seed_input)

	var gen_btn := Button.new()
	gen_btn.text = "Generate"
	gen_btn.pressed.connect(_on_generate)
	header.add_child(gen_btn)

	var prev_btn := Button.new()
	prev_btn.text = "◀"
	prev_btn.pressed.connect(func() -> void: _change_floor(-1))
	header.add_child(prev_btn)

	_floor_lbl = Label.new()
	_floor_lbl.text = "—/—"
	_floor_lbl.custom_minimum_size.x = 70
	_floor_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header.add_child(_floor_lbl)

	var next_btn := Button.new()
	next_btn.text = "▶"
	next_btn.pressed.connect(func() -> void: _change_floor(1))
	header.add_child(next_btn)

	var val_btn := Button.new()
	val_btn.text = "Valida 50 seed"
	val_btn.pressed.connect(_on_validate_batch)
	header.add_child(val_btn)

	var close_btn := Button.new()
	close_btn.text = "[X] Chiudi"
	close_btn.pressed.connect(func() -> void: hide())
	header.add_child(close_btn)

	_info_lbl = Label.new()
	_info_lbl.text = "Premi Generate per creare un dungeon (seed selezionato)."
	_info_lbl.add_theme_font_size_override("font_size", 11)
	_info_lbl.add_theme_color_override("font_color", Color(0.75, 0.75, 0.85))
	root.add_child(_info_lbl)

	_tex_rect = TextureRect.new()
	_tex_rect.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tex_rect.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tex_rect.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
	_tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_tex_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	root.add_child(_tex_rect)


func open() -> void:
	show()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event is InputEventKey and (event as InputEventKey).pressed:
		if (event as InputEventKey).keycode == KEY_ESCAPE:
			hide()
			get_viewport().set_input_as_handled()


# ── Generazione ──────────────────────────────────────────────────────────────

func _player_level() -> int:
	var gs: Node = get_node_or_null("/root/GameState")
	return int(gs.get("level")) if gs else 1


## Replica il setup multi-floor di LocationRegistry._generate_site_dungeon.
func _generate_dungeon(dungeon_seed: int) -> Array:
	var pl: int = _player_level()
	var meta_rng := RandomNumberGenerator.new()
	meta_rng.seed = dungeon_seed ^ 0x9E3779B9

	var floor_count: int = GameBalance.roll_floor_count(meta_rng, pl)
	var eb: Dictionary = GameBalance.roll_enemy_balance(meta_rng, pl)
	var danger: int = int(eb.get("danger_rating", 1))
	var curve: String = str(eb.get("budget_curve", "rising"))
	var total: int = GameBalance.total_pressure_budget(danger, floor_count)
	var boss_res: int = roundi(float(total) * GameBalance.BOSS_RESERVE_RATIO)
	var elite_res: int = roundi(float(total) * GameBalance.ELITE_RESERVE_RATIO)
	var avail: int = total - boss_res - elite_res
	eb["floor_budgets"]           = GameBalance.floor_pressure_budgets(avail, floor_count, curve, meta_rng)
	eb["total_pressure_budget"]   = total
	eb["boss_pressure_reserved"]  = boss_res
	eb["elite_pressure_reserved"] = elite_res
	var theme: String = DungeonTheme.resolve(meta_rng, "", danger)
	eb["theme"] = theme
	eb["enemy_family_bias"] = DungeonTheme.family_bias(theme)
	# [E.4] decisione vault cross-floor (come LocationRegistry) → visibile nel viewer.
	if floor_count >= 2 and meta_rng.randf() < 0.6:
		var vf: int = meta_rng.randi_range(2, floor_count)
		eb["vault_floor"] = vf
		eb["vault_key_floor"] = meta_rng.randi_range(1, vf - 1)
		eb["vault_key_id"] = "chiave_vault"

	var floors: Array = []
	var frng := RandomNumberGenerator.new()
	for i: int in floor_count:
		frng.seed = dungeon_seed + i * GameBalance.FLOOR_SEED_STRIDE
		floors.append(FloorGenerator.generate(frng, i + 1, floor_count, pl, eb))
	return floors


func _on_generate() -> void:
	var txt: String = _seed_input.text
	var s: int = int(txt) if txt.is_valid_int() else hash(txt)
	var t0: int = Time.get_ticks_msec()
	_floors = _generate_dungeon(s)
	var dt: int = Time.get_ticks_msec() - t0
	_floor_idx = 0
	_info_lbl.text = "Seed=%d · %d piani · %d ms" % [s, _floors.size(), dt]
	_render()


func _change_floor(delta: int) -> void:
	if _floors.is_empty():
		return
	_floor_idx = clampi(_floor_idx + delta, 0, _floors.size() - 1)
	_render()


# ── Rendering ────────────────────────────────────────────────────────────────

func _render() -> void:
	if _floors.is_empty():
		return
	var data: MapData = _floors[_floor_idx]["data"] as MapData
	var w: int = data.width
	var h: int = data.height

	var walls: Dictionary = {}
	for v: Vector2i in data.walls:
		walls[v] = true

	var img := Image.create(w * CELL, h * CELL, false, Image.FORMAT_RGBA8)
	for y: int in range(h):
		for x: int in range(w):
			var col: Color = COL_WALL if walls.has(Vector2i(x, y)) else COL_FLOOR
			# [C] Colora dalla tile-grid tematica, se presente.
			var tv: int = _top_tile(data, x, y)
			if tv >= 0:
				col = TileVocabulary.render(tv)[1] as Color
			_fill_cell(img, x, y, col)

	# Scale (transizioni)
	for t: Dictionary in data.transitions:
		var p: Variant = t.get("position")
		if p is Vector2i:
			var col: Color = COL_UP if str(t.get("stair_type", "")) == "up" else COL_DOWN
			_fill_cell(img, (p as Vector2i).x, (p as Vector2i).y, col)

	# Entità
	for ent: Dictionary in data.entity_defs:
		var raw: Dictionary = ent.get("pos", {}) as Dictionary
		var ex: int = int(raw.get("x", -1))
		var ey: int = int(raw.get("y", -1))
		if ex < 0 or ey < 0:
			continue
		var col: Color = _entity_color(ent)
		_fill_cell(img, ex, ey, col)

	_texture = ImageTexture.create_from_image(img)
	_tex_rect.texture = _texture

	# Info + validazione del piano corrente
	var m: Dictionary = DungeonValidator.metrics(data)
	var issues: Array = DungeonValidator.validate(data)
	_floor_lbl.text = "%d/%d" % [_floor_idx + 1, _floors.size()]
	var seed_part: String = _info_lbl.text.split(" · ")[0]
	_info_lbl.text = "%s · piano %d/%d · %dx%d · stanze=%d nemici=%d chest=%d · path E→X=%d · %s" % [
		seed_part, _floor_idx + 1, _floors.size(), w, h,
		int(m.get("rooms", 0)), int(m.get("enemies", 0)), int(m.get("chests", 0)),
		int(m.get("entrance_exit_path", -1)),
		("✓ valido" if issues.is_empty() else "✗ %d violazioni: %s" % [issues.size(), str(issues)]),
	]
	if not issues.is_empty():
		_info_lbl.add_theme_color_override("font_color", Color(1.0, 0.5, 0.5))
	else:
		_info_lbl.add_theme_color_override("font_color", Color(0.70, 0.90, 0.75))


func _entity_color(ent: Dictionary) -> Color:
	match str(ent.get("kind", "")):
		"enemy":
			var params: Dictionary = ent.get("params", {}) as Dictionary
			return COL_BOSS if bool(params.get("boss", false)) else COL_ENEMY
		"chest":      return COL_CHEST
		"save_point": return COL_SAVE
		"door":
			var dp: Dictionary = ent.get("params", {}) as Dictionary
			return COL_VAULT if bool(dp.get("locked", false)) else COL_DOOR
		"altar", "inscription", "tomb": return COL_LORE
		"barrel", "crate":              return COL_BREAK
		"secret_door":                  return COL_SECRET
		"vault_key":                    return COL_VKEY
	return Color(0.8, 0.8, 0.8)


func _top_tile(data: MapData, x: int, y: int) -> int:
	if data.tile_layers.is_empty():
		return -1
	var idx: int = y * data.width + x
	for li: int in range(data.tile_layers.size() - 1, -1, -1):
		var lyr: PackedByteArray = data.tile_layers[li]
		if idx < 0 or idx >= lyr.size():
			continue
		var v: int = lyr[idx]
		if li == 0 or v != 0:
			return v
	return -1


func _fill_cell(img: Image, cx: int, cy: int, color: Color) -> void:
	for py: int in range(CELL):
		for px: int in range(CELL):
			img.set_pixel(cx * CELL + px, cy * CELL + py, color)


# ── Validazione batch (Verifica A) ────────────────────────────────────────────

func _on_validate_batch() -> void:
	var base_txt: String = _seed_input.text
	var base: int = int(base_txt) if base_txt.is_valid_int() else hash(base_txt)
	var total_floors: int = 0
	var total_issues: int = 0
	var bad_seeds: Array = []
	var t0: int = Time.get_ticks_msec()
	for k: int in range(50):
		var floors: Array = _generate_dungeon(base + k * 101)
		for f: Variant in floors:
			total_floors += 1
			var issues: Array = DungeonValidator.validate((f as Dictionary)["data"] as MapData)
			if not issues.is_empty():
				total_issues += issues.size()
				if bad_seeds.size() < 5:
					bad_seeds.append(base + k * 101)
				print("[DungeonViewer] seed %d: %s" % [base + k * 101, str(issues)])
	var dt: int = Time.get_ticks_msec() - t0
	var msg: String = "Valida 50 seed: %d piani, %d violazioni totali (%d ms)" % [total_floors, total_issues, dt]
	if total_issues > 0:
		msg += " · seed problematici: %s" % str(bad_seeds)
	_info_lbl.text = msg
	_info_lbl.add_theme_color_override("font_color",
		Color(0.70, 0.90, 0.75) if total_issues == 0 else Color(1.0, 0.5, 0.5))
	print("[DungeonViewer] ", msg)
