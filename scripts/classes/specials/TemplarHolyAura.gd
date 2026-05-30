extends ClassSpecial
# Templare (passive_and_active, lo stesso script copre entrambi i ruoli):
#  - Passiva (Aura Sacra): nemici entro 2 tile subiscono -15% ATK (status applicato per refresh ogni turno).
#  - Attiva Q (Luce Sacra): AoE WIL×1.5 su tutti i nemici in vista. 20 MP, cooldown 5 turni.

const AURA_RANGE:    int   = 2
const AURA_ATK_MULT: float = 0.85   # -15%
const AOE_MP_COST:   int   = 20
const AOE_MULT:    float   = 1.5


func get_usage_config() -> Dictionary:
	return {"cooldown_turns": 5}


# ── Passiva: aura ─────────────────────────────────────────────────────────────

func on_turn_end() -> void:
	var sem: Node = _runtime.get_node_or_null("/root/StatusEffectManager")
	var tm: Node  = _runtime.get_node_or_null("/root/TurnManager")
	if not sem or not tm:
		return
	var pp: Vector2i = _player_pos()
	for e: Variant in tm.get("_enemies"):
		if not is_instance_valid(e) or bool(e.get("is_dead")):
			continue
		var ep: Vector2i = e.get("grid_position") as Vector2i
		if _manhattan(pp, ep) > AURA_RANGE:
			continue
		sem.call("apply", e, {
			"id": "atk_down", "source": "templare",
			"duration_turns": 2, "stacking": "refresh",
			"data": {"atk_mult": AURA_ATK_MULT}
		})


# ── Attiva: AoE luce ──────────────────────────────────────────────────────────

func use_active() -> void:
	var gs: Node = _gs()
	if not gs:
		return
	var stats: Dictionary = gs.get("player_stats")
	if int(stats.get("mp", 0)) < AOE_MP_COST:
		_notify("MP insufficienti (%d MP richiesti)" % AOE_MP_COST)
		return
	var map: Node = _get_map()
	var tm: Node  = _runtime.get_node_or_null("/root/TurnManager")
	if not map or not tm:
		return
	var wil: int = int(gs.get("effective_attributes").get("wil", 0))
	var dmg: int = maxi(1, int(float(wil) * AOE_MULT))
	stats["mp"] = int(stats["mp"]) - AOE_MP_COST
	var eb: Node = _eb()
	if eb:
		eb.player_stats_changed.emit()
	var player: Node = _get_player()
	var hit: int = 0
	for e: Variant in tm.get("_enemies"):
		if not is_instance_valid(e) or bool(e.get("is_dead")):
			continue
		if int(map.call("is_tile_visible", e.get("grid_position"))) == 0:
			continue
		_deal_damage(player, e, dmg, true, "magic")
		hit += 1
	_combat_log("Luce Sacra: %d nemici colpiti per %d." % [hit, dmg])
