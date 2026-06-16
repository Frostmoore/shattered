# Baseline B0 (2026-06) — fotografia PRE-refactor

I fuori-banda qui sotto sono **ATTESI**: sono la misura delle rotture A-F del piano
(`memory/balance_plan.md` §1.2). Diventeranno i gate delle fasi B1-B6.

## T1 — ttk_sweep.csv (1811 righe: 30 nemici × zona completa × 3 profili)

| Profilo (gate) | TTK in banda | TTD in banda | HIT in banda | BOSS in banda |
|---|---|---|---|---|
| melee_bruiser | 49.3% | **0.0%** | 46.7% | 20.2% |
| caster_burst  | 62.9% | **0.0%** | 46.7% | 39.6% |

- **TTD = 0% in banda a OGNI fascia** (rottura B): già a lv1 con equip atteso il player
  subisce troppo poco (goblin lv1: TTD 34 vs banda 8-15); a lv50 TTD ≈ **5150**
  (chaos_knight: hit 10% clamp × 1 danno) = player immortale.
- TTK out cresce dentro le zone (rottura A): goblin lv10 muore in **1 colpo**;
  i boss a fine zona scendono sotto banda (BOSS in banda solo 20-40%).
- HIT out 53%: clamp 0.95/0.10 raggiunto ovunque sopra metà zona (rottura C).
- Colonna `eletto_info` = solo informativa (outlier intenzionale).

## T3 — abilities_budget.csv (480 abilità)

- **269/480 oltre il budget danno** (normal ≤1.4×, ultimate ≤2.5-3.5×, AoE ≤0.9×/bersaglio).
- **466/480 con costo < 8% del pool a fine classe** (rottura D: pressione risorse evapora).
- 150 abilità senza formula di danno (utility pure) — escluse dal check danno.

## T2 — validate_balance_items.py (123 segnalazioni)

- **Stat MORTE**: `magic_bonus` ×159 (bacchette caster!), `hp_bonus` ×50, `mp_bonus` ×37,
  crit/elementali/attributi ×14 — il combat legge SOLO attack_bonus/defense_bonus (rottura E).
- 46 affissi oltre il 25% del potere-item al loro min_level (i flat +2 a lv1 = +130%).
- 26 armi / 17 armature fuori banda (per lo più lv1-7 sotto-potenziate e 2h sopra —
  da rivedere le bande per sottocategoria in B3, es. pugnali/2h/off-hand).
- Cure: 21 item TUTTI flat (5-400 hp) e TUTTI senza min_level (mediana a lv60 = 9% hp).

## Note di modello (limiti noti della baseline)
- Player "atteso" = growth reale di guerriero/mago + equip al livello (coefficienti misurati
  dai dati item); niente abilità/consumabili nel modello T1 (arrivano col T4).
- Il cap affissi in T2 somma stat eterogenee alla pari (1 hp = 1 atk): grezzo, va pesato in B3.
- CombatSimulator legacy usava `p_atk` nel hit_stat: il nuovo harness usa gli ATTRIBUTI
  (formula reale di CombatManager._calc_hit).

## Riproduzione
```
& "D:\coding\Godot\Godot_v4.4-stable_win64.exe" --headless --path . res://tools/balance_test.tscn
python tools/validate_balance_items.py
# gate-mode (B1+): aggiungere "-- --strict" / "--strict"
```
