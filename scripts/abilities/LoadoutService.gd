extends Node

# LoadoutService: gestisce gli slot ability/item equipaggiati.
#
# Slot layout (M1c):
#   normal 0/1/2 → ability `slot_type: "normal"` (hotkey 1/2/3)
#   ultimate     → ability `slot_type: "ultimate"` (hotkey Q)
#   item_healing → item `consumable_role: "healing"`  (hotkey 4) — M4
#   item_offensive → item `consumable_role: "offensive"` (hotkey 5) — M4
#
# Validazione:
# - slot_type del JSON deve combaciare con il tipo di slot
# - ability deve essere in GameState.unlocked_abilities
# - no duplicati tra slot ability (la stessa id non può occupare più slot)
# - cambio loadout bloccato in combat (TurnManager.is_active = true)
#
# Auto-replace: sottoscritto a `ability_replaced(old, new)`; quando un
# upgrade rimpiazza la base, gli slot che la avevano vengono aggiornati.

const SLOT_NORMAL:          String = "normal"
const SLOT_ULTIMATE:        String = "ultimate"
const SLOT_ITEM_HEALING:    String = "item_healing"
const SLOT_ITEM_OFFENSIVE:  String = "item_offensive"

const NORMAL_SLOT_COUNT: int = 3


func _ready() -> void:
	EventBus.ability_replaced.connect(_on_ability_replaced)


# ── API pubblica: ability normali ─────────────────────────────────

# Equipaggia un'ability normale nello slot 0/1/2. Ritorna true se ok.
# Se `ability_id` è "", svuota lo slot.
func set_normal_slot(slot_idx: int, ability_id: String) -> bool:
	if slot_idx < 0 or slot_idx >= NORMAL_SLOT_COUNT:
		push_warning("LoadoutService: normal slot fuori range: %d" % slot_idx)
		return false
	if _is_combat_active():
		EventBus.loadout_blocked_in_combat.emit()
		return false
	if ability_id.is_empty():
		GameState.equipped_normal[slot_idx] = ""
		EventBus.loadout_changed.emit(SLOT_NORMAL, slot_idx)
		return true
	if not _validate_ability(ability_id, "normal"):
		return false
	# No duplicati: rimuovi dagli altri slot normali e ultimate se presente.
	_clear_id_from_all_ability_slots(ability_id)
	GameState.equipped_normal[slot_idx] = ability_id
	EventBus.loadout_changed.emit(SLOT_NORMAL, slot_idx)
	return true


func clear_normal_slot(slot_idx: int) -> bool:
	return set_normal_slot(slot_idx, "")


func get_normal_slot(slot_idx: int) -> String:
	if slot_idx < 0 or slot_idx >= NORMAL_SLOT_COUNT:
		return ""
	return str(GameState.equipped_normal[slot_idx])


# ── API pubblica: ultimate ────────────────────────────────────────

func set_ultimate(ability_id: String) -> bool:
	if _is_combat_active():
		EventBus.loadout_blocked_in_combat.emit()
		return false
	if ability_id.is_empty():
		GameState.equipped_ultimate = ""
		EventBus.loadout_changed.emit(SLOT_ULTIMATE, -1)
		return true
	if not _validate_ability(ability_id, "ultimate"):
		return false
	_clear_id_from_all_ability_slots(ability_id)
	GameState.equipped_ultimate = ability_id
	EventBus.loadout_changed.emit(SLOT_ULTIMATE, -1)
	return true


func clear_ultimate() -> bool:
	return set_ultimate("")


func get_ultimate() -> String:
	return GameState.equipped_ultimate


# ── API pubblica: item slot ───────────────────────────────────────
# Per M1c i metodi accettano l'item id ma NON validano consumable_role
# (M4 introdurrà ItemDB.consumable_role). La validazione finale arriva
# poi.

func set_item_healing(item_id: String) -> bool:
	if _is_combat_active():
		EventBus.loadout_blocked_in_combat.emit()
		return false
	GameState.equipped_item_healing = item_id
	EventBus.loadout_changed.emit(SLOT_ITEM_HEALING, -1)
	return true


func set_item_offensive(item_id: String) -> bool:
	if _is_combat_active():
		EventBus.loadout_blocked_in_combat.emit()
		return false
	GameState.equipped_item_offensive = item_id
	EventBus.loadout_changed.emit(SLOT_ITEM_OFFENSIVE, -1)
	return true


func get_item_healing() -> String:
	return GameState.equipped_item_healing


func get_item_offensive() -> String:
	return GameState.equipped_item_offensive


# [M1e+] Risolve l'item per uno slot (role = "healing" | "offensive").
# Se l'item equipaggiato è ancora disponibile in inventario lo ritorna;
# altrimenti auto-assegna il primo consumabile col `consumable_role`
# corretto trovato in inventario; "" se non ce n'è nessuno. Aggiorna lo
# slot in GameState quando cambia.
func resolve_item_slot(role: String) -> String:
	var current: String = GameState.equipped_item_healing if role == "healing" \
		else GameState.equipped_item_offensive
	var inv: Node = get_node_or_null("/root/Inventory")
	var idb: Node = get_node_or_null("/root/ItemDB")
	if inv == null or idb == null:
		return current

	# L'item corrente è ancora valido?
	if not current.is_empty():
		if int(inv.call("get_quantity", current)) > 0 \
				and str(idb.call("get_consumable_role", current)) == role:
			return current
		# Esaurito o non più valido: svuota e riassegna.
		current = ""

	# Auto-assegna il primo consumabile col role giusto in inventario.
	for entry_v: Variant in GameState.inventory:
		if not entry_v is Dictionary:
			continue
		var entry: Dictionary = entry_v as Dictionary
		var item_id: String = str(entry.get("id", ""))
		if item_id.is_empty() or int(entry.get("qty", 0)) <= 0:
			continue
		if str(idb.call("get_consumable_role", item_id)) == role:
			_assign_item_slot(role, item_id)
			return item_id

	# Niente disponibile: svuota lo slot se conteneva qualcosa.
	if (role == "healing" and not GameState.equipped_item_healing.is_empty()) \
			or (role == "offensive" and not GameState.equipped_item_offensive.is_empty()):
		_assign_item_slot(role, "")
	return ""


