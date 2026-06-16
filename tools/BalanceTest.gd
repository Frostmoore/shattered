extends Node
# [balance B0] Harness headless di misura del bilanciamento (T1 + T3).
# Gira come SCENA (non -s) → autoload caricati. Vedi memory/balance_plan.md §4.
#   & Godot --headless --path . res://tools/balance_test.tscn
#   ... res://tools/balance_test.tscn -- --strict     → exit 1 se fuori banda (gate B1+)
#
# In B0 la modalità default è BASELINE: misura, scrive i CSV in tools/balance_report/
# e stampa il riepilogo; i fuori-banda sono ATTESI e documentati (è la fotografia).

const _Targets = preload("res://scripts/core/game_balance/BalanceTargets.gd")

const REPORT_DIR: String = "res://tools/balance_report"

var _strict: bool = false        # gate T1 (fasi B1/B2)
var _strict_all: bool = false    # gate T1+T3 (da B4 in poi)
var _fail_t1: bool = false
var _fail_t3: bool = false
var _fail_t5: bool = false
var _fail_t4: bool = false
var _full: bool = false          # --full: più seed per T4
var _metrics: Dictionary = {}    # [T6] metriche aggregate della run (per il golden check)


func _ready() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	_strict_all = args.has("--strict-all")
	_strict = _strict_all or args.has("--strict")
	DirAccess.make_dir_recursive_absolute(REPORT_DIR)
	print("\n", "=".repeat(100))
	var mode: String = "BASELINE (misura, fuori-banda attesi)"
	if _strict_all:
		mode = "STRICT-ALL (gate T1+T3+T5)"
	elif _strict:
		mode = "STRICT (gate T1+T5; T3 con --strict-all)"
	print("[BalanceTest] modalità %s" % mode)
	print("=".repeat(100))
	_full = args.has("--full")
	_t1_ttk_ttd_sweep()
	_t3_ability_budget()
	_t5_xp_pacing()
	_t4_completability()
	_write_summary()
	var golden_ok: bool = _golden_check() if args.has("--golden-check") else true
	var fail: bool = (_strict and (_fail_t1 or _fail_t5 or _fail_t4)) or (_strict_all and _fail_t3) or (not golden_ok)
	print("\n[BalanceTest] Done. Report in tools/balance_report/  GATE: %s" % ("FAIL" if fail else "PASS"))
	get_tree().quit(1 if fail else 0)


# ══ T1 — sweep TTK/TTD su tutti i nemici × tutti i livelli di zona × profili ══

