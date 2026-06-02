extends CanvasLayer

# [M10] AbilitySkillScreen: pannello di progressione abilità/classe. Toggle K.
#
# Due viste, selezionabili con i tab in alto:
#   • "Abilità"      → i 10 unlock della classe corrente (Lv 1-10) con stato.
#   • "Albero classi"→ branch tree visuale dell'intero DAG delle 60 classi,
#                      a riquadri disposti in colonne per tier e collegati da
#                      linee a gomito. La classe attuale è evidenziata, il
#                      percorso d'origine è in oro, le evoluzioni disponibili
#                      in verde.
#
# UI costruita in codice (no .tscn). Si auto-registra a
# EventBus.toggle_ability_screen in _ready.

const _SLOT_LABEL := {
	"normal":   "ABILITÀ",
	"ultimate": "ULTIMATE",
	"buff":     "BUFF",
}

# ── Layout del tree ───────────────────────────────────────────────
const COL_W    := 172.0
const ROW_H    := 30.0
const BOX_W    := 150.0
const BOX_H    := 24.0
const PAD      := 24.0
const HEADER_H := 20.0

const COL_GOLD   := Color(0.88, 0.74, 0.28)
const COL_GREEN  := Color(0.42, 0.86, 0.46)
const COL_FAINT  := Color(0.34, 0.36, 0.46, 0.45)

var _header:    Label          = null
var _list_vbox: VBoxContainer  = null

# Tab + viste
var _btn_abil:   Button         = null
var _btn_tree:   Button         = null
var _abil_view:  ScrollContainer = null
var _tree_view:  ScrollContainer = null
var _tree_canvas: Control        = null
var _edges:       Control        = null

# Cache del grafo (statico → costruito una volta)
var _graph_built: bool       = false
var _tiers:        Dictionary = {}   # tier:int → Array[String] ordinato
var _children_map: Dictionary = {}   # id → Array[String]
var _parents_map:  Dictionary = {}   # id → Array[String]
var _names:        Dictionary = {}   # id → display name
var _descs:        Dictionary = {}   # id → display desc

# Stato per-refresh (rilevanza rispetto alla classe corrente)
var _rects:            Dictionary = {}   # id → Rect2
var _lineage_edges:    Dictionary = {}   # "parent>child" → true
var _avail:            Dictionary = {}   # id → true (evoluzioni disponibili)
var _current_for_edges: String    = ""


func _ready() -> void:
	layer   = 93
	visible = false
	_build_ui()
	EventBus.toggle_ability_screen.connect(_on_toggle)


func _on_toggle() -> void:
	if visible:
		visible = false
		return
	_refresh()
	visible = true


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and (event as InputEventKey).pressed \
			and (event as InputEventKey).keycode in [KEY_ESCAPE, KEY_K]:
		visible = false
		get_viewport().set_input_as_handled()


# ── Costruzione UI ────────────────────────────────────────────────

