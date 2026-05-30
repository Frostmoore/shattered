extends ClassSpecial
# Spore Velenose: AoE 2 tile, DoT 4 turni a tutti i nemici nell'area. 8 MP.

const MP_COST:   int = 8
const RADIUS:    int = 2
const DUR_TURNS: int = 4


func get_usage_config() -> Dictionary:
	return {"limit": 1, "reset": "combat"}


func compute_valid_targets(map: Node, pp: Vector2i, _attrs: Dictionary) -> Array:
	# Centro dell'AoE: qualsiasi tile visibile entro 4 raggio dal player.
	var result: Array = []
	var w: int = int(map.get("map_width"))
	var h: int = int(map.get("map_height"))
	for y: int in range(h):
		for x: int in range(w):
			var tile := Vector2i(x, y)
			if int(map.call("is_tile_visible", tile)) == 0:
				continue
			if abs(tile.x - pp.x) + abs(tile.y - pp.y) > 4:
				continue
			result.append(tile)
	return result


func use_targeted(tile: Vector2i) -> void:
	var gs: Node = _gs()
	if not gs:
		return
	var stats: Dictionary = gs.get("player_stats")
	if int(stats.get("mp", 0)) < MP_COST:
		_notify("MP insufficienti (%d MP richiesti)" % MP_COST)
		return
	stats["mp"] = int(stats["mp"]) - MP_COST
	var eb: Node = _eb()
	if eb:
		eb.player_stats_changed.emit()
	var map: Node = _get_map()
	if not map:
		return
	var int_v: int = int(gs.get("effective_attributes").get("int", 0))
	var dot: int   = maxi(1, int_v / 4)
	var sem: Node = _runtime.get_node_or_null("/root/StatusEffectManager")
	var hit: int = 0
	var tm: Node = _runtime.get_node_or_null("/root/TurnManager")
	if not tm or not sem:
		return
	for e: Variant in tm.get("_enemies"):
		if not is_instance_valid(e) or bool(e.get("is_dead")):
			continue
		var ep: Vector2i = e.get("grid_position") as Vector2i
		if abs(ep.x - tile.x) + abs(ep.y - tile.y) > RADIUS:
			continue
		sem.call("apply", e, {
			"id": "burn", "source": "biomante",
			"duration_turns": DUR_TURNS, "stacking": "refresh",
			"data": {"dmg_per_turn": dot}
		})
		hit += 1
	_combat_log("Spore Velenose: %d nemici, veleno %d/t × %dt." % [hit, dot, DUR_TURNS])
