extends Node

# [M4.5] Costo respec: oro + Licenza di Ripristino. Il design del piano
# v5 §14 prevede 5000-10000 oro; tariffa di default fissata a 5000 per
# il T0/T1, bilanciamento finale in M9.
const RESPEC_GOLD_COST:   int    = 5000
const RESPEC_TOKEN_ID:    String = "licenza_ripristino"


func respec(new_class_id: String) -> void:
	var gs: Node  = get_node_or_null("/root/GameState")
	var reg: Node = get_node_or_null("/root/ClassRegistry")
	var rt: Node  = get_node_or_null("/root/ClassRuntime")
	var gmt: Node = get_node_or_null("/root/GlobalMilestoneTracker")
	if not gs or not reg or not rt:
		return

	var current_class: String = str(gs.get("current_class"))
	if new_class_id == current_class:
		EventBus.notification_shown.emit(Notification.warning("Sei già questa classe!"))
		return

	var data: Dictionary = reg.call("get_class_data", new_class_id)
	if data.is_empty():
		return

	# [M4.5] Verifica risorse: gold + Licenza di Ripristino.
	var inv: Node = get_node_or_null("/root/Inventory")
	var gold: int = int(GameState.player_stats.get("gold", 0))
	if gold < RESPEC_GOLD_COST:
		EventBus.notification_shown.emit(Notification.warning(
			"Oro insufficiente per il respec (richiesti %d)." % RESPEC_GOLD_COST))
		return
	var has_token: bool = false
	if inv != null:
		has_token = bool(inv.call("has_item", RESPEC_TOKEN_ID))
	if not has_token:
		EventBus.notification_shown.emit(Notification.warning(
			"Serve una Licenza di Ripristino per il respec."))
		return

	# Paga il costo.
	GameState.modify_gold(-RESPEC_GOLD_COST)
	if inv != null:
		inv.call("remove_item", RESPEC_TOKEN_ID)

	var ally_mgr: Node = get_node_or_null("/root/AllyManager")
	if ally_mgr:
		ally_mgr.call("clear_temp_allies")

	# [M4.5] Reset collezione + loadout + cooldown. char_level invariato.
	GameState.unlocked_abilities = []
	GameState.unlocked_buffs     = []
	GameState.ability_cooldowns  = {}
	GameState.equipped_normal           = ["", "", ""]
	GameState.equipped_ultimate         = ""
	GameState.equipped_item_healing     = ""
	GameState.equipped_item_offensive   = ""
	GameState.class_level               = 1
	EventBus.class_level_changed.emit(1)

	# CRITICO: usa = non += per evitare accumulo stat tra respec
	gs.call("apply_class", new_class_id)
	rt.call("set_active_class", new_class_id)

	# [M4.5] Concede tutti gli unlock fino al class_level corrispondente
	# al char_level. Per ora la mappatura è semplice (clamp 1-10): un
	# respec a char_lv 25 dà class_lv 5 per la nuova classe T0. La
	# riselezione catena T1-T5 è M5+ (full wizard).
	var au: Node = get_node_or_null("/root/AbilityUnlockService")
	if au != null:
		var target_class_level: int = clampi(GameState.level, 1, 10)
		GameState.class_level = target_class_level
		au.call("grant_unlocks_up_to", new_class_id, target_class_level)

	if gmt:
		gmt.call("increment", "class_respec_count", 1)

	var uname: String = str(data.get("name", new_class_id))
	EventBus.player_stats_changed.emit()
	EventBus.notification_shown.emit(Notification.class_respec(uname))


# [M4.5+] Respec con riselezione FULL della catena T1-T5.
# `chain` è ordinato da T1 a Tmax (T0 contadino sempre implicito).
# `char_level` è il char_level corrente (invariato dopo il respec).
# Verifica risorse, consuma, azzera tutto, applica la classe finale
# (ultima della catena) e concede gli unlock per ogni tier fino al
# class_level corrispondente al char_level.
func respec_chain(chain: Array, char_level: int) -> bool:
	if chain.is_empty():
		EventBus.notification_shown.emit(Notification.warning("Catena classi vuota."))
		return false

	var inv: Node = get_node_or_null("/root/Inventory")
	var gold: int = int(GameState.player_stats.get("gold", 0))
	if gold < RESPEC_GOLD_COST:
		EventBus.notification_shown.emit(Notification.warning(
			"Oro insufficiente (richiesti %d)." % RESPEC_GOLD_COST))
		return false
	if inv == null or not bool(inv.call("has_item", RESPEC_TOKEN_ID)):
		EventBus.notification_shown.emit(Notification.warning(
			"Serve una Licenza di Ripristino."))
		return false

	# Paga.
	GameState.modify_gold(-RESPEC_GOLD_COST)
	inv.call("remove_item", RESPEC_TOKEN_ID)

	# Cleanup runtime (allies temp + cooldown).
	var ally_mgr: Node = get_node_or_null("/root/AllyManager")
	if ally_mgr:
		ally_mgr.call("clear_temp_allies")

	# Reset collezione + loadout + cooldown.
	GameState.unlocked_abilities = []
	GameState.unlocked_buffs     = []
	GameState.ability_cooldowns  = {}
	GameState.equipped_normal           = ["", "", ""]
	GameState.equipped_ultimate         = ""
	GameState.equipped_item_healing     = ""
	GameState.equipped_item_offensive   = ""
	GameState.class_level               = 1

	# Concede unlock per ogni tier della catena fino al class_level
	# corrispondente al char_level. T0 (contadino) sempre incluso.
	var au: Node = get_node_or_null("/root/AbilityUnlockService")
	var full_chain: Array = ["contadino"]
	for c: Variant in chain:
		full_chain.append(str(c))

	for tier_idx: int in full_chain.size():
		var cid: String = str(full_chain[tier_idx])
		var cl: int = clampi(char_level - tier_idx * 10, 0, 10)
		if cl <= 0:
			continue
		if au:
			au.call("grant_unlocks_up_to", cid, cl)

	# Applica la classe finale della catena (ultima accessibile dato il
	# char_level corrente). class_level si imposta al valore corrispondente.
	@warning_ignore("integer_division")
	var active_tier_idx: int = clampi((char_level - 1) / 10, 0, full_chain.size() - 1)
	var active_class: String = str(full_chain[active_tier_idx])
	var active_class_level: int = clampi(char_level - active_tier_idx * 10, 1, 10)
	GameState.class_level = active_class_level
	EventBus.class_level_changed.emit(active_class_level)

	GameState.apply_class(active_class)
	var rt: Node = get_node_or_null("/root/ClassRuntime")
	if rt:
		rt.call("set_active_class", active_class)

	var gmt: Node = get_node_or_null("/root/GlobalMilestoneTracker")
	if gmt:
		gmt.call("increment", "class_respec_count", 1)

	var name_disp: String = active_class
	var reg: Node = get_node_or_null("/root/ClassRegistry")
	if reg:
		name_disp = str(reg.call("get_display_name", active_class))

	EventBus.player_stats_changed.emit()
	EventBus.notification_shown.emit(Notification.class_respec(name_disp))
	return true
