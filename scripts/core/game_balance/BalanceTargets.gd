class_name BalanceTargets

## [balance B0] Tabella CENTRALE dei target di bilanciamento (vedi memory/balance_plan.md).
## In B0 è usata SOLO dai test (tools/BalanceTest.gd) per misurare la baseline;
## da B2 in poi diventa la fonte da cui si DERIVANO le stat dei nemici.
##
## Modello player "atteso": replica le regole REALI del gioco (attributi da growth
## di classe, derivate di GameState.recalculate_derived_stats, equip atteso al
## livello misurato dai dati item) — NON i profili approssimati di ClassCombatProfile.

const _Prof = preload("res://scripts/tools/ClassCombatProfile.gd")

# ── Bande target (costanti su TUTTO 1..60) ────────────────────────────────────
## TTK per ruolo: riusa le bande esistenti (fonte unica: ClassCombatProfile).
static func ttk_band(role: String) -> Array:
	return _Prof.TTK_TARGETS.get(role, [3, 8]) as Array

## Colpi nemici per uccidere il player (senza cure). Sotto 8 = il gioco one-shotta,
## sopra 15 = i nemici non fanno male.
const TTD_BAND: Array = [8, 15]
## Banda TTK per la variante BOSS (mult mediani applicati al nemico più forte).
const TTK_BOSS_BAND: Array = [8, 20]
## Hit chance sane (fuori = degenerazione del clamp accuracy).
const PLAYER_HIT_BAND: Array = [0.55, 0.95]
const ENEMY_HIT_BAND:  Array = [0.35, 0.85]

## Moltiplicatori boss MEDIANI (da BalanceEnemy.BOSS_*_VALUES, valore centrale).
const BOSS_MED_HP:  float = 1.8
const BOSS_MED_ATK: float = 1.3
const BOSS_MED_DEF: float = 1.3

# ── Budget abilità (T3) — in equivalenti attacco-base al livello di unlock ────
const ABILITY_BUDGET: Dictionary = {
	"normal_single":   1.4,   # slot 1-3, bersaglio singolo
	"normal_aoe":      0.9,   # slot 1-3, per bersaglio AoE
	"ultimate_combat": 2.5,   # ultimate per_combat
	"ultimate_long":   3.5,   # ultimate per_floor / per_dungeon / per_run
	"dot_total":       1.5,   # somma DoT (dmg_per_turn × durata)
}
## Costo minimo come frazione del pool della risorsa (misurato a unlock E a fine classe).
const MIN_COST_PCT: float = 0.08

# ── Pacing XP (T5, fase B5) ───────────────────────────────────────────────────
## Kill per completare un tier (10 livelli). Banda uniforme: coi reward scalati
## (lf) e la curva B5 i tier si equivalgono (~110-180 kill).
const KILLS_PER_TIER_BAND: Dictionary = {
	1: [90, 260], 2: [90, 260], 3: [90, 260], 4: [90, 260], 5: [90, 260], 6: [90, 260],
}
## Livelli guadagnati ripulendo UN dungeon della propria fascia (boss incluso).
## NB: [0.8,2.5] originale era incompatibile con la densità mostri ×2.5 del
## C-refine (~80 nemici/dungeon a T1): con kill/tier ≤260 il minimo matematico
## è ~3.1 lv/dungeon ai tier bassi → banda ricalibrata sui dungeon REALI.
const DUNGEON_LEVELS_BAND: Array = [1.2, 3.5]

# ── Pressione risorse (T4, fase B6) ──────────────────────────────────────────
const COMBAT_HP_COST_BAND: Array = [0.15, 0.25]  # frazione hp persa in un combat medio
const FLOOR_COMBAT_BAND:   Array = [4, 7]        # combat attesi per piano
const SUSTAIN_MARGIN:      float = 1.2           # cure trovabili ≥ 1.2 × fabbisogno
const COMPLETE_P_MEDIAN:   float = 0.90          # P(boss) con risorse trovate (GATE)
const COMPLETE_P_NO_CONS:  float = 0.60          # P(boss) senza consumabili — INFORMATIVO
	# [decisione utente §6.6]: il boss è il "check delle pozioni" by design; il gate
	# di completabilità è su cure+softlock ("strumenti che il giocatore può trovare").
