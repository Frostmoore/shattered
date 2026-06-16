extends Node


func add_item(item_id: String, quantity: int = 1, notify: bool = true) -> void:
	for entry: Dictionary in GameState.inventory:
		if entry.get("id", "") == item_id:
			entry["qty"] = int(entry.get("qty", 0)) + quantity
			EventBus.inventory_changed.emit()
			if notify:
				_emit_item_notification(item_id, quantity)
			return
	GameState.inventory.append({"id": item_id, "qty": quantity})
	EventBus.inventory_changed.emit()
	if notify:
		_emit_item_notification(item_id, quantity)


func _emit_item_notification(item_id: String, quantity: int) -> void:
	var data: Dictionary = ItemDB.get_item(item_id)
	EventBus.notification_shown.emit(Notification.item(data.get("name", item_id), quantity))


func remove_item(item_id: String, quantity: int = 1) -> bool:
	for i: int in GameState.inventory.size():
		var entry: Dictionary = GameState.inventory[i]
		if entry.get("id", "") != item_id:
			continue
		if int(entry.get("qty", 0)) < quantity:
			return false
		entry["qty"] = int(entry.get("qty", 0)) - quantity
		if int(entry["qty"]) <= 0:
			GameState.inventory.remove_at(i)
		EventBus.inventory_changed.emit()
		return true
	return false


func has_item(item_id: String, quantity: int = 1) -> bool:
	for entry: Dictionary in GameState.inventory:
		if entry.get("id", "") == item_id:
			return int(entry.get("qty", 0)) >= quantity
	return false


func get_quantity(item_id: String) -> int:
	for entry: Dictionary in GameState.inventory:
		if entry.get("id", "") == item_id:
			return int(entry.get("qty", 0))
	return 0


# Adds a full item instance (equipment with quality/affixes/etc).
# Stackable consumables are merged by base_id; unique equipment entries are kept separate.
func add_item_instance(instance: Dictionary, notify: bool = true) -> void:
	if instance.is_empty():
		return
	var base_id: String = str(instance.get("base_id", ""))
	var base: Dictionary = ItemDB.get_item(base_id)
	var stackable: bool = bool(base.get("stackable", false))

	if stackable:
		# Merge into existing stack by base_id
		for entry: Dictionary in GameState.inventory:
			if entry.get("id") == base_id:
				entry["qty"] = int(entry.get("qty", 1)) + 1
				EventBus.inventory_changed.emit()
				if notify:
					EventBus.notification_shown.emit(Notification.item(
						str(instance.get("name", base.get("name", base_id))), 1))
				return
		GameState.inventory.append({"id": base_id, "qty": 1})
	else:
		GameState.inventory.append(instance)

	EventBus.inventory_changed.emit()
	if notify:
		var display: String = str(instance.get("name", instance.get("name_unid", base.get("name", base_id))))
		EventBus.notification_shown.emit(Notification.item(display, 1))


func identify_instance(instance_id: String, player_level: int) -> bool:
	for i: int in GameState.inventory.size():
		var entry: Dictionary = GameState.inventory[i]
		if not entry.has("instance_id"):
			continue
		if str(entry["instance_id"]) != instance_id:
			continue
		if bool(entry.get("identified", false)):
			return false
		GameState.inventory[i] = ItemGenerator.identify(entry, player_level)
		EventBus.inventory_changed.emit()
		return true
	return false


