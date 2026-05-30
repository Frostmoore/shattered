extends ClassSpecial
# Primo Colpo: rivela le posizioni di tutti i nemici del piano. 1/piano.

func get_usage_config() -> Dictionary:
	return {"limit": 1, "reset": "floor"}


func use_active() -> void:
	var map: Node = _get_map()
	if not map:
		return
	if map.has_method("reveal_all"):
		map.call("reveal_all")
	_notify("Primo Colpo: posizioni nemiche rivelate.")
	_combat_log("Il Predatore fiuta tutte le prede.")