const SOFTLOCK_P_MAX:      float = 0.02
## [T4] Moltiplicatore d'offesa del player nel modello dungeon: le abilità (budget
## B4: normal 1.4×, ult 2.5×, costi ~10% pool) accorciano i combat rispetto al
## solo attacco base → meno colpi subiti.
const T4_OFFENSE_MULT: float = 1.3
## [T4] P(cura droppata da un kill): dalle loot table reali ≈ P(consumable ~0.21)
## × frazione curativa dei consumabili (~0.35). Stima, da raffinare coi dati.
const T4_HEAL_DROP_RATE: float = 0.07
## [T4] Soglia d'uso pozione (frazione hp) nel modello di traversata.
const T4_HEAL_AT: float = 0.45

# ── [B6] Rigenerazione FUORI COMBAT (decisione utente: SPD-style) ─────────────
## Il tempo converte in risorse: fuori combat (TurnManager inattivo) si rigenera
## una frazione del max per azione/turno; in combat ZERO (le pozioni coprono le
## emergenze). È il meccanismo che rende sostenibile il full-clear (T4).
const REGEN_HP_PCT_TURN: float = 0.02
const REGEN_MP_PCT_TURN: float = 0.025
const REGEN_ST_PCT_TURN: float = 0.025
## Raggio (Chebyshev) entro cui un nemico vivo blocca la rigenerazione: nei
## dungeon TurnManager.is_active è SEMPRE true (i nemici si muovono a ogni
## turno) → "fuori combat" = nessun nemico entro questo raggio.
const REGEN_DANGER_RADIUS: int = 8
## [T4] Turni medi di cammino tra un combat e l'altro nel modello di traversata
## (i dungeon C-refine sono grandi: stanze 10-20 tile + corridoi).
const T4_TURNS_BETWEEN: int = 18

# ── Modelli player (growth REALI delle classi di riferimento) ────────────────
## gear_atk/def_per_lv: coefficienti misurati dai dati item (2026-06):
##   armi: attack_bonus ≈ 0.85·min_level + 2 (bacchette ≈ 0.3·L, magic_bonus MORTO);
##   def/min_level per slot: heavy 1.16, medium 0.85, light 0.62, cloth 0.18,
##   shield 0.91, helm 0.42, boots 0.34, bracers ~0.30.
const PLAYER_MODELS: Dictionary = {
	"melee_bruiser": {   # guerriero (growth reale: 6 pt/lv)
		"combat_type": "melee",
		"growth": {"str": 2, "dex": 1, "int": 0, "vit": 2, "wil": 1},
		"gear_atk_per_lv": 0.85, "gear_atk_base": 2.0,
		"gear_def_per_lv": 2.20,   # heavy+helm+boots+bracers (no scudo, 1h+2h mix)
		"gate": true,
	},
	"caster_burst": {    # mago (growth reale: 5 pt/lv)
		"combat_type": "magic",
		"growth": {"str": 0, "dex": 1, "int": 2, "vit": 0, "wil": 2},
		"gear_atk_per_lv": 0.30, "gear_atk_base": 1.0,   # bacchetta (magic_bonus morto)
		"gear_def_per_lv": 0.75,   # cloth+helm/2+boots
		"gate": true,
	},
	"eletto_info": {     # outlier INTENZIONALE (10 pt/lv) — solo informativo, non gate
		"combat_type": "melee",
		"growth": {"str": 2, "dex": 2, "int": 2, "vit": 2, "wil": 2},
		"gear_atk_per_lv": 0.85, "gear_atk_base": 2.0,
		"gear_def_per_lv": 2.20,
		"gate": false,
	},
}

## Affissi attesi sull'equip oltre il lv 10 (media qualità magico/raro): flat.
const GEAR_AFFIX_ATK: int = 3
const GEAR_AFFIX_DEF: int = 3

# ── [B2] Derivazione stat nemiche dai target ─────────────────────────────────
## TTD medio target (colpi nemici per uccidere il player modello melee).
const TTD_MID: float = 11.5
## Hit attese post-B2 (il player capped a 0.95; i nemici ~0.65 via dex scalata).
const EXPECT_P_HIT: float = 0.95
const EXPECT_E_HIT: float = 0.65
## Il gate TTD vale solo sul modello standard (il caster è glass by-data finché
## le stat hp_bonus degli item sono morte → B3; vedi BASELINE.md).
const TTD_GATE_MODEL: String = "melee_bruiser"
## Gate boss solo sui ruoli che diventano davvero boss di piano (il più forte).
const BOSS_GATE_ROLES: Array = ["soldier", "brute", "controller"]