func _build_ui() -> void:
	var overlay := ColorRect.new()
	overlay.color = Color(0, 0, 0, 0.62)
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(overlay)

	var panel := PanelContainer.new()
	var pstyle := StyleBoxFlat.new()
	pstyle.bg_color = Color(0.09, 0.09, 0.15, 0.98)
	pstyle.border_color = Color(0.40, 0.45, 0.70, 1.0)
	pstyle.set_border_width_all(1)
	pstyle.set_corner_radius_all(4)
	pstyle.content_margin_left = 14.0
	pstyle.content_margin_right = 14.0
	pstyle.content_margin_top = 10.0
	pstyle.content_margin_bottom = 10.0
	panel.add_theme_stylebox_override("panel", pstyle)
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.offset_left = 40.0
	panel.offset_right = -40.0
	panel.offset_top = 30.0
	panel.offset_bottom = -30.0
	add_child(panel)

	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 6)
	panel.add_child(outer)

	var title := Label.new()
	title.text = "PROGRESSIONE DI CLASSE"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 14)
	title.add_theme_color_override("font_color", Color(0.92, 0.86, 0.58))
	outer.add_child(title)

	_header = Label.new()
	_header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_header.add_theme_font_size_override("font_size", 11)
	_header.add_theme_color_override("font_color", Color(0.80, 0.84, 0.95))
	outer.add_child(_header)

	# ── Tab bar ──
	var tabs := HBoxContainer.new()
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	tabs.add_theme_constant_override("separation", 8)
	outer.add_child(tabs)

	_btn_abil = _make_tab_button("Abilità")
	_btn_abil.pressed.connect(func() -> void: _show_view("abil"))
	tabs.add_child(_btn_abil)

	_btn_tree = _make_tab_button("Albero classi")
	_btn_tree.pressed.connect(func() -> void: _show_view("tree"))
	tabs.add_child(_btn_tree)

	outer.add_child(HSeparator.new())

	# ── Vista Abilità ──
	_abil_view = ScrollContainer.new()
	_abil_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_abil_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_abil_view.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(_abil_view)

	_list_vbox = VBoxContainer.new()
	_list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_vbox.add_theme_constant_override("separation", 2)
	_abil_view.add_child(_list_vbox)

	# ── Vista Albero ──
	_tree_view = ScrollContainer.new()
	_tree_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tree_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tree_view.visible = false
	outer.add_child(_tree_view)

	_tree_canvas = Control.new()
	_tree_canvas.mouse_filter = Control.MOUSE_FILTER_PASS
	_tree_view.add_child(_tree_canvas)

	_edges = Control.new()
	_edges.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_edges.position = Vector2.ZERO
	_edges.draw.connect(_on_edges_draw)
	_tree_canvas.add_child(_edges)   # dietro ai box (aggiunto per primo)

	var hint := Label.new()
	hint.text = "K / Esc per chiudere   ·   oro = origine   ·   verde = evoluzioni disponibili"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 9)
	hint.add_theme_color_override("font_color", Color(0.55, 0.55, 0.60))
	outer.add_child(hint)

	_show_view("abil")


func _make_tab_button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", 11)
	b.custom_minimum_size = Vector2(140, 22)
	return b


func _show_view(which: String) -> void:
	var tree_active: bool = which == "tree"
	if _abil_view != null:
		_abil_view.visible = not tree_active
	if _tree_view != null:
		_tree_view.visible = tree_active
	if _btn_abil != null:
		_btn_abil.disabled = not tree_active   # il tab attivo appare "premuto"
	if _btn_tree != null:
		_btn_tree.disabled = tree_active
	if tree_active:
		_refresh_tree()


# ── Refresh ───────────────────────────────────────────────────────

func _refresh() -> void:
	var class_id: String = str(GameState.current_class)
	var class_lv: int    = int(GameState.class_level)
	var char_lv: int     = int(GameState.level)

	var class_reg: Node = get_node_or_null("/root/ClassRegistry")
	var cname: String = class_id
	var tier: int = 0
	if class_reg != null:
		cname = str(class_reg.call("get_display_name", class_id))
		tier = int((class_reg.call("get_class_data", class_id) as Dictionary).get("tier", 0))

	_header.text = "%s (Tier %d)   ·   Char Lv %d   ·   Class Lv %d/10   ·   Collezione: %d abilità, %d buff" % [
		cname, tier, char_lv, class_lv,
		GameState.unlocked_abilities.size(), GameState.unlocked_buffs.size()]

	_refresh_abilities(class_id, class_lv)
	if _tree_view != null and _tree_view.visible:
		_refresh_tree()


func _refresh_abilities(class_id: String, class_lv: int) -> void:
	for c: Node in _list_vbox.get_children():
		c.queue_free()

	var entries: Array = _collect_class_entries(class_id)
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.get("unlock_level", 0)) < int(b.get("unlock_level", 0)))
	for e: Dictionary in entries:
		_list_vbox.add_child(_make_entry_row(e, class_lv))


