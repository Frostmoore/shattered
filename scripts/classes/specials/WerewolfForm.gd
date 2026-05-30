extends ClassSpecial
# Licantropia: nei dungeon (anche local map) ATK ×1.5, HP_max ×1.5.
# Solo applicato come bump statistico: il check si fa on_floor_changed e
# on_combat_start (idempotente, ripristina valori se cambia mappa).

const ATK_MULT: float = 1.5
const HP_MULT:  float = 1.5
const BUFFED_MAPS := ["dungeon", "local"]

var _buff_applied: bool = false
var _saved_max_hp: int  = 0


func on_floor_changed() -> void:
	_refresh()


func on_combat_start() -> void:
	_refresh()


func _refresh() -> void:
	var wm: Node = _runtime.get_node_or_null("/root/WorldManager") if _runtime else null
	var map: Node = wm.call("get_current_map") if wm else null
	var mtype: String = str(map.get("map_type")) if map else ""
	var should_buff: bool = mtype in BUFFED_MAPS
	if should_buff and not _buff_applied:
		_apply_buff()
	elif not should_buff and _buff_applied:
		_remove_buff()


func _apply_buff() -> void:
	var gs: Node = _gs()
	if not gs:
		return
	var stats: Dictionary = gs.get("player_stats")
	_saved_max_hp = int(stats.get("max_hp", 1))
	stats["max_hp"] = int(float(_saved_max_hp) * HP_MULT)
	stats["hp"]     = mini(int(stats.get("hp", 0)) + (int(stats["max_hp"]) - _saved_max_hp),
		int(stats["max_hp"]))
	_buff_applied = true
	var eb: Node = _eb()
	if eb:
		eb.player_stats_changed.emit()
	_combat_log("Licantropia attiva: forma di lupo.")


func _remove_buff() -> void:
	var gs: Node = _gs()
	if not gs or _saved_max_hp <= 0:
		_buff_applied = false
		return
	var stats: Dictionary = gs.get("player_stats")
	stats["max_hp"] = _saved_max_hp
	stats["hp"]     = mini(int(stats.get("hp", 0)), _saved_max_hp)
	_buff_applied = false
	_saved_max_hp = 0
	var eb: Node = _eb()
	if eb:
		eb.player_stats_changed.emit()
	_combat_log("Licantropia disattivata: forma umana.")


func on_before_player_attack(ctx) -> void:
	if _buff_applied:
		ctx.set("attack_multiplier", float(ctx.get("attack_multiplier")) * ATK_MULT)