## Moltiplicatori di ruolo (atk clampato ~[0.78,1.43] così il TTD per-nemico
## resta dentro [8,15]; l'identità hp è già nel TTK_mid del ruolo).
const ROLE_ATK_MULT: Dictionary = {
	"swarm": 0.80, "skirmisher": 0.90, "soldier": 1.00, "glass_cannon": 1.40,
	"brute": 1.20, "tank": 0.80, "controller": 0.90, "assassin": 1.35, "elite": 1.25,
}
const ROLE_DEF_MULT: Dictionary = {
	"swarm": 0.5, "skirmisher": 0.7, "soldier": 1.0, "glass_cannon": 0.5,
	"brute": 1.3, "tank": 2.0, "controller": 1.0, "assassin": 0.7, "elite": 1.5,
}
const ROLE_DEX_OFF: Dictionary = {
	"swarm": 2, "skirmisher": 2, "soldier": 0, "glass_cannon": 1,
	"brute": -2, "tank": -4, "controller": 0, "assassin": 4, "elite": 0,
}


## [B2] Stat nemiche DERIVATE dai target per (ruolo, livello): TTK/TTD/hit in
## banda by-construction a ogni livello. `enemy_id` dà identità (jitter ±8%
## deterministico: hp su, atk giù — la "difficoltà prodotto" resta stabile).
## I campi hp_base/atk_base/... dei JSON nemici NON sono più usati per le stat.
static func enemy_stats(role: String, level: int, enemy_id: String = "") -> Dictionary:
	var L: int = maxi(1, level)
	var lf: float = BalanceCombat.level_factor(L)
	var K: float = BalanceCombat.DAMAGE_K
	var melee: Dictionary = player_expected("melee_bruiser", L)
	var caster: Dictionary = player_expected("caster_burst", L)

	# Difesa: numeri piccoli, il grosso lo fa la mitigazione; il ruolo dà sapore.
	var def_e: int = maxi(0, roundi((1.0 + 0.15 * float(L)) * float(ROLE_DEF_MULT.get(role, 1.0))))
	var m_e: float = BalanceCombat.mitigation(float(def_e))

	# Danno per-colpo (FLOORATO, come la pipeline) dei due profili gate.
	var dmg_m: float = maxf(1.0, floorf(lf * float(int(melee["attack"])) * m_e / K))
	var dmg_c: float = maxf(1.0, floorf(lf * float(int(caster["attack"])) * m_e / K))

	# DEX prima dell'hp: serve per le hit ATTESE reali (a basso livello la hit
	# del player non è ancora al cap 0.95 — la finestra hp deve usarla).
	var dex_pre: int = maxi(1, int(melee["dex"]) - 5 + int(ROLE_DEX_OFF.get(role, 0)))
	var ph_m: float = clampf(BalanceCombat.BASE_HIT_CHANCE \
			+ (float(melee["hit_stat"]) - float(dex_pre)) * BalanceCombat.ACCURACY_K,
			BalanceCombat.MIN_HIT_CHANCE, BalanceCombat.MAX_HIT_CHANCE)
	var ph_c: float = clampf(BalanceCombat.BASE_HIT_CHANCE \
			+ (float(caster["hit_stat"]) - float(dex_pre)) * BalanceCombat.ACCURACY_K,
			BalanceCombat.MIN_HIT_CHANCE, BalanceCombat.MAX_HIT_CHANCE)

	# HP: TTK medio del ruolo sul DPS atteso (hit·danno per profilo) + jitter
	# identità, poi CLAMP nella finestra in-banda per ENTRAMBI i profili (la
	# quantizzazione a basso livello altrimenti sfora: ceil(hp/dmg) salta interi).
	var band: Array = ttk_band(role)
	var ttk_mid: float = (float(band[0]) + float(band[1])) / 2.0
	var j: float = 1.0
	if enemy_id != "":
		j = 0.92 + float(hash(enemy_id) % 1000) / 999.0 * 0.16
	var dps_m: float = ph_m * dmg_m
	var dps_c: float = ph_c * dmg_c
	var hp_v: int = maxi(1, roundi(ttk_mid * 0.5 * (dps_m + dps_c) * j))
	var hp_max: int = int(floorf(float(band[1]) * minf(dps_m, dps_c)))
	var hp_min: int = int(ceilf((float(band[0]) - 1.0) * maxf(dps_m, dps_c))) + 1
	if hp_min <= hp_max:
		hp_v = clampi(hp_v, hp_min, hp_max)
	else:
		hp_v = maxi(1, hp_max)   # finestra degenere (quantizzazione estrema): privilegia "uccidibile"

	# DEX: insegue la dex del player (−5) → e_hit ~0.65 costante; il ruolo offsetta.
	var dex_v: int = dex_pre
	# e_hit ATTESA con la dex di ruolo (l'offset sposta la hit → il TTD ne dipende).
	var e_hit_exp: float = clampf(BalanceCombat.BASE_HIT_CHANCE \
			+ float(dex_v - int(melee["dex"])) * BalanceCombat.ACCURACY_K,
			BalanceCombat.MIN_HIT_CHANCE, BalanceCombat.MAX_HIT_CHANCE)

	# ATK: TTD target per ruolo (dentro la banda con margine), invertito sul
	# modello melee; nudge-loop perché il floor() reale del danno cada in banda
	# usando la e_hit DI RUOLO (non quella media).
	var ttd_t: float = clampf(TTD_MID / float(ROLE_ATK_MULT.get(role, 1.0)), 9.0, 14.0)
	var m_p: float = BalanceCombat.mitigation(float(int(melee["defense"])))
	var e_dmg_t: float = maxf(1.0, roundf(float(int(melee["hp"])) / (ttd_t * e_hit_exp)))
	var atk_v: int = maxi(1, roundi(e_dmg_t * K / (lf * m_p)))
	for _i: int in 8:
		var ed: float = maxf(1.0, floorf(lf * float(atk_v) * m_p / K))
		var ttd: float = float(int(melee["hp"])) / (e_hit_exp * ed)
		if ttd > 14.0:
			atk_v += 1
		elif ttd < 8.8 and atk_v > 1:
			atk_v -= 1
		else:
			break

	return {"hp": hp_v, "atk": atk_v, "def": def_e, "dex": dex_v}


