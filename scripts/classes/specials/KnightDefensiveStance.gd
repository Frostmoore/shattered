extends ClassSpecial
# Postura Difensiva: per 3 turni DEF +50%, ATK -25%. 6 ST, 1/combat.

const DURATION:   int   = 3
const ST_COST:    int   = 6
const DEF_BONUS:  float = 0.50
const ATK_PENALTY: float = 0.75

var _turns_left: int = 0


func get_usage_config() -> Dictionary:
	return {"limit": 1, "reset": "combat"}


func use_active() -> void:
	var gs: Node = _gs()
	if not gs:
		return
	var stats: Dictionary = gs.get("player_stats")
	if int(stats.get("stamina", 0)) < ST_COST:
		_notify("Stamina insufficiente (%d ST richiesti)" % ST_COST)
		return
	stats["stamina"] = int(stats["stamina"]) - ST_COST
	var eb: Node = _eb()
	if eb:
		eb.player_stats_changed.emit()
	_turns_left = DURATION
	_notify("Postura Difensiva: DEF +50%%, ATK -25%% per %d turni." % DURATION)
	_combat_log("Il Cavaliere assume Postura Difensiva.")


func on_before_player_attack(ctx) -> void:
	if _turns_left <= 0:
		return
	ctx.set("attack_multiplier", float(ctx.get("attack_multiplier")) * ATK_PENALTY)


func on_before_player_damaged(ctx) -> void:
	if _turns_left <= 0:
		return
	var gs: Node = _gs()
	if not gs:
		return
	var base_def: int = int(gs.get("player_stats").get("defense", 0))
	ctx.set("defense_bonus",
		int(ctx.get("defense_bonus")) + int(float(base_def) * DEF_BONUS))


func on_turn_end() -> void:
	if _turns_left <= 0:
		return
	_turns_left -= 1
	if _turns_left == 0:
		_combat_log("Postura Difensiva finita.")


func on_combat_start() -> void:
	_turns_left = 0
