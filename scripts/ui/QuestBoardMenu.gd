extends CanvasLayer
# [redesign-v2 Fase 14] Bacheca delle Condotte — Camere di Condotta.
# Pattern identico a CraftingMenu: _build_ui() in _ready, _populate() aggiorna lista.

const BOARD_REFRESH_DAYS: int = 7

var _list:      VBoxContainer = null
var _title_lbl: Label         = null


func _ready() -> void:
	layer = 60
	visible = false
	_build_ui()


func _build_ui() -> void:
	var overlay := ColorRect.new()
	overlay.color = Color(0, 0, 0, 0.55)
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.07, 0.07, 0.10, 0.98)
	style.border_color = Color(0.75, 0.62, 0.20, 0.90)
	style.set_border_width_all(1)
	style.content_margin_left   = 14
	style.content_margin_right  = 14
	style.content_margin_top    = 10
	style.content_margin_bottom = 10
	panel.add_theme_stylebox_override("panel", style)
	panel.custom_minimum_size = Vector2(500, 0)
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	panel.add_child(vbox)

	_title_lbl = Label.new()
	_title_lbl.text = "Bacheca delle Condotte"
	_title_lbl.add_theme_font_size_override("font_size", 16)
	_title_lbl.add_theme_color_override("font_color", Color(0.92, 0.78, 0.35))
	_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_title_lbl)

	var hint := Label.new()
	hint.text = "ESC per chiudere · Accetta commissioni o ritira le ricompense"
	hint.add_theme_font_size_override("font_size", 10)
	hint.add_theme_color_override("font_color", Color(0.65, 0.65, 0.70))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(hint)

	vbox.add_child(HSeparator.new())

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 420)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(scroll)

	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 3)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)


func open() -> void:
	_ensure_board()
	_populate()
	show()


func close() -> void:
	hide()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).is_echo():
		if (event as InputEventKey).keycode == KEY_ESCAPE:
			close()
			get_viewport().set_input_as_handled()


func _ensure_board() -> void:
	if GameState.board_quests.is_empty():
		_refresh_board()


func _refresh_board() -> void:
	GameState.board_quests = QuestGenerator.generate_board()
	GameState.board_last_refresh_day = GameState.total_minutes / 1440
	for q_raw: Variant in GameState.board_quests:
		if q_raw is Dictionary:
			QuestManager.register_dynamic_quest(q_raw as Dictionary)
	EventBus.quest_board_refreshed.emit()


func _populate() -> void:
	for c: Node in _list.get_children():
		c.queue_free()

	if GameState.board_quests.is_empty():
		var empty := Label.new()
		empty.text = "Nessuna commissione disponibile."
		empty.add_theme_color_override("font_color", Color(0.70, 0.70, 0.70))
		_list.add_child(empty)
		return

	for q_raw: Variant in GameState.board_quests:
		if q_raw is Dictionary:
			_list.add_child(_build_entry(q_raw as Dictionary))

	# Bottone aggiorna bacheca (fondo lista)
	_list.add_child(HSeparator.new())
	var active_count: int = _count_active_board_quests()
	var days_since: int = (GameState.total_minutes / 1440) - GameState.board_last_refresh_day
	var can_refresh: bool = (active_count == 0) and \
			(days_since >= BOARD_REFRESH_DAYS or GameState.board_quests.is_empty())
	var refresh_btn := Button.new()
	refresh_btn.text = "Aggiorna Bacheca"
	refresh_btn.disabled = not can_refresh
	refresh_btn.add_theme_font_size_override("font_size", 11)
	if active_count > 0:
		refresh_btn.tooltip_text = "Hai commissioni in corso. Completale prima di aggiornare."
	elif days_since < BOARD_REFRESH_DAYS and not GameState.board_quests.is_empty():
		refresh_btn.tooltip_text = "Disponibile tra %d giorni." % (BOARD_REFRESH_DAYS - days_since)
	refresh_btn.pressed.connect(func():
		_refresh_board()
		_populate()
	)
	_list.add_child(refresh_btn)