func _assign_item_slot(role: String, item_id: String) -> void:
	if role == "healing":
		GameState.equipped_item_healing = item_id
		EventBus.loadout_changed.emit(SLOT_ITEM_HEALING, -1)
	else:
		GameState.equipped_item_offensive = item_id
		EventBus.loadout_changed.emit(SLOT_ITEM_OFFENSIVE, -1)


# ── Helpers ───────────────────────────────────────────────────────

# Ritorna l'id equipaggiato in un dato hotkey (0..4 per 1-5, 5 per Q).
# Hotkey mapping: 0→1, 1→2, 2→3, 3→4(healing), 4→5(offensive), 5→Q.
func get_id_for_hotkey(hotkey_idx: int) -> String:
	match hotkey_idx:
		0, 1, 2: return get_normal_slot(hotkey_idx)
		3:       return get_item_healing()
		4:       return get_item_offensive()
		5:       return get_ultimate()
		_:       return ""


# [M1e+] Auto-equip al level-up: piazza l'ability nel primo slot libero
# del suo slot_type. Bypassa il check combat (sblocchi al level-up sono
# legittimi anche in combat). Ritorna true se ha equipaggiato qualcosa.
func auto_equip_if_empty(ability_id: String) -> bool:
	if ability_id.is_empty():
		return false
	var reg: Node = get_node_or_null("/root/AbilityRegistry")
	if reg == null:
		return false
	var data: Dictionary = reg.call("get_ability", ability_id) as Dictionary
	if data.is_empty():
		return false
	var slot_t: String = str(data.get("slot_type", ""))
	match slot_t:
		"normal":
			for i: int in NORMAL_SLOT_COUNT:
				if str(GameState.equipped_normal[i]).is_empty():
					GameState.equipped_normal[i] = ability_id
					EventBus.loadout_changed.emit(SLOT_NORMAL, i)
					return true
			return false
		"ultimate":
			if GameState.equipped_ultimate.is_empty():
				GameState.equipped_ultimate = ability_id
				EventBus.loadout_changed.emit(SLOT_ULTIMATE, -1)
				return true
			return false
		_:
			return false


# Lista di tutti gli ability id attualmente equipaggiati (slot 1/2/3 + Q).
func get_equipped_ability_ids() -> Array[String]:
	var result: Array[String] = []
	for s: String in GameState.equipped_normal:
		if not s.is_empty():
			result.append(s)
	if not GameState.equipped_ultimate.is_empty():
		result.append(GameState.equipped_ultimate)
	return result


# ── Internals ─────────────────────────────────────────────────────

func _is_combat_active() -> bool:
	# [balance B6 fix] is_active è true per TUTTO il dungeon → il loadout era
	# bloccato sempre. Il blocco vero è l'INGAGGIO: nemico vivo entro 8 tile.
	var tm: Node = get_node_or_null("/root/TurnManager")
	if tm == null:
		return false
	return bool(tm.call("is_player_engaged", 8))


func _validate_ability(ability_id: String, expected_slot_type: String) -> bool:
	if not GameState.unlocked_abilities.has(ability_id):
		push_warning("LoadoutService: ability '%s' non sbloccata" % ability_id)
		return false
	var reg: Node = get_node_or_null("/root/AbilityRegistry")
	if reg == null:
		return false
	var data: Dictionary = reg.call("get_ability", ability_id) as Dictionary
	if data.is_empty():
		push_warning("LoadoutService: ability '%s' non in registry" % ability_id)
		return false
	var slot_t: String = str(data.get("slot_type", ""))
	if slot_t != expected_slot_type:
		push_warning("LoadoutService: '%s' è slot_type='%s', atteso '%s'" % [
			ability_id, slot_t, expected_slot_type])
		return false
	return true


func _clear_id_from_all_ability_slots(ability_id: String) -> void:
	for i: int in NORMAL_SLOT_COUNT:
		if str(GameState.equipped_normal[i]) == ability_id:
			GameState.equipped_normal[i] = ""
			EventBus.loadout_changed.emit(SLOT_NORMAL, i)
	if GameState.equipped_ultimate == ability_id:
		GameState.equipped_ultimate = ""
		EventBus.loadout_changed.emit(SLOT_ULTIMATE, -1)


# Hook su upgrade: sostituisce automaticamente la base con l'upgrade in
# tutti gli slot ability dove era equipaggiata.
func _on_ability_replaced(old_id: String, new_id: String) -> void:
	var reg: Node = get_node_or_null("/root/AbilityRegistry")
	if reg == null:
		return
	var data: Dictionary = reg.call("get_ability", new_id) as Dictionary
	var new_slot_type: String = str(data.get("slot_type", ""))

	for i: int in NORMAL_SLOT_COUNT:
		if str(GameState.equipped_normal[i]) == old_id:
			if new_slot_type == "normal":
				GameState.equipped_normal[i] = new_id
			else:
				GameState.equipped_normal[i] = ""
			EventBus.loadout_changed.emit(SLOT_NORMAL, i)

	if GameState.equipped_ultimate == old_id:
		if new_slot_type == "ultimate":
			GameState.equipped_ultimate = new_id
		else:
			GameState.equipped_ultimate = ""
		EventBus.loadout_changed.emit(SLOT_ULTIMATE, -1)