func _t1_ttk_ttd_sweep() -> void:
	var enemies: Array = EnemyRegistry.get_all()
	if enemies.is_empty():
		push_error("[T1] EnemyRegistry vuoto")
		_fail_t1 = true
		return
	var csv: Array[String] = ["enemy,role,tier,level,profile,p_atk,p_def,p_hp,e_hp,e_atk,e_def,p_hit,e_hit,p_dmg,e_dmg,ttk,ttd,ttk_boss,v_ttk,v_ttd,v_hit,v_boss"]
	# contatori: profilo → {tot, ttk_ok, ttd_ok, hit_ok, boss_ok}
	var stats: Dictionary = {}
	# fuori-banda per fascia di livello (per il riepilogo della rottura A/B)
	var brackets: Dictionary = {}   # "1-10" → {tot, ttk_out, ttd_out}

	for e_v: Variant in enemies:
		var e: Dictionary = e_v as Dictionary
		var role: String = str(e.get("role", "soldier"))
		var zmin: int = int(e.get("zone_min_level", 1))
		var zmax: int = int(e.get("zone_max_level", zmin + 10))
		for L: int in range(zmin, zmax + 1):
			for model: String in _Targets.PLAYER_MODELS:
				var r: Dictionary = _simulate(e, L, model)
				if r.is_empty():
					continue
				var gate: bool = bool(r["gate"])
				var band: Array = _Targets.ttk_band(role)
				var v_ttk: String = _band_verdict(int(r["ttk"]), int(band[0]), int(band[1]))
				var v_ttd: String = _band_verdict(int(r["ttd"]), int(_Targets.TTD_BAND[0]), int(_Targets.TTD_BAND[1]))
				var v_hit: String = "ok"
				if float(r["p_hit"]) < float(_Targets.PLAYER_HIT_BAND[0]) or float(r["p_hit"]) > float(_Targets.PLAYER_HIT_BAND[1]) \
						or float(r["e_hit"]) < float(_Targets.ENEMY_HIT_BAND[0]) or float(r["e_hit"]) > float(_Targets.ENEMY_HIT_BAND[1]):
					v_hit = "out"
				var v_boss: String = _band_verdict(int(r["ttk_boss"]), int(_Targets.TTK_BOSS_BAND[0]), int(_Targets.TTK_BOSS_BAND[1]))
				csv.append("%s,%s,%d,%d,%s,%d,%d,%d,%d,%d,%d,%.2f,%.2f,%d,%d,%d,%d,%d,%s,%s,%s,%s" % [
					str(e["id"]), role, int(e.get("tier", 0)), L, model,
					int(r["p_atk"]), int(r["p_def"]), int(r["p_hp"]),
					int(r["e_hp"]), int(r["e_atk"]), int(r["e_def"]),
					float(r["p_hit"]), float(r["e_hit"]), int(r["p_dmg"]), int(r["e_dmg"]),
					int(r["ttk"]), int(r["ttd"]), int(r["ttk_boss"]), v_ttk, v_ttd, v_hit, v_boss])
				if not gate:
					continue   # eletto: informativo, niente contatori/gate
				if not stats.has(model):
					stats[model] = {"tot": 0, "ttk_ok": 0, "ttd_ok": 0, "hit_ok": 0, "boss_ok": 0}
				var s: Dictionary = stats[model]
				s["tot"] = int(s["tot"]) + 1
				if v_ttk == "ok": s["ttk_ok"] = int(s["ttk_ok"]) + 1
				if v_ttd == "ok": s["ttd_ok"] = int(s["ttd_ok"]) + 1
				if v_hit == "ok": s["hit_ok"] = int(s["hit_ok"]) + 1
				if v_boss == "ok": s["boss_ok"] = int(s["boss_ok"]) + 1
				# Gate: TTK su entrambi i primari; TTD solo sul modello standard
				# (caster glass by-data finché hp_bonus è morto → B3); HIT su entrambi;
				# BOSS solo sui ruoli che diventano boss di piano.
				var gate_fail: bool = (v_ttk != "ok") or (v_hit != "ok")
				if model == _Targets.TTD_GATE_MODEL and v_ttd != "ok":
					gate_fail = true
				if _Targets.BOSS_GATE_ROLES.has(role) and v_boss != "ok":
					gate_fail = true
				if gate_fail:
					_fail_t1 = true
				@warning_ignore("integer_division")
				var bk: String = "%d-%d" % [((L - 1) / 10) * 10 + 1, ((L - 1) / 10) * 10 + 10]
				if not brackets.has(bk):
					brackets[bk] = {"tot": 0, "ttk_out": 0, "ttd_out": 0}
				var b: Dictionary = brackets[bk]
				b["tot"] = int(b["tot"]) + 1
				if v_ttk != "ok": b["ttk_out"] = int(b["ttk_out"]) + 1
				# TTD nel riepilogo fasce: solo il modello che fa gate (il caster è
				# glass by-data → il suo TTD è informativo, non rumore nel report).
				if model == _Targets.TTD_GATE_MODEL and v_ttd != "ok":
					b["ttd_out"] = int(b["ttd_out"]) + 1

	_write_csv("ttk_sweep.csv", csv)
	print("\n── T1: TTK/TTD sweep (%d righe; gate = profili primari, eletto escluso) ──" % (csv.size() - 1))
	for model: String in stats:
		var s: Dictionary = stats[model]
		var tot: float = maxf(1.0, float(int(s["tot"])))
		print("  %-14s  in-banda: TTK %5.1f%%  TTD %5.1f%%  HIT %5.1f%%  BOSS %5.1f%%   (n=%d)" % [
			model, 100.0 * int(s["ttk_ok"]) / tot, 100.0 * int(s["ttd_ok"]) / tot,
			100.0 * int(s["hit_ok"]) / tot, 100.0 * int(s["boss_ok"]) / tot, int(s["tot"])])
		_metrics["t1_%s_ttk" % model] = float(int(s["ttk_ok"])) / tot
		_metrics["t1_%s_ttd" % model] = float(int(s["ttd_ok"])) / tot
		_metrics["t1_%s_hit" % model] = float(int(s["hit_ok"])) / tot
	var bkeys: Array = brackets.keys()
	bkeys.sort_custom(func(x: String, y: String) -> bool: return int(x.split("-")[0]) < int(y.split("-")[0]))
	print("  Fuori-banda per fascia (atteso in baseline: cresce col livello — rotture A/B):")
	for bk: String in bkeys:
		var b: Dictionary = brackets[bk]
		var tot: float = maxf(1.0, float(int(b["tot"])))
		print("    lv %-7s  TTK out %5.1f%%   TTD out %5.1f%%   (n=%d)" % [
			bk, 100.0 * int(b["ttk_out"]) / tot, 100.0 * int(b["ttd_out"]) / tot, int(b["tot"])])


