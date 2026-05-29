extends CanvasLayer
# [redesign-v2 Fase 13] Menu crafting NPC-driven.
# Apre tramite NPC blacksmith/armorer. Mostra ricette per vendor_type:
# verde se craftabile, rossa con lista materiali mancanti se no.

var _vendor_type: String = ""   # "blacksmith" | "armorer"
var _list: VBoxContainer = null
var _title_lbl: Label = null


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
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	panel.add_theme_stylebox_override("panel", style)
	panel.custom_minimum_size = Vector2(500, 0)
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	panel.add_child(vbox)

	_title_lbl = Label.new()
	_title_lbl.text = "Fabbro"
	_title_lbl.add_theme_font_size_override("font_size", 16)
	_title_lbl.add_theme_color_override("font_color", Color(0.92, 0.78, 0.35))
	_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_title_lbl)

	var hint := Label.new()
	hint.text = "ESC per chiudere · Click sulla ricetta verde per craftare"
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


# vendor_type = "blacksmith" o "armorer". Determina quali ricette mostrare.
func open(vendor_type: String) -> void:
	_vendor_type = vendor_type
	_title_lbl.text = "Fabbro" if vendor_type == "blacksmith" else "Armaiolo"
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


func _populate() -> void:
	for c in _list.get_children():
		c.queue_free()

	var recipes: Array = CraftingDB.get_recipes_for_vendor(_vendor_type)
	if recipes.is_empty():
		var empty := Label.new()
		empty.text = "Nessuna ricetta disponibile."
		empty.add_theme_color_override("font_color", Color(0.70, 0.70, 0.70))
		_list.add_child(empty)
		return

	# Ordina per tier crescente, poi per nome
	recipes.sort_custom(func(a, b):
		var ta: int = int(a.get("tier", 1))
		var tb: int = int(b.get("tier", 1))
		if ta != tb:
			return ta < tb
		return str(a.get("id", "")) < str(b.get("id", ""))
	)

	for r_v in recipes:
		var r: Dictionary = r_v as Dictionary
		_list.add_child(_build_entry(r))


func _build_entry(recipe: Dictionary) -> PanelContainer:
	var entry := PanelContainer.new()
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.10, 0.10, 0.13, 0.95)
	bg.set_border_width_all(0)
	entry.add_theme_stylebox_override("panel", bg)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2)
	entry.add_child(vb)

	var check: Dictionary = CraftingService.check(str(recipe.get("id", "")))
	var ok: bool = bool(check.get("ok", false))

	var result_id: String = str(recipe.get("result_item_id", ""))
	var result_name: String = ItemDB.get_display_name(result_id)
	var gold: int = int(recipe.get("gold_cost", 0))

	# Header line: name + tier + gold + status
	var header := Label.new()
	header.text = "%s  T%d  (%dg)  %s" % [
		result_name, int(recipe.get("tier", 1)), gold,
		"✓" if ok else "✗"
	]
	header.add_theme_font_size_override("font_size", 12)
	header.add_theme_color_override("font_color",
			Color(0.50, 0.85, 0.40) if ok else Color(0.80, 0.45, 0.45))
	vb.add_child(header)

	# Materiali: lista "ingot_iron × 2  (hai 5)"
	for m_v in recipe.get("materials", []) as Array:
		var m: Dictionary = m_v as Dictionary
		var mid: String = str(m.get("item_id", ""))
		var need: int = int(m.get("quantity", 0))
		var have: int = Inventory.get_quantity(mid)
		var line := Label.new()
		line.text = "  - %s × %d  (hai %d)" % [ItemDB.get_display_name(mid), need, have]
		line.add_theme_font_size_override("font_size", 10)
		var ok_mat: bool = have >= need
		line.add_theme_color_override("font_color",
				Color(0.75, 0.75, 0.75) if ok_mat else Color(0.85, 0.55, 0.55))
		vb.add_child(line)

	# Craft button (sempre presente ma disabilitato se non ok)
	var btn := Button.new()
	btn.text = "Forgia" if ok else "Materiali mancanti"
	btn.disabled = not ok
	btn.add_theme_font_size_override("font_size", 11)
	btn.pressed.connect(func(): _on_craft_pressed(recipe))
	vb.add_child(btn)

	return entry


func _on_craft_pressed(recipe: Dictionary) -> void:
	var rid: String = str(recipe.get("id", ""))
	if CraftingService.craft(rid):
		_populate()   # refresh stato (materiali consumati, ricetta forse non più craftabile)