func _build_entry(q: Dictionary) -> PanelContainer:
	var quest_id: String = str(q.get("id", ""))
	var is_active: bool  = GameState.active_quests.has(quest_id)
	var is_ready: bool   = GameState.ready_quests.has(quest_id)
	var is_done: bool    = GameState.completed_quests.has(quest_id)

	var entry := PanelContainer.new()
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.10, 0.10, 0.13, 0.95)
	bg.set_border_width_all(0)
	entry.add_theme_stylebox_override("panel", bg)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2)
	entry.add_child(vb)

	# Titolo + stato
	var title_color: Color
	var prefix: String
	if is_done:
		title_color = Color(0.50, 0.50, 0.50)
		prefix = "✓ "
	elif is_ready:
		title_color = Color(1.0, 0.75, 0.20)
		prefix = "● "
	elif is_active:
		title_color = Color(0.50, 0.90, 0.50)
		prefix = "● "
	else:
		title_color = Color(0.95, 0.90, 0.70)
		prefix = "  "

	var title_lbl := Label.new()
	title_lbl.text = prefix + str(q.get("title", "?"))
	title_lbl.add_theme_font_size_override("font_size", 12)
	title_lbl.add_theme_color_override("font_color", title_color)
	vb.add_child(title_lbl)

	# Descrizione (nascosta se completata)
	if not is_done:
		var desc_lbl := Label.new()
		desc_lbl.text = "  " + str(q.get("description", ""))
		desc_lbl.add_theme_font_size_override("font_size", 10)
		desc_lbl.add_theme_color_override("font_color", Color(0.72, 0.72, 0.72))
		vb.add_child(desc_lbl)

	# Obiettivi con progresso (solo se attiva)
	if is_active or is_ready:
		var raw_obj: Variant = q.get("objectives", [])
		if raw_obj is Array:
			for obj_raw: Variant in (raw_obj as Array):
				if not obj_raw is Dictionary:
					continue
				var obj: Dictionary = obj_raw as Dictionary
				var target: String = str(obj.get("target_id", ""))
				var required: int  = int(obj.get("required", 1))
				var progress: int  = QuestManager.get_progress(quest_id, target)
				var obj_lbl := Label.new()
				obj_lbl.text = "  Uccisi: %d / %d" % [mini(progress, required), required]
				obj_lbl.add_theme_font_size_override("font_size", 10)
				var done_color: Color = Color(0.40, 0.80, 0.40) if progress >= required else Color(0.75, 0.75, 0.75)
				obj_lbl.add_theme_color_override("font_color", done_color)
				vb.add_child(obj_lbl)

	# Ricompense
	var rewards_raw: Variant = q.get("rewards", {})
	if rewards_raw is Dictionary and not is_done:
		var r: Dictionary = rewards_raw as Dictionary
		var xp: int   = int(r.get("xp", 0))
		var gold: int = int(r.get("gold", 0))
		var rep_parts: PackedStringArray = []
		var rep_raw: Variant = r.get("faction_rep", [])
		if rep_raw is Array:
			for e_raw: Variant in (rep_raw as Array):
				if e_raw is Dictionary:
					var e: Dictionary = e_raw as Dictionary
					var fid: String   = str(e.get("faction_id", ""))
					var amt: int      = int(e.get("amount", 0))
					if fid != "" and amt != 0:
						var fname: String = FactionDisplay.get_display_name(fid)
						rep_parts.append("+%d %s" % [amt, fname])
		var reward_str: String = "  Ricompensa: %d xp · %d g" % [xp, gold]
		if not rep_parts.is_empty():
			reward_str += " · " + "  /  ".join(rep_parts)
		var reward_lbl := Label.new()
		reward_lbl.text = reward_str
		reward_lbl.add_theme_font_size_override("font_size", 10)
		reward_lbl.add_theme_color_override("font_color", Color(0.80, 0.75, 0.40))
		vb.add_child(reward_lbl)

	# Pulsante azione
	if is_ready:
		var turn_btn := Button.new()
		turn_btn.text = "Ritira Ricompensa"
		turn_btn.add_theme_font_size_override("font_size", 11)
		turn_btn.pressed.connect(func():
			QuestManager.try_complete_quest(quest_id)
			_populate()
		)
		vb.add_child(turn_btn)
	elif not is_active and not is_done:
		var accept_btn := Button.new()
		accept_btn.text = "Accetta"
		accept_btn.add_theme_font_size_override("font_size", 11)
		accept_btn.pressed.connect(func():
			QuestManager.start_quest(quest_id)
			_populate()
		)
		vb.add_child(accept_btn)

	return entry


func _count_active_board_quests() -> int:
	var count: int = 0
	for q_raw: Variant in GameState.board_quests:
		if not q_raw is Dictionary:
			continue
		var qid: String = str((q_raw as Dictionary).get("id", ""))
		if GameState.active_quests.has(qid):
			count += 1
	return count
