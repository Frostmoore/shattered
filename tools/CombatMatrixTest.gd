extends Node
# [balance] MATRICE DI COMBATTIMENTO REALE — incroci classi × livelli × nemici × equip.
# Gira come SCENA (autoload caricati):
#   & Godot --headless --path . res://tools/combat_matrix_test.tscn
#   ... res://tools/combat_matrix_test.tscn -- --quick      → 1 ripetizione, solo livello centrale
#   ... res://tools/combat_matrix_test.tscn -- --class=mago → filtra una classe
#
# "Combattimento VERO": usa la pipeline REALE (DamagePipeline.execute con mitigazione,
# crit, elementali, buff v5, hook ClassRuntime), la hit REALE (CombatManager._calc_hit
# sugli attributi), le classi REALI (GameState.apply_class → unlock buff passivi v5),
# l'equip REALE (Equipment.equip su item di ItemDB, con stat B3 vive) e i nemici REALI
# (BalanceTargets.enemy_stats, come in-game). NON simulato: scambio di colpi turn-based
# con RNG seedato per cella → riproducibile.
#
# Limiti (v1, documentati): attacchi base soltanto (niente cast di abilità attive /
# consumabili in combat); 1v1 (niente gruppi); nessun posizionamento/LOS.
# Output: tools/balance_report/combat_matrix.csv + riepilogo a console.

const _Targets = preload("res://scripts/core/game_balance/BalanceTargets.gd")
const _DamageCtx = preload("res://scripts/combat/DamageContext.gd")

const REPORT_DIR: String = "res://tools/balance_report"
const MAX_ROUNDS: int = 300   # oltre = "draw" (es. divinità, danno cap 1)
const REPS: int = 3

var _quick: bool = false
var _class_filter: String = ""


func _ready() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	_quick = args.has("--quick")
	for a: String in args:
		if a.begins_with("--class="):
			_class_filter = a.trim_prefix("--class=")
	DirAccess.make_dir_recursive_absolute(REPORT_DIR)
	print("\n", "=".repeat(100))
	print("[CombatMatrix] combattimenti reali — classi × livelli × nemici × equip%s" % (" (QUICK)" if _quick else ""))
	print("=".repeat(100))
	_run_matrix()
	get_tree().quit(0)


