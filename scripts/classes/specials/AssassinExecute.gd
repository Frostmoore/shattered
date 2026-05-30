extends ClassSpecial
# Esecuzione/Ombra (passive DMG+MOB):
#   - nemici con HP < 20% del max: kill istantaneo all'attacco
#   - dopo ogni kill: invisibilità 1 turno (detection range = 0)

const EXECUTE_THRESHOLD: float = 0.20
const INVIS_TURNS:       int   = 1

var _invis_left: int = 0


func on_before_player_attack(ctx) -> void:
	var defender: Node = ctx.get("defender") as Node
	if not is_instance_valid(defender):
		return
	var max_hp: int = int(defender.get("max_hp"))
	var hp:     int = int(defender.get("hp"))
	if max_hp <= 0:
		return
	if float(hp) / float(max_hp) < EXECUTE_THRESHOLD:
		ctx.set("instant_kill", true)
		_combat_log("Esecuzione! %s ucciso." % str(defender.get("display_name")))


func on_enemy_killed(_ctx) -> void:
	_invis_left = INVIS_TURNS
	_combat_log("Ombra: invisibile per %d turno." % INVIS_TURNS)


func on_turn_end() -> void:
	if _invis_left > 0:
		_invis_left -= 1


func get_detection_range_cap() -> int:
	return 0 if _invis_left > 0 else -1
