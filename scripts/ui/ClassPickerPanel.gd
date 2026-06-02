extends CanvasLayer

signal class_confirmed(class_id: String)
signal cancelled()

const PANEL_MARGIN  := 15
const TOOLTIP_W     := 205.0
const GRID_COLUMNS  := 8

var _cards: Array        = []
var _selected_class: Dictionary = {}
var _confirm_btn: Button
var _cancel_btn:  Button
var _tooltip: PanelContainer
var _tooltip_label: Label
var _grid: GridContainer
# [M4.2] from_class parametrizzato. Default "contadino" per il new-game
# (T0 → T1). Per le evoluzioni forzate viene impostato a runtime via
# open_for_evolution(from_class).
var _from_class: String = "contadino"
var _is_blocking: bool  = false   # se true, ui_cancel non chiude il picker


func _ready() -> void:
	layer   = 90
	visible = false
	_build_ui()


func _get_card_count() -> int:
	return _cards.size()


func open() -> void:
	_from_class = "contadino"
	_is_blocking = false
	_selected_class = {}
	_confirm_btn.disabled = true
	if _cancel_btn != null:
		_cancel_btn.visible = true
	_refresh_grid()
	visible = true


# [M4.2/M4.5+] Apre il picker filtrato per le evoluzioni di `from_class`.
# Se `allow_cancel` è false (default), il bottone Indietro è nascosto
# (evoluzione forzata). Se true, l'utente può cancellare (usato dal
# RespecWizardScreen).
func open_for_evolution(from_class: String, allow_cancel: bool = false) -> void:
	_from_class = from_class
	_is_blocking = not allow_cancel
	_selected_class = {}
	_confirm_btn.disabled = true
	if _cancel_btn != null:
		_cancel_btn.visible = allow_cancel
	_refresh_grid()
	visible = true


func _refresh_grid() -> void:
	for card: Node in _cards:
		card.queue_free()
	_cards.clear()
	_populate_grid(_grid)


# ── costruzione UI ────────────────────────────────────────────────────────────

func _build_ui() -> void:
	var overlay := ColorRect.new()
	overlay.color = Color(0, 0, 0, 0.60)
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(overlay)

	var panel := PanelContainer.new()
	var pstyle := StyleBoxFlat.new()
	pstyle.bg_color = Color(0.09, 0.09, 0.15, 0.98)
	pstyle.border_color = Color(0.28, 0.28, 0.48, 1.0)
	pstyle.set_border_width_all(1)
	pstyle.set_corner_radius_all(4)
	pstyle.content_margin_left   = 12.0
	pstyle.content_margin_right  = 12.0
	pstyle.content_margin_top    = 10.0
	pstyle.content_margin_bottom = 10.0
	panel.add_theme_stylebox_override("panel", pstyle)
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.offset_left   = PANEL_MARGIN
	panel.offset_right  = -PANEL_MARGIN
	panel.offset_top    = PANEL_MARGIN
	panel.offset_bottom = -PANEL_MARGIN
	add_child(panel)

	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 6)
	panel.add_child(outer)

	var title := Label.new()
	title.text = LocaleManager.t("CLASS_PICKER_TITLE")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 13)
	title.add_theme_color_override("font_color", Color(0.92, 0.86, 0.58))
	outer.add_child(title)

	outer.add_child(HSeparator.new())

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(scroll)

	var grid := GridContainer.new()
	grid.columns = GRID_COLUMNS
	grid.add_theme_constant_override("h_separation", 5)
	grid.add_theme_constant_override("v_separation", 5)
	scroll.add_child(grid)

	_grid = grid

	outer.add_child(HSeparator.new())

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 12)
	outer.add_child(btn_row)

	_cancel_btn = Button.new()
	_cancel_btn.text = "← Indietro"
	_cancel_btn.pressed.connect(func() -> void:
		visible = false
		cancelled.emit()
	)
	btn_row.add_child(_cancel_btn)

	_confirm_btn = Button.new()
	_confirm_btn.text = LocaleManager.t("CLASS_PICKER_CONFIRM")
	_confirm_btn.disabled = true
	_confirm_btn.pressed.connect(_on_confirm)
	btn_row.add_child(_confirm_btn)

	_build_tooltip()


