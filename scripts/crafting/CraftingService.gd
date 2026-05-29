extends Node
# [redesign-v2 Fase 13] Autoload. Logica runtime del crafting.
# Verifica materiali + oro, consuma input, produce output, segnali.

signal recipe_crafted(recipe_id: String, item_id: String)


# Verifica se il player può craftare la ricetta in questo momento.
# Ritorna Dictionary: { "ok": bool, "missing_materials": Array, "missing_gold": int }
func check(recipe_id: String) -> Dictionary:
	var recipe: Dictionary = CraftingDB.get_recipe(recipe_id)
	if recipe.is_empty():
		return {"ok": false, "missing_materials": [], "missing_gold": 0}

	var missing_mats: Array = []
	for m_v in recipe.get("materials", []) as Array:
		var m: Dictionary = m_v as Dictionary
		var mid: String = str(m.get("item_id", ""))
		var qty: int = int(m.get("quantity", 0))
		var have: int = Inventory.get_quantity(mid) if Inventory.has_method("get_quantity") else _count_in_inventory(mid)
		if have < qty:
			missing_mats.append({"item_id": mid, "needed": qty, "have": have})

	var gold_cost: int = int(recipe.get("gold_cost", 0))
	var have_gold: int = int(GameState.player_stats.get("gold", 0))
	var missing_gold: int = maxi(0, gold_cost - have_gold)

	return {
		"ok": missing_mats.is_empty() and missing_gold == 0,
		"missing_materials": missing_mats,
		"missing_gold": missing_gold,
	}


# Esegue il craft. Restituisce true se completato con successo.
func craft(recipe_id: String) -> bool:
	var result: Dictionary = check(recipe_id)
	if not bool(result.get("ok", false)):
		EventBus.notification_shown.emit(Notification.warning("Materiali o oro insufficienti."))
		return false

	var recipe: Dictionary = CraftingDB.get_recipe(recipe_id)
	# Consuma materiali
	for m_v in recipe.get("materials", []) as Array:
		var m: Dictionary = m_v as Dictionary
		var mid: String = str(m.get("item_id", ""))
		var qty: int = int(m.get("quantity", 0))
		Inventory.remove_item(mid, qty)
	# Consuma oro
	var gold_cost: int = int(recipe.get("gold_cost", 0))
	if gold_cost > 0:
		GameState.modify_gold(-gold_cost)
	# Produce risultato
	var result_id: String = str(recipe.get("result_item_id", ""))
	var result_qty: int = int(recipe.get("result_quantity", 1))
	Inventory.add_item(result_id, result_qty)

	EventBus.notification_shown.emit(Notification.faction_action(
			"Forgiato: %s" % ItemDB.get_display_name(result_id)))
	recipe_crafted.emit(recipe_id, result_id)
	return true


# Fallback se Inventory.get_quantity non esiste (controllo manuale).
func _count_in_inventory(item_id: String) -> int:
	var inv: Variant = GameState.inventory
	if inv is Dictionary:
		var entry: Variant = (inv as Dictionary).get(item_id, 0)
		if entry is int:
			return entry
		if entry is Dictionary:
			return int((entry as Dictionary).get("qty", 0))
	return 0
