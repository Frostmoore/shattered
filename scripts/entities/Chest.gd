extends Entity
class_name Chest
## Forziere: chiuso -> aperto (lootato). Due modalita di contenuto:
##  - generic=true  -> loot procedurale come nei dungeon (LootResolver + loot screen);
##  - generic=false -> contenuto FISSO scelto nel City Builder (lista item_id/qty).
## Lo stato lootato persiste via E.1 (get_persistent_state/apply_state + uid): resta
## visibile APERTO al re-entry (non sparisce). Sprite chest_closed / chest_open.

var chest_uid: String = ""
var generic: bool = true            # true = loot procedurale; false = contents fissi
var contents: Array = []            # [{item_id, qty}] usato se non generic
var _looted: bool = false
var _label: Label = null


func setup(params: Dictionary) -> void:
	chest_uid = str(params.get("uid", ""))
	generic   = bool(params.get("generic", true))
	var inv: Variant = params.get("inventory", [])
	if inv is Array:
		contents = (inv as Array).duplicate(true)
	if bool(params.get("open", false)):
		_looted = true              # forziere piazzato gia aperto/vuoto


func _ready() -> void:
	faction     = "neutral"
	is_blocking = true
	_setup_visual("$", Color(0.95, 0.80, 0.10, 1))
	_label = get_node_or_null("Label") as Label
	if _looted:
		_apply_open_visual()


func is_looted() -> bool:
	return _looted


func interact(_player: Node) -> void:
	if _looted:
		EventBus.notification_shown.emit(Notification.warning(LocaleManager.t("UI_CHEST_EMPTY_LOOTED")))
		return
	_looted = true
	if generic:
		var drops: Array = _roll_loot()
		if drops.is_empty():
			EventBus.notification_shown.emit(Notification.warning(LocaleManager.t("UI_CHEST_EMPTY_NO_LOOT")))
		else:
			EventBus.loot_screen_open.emit(drops, "Forziere")
	else:
		_give_fixed_contents()
	_apply_open_visual()
	# [E.1] persiste lo stato lootato (immediato + a fine mappa).
	var map: BaseMap = get_parent() as BaseMap
	if map != null and chest_uid != "":
		map.mark_entity_state(chest_uid, "looted", true)
	EventBus.map_changed.emit(GameState.current_map_id)


# Inventario FISSO: aggiunge le voci scelte direttamente al player.
func _give_fixed_contents() -> void:
	var any_given: bool = false
	for entry_v: Variant in contents:
		if not entry_v is Dictionary:
			continue
		var entry: Dictionary = entry_v as Dictionary
		var iid: String = str(entry.get("item_id", ""))
		var qty: int = maxi(1, int(entry.get("qty", 1)))
		if iid == "":
			continue
		Inventory.add_item(iid, qty)
		any_given = true
	if not any_given:
		EventBus.notification_shown.emit(Notification.warning(LocaleManager.t("UI_CHEST_EMPTY_NO_LOOT")))


# [E.1] ripristino al load: forziere gia lootato resta aperto.
func apply_state(st: Dictionary) -> void:
	if bool(st.get("looted", false)):
		_looted = true
		_apply_open_visual()


# [E.1] stato persistito.
func get_persistent_state() -> Dictionary:
	return {"looted": true} if _looted else {}


func _apply_open_visual() -> void:
	if _label == null:
		_label = get_node_or_null("Label") as Label
	if _label == null:
		return
	_label.text = "_"
	if _label.label_settings != null:
		_label.label_settings.font_color = Color(0.45, 0.40, 0.20, 1)


func _roll_loot() -> Array:
	var map: BaseMap = get_parent() as BaseMap
	var floor_num: int = 1
	if map != null:
		var parts: Array = str(map.get("map_id")).split("_")
		for part: String in parts:
			if part.is_valid_int():
				floor_num = int(part)
				break
	var ctx: Dictionary = {
		"source_type":   "chest",
		"source_id":     "chest",
		"chest_variant": "comune",
		"player_class":  str(GameState.current_class),
		"player_level":  GameState.level,
		"floor":         floor_num,
	}
	return LootResolver.resolve(ctx)