# Raccoglie i 10 unlock della classe (8 ability + 2 buff) con metadati.
func _collect_class_entries(class_id: String) -> Array:
	var out: Array = []
	var ab_reg: Node = get_node_or_null("/root/AbilityRegistry")
	var bf_reg: Node = get_node_or_null("/root/BuffRegistry")
	if ab_reg != null:
		for d_v: Variant in ab_reg.call("get_by_owner_class", class_id):
			var d: Dictionary = d_v as Dictionary
			out.append({
				"unlock_level": int(d.get("unlock_level", 0)),
				"name":         str(d.get("name", d.get("id", ""))),
				"desc":         str(d.get("desc", "")),
				"kind":         str(d.get("slot_type", "normal")),  # normal|ultimate
				"id":           str(d.get("id", "")),
				"is_buff":      false,
			})
	if bf_reg != null:
		for d_v: Variant in bf_reg.call("get_by_owner_class", class_id):
			var d: Dictionary = d_v as Dictionary
			out.append({
				"unlock_level": int(d.get("unlock_level", 0)),
				"name":         str(d.get("name", d.get("id", ""))),
				"desc":         str(d.get("desc", "")),
				"kind":         "buff",
				"id":           str(d.get("id", "")),
				"is_buff":      true,
			})
	return out


func _make_entry_row(e: Dictionary, class_lv: int) -> Control:
	var ul: int = int(e.get("unlock_level", 0))
	var reached: bool = class_lv >= ul
	var id: String = str(e.get("id", ""))
	var equipped: bool = (not e.get("is_buff", false)) and _is_equipped(id)

	var row := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.13, 0.15, 0.20, 0.6) if reached else Color(0.10, 0.10, 0.12, 0.4)
	st.set_corner_radius_all(3)
	st.content_margin_left = 6.0
	st.content_margin_right = 6.0
	st.content_margin_top = 2.0
	st.content_margin_bottom = 2.0
	row.add_theme_stylebox_override("panel", st)

	var lbl := Label.new()
	lbl.add_theme_font_size_override("font_size", 10)
	var slot_tag: String = _SLOT_LABEL.get(str(e.get("kind", "normal")), "ABILITÀ")
	var status_tag: String
	if not reached:
		status_tag = "🔒 Lv %d" % ul
	elif equipped:
		status_tag = "✓ equipaggiata"
	elif e.get("is_buff", false):
		status_tag = "✓ attivo"
	else:
		status_tag = "✓ sbloccata"
	lbl.text = "Lv %2d  [%-8s] %-26s %s" % [ul, slot_tag, str(e.get("name", "")), status_tag]
	if reached:
		lbl.add_theme_color_override("font_color", Color(0.92, 0.94, 0.98) if equipped else Color(0.80, 0.85, 0.80))
	else:
		lbl.add_theme_color_override("font_color", Color(0.55, 0.55, 0.60))
	lbl.tooltip_text = str(e.get("desc", ""))
	row.add_child(lbl)
	return row


func _is_equipped(ability_id: String) -> bool:
	if ability_id.is_empty():
		return false
	if str(GameState.equipped_ultimate) == ability_id:
		return true
	for s: Variant in GameState.equipped_normal:
		if str(s) == ability_id:
			return true
	return false


# ── Branch tree visuale ───────────────────────────────────────────

func _build_graph() -> void:
	if _graph_built:
		return
	var reg: Node = get_node_or_null("/root/ClassRegistry")
	if reg == null:
		return
	_tiers.clear(); _children_map.clear(); _parents_map.clear()
	_names.clear(); _descs.clear()

	for t: int in range(0, 7):
		var ids: Array[String] = []
		for d_v: Variant in reg.call("get_by_tier", t):
			var cid: String = str((d_v as Dictionary).get("id", ""))
			if cid == "":
				continue
			ids.append(cid)
			_names[cid] = str(reg.call("get_display_name", cid))
			_descs[cid] = str(reg.call("get_display_desc", cid))
			var kids: Array[String] = []
			for k_v: Variant in reg.call("get_evolutions", cid):
				kids.append(str(k_v))
			_children_map[cid] = kids
		_tiers[t] = ids

	# Inverti per ottenere i genitori.
	for pid: String in _children_map:
		for kid: String in _children_map[pid]:
			if not _parents_map.has(kid):
				_parents_map[kid] = ([] as Array[String])
			(_parents_map[kid] as Array).append(pid)

	_order_tiers()
	_graph_built = true


