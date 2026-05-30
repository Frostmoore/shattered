extends ClassSpecial
# Decreto: un nemico in vista muore istantaneamente. 1/piano.

func get_usage_config() -> Dictionary:
	return {"limit": 1, "reset": "floor"}


func compute_valid_targets(map: Node, _pp: Vector2i, _attrs: Dictionary) -> Array:
	var result: Array = []
	var w: int = int(map.get("map_width"))
	var h: int = int(map.get("map_height"))
	for y: int in range(h):
		for x: int in range(w):
			var tile := Vector2i(x, y)
			if int(map.call("is_tile_visible", tile)) == 0:
				continue
			if _enemy_at_tile(map, tile) != null:
				result.append(tile)
	return result


func use_targeted(tile: Vector2i) -> void:
	var map: Node = _get_map()
	if not map:
		return
	var enemy: Node = _enemy_at_tile(map, tile)
	if not enemy:
		return
	var ename: String = str(enemy.get("display_name"))
	enemy.call("take_damage", int(enemy.get("hp")))
	_notify("Decreto: %s annientato." % ename)
	_combat_log("La Divinità decreta la fine di %s." % ename)