func _run_matrix() -> void:
	var classes: Array = _load_classes()
	var enemies: Array = EnemyRegistry.get_all()
	var reps: int = 1 if _quick else REPS
	var csv: Array[String] = ["class,tier,combat_type,level,gear,enemy,role,enemy_level,reps,wins,draws,avg_rounds,avg_hp_left_pct"]
	var summary: Dictionary = {}   # "tier|gear" → {fights, wins}
	var anomalies: Array[String] = []
	var cells: int = 0
	var t0: int = Time.get_ticks_msec()

	for cdata_v: Variant in classes:
		var cdata: Dictionary = cdata_v as Dictionary
		var cid: String = str(cdata["id"])
		if _class_filter != "" and cid != _class_filter:
			continue
		var tier: int = int(cdata.get("tier", 1))
		var lv_lo: int = (maxi(tier, 1) - 1) * 10 + 1
		var levels: Array[int] = []
		if _quick:
			levels.append(lv_lo + 5)
		else:
			levels.append_array([lv_lo, lv_lo + 5, lv_lo + 9])

		for L: int in levels:
			for gear: String in ["none", "full"]:
				_setup_player_state(cdata, L, gear)
				for e_v: Variant in enemies:
					var e: Dictionary = e_v as Dictionary
					var zmin: int = int(e.get("zone_min_level", 1))
					var zmax: int = int(e.get("zone_max_level", 50))
					var e_lv: int = clampi(L + (int(e.get("tier", 3)) - 3), zmin, zmax)
					# salta i matchup fuori fascia: se la zona del nemico inizia sopra il
					# player (il clamp lo porterebbe a un livello che in game non incontri)
					# o se il player ha superato la zona da un pezzo.
					if zmin > L + 1 or L > zmax + 3 or absi(e_lv - L) > 4:
						continue
					var wins: int = 0
					var draws: int = 0
					var rounds_sum: int = 0
					var hp_left_sum: float = 0.0
					for rep: int in reps:
						seed(hash("%s|%d|%s|%s|%d" % [cid, L, gear, str(e["id"]), rep]))
						var r: Dictionary = _fight(e, e_lv)
						if str(r["outcome"]) == "win":
							wins += 1
							hp_left_sum += float(r["hp_left_pct"])
						elif str(r["outcome"]) == "draw":
							draws += 1
						rounds_sum += int(r["rounds"])
					cells += 1
					csv.append("%s,%d,%s,%d,%s,%s,%s,%d,%d,%d,%d,%.1f,%.1f" % [
						cid, tier, str(cdata.get("combat_type", "melee")), L, gear,
						str(e["id"]), str(e.get("role", "")), e_lv, reps, wins, draws,
						float(rounds_sum) / float(reps),
						hp_left_sum / maxf(1.0, float(wins)) * 100.0])
					var sk: String = "T%d|%s" % [tier, gear]
					if not summary.has(sk):
						summary[sk] = {"fights": 0, "wins": 0}
					summary[sk]["fights"] = int(summary[sk]["fights"]) + reps
					summary[sk]["wins"] = int(summary[sk]["wins"]) + wins
					if gear == "full" and wins == 0 and draws == 0:
						anomalies.append("  IMPOSSIBILE: %s lv%d (full) vs %s lv%d — 0 vittorie" % [cid, L, str(e["id"]), e_lv])
					elif gear == "none" and wins == reps and hp_left_sum / maxf(1.0, float(wins)) > 0.97:
						anomalies.append("  TROPPO FACILE: %s lv%d (none) vs %s lv%d — mai toccato" % [cid, L, str(e["id"]), e_lv])

	var fa: FileAccess = FileAccess.open(REPORT_DIR + "/combat_matrix.csv", FileAccess.WRITE)
	for row: String in csv:
		fa.store_line(row)
	fa.close()
	print("\n  → %s/combat_matrix.csv (%d celle, %.1f s)" % [REPORT_DIR, cells, float(Time.get_ticks_msec() - t0) / 1000.0])

	print("\n── Win-rate per tier × equip (attacchi base, 1v1):")
	var keys: Array = summary.keys()
	keys.sort()
	for k: String in keys:
		var s: Dictionary = summary[k]
		print("    %-10s  %5.1f%%  (%d fight)" % [k, 100.0 * int(s["wins"]) / maxf(1.0, float(int(s["fights"]))), int(s["fights"])])
	print("\n── Anomalie (%d):" % anomalies.size())
	for a: String in anomalies.slice(0, 25):
		print(a)
	if anomalies.size() > 25:
		print("  ... e altre %d (vedi CSV)" % (anomalies.size() - 25))


# ── un combattimento reale 1v1 ────────────────────────────────────────────────

func _fight(e_data: Dictionary, e_lv: int) -> Dictionary:
	var p: Entity = _make_player_entity()
	var e: Entity = _make_enemy_entity(e_data, e_lv)
	var rounds: int = 0
	var outcome: String = "draw"
	while rounds < MAX_ROUNDS:
		rounds += 1
		_strike(p, e)
		if e.is_dead or e.hp <= 0:
			outcome = "win"
			break
		_strike(e, p)
		if p.is_dead or p.hp <= 0:
			outcome = "loss"
			break
	var hp_left: float = float(p.hp) / maxf(1.0, float(p.max_hp))
	var result: Dictionary = {"outcome": outcome, "rounds": rounds, "hp_left_pct": hp_left}
	if is_instance_valid(p): p.free()
	if is_instance_valid(e): e.free()
	return result


func _strike(attacker: Entity, defender: Entity) -> void:
	# Hit REALE (CombatManager._calc_hit: attributi player / dex nemica).
	var hit: Dictionary = CombatManager._calc_hit(attacker, defender)
	if randf() > float(hit["chance"]):
		return
	# Danno REALE (DamagePipeline: mitigazione, crit, elementali, buff, hook classi).
	var ctx: Object = _DamageCtx.new()
	ctx.set("attacker", attacker)
	ctx.set("defender", defender)
	ctx.set("base_damage", attacker.attack)
	DamagePipeline.execute(ctx)


# ── setup stato per cella ─────────────────────────────────────────────────────

