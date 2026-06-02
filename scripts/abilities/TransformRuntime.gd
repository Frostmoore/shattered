extends Node

# TransformRuntime: gestisce la trasformazione del player in una "forma"
# alternativa (es. lupo, orso) con override di stat, abilità e policy.
#
# Implementazione M3b:
# - Snapshot di base_attributes prima della transform
# - Applicazione di `stat_modifiers` (es. strength_add: 2)
# - Tracking durata via turn_ended del player
# - API per query degli override (ability_overrides, equipment_policy,
#   item_policy) usata da HUD/Inventory/LoadoutService
#
# La "forma" non sovrascrive direttamente GameState.equipped_*; i caller
# devono interrogare TransformRuntime.get_form_abilities() quando attivo.

var _active_form:    Dictionary = {}    # blueprint duplicato + turns_left
var _pre_form_stats: Dictionary = {}    # snapshot base_attributes


func _ready() -> void:
	EventBus.turn_ended.connect(_on_turn_ended)


# ── Public API ────────────────────────────────────────────────────

func is_transformed() -> bool:
	return not _active_form.is_empty()


func get_active_form_id() -> String:
	return str(_active_form.get("id", ""))


func get_turns_left() -> int:
	return int(_active_form.get("turns_left", -1))


# Applica una forma. Se già trasformati, sovrascrive (refresh).
func apply_form(form_id: String) -> bool:
	if form_id.is_empty():
		return false
	var reg: Node = get_node_or_null("/root/FormRegistry")
	if reg == null:
		push_warning("TransformRuntime: FormRegistry non disponibile")
		return false
	var bp: Dictionary = reg.call("get_form", form_id) as Dictionary
	if bp.is_empty():
		push_warning("TransformRuntime: form '%s' non trovata" % form_id)
		return false

	# Snapshot pre-transform solo alla prima applicazione (refresh non
	# resetta lo snapshot).
	if not is_transformed():
		_pre_form_stats = {
			"base_attributes": GameState.base_attributes.duplicate(),
		}
	else:
		# Refresh: rimuovi vecchio prima di applicare nuovo per coerenza.
		_restore_pre_form_stats()

	_active_form = bp.duplicate(true)
	var dur: Dictionary = bp.get("duration", {}) as Dictionary
	if str(dur.get("type", "")) == "turns":
		_active_form["turns_left"] = int(dur.get("value", 0))
	else:
		_active_form["turns_left"] = -1

	_apply_stat_modifiers(bp.get("stat_modifiers", {}) as Dictionary)
	EventBus.player_stats_changed.emit()
	EventBus.form_applied.emit(form_id)
	return true


# Rimuove la forma corrente, ripristina stato base.
func remove_form() -> void:
	if not is_transformed():
		return
	var prev_id: String = get_active_form_id()
	_restore_pre_form_stats()
	_active_form = {}
	_pre_form_stats = {}
	EventBus.player_stats_changed.emit()
	EventBus.form_removed.emit(prev_id)


# Ritorna gli override ability della forma. {} se non trasformato.
# Schema: { "normal_slots": Array[String], "ultimate_slot": String }
func get_form_abilities() -> Dictionary:
	if not is_transformed():
		return {}
	var ovr: Dictionary = _active_form.get("ability_overrides", {}) as Dictionary
	var ns: Variant = ovr.get("normal_slots", ["", "", ""])
	var ult: String = str(ovr.get("ultimate_slot", ""))
	var ns_arr: Array = (ns as Array).duplicate() if ns is Array else ["", "", ""]
	return {"normal_slots": ns_arr, "ultimate_slot": ult}


# Item / equip / interaction policy della forma. Default permissivo se
# non trasformato.
func can_use_items() -> bool:
	if not is_transformed():
		return true
	var ip: Dictionary = _active_form.get("item_policy", {}) as Dictionary
	return bool(ip.get("can_use_items", true))


func can_change_equipment() -> bool:
	if not is_transformed():
		return true
	var ep: Dictionary = _active_form.get("equipment_policy", {}) as Dictionary
	return bool(ep.get("can_change_equipment", true))


func equipment_stats_active() -> bool:
	if not is_transformed():
		return true
	var ep: Dictionary = _active_form.get("equipment_policy", {}) as Dictionary
	return bool(ep.get("equipment_stats_active", true))


func can_talk() -> bool:
	if not is_transformed():
		return true
	var ip: Dictionary = _active_form.get("interaction_policy", {}) as Dictionary
	return bool(ip.get("can_talk", true))


func can_open_doors() -> bool:
	if not is_transformed():
		return true
	var ip: Dictionary = _active_form.get("interaction_policy", {}) as Dictionary
	return bool(ip.get("can_open_doors", true))


# ── Persistenza ────────────────────────────────────────────────────
# Serializzato dal SaveManager se vuoi farlo persistere; per ora la
# transform non sopravvive al save/load (M3b+).

func serialize() -> Dictionary:
	if not is_transformed():
		return {}
	return {
		"form_id":         get_active_form_id(),
		"turns_left":      get_turns_left(),
		"pre_form_stats":  _pre_form_stats.duplicate(true),
	}


func deserialize(data: Dictionary) -> void:
	if data.is_empty():
		_active_form = {}
		_pre_form_stats = {}
		return
	var form_id: String = str(data.get("form_id", ""))
	if form_id.is_empty():
		return
	apply_form(form_id)
	if not is_transformed():
		return
	_active_form["turns_left"] = int(data.get("turns_left", -1))
	var pfs: Variant = data.get("pre_form_stats", {})
	if pfs is Dictionary:
		_pre_form_stats = (pfs as Dictionary).duplicate(true)


# ── Internals ─────────────────────────────────────────────────────

func _apply_stat_modifiers(sm: Dictionary) -> void:
	for k in sm.keys():
		var key: String = str(k)
		var v: int = int(sm[key])
		if key.ends_with("_add"):
			var attr: String = _canonical_attr(key.substr(0, key.length() - "_add".length()))
			if GameState.base_attributes.has(attr):
				GameState.base_attributes[attr] = int(GameState.base_attributes[attr]) + v
	GameState.recalculate_derived_stats()


func _restore_pre_form_stats() -> void:
	if not _pre_form_stats.has("base_attributes"):
		return
	var ba: Dictionary = _pre_form_stats["base_attributes"] as Dictionary
	for k: String in ba:
		GameState.base_attributes[k] = int(ba[k])
	GameState.recalculate_derived_stats()


func _canonical_attr(attr_name: String) -> String:
	match attr_name:
		"strength":     return "str"
		"dexterity":    return "dex"
		"intelligence": return "int"
		"willpower":    return "wil"
		"vitality":     return "vit"
		_:              return attr_name


func _on_turn_ended(actor: Variant) -> void:
	if not (actor is Node) or str((actor as Node).get("faction")) != "player":
		return
	if not is_transformed():
		return
	var tl: int = int(_active_form.get("turns_left", -1))
	if tl < 0:
		return    # durata illimitata
	tl -= 1
	if tl <= 0:
		EventBus.notification_shown.emit(Notification.warning(
			"Forma scaduta: %s" % str(_active_form.get("name", "?"))))
		remove_form()
	else:
		_active_form["turns_left"] = tl
