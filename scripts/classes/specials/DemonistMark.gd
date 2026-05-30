extends ClassSpecial
# Marchio Demoniaco: ogni terzo colpo del player infligge +50% danno.

const TRIGGER_EVERY: int   = 3
const DMG_BONUS:     float = 1.50

var _hit_count: int = 0


func on_before_player_attack(ctx) -> void:
	_hit_count += 1
	if _hit_count >= TRIGGER_EVERY:
		_hit_count = 0
		ctx.set("attack_multiplier", float(ctx.get("attack_multiplier")) * DMG_BONUS)
		_combat_log("Marchio Demoniaco: terzo colpo +50%%!")


func on_combat_start() -> void:
	_hit_count = 0