## Replica le regole di gioco POST B1+B2: stat nemiche da BalanceTargets.enemy_stats
## (come Enemy._apply_runtime_stats), danno con mitigazione saturante (DamagePipeline),
## hit con gli ATTRIBUTI (CombatManager._calc_hit — il vecchio CombatSimulator usava
## erroneamente p_atk nel hit_stat).
func _simulate(e: Dictionary, L: int, model: String) -> Dictionary:
	var p: Dictionary = _Targets.player_expected(model, L)
	if p.is_empty():
		return {}
	var lf: float = BalanceCombat.level_factor(L)
	var role: String = str(e.get("role", "soldier"))
	var gen: Dictionary = _Targets.enemy_stats(role, L, str(e.get("id", "")))
	var e_hp: int = int(gen["hp"])
	var e_atk: int = int(gen["atk"])
	var e_def: int = int(gen["def"])
	var e_dex: int = int(gen["dex"])

	var p_dmg: int = maxi(1, floori(lf * float(int(p["attack"])) * BalanceCombat.mitigation(float(e_def)) / BalanceCombat.DAMAGE_K))
	var p_hit: float = clampf(BalanceCombat.BASE_HIT_CHANCE + (float(p["hit_stat"]) - float(e_dex)) * BalanceCombat.ACCURACY_K,
			BalanceCombat.MIN_HIT_CHANCE, BalanceCombat.MAX_HIT_CHANCE)
	var ttk: int = ceili(float(e_hp) / (p_hit * float(p_dmg)))

	var e_dmg: int = maxi(1, floori(lf * float(e_atk) * BalanceCombat.mitigation(float(int(p["defense"]))) / BalanceCombat.DAMAGE_K))
	var e_hit: float = clampf(BalanceCombat.BASE_HIT_CHANCE + (float(e_dex) - float(int(p["dex"]))) * BalanceCombat.ACCURACY_K,
			BalanceCombat.MIN_HIT_CHANCE, BalanceCombat.MAX_HIT_CHANCE)
	var ttd: int = ceili(float(int(p["hp"])) / (e_hit * float(e_dmg)))

	# Variante BOSS (mult mediani su hp/def; atk non serve al TTK del player)
	var b_hp: int = roundi(float(e_hp) * _Targets.BOSS_MED_HP)
	var b_def: int = maxi(0, roundi(float(e_def) * _Targets.BOSS_MED_DEF))
	var pb_dmg: int = maxi(1, floori(lf * float(int(p["attack"])) * BalanceCombat.mitigation(float(b_def)) / BalanceCombat.DAMAGE_K))
	var ttk_boss: int = ceili(float(b_hp) / (p_hit * float(pb_dmg)))

	return {
		"p_atk": int(p["attack"]), "p_def": int(p["defense"]), "p_hp": int(p["hp"]),
		"e_hp": e_hp, "e_atk": e_atk, "e_def": e_def,
		"p_hit": p_hit, "e_hit": e_hit, "p_dmg": p_dmg, "e_dmg": e_dmg,
		"ttk": ttk, "ttd": ttd, "ttk_boss": ttk_boss, "gate": bool(p["gate"]),
	}


# ══ T3 — budget abilità: danno in equivalenti attacco-base + costi vs pool ══