## Player atteso al livello L per il modello dato. Replica le regole REALI:
## attributi = 5 + growth·(L−1); attack = 2+str/2+gear; defense = vit/4+gear;
## hp = vit·5; mp = (int+wil)·2; stamina = (str+dex)·2.
static func player_expected(model_id: String, level: int) -> Dictionary:
	var m: Dictionary = PLAYER_MODELS.get(model_id, {}) as Dictionary
	if m.is_empty():
		return {}
	var L: int = maxi(1, level)
	var g: Dictionary = m["growth"]
	var a: Dictionary = {}
	for attr: String in ["str", "dex", "int", "vit", "wil"]:
		a[attr] = 5 + int(g.get(attr, 0)) * (L - 1)
	var gear_atk: int = roundi(float(m["gear_atk_per_lv"]) * L + float(m["gear_atk_base"]))
	var gear_def: int = roundi(float(m["gear_def_per_lv"]) * L)
	if L > 10:
		gear_atk += GEAR_AFFIX_ATK
		gear_def += GEAR_AFFIX_DEF
	var ct: String = str(m["combat_type"])
	var hit_stat: float
	match ct:
		"melee":  hit_stat = (float(a["str"]) + float(a["dex"])) / 2.0
		"ranged": hit_stat = float(a["dex"])
		"magic":  hit_stat = (float(a["int"]) + float(a["wil"])) / 2.0
		_:        hit_stat = float(a["dex"])
	# [B2] Offesa EFFETTIVA: i caster combattono con le abilità (mago_ability_1 =
	# int·1.5, costo irrisorio, cd 2 → è il loro "attacco base" de facto).
	var attack_basic: int = 2 + int(float(int(a["str"])) * 0.5) + gear_atk
	var attack_eff: int = attack_basic
	if ct == "magic":
		attack_eff = maxi(attack_basic, roundi(float(a["int"]) * 1.5))
	return {
		"attrs":       a,
		"attack":      attack_eff,
		"attack_basic": attack_basic,
		"defense":     int(float(int(a["vit"])) * 0.25) + gear_def,
		"hp":          int(a["vit"]) * 5,
		"mp":          (int(a["int"]) + int(a["wil"])) * 2,
		"stamina":     (int(a["str"]) + int(a["dex"])) * 2,
		"dex":         int(a["dex"]),
		"hit_stat":    hit_stat,
		"combat_type": ct,
		"gate":        bool(m["gate"]),
	}