func _populate_grid(grid: GridContainer) -> void:
	var reg: Node = get_node_or_null("/root/ClassRegistry")
	if not reg:
		return
	# [16l/M4.2] Branching tree: il picker mostra solo le evoluzioni di
	# `_from_class` (default "contadino" al new-game). Filtra inoltre per
	# unlock (milestone) e implementation status.
	var allowed_ids: Array[String] = reg.call("get_evolutions", _from_class)
	var implemented: Array = reg.call("get_implemented")
	implemented = implemented.filter(func(data: Dictionary) -> bool:
		return allowed_ids.has(str(data.get("id", "")))
	)
	implemented.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ta: int = int(a.get("tier", 0))
		var tb: int = int(b.get("tier", 0))
		if ta != tb:
			return ta < tb
		return str(a.get("name", "")) < str(b.get("name", ""))
	)
	var gmt: Node = get_node_or_null("/root/GlobalMilestoneTracker")
	implemented = implemented.filter(func(data: Dictionary) -> bool:
		if not gmt:
			return true
		return bool(gmt.call("is_class_unlocked", str(data.get("id", ""))))
	)
	for data: Dictionary in implemented:
		var card: Node = load("res://scripts/ui/ClassCard.gd").new()
		card.call("setup", data)
		card.connect("hovered",      _on_card_hovered)
		card.connect("unhovered",    _on_card_unhovered)
		card.connect("card_pressed", _on_card_pressed)
		grid.add_child(card)
		_cards.append(card)


func _build_tooltip() -> void:
	_tooltip = PanelContainer.new()
	var ts := StyleBoxFlat.new()
	ts.bg_color = Color(0.07, 0.07, 0.12, 0.97)
	ts.border_color = Color(0.38, 0.38, 0.58)
	ts.set_border_width_all(1)
	ts.set_corner_radius_all(3)
	ts.content_margin_left   = 8.0
	ts.content_margin_right  = 8.0
	ts.content_margin_top    = 6.0
	ts.content_margin_bottom = 6.0
	_tooltip.add_theme_stylebox_override("panel", ts)
	_tooltip.custom_minimum_size = Vector2(TOOLTIP_W, 0)
	_tooltip.visible = false
	_tooltip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_tooltip)

	_tooltip_label = Label.new()
	_tooltip_label.add_theme_font_size_override("font_size", 10)
	_tooltip_label.add_theme_color_override("font_color", Color(0.90, 0.90, 0.90))
	_tooltip_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tooltip_label.custom_minimum_size = Vector2(TOOLTIP_W - 16.0, 0)
	_tooltip.add_child(_tooltip_label)


# ── eventi carte ──────────────────────────────────────────────────────────────

func _on_card_hovered(data: Dictionary) -> void:
	_tooltip_label.text = _tooltip_text(data)
	_tooltip.visible = true
	_move_tooltip()


func _on_card_unhovered() -> void:
	_tooltip.visible = false


func _on_card_pressed(data: Dictionary) -> void:
	_selected_class = data
	var sel_id: String = str(data.get("id", ""))
	for card: Node in _cards:
		card.call("set_selected", card.call("get_class_id") == sel_id)
	_confirm_btn.disabled = false


func _process(_dt: float) -> void:
	if visible and _tooltip.visible:
		_move_tooltip()


func _move_tooltip() -> void:
	var m: Vector2  = get_viewport().get_mouse_position()
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var tx: float = m.x + 14.0
	if tx + TOOLTIP_W > vp.x - 4.0:
		tx = m.x - TOOLTIP_W - 6.0
	var ty: float = clampf(m.y + 14.0, 4.0, vp.y - _tooltip.size.y - 4.0)
	_tooltip.position = Vector2(tx, ty)


func _on_confirm() -> void:
	if _selected_class.is_empty():
		return
	visible = false
	class_confirmed.emit(str(_selected_class.get("id", "contadino")))


# ── testo tooltip ─────────────────────────────────────────────────────────────

