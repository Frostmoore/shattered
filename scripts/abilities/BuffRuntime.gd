extends Node

# BuffRuntime: risolve i buff permanenti sbloccati in modificatori effettivi,
# applicando le stacking policy del piano v5 §7.
#
# Policy supportate:
#   additive               — sommano gli effetti dello stesso stack_group
#   highest_only           — vale solo il modifier di priority più alta
#   multiplicative_limited — prodotti dei mult, cap a max_multiplier
#   unique                 — il primo (per priority desc) vince, gli altri no-op
#   independent_proc       — non aggregato; il caller itera get_procs(group)
#
# I modifier riconosciuti (key) sono accumulati in `_modifiers`:
#   attack_multiplier      — moltiplicatore default 1.0
#   defense_multiplier     — moltiplicatore default 1.0
#   crit_chance_add        — additivo default 0.0
#   max_hp_add             — additivo default 0
#   max_mp_add             — additivo default 0
#   max_stamina_add        — additivo default 0
#
# Conditional modifier: la condition è valutata via FormulaEvaluator al
# momento della query (le condition tipiche dipendono da hp_percent ecc.,
# quindi ricalcolare il cache ad ogni cambio HP costerebbe troppo).

const _DEFAULTS_MULT: Dictionary = {
	"attack_multiplier":  1.0,
	"defense_multiplier": 1.0,
}
const _DEFAULTS_ADD:  Dictionary = {
	"crit_chance_add":  0.0,
	"max_hp_add":       0,
	"max_mp_add":       0,
	"max_stamina_add":  0,
}


# Cache statico: buff risolti dopo stacking, raggruppati per kind.
var _static_modifiers:  Dictionary = {}   # key → value (modifier non condizionale)
# Conditional: list di {condition, modifier} non aggregati, valutati on-demand.
var _conditional_pool:  Array      = []


func _ready() -> void:
	EventBus.buff_unlocked.connect(func(_a: String, _b: String, _c: int): _recompute())
	EventBus.ability_replaced.connect(func(_a: String, _b: String): _recompute())
	EventBus.player_class_changed.connect(func(_a: String): _recompute())
	call_deferred("_recompute")


# [M5b] Ricomputa la cache dei buff. Chiamato dal SaveManager dopo un load
# (i segnali buff_unlocked/player_class_changed non scattano in quel caso).
func recompute() -> void:
	_recompute()


# ── Public accessors ──────────────────────────────────────────────

# Ritorna il moltiplicatore aggregato per la key indicata (es.
# "attack_multiplier"). Default 1.0. Include la risoluzione delle
# condition runtime via FormulaEvaluator.
func get_multiplier(key: String) -> float:
	var base: float = float(_static_modifiers.get(key, _DEFAULTS_MULT.get(key, 1.0)))
	# Apply conditional modifiers che matchano la key.
	var fe: Node = get_node_or_null("/root/FormulaEvaluator")
	if fe == null:
		return base
	var ctx: Dictionary = fe.call("make_ctx_from_gamestate") as Dictionary
	var groups_seen: Dictionary = {}   # stack_group → best entry per highest_only
	var result: float = base
	for entry_v: Variant in _conditional_pool:
		var entry: Dictionary = entry_v as Dictionary
		var mod: Dictionary = entry.get("modifier", {}) as Dictionary
		if not mod.has(key):
			continue
		var cond: String = str(entry.get("condition", ""))
		if not cond.is_empty():
			var c_val: float = float(fe.call("evaluate", cond, ctx))
			if c_val == 0.0:
				continue
		var policy: String = str(entry.get("stacking_policy", "highest_only"))
		var group: String  = str(entry.get("stack_group", ""))
		var mult: float    = float(mod[key])

		match policy:
			"additive":
				# I conditional additive sui mult si sommano - epsilon caso raro.
				result += (mult - 1.0)
			"highest_only":
				var prev: Variant = groups_seen.get(group, null)
				if prev == null or mult > float(prev):
					groups_seen[group] = mult
			"multiplicative_limited":
				result *= mult
			"unique":
				if not groups_seen.has(group):
					groups_seen[group] = mult
					result *= mult
			"independent_proc":
				# Skip in moltiplicatore aggregato.
				pass

	# Applica highest_only collected.
	for g: String in groups_seen:
		var policy_for_group: String = _get_group_policy(g)
		if policy_for_group == "highest_only":
			result *= float(groups_seen[g])

	# Cap multiplicative_limited.
	var cap: float = _get_group_cap(key)
	if cap > 0.0 and result > cap:
		result = cap
	return result


