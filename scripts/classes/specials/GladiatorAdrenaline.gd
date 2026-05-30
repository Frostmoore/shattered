extends ClassSpecial
# Adrenalina: +1 ATK per kill (max +10). Decay 1 stack ogni 3 turni senza kill.

const MAX_STACKS:        int = 10
const DECAY_INTERVAL:    int = 3

var _stacks:       int = 0
var _idle_counter: int = 0


func on_enemy_killed(_ctx) -> void:
	if _stacks < MAX_STACKS:
		_stacks += 1
	_idle_counter = 0
	_combat_log("Adrenalina: +%d ATK (stack %d)." % [_stacks, _stacks])


func on_before_player_attack(ctx) -> void:
	if _stacks <= 0:
		return
	ctx.set("flat_bonus", int(ctx.get("flat_bonus")) + _stacks)


func on_turn_end() -> void:
	if _stacks <= 0:
		return
	_idle_counter += 1
	if _idle_counter >= DECAY_INTERVAL:
		_idle_counter = 0
		_stacks -= 1
		_combat_log("Adrenalina: stack a %d." % _stacks)


func on_floor_changed() -> void:
	_stacks       = 0
	_idle_counter = 0