# Riduce gli incroci ordinando ogni colonna col baricentro dei vicini
# (Sugiyama semplificato: alcune passate forward/backward alternate).
func _order_tiers() -> void:
	for _iter: int in range(5):
		for t: int in range(1, 7):
			_sort_tier_by(t, true)
		for t: int in range(5, -1, -1):
			_sort_tier_by(t, false)


func _sort_tier_by(t: int, use_parents: bool) -> void:
	var arr: Array = _tiers.get(t, [])
	if arr.size() <= 1:
		return
	var ref_arr: Array = _tiers.get(t - 1 if use_parents else t + 1, [])
	var neigh_map: Dictionary = _parents_map if use_parents else _children_map

	var keyed: Array = []
	for i: int in range(arr.size()):
		var id: String = str(arr[i])
		var ns: Array = neigh_map.get(id, [])
		var sum: float = 0.0
		var cnt: int = 0
		for n_v: Variant in ns:
			var pos: int = ref_arr.find(str(n_v))
			if pos >= 0:
				sum += float(pos)
				cnt += 1
		var bary: float = (sum / cnt) if cnt > 0 else float(i)
		keyed.append({"id": id, "k": bary, "i": i})

	keyed.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if is_equal_approx(a["k"], b["k"]):
			return int(a["i"]) < int(b["i"])
		return float(a["k"]) < float(b["k"]))

	var out: Array[String] = []
	for e_v: Variant in keyed:
		out.append(str((e_v as Dictionary)["id"]))
	_tiers[t] = out


func _refresh_tree() -> void:
	_build_graph()
	var reg: Node = get_node_or_null("/root/ClassRegistry")

	# Pulisci i box (ma conserva _edges).
	for c: Node in _tree_canvas.get_children():
		if c == _edges:
			continue
		c.queue_free()

	# Rilevanza rispetto alla classe corrente.
	var current: String = str(GameState.current_class)
	_current_for_edges = current
	_lineage_edges.clear()
	_avail.clear()
	var lineage_nodes: Dictionary = {}
	if reg != null:
		var chain: Variant = reg.call("get_evolution_chain", current)
		if chain is Array:
			var arr: Array = chain as Array
			for i: int in range(arr.size()):
				lineage_nodes[str(arr[i])] = true
				if i > 0:
					_lineage_edges["%s>%s" % [str(arr[i - 1]), str(arr[i])]] = true
		for e_v: Variant in reg.call("get_evolutions", current):
			_avail[str(e_v)] = true

	# Dimensioni canvas.
	var max_rows: int = 1
	for t: int in range(0, 7):
		max_rows = maxi(max_rows, (_tiers.get(t, []) as Array).size())
	var avail_h: float = float(max_rows) * ROW_H
	var canvas_w: float = PAD + 7.0 * COL_W + PAD
	var canvas_h: float = PAD + HEADER_H + avail_h + PAD
	_tree_canvas.custom_minimum_size = Vector2(canvas_w, canvas_h)
	_edges.size = Vector2(canvas_w, canvas_h)

	# Posiziona i box, colonna per colonna (centrate verticalmente).
	_rects.clear()
	for t: int in range(0, 7):
		var col: Array = _tiers.get(t, [])
		var col_h: float = float(col.size()) * ROW_H
		var x: float = PAD + float(t) * COL_W
		var y0: float = PAD + HEADER_H + (avail_h - col_h) * 0.5

		var th := Label.new()
		th.text = "Tier %d" % t
		th.add_theme_font_size_override("font_size", 9)
		th.add_theme_color_override("font_color", Color(0.55, 0.58, 0.70))
		th.position = Vector2(x, PAD * 0.4)
		th.size = Vector2(BOX_W, HEADER_H)
		th.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_tree_canvas.add_child(th)

		for i: int in range(col.size()):
			var id: String = str(col[i])
			var rect := Rect2(x, y0 + float(i) * ROW_H, BOX_W, BOX_H)
			_rects[id] = rect
			_tree_canvas.add_child(_make_tree_box(id, current, lineage_nodes, rect))

	_edges.queue_redraw()