func _tooltip_text(d: Dictionary) -> String:
	var cid: String = str(d.get("id", ""))
	var lines: Array[String] = []
	lines.append(LocaleManager.t("CLASS_TOOLTIP_TIER", {"name": ClassRegistry.get_display_name(cid), "tier": int(d.get("tier", 1))}))
	lines.append("──────────────────")
	lines.append(ClassRegistry.get_display_desc(cid))
	lines.append("")

	var primary: Variant = d.get("primary", [])
	if primary is Array and not (primary as Array).is_empty():
		var plist: Array = primary as Array
		lines.append(LocaleManager.t("CLASS_TOOLTIP_ATTR_MAIN", {
			"attrs": ", ".join(plist.map(func(a: Variant) -> String: return str(a).to_upper()))}))

	var growth: Variant = d.get("growth", {})
	if growth is Dictionary:
		var parts: Array[String] = []
		for attr: String in ["str", "dex", "int", "vit", "wil"]:
			var v: int = int((growth as Dictionary).get(attr, 0))
			if v > 0:
				parts.append("%s+%d" % [attr.to_upper(), v])
		if not parts.is_empty():
			lines.append(LocaleManager.t("CLASS_TOOLTIP_GROWTH", {"values": ", ".join(parts)}))

	lines.append("")
	lines.append("──────────────────")
	_append_ability_block(lines, cid, true)
	lines.append("")
	_append_ability_block(lines, cid, false)

	lines.append("")
	lines.append("──────────────────")
	var unlock: Variant = d.get("unlock", {})
	if unlock is Dictionary:
		lines.append(LocaleManager.t("CLASS_TOOLTIP_UNLOCK", {"condition": _unlock_label(unlock as Dictionary)}))

	return "\n".join(lines)


# [17a] Render del blocco passive o active. is_passive=true → passive.
func _append_ability_block(lines: Array[String], cid: String, is_passive: bool) -> void:
	var data: Dictionary = ClassRegistry.get_passive_data(cid) if is_passive else ClassRegistry.get_active_data(cid)
	if data.is_empty():
		return
	var slot_label: String = LocaleManager.t("CLASS_SLOT_PASSIVE") if is_passive else LocaleManager.t("CLASS_SLOT_ACTIVE")
	var cat: String = str(data.get("category", ""))
	var header: String = "[%s · %s]" % [slot_label, cat]
	var impl: Dictionary = data.get("implementation", {}) as Dictionary
	if str(impl.get("status", "")) == "planned":
		header += " " + LocaleManager.t("CLASS_SLOT_PLANNED")
	var ab_name: String = ClassRegistry.get_display_passive_name(cid) if is_passive else ClassRegistry.get_display_active_name(cid)
	var ab_desc: String = ClassRegistry.get_display_passive_desc(cid) if is_passive else ClassRegistry.get_display_active_desc(cid)
	lines.append("%s  %s" % [header, ab_name])
	lines.append(ab_desc)
	if not is_passive:
		var cost_str: String = ClassRegistry.format_active_cost(data.get("cost", {}) as Dictionary)
		var cd_str:   String = ClassRegistry.format_active_cooldown(data.get("cooldown", {}) as Dictionary)
		var meta: Array[String] = []
		if not cost_str.is_empty(): meta.append(cost_str)
		if not cd_str.is_empty():   meta.append(cd_str)
		if not meta.is_empty():
			lines.append("  " + "  |  ".join(meta))


