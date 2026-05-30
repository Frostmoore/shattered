extends ClassSpecial
# Esplorazione Profonda: rivela tutti i mob e i forzieri del piano corrente.
# 1/piano.

func get_usage_config() -> Dictionary:
	return {"limit": 1, "reset": "floor"}


func use_active() -> void:
	var map: Node = _get_map()
	if not map:
		return
	if map.has_method("reveal_all"):
		map.call("reveal_all")
	_notify("Esplorazione Profonda: piano rivelato.")
	_combat_log("L'Esploratore scruta in profondità.")
