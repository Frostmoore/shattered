extends HBoxContainer

# AbilitySlotBar: la barra a 6 slot del piano v5.
#   [1][2][3] ability normali (slot_type="normal")
#   [4]       oggetto curativo (consumable_role="healing")
#   [5]       oggetto offensivo (consumable_role="offensive")
#   [Q]       ultimate (slot_type="ultimate")
#
# Hotkey: quick_slot_1..5 gestite qui; class_ability (Q) gestita in
# Player.gd per integrarsi col turn system. Sostituisce completamente il
# QuickSlotBar legacy (rimosso da HUDV2 in M1e+).
#
# Nota: niente `class_name` per evitare problemi di risoluzione autoload
# durante il parsing globale (Godot 4.4). HUDV2 lo istanzia via preload.

const NORMAL_COUNT: int = 3
const _FONT_MED:    String = "res://assets/fonts/Roboto-Medium.ttf"

var _normal_btns:   Array[Button] = []
var _healing_btn:   Button        = null
var _offensive_btn: Button        = null
var _ultimate_btn:  Button        = null

# Cache autoload references (resolved at _ready).
var _loadout:  Node = null
var _runtime:  Node = null
var _registry: Node = null
var _itemdb:   Node = null
var _inventory: Node = null


func _ready() -> void:
	_loadout   = get_node_or_null("/root/LoadoutService")
	_runtime   = get_node_or_null("/root/AbilityRuntime")
	_registry  = get_node_or_null("/root/AbilityRegistry")
	_itemdb    = get_node_or_null("/root/ItemDB")
	_inventory = get_node_or_null("/root/Inventory")

	add_theme_constant_override("separation", 2)
	_build_ui()
	_wire_eventbus()
	refresh()


# ── Construction ──────────────────────────────────────────────────

func _build_ui() -> void:
	var font: Font = load(_FONT_MED)
	for i: int in NORMAL_COUNT:
		var btn: Button = _make_button(font, false)
		var idx: int = i
		btn.pressed.connect(func(): _on_normal_pressed(idx))
		_normal_btns.append(btn)
		add_child(btn)

	_healing_btn = _make_button(font, true)
	_healing_btn.pressed.connect(func(): _on_item_pressed("healing"))
	add_child(_healing_btn)

	_offensive_btn = _make_button(font, true)
	_offensive_btn.pressed.connect(func(): _on_item_pressed("offensive"))
	add_child(_offensive_btn)

	_ultimate_btn = _make_button(font, false)
	_ultimate_btn.pressed.connect(_on_ultimate_pressed)
	add_child(_ultimate_btn)


func _make_button(font: Font, is_item: bool) -> Button:
	var btn := Button.new()
	btn.focus_mode = Control.FOCUS_NONE
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.custom_minimum_size = Vector2(0, 16)
	btn.add_theme_font_override("font", font)
	btn.add_theme_font_size_override("font_size", 11)

	# Item slot (4/5) hanno bordo verdastro/rossastro per distinguersi.
	var border: Color = Color(0.40, 0.55, 0.80, 0.5)
	if is_item:
		border = Color(0.45, 0.70, 0.45, 0.5)

	var normal_style := StyleBoxFlat.new()
	normal_style.bg_color = Color(0.10, 0.12, 0.18)
	normal_style.border_color = border
	normal_style.set_border_width_all(1)
	btn.add_theme_stylebox_override("normal", normal_style)

	var hover_style := StyleBoxFlat.new()
	hover_style.bg_color = Color(0.14, 0.17, 0.22)
	hover_style.border_color = Color(border.r + 0.2, border.g + 0.2, border.b + 0.2, 0.9)
	hover_style.set_border_width_all(1)
	btn.add_theme_stylebox_override("hover", hover_style)
	btn.add_theme_stylebox_override("focus", hover_style)
	return btn


# ── EventBus wiring ───────────────────────────────────────────────

func _wire_eventbus() -> void:
	EventBus.loadout_changed.connect(func(_k: String, _i: int): refresh())
	EventBus.ability_unlocked.connect(func(_a: String, _b: String, _c: int): refresh())
	EventBus.ability_replaced.connect(func(_a: String, _b: String): refresh())
	EventBus.player_stats_changed.connect(refresh)
	EventBus.inventory_changed.connect(refresh)


# ── Refresh ───────────────────────────────────────────────────────

func refresh() -> void:
	if _loadout == null:
		return
	for i: int in NORMAL_COUNT:
		var id: String = str(_loadout.call("get_normal_slot", i))
		_normal_btns[i].text = _label_for_ability(id, str(i + 1))
	_ultimate_btn.text = _label_for_ability(str(_loadout.call("get_ultimate")), "Q")
	_healing_btn.text   = _label_for_item("healing", "4")
	_offensive_btn.text = _label_for_item("offensive", "5")


