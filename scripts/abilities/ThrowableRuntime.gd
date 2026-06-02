extends Node

# ThrowableRuntime: gestisce il lancio dei consumabili offensivi (bombe/fiale)
# col blocco `throw` (vedi data/items/consumables/throwable/*.json):
#   "throw": { "range": 10, "effects": [ {damage ±aoe}, {status_apply}? ] }
#
# Riusa gli effect handler v5 di AbilityRuntime (damage/aoe/status + flash) e
# il TargetingOverlay (via ClassRuntime). target = tile entro `range`.
# Flusso: Player._try_throw_item → ClassRuntime.start_targeting_throwable →
#         overlay → confirm → ThrowableRuntime.resolve(item_id, tile).


func has_throw(item_id: String) -> bool:
	return not _throw_block(item_id).is_empty()


func get_range(item_id: String) -> int:
	return int(_throw_block(item_id).get("range", 10))


# Raggio AoE massimo dichiarato negli effects (0 se nessuno) — per la preview.
func get_aoe_radius(item_id: String) -> int:
	var best: int = 0
	for eff_v: Variant in (_throw_block(item_id).get("effects", []) as Array):
		if eff_v is Dictionary:
			var aoe: Variant = (eff_v as Dictionary).get("aoe", null)
			if aoe is Dictionary:
				best = maxi(best, int((aoe as Dictionary).get("radius", 0)))
	return best


# Tile validi per il lancio: visibili ed entro `range` (manhattan). Si può
# mirare a una tile camminabile (per l'AoE) o a una occupata da un nemico.
func compute_valid_tiles(item_id: String) -> Array:
	var result: Array = []
	var wm: Node = get_node_or_null("/root/WorldManager")
	if wm == null:
		return result
	var map: Node = wm.call("get_current_map")
	if map == null:
		return result
	var w: int = int(map.get("map_width"))
	var h: int = int(map.get("map_height"))
	var pp: Vector2i = GameState.player_position
	var rng: int = get_range(item_id)
	for y: int in range(h):
		for x: int in range(w):
			var t := Vector2i(x, y)
			if t == pp:
				continue
			if abs(t.x - pp.x) + abs(t.y - pp.y) > rng:
				continue
			if int(map.call("is_tile_visible", t)) == 0:
				continue
			var ent: Node = map.call("get_entity_at", t) as Node
			var is_enemy: bool = ent != null and is_instance_valid(ent) \
				and str(ent.get("faction")) == "enemy" and not bool(ent.get("is_dead"))
			if is_enemy or bool(map.call("is_walkable", t)):
				result.append(t)
	return result


# Applica gli effetti del lancio sulla tile bersaglio e consuma 1 oggetto.
# Ritorna true se il lancio ha avuto effetto (e l'oggetto è stato consumato).
func resolve(item_id: String, tile: Vector2i) -> bool:
	var block: Dictionary = _throw_block(item_id)
	if block.is_empty():
		return false
	var inv: Node = get_node_or_null("/root/Inventory")
	if inv == null or not bool(inv.call("has_item", item_id)):
		return false
	var ar: Node = get_node_or_null("/root/AbilityRuntime")
	if ar == null:
		return false

	var fe: Node = get_node_or_null("/root/FormulaEvaluator")
	var ctx: Dictionary = {}
	if fe != null:
		ctx = fe.call("make_ctx_from_gamestate", _tile_target_dict(tile)) as Dictionary

	var idb: Node = get_node_or_null("/root/ItemDB")
	var item_name: String = item_id
	if idb != null:
		item_name = str(idb.call("get_display_name", item_id))

	var target_info: Dictionary = {"tile": tile}
	var ability_data: Dictionary = {"name": item_name, "id": "throw:" + item_id}
	var applied: int = 0
	for eff_v: Variant in (block.get("effects", []) as Array):
		if not eff_v is Dictionary:
			continue
		if bool(ar.call("_apply_effect", eff_v as Dictionary, ctx, target_info, fe, ability_data)):
			applied += 1

	if applied <= 0:
		EventBus.notification_shown.emit(Notification.warning("Lancio a vuoto."))
		return false

	inv.call("remove_item", item_id, 1)
	EventBus.combat_log.emit("Lanci %s." % item_name)
	return true


# ── Helpers ───────────────────────────────────────────────────────

func _throw_block(item_id: String) -> Dictionary:
	var idb: Node = get_node_or_null("/root/ItemDB")
	if idb == null:
		return {}
	var d: Dictionary = idb.call("get_item", item_id) as Dictionary
	var t: Variant = d.get("throw", null)
	return t as Dictionary if t is Dictionary else {}


func _tile_target_dict(tile: Vector2i) -> Dictionary:
	var wm: Node = get_node_or_null("/root/WorldManager")
	if wm == null:
		return {}
	var map: Node = wm.call("get_current_map")
	if map == null:
		return {}
	var ent: Node = map.call("get_entity_at", tile) as Node
	if ent == null or not is_instance_valid(ent):
		return {}
	var d: Dictionary = {"hp": int(ent.get("hp")), "max_hp": int(ent.get("max_hp"))}
	var def_v: Variant = ent.get("defense")
	if def_v != null:
		d["defense"] = int(def_v)
	return d
