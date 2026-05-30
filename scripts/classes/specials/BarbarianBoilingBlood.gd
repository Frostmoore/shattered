extends ClassSpecial
# Sangue Bollente: ogni colpo subito aumenta l'ATK del +5% fino a fine combat.

const STACK_BONUS: float = 0.05

var _stacks: int = 0


func on_combat_start() -> void:
	_stacks = 0


func on_after_player_damaged(_ctx) -> void:
	_stacks += 1
	_combat_log("Sangue Bollente: +%d%% ATK (stack %d)." % [
		int(STACK_BONUS * 100.0), _stacks])


func on_before_player_attack(ctx) -> void:
	if _stacks <= 0:
		return
	var mult: float = 1.0 + STACK_BONUS * float(_stacks)
	ctx.set("attack_multiplier", float(ctx.get("attack_multiplier")) * mult)
