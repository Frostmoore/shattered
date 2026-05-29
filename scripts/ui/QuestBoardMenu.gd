extends CanvasLayer

# [redesign-v2 Fase 14] Bacheca delle Condotte — Camere di Condotta.
# Mostra 5 commissioni procedurali (generate da QuestGenerator).
# Si apre interagendo con il "Delegato delle Camere" nelle città.

const BOARD_REFRESH_DAYS: int = 7


func _ready() -> void:
	visible = false
	layer = 10


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey:
		var ke := event as InputEventKey
		if ke.keycode == KEY_ESCAPE and ke.pressed and not ke.is_echo():
			get_viewport().set_input_as_handled()
			close()


func open() -> void:
	_ensure_board()
	_rebuild()
	visible = true


func close() -> void:
	visible = false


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
	_rebuild()


func _rebuild() -> void:
	for child: Node in get_children():
		child.queue_free()

	# Semi-transparent backdrop — click chiude
	var overlay := ColorRect.new()
	overlay.color = Color(0.0, 0.0, 0.0, 0.65)
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.gui_input.connect(_on_overlay_input)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(overlay)

	# Panel centrale
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(500, 440)
	panel.set_anchors_preset(Control.PRESET_CENTER)
	add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	panel.add_child(vbox)

	# ── Header ──────────────────────────────────────────────────────────────
	var header := HBoxContainer.new()
	vbox.add_child(header)

	var title_lbl := Label.new()
	title_lbl.text = "Bacheca delle Condotte — Camere di Condotta"
	title_lbl.add_theme_font_size_override("font_size", 14)
	title_lbl.add_theme_color_override("font_color", Color(1.0, 0.80, 0.30))
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title_lbl)

	var close_btn := Button.new()
	close_btn.text = "X"
	close_btn.custom_minimum_size = Vector2(28, 0)
	close_btn.pressed.connect(close)
	header.add_child(close_btn)

	vbox.add_child(HSeparator.new())

	# ── Lista commissioni ────────────────────────────────────────────────────
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(480, 310)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(scroll)

	var quest_list := VBoxContainer.new()
	quest_list.add_theme_constant_override("separation", 6)
	quest_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(quest_list)

	if GameState.board_quests.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "Nessuna commissione disponibile."
		empty_lbl.add_theme_color_override("font_color", Color(0.55, 0.55, 0.55))
		quest_list.add_child(empty_lbl)
	else:
		for q_raw: Variant in GameState.board_quests:
			if q_raw is Dictionary:
				_add_quest_entry(quest_list, q_raw as Dictionary)

	vbox.add_child(HSeparator.new())

	# ── Bottom bar ───────────────────────────────────────────────────────────
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 6)
	vbox.add_child(bottom)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(spacer)

	# Refresh button: disponibile se nessuna commissione è attiva AND
	# (bacheca vuota o è passata la settimana)
	var active_count: int = _count_active_board_quests()
	var days_since: int = (GameState.total_minutes / 1440) - GameState.board_last_refresh_day
	var can_refresh: bool = (active_count == 0) and (days_since >= BOARD_REFRESH_DAYS or GameState.board_quests.is_empty())

	var refresh_btn := Button.new()
	refresh_btn.text = "Aggiorna Bacheca"
	refresh_btn.disabled = not can_refresh
	if active_count > 0:
		refresh_btn.tooltip_text = "Hai commissioni in corso. Completale prima di aggiornare."
	elif days_since < BOARD_REFRESH_DAYS and not GameState.board_quests.is_empty():
		refresh_btn.tooltip_text = "La bacheca si aggiorna ogni 7 giorni (%d giorni rimasti)." % (BOARD_REFRESH_DAYS - days_since)
	refresh_btn.pressed.connect(_refresh_board)
	bottom.add_child(refresh_btn)

	var close_btn2 := Button.new()
	close_btn2.text = "Chiudi"
	close_btn2.pressed.connect(close)
	bottom.add_child(close_btn2)


func _add_quest_entry(list: VBoxContainer, q: Dictionary) -> void:
	var quest_id: String = str(q.get("id", ""))
	var is_active: bool  = GameState.active_quests.has(quest_id)
	var is_done: bool    = GameState.completed_quests.has(quest_id) or GameState.ready_quests.has(quest_id)

	var entry := PanelContainer.new()
	entry.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var evbox := VBoxContainer.new()
	evbox.add_theme_constant_override("separation", 2)
	evbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	entry.add_child(evbox)

	# Titolo
	var title_color: Color = Color(0.50, 0.50, 0.50) if is_done else \
			(Color(0.50, 0.90, 0.50) if is_active else Color(0.95, 0.90, 0.70))
	var prefix: String = "✓ " if is_done else ("● " if is_active else "  ")
	var title_lbl := Label.new()
	title_lbl.text = prefix + str(q.get("title", "?"))
	title_lbl.add_theme_font_size_override("font_size", 13)
	title_lbl.add_theme_color_override("font_color", title_color)
	evbox.add_child(title_lbl)

	# Descrizione
	if not is_done:
		var desc_lbl := Label.new()
		desc_lbl.text = "  " + str(q.get("description", ""))
		desc_lbl.add_theme_font_size_override("font_size", 11)
		desc_lbl.add_theme_color_override("font_color", Color(0.72, 0.72, 0.72))
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		evbox.add_child(desc_lbl)

	# Ricompense
	var rewards_raw: Variant = q.get("rewards", {})
	if rewards_raw is Dictionary:
		var r: Dictionary = rewards_raw as Dictionary
		var xp: int   = int(r.get("xp", 0))
		var gold: int = int(r.get("gold", 0))
		var rep_parts: Array[String] = []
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
			reward_str += " · " + " / ".join(rep_parts)
		var reward_lbl := Label.new()
		reward_lbl.text = reward_str
		reward_lbl.add_theme_font_size_override("font_size", 11)
		reward_lbl.add_theme_color_override("font_color", Color(0.80, 0.75, 0.40))
		evbox.add_child(reward_lbl)

	# Pulsante accetta / stato
	if not is_active and not is_done:
		var accept_btn := Button.new()
		accept_btn.text = "Accetta"
		accept_btn.pressed.connect(_accept_quest.bind(quest_id))
		evbox.add_child(accept_btn)
	elif is_active:
		var active_lbl := Label.new()
		active_lbl.text = "  ● In corso"
		active_lbl.add_theme_font_size_override("font_size", 11)
		active_lbl.add_theme_color_override("font_color", Color(0.40, 0.80, 0.40))
		evbox.add_child(active_lbl)

	list.add_child(entry)


func _accept_quest(quest_id: String) -> void:
	QuestManager.start_quest(quest_id)
	_rebuild()


func _count_active_board_quests() -> int:
	var count: int = 0
	for q_raw: Variant in GameState.board_quests:
		if not q_raw is Dictionary:
			continue
		var qid: String = str((q_raw as Dictionary).get("id", ""))
		if GameState.active_quests.has(qid):
			count += 1
	return count


func _on_overlay_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			close()