func _t3_ability_budget() -> void:
	var files: Array[String] = []
	_scan_json("res://data/abilities", files)
	if files.is_empty():
		push_error("[T3] nessun JSON abilità trovato")
		_fail_t3 = true
		return
	var csv: Array[String] = ["ability,class,tier,slot,unlock,char_lv,dmg_eq,dot_eq,aoe,budget,v_dmg,cost_res,cost_pct_unlock,cost_pct_end,v_cost"]
	var n_tot: int = 0
	var n_dmg_out: int = 0
	var n_cost_out: int = 0
	var n_noformula: int = 0

	for path: String in files:
		var data: Dictionary = _load_json(path)
		if data.is_empty() or str(data.get("kind", "ability")) != "ability":
			continue
		var cls: String = str(data.get("owner_class", ""))
		var cdata: Dictionary = ClassRegistry.get_class_data(cls)
		if cdata.is_empty():
			continue
		var tier: int = int(cdata.get("tier", 1))
		var unlock: int = clampi(int(data.get("unlock_level", 1)), 1, 10)
		var char_lv: int = (maxi(tier, 1) - 1) * 10 + unlock
		var ctx: Dictionary = _ctx_for_class(cdata, char_lv)
		var slot: String = str(data.get("slot_type", "normal"))

		# danno diretto + DoT (in equivalenti attacco-base del player modello)
		var dmg_total: float = 0.0
		var dot_total: float = 0.0
		var has_aoe: bool = false
		var has_dmg: bool = false
		for eff_v: Variant in (data.get("effects", []) as Array):
			if not (eff_v is Dictionary):
				continue
			var eff: Dictionary = eff_v as Dictionary
			match str(eff.get("type", "")):
				"damage":
					has_dmg = true
					dmg_total += FormulaEvaluator.evaluate(str(eff.get("formula", "0")), ctx)
					if eff.get("aoe", null) is Dictionary:
						has_aoe = true
				"status_apply":
					var sd: Dictionary = eff.get("data", {}) as Dictionary
					if sd.has("dmg_per_turn_formula"):
						has_dmg = true
						dot_total += FormulaEvaluator.evaluate(str(sd["dmg_per_turn_formula"]), ctx) \
								* float(eff.get("duration", 3))
					elif sd.has("dmg_per_turn"):
						has_dmg = true
						dot_total += float(sd["dmg_per_turn"]) * float(eff.get("duration", 3))
		# [B4] Denominatore = offesa ATTESA del modello di riferimento (la stessa su
		# cui sono calibrati i nemici): melee model per melee/ranged, caster model
		# (potenza-abilità) per magic. Misurare contro l'attacco base della classe
		# penalizzava i caster (denominatore minuscolo → 13× fasulli).
		var ct_ref: String = str(cdata.get("combat_type", "melee"))
		var ref_model: String = "caster_burst" if (ct_ref == "magic" or ct_ref == "caster") else "melee_bruiser"
		var ref_off: float = maxf(1.0, float(int(_Targets.player_expected(ref_model, char_lv)["attack"])))
		var dmg_eq: float = dmg_total / ref_off
		var dot_eq: float = dot_total / ref_off

		# budget per slot/cooldown
		var cd: Dictionary = data.get("cooldown", {}) as Dictionary
		var budget_key: String
		if slot == "ultimate":
			budget_key = "ultimate_combat" if str(cd.get("type", "")) == "per_combat" else "ultimate_long"
		else:
			budget_key = "normal_aoe" if has_aoe else "normal_single"
		var budget: float = float(_Targets.ABILITY_BUDGET[budget_key])
		var v_dmg: String = "ok"
		if has_dmg and (dmg_eq > budget or dot_eq > float(_Targets.ABILITY_BUDGET["dot_total"])):
			v_dmg = "over"
			n_dmg_out += 1
		if not has_dmg:
			n_noformula += 1

		# costi vs pool (a unlock e a fine classe = char_lv+9)
		var cost: Dictionary = data.get("cost", {}) as Dictionary
		var cost_res: String = ""
		var pct_unlock: float = -1.0
		var pct_end: float = -1.0
		for res: String in ["mp", "stamina", "hp"]:
			if cost.has(res):
				cost_res = res
				var pool_u: float = _pool_for(cdata, char_lv, res)
				var pool_e: float = _pool_for(cdata, mini(char_lv + 9, 60), res)
				pct_unlock = float(cost[res]) / maxf(1.0, pool_u)
				pct_end = float(cost[res]) / maxf(1.0, pool_e)
				break
		var v_cost: String = "ok"
		if cost_res != "" and pct_end >= 0.0 and pct_end < _Targets.MIN_COST_PCT:
			v_cost = "cheap"
			n_cost_out += 1

		n_tot += 1
		if v_dmg != "ok" or v_cost != "ok":
			_fail_t3 = true
		csv.append("%s,%s,%d,%s,%d,%d,%.2f,%.2f,%s,%.2f,%s,%s,%.3f,%.3f,%s" % [
			str(data.get("id", path.get_file())), cls, tier, slot, unlock, char_lv,
			dmg_eq, dot_eq, str(has_aoe), budget, v_dmg, cost_res, pct_unlock, pct_end, v_cost])

	_write_csv("abilities_budget.csv", csv)
	print("\n── T3: budget abilità (%d con danno valutato; %d senza formula danno = solo utility) ──" % [n_tot, n_noformula])
	print("  oltre budget danno: %d   costi sotto soglia (%.0f%% pool a fine classe): %d" % [
		n_dmg_out, _Targets.MIN_COST_PCT * 100.0, n_cost_out])
	_metrics["t3_dmg_over"] = n_dmg_out
	_metrics["t3_cost_under"] = n_cost_out


## Ctx FormulaEvaluator per una classe a char_lv: attributi reali da growth + equip atteso.
func _ctx_for_class(cdata: Dictionary, char_lv: int) -> Dictionary:
	var g: Dictionary = cdata.get("growth", {}) as Dictionary
	var a: Dictionary = {}
	for attr: String in ["str", "dex", "int", "vit", "wil"]:
		a[attr] = 5 + int(g.get(attr, 1)) * (char_lv - 1)
	var ct: String = str(cdata.get("combat_type", "melee"))
	var gear_model: String = "caster_burst" if (ct == "magic" or ct == "caster") else "melee_bruiser"
	var gm: Dictionary = _Targets.PLAYER_MODELS[gear_model]
	var gear_atk: int = roundi(float(gm["gear_atk_per_lv"]) * char_lv + float(gm["gear_atk_base"]))
	if char_lv > 10:
		gear_atk += _Targets.GEAR_AFFIX_ATK
	var max_hp: int = int(a["vit"]) * 5
	var max_mp: int = (int(a["int"]) + int(a["wil"])) * 2
	var max_st: int = (int(a["str"]) + int(a["dex"])) * 2
	return {
		"char_level": char_lv, "class_level": ((char_lv - 1) % 10) + 1,
		"strength": a["str"], "dexterity": a["dex"], "intelligence": a["int"],
		"vitality": a["vit"], "willpower": a["wil"],
		"attack": 2 + int(float(int(a["str"])) * 0.5) + gear_atk,
		"defense": int(float(int(a["vit"])) * 0.25),
		"max_hp": max_hp, "current_hp": max_hp, "missing_hp": 0, "hp_percent": 100.0,
		"max_mp": max_mp, "current_mp": max_mp, "missing_mp": 0, "mp_percent": 100.0,
		"max_stamina": max_st, "current_stamina": max_st, "missing_stamina": 0,
		# bersaglio tipico della fascia: soldier-ish scalato come i nemici reali
		"target_hp": roundi(15.0 * BalanceCombat.level_factor(char_lv) / BalanceCombat.level_factor(1)),
		"target_max_hp": roundi(15.0 * BalanceCombat.level_factor(char_lv) / BalanceCombat.level_factor(1)),
		"target_hp_percent": 100.0, "target_defense": 1 + int(float(char_lv) / 12.0),
	}


