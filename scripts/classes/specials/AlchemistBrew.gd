extends ClassSpecial
# Mistura: combina i primi 2 consumabili in inventario in un singolo effetto
# rafforzato (somma degli HP/MP/ST restore moltiplicati ×1.5).
#
# Versione 17c: niente UI di scelta, usa i primi 2 trovati. La UI menu viene
# rimandata a una fase di polish successiva.

const COMBO_BONUS: float = 1.5


func get_usage_config() -> Dictionary:
	return {"limit": 1, "reset": "floor"}


func uses_menu() -> bool:
	# La JSON segna target=menu ma per ora non apre la menu UI.
	return false


func use_active() -> void:
	var inv: Array = GameState.inventory.duplicate()
	var consumables: Array[Dictionary] = []
	for entry: Variant in inv:
		if not (entry is Dictionary):
			continue
		var e: Dictionary = entry as Dictionary
		var item_id: String = str(e.get("item_id", ""))
		if item_id.is_empty():
			continue
		var data: Dictionary = ItemDB.get_item(item_id)
		if str(data.get("type", data.get("item_category", ""))) != "consumable":
			continue
		var effect: Variant = data.get("effect", {})
		if not (effect is Dictionary) or (effect as Dictionary).is_empty():
			continue
		consumables.append({"item_id": item_id, "effect": effect as Dictionary})
		if consumables.size() >= 2:
			break
	if consumables.size() < 2:
		_notify("Mistura richiede almeno 2 consumabili.")
		return

	var total_hp: int = 0
	var total_mp: int = 0
	var total_st: int = 0
	for c: Dictionary in consumables:
		var eff: Dictionary = c["effect"] as Dictionary
		total_hp += int(eff.get("restore_hp", eff.get("heal", 0)))
		total_mp += int(eff.get("restore_mp", 0))
		total_st += int(eff.get("restore_stamina", 0))

	var gs: Node = _gs()
	if not gs:
		return
	var stats: Dictionary = gs.get("player_stats")
	if total_hp > 0:
		gs.call("heal_player", int(ceil(float(total_hp) * COMBO_BONUS)))
	if total_mp > 0:
		stats["mp"] = mini(
			int(stats["mp"]) + int(ceil(float(total_mp) * COMBO_BONUS)),
			int(stats["max_mp"]))
	if total_st > 0:
		stats["stamina"] = mini(
			int(stats["stamina"]) + int(ceil(float(total_st) * COMBO_BONUS)),
			int(stats["max_stamina"]))
	var eb: Node = _eb()
	if eb:
		eb.player_stats_changed.emit()

	for c: Dictionary in consumables:
		Inventory.remove_item(str(c["item_id"]))

	_notify("Mistura: 2 consumabili combinati (+%d%% efficacia)." %
			int((COMBO_BONUS - 1.0) * 100.0))
	_combat_log("L'Alchimista crea una Mistura.")
