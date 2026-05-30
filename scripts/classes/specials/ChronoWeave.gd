extends ClassSpecial
# Tessitura Temporale: i cooldown si riducono di 1 ogni 3 turni.

const TICK_INTERVAL: int = 3

var _ticks: int = 0


func on_turn_end() -> void:
	_ticks += 1
	if _ticks < TICK_INTERVAL:
		return
	_ticks = 0
	if not _runtime:
		return
	var tracker: Object = _runtime.call("get_tracker")
	if not tracker:
		return
	# Riduce manualmente il cooldown del tracker.
	var cur: int = int(tracker.get("_cooldown"))
	if cur > 0:
		tracker.set("_cooldown", maxi(0, cur - 1))
		_combat_log("Tessitura Temporale: cooldown -1.")
