extends ClassSpecial
# Carica (passive): se il player attacca nella direzione dell'ultimo
# movimento (linea retta), danno ×2 + stun 2 turni.

const DMG_MULT:     float = 2.0
const STUN_DURATION: int  = 2

var _last_dir: Vector2i = Vector2i.ZERO
var _prev_pos: Vector2i = Vector2i.ZERO


func on_player_moved() -> void:
	var gs: Node = _gs()
	if not gs:
		return
	var cur: Vector2i = gs.get("player_position") as Vector2i
	if _prev_pos != Vector2i.ZERO and _prev_pos != cur:
		var diff: Vector2i = cur - _prev_pos
		if abs(diff.x) + abs(diff.y) == 1:
			_last_dir = diff
	_prev_pos = cur


func on_before_player_attack(ctx) -> void:
	if _last_dir == Vector2i.ZERO:
		return
	var defender: Node = ctx.get("defender") as Node
	if not is_instance_valid(defender):
		return
	var gs: Node = _gs()
	if not gs:
		return
	var pp: Vector2i = gs.get("player_position") as Vector2i
	var dp: Vector2i = defender.get("grid_position") as Vector2i
	if dp - pp != _last_dir:
		return
	ctx.set("attack_multiplier", float(ctx.get("attack_multiplier")) * DMG_MULT)
	var sem: Node = _runtime.get_node_or_null("/root/StatusEffectManager")
	if sem:
		sem.call("apply", defender, {
			"id": "stun", "source": "cavaliere",
			"duration_turns": STUN_DURATION, "stacking": "refresh",
			"data": {}
		})
	_combat_log("Carica! ×%.1f danno + %s stordito." % [
		DMG_MULT, str(defender.get("display_name"))])
	# Consuma la direzione: serve un nuovo movimento per ricaricare.
	_last_dir = Vector2i.ZERO


func on_combat_start() -> void:
	_last_dir = Vector2i.ZERO


func on_floor_changed() -> void:
	_last_dir = Vector2i.ZERO
	_prev_pos = Vector2i.ZERO
