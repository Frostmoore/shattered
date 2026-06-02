extends CanvasLayer

# RespecWizardScreen: flow §14 del piano v5.
#
# Stage 0 (intro)   — dialog di conferma intent
# Stage 1..N (pick) — un picker per tier (T1 → Tmax accessibile)
# Stage Preview     — riepilogo catena + risorse + lista unlock
# Stage Commit      — paga + applica via ClassRespecService.respec_chain
#
# Il wizard può essere annullato in qualsiasi stage prima del Commit
# (nessuna risorsa è consumata fino al Commit).

const PANEL_MARGIN := 15

signal completed
signal cancelled

enum Stage { INTRO, PICKING, PREVIEW }

var _stage: Stage         = Stage.INTRO
var _chain: Array         = []   # T1..Tmax (T0 contadino implicito)
var _picker_node: Node    = null # ClassPickerPanel dedicato

# UI
var _intro_panel:   PanelContainer = null
var _preview_panel: PanelContainer = null
var _preview_label: Label          = null


func _ready() -> void:
	layer   = 92
	visible = false
	_build_intro_panel()
	_build_preview_panel()
	_build_picker()


# ── Public API ────────────────────────────────────────────────────

func open() -> void:
	_stage = Stage.INTRO
	_chain.clear()
	_show_intro()
	visible = true


# ── Intro stage ───────────────────────────────────────────────────

func _build_intro_panel() -> void:
	_intro_panel = PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.09, 0.09, 0.15, 0.98)
	style.border_color = Color(0.48, 0.28, 0.28, 1.0)
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	style.content_margin_left   = 14.0
	style.content_margin_right  = 14.0
	style.content_margin_top    = 14.0
	style.content_margin_bottom = 14.0
	_intro_panel.add_theme_stylebox_override("panel", style)
	_intro_panel.set_anchors_preset(Control.PRESET_CENTER)
	_intro_panel.custom_minimum_size = Vector2(420, 0)
	add_child(_intro_panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	_intro_panel.add_child(v)

	var title := Label.new()
	title.text = "Licenza di Ripristino"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 14)
	title.add_theme_color_override("font_color", Color(0.92, 0.86, 0.58))
	v.add_child(title)

	v.add_child(HSeparator.new())

	var body := Label.new()
	body.text = ("Vuoi davvero ricostruire la tua carriera?\n\n"
		+ "• La catena T0→Tmax sarà riselezionata\n"
		+ "• Tutta la collezione (abilità + buff) sarà AZZERATA\n"
		+ "• Tutti gli slot equipaggiati saranno svuotati\n"
		+ "• Il char level resta invariato\n\n"
		+ "Costo: 1 Licenza di Ripristino + %d oro" %
		ClassRespecService.RESPEC_GOLD_COST)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_font_size_override("font_size", 11)
	v.add_child(body)

	v.add_child(HSeparator.new())

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 12)
	v.add_child(btn_row)

	var cancel_btn := Button.new()
	cancel_btn.text = "Annulla"
	cancel_btn.pressed.connect(_cancel_wizard)
	btn_row.add_child(cancel_btn)

	var ok_btn := Button.new()
	ok_btn.text = "Procedi →"
	ok_btn.pressed.connect(_start_picking)
	btn_row.add_child(ok_btn)


func _show_intro() -> void:
	_intro_panel.visible   = true
	_preview_panel.visible = false


# ── Picking stage ─────────────────────────────────────────────────

func _build_picker() -> void:
	_picker_node = load("res://scripts/ui/ClassPickerPanel.gd").new()
	add_child(_picker_node)
	_picker_node.call("set", "layer", 93)   # sopra l'intro/preview
	_picker_node.class_confirmed.connect(_on_picker_confirmed)
	_picker_node.cancelled.connect(_on_picker_cancelled)


func _start_picking() -> void:
	_stage = Stage.PICKING
	_intro_panel.visible = false
	_open_next_picker()


func _open_next_picker() -> void:
	# Determina la classe "from" per questo stage.
	var from_class: String = "contadino" if _chain.is_empty() else str(_chain.back())
	# Verifica se esistono evoluzioni e se il char_level le permette.
	var reg: Node = get_node_or_null("/root/ClassRegistry")
	if reg == null:
		_cancel_wizard()
		return
	var evos: Variant = reg.call("get_evolutions", from_class)
	if not evos is Array or (evos as Array).is_empty():
		# Nessuna evoluzione disponibile → vai a preview.
		_show_preview()
		return

	# Soglia char_level minima per il prossimo tier: 11 per T1, 21 per T2, ecc.
	var next_tier: int = _chain.size() + 1
	var min_char_level: int = next_tier * 10 + 1
	if GameState.level < min_char_level:
		# Il player non ha raggiunto il tier → ferma qui.
		_show_preview()
		return

	_picker_node.call("open_for_evolution", from_class, true)


