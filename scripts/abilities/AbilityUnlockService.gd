extends Node

# AbilityUnlockService: concede ability e buff al level-up e al cambio
# classe. Idempotente — riapplicazioni successive non duplicano gli
# unlock già presenti in GameState.unlocked_abilities/buffs.
#
# Hook:
#   EventBus.player_leveled_up      → advance class_level + grant
#   EventBus.player_class_changed   → grant per la nuova classe fino al
#                                     class_level corrente
#
# M1b non gestisce ancora le evoluzioni forzate (T0→T1 a char_lv 11),
# che entreranno in M4. Per ora class_level segue char_level 1:1 con cap
# a MAX_CLASS_LEVEL = 10.

const MAX_CLASS_LEVEL: int   = 10
const MAX_CHAR_LEVEL:  int   = 60
# [M4.2] Soglie di evoluzione forzata: ad ognuno di questi char_lv la
# classe corrente deve evolvere a una T+1 dal `evolves_to`.
const EVOLUTION_THRESHOLDS: Array = [11, 21, 31, 41, 51]


func _ready() -> void:
	EventBus.player_leveled_up.connect(_on_player_leveled_up)
	EventBus.player_class_changed.connect(_on_player_class_changed)


# ── Signal handlers ───────────────────────────────────────────────

func _on_player_leveled_up(new_char_level: int) -> void:
	# [M4.2] Soglia di evoluzione forzata: prima di calcolare class_level
	# emetti il segnale per far aprire il picker. La nuova classe verrà
	# applicata via apply_class che farà partire grant_unlocks_up_to.
	if new_char_level in EVOLUTION_THRESHOLDS:
		var reg: Node = get_node_or_null("/root/ClassRegistry")
		var has_evolutions: bool = false
		if reg != null:
			var evos: Variant = reg.call("get_evolutions", GameState.current_class)
			has_evolutions = evos is Array and not (evos as Array).is_empty()
		if has_evolutions:
			EventBus.evolution_required.emit(GameState.current_class, new_char_level)
			# class_level si aggiornerà via apply_class del nuovo tier.
			return

	var new_cl: int = _compute_class_level(new_char_level)
	if new_cl != GameState.class_level:
		GameState.class_level = new_cl
		EventBus.class_level_changed.emit(new_cl)
	# Grant del singolo livello raggiunto (idempotente se già presente).
	_grant_unlocks_for_level(GameState.current_class, new_cl)

	# [M10] Ascensione T6: al cap (char_lv 60), completata la T5, offri
	# l'ascensione opzionale a Divinità (picker cancellabile in Main).
	if new_char_level >= MAX_CHAR_LEVEL:
		var reg2: Node = get_node_or_null("/root/ClassRegistry")
		if reg2 != null:
			var evos2: Variant = reg2.call("get_evolutions", GameState.current_class)
			if evos2 is Array and not (evos2 as Array).is_empty():
				EventBus.ascension_available.emit(GameState.current_class)


func _on_player_class_changed(class_id: String) -> void:
	# Concede tutti gli unlock fino al class_level corrente. Idempotente.
	grant_unlocks_up_to(class_id, GameState.class_level)


# ── Public API ────────────────────────────────────────────────────

# Concede tutti gli unlock per `class_id` dal livello 1 fino a
# `up_to_class_level` incluso. Usato da new-game-init, change class e
# (in M4) respec.
func grant_unlocks_up_to(class_id: String, up_to_class_level: int) -> void:
	var max_lv: int = mini(up_to_class_level, MAX_CLASS_LEVEL)
	for lv: int in range(1, max_lv + 1):
		_grant_unlocks_for_level(class_id, lv)


# ── Internals ─────────────────────────────────────────────────────

# [M4.2] Mapping char_level → class_level con wrap su 10:
# 1-10 → 1-10 (T0), 11-20 → 1-10 (T1), 21-30 → 1-10 (T2), ecc. fino al
# cap di MAX_CHAR_LEVEL (60). char_lv 60 → class_lv 10 (T5).
func _compute_class_level(char_level: int) -> int:
	var cl: int = ((char_level - 1) % MAX_CLASS_LEVEL) + 1
	return clampi(cl, 1, MAX_CLASS_LEVEL)


func _grant_unlocks_for_level(class_id: String, class_level: int) -> void:
	if class_id.is_empty() or class_level < 1:
		return

	var ability_reg: Node = get_node_or_null("/root/AbilityRegistry")
	if ability_reg != null:
		for d_v: Variant in ability_reg.call("get_by_owner_class", class_id):
			if not d_v is Dictionary:
				continue
			var d: Dictionary = d_v as Dictionary
			if int(d.get("unlock_level", 0)) != class_level:
				continue
			_grant_ability(d)

	var buff_reg: Node = get_node_or_null("/root/BuffRegistry")
	if buff_reg != null:
		for d_v: Variant in buff_reg.call("get_by_owner_class", class_id):
			if not d_v is Dictionary:
				continue
			var d: Dictionary = d_v as Dictionary
			if int(d.get("unlock_level", 0)) != class_level:
				continue
			_grant_buff(d)


func _grant_ability(d: Dictionary) -> void:
	var id: String = str(d.get("id", ""))
	if id.is_empty():
		return
	if GameState.unlocked_abilities.has(id):
		return

	# Upgrade replace base: rimuove la base dalla collezione (M1c si
	# occuperà di svuotare anche lo slot equipaggiato, se attivo).
	var uo: Variant = d.get("upgrade_of", null)
	if uo != null and str(uo) != "":
		var base_id: String = str(uo)
		if GameState.unlocked_abilities.has(base_id):
			GameState.unlocked_abilities.erase(base_id)
			EventBus.ability_replaced.emit(base_id, id)

	GameState.unlocked_abilities.append(id)
	EventBus.ability_unlocked.emit(
		id, str(d.get("owner_class", "")), int(d.get("unlock_level", 0))
	)

	# [M1e+] Auto-equip se lo slot corrispondente è vuoto.
	var ls: Node = get_node_or_null("/root/LoadoutService")
	if ls != null:
		ls.call("auto_equip_if_empty", id)


func _grant_buff(d: Dictionary) -> void:
	var id: String = str(d.get("id", ""))
	if id.is_empty():
		return
	if GameState.unlocked_buffs.has(id):
		return
	GameState.unlocked_buffs.append(id)
	EventBus.buff_unlocked.emit(
		id, str(d.get("owner_class", "")), int(d.get("unlock_level", 0))
	)
