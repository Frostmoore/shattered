extends ClassSpecial
# Sisma: AoE raggio 1 attorno al player — stun 2t + INT/2 danno. 1/combat.

const RADIUS:   int = 1
const STUN_DUR: int = 2


func get_usage_config() -> Dictionary:
	return {"limit": 1, "reset": "combat"}


func use_active() -> void:
	var gs: Node = _gs()
	if not gs:
		return
	var int_v: int = int(gs.get("effective_attributes").get("int", 0))
	var dmg: int   = maxi(1, int_v / 2)
	var pp: Vector2i = _player_pos()
	var tm: Node = _runtime.get_node_or_null("/root/TurnManager")
	var sem: Node = _runtime.get_node_or_null("/root/StatusEffectManager")
	if not tm or not sem:
		return
	var player: Node = _get_player()
	var hit: int = 0
	for e: Variant in tm.get("_enemies"):
		if not is_instance_valid(e) or bool(e.get("is_dead")):
			continue
		var ep: Vector2i = e.get("grid_position") as Vector2i
		if _manhattan(pp, ep) > RADIUS:
			continue
		_deal_damage(player, e as Node, dmg, false, "physical")
		sem.call("apply", e, {
			"id": "stun", "source": "colosso",
			"duration_turns": STUN_DUR, "stacking": "refresh",
			"data": {}
		})
		hit += 1
	_combat_log("Sisma: %d nemici colpiti per %d e storditi." % [hit, dmg])