func _on_picker_confirmed(class_id: String) -> void:
	if _stage != Stage.PICKING:
		return
	_chain.append(class_id)
	_open_next_picker()


func _on_picker_cancelled() -> void:
	if _stage != Stage.PICKING:
		return
	_cancel_wizard()


# ── Preview stage ─────────────────────────────────────────────────

func _build_preview_panel() -> void:
	_preview_panel = PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.09, 0.09, 0.15, 0.98)
	style.border_color = Color(0.48, 0.40, 0.20, 1.0)
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	style.content_margin_left   = 14.0
	style.content_margin_right  = 14.0
	style.content_margin_top    = 14.0
	style.content_margin_bottom = 14.0
	_preview_panel.add_theme_stylebox_override("panel", style)
	_preview_panel.set_anchors_preset(Control.PRESET_CENTER)
	_preview_panel.custom_minimum_size = Vector2(480, 0)
	add_child(_preview_panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	_preview_panel.add_child(v)

	var title := Label.new()
	title.text = "Anteprima Respec"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 14)
	title.add_theme_color_override("font_color", Color(0.92, 0.86, 0.58))
	v.add_child(title)

	v.add_child(HSeparator.new())

	_preview_label = Label.new()
	_preview_label.add_theme_font_size_override("font_size", 11)
	_preview_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_preview_label)

	v.add_child(HSeparator.new())

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 12)
	v.add_child(btn_row)

	var cancel_btn := Button.new()
	cancel_btn.text = "Annulla"
	cancel_btn.pressed.connect(_cancel_wizard)
	btn_row.add_child(cancel_btn)

	var confirm_btn := Button.new()
	confirm_btn.text = "Conferma e paga"
	confirm_btn.pressed.connect(_commit)
	btn_row.add_child(confirm_btn)


func _show_preview() -> void:
	_stage = Stage.PREVIEW
	_preview_label.text = _build_preview_text()
	_preview_panel.visible = true


func _build_preview_text() -> String:
	var lines: Array[String] = []
	var reg: Node = get_node_or_null("/root/ClassRegistry")
	var abil_reg: Node = get_node_or_null("/root/AbilityRegistry")
	var buff_reg: Node = get_node_or_null("/root/BuffRegistry")

	lines.append("Char level: %d (invariato)" % GameState.level)
	lines.append("")
	lines.append("Catena:")
	var full_chain: Array = ["contadino"] + _chain
	for tier_idx: int in full_chain.size():
		var cid: String = str(full_chain[tier_idx])
		var cname: String = cid
		if reg:
			cname = str(reg.call("get_display_name", cid))
		var cl: int = clampi(GameState.level - tier_idx * 10, 0, 10)
		lines.append("  T%d %s (class lv %d)" % [tier_idx, cname, cl])

	# Stima totale unlock.
	var abil_count: int = 0
	var buff_count: int = 0
	for tier_idx: int in full_chain.size():
		var cid: String = str(full_chain[tier_idx])
		var cl: int = clampi(GameState.level - tier_idx * 10, 0, 10)
		if cl <= 0:
			continue
		if abil_reg:
			abil_count += (abil_reg.call("get_for_class_at_level", cid, cl) as Array).size()
		if buff_reg:
			buff_count += (buff_reg.call("get_for_class_at_level", cid, cl) as Array).size()

	lines.append("")
	lines.append("Unlock attesi: %d abilità + %d buff" % [abil_count, buff_count])
	lines.append("")
	lines.append("Costo: 1 Licenza + %d oro" % ClassRespecService.RESPEC_GOLD_COST)
	lines.append("Slot equipaggiati: SARANNO SVUOTATI")
	return "\n".join(lines)


# ── Commit / cancel ───────────────────────────────────────────────

func _commit() -> void:
	var rs: Node = get_node_or_null("/root/ClassRespecService")
	if rs == null:
		_cancel_wizard()
		return
	var ok: bool = bool(rs.call("respec_chain", _chain.duplicate(), GameState.level))
	visible = false
	if ok:
		completed.emit()
	else:
		# Respec service ha già emesso una notifica di errore.
		cancelled.emit()


func _cancel_wizard() -> void:
	visible = false
	cancelled.emit()