func _pool_for(cdata: Dictionary, char_lv: int, res: String) -> float:
	var g: Dictionary = cdata.get("growth", {}) as Dictionary
	var a: Dictionary = {}
	for attr: String in ["str", "dex", "int", "vit", "wil"]:
		a[attr] = 5 + int(g.get(attr, 1)) * (char_lv - 1)
	match res:
		"mp":      return float((int(a["int"]) + int(a["wil"])) * 2)
		"stamina": return float((int(a["str"]) + int(a["dex"])) * 2)
		"hp":      return float(int(a["vit"]) * 5)
	return 1.0


# ══ T5 — pacing XP: kill per tier + livelli per dungeon di fascia ══

func _t5_xp_pacing() -> void:
	print("\n── T5: pacing XP (xp_reward scalato lf(L)/lf(zone_min) — B5) ──")
	var enemies: Array = EnemyRegistry.get_all()
	for tier: int in range(1, 7):
		var lo: int = (tier - 1) * 10 + 1
		var mid: int = lo + 5
		# XP totale del tier (somma dei 10 livelli del bracket)
		var xp_tier: int = 0
		for L: int in range(lo, lo + 10):
			xp_tier += LevelSystem.xp_for_next_level(L)
		# XP medio per kill al centro-bracket: roster del tier al livello effettivo
		var xp_sum: float = 0.0
		var press_sum: float = 0.0
		var n: int = 0
		for e_v: Variant in enemies:
			var e: Dictionary = e_v as Dictionary
			if int(e.get("tier", 0)) != tier:
				continue
			var zmin: int = int(e.get("zone_min_level", 1))
			var zmax: int = int(e.get("zone_max_level", 50))
			var L_eff: int = clampi(mid + (tier - 3), zmin, zmax)
			xp_sum += roundf(float(int(e.get("xp_reward", 10))) \
					* BalanceCombat.level_factor(L_eff) / maxf(1.0, BalanceCombat.level_factor(zmin)))
			press_sum += float(int(e.get("pressure_cost", 10)))
			n += 1
		if n == 0:
			continue
		var avg_xp: float = xp_sum / float(n)
		var kills: float = float(xp_tier) / maxf(1.0, avg_xp)
		var band: Array = _Targets.KILLS_PER_TIER_BAND.get(tier, [40, 300]) as Array
		var v_k: String = _band_verdict(roundi(kills), int(band[0]), int(band[1]))

		# Livelli per dungeon di fascia: danger ≈ tier, 5 piani, budget reale.
		var budget: int = BalancePressure.total_budget(tier, 5)
		var n_enemies: float = float(budget) / maxf(1.0, press_sum / float(n))
		var xp_dungeon: float = n_enemies * avg_xp * 1.05   # ~boss bonus
		var gained: float = 0.0
		var L_cur: int = mid
		var pool: float = xp_dungeon
		while L_cur < 60:
			var need: int = LevelSystem.xp_for_next_level(L_cur)
			if pool < float(need):
				gained += pool / float(need)
				break
			pool -= float(need)
			gained += 1.0
			L_cur += 1
		var lv_band: Array = _Targets.DUNGEON_LEVELS_BAND
		var v_d: String = "ok"
		if gained < float(lv_band[0]) or gained > float(lv_band[1]):
			v_d = "out"
		if v_k != "ok" or v_d != "ok":
			_fail_t5 = true
		print("  T%d (lv %2d-%2d): xp_tier=%6d  xp/kill=%5.1f  kill/tier=%5.0f [%d-%d] %s   lv/dungeon=%.2f [%.1f-%.1f] %s" % [
			tier, lo, lo + 9, xp_tier, avg_xp, kills, int(band[0]), int(band[1]), v_k,
			gained, float(lv_band[0]), float(lv_band[1]), v_d])
		_metrics["t5_t%d_kills" % tier] = kills
		_metrics["t5_t%d_lvdun" % tier] = gained


# ══ T4 — completabilità dungeon (Monte Carlo) ══
# Modello di traversata: 5 piani, budget pressure REALE (danger), incontri col
# roster di zona (stat dal generatore), scambio colpi stocastico col player
# modello (offesa ×T4_OFFENSE_MULT per le abilità), cure = 2 garantite/piano +
# drop (T4_HEAL_DROP_RATE/kill) + scorta iniziale (2) + falò 50% pre-boss.
# Boss = nemico più forte × mult mediani sull'ultimo piano.

const _T4_FASCE: Array = [1, 10, 20, 30, 40, 50, 60]
const _T4_HEALS: Dictionary = {   # livello → [flat, pct] (cure ibride B3 di fascia)
	1: [10, 5], 4: [15, 10], 10: [18, 20], 20: [25, 30], 35: [40, 45],
}


