extends Entity
class_name LocalProp
## [local map] Prop interattivo (City Builder cat 8): pozzo / pianta / porto /
## oggetto-a-terra. Kind che BaseMap._spawn_entity prima ignorava: ora entita vere
## -> collisione (is_blocking) + interazione (interact). Sprite entity_<kind>.png
## dal set local/ (vedi MapRenderer._entity_sprite_name).

var prop_kind: String = "well"      # well | plant | port | item
var _params: Dictionary = {}
var _consumed: bool = false         # item raccolto: non rispawna


func setup(params: Dictionary) -> void:
	_params = params.duplicate(true)


func _ready() -> void:
	faction = "neutral"
	match prop_kind:
		"plant":
			is_blocking = bool(_params.get("blocks_movement", true))
		_:
			is_blocking = true   # pozzo / porto / item: solido (interazione da adiacente)
	var vis: Array = _visual_for(prop_kind)
	_setup_visual(str(vis[0]), vis[1] as Color)


func interact(_player: Node) -> void:
	match prop_kind:
		"item":
			_pickup()
		"port":
			_flavor(str(_params.get("name", "Porto")), "Un molo sporge verso il mare; le barche sono ormeggiate.")
		"well":
			_flavor(str(_params.get("label", "Pozzo")), "Acqua troppo in basso per raggiungerla.")
		_:
			pass   # plant: nessuna interazione


# Mette item_id x qty in inventario; persiste come morto (no respawn).
func _pickup() -> void:
	if _consumed:
		return
	var iid: String = str(_params.get("item_id", ""))
	var qty: int = maxi(1, int(_params.get("qty", 1)))
	if iid == "":
		EventBus.notification_shown.emit(Notification.warning("Niente da raccogliere qui."))
		return
	Inventory.add_item(iid, qty)        # notifica la raccolta
	_consumed = true
	is_dead = true                      # save_location_state -> dead_entity_uids
	EventBus.map_changed.emit(GameState.current_map_id)
	queue_free()


func _flavor(title: String, body: String) -> void:
	var n := Notification.new()
	n.text = (title + " - " + body) if title != "" else body
	n.color = _visual_for(prop_kind)[1] as Color
	n.duration = 5.0
	EventBus.notification_shown.emit(n)


# glyph/colore di fallback (quando manca la sprite), come City Builder ENT_DEFS.
func _visual_for(kind: String) -> Array:
	match kind:
		"plant": return ["T", Color(0.25, 0.65, 0.20)]
		"port":  return ["P", Color(0.30, 0.70, 1.00)]
		"item":  return ["?", Color(0.85, 0.75, 0.30)]
		_:       return ["o", Color(0.40, 0.65, 0.85)]