func _label_for_ability(ability_id: String, key_label: String) -> String:
	if ability_id.is_empty():
		return "[%s:——]" % key_label
	var ab_name: String = ability_id
	var cost_str: String = ""
	if _registry != null:
		var data: Dictionary = _registry.call("get_ability", ability_id) as Dictionary
		ab_name = str(data.get("name", ability_id))
		cost_str = _format_cost(data.get("cost", {}) as Dictionary)
	var cd: int = 0
	if _runtime != null:
		cd = int(_runtime.call("get_cooldown_remaining", ability_id))
	if cd > 0:
		return "[%s:%s cd:%d]" % [key_label, ab_name, cd]
	if cd == -1:
		return "[%s:%s ✗]" % [key_label, ab_name]
	if cost_str.is_empty():
		return "[%s:%s]" % [key_label, ab_name]
	return "[%s:%s %s]" % [key_label, ab_name, cost_str]


# [M9] Formatta il costo dell'ability per la slot bar (es. "4ST", "6MP",
# "3HP"). Concatena se più risorse.
func _format_cost(cost: Dictionary) -> String:
	var parts: Array[String] = []
	for k: String in ["stamina", "mp", "hp", "charges"]:
		var v: int = int(cost.get(k, 0))
		if v <= 0:
			continue
		var suffix: String = {"stamina": "ST", "mp": "MP", "hp": "HP", "charges": "C"}[k]
		parts.append("%d%s" % [v, suffix])
	return " ".join(parts)


func _label_for_item(role: String, key_label: String) -> String:
	if _loadout == null:
		return "[%s:——]" % key_label
	var item_id: String = str(_loadout.call("resolve_item_slot", role))
	if item_id.is_empty():
		return "[%s:——]" % key_label
	var item_name: String = item_id
	if _itemdb != null:
		item_name = str(_itemdb.call("get_display_name", item_id))
	var qty: int = 0
	if _inventory != null:
		qty = int(_inventory.call("get_quantity", item_id))
	return "[%s:%s×%d]" % [key_label, item_name, qty]


# ── Press handlers ────────────────────────────────────────────────

func _on_normal_pressed(slot_idx: int) -> void:
	if _loadout == null:
		return
	var id: String = str(_loadout.call("get_normal_slot", slot_idx))
	if id.is_empty():
		return
	_attempt_cast(id)


func _on_ultimate_pressed() -> void:
	if _loadout == null:
		return
	var id: String = str(_loadout.call("get_ultimate"))
	if id.is_empty():
		return
	_attempt_cast(id)


func _attempt_cast(id: String) -> void:
	# Dispatch centralizzato in Player._try_cast_equipped_ability (cost
	# check, target type, targeting overlay).
	var player: Node = _get_player()
	if player == null:
		EventBus.notification_shown.emit(
			Notification.warning("Player non disponibile."))
		return
	player.call("_try_cast_equipped_ability", id)
	refresh()


func _on_item_pressed(role: String) -> void:
	if _loadout == null or _inventory == null:
		return
	var item_id: String = str(_loadout.call("resolve_item_slot", role))
	if item_id.is_empty():
		var msg: String = "Nessun oggetto curativo" if role == "healing" \
			else "Nessun oggetto offensivo"
		EventBus.notification_shown.emit(Notification.warning(msg))
		return
	# [throwables] Lo slot offensivo lancia il consumabile (targeting). Lo
	# slot curativo lo usa subito.
	if role == "offensive":
		var player: Node = _get_player()
		if player != null:
			player.call("_try_throw_item", item_id)
		refresh()
		return
	_inventory.call("use_item", item_id)
	refresh()


func _get_player() -> Node:
	var wm: Node = get_node_or_null("/root/WorldManager")
	if wm == null:
		return null
	var map: Node = wm.call("get_current_map")
	if map == null:
		return null
	return map.call("get_player") as Node


# ── Hotkey routing ────────────────────────────────────────────────

func _unhandled_input(event: InputEvent) -> void:
	if _loadout == null:
		return
	# Slot 1/2/3 → ability normali.
	for i: int in NORMAL_COUNT:
		if event.is_action_pressed("quick_slot_%d" % (i + 1)):
			var id: String = str(_loadout.call("get_normal_slot", i))
			if id.is_empty():
				return
			_on_normal_pressed(i)
			get_viewport().set_input_as_handled()
			return
	# Slot 4 → oggetto curativo, slot 5 → oggetto offensivo.
	if event.is_action_pressed("quick_slot_4"):
		_on_item_pressed("healing")
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("quick_slot_5"):
		_on_item_pressed("offensive")
		get_viewport().set_input_as_handled()
		return
	# Q: gestita in Player.gd per il turn system.