func _t4_completability() -> void:
	var n_seeds: int = 400 if _full else 150
	print("\n── T4: completabilità dungeon (Monte Carlo %d seed/cella; gate = danger MEDIANO della fascia) ──" % n_seeds)
	var csv: Array[String] = ["level,danger,gate,p_complete_with,p_complete_no_cons,p_softlock"]
	for L: int in _T4_FASCE:
		var d_med: int = _median_danger(L)
		for d: int in [d_med, mini(d_med + 1, 6)]:
			var gate: bool = (d == d_med)
			if not gate and d == d_med:
				continue
			@warning_ignore("integer_division")
			var n: int = n_seeds if gate else maxi(40, n_seeds / 3)
			var r_with: float = _t4_sim(L, d, n, true)["complete"]
			var sim_no: Dictionary = _t4_sim(L, d, n, false)
			var r_no: float = sim_no["complete"]
			var r_soft: float = float(_t4_sim(L, d, n, true)["softlock"])
			# [decisione utente §6.6] gate = cure+softlock; il no-cons è INFORMATIVO
			# (il boss è il "check delle pozioni": le cure sono strumenti trovabili).
			var v: String = "ok"
			if gate and (r_with < _Targets.COMPLETE_P_MEDIAN or r_soft > _Targets.SOFTLOCK_P_MAX):
				v = "FAIL"
				_fail_t4 = true
			print("  lv%2d danger %d%s: P(boss|cure)=%5.2f [≥%.2f]  P(boss|no-cons)=%5.2f [info]  P(softlock)=%5.2f [≤%.2f]  %s" % [
				L, d, " (gate)" if gate else "       ", r_with, _Targets.COMPLETE_P_MEDIAN,
				r_no, r_soft, _Targets.SOFTLOCK_P_MAX, v])
			csv.append("%d,%d,%s,%.3f,%.3f,%.3f" % [L, d, str(gate), r_with, r_no, r_soft])
			if gate:
				_metrics["t4_lv%d_with" % L] = r_with
				_metrics["t4_lv%d_nocons" % L] = r_no
	_write_csv("t4_completability.csv", csv)


