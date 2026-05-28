extends CanvasLayer
# [redesign-v2 Fase 7] Visualizzatore debug del WorldData overworld v2 (300×300).
# 4 modalità: topo (elevation gradient) / eco (ecoregioni) / politics (signorie) / sites.
# 1 cell = 1 pixel (300×300 = 90.000 pixel). Render a ImageTexture + TextureRect.

const _OvConsts = preload("res://scripts/world/OverworldConstants.gd")
const _SiteCls  = preload("res://scripts/world/Site.gd")

var _image: Image = null
var _texture: ImageTexture = null
var _tex_rect: TextureRect = null
var _info_lbl: Label = null
var _seed_input: LineEdit = null
var _render_mode: String = "topo"   # topo | eco | politics | sites
var _mode_btn: Button = null

# Palette topografica
const ELEVATION_KEY_COLORS: Array = [
	[0.00, Color(0.06, 0.18, 0.38)],   # deep sea
	[0.05, Color(0.15, 0.35, 0.65)],
	[0.09, Color(0.45, 0.65, 0.80)],
	[0.11, Color(0.88, 0.82, 0.55)],   # beach
	[0.18, Color(0.55, 0.78, 0.28)],   # plains
	[0.30, Color(0.48, 0.72, 0.22)],
	[0.45, Color(0.65, 0.58, 0.20)],   # hills
	[0.60, Color(0.62, 0.45, 0.25)],   # highlands
	[0.75, Color(0.60, 0.55, 0.45)],   # mountain
	[0.90, Color(0.85, 0.83, 0.80)],   # peak base
	[1.00, Color(0.98, 0.98, 0.98)],   # snow
]


func _ready() -> void:
	layer = 50
	_build_ui()


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.04, 0.04, 0.06, 0.95)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(bg)

	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.offset_left = 20
	root.offset_top = 20
	root.offset_right = -20
	root.offset_bottom = -20
	root.add_theme_constant_override("separation", 6)
	add_child(root)

	# Header
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 6)
	root.add_child(header)

	var title := Label.new()
	title.text = "World Viewer (overworld v2 — 300×300)"
	title.add_theme_font_size_override("font_size", 16)
	title.add_theme_color_override("font_color", Color(0.85, 0.85, 1.0))
	header.add_child(title)

	var seed_lbl := Label.new()
	seed_lbl.text = "  Seed:"
	seed_lbl.add_theme_font_size_override("font_size", 11)
	header.add_child(seed_lbl)

	_seed_input = LineEdit.new()
	_seed_input.text = "12345"
	_seed_input.custom_minimum_size.x = 120
	_seed_input.add_theme_font_size_override("font_size", 11)
	header.add_child(_seed_input)

	var gen_btn := Button.new()
	gen_btn.text = "Generate"
	gen_btn.add_theme_font_size_override("font_size", 11)
	gen_btn.pressed.connect(_on_generate)
	header.add_child(gen_btn)

	_mode_btn = Button.new()
	_mode_btn.text = "Mode: Topo"
	_mode_btn.add_theme_font_size_override("font_size", 11)
	_mode_btn.pressed.connect(_on_mode_pressed)
	header.add_child(_mode_btn)

	var close_btn := Button.new()
	close_btn.text = "[X] Chiudi"
	close_btn.add_theme_font_size_override("font_size", 11)
	close_btn.pressed.connect(func(): hide())
	header.add_child(close_btn)

	# Info
	_info_lbl = Label.new()
	_info_lbl.text = "Premi Generate per creare un mondo (seed selezionato)."
	_info_lbl.add_theme_font_size_override("font_size", 11)
	_info_lbl.add_theme_color_override("font_color", Color(0.7, 0.7, 0.8))
	root.add_child(_info_lbl)

	# Image
	_tex_rect = TextureRect.new()
	_tex_rect.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tex_rect.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tex_rect.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
	_tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	root.add_child(_tex_rect)


func open() -> void:
	show()
	if WorldData.is_initialized:
		_render()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event is InputEventKey and (event as InputEventKey).pressed:
		if (event as InputEventKey).keycode == KEY_ESCAPE:
			hide()
			get_viewport().set_input_as_handled()


func _on_generate() -> void:
	var seed_text: String = _seed_input.text
	var s: int = int(seed_text) if seed_text.is_valid_int() else hash(seed_text)
	_info_lbl.text = "Generazione (seed=%d)…" % s
	await get_tree().process_frame
	var t0: int = Time.get_ticks_msec()
	WorldGenerator.generate(s)
	var t1: int = Time.get_ticks_msec()
	_info_lbl.text = "Seed=%d · %d ms · %d sites" % [s, t1 - t0, WorldData.sites.size()]
	_render()


