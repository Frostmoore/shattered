extends ClassSpecial
# Carica Implacabile: dash fino a 5 tile, danno cumulativo per ogni tile
# percorso (ATK × N tile attraversati). 1/combat.

const MAX_DISTANCE: int = 5


func get_usage_config() -> Dictionary:
	return {"limit": 1, "reset": "combat"}


func use_active_directional(dir: Vector2i) -> void:
	if dir == Vector2i.ZERO:
		return
	var gs: Node = _gs()
	var map: Node = _get_map()
	var player: Node = _get_player()
	if not gs or not map or not player:
		return
	var pp: Vector2i = _player_pos()
	var landing: Vector2i = pp
	var target_enemy: Node = null
	var tiles_crossed: int = 0
	for i: int in range(1, MAX_DISTANCE + 1):
		var step: Vector2i = pp + dir * i
		var enemy: Node = _enemy_at_tile(map, step)
		if enemy:
			target_enemy = enemy
			tiles_crossed = i - 1
			break
		if not bool(map.call("is_walkable", step)):
			break
		if map.call("get_entity_at", step) != null:
			break
		landing = step
		tiles_crossed = i
	if landing == pp and target_enemy == null:
		_notify("Carica Implacabile bloccata.")
		return
	if landing != pp:
		player.call("move_to", landing)
		(gs as Node).set("player_position", landing)
		var eb: Node = _eb()
		if eb:
			eb.player_moved.emit(landing)
	if target_enemy:
		var atk: int = int(gs.get("player_stats").get("attack", 0))
		var mult: int = maxi(1, tiles_crossed)
		var dmg: int = atk * mult
		_deal_damage(player, target_enemy, dmg, false, "physical")
		_combat_log("Carica Implacabile: %d tile → %d danni!" % [tiles_crossed, dmg])
	else:
		_combat_log("Carica Implacabile: avanza di %d tile." % tiles_crossed)
