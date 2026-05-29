extends CanvasLayer
# [redesign-v2 Fase 8] Fast-travel UI: lista dei siti scoperti, click → teleport
# istantaneo + time advance cosmetico. Tasto T sull'overworld apre il menu.

const _OvConsts = preload("res://scripts/world/OverworldConstants.gd")
const _SiteCls  = preload("res://scripts/world/Site.gd")

const FAST_TRAVEL_TIME_MIN: int = 360   # +6 ore in-game per ogni teleport

const _SITE_LABELS: Dictionary = {
	"city":             "Città",
	"settlement":       "Insediamento",
	"dungeon_entrance": "Ingresso",
	"wild":             "Sito Wild",
}

var _list: VBoxContainer = null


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
	panel.custom_minimum_size = Vector2(420, 0)
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	panel.add_child(vbox)

	var title := Label.new()
	title.text = "Viaggio Rapido"
	title.add_theme_font_size_override("font_size", 16)
	title.add_theme_color_override("font_color", Color(0.92, 0.78, 0.35))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)

	var hint := Label.new()
	hint.text = "ESC o T per chiudere · Click su una destinazione per partire"
	hint.add_theme_font_size_override("font_size", 10)
	hint.add_theme_color_override("font_color", Color(0.65, 0.65, 0.70))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(hint)

	vbox.add_child(HSeparator.new())

	# Scroll container per la lista
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 380)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(scroll)

	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 2)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)


func open() -> void:
	_populate()
	show()


func close() -> void:
	hide()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).is_echo():
		var k: int = (event as InputEventKey).keycode
		if k == KEY_ESCAPE or k == KEY_T:
			close()
			get_viewport().set_input_as_handled()


func _populate() -> void:
	for c in _list.get_children():
		c.queue_free()

	if not WorldData.is_initialized:
		var lbl := Label.new()
		lbl.text = "Nessun mondo caricato."
		lbl.add_theme_color_override("font_color", Color(0.70, 0.70, 0.70))
		_list.add_child(lbl)
		return

	var discovered: Array = []
	var player_pos: Vector2i = GameState.player_position
	for s_v in WorldData.sites:
		var s: Site = s_v as Site
		if s.discovered:
			discovered.append(s)

	if discovered.is_empty():
		var lbl := Label.new()
		lbl.text = "Nessuna destinazione scoperta. Esplora il mondo."
		lbl.add_theme_color_override("font_color", Color(0.70, 0.70, 0.70))
		_list.add_child(lbl)
		return

	# Ordina per distanza dal player
	discovered.sort_custom(func(a, b):
		var da: float = (a.position - player_pos).length()
		var db: float = (b.position - player_pos).length()
		return da < db
	)

	for s_v in discovered:
		var s: Site = s_v as Site
		_list.add_child(_build_entry(s, player_pos))


func _build_entry(s: Site, player_pos: Vector2i) -> Button:
	var btn := Button.new()
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", 11)
	var label: String = str(_SITE_LABELS.get(s.site_type, s.site_type))
	var dist: int = int((s.position - player_pos).length())
	var site_name: String = s.display_name if s.display_name != "" else s.id
	btn.text = "  %-22s  %s  ·  %d tile" % [site_name, label, dist]
	# Color per type
	match s.site_type:
		_SiteCls.TYPE_CITY:             btn.add_theme_color_override("font_color", Color(1.0, 0.85, 0.20))
		_SiteCls.TYPE_SETTLEMENT:       btn.add_theme_color_override("font_color", Color(0.92, 0.92, 0.92))
		_SiteCls.TYPE_DUNGEON_ENTRANCE: btn.add_theme_color_override("font_color", Color(0.95, 0.35, 0.35))
		_SiteCls.TYPE_WILD:             btn.add_theme_color_override("font_color", Color(0.70, 0.50, 0.95))
	btn.pressed.connect(func(): _on_destination_picked(s))
	return btn


func _on_destination_picked(s: Site) -> void:
	# [redesign-v2 Fase 8 hotfix] Early exit se sei già lì.
	if s.position == GameState.player_position:
		EventBus.notification_shown.emit(Notification.warning("Sei già qui."))
		close()
		return
	# Teleport sul tile del sito
	GameState.player_position = s.position
	# Reveal area di destinazione
	WorldData.reveal_around(s.position.x, s.position.y, 12)
	# Emette player_moved PRIMA del time advance: aggiorna prima ecoregion/signoria
	# nel listener OverworldMap, poi avanza il tempo cosmetico.
	EventBus.player_moved.emit(s.position)
	TimeManager.advance(FAST_TRAVEL_TIME_MIN)
	# Sync visuale Player + camera
	var map: BaseMap = WorldManager.get_current_map() as BaseMap
	if map != null and map.has_method("sync_player_to_position"):
		map.call("sync_player_to_position", s.position)
	close()