func _make_tree_box(id: String, current: String, lineage_nodes: Dictionary, rect: Rect2) -> Control:
	var is_current: bool   = id == current
	var is_lineage: bool   = lineage_nodes.has(id) and not is_current
	var is_avail: bool     = _avail.has(id)

	var box := PanelContainer.new()
	box.position = rect.position
	box.size = rect.size
	box.custom_minimum_size = rect.size
	box.mouse_filter = Control.MOUSE_FILTER_STOP
	box.tooltip_text = str(_descs.get(id, ""))

	var st := StyleBoxFlat.new()
	st.set_corner_radius_all(3)
	st.set_border_width_all(1)
	var fg: Color
	if is_current:
		st.bg_color = Color(0.86, 0.73, 0.27, 0.95)
		st.border_color = Color(1, 1, 1)
		st.set_border_width_all(2)
		fg = Color(0.08, 0.07, 0.04)
	elif is_lineage:
		st.bg_color = Color(0.30, 0.26, 0.12, 0.92)
		st.border_color = COL_GOLD
		fg = Color(0.95, 0.90, 0.70)
	elif is_avail:
		st.bg_color = Color(0.13, 0.30, 0.16, 0.92)
		st.border_color = COL_GREEN
		fg = Color(0.85, 0.97, 0.86)
	else:
		st.bg_color = Color(0.12, 0.13, 0.17, 0.85)
		st.border_color = Color(0.30, 0.32, 0.40)
		fg = Color(0.70, 0.73, 0.80)
	box.add_theme_stylebox_override("panel", st)

	var lbl := Label.new()
	lbl.text = ("▶ " if is_current else "") + str(_names.get(id, id))
	lbl.add_theme_font_size_override("font_size", 9)
	lbl.add_theme_color_override("font_color", fg)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.clip_text = true
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(lbl)
	return box


# Disegna le linee a gomito tra genitore e figlio. Le faint sotto, le
# evidenziate (oro/verde) sopra così restano leggibili.
func _on_edges_draw() -> void:
	var special: Array = []
	for pid: String in _children_map:
		if not _rects.has(pid):
			continue
		var pr: Rect2 = _rects[pid]
		var sx: float = pr.position.x + pr.size.x
		var sy: float = pr.position.y + pr.size.y * 0.5
		for kid: String in _children_map[pid]:
			if not _rects.has(kid):
				continue
			var cr: Rect2 = _rects[kid]
			var ex: float = cr.position.x
			var ey: float = cr.position.y + cr.size.y * 0.5
			var mx: float = (sx + ex) * 0.5
			var pts := PackedVector2Array([
				Vector2(sx, sy), Vector2(mx, sy), Vector2(mx, ey), Vector2(ex, ey)])
			var key: String = "%s>%s" % [pid, kid]
			if _lineage_edges.has(key):
				special.append({"p": pts, "c": COL_GOLD, "w": 3.0})
			elif pid == _current_for_edges and _avail.has(kid):
				special.append({"p": pts, "c": COL_GREEN, "w": 3.0})
			else:
				_edges.draw_polyline(pts, COL_FAINT, 1.0, true)
	for s_v: Variant in special:
		var s: Dictionary = s_v as Dictionary
		_edges.draw_polyline(s["p"], s["c"], float(s["w"]), true)