func _on_mode_pressed() -> void:
	match _render_mode:
		"topo":     _render_mode = "eco"
		"eco":      _render_mode = "politics"
		"politics": _render_mode = "sites"
		"sites":    _render_mode = "topo"
		_:          _render_mode = "topo"
	_mode_btn.text = "Mode: %s" % _render_mode.capitalize()
	if WorldData.is_initialized:
		_render()


# ── Rendering ────────────────────────────────────────────────────────────────

func _render() -> void:
	if not WorldData.is_initialized:
		return
	var w: int = _OvConsts.WORLD_SIZE_TILES
	_image = Image.create(w, w, false, Image.FORMAT_RGBA8)
	for y in w:
		for x in w:
			var i: int = y * w + x
			var col: Color = _color_for_tile(i, x, y)
			_image.set_pixel(x, y, col)

	# Road overlay 1-pixel wide (in tutti i modi tranne sites che è già speciale)
	if _render_mode in ["topo", "eco", "politics"]:
		var road_col := Color(0.70, 0.55, 0.20)
		for y in w:
			for x in w:
				var i: int = y * w + x
				if (WorldData.flags[i] & WorldData.FLAG_ROAD) != 0 \
						and WorldData.ecoregion[i] != _OvConsts.Ecoregion.SEA:
					_image.set_pixel(x, y, road_col)

	# Site overlay
	for s_v in WorldData.sites:
		var s: Site = s_v as Site
		var col: Color = _color_for_site(s)
		# 3×3 quadrato + bordo nero 5×5
		for dy in range(-2, 3):
			for dx in range(-2, 3):
				var nx: int = s.position.x + dx
				var ny: int = s.position.y + dy
				if nx < 0 or ny < 0 or nx >= w or ny >= w:
					continue
				var d: int = absi(dx) + absi(dy)
				if d <= 1:
					_image.set_pixel(nx, ny, col)
				elif d <= 3 and s.site_type == _SiteCls.TYPE_CITY:
					_image.set_pixel(nx, ny, Color.BLACK)

	_texture = ImageTexture.create_from_image(_image)
	_tex_rect.texture = _texture


func _color_for_tile(i: int, _x: int, _y: int) -> Color:
	var eco: int = WorldData.ecoregion[i]
	if eco == _OvConsts.Ecoregion.SEA:
		return Color(0.10, 0.25, 0.55)
	# River overlay (priorità sopra eco/topo)
	if (WorldData.flags[i] & WorldData.FLAG_RIVER) != 0:
		return Color(0.30, 0.55, 0.85)

	match _render_mode:
		"eco":
			var name: String = _OvConsts.ECOREGION_NAMES[eco]
			return _OvConsts.ECOREGION_COLORS.get(name, Color(1, 0, 1))
		"politics":
			var pid: int = WorldData.power_id[i]
			return _power_id_color(pid)
		"sites":
			# Topo desaturato come base
			var c: Color = _elev_color(WorldData.elevation[i])
			return c.lerp(Color(0.55, 0.55, 0.55), 0.55)
		_:
			return _elev_color(WorldData.elevation[i])


func _elev_color(elev: float) -> Color:
	for j in range(ELEVATION_KEY_COLORS.size() - 1):
		var t0: float = float(ELEVATION_KEY_COLORS[j][0])
		var t1: float = float(ELEVATION_KEY_COLORS[j + 1][0])
		if elev >= t0 and elev <= t1:
			var a: float = (elev - t0) / (t1 - t0) if t1 > t0 else 0.0
			return (ELEVATION_KEY_COLORS[j][1] as Color).lerp(
					ELEVATION_KEY_COLORS[j + 1][1] as Color, a)
	return ELEVATION_KEY_COLORS[ELEVATION_KEY_COLORS.size() - 1][1] as Color


func _power_id_color(pid: int) -> Color:
	if pid <= 0:
		return Color(0.3, 0.3, 0.3)
	# Cattedra (id 1) bianca, signorie con hue distinto
	if pid == 1:
		return Color(0.95, 0.95, 0.80)
	const GOLDEN: float = 0.618_034
	var hue: float = fmod(float(pid) * GOLDEN, 1.0)
	return Color.from_hsv(hue, 0.55, 0.80)


func _color_for_site(s: Site) -> Color:
	match s.site_type:
		_SiteCls.TYPE_CITY:             return Color(1.0, 0.85, 0.20)   # giallo oro
		_SiteCls.TYPE_SETTLEMENT:       return Color(0.85, 0.85, 0.85)   # bianco
		_SiteCls.TYPE_DUNGEON_ENTRANCE: return Color(0.85, 0.20, 0.20)   # rosso
		_SiteCls.TYPE_WILD:             return Color(0.60, 0.40, 0.85)   # viola
	return Color.MAGENTA