# Bonus additivo aggregato (es. "max_hp_add"). Default 0.
func get_additive(key: String) -> float:
	return float(_static_modifiers.get(key, _DEFAULTS_ADD.get(key, 0)))


# Lista delle proc indipendenti del gruppo. Ogni elemento è un Dictionary
# con `chance`, `on_event`, `effect`.
func get_procs(group: String) -> Array:
	return _conditional_pool.filter(func(e):
		return str(e.get("stack_group", "")) == group \
			and str(e.get("stacking_policy", "")) == "independent_proc")


# ── Recompute (chiamato su buff_unlocked / class change) ──────────

func _recompute() -> void:
	_static_modifiers.clear()
	_conditional_pool.clear()

	var buffs: Array = _collect_unlocked_buffs()
	# Grouping per stack_group.
	var groups: Dictionary = {}    # stack_group → Array[Dictionary]
	for b_v: Variant in buffs:
		var b: Dictionary = b_v as Dictionary
		var sg: String = str(b.get("stack_group", ""))
		if sg.is_empty():
			continue
		if not groups.has(sg):
			groups[sg] = []
		(groups[sg] as Array).append(b)

	for sg: String in groups:
		_resolve_group(sg, groups[sg] as Array)

	# [M5b] Gli additivi statici (max_hp_add ecc.) sono cambiati: forza un
	# ricalcolo delle stat derivate così i bonus si applicano subito.
	var gs: Node = get_node_or_null("/root/GameState")
	if gs != null and gs.has_method("recalculate_derived_stats"):
		gs.call("recalculate_derived_stats")


func _resolve_group(group: String, members: Array) -> void:
	if members.is_empty():
		return
	# Tutte le entry dello stesso group devono avere la stessa policy.
	var policy: String = str((members[0] as Dictionary).get("stacking_policy", "highest_only"))
	# Ordina per priority desc.
	members.sort_custom(func(a, b):
		return int((a as Dictionary).get("priority", 0)) > int((b as Dictionary).get("priority", 0)))

	match policy:
		"additive":             _accumulate_additive(members)
		"highest_only":         _accumulate_highest(members, group)
		"multiplicative_limited": _accumulate_multiplicative(members, group)
		"unique":               _accumulate_unique(members, group)
		"independent_proc":     _accumulate_proc(members)
		_:
			push_warning("BuffRuntime: stacking_policy sconosciuta '%s'" % policy)


# Accumula effetti additive (sommando i modifier across all members).
func _accumulate_additive(members: Array) -> void:
	for m_v: Variant in members:
		var m: Dictionary = m_v as Dictionary
		for eff_v: Variant in (m.get("effects", []) as Array):
			if not eff_v is Dictionary:
				continue
			var eff: Dictionary = eff_v as Dictionary
			if str(eff.get("type", "")) != "conditional_modifier":
				continue
			var cond: String = str(eff.get("condition", ""))
			if cond.is_empty():
				# Modifier statico: somma direttamente.
				_apply_static_modifier(eff.get("modifier", {}) as Dictionary, true)
			else:
				_conditional_pool.append({
					"condition":       cond,
					"modifier":        eff.get("modifier", {}),
					"stack_group":     m.get("stack_group", ""),
					"stacking_policy": "additive",
					"priority":        int(m.get("priority", 0)),
				})


# Tiene solo il migliore per priority (la policy che vince è "highest_only").
func _accumulate_highest(members: Array, group: String) -> void:
	if members.is_empty():
		return
	# Primo elemento ha priority max (ordine già desc).
	var top: Dictionary = members[0] as Dictionary
	for eff_v: Variant in (top.get("effects", []) as Array):
		if not eff_v is Dictionary:
			continue
		var eff: Dictionary = eff_v as Dictionary
		if str(eff.get("type", "")) != "conditional_modifier":
			continue
		var cond: String = str(eff.get("condition", ""))
		if cond.is_empty():
			_apply_static_modifier(eff.get("modifier", {}) as Dictionary, false)
		else:
			_conditional_pool.append({
				"condition":       cond,
				"modifier":        eff.get("modifier", {}),
				"stack_group":     group,
				"stacking_policy": "highest_only",
				"priority":        int(top.get("priority", 0)),
			})


