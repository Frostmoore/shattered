extends CanvasLayer
# Loading screen modale durante generazione del mondo.
# Instanziato programmaticamente da WorldSaveManager.generate_new_world().
# UI costruita in _ready(); nessun .tscn richiesto.

var _bar: ProgressBar
var _step_lbl: Label
var _pct_lbl: Label
var _seed_lbl: Label
var _current_tween: Tween = null


func _ready() -> void:
	layer = 100

	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0, 0, 0, 0.96)
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.07, 0.10, 0.98)
	sb.border_color = Color(0.75, 0.62, 0.20, 0.90)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(4)
	sb.content_margin_left   = 24.0
	sb.content_margin_right  = 24.0
	sb.content_margin_top    = 18.0
	sb.content_margin_bottom = 18.0
	panel.add_theme_stylebox_override("panel", sb)
	panel.custom_minimum_size = Vector2(360, 0)
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	panel.add_child(vbox)

	var title := Label.new()
	title.text = "Generazione del Mondo"
	title.add_theme_color_override("font_color", Color(0.85, 0.72, 0.25))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)

	_step_lbl = Label.new()
	_step_lbl.text = "Inizializzazione…"
	_step_lbl.add_theme_color_override("font_color", Color(0.88, 0.88, 0.88))
	_step_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_step_lbl)

	_bar = ProgressBar.new()
	_bar.min_value = 0.0
	_bar.max_value = 1.0
	_bar.step = 0.001
	_bar.value = 0.0
	_bar.custom_minimum_size = Vector2(320, 18)
	vbox.add_child(_bar)

	_pct_lbl = Label.new()
	_pct_lbl.text = "0%"
	_pct_lbl.add_theme_color_override("font_color", Color(0.60, 0.60, 0.60))
	_pct_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_pct_lbl)

	_seed_lbl = Label.new()
	_seed_lbl.text = "Seed: 0"
	_seed_lbl.add_theme_color_override("font_color", Color(0.38, 0.38, 0.38))
	_seed_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_seed_lbl)


func show_with_seed(gen_seed: int) -> void:
	_seed_lbl.text = "Seed: %d" % gen_seed
	_bar.value = 0.0
	_step_lbl.text = "Inizializzazione…"
	_pct_lbl.text = "0%"
	visible = true


func on_progress(label: String, fraction: float) -> void:
	_step_lbl.text = label
	if _current_tween and _current_tween.is_valid():
		_current_tween.kill()
	_current_tween = create_tween()
	_current_tween.set_ease(Tween.EASE_OUT)
	_current_tween.set_trans(Tween.TRANS_CUBIC)
	var from_val: float = _bar.value
	_current_tween.tween_property(_bar, "value", fraction, 0.3)
	_current_tween.parallel().tween_method(_update_pct, from_val, fraction, 0.3)


func _update_pct(v: float) -> void:
	_pct_lbl.text = "%d%%" % int(v * 100.0)


func on_finished() -> void:
	if _current_tween and _current_tween.is_valid():
		_current_tween.kill()
	var fin := create_tween()
	fin.tween_property(_bar, "value", 1.0, 0.2)
	fin.tween_callback(func() -> void: _pct_lbl.text = "100%")
	fin.tween_interval(0.3)
	fin.tween_property(self, "modulate:a", 0.0, 0.5)
	fin.tween_callback(queue_free)
