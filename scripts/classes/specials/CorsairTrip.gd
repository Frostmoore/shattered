extends ClassSpecial
# Sgambetto: scambia posizione con un nemico adiacente (azione libera, niente costo).

func compute_valid_targets(map: Node, _pp: Vector2i, _attrs: Dictionary) -> Array:
	var result: Array = []
	var pp: Vector2i = _player_pos()
	for d: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
		var tile: Vector2i = pp + d
		if _enemy_at_tile(map, tile) != null:
			result.append(tile)
	return result


func use_targeted(tile: Vector2i) -> void:
	var gs: Node = _gs()
	var map: Node = _get_map()
	var player: Node = _get_player()
	if not gs or not map or not player:
		return
	var enemy: Node = _enemy_at_tile(map, tile)
	if not enemy:
		return
	var pp: Vector2i = _player_pos()
	# Swap.
	player.call("move_to", tile)
	enemy.call("move_to", pp)
	(gs as Node).set("player_position", tile)
	var eb: Node = _eb()
	if eb:
		eb.player_moved.emit(tile)
	_combat_log("Sgambetto: scambio con %s." % str(enemy.get("display_name")))