func _unlock_label(u: Dictionary) -> String:
	var t: String = str(u.get("type", ""))
	var v: int    = int(u.get("value", 0))
	match t:
		"always":                      return LocaleManager.t("CLASS_UNLOCK_ALWAYS")
		"level":                       return LocaleManager.t("CLASS_UNLOCK_LEVEL", {"value": v})
		"kills_total":                 return LocaleManager.t("CLASS_UNLOCK_KILLS_TOTAL", {"value": v})
		"kills_boss":                  return LocaleManager.t("CLASS_UNLOCK_KILLS_BOSS", {"value": v})
		"dungeons_completed":          return LocaleManager.t("CLASS_UNLOCK_DUNGEONS", {"value": v})
		"dungeons_completed_no_death": return LocaleManager.t("CLASS_UNLOCK_DUNGEONS_NO_DEATH", {"value": v})
		"deaths_total":                return LocaleManager.t("CLASS_UNLOCK_DEATHS", {"value": v})
		"damage_dealt_total":          return LocaleManager.t("CLASS_UNLOCK_DAMAGE_DEALT", {"value": v})
		"damage_taken_total":          return LocaleManager.t("CLASS_UNLOCK_DAMAGE_TAKEN", {"value": v})
		"damage_absorbed_total":       return LocaleManager.t("CLASS_UNLOCK_DAMAGE_ABSORBED", {"value": v})
		"scrolls_collected":           return LocaleManager.t("CLASS_UNLOCK_SCROLLS", {"value": v})
		"chests_opened":               return LocaleManager.t("CLASS_UNLOCK_CHESTS", {"value": v})
		"quests_completed":            return LocaleManager.t("CLASS_UNLOCK_QUESTS", {"value": v})
		"npcs_spoken":                 return LocaleManager.t("CLASS_UNLOCK_NPCS", {"value": v})
		"consumables_used":            return LocaleManager.t("CLASS_UNLOCK_CONSUMABLES", {"value": v})
		"consumable_types_used":       return LocaleManager.t("CLASS_UNLOCK_CONSUMABLE_TYPES", {"value": v})
		"items_collected_unique":      return LocaleManager.t("CLASS_UNLOCK_ITEMS_UNIQUE", {"value": v})
		"items_identified":            return LocaleManager.t("CLASS_UNLOCK_ITEMS_IDENTIFIED", {"value": v})
		"overworld_tiles":             return LocaleManager.t("CLASS_UNLOCK_OVERWORLD_TILES", {"value": v})
		"overworld_zones_visited":     return LocaleManager.t("CLASS_UNLOCK_OVERWORLD_ZONES_VISITED", {"value": v})
		"overworld_zones_explored":    return LocaleManager.t("CLASS_UNLOCK_OVERWORLD_ZONES_ALL")
		"dungeon_floors_total":        return LocaleManager.t("CLASS_UNLOCK_DUNGEON_FLOORS", {"value": v})
		"dungeon_floor_no_damage":     return LocaleManager.t("CLASS_UNLOCK_DUNGEON_FLOOR_NO_DAMAGE")
		"dungeon_rooms_explored":      return LocaleManager.t("CLASS_UNLOCK_DUNGEON_ROOMS", {"value": v})
		"dungeon_clear_no_death":      return LocaleManager.t("CLASS_UNLOCK_DUNGEON_CLEAR_NO_DEATH")
		"tiles_explored_total":        return LocaleManager.t("CLASS_UNLOCK_TILES_TOTAL", {"value": v})
		"combat_wins_no_items":        return LocaleManager.t("CLASS_UNLOCK_COMBAT_NO_ITEMS", {"value": v})
		"equip_full_set":              return LocaleManager.t("CLASS_UNLOCK_EQUIP_FULL_SET")
		"stat_threshold":
			return LocaleManager.t("CLASS_UNLOCK_STAT_THRESHOLD", {"attr": str(u.get("attr", "")).to_upper(), "value": v})
		"dual_stat_threshold":
			return LocaleManager.t("CLASS_UNLOCK_DUAL_STAT_THRESHOLD", {
				"attr1": str(u.get("attr1", "")).to_upper(),
				"attr2": str(u.get("attr2", "")).to_upper(), "value": v})
		"near_death_survived":         return LocaleManager.t("CLASS_UNLOCK_NEAR_DEATH", {"value": v})
		"survived_at_1hp":             return LocaleManager.t("CLASS_UNLOCK_1HP_SURVIVED", {"value": v})
		"attacks_dodged_total":        return LocaleManager.t("CLASS_UNLOCK_ATTACKS_DODGED", {"value": v})
		"gold_accumulated":            return LocaleManager.t("CLASS_UNLOCK_GOLD", {"value": v})
		"boss_killed_no_damage":       return LocaleManager.t("CLASS_UNLOCK_BOSS_NO_DAMAGE")
		"boss_killed_no_items":        return LocaleManager.t("CLASS_UNLOCK_BOSS_NO_ITEMS")
		"class_respec_count":          return LocaleManager.t("CLASS_UNLOCK_RESPEC_COUNT", {"value": v})
		"kills_enemy_type_all":        return LocaleManager.t("CLASS_UNLOCK_KILLS_ALL_TYPES")
		"save_points_used":            return LocaleManager.t("CLASS_UNLOCK_SAVE_POINTS", {"value": v})
		"enemies_seen_die":            return LocaleManager.t("CLASS_UNLOCK_ENEMIES_SEEN_DIE", {"value": v})
		"all_classes_completed":       return LocaleManager.t("CLASS_UNLOCK_ALL_CLASSES_59")
		_:                             return "%s (%d)" % [t, v]
