extends Node

const BOARD_SIZE: int = 5


func generate_board() -> Array:
	var templates: Array = QuestTemplateDB.get_all()
	if templates.is_empty():
		push_error("QuestGenerator: no templates available")
		return []

	var rng := RandomNumberGenerator.new()
	rng.randomize()

	# Fisher-Yates shuffle a copy
	var shuffled: Array = templates.duplicate()
	for i: int in shuffled.size():
		var j: int = rng.randi_range(i, shuffled.size() - 1)
		var tmp: Variant = shuffled[i]
		shuffled[i] = shuffled[j]
		shuffled[j] = tmp

	var board: Array = []
	for i: int in mini(BOARD_SIZE, shuffled.size()):
		var tpl: Dictionary = shuffled[i] as Dictionary
		board.append(_fill_template(tpl, i, rng))
	return board


func _fill_template(tpl: Dictionary, idx: int, rng: RandomNumberGenerator) -> Dictionary:
	var quest_id: String = "bq_%d_%s" % [idx, tpl.get("id", "unknown")]

	var count_min: int = int(tpl.get("count_min", 1))
	var count_max: int = int(tpl.get("count_max", count_min))
	var count: int = rng.randi_range(count_min, count_max)

	var desc: String = str(tpl.get("description", "")).replace("{count}", str(count))

	var rtpl: Dictionary = {}
	var rewards_raw: Variant = tpl.get("rewards", {})
	if rewards_raw is Dictionary:
		rtpl = rewards_raw as Dictionary

	var gold_min: int = int(rtpl.get("gold_min", 10))
	var gold_max: int = int(rtpl.get("gold_max", gold_min))
	var gold: int    = rng.randi_range(gold_min, gold_max)
	var xp_per: int  = int(rtpl.get("xp_per_kill", 20))
	var xp: int      = xp_per * count

	var raw_rep: Variant = rtpl.get("faction_rep", [])
	var rep_list: Array  = raw_rep as Array if raw_rep is Array else []

	var objectives: Array = []
	var obj_type: String = str(tpl.get("type", "kill_enemy"))
	if obj_type == "kill_enemy":
		objectives.append({
			"type":      "kill_enemy",
			"target_id": str(tpl.get("target_enemy_id", "")),
			"required":  count,
		})

	return {
		"id":               quest_id,
		"title":            str(tpl.get("title", "Commissione")),
		"description":      desc,
		"completion_mode":  "turn_in",
		"objectives":       objectives,
		"rewards": {
			"xp":          xp,
			"gold":        gold,
			"faction_rep": rep_list,
		},
	}