func _setup_player_state(cdata: Dictionary, L: int, gear: String) -> void:
	# reset (gli unlock/buff non devono colare tra le celle)
	GameState.unlocked_abilities = []
	GameState.unlocked_buffs = []
	GameState.ability_cooldowns = {}
	for slot: String in GameState.equipped:
		GameState.equipped[slot] = ""
	GameState.level = L
	GameState.class_level = ((L - 1) % 10) + 1
	var g: Dictionary = cdata.get("growth", {}) as Dictionary
	for attr: String in GameState.base_attributes:
		GameState.base_attributes[attr] = 5 + int(g.get(attr, 1)) * (L - 1)
	# classe REALE: class_bonus + ClassRuntime + unlock buff passivi v5 (via segnale)
	GameState.apply_class(str(cdata["id"]))
	if gear == "full":
		_equip_loadout(cdata, L)
	GameState.recalculate_derived_stats()
	GameState.player_stats["hp"] = int(GameState.player_stats["max_hp"])
	GameState.player_stats["mp"] = int(GameState.player_stats["max_mp"])
	GameState.player_stats["stamina"] = int(GameState.player_stats["max_stamina"])


## Equip "best at level": per ogni slot il base-item (normale) col min_level più
## alto ≤ L tra i tipi permessi alla classe. Passa da Equipment.equip (regole vere).
func _equip_loadout(cdata: Dictionary, L: int) -> void:
	var allowed: Array = cdata.get("allowed_item_types", []) as Array
	for slot: String in ["right_hand", "body", "head", "feet", "left_hand"]:
		var best_id: String = ""
		var best_lv: int = -1
		for item_v: Variant in ItemDB.get_by_slot(slot):
			var it: Dictionary = item_v as Dictionary
			if not allowed.is_empty() and not allowed.has(str(it.get("item_type", ""))):
				continue
			var cat: String = str(it.get("item_category", it.get("type", "")))
			if cat != "weapon" and cat != "armor":
				continue
			var lv: int = int(it.get("min_level", 1))
			if lv <= L and lv > best_lv and int(it.get("loot_weight", 1)) > 0:
				best_lv = lv
				best_id = str(it.get("id", ""))
		if best_id != "":
			Equipment.equip(best_id)


## Player come Entity pura con le stat REALI del run corrente (replica
## Player._refresh_stats, incluso il magic_bonus per i caster — B3).
func _make_player_entity() -> Entity:
	var p: Entity = Entity.new()
	p.display_name = "MatrixPlayer"
	p.faction = "player"
	p.level = GameState.level
	p.dex = int(GameState.effective_attributes.get("dex", 5))
	p.max_hp = int(GameState.player_stats["max_hp"])
	p.hp = p.max_hp
	p.attack = int(GameState.player_stats["attack"]) + Equipment.get_attack_bonus()
	p.defense = int(GameState.player_stats["defense"]) + Equipment.get_defense_bonus()
	var cdata: Dictionary = ClassRegistry.get_class_data(GameState.current_class)
	if str(cdata.get("combat_type", "")) == "magic":
		p.attack += Equipment.get_stat_total("magic_bonus")
	return p


## Nemico come Entity pura con le stat REALI del generatore (come Enemy.setup,
## senza side-effect di mappa/AI).
func _make_enemy_entity(e_data: Dictionary, e_lv: int) -> Entity:
	var e: Entity = Entity.new()
	e.display_name = str(e_data.get("name", e_data.get("id", "enemy")))
	e.faction = "enemy"
	e.level = e_lv
	var gen: Dictionary = _Targets.enemy_stats(str(e_data.get("role", "soldier")), e_lv, str(e_data.get("id", "")))
	e.max_hp = int(gen["hp"])
	e.hp = e.max_hp
	e.attack = int(gen["atk"])
	e.defense = int(gen["def"])
	e.dex = int(gen["dex"])
	return e


# ── helper ────────────────────────────────────────────────────────────────────

func _load_classes() -> Array:
	var out: Array = []
	var dirs: Array[String] = []
	var root: DirAccess = DirAccess.open("res://data/classes")
	if root == null:
		return out
	root.list_dir_begin()
	var d: String = root.get_next()
	while d != "":
		if root.current_is_dir() and not d.begins_with("."):
			dirs.append("res://data/classes/" + d)
		d = root.get_next()
	root.list_dir_end()
	dirs.sort()
	for dir_path: String in dirs:
		var dir: DirAccess = DirAccess.open(dir_path)
		if dir == null:
			continue
		dir.list_dir_begin()
		var f: String = dir.get_next()
		while f != "":
			if f.ends_with(".json"):
				var fa: FileAccess = FileAccess.open(dir_path + "/" + f, FileAccess.READ)
				if fa != null:
					var parsed: Variant = JSON.parse_string(fa.get_as_text())
					if parsed is Dictionary:
						out.append(parsed)
			f = dir.get_next()
		dir.list_dir_end()
	return out
