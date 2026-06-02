class_name AbilityValidator
extends RefCounted

# Valida i JSON di ability e buff caricati da AbilityRegistry / BuffRegistry.
# Le formule embedded sono validate via FormulaEvaluator passato come parametro
# (la classe è static, non può accedere autoload direttamente).

const VALID_ARCHETYPES := [
	"directional_damage", "single_target_spell", "aoe_damage",
	"self_buff", "enemy_debuff", "dash_attack", "ranged_projectile",
	"heal_self", "heal_target", "summon_minion", "transform_form",
	"trap_place", "reveal_area", "execute_low_hp", "lifesteal_hit",
	"counter_stance", "movement_utility", "charge_resource",
	"chain_damage", "direction_dash_dmg", "random_chaos",
]

const VALID_KINDS             := ["ability", "buff"]
const VALID_SLOT_TYPES        := ["normal", "ultimate"]
const VALID_CATEGORIES        := ["DMG", "MOB", "CTRL", "SUS", "UTIL", "TRA", "RES"]
const VALID_TARGETS           := ["self", "direction", "tile", "ally", "enemy", "menu", "aoe", "none"]
const VALID_COST_KEYS         := ["stamina", "mp", "hp", "charges"]
const VALID_COOLDOWN_TYPES    := ["none", "turns", "per_combat", "per_floor", "per_dungeon", "per_run"]
const VALID_TICK_POLICIES     := ["always", "combat_only", "danger_only", "manual_reset"]
const VALID_IMPL_STATUS       := ["implemented", "planned"]
const VALID_STACKING_POLICIES := [
	"additive", "highest_only", "multiplicative_limited", "unique", "independent_proc",
]
const VALID_EFFECT_TYPES := [
	# Core (M1d)
	"damage", "heal", "restore_mp", "restore_stamina",
	"status_apply", "status_remove", "buff_self", "conditional_modifier",
	# Movement / Map (M2b)
	"dash", "teleport", "reveal",
	# Subsystem references (M3a/b/c)
	"summon", "transform", "passive_trigger",
]

const NORMAL_SLOT_LEVELS:   Array = [1, 2, 4, 7, 8, 9]
const ULTIMATE_SLOT_LEVELS: Array = [5, 10]
const UPGRADE_LEVELS:       Array = [7, 8, 9, 10]
const BUFF_LEVELS:          Array = [3, 6]


# Valida una singola entry (ability o buff).
# Ritorna { ok: bool, errors: Array[String] }.
static func validate_entry(data: Dictionary, path: String, fe: Node) -> Dictionary:
	var errors: Array[String] = []
	var prefix: String = "[%s] " % path

	_require_string(data, "id", errors, prefix)
	_require_int   (data, "schema_version", errors, prefix)
	_require_int   (data, "content_version", errors, prefix)
	_require_string(data, "owner_class", errors, prefix)
	_require_string(data, "name", errors, prefix)
	_require_string(data, "desc", errors, prefix)

	var kind: String = str(data.get("kind", ""))
	if kind not in VALID_KINDS:
		errors.append(prefix + "kind invalido: '%s'" % kind)

	_validate_implementation(data, errors, prefix)

	match kind:
		"ability":
			_validate_ability(data, errors, prefix, fe)
		"buff":
			_validate_buff(data, errors, prefix, fe)
		_:
			pass

	return {"ok": errors.is_empty(), "errors": errors}


# ── Ability ───────────────────────────────────────────────────────

