extends Node

# FormulaEvaluator: valuta formule whitelisted per il sistema abilità (M1a).
#
# Approccio: usa la classe Expression di Godot, ma applica un layer di
# whitelist su variabili e funzioni per evitare accessi a Engine, OS,
# autoload, scene tree. Niente eval libero.
#
# - preprocess(): espande alias (dex → dexterity, hp → current_hp, ecc.)
# - validate():   verifica sintassi + whitelist identifier (load time)
# - evaluate():   valuta con ctx (runtime)
# - make_ctx_from_gamestate(): helper per costruire la ctx standard
#
# Le funzioni stocastiche chance()/rand_range() sono esposte via
# _FormulaContext (inner class) passata a Expression come base_instance.

const VAR_ALIASES := {
	"dex":    "dexterity",
	"wil":    "willpower",
	"vit":    "vitality",
	"hp":     "current_hp",
	"mp":     "current_mp",
	"st":     "current_stamina",
	"max_st": "max_stamina",
}

# Nota: gli alias "str" e "int" collidono con i cast built-in str()/int() di
# Expression e non sono supportati. Usare "strength" e "intelligence".

const WHITELISTED_VARS := [
	"char_level", "class_level",
	"attack", "defense",
	"magic",   # [balance B3] potere magico: int/2 + magic_bonus equip (per le formule B4+)
	"strength", "dexterity", "intelligence", "willpower", "vitality",
	"max_hp", "current_hp", "missing_hp", "hp_percent",
	"max_mp", "current_mp", "missing_mp", "mp_percent",
	"max_stamina", "current_stamina", "missing_stamina",
	"target_hp", "target_max_hp", "target_hp_percent", "target_defense",
]

const WHITELISTED_FUNCS := [
	"min", "max", "floor", "ceil", "round", "clamp", "abs",
	"chance", "rand_range",
]

const KEYWORD_CONSTANTS := ["PI", "TAU", "INF", "NAN", "true", "false"]


var _alias_regexes: Array         = []
var _ident_regex:   RegEx
var _context:       _FormulaContext


func _ready() -> void:
	_ident_regex = RegEx.new()
	_ident_regex.compile("[A-Za-z_][A-Za-z0-9_]*")

	for alias: String in VAR_ALIASES:
		var r: RegEx = RegEx.new()
		r.compile("\\b" + alias + "\\b")
		_alias_regexes.append({"regex": r, "replacement": VAR_ALIASES[alias]})

	_context = _FormulaContext.new()


# ── API pubblica ──────────────────────────────────────────────────

# Espande alias nella formula (dex → dexterity, ecc.).
func preprocess(formula: String) -> String:
	var result: String = formula
	for pair: Dictionary in _alias_regexes:
		var r: RegEx = pair["regex"]
		result = r.sub(result, pair["replacement"], true)
	return result


# Estrae tutti gli identifier presenti nella formula (post-preprocessing).
func extract_identifiers(formula: String) -> Array[String]:
	var matches: Array = _ident_regex.search_all(formula)
	var result: Array[String] = []
	for m: RegExMatch in matches:
		result.append(m.get_string())
	return result


# Verifica sintassi e whitelist. Ritorna { ok, error, identifiers }.
func validate(formula: String) -> Dictionary:
	if formula.strip_edges().is_empty():
		return {"ok": false, "error": "formula vuota", "identifiers": []}

	var pre: String = preprocess(formula)
	var idents: Array[String] = extract_identifiers(pre)

	for ident: String in idents:
		if ident in WHITELISTED_VARS:
			continue
		if ident in WHITELISTED_FUNCS:
			continue
		if ident in KEYWORD_CONSTANTS:
			continue
		return {
			"ok": false,
			"error": "identifier non whitelistato '%s' in '%s'" % [ident, formula],
			"identifiers": idents,
		}

	var expr: Expression = Expression.new()
	var err: int = expr.parse(pre, WHITELISTED_VARS)
	if err != OK:
		return {
			"ok": false,
			"error": "parse error '%s' in '%s'" % [expr.get_error_text(), formula],
			"identifiers": idents,
		}

	return {"ok": true, "error": "", "identifiers": idents}


