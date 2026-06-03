extends Entity
class_name Breakable
## [dungeon-redesign E.2] Prop rompibile (barile/cassa). Si rompe col **bump**
## (Player._try_move ci sbatte contro). Rompendolo:
##  • `is_blocking=false` (poi ci cammini sopra),
##  • `is_dead=true` (nascosto al redraw + `save_location_state` lo segna dead),
##  • `mark_entity_state(uid,"destroyed",true)` → persiste SUBITO nel registry
##    (sopravvive a re-entry/save a metà mappa; un altro personaggio nello stesso
##    mondo lo trova già rotto).  → E.1.
## Loot: hook opzionale (per ora flavor; aggancio futuro al loot budget).

var prop_kind: String = "barrel"   # barrel | crate
var entity_uid: String = ""
var _broken: bool = false


func setup(params: Dictionary) -> void:
	if params.has("prop_kind"):
		prop_kind = str(params["prop_kind"])
	entity_uid = str(params.get("uid", ""))


func _ready() -> void:
	faction     = "neutral"
	is_blocking = true
	var v: Array = _visual_for(prop_kind)
	_setup_visual(str(v[0]), v[1] as Color)


## Rompe il prop (chiamato dal bump del player). Idempotente.
func break_prop(_breaker: Node) -> void:
	if _broken:
		return
	_broken = true
	is_blocking = false
	is_dead     = true
	var map: BaseMap = get_parent() as BaseMap
	if map != null and entity_uid != "":
		map.mark_entity_state(entity_uid, "destroyed", true)
	EventBus.notification_shown.emit(Notification.warning(_break_msg()))
	EventBus.map_changed.emit(GameState.current_map_id)


func _visual_for(kind: String) -> Array:
	match kind:
		"crate":
			return ["▥", Color(0.60, 0.46, 0.26)]   # cassa di legno
		_:
			return ["θ", Color(0.56, 0.40, 0.22)]    # barile


func _break_msg() -> String:
	return "Frantumi la cassa." if prop_kind == "crate" else "Sfondi il barile."
