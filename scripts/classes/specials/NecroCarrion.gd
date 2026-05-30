extends ClassSpecial
# Carogna: +5 MP per cadavere adiacente quando il player si muove.
# I cadaveri sono nemici morti ancora sulla mappa (Enemy con is_dead = true).

const MP_PER_CORPSE: int = 5


func on_player_moved() -> void:
	var gs: Node = _gs()
	if not gs:
		return
	var map: Node = _get_map()
	if not map:
		return
	var pp: Vector2i = gs.get("player_position") as Vector2i
	var stats: Dictionary = gs.get("player_stats")
	var max_mp: int = int(stats.get("max_mp", 0))
	if int(stats.get("mp", 0)) >= max_mp:
		return
	var gained: int = 0
	for d: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
		var e: Variant = map.call("get_entity_at", pp + d)
		if e == null or not is_instance_valid(e):
			continue
		if str(e.get("faction")) != "enemy":
			continue
		if not bool(e.get("is_dead")):
			continue
		gained += MP_PER_CORPSE
	if gained <= 0:
		return
	stats["mp"] = mini(int(stats["mp"]) + gained, max_mp)
	var eb: Node = _eb()
	if eb:
		eb.player_stats_changed.emit()
	_combat_log("Carogna: +%d MP." % gained)