static func _validate_ability(d: Dictionary, errors: Array[String], prefix: String, fe: Node) -> void:
	var arch: String = str(d.get("archetype", ""))
	if arch not in VALID_ARCHETYPES:
		errors.append(prefix + "archetype invalido: '%s'" % arch)

	var slot: String = str(d.get("slot_type", ""))
	if slot not in VALID_SLOT_TYPES:
		errors.append(prefix + "slot_type invalido: '%s'" % slot)

	var ul: int = int(d.get("unlock_level", 0))
	if ul < 1 or ul > 10:
		errors.append(prefix + "unlock_level fuori range 1-10: %d" % ul)
	else:
		if slot == "ultimate" and ul not in ULTIMATE_SLOT_LEVELS:
			errors.append(prefix + "slot_type 'ultimate' a unlock_level %d (atteso 5 o 10)" % ul)
		elif slot == "normal" and ul not in NORMAL_SLOT_LEVELS:
			errors.append(prefix + "slot_type 'normal' a unlock_level %d (atteso 1/2/4/7/8/9)" % ul)

	var has_upgrade: bool = d.get("upgrade_of", null) != null and str(d.get("upgrade_of", "")) != ""
	if has_upgrade and ul not in UPGRADE_LEVELS:
		errors.append(prefix + "upgrade_of presente ma unlock_level %d (atteso 7/8/9/10)" % ul)

	var cat: String = str(d.get("category", ""))
	if cat not in VALID_CATEGORIES:
		errors.append(prefix + "category invalida: '%s'" % cat)

	var tgt: String = str(d.get("target", ""))
	if tgt not in VALID_TARGETS:
		errors.append(prefix + "target invalido: '%s'" % tgt)

	_validate_cost(d.get("cost", null), errors, prefix)
	_validate_cooldown(d.get("cooldown", null), errors, prefix)
	_validate_effects(d.get("effects", []), errors, prefix, fe)

	var rng: Variant = d.get("range", null)
	if rng != null:
		if not rng is Dictionary:
			errors.append(prefix + "range deve essere Dictionary o assente")
		else:
			var f: String = str((rng as Dictionary).get("formula", ""))
			if f.is_empty():
				errors.append(prefix + "range.formula mancante")
			else:
				_validate_formula(f, errors, prefix + "range.formula: ", fe)


# ── Buff ──────────────────────────────────────────────────────────

static func _validate_buff(d: Dictionary, errors: Array[String], prefix: String, fe: Node) -> void:
	var arch: String = str(d.get("archetype", ""))
	if arch not in VALID_ARCHETYPES:
		errors.append(prefix + "archetype invalido: '%s'" % arch)

	var ul: int = int(d.get("unlock_level", 0))
	if ul not in BUFF_LEVELS:
		errors.append(prefix + "buff a unlock_level %d (atteso 3 o 6)" % ul)

	var cat: String = str(d.get("category", ""))
	if cat not in VALID_CATEGORIES:
		errors.append(prefix + "category invalida: '%s'" % cat)

	_require_string(d, "stack_group", errors, prefix)

	var sp: String = str(d.get("stacking_policy", ""))
	if sp not in VALID_STACKING_POLICIES:
		errors.append(prefix + "stacking_policy invalida: '%s'" % sp)

	if not d.has("priority"):
		errors.append(prefix + "priority mancante")

	if sp == "multiplicative_limited" and not d.has("max_multiplier"):
		errors.append(prefix + "stacking_policy 'multiplicative_limited' richiede max_multiplier")

	# [M10] Un buff con `handler` (custom_hook) usa lo script invece degli
	# effects: in quel caso `effects` è opzionale.
	if d.has("handler"):
		var h: Variant = d.get("handler", null)
		if not h is Dictionary or str((h as Dictionary).get("hook_id", "")).is_empty():
			errors.append(prefix + "handler presente ma senza hook_id valido")
		var raw_eff: Variant = d.get("effects", null)
		if raw_eff is Array and not (raw_eff as Array).is_empty():
			_validate_effects(raw_eff, errors, prefix, fe)
	else:
		_validate_effects(d.get("effects", []), errors, prefix, fe)


# ── Sotto-validatori ──────────────────────────────────────────────