## Una cella Monte Carlo: n run di un dungeon (danger, 5 piani) al livello L.
func _t4_sim(L: int, danger: int, n: int, use_cons: bool) -> Dictionary:
	var p: Dictionary = _Targets.player_expected("melee_bruiser", L)
	var p_maxhp: int = int(p["hp"])
	var lf: float = BalanceCombat.level_factor(L)
	# roster di zona: precompute scontro vs player modello
	var roster: Array = []
	for e_v: Variant in EnemyRegistry.get_all():
		var e: Dictionary = e_v as Dictionary
		var zmin: int = int(e.get("zone_min_level", 1))
		var zmax: int = int(e.get("zone_max_level", 50))
		if zmin > L + 1 or L > zmax + 3:
			continue
		var e_lv: int = clampi(L + (int(e.get("tier", 3)) - 3), zmin, zmax)
		var g: Dictionary = _Targets.enemy_stats(str(e.get("role", "soldier")), e_lv, str(e.get("id", "")))
		var elf: float = BalanceCombat.level_factor(e_lv)
		var p_dmg: int = maxi(1, floori(lf * float(int(p["attack"])) * _Targets.T4_OFFENSE_MULT \
				* BalanceCombat.mitigation(float(int(g["def"]))) / BalanceCombat.DAMAGE_K))
		var p_hit: float = clampf(BalanceCombat.BASE_HIT_CHANCE + (float(p["hit_stat"]) - float(int(g["dex"]))) * BalanceCombat.ACCURACY_K,
				BalanceCombat.MIN_HIT_CHANCE, BalanceCombat.MAX_HIT_CHANCE)
		var e_dmg: int = maxi(1, floori(elf * float(int(g["atk"])) * BalanceCombat.mitigation(float(int(p["defense"]))) / BalanceCombat.DAMAGE_K))
		var e_hit: float = clampf(BalanceCombat.BASE_HIT_CHANCE + (float(int(g["dex"])) - float(int(p["dex"]))) * BalanceCombat.ACCURACY_K,
				BalanceCombat.MIN_HIT_CHANCE, BalanceCombat.MAX_HIT_CHANCE)
		roster.append({"hp": int(g["hp"]), "p_dmg": p_dmg, "p_hit": p_hit, "e_dmg": e_dmg, "e_hit": e_hit,
				"id": str(e.get("id", "")), "press": maxi(1, int(e.get("pressure_cost", 10))),
				"weight": maxi(1, int(e.get("spawn_weight", 50))),
				"fmin": int(e.get("min_floor", 1)), "fmax": int(e.get("max_floor", 99))})
	if roster.is_empty():
		return {"complete": 1.0, "softlock": 0.0}
	if OS.get_cmdline_user_args().has("--t4-debug") and use_cons:
		for r: Dictionary in roster:
			print("      roster L%d: %-16s hp=%3d p_dmg=%2d e_dmg=%2d e_hit=%.2f press=%d w=%d floor %d-%d" % [
				L, str(r["id"]), int(r["hp"]), int(r["p_dmg"]), int(r["e_dmg"]), float(r["e_hit"]),
				int(r["press"]), int(r["weight"]), int(r["fmin"]), int(r["fmax"])])
	# heal di fascia
	var heal_flat: int = 10
	var heal_pct: int = 5
	for thr: int in [1, 4, 10, 20, 35]:
		if L >= thr:
			heal_flat = int((_T4_HEALS[thr] as Array)[0])
			heal_pct = int((_T4_HEALS[thr] as Array)[1])
	var heal_amount: int = heal_flat + roundi(float(heal_pct) * 0.01 * float(p_maxhp))

	var rng := RandomNumberGenerator.new()
	var completes: int = 0
	var softlocks: int = 0
	var dbg_fights: int = 0
	var dbg_pot_used: int = 0
	var dbg_death_floor: int = 0
	var dbg_intake: int = 0
	for s: int in n:
		rng.seed = hash("t4|%d|%d|%s|%d" % [L, danger, str(use_cons), s])
		var budgets: Array[int] = BalancePressure.floor_budgets(BalancePressure.total_budget(danger, 5), 5, "rising", rng)
		var hp: int = p_maxhp
		var potions: int = 2 if use_cons else 0
		var dead: bool = false
		var was_softlock: bool = false
		for f: int in 5:
			if use_cons:
				potions += 2   # cure garantite per piano (B6)
			# [fix modello] incontri come EnemyPlacer: pick pesato per spawn_weight tra
			# i nemici ammessi al piano (min/max_floor); ogni fight CONSUMA il proprio
			# pressure_cost dal budget → i nemici grossi sono rari, non 1-su-N.
			var fb: int = budgets[f]
			while fb > 0:
				var pool: Array = []
				var wtot: int = 0
				for r_v: Variant in roster:
					var r: Dictionary = r_v as Dictionary
					if int(r["fmin"]) <= f + 1 and f + 1 <= int(r["fmax"]):
						pool.append(r)
						wtot += int(r["weight"])
				if pool.is_empty():
					pool = roster
					wtot = 0
					for r_v: Variant in roster:
						wtot += int((r_v as Dictionary)["weight"])
				var roll: int = rng.randi_range(0, maxi(0, wtot - 1))
				var en: Dictionary = pool[0]
				var acc: int = 0
				for r_v: Variant in pool:
					acc += int((r_v as Dictionary)["weight"])
					if roll < acc:
						en = r_v as Dictionary
						break
				fb -= int(en["press"])
				var is_boss: bool = (f == 4 and fb <= 0)
				# [fix modello] FUGA (meccanica reale: flee_attempt): il player valuta la
				# minaccia e EVITA i fight insostenibili (coda pesante del roster) pagando
				# ~1.5 colpi di disingaggio. Il boss non si può fuggire.
				if not is_boss:
					var est_rounds: float = ceilf(float(int(en["hp"])) / float(int(en["p_dmg"]))) / float(en["p_hit"])
					var est_intake: float = est_rounds * float(en["e_hit"]) * float(int(en["e_dmg"]))
					var reserves: float = float(hp) + float(potions) * float(heal_amount) * 0.8
					# fuggi i fight "non economici" (>45% dei max hp: preserva le pozioni
					# per i picchi forzati e il boss) o insostenibili con le riserve.
					if est_intake > 0.45 * float(p_maxhp) or est_intake > 0.7 * reserves:
						hp -= roundi(float(en["e_hit"]) * float(int(en["e_dmg"])) * 1.5)
						if hp <= 0:
							dead = true
							was_softlock = use_cons and potions == 0
							break
						hp = mini(p_maxhp, hp + roundi(_Targets.REGEN_HP_PCT_TURN * float(_Targets.T4_TURNS_BETWEEN) * float(p_maxhp)))
						continue
				var e_hp: int = roundi(float(int(en["hp"])) * (_Targets.BOSS_MED_HP if is_boss else 1.0))
				var e_dmg: int = roundi(float(int(en["e_dmg"])) * (_Targets.BOSS_MED_ATK if is_boss else 1.0))
				while true:
					if rng.randf() < float(en["p_hit"]):
						e_hp -= int(en["p_dmg"])
					if e_hp <= 0:
						break
					if rng.randf() < float(en["e_hit"]):
						hp -= e_dmg
						dbg_intake += e_dmg
					if hp <= 0 and use_cons and potions > 0:
						potions -= 1
						dbg_pot_used += 1
						hp = mini(p_maxhp, maxi(1, hp) + heal_amount)
					elif use_cons and potions > 0 and float(hp) < _Targets.T4_HEAL_AT * float(p_maxhp):
						potions -= 1
						dbg_pot_used += 1
						hp = mini(p_maxhp, hp + heal_amount)
					if hp <= 0:
						dead = true
						was_softlock = use_cons and potions == 0
						break
				dbg_fights += 1
				if dead:
					break
				if use_cons and rng.randf() < _Targets.T4_HEAL_DROP_RATE:
					potions += 1
				# [B6] rigenerazione fuori combat tra un fight e l'altro; sotto il 60%
				# il player RIPOSA (regen illimitata: costa solo tempo → ~90%).
				if hp < roundi(0.6 * float(p_maxhp)):
					hp = roundi(0.9 * float(p_maxhp))
				else:
					hp = mini(p_maxhp, hp + roundi(_Targets.REGEN_HP_PCT_TURN * float(_Targets.T4_TURNS_BETWEEN) * float(p_maxhp)))
			if dead:
				break
			if f == 3:   # falò pre-boss: +50% (B6) + riposo → si entra dal boss PIENI
				hp = p_maxhp
		if not dead:
			completes += 1
		elif was_softlock:
			softlocks += 1
		if dead:
			dbg_death_floor += 1
	if OS.get_cmdline_user_args().has("--t4-debug"):
		print("    [dbg L%d d%d cons=%s] fight/run=%.1f  pozioni usate/run=%.1f  intake/run=%.0f (=%.1f×hp)  morti=%d/%d" % [
			L, danger, str(use_cons), float(dbg_fights) / float(n), float(dbg_pot_used) / float(n),
			float(dbg_intake) / float(n), float(dbg_intake) / float(n) / float(p_maxhp), dbg_death_floor, n])
	return {"complete": float(completes) / float(n), "softlock": float(softlocks) / float(n)}