func use_item(item_id: String) -> void:
	var item_data: Dictionary = ItemDB.get_item(item_id)
	if item_data.is_empty():
		return
	var cat: String = str(item_data.get("type", item_data.get("item_category", "")))
	if cat != "consumable":
		return
	# [M3b] Forma attiva può vietare l'uso di oggetti. La Licenza di
	# Ripristino (respec) resta sempre permessa per non bloccare il player.
	var effect_peek: Dictionary = item_data.get("effect", {}) as Dictionary
	if str(effect_peek.get("type", "")) != "respec_request":
		var tform: Node = get_node_or_null("/root/TransformRuntime")
		if tform != null and not bool(tform.call("can_use_items")):
			EventBus.notification_shown.emit(Notification.warning(
				"Non puoi usare oggetti in questa forma."))
			return
	var effect: Dictionary = item_data.get("effect", {}) as Dictionary
	if effect.is_empty():
		return
	var consumed: bool = false

	# [redesign-v2 Fase 4] Dispatch type "needs"/"disease_cure"/"disease_cure_by_item"
	# rimossi (NeedsManager + DiseaseRegistry eliminati). Item con quei tipi vengono
	# consumati senza effetto: l'effetto in JSON è ignorato. Da migrare a item lore/
	# crafting material in fasi successive.
	var effect_type: String = str(effect.get("type", ""))
	if effect_type in ["needs", "disease_cure", "disease_cure_by_item"]:
		consumed = true   # item consumato, nessun effetto

	# [M4.4] Licenza di Ripristino: apre il respec wizard. L'item NON è
	# consumato qui — solo dopo che il wizard è confermato (vedi M4.5).
	if effect_type == "respec_request":
		EventBus.respec_screen_requested.emit()
		return

	# [M9+] Moltiplicatore effetto consumabili dai buff permanenti v5
	# (es. Tolleranza Alchemica +25%). Via BuffRuntime, non più ClassRuntime.
	var br: Node = get_node_or_null("/root/BuffRuntime")
	var mult: float = float(br.call("get_multiplier", "consumable_effect_multiplier")) if br else 1.0

	# Legacy effects (also processed for hybrid items like ambrosia)
	# [balance B3] Cure IBRIDE flat + percentuale: restore = flat + pct·max
	# (la benda resta utile a lv1 senza diventare ridicola a lv60).
	var hp_val: int = int(ceil((float(int(effect.get("restore_hp", effect.get("heal", 0)))) \
			+ float(effect.get("restore_hp_pct", 0)) * 0.01 * float(int(GameState.player_stats["max_hp"]))) * mult))
	if hp_val > 0:
		GameState.heal_player(hp_val)
		consumed = true
	var mp_val: int = int(ceil((float(int(effect.get("restore_mp", 0))) \
			+ float(effect.get("restore_mp_pct", 0)) * 0.01 * float(int(GameState.player_stats["max_mp"]))) * mult))
	if mp_val > 0:
		GameState.player_stats["mp"] = mini(
			int(GameState.player_stats["mp"]) + mp_val,
			int(GameState.player_stats["max_mp"]))
		EventBus.player_stats_changed.emit()
		consumed = true
	var st_val: int = int(ceil((float(int(effect.get("restore_stamina", 0))) \
			+ float(effect.get("restore_stamina_pct", 0)) * 0.01 * float(int(GameState.player_stats["max_stamina"]))) * mult))
	if st_val > 0:
		GameState.player_stats["stamina"] = mini(
			int(GameState.player_stats["stamina"]) + st_val,
			int(GameState.player_stats["max_stamina"]))
		EventBus.player_stats_changed.emit()
		consumed = true
	if bool(effect.get("restore_all", false)):
		GameState.player_stats["hp"]      = int(GameState.player_stats["max_hp"])
		GameState.player_stats["mp"]      = int(GameState.player_stats["max_mp"])
		GameState.player_stats["stamina"] = int(GameState.player_stats["max_stamina"])
		EventBus.player_stats_changed.emit()
		consumed = true
	if bool(effect.get("identify", false)):
		for i: int in GameState.inventory.size():
			var entry: Dictionary = GameState.inventory[i]
			if entry.has("instance_id") and not bool(entry.get("identified", false)):
				GameState.inventory[i] = ItemGenerator.identify(entry, GameState.level)
				EventBus.inventory_changed.emit()
				consumed = true
				break
	if consumed:
		remove_item(item_id)
