extends Entity
class_name SecretDoor
## [dungeon-redesign E.3] Porta SEGRETA: appare come un finto muro (bloccante)
## finché non viene SCOPERTA passivamente (il player le passa vicino — vedi
## BaseMap._reveal_secret_doors_near). Scoperta → diventa un passaggio percorribile.
## Lo stato "discovered" è persistito tramite il meccanismo generico E.1:
## `get_persistent_state()` (letto da save_location_state) + `apply_state()` (al load)
## + `mark_entity_state(uid,"discovered",true)` (immediato, per save a metà mappa).

var door_uid: String = ""
var discovered: bool = false
var _label: Label = null


func setup(params: Dictionary) -> void:
	door_uid = str(params.get("uid", ""))


func _ready() -> void:
	faction = "neutral"
	_setup_visual("#", Color(0.50, 0.46, 0.54))   # finto muro
	_label = get_node_or_null("Label") as Label
	_apply_visual()


func _apply_visual() -> void:
	is_blocking = not discovered
	if _label == null:
		return
	if discovered:
		_label.text = "·"
		if _label.label_settings != null:
			_label.label_settings.font_color = Color(0.34, 0.28, 0.36)
	else:
		_label.text = "#"
		if _label.label_settings != null:
			_label.label_settings.font_color = Color(0.50, 0.46, 0.54)


## [E.1] applicato al load se lo stato salvato dice discovered.
func apply_state(st: Dictionary) -> void:
	if bool(st.get("discovered", false)):
		discovered = true
		_apply_visual()


## [E.1] letto da save_location_state per persistere lo stato.
func get_persistent_state() -> Dictionary:
	return {"discovered": true} if discovered else {}


## Scoperta passiva (chiamata da BaseMap per prossimità). Idempotente.
func reveal() -> void:
	if discovered:
		return
	discovered = true
	_apply_visual()
	var map: BaseMap = get_parent() as BaseMap
	if map != null and door_uid != "":
		map.mark_entity_state(door_uid, "discovered", true)
	var n := Notification.new()
	n.text     = "Scopri un passaggio segreto!"
	n.color    = Color(0.85, 0.78, 0.45)
	n.duration = 4.0
	EventBus.notification_shown.emit(n)
	EventBus.map_changed.emit(GameState.current_map_id)