## Danger MEDIANO rollato alla fascia L (interpolazione delle tabelle BalanceEnemy).
func _median_danger(L: int) -> int:
	var levels: Array = BalanceEnemy.BALANCE_LEVELS
	var table: Array = BalanceEnemy.DANGER_RATING_WEIGHTS
	var col_a: int = levels.size() - 1
	var col_b: int = col_a
	var t: float = 0.0
	if L < int(levels[levels.size() - 1]):
		for i: int in range(levels.size() - 1):
			if L <= int(levels[i + 1]):
				col_a = i
				col_b = i + 1
				t = float(L - int(levels[i])) / float(int(levels[i + 1]) - int(levels[i]))
				break
	var weights: Array[float] = []
	var total: float = 0.0
	for row: Variant in table:
		var r: Array = row as Array
		var w: float = lerpf(float(int(r[col_a])), float(int(r[col_b])), t)
		weights.append(w)
		total += w
	var acc: float = 0.0
	for i: int in weights.size():
		acc += weights[i]
		if acc >= total * 0.5:
			return i + 1
	return 3


# ══ T6 — summary + golden check ══

func _write_summary() -> void:
	var fa: FileAccess = FileAccess.open(REPORT_DIR + "/summary.json", FileAccess.WRITE)
	if fa == null:
		return
	fa.store_string(JSON.stringify(_metrics, "\t"))
	fa.close()
	print("\n  → %s/summary.json (%d metriche)" % [REPORT_DIR, _metrics.size()])


## [T6] Confronta le metriche correnti col golden (tolleranza ±10% relativa,
## floor assoluto 0.02). Aggiornare il golden = decisione esplicita di design:
##   copia tools/balance_report/summary.json → tools/balance_report/golden/summary.json
func _golden_check() -> bool:
	var fa: FileAccess = FileAccess.open(REPORT_DIR + "/golden/summary.json", FileAccess.READ)
	if fa == null:
		print("\n[T6] nessun golden (%s/golden/summary.json) — check saltato" % REPORT_DIR)
		return true
	var golden_v: Variant = JSON.parse_string(fa.get_as_text())
	fa.close()
	if not (golden_v is Dictionary):
		return true
	var golden: Dictionary = golden_v as Dictionary
	var drift: int = 0
	for k: String in golden:
		if not _metrics.has(k):
			print("  [T6] metrica mancante: %s" % k)
			drift += 1
			continue
		var g: float = float(golden[k])
		var c: float = float(_metrics[k])
		var tol: float = maxf(absf(g) * 0.10, 0.02)
		if absf(c - g) > tol:
			print("  [T6] DRIFT %s: golden=%.3f → corrente=%.3f (tol ±%.3f)" % [k, g, c, tol])
			drift += 1
	print("\n[T6] golden check: %s (%d drift)" % ["PASS" if drift == 0 else "FAIL", drift])
	return drift == 0


# ══ helper ══

func _band_verdict(v: int, lo: int, hi: int) -> String:
	if v < lo:
		return "easy"
	if v > hi:
		return "hard"
	return "ok"


func _scan_json(dir_path: String, out: Array[String]) -> void:
	var dir: DirAccess = DirAccess.open(dir_path)
	if dir == null:
		return
	dir.list_dir_begin()
	var f: String = dir.get_next()
	while f != "":
		var full: String = dir_path + "/" + f
		if dir.current_is_dir():
			if not f.begins_with("."):
				_scan_json(full, out)
		elif f.ends_with(".json"):
			out.append(full)
		f = dir.get_next()
	dir.list_dir_end()


func _load_json(path: String) -> Dictionary:
	var fa: FileAccess = FileAccess.open(path, FileAccess.READ)
	if fa == null:
		return {}
	var parsed: Variant = JSON.parse_string(fa.get_as_text())
	return parsed as Dictionary if parsed is Dictionary else {}


func _write_csv(fname: String, rows: Array[String]) -> void:
	var fa: FileAccess = FileAccess.open(REPORT_DIR + "/" + fname, FileAccess.WRITE)
	if fa == null:
		push_error("[BalanceTest] impossibile scrivere " + fname)
		return
	for r: String in rows:
		fa.store_line(r)
	fa.close()
	print("  → %s/%s (%d righe)" % [REPORT_DIR, fname, rows.size() - 1])