# Moltiplica raw (cap applicato in get_multiplier via max_multiplier).
func _accumulate_multiplicative(members: Array, group: String) -> void:
	for m_v: Variant in members:
		var m: Dictionary = m_v as Dictionary
		var max_mult: float = float(m.get("max_multiplier", 0.0))
		for eff_v: Variant in (m.get("effects", []) as Array):
			if not eff_v is Dictionary:
				continue
			var eff: Dictionary = eff_v as Dictionary
			if str(eff.get("type", "")) != "conditional_modifier":
				continue
			var cond: String = str(eff.get("condition", ""))
			if cond.is_empty():
				_apply_static_modifier(eff.get("modifier", {}) as Dictionary, false)
			else:
				_conditional_pool.append({
					"condition":       cond,
					"modifier":        eff.get("modifier", {}),
					"stack_group":     group,
					"stacking_policy": "multiplicative_limited",
					"priority":        int(m.get("priority", 0)),
					"max_multiplier":  max_mult,
				})


# Unique: applica solo il primo (priority più alta).
func _accumulate_unique(members: Array, group: String) -> void:
	if members.is_empty():
		return
	var top: Dictionary = members[0] as Dictionary
	for eff_v: Variant in (top.get("effects", []) as Array):
		if not eff_v is Dictionary:
			continue
		var eff: Dictionary = eff_v as Dictionary
		if str(eff.get("type", "")) != "conditional_modifier":
			continue
		var cond: String = str(eff.get("condition", ""))
		if cond.is_empty():
			_apply_static_modifier(eff.get("modifier", {}) as Dictionary, false)
		else:
			_conditional_pool.append({
				"condition":       cond,
				"modifier":        eff.get("modifier", {}),
				"stack_group":     group,
				"stacking_policy": "unique",
				"priority":        int(top.get("priority", 0)),
			})


# Procs indipendenti: registrati come pool, valutati ad ogni trigger.
func _accumulate_proc(members: Array) -> void:
	for m_v: Variant in members:
		var m: Dictionary = m_v as Dictionary
		for eff_v: Variant in (m.get("effects", []) as Array):
			if not eff_v is Dictionary:
				continue
			_conditional_pool.append({
				"stack_group":     m.get("stack_group", ""),
				"stacking_policy": "independent_proc",
				"priority":        int(m.get("priority", 0)),
				"effect":          eff_v,
			})


# ── Helpers ───────────────────────────────────────────────────────

func _apply_static_modifier(modifier: Dictionary, additive: bool) -> void:
	for key in modifier.keys():
		var k: String = str(key)
		var v: Variant = modifier[k]
		if k.ends_with("_multiplier"):
			var prev: float = float(_static_modifiers.get(k, 1.0))
			_static_modifiers[k] = prev * float(v) if not additive else (prev + (float(v) - 1.0))
		else:
			var prev_a: float = float(_static_modifiers.get(k, 0.0))
			_static_modifiers[k] = prev_a + float(v)


func _collect_unlocked_buffs() -> Array:
	var result: Array = []
	var reg: Node = get_node_or_null("/root/BuffRegistry")
	if reg == null:
		return result
	for id_v: Variant in GameState.unlocked_buffs:
		var id: String = str(id_v)
		var d: Dictionary = reg.call("get_buff", id) as Dictionary
		if not d.is_empty():
			result.append(d)
	return result


# Trova la policy di un gruppo (assume tutti i buff hanno stessa policy).
func _get_group_policy(group: String) -> String:
	for e_v: Variant in _conditional_pool:
		var e: Dictionary = e_v as Dictionary
		if str(e.get("stack_group", "")) == group:
			return str(e.get("stacking_policy", ""))
	return ""


# Trova il max_multiplier (cap) del gruppo per il caching multiplicative.
func _get_group_cap(_key: String) -> float:
	# Per ora il cap non è per-key ma per-gruppo. Restituisce 0 (= no cap)
	# se nessun gruppo multiplicative_limited è impattato.
	# TODO M2+: tracking per-key dei gruppi multiplicative.
	return 0.0
