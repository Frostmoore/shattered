extends Entity
class_name VaultKey
## [dungeon-redesign E.4] Chiave del vault posata su un floor PRECEDENTE a quello del
## vault (cross-floor, anti-softlock). Bloccante (la raccogli da adiacente con
## interact, come una cassa). Raccolta → aggiunge `key_id` all'inventario e si segna
## `destroyed` (persistito E.1: non riappare; un altro personaggio nello stesso mondo
## la trova già presa se l'hai presa tu… anzi NO: l'inventario è per-personaggio, ma
## la chiave-entità è world-state → una volta raccolta sparisce per tutti).

var key_id: String = "chiave_vault"
var entity_uid: String = ""


func setup(params: Dictionary) -> void:
	key_id     = str(params.get("key_id", "chiave_vault"))
	entity_uid = str(params.get("uid", ""))


func _ready() -> void:
	faction     = "neutral"
	is_blocking = true
	_setup_visual("⚷", Color(0.95, 0.85, 0.35))


func interact(_player: Node) -> void:
	Inventory.add_item(key_id, 1)
	is_dead = true
	var map: BaseMap = get_parent() as BaseMap
	if map != null and entity_uid != "":
		map.mark_entity_state(entity_uid, "destroyed", true)
	EventBus.notification_shown.emit(Notification.warning("Raccogli una chiave."))
	EventBus.map_changed.emit(GameState.current_map_id)
