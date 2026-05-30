extends ClassSpecial
# Iattura: effetto random grave sul target. 1/combat.
# Pool: stun 3t, burn pesante (5/t × 4t), max_hp -25%, curse pesante,
# atk -50% × 3t, kill se HP < 10%.

const EFFECTS := ["heavy_stun", "heavy_burn", "max_hp_cut", "heavy_curse",
				  "atk_cripple", "execute_low"]


func get_usage_config() -> Dictionary:
	return {"limit": 1, "reset": "combat"}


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
	var sem: Node = _runtime.get_node_or_null("/root/StatusEffectManager")
	if not sem:
		return
	var pick: String = EFFECTS[randi() % EFFECTS.size()]
	match pick:
		"heavy_stun":
			sem.call("apply", enemy, {
				"id": "stun", "source": "paradosso",
				"duration_turns": 3, "stacking": "refresh", "data": {}
			})
			_combat_log("Iattura: %s stordito per 3 turni." % str(enemy.get("display_name")))
		"heavy_burn":
			sem.call("apply", enemy, {
				"id": "burn", "source": "paradosso",
				"duration_turns": 4, "stacking": "refresh",
				"data": {"dmg_per_turn": 5}
			})
			_combat_log("Iattura: %s brucia 5/t × 4t." % str(enemy.get("display_name")))
		"max_hp_cut":
			var loss: int = maxi(1, int(enemy.get("max_hp")) / 4)
			enemy.set("max_hp", maxi(1, int(enemy.get("max_hp")) - loss))
			enemy.set("hp", mini(int(enemy.get("hp")), int(enemy.get("max_hp"))))
			_combat_log("Iattura: %s ha perso %d max HP!" % [
				str(enemy.get("display_name")), loss])
		"heavy_curse":
			sem.call("apply", enemy, {
				"id": "curse", "source": "paradosso",
				"duration_turns": 5, "stacking": "refresh",
				"data": {"atk_mult": 0.5}
			})
			_combat_log("Iattura: %s maledetto, ATK -50%% × 5t." % str(enemy.get("display_name")))
		"atk_cripple":
			sem.call("apply", enemy, {
				"id": "atk_down", "source": "paradosso",
				"duration_turns": 3, "stacking": "refresh",
				"data": {"atk_mult": 0.5}
			})
			_combat_log("Iattura: %s ATK -50%% × 3t." % str(enemy.get("display_name")))
		"execute_low":
			if int(enemy.get("hp")) < int(enemy.get("max_hp")) / 10:
				enemy.call("take_damage", int(enemy.get("hp")))
				_combat_log("Iattura: %s annientato!" % str(enemy.get("display_name")))
			else:
				_combat_log("Iattura: l'esecuzione fallisce (HP > 10%%).")