# Valuta la formula con la ctx fornita. Ritorna 0.0 se invalida.
func evaluate(formula: String, ctx: Dictionary) -> float:
	if formula.strip_edges().is_empty():
		return 0.0

	var pre: String = preprocess(formula)
	var expr: Expression = Expression.new()
	var err: int = expr.parse(pre, WHITELISTED_VARS)
	if err != OK:
		push_error("FormulaEvaluator: parse error in '%s': %s" % [formula, expr.get_error_text()])
		return 0.0

	var values: Array = []
	for var_name: String in WHITELISTED_VARS:
		values.append(float(ctx.get(var_name, 0)))

	var result: Variant = expr.execute(values, _context, false)
	if expr.has_execute_failed():
		push_error("FormulaEvaluator: execute failed for '%s'" % formula)
		return 0.0

	if result is bool:
		return 1.0 if (result as bool) else 0.0
	return float(result)


# Helper: costruisce una ctx standard leggendo GameState.
# `target` opzionale per popolare le variabili target_*.
func make_ctx_from_gamestate(target: Dictionary = {}) -> Dictionary:
	var ctx: Dictionary = {}
	for v: String in WHITELISTED_VARS:
		ctx[v] = 0

	var gs: Node = get_node_or_null("/root/GameState")
	if gs == null:
		return ctx

	ctx["char_level"]  = int(gs.get("level"))
	ctx["class_level"] = int(gs.get("class_level"))

	var stats_v: Variant = gs.get("player_stats")
	if stats_v is Dictionary:
		var stats: Dictionary = stats_v as Dictionary
		ctx["attack"]          = int(stats.get("attack", 0))
		ctx["defense"]         = int(stats.get("defense", 0))
		ctx["max_hp"]          = int(stats.get("max_hp", 0))
		ctx["current_hp"]      = int(stats.get("hp", 0))
		ctx["max_mp"]          = int(stats.get("max_mp", 0))
		ctx["current_mp"]      = int(stats.get("mp", 0))
		ctx["max_stamina"]     = int(stats.get("max_stamina", 0))
		ctx["current_stamina"] = int(stats.get("stamina", 0))
		ctx["missing_hp"]      = int(ctx["max_hp"]) - int(ctx["current_hp"])
		ctx["missing_mp"]      = int(ctx["max_mp"]) - int(ctx["current_mp"])
		ctx["missing_stamina"] = int(ctx["max_stamina"]) - int(ctx["current_stamina"])
		ctx["hp_percent"]      = float(ctx["current_hp"]) / maxf(1.0, float(ctx["max_hp"])) * 100.0
		ctx["mp_percent"]      = float(ctx["current_mp"]) / maxf(1.0, float(ctx["max_mp"])) * 100.0

	var attrs_v: Variant = gs.get("effective_attributes")
	if attrs_v is Dictionary:
		var attrs: Dictionary = attrs_v as Dictionary
		ctx["strength"]     = int(attrs.get("str", 0))
		ctx["dexterity"]    = int(attrs.get("dex", 0))
		ctx["intelligence"] = int(attrs.get("int", 0))
		ctx["willpower"]    = int(attrs.get("wil", 0))
		ctx["vitality"]     = int(attrs.get("vit", 0))
		# [balance B3] potere magico = int/2 + magic_bonus dall'equip (parallelo di
		# attack = 2+str/2+arma). Usato dalle formule abilità da B4 in poi.
		var eq: Node = get_node_or_null("/root/Equipment")
		var mb: int = int(eq.call("get_stat_total", "magic_bonus")) if eq != null else 0
		ctx["magic"] = int(float(int(attrs.get("int", 0))) * 0.5) + mb

	if not target.is_empty():
		ctx["target_hp"]      = int(target.get("hp", 0))
		ctx["target_max_hp"]  = int(target.get("max_hp", 0))
		ctx["target_defense"] = int(target.get("defense", 0))
		ctx["target_hp_percent"] = float(ctx["target_hp"]) / maxf(1.0, float(ctx["target_max_hp"])) * 100.0

	return ctx


# ──────────────────────────────────────────────────────────────────
# Inner class: oggetto passato come base_instance a Expression per
# esporre chance() / rand_range(). Sandbox stretto: nessun altro metodo
# pubblico.
# ──────────────────────────────────────────────────────────────────
class _FormulaContext extends RefCounted:
	func chance(p: float) -> float:
		return 1.0 if randf() < float(p) else 0.0

	func rand_range(lo: float, hi: float) -> int:
		return randi_range(int(lo), int(hi))