static func _validate_cost(cost: Variant, errors: Array[String], prefix: String) -> void:
	if not cost is Dictionary:
		errors.append(prefix + "cost mancante o non Dictionary")
		return
	for k: String in (cost as Dictionary).keys():
		if k not in VALID_COST_KEYS:
			errors.append(prefix + "cost ha chiave non valida: '%s'" % k)
		elif int((cost as Dictionary)[k]) < 0:
			errors.append(prefix + "cost.%s negativo" % k)


static func _validate_cooldown(cd: Variant, errors: Array[String], prefix: String) -> void:
	if not cd is Dictionary:
		errors.append(prefix + "cooldown mancante o non Dictionary")
		return
	var d: Dictionary = cd as Dictionary
	var t: String = str(d.get("type", ""))
	if t not in VALID_COOLDOWN_TYPES:
		errors.append(prefix + "cooldown.type invalido: '%s'" % t)
	if int(d.get("value", 0)) < 0:
		errors.append(prefix + "cooldown.value negativo")
	if t == "turns":
		var tp: String = str(d.get("tick_policy", ""))
		if tp not in VALID_TICK_POLICIES:
			errors.append(prefix + "cooldown.tick_policy mancante o invalida: '%s'" % tp)


static func _validate_effects(effects: Variant, errors: Array[String], prefix: String, fe: Node) -> void:
	if not effects is Array:
		errors.append(prefix + "effects mancante o non Array")
		return
	var arr: Array = effects as Array
	if arr.is_empty():
		errors.append(prefix + "effects vuoto")
		return
	for i: int in range(arr.size()):
		var e: Variant = arr[i]
		if not e is Dictionary:
			errors.append(prefix + "effects[%d] non Dictionary" % i)
			continue
		var ed: Dictionary = e as Dictionary
		var etype: String  = str(ed.get("type", ""))
		var eprefix: String = prefix + "effects[%d]." % i
		if etype not in VALID_EFFECT_TYPES:
			errors.append(eprefix + "type invalido: '%s'" % etype)
			continue
		_scan_formulas(ed, errors, eprefix, fe)


# Cerca ricorsivamente campi `formula`, `condition` e `*_formula` dentro
# l'effect dict (incluso annidato in `data`/`modifier`) e li valida.
static func _scan_formulas(eff: Dictionary, errors: Array[String], prefix: String, fe: Node) -> void:
	for k: String in eff.keys():
		var v: Variant = eff[k]
		if (k == "formula" or k == "condition" or k.ends_with("_formula")) and v is String:
			_validate_formula(v as String, errors, prefix + k + ": ", fe)
		elif v is Dictionary:
			_scan_formulas(v as Dictionary, errors, prefix + k + ".", fe)


static func _validate_formula(formula: String, errors: Array[String], prefix: String, fe: Node) -> void:
	if fe == null:
		errors.append(prefix + "FormulaEvaluator non disponibile")
		return
	var result: Dictionary = fe.call("validate", formula) as Dictionary
	if not bool(result.get("ok", false)):
		errors.append(prefix + str(result.get("error", "formula invalida")))


static func _validate_implementation(d: Dictionary, errors: Array[String], prefix: String) -> void:
	var raw: Variant = d.get("implementation", null)
	if not raw is Dictionary:
		errors.append(prefix + "implementation mancante o non Dictionary")
		return
	var st: String = str((raw as Dictionary).get("status", ""))
	if st not in VALID_IMPL_STATUS:
		errors.append(prefix + "implementation.status invalido: '%s'" % st)


# ── Helper primitivi ──────────────────────────────────────────────

static func _require_string(d: Dictionary, key: String, errors: Array[String], prefix: String) -> void:
	var v: Variant = d.get(key, null)
	if not v is String or (v as String).is_empty():
		errors.append(prefix + "campo '%s' mancante o vuoto" % key)


static func _require_int(d: Dictionary, key: String, errors: Array[String], prefix: String) -> void:
	var v: Variant = d.get(key, null)
	if not (v is int or v is float):
		errors.append(prefix + "campo '%s' mancante o non numerico" % key)
