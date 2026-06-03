extends Entity
class_name LoreProp
## [dungeon-redesign D.3] Prop testuale READ-ONLY di dungeon: altare / iscrizione /
## tomba. Bloccante (ci si interagisce da adiacente, come una cassa). `interact()`
## mostra il flavor-text bakato alla generazione. NESSUNO stato mutabile da
## persistere (lo stato interattivo arriva nella Macro-fase E).

var prop_kind: String = "inscription"   # altar | inscription | tomb
var lore_text: String = ""


func setup(params: Dictionary) -> void:
	if params.has("prop_kind"):
		prop_kind = str(params["prop_kind"])
	lore_text = str(params.get("text", ""))


func _ready() -> void:
	faction     = "neutral"
	is_blocking = true
	var vis: Array = _visual_for(prop_kind)
	_setup_visual(str(vis[0]), vis[1] as Color)


func interact(_player: Node) -> void:
	if lore_text.is_empty():
		return
	var n := Notification.new()
	n.text     = lore_text
	n.color    = _visual_for(prop_kind)[1] as Color
	n.duration = 7.0
	EventBus.notification_shown.emit(n)


## glyph/colore per tipo di prop.
func _visual_for(kind: String) -> Array:
	match kind:
		"altar":
			return ["‡", Color(0.88, 0.82, 0.55)]   # altare (oro pallido)
		"tomb":
			return ["†", Color(0.78, 0.78, 0.74)]    # tomba/lapide
		_:
			return ["≡", Color(0.70, 0.74, 0.82)]    # iscrizione (pietra)
