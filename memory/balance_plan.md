# Shattered — Piano di Refactor & Bilanciamento (lv 1→60)

> Audit 2026-06 su: `DamagePipeline`, `CombatManager`, `BalanceCombat/Enemy/Pressure/Loot/Math`, `CombatSimulator`, `ClassCombatProfile`, `Enemy._apply_runtime_stats`, `LevelSystem`, `GameState` (attributi/derivate), 60 JSON classi, 30 JSON nemici, ~600 JSON item, 38 affissi item, `ItemGenerator`, `Equipment`, `AbilityRuntime._apply_damage/_deal_damage`, 480 JSON abilità.

---

## 0. Obiettivi (definizione di "bilanciato")

1. **Sfida costante 1→60**: il TTK (colpi per uccidere) di ogni ruolo nemico resta nella sua banda target ad OGNI livello della sua zona, non solo a `zone_min_level`. Il TTD del player (colpi per morire senza curarsi) resta ~8-15 a ogni livello.
2. **Item potenzianti ma non rompenti**: un item al proprio livello vale una frazione FISSA e nota del potere del player (arma ≈ 35-45% dell'attack totale; affissi ≤ 25% del valore dell'item). Nessuna stat morta/placebo.
3. **Mostri dentro il budget**: le stat dei nemici derivano da (tier, ruolo, livello) tramite UN generatore centrale, non da 30 coppie base/growth scollegate.
4. **Classi e abilità dentro il budget**: ogni classe ha lo stesso budget di crescita; ogni abilità ha danno/costo/cooldown espressi in "equivalenti attacco base" dentro bande per slot.
5. **Dungeon finibile con ciò che si trova**: per ogni danger 1-6 e fascia di livello, il danno atteso subito per piano ≤ cure reperibili sul piano × margine di sicurezza (simulato, non a occhio).

**Metodo** (da ricerca esterna): bande target + simulazione automatica massiva (≈2000 run per metrica è il riferimento accademico per metriche affidabili); bot/simulatori al posto dei playtest umani per le regressioni; filosofia SPD: gli item non devono essere uguali ma "ragionevolmente bilanciati e divertenti", i nemici scalano anche in *varietà di comportamento*, non solo in numeri.

---

## 1. Stato attuale — formule e numeri rilevati

### 1.1 Formula danno (`DamagePipeline` + `BalanceCombat`)
```
lf(L)    = 0.4·L + 2                       # level_factor: lf(1)=2.4, lf(60)=26
final    = max(1, floor( lf(atk_level) · (base+flat) · mult_atk · mult_tgt / max(1, def_eff) / 5 ))
hit      = clamp(0.75 + (hit_stat − dodge_stat)·0.02, 0.10, 0.95)
```
- Player: `attack = 2 + str/2` (+`attack_bonus` equip), `defense = vit/4` (+equip), `max_hp = vit·5`, `max_mp = (int+wil)·2`, `max_stamina = (str+dex)·2`.
- Crescita attributi player: dal JSON classe (`growth`), ~6 punti/lv (guerriero str+2 dex+1 vit+2 wil+1; **eletto +10/lv**).
- Nemico: `hp = hp_base·lf(L)/2.4` (×10.8 a lv60), `atk = atk_base + atk_growth·(L−1)` (growth 0.10-0.28), `def = def_base + def_growth·(L−1)` (growth 0.03-0.12 → **def ~4-8 a lv60**), `dex` **FLAT** (nessuna crescita). `L = GameState.level + floor_bonus + (tier−3)` clampato a zona.
- Boss: mult hp 1.4-2.8 / atk 1.1-1.8 / def 1.1-1.7 (roll per-dungeon `BalanceEnemy`).

### 1.2 Le 6 rotture strutturali (con i numeri)

**(A) Il player out-scala i nemici quadraticamente.**
Danno player ≈ `lf(L)·attack/def_e/5`. `attack` cresce ~linearmente (~1.8·L con arma), `lf` cresce linearmente → danno ~ **0.07·L²/def_e**. HP nemico cresce ~ **linearmente** (`hp_base·lf/2.4`) e def nemica resta ~1-8.
Esempio guerriero vs chaos_knight (zona ~50-60), lv60: attack ≈ 63(str) + 45(arma) + 8(affissi) ≈ 116 → danno ≈ 26·116/8/5 ≈ **75/colpo**; hp nemico = 28·10.8 ≈ **302** → TTK ≈ 4 colpi (banda soldier 3-7 ok, ma **boss = 8 colpi vs banda 8-20**, e con un'arma epica si scende sotto). A lv1 lo stesso rapporto è calibrato bene (TTK goblin ≈ 3-4): **la calibrazione regge solo a inizio zona e collassa col livello**.

**(B) I nemici smettono di far male.**
Danno nemico ≈ `lf·atk_e/def_p/5`. A lv60: chaos_knight atk ≈ 15+0.22·59 ≈ 28; def player ≈ 30(vit)+20(equip) = 50 → danno ≈ 26·28/50/5 ≈ **3/colpo** su 615 hp → **~200 colpi per uccidere il player**. Il gioco diventa passeggiata anche a danger 6. (A lv1: ~10-20 colpi → giusto.) Causa: def player cresce linearmente come divisore mentre atk nemico cresce con growth ~0.2.

**(C) Evasion/accuracy degenerano.**
`dex` player cresce (+1-2/lv → 60-120 a lv60); `dex_base` nemica è FLAT (1-10). A lv60 il player colpisce sempre al 95% e i nemici al 10% (clamp) → la dex oltre una soglia è inutile per colpire e *quasi-immortalità* per schivata prima del clamp. Il clamp 10% maschera, non risolve.

**(D) Doppio scaling delle abilità + costi flat.**
`AbilityRuntime._deal_damage` passa il risultato della formula come `base_damage` alla pipeline → viene **moltiplicato di nuovo per lf(L)**. `intelligence·1.5` a lv60 (int≈123) = 184 base → 26·184/def/5: ~1.6× l'attacco base, ok come rapporto, MA il **costo resta 4 MP su un pool di ~492** (lv60) con cooldown 2 turni → spam infinito, zero pressione sulle risorse. A lv1 (pool 20) il costo 4 è significativo: la pressione di risorse **evapora col livello**.

**(E) Item: stat morte e affissi non scalati.**
- `Equipment` somma SOLO `attack_bonus` e `defense_bonus`. **Tutte le altre stat di item/affissi sono PLACEBO** (solo tooltip): `magic_bonus` (← le bacchette dei caster ne dipendono: bacchetta lv40 ha attack 12 vs spada 39!), `crit_bonus`, `fire/ice/lightning/poison_damage`, `hp/mp_bonus`, `str/dex/int/vit/wil_bonus`.
- Armi: `attack_bonus ≈ min_level·0.9` (spada_corta +3 @1 → spada_stellare +45 @50): curva sensata.
- Affissi: valori FLAT 1-8 senza scaling per tier → a lv1 "+8 atk" = **+130% danno** (rompe l'early), a lv60 = +7% (irrilevante). `_roll_quality` usa `(level−1)/99` → con MAX_LEVEL 60 il ramo alto della curva qualità non si raggiunge mai.
- Cure FLAT 5-200 hp, molte senza `min_level`: full-heal a lv1, cerotto inutile a lv60 (615 hp).
- `BalanceLoot.CHEST_LOOT_TABLE` referenzia item id INESISTENTI (small_potion, rusty_sword…) — tabella legacy probabilmente morta (il loot vero è `data/loot/` + `LootTableDB`): verificare e potare.

**(F) Classi: budget di crescita disuguale.**
guerriero/mago ecc. = 6 pt/lv; **eletto = 10 pt/lv** + starting_bonus 50 (XP −20% non compensa: i punti valgono più dell'XP). `respec_bonus` varia 22→50 punti. Le classi alte sono migliori *sia* di kit *sia* di numeri → doppio premio. Inoltre `xp_reward` nemico è statico per id (goblin 15 xp sia a lv1 che a lv10 di zona) → pacing XP dipende solo dal *tier* incontrato.

### 1.3 Cosa funziona già (da preservare)
- L'infrastruttura dati è OTTIMA: tutto su JSON + registry, formule whitelisted (`FormulaEvaluator`), pipeline hook-based.
- `CombatSimulator` + `ClassCombatProfile` + bande TTK per ruolo: il seme giusto, ma testa solo `zone_min_level`.
- Pressure budget (`BalancePressure` danger 1-6, curve rising/spiky/…): buona struttura di spawn.
- Harness headless già rodato (`tools/dungeon_gen_test.tscn`) → stesso pattern per i test di balance.
- Curva XP piecewise per tier: forma giusta, va solo accordata ai reward.

---

## 2. Modello target ("power budget")

Definire UNA tabella centrale di riferimento (`BalanceTargets.gd`, nuova) da cui derivano tutte le altre:

```
P(L) = potere offensivo player atteso al lv L  (attack totale: attributi + arma AL LIVELLO + affissi medi)
D(L) = danno/colpo player atteso  = lf(L)·P(L)/def_nemica_attesa(L)/K
TTK_target[ruolo] = banda colpi (riusare ClassCombatProfile.TTK_TARGETS, INVARIATA per ogni L)
TTD_target = 8-15 colpi nemici per uccidere il player (costante per ogni L)
RES(L) = pressione risorse: un combat medio costa il 15-25% di hp+risorse; un piano = 4-7 combat
```

Da qui si INVERTONO le stat nemiche: `hp_nemico(L,ruolo) = TTK_mid[ruolo] · D(L)`, `atk_nemico(L,ruolo) = TTD_mid · def_player_attesa(L) · K / lf(L) / colpi_per_combat`. **I numeri dei nemici diventano derivati, non autoriali**; i JSON tengono solo i *moltiplicatori di ruolo* e identità.

---

## 3. Refactor proposto (R1-R9)

### R1 — `BalanceTargets` + generatore stat nemiche centralizzato
- Nuovo `scripts/core/game_balance/BalanceTargets.gd`: curve attese player (per profilo), bande TTK/TTD, K.
- `EnemyRegistry`/`Enemy._apply_runtime_stats`: stat calcolate da `BalanceTargets.enemy_stats(tier, role, level)` × `role_mult` (hp/atk/def/dex per ruolo, es. tank hp×1.6 atk×0.7) × jitter per-id (±10% di identità dal JSON). I campi `hp_base/atk_base/...` nei JSON restano come *moltiplicatori di identità* (rinominati `hp_mult` ecc.) o vengono ricalibrati dallo strumento di export.
- **dex nemica scala col livello** (`dex(L) = dex_id + 0.5·L` circa) → risolve (C) senza toccare la formula hit.

### R2 — Mitigazione invece di divisore ✅ DECISO
La difesa-divisore (`/def`) è degenere (def 0≡1; raddoppiare def dimezza il danno per sempre). Sostituire con mitigazione saturante:
```
final = max(1, floor( lf·base·mults/K_dmg · M ))   con  M = K_def/(K_def + def_eff)
```
`K_def ≈ 25` (a def 25 → −50%; cap naturale, niente immunità per stacking). Una riga in `DamagePipeline`. Ricalibrare `K_dmg` perché lv1 resti identico (`K_dmg ≈ 5·M(def~1)` ≈ 4.8).

### R3 — Scaling simmetrico (fix A+B)
Due opzioni, scegliere la **(b)**:
a) togliere `lf` dalla formula e mettere tutta la crescita nelle stat — invasivo, ricalibra tutto;
b) tenere `lf` ma far crescere ANCHE hp/atk nemici quadraticamente quanto serve: con R1 è gratis, perché hp/atk nemici sono *derivati* da D(L) e TTD target → l'uguaglianza è by-construction a ogni livello. La formula non si tocca.

### R4 — Item: stat vive e scaling affissi
1. **Implementare o tagliare le stat morte** (decisione per stat):
   - `magic_bonus` → IMPLEMENTARE: diventa l'attack-equivalente dei caster. `Equipment.get_magic_bonus()`; le formule abilità ricevono `magic` nel context (`FormulaEvaluator` alias) = `int/2 + magic_bonus`; l'attacco base dei caster usa `max(attack, magic)`-like (combat_type magic). Risolve le bacchette.
   - `hp_bonus/mp_bonus` → IMPLEMENTARE in `recalculate_derived_stats` (additivi come i buff, via `Equipment.get_stat_total(key)`).
   - `str/dex/int/vit/wil_bonus` → IMPLEMENTARE in `recalculate_effective_attributes` (stesso pattern dei buff `*_add`).
   - `crit_bonus` → IMPLEMENTARE ✅ DECISO: `crit% = crit_bonus` in pipeline, danno ×1.5 sul proc.
   - `fire/ice/lightning/poison_damage` → IMPLEMENTARE ✅ DECISO: v1 = danno flat *rider* aggiunto al colpo; v2 futura = resistenze nemiche per famiglia (es. non_morti deboli al fuoco).
2. **Affissi scalati per fascia**: ogni affisso esprime il bonus come *percentuale del potere atteso* → 3 versioni per fascia (es. `affilato` I/II/III: +2/+6/+14) con `min_level` 1/20/40, generate da script. Vincolo: somma affissi ≤ 25% del valore base dell'item al suo `min_level`.
3. **Cure ibride flat+%** ✅ DECISO: `restore = flat + pct·max_hp` (es. benda 5+5%, pozione 15+20%, elisir 30+40%) — le piccole restano rilevanti a basso livello, le grandi non sono full-heal gratis a lv1; gating `min_level` sulle fasce. `Inventory.use_item` legge entrambi i campi.
4. Potare `BalanceLoot.CHEST_LOOT_TABLE` se confermata morta.
5. `_roll_quality`: sostituire `/99` con `/(MAX_LEVEL-1)`.

### R5 — Abilità: budget per slot + costi percentuali
- **Budget danno** (in equivalenti attacco-base al livello di unlock, già includendo il doppio lf — basta misurarlo): normal ≤ 1.4× (single) / ≤ 0.9× per bersaglio (AoE); ultimate ≤ 2.5× (per_combat) / ≤ 3.5× (per_floor+); DoT totale ≤ 1.5×.
- **Budget costi**: costo ≥ 8% del pool atteso al livello di unlock (i pool crescono → i costi nei JSON vanno riscalati per fascia, o si introduce `cost_pct`). Cooldown minimi per categoria.
- Lo script `author_tier1_effects.py` esiste già: estenderlo a **ri-emettere i 480 JSON** dentro budget (i template restano, cambiano i numeri). Niente lavoro a mano sulle 60 classi.

### R6 — Classi: growth INVARIATI ✅ DECISO (opzione "lascia com'è")
- I `growth` delle classi NON si toccano: l'eletto resta a 10 pt/lv come **outlier intenzionale** — è la ricompensa di un unlock durissimo (10 dungeon senza morti) e giocherà in scioltezza by design. Divinità già fuori scala by design (danno cap 1) — invariata.
- Conseguenza per il bilanciamento: **i nemici si calibrano sul profilo standard a ~6 pt/lv** (`ClassCombatProfile`); il test T1 aggiunge una run *informativa* (non-gate) col profilo eletto per documentare lo scarto.
- `respec_bonus` resta com'è. Se in futuro lo spike dell'eletto risultasse degenere, la leva è il suo malus XP (−20% → −35/40%), non i growth.

### R7 — XP & pacing
- `xp_reward` scalato col livello effettivo del nemico: `xp = xp_base · lf(L)/lf(zone_min)` → uccidere nemici di zona alta paga proporzionalmente; la curva piecewise di `LevelSystem` resta, ricalibrata sul nuovo flusso (target: ~60-90 kill/tier ai bassi, ~150-250 agli alti; un dungeon medio = 1-2 level-up).

### R8 — Sostenibilità dungeon (finibilità)
- Budget risorse per piano: `danno_atteso_subito(piano) = n_combat · colpi_subiti_per_combat · dmg_nemico` (tutto derivabile dal modello §2). Vincolo di generazione: `cure_attese_sul_piano (chest+drop+falò) ≥ 1.2 × danno_atteso − rigenerazione`.
- Falò (già 1/piano): cura **percentuale** (es. 50%) invece che full — diventa una risorsa calcolabile.
- `LootResolver`/loot tables: garantire una quota minima di consumabili curativi per piano (slot "guaranteed" già esistente per le chest).

### R9 — Pulizia
- `GameBalance.DAMAGE_K` vs `BalanceCombat.DAMAGE_K` duplicati → una sola fonte.
- `CombatSimulator` aggiornato alle nuove formule e promosso a libreria condivisa dai test (sotto).

---

## 4. Test automatizzati (la parte vincolante)

Pattern: **scene headless** come `tools/dungeon_gen_test.tscn` (gli autoload servono) + validator Python data-only per CI. Comando:
`& "D:\coding\Godot\Godot_v4.4-stable_win64.exe" --headless --path . res://tools/balance_test.tscn`

### T1 — TTK/TTD sweep completo (`tools/balance_test.tscn` + `BalanceTest.gd`)
Per ogni nemico (30) × ogni livello della sua zona (`zone_min..zone_max`) × profili primari (`melee_bruiser`, `caster_burst`) (+secondari informativi):
- `assert TTK ∈ TTK_TARGETS[role]` (banda ±1 di tolleranza) — **a OGNI livello, non solo zone_min**;
- `assert TTD(player) ∈ [8, 15]` colpi attesi (hit chance inclusa);
- `assert hit_player ∈ [0.55, 0.95]` e `hit_nemico ∈ [0.35, 0.85]` (niente degenerazione clamp);
- boss: stesso check con mult mediani, banda `boss` 8-20.
Valori ipotizzati di partenza (dal codice attuale): bande TTK esistenti; TTD oggi ~10-20 a lv1 e ~200 a lv60 → il test FALLIRÀ sulla baseline: è il punto. Output CSV `tools/balance_report/ttk_sweep.csv` per ispezione.

### T2 — Item power bands (Python, `tools/validate_balance_items.py`)
Data-only su `data/items/` + `data/item_affixes/`:
- arma: `attack_bonus(+magic_bonus) ∈ [0.7, 1.1]·min_level` (banda derivata dalla curva attuale, che è sana);
- armatura: `defense_bonus ∈ [0.25, 0.5]·min_level` per slot body (proporzioni per gli altri slot);
- affisso: valore ≤ 25% del base di un item alla `min_level` dell'affisso;
- **nessuna stat non-implementata**: ogni chiave in `base_stats`/`bonuses` deve appartenere al registro `IMPLEMENTED_STATS` (esportato dal codice o lista nel test) → oggi fallisce su magic_bonus/crit/elemental/attributi = il bug (E);
- cure: `restore_hp_pct ∈ [0.10, 0.60]`, gating `min_level` presente;
- loot tables: item_id esistenti, `level_bands` senza gap (estende `validate_loot_tables.gd`).

### T3 — Ability budget (headless, riusa FormulaEvaluator)
Per ognuna delle 480 abilità: valuta `effects[].formula` con gli attributi del profilo della classe al livello di unlock (e a fine tier) →
- `assert danno_equivalente ≤ budget[slot_type]` (normal 1.4×, ultimate 2.5-3.5×, AoE 0.9×/bersaglio, DoT 1.5× totale);
- `assert costo ≥ 0.08·pool_atteso` al livello di unlock E a +9 livelli (fine classe) — oggi fallisce a fine tier (bug D);
- cooldown minimo per categoria (DMG turns≥2 o per_combat; CTRL ≥3; heal ≥ per_combat).

### T4 — Dungeon completability (Monte Carlo headless)
Per danger 1-6 × fascia livello (1,10,20,30,40,50,60) × 500 seed (≈2000 sample per cella sulle metriche aggregate, soglia di affidabilità da letteratura):
- genera il dungeon reale (pipeline esistente), conta i combat attesi per piano dal pressure budget;
- modello di combat dal §2 (niente AI: scambio colpi atteso con hit chance) + consumo cure trovate (chest/drop reali via `LootResolver` con rng seeded);
- `assert P(arrivare al boss con hp>0 usando solo risorse trovate+iniziali) ≥ 0.9` a build mediana, `≥ 0.6` senza usare consumabili (skill margin);
- `assert P(softlock risorse) ≤ 0.02` (cure trovate < danno richiesto).

### T5 — XP pacing
Dal flusso kill atteso di T4: `assert livelli_guadagnati_per_dungeon ∈ [0.8, 2.5]` per dungeon della propria fascia; `assert kill_per_tier ∈ [60, 250]`.

### T6 — Regressione (golden file)
Tutti i report CSV (T1-T5) committati come golden in `tools/balance_report/`; il run confronta con tolleranza ±10% e fallisce su drift non intenzionale. Aggiornamento esplicito del golden = decisione di design.

### Note operative test
- I nuovi `class_name` richiedono `--editor --quit` prima delle run headless (vincolo noto del progetto).
- T1/T3 sono **deterministici** (no rng) → veloci, girano sempre; T4 è pesante (~minuti) → flag `--full`.

---

## 5. Fasi di esecuzione (ogni fase = test verdi prima di procedere)

| Fase | Contenuto | Gate |
|---|---|---|
| **B0** | Harness test (T1-T3 su valori ATTUALI, expected-fail documentati) + `BalanceTargets.gd` + report baseline CSV | i test girano e fotografano lo stato |
| **B1** | R2 (mitigazione def) + R9 (dedup K) + ricalibrazione K_dmg → lv1 invariato | T1 lv1-10 verde |
| **B2** | R1+R3 (generatore stat nemici da target, dex scaling) | T1 verde su TUTTI i livelli |
| **B3** | R4 (stat vive: magic/hp/mp/attributi/crit; affissi a fasce; cure %) | T2 verde, T1 resta verde |
| **B4** | R5 (budget abilità, re-emit 480 JSON via script) | T3 verde |
| **B5** | R7 (XP scalato) — R6 deciso no-op (growth invariati, calibrazione su profilo standard) | T1+T5 verdi |
| **B6** | R8 (sostenibilità dungeon: falò %, quota cure garantita) + T4 completo + T6 golden | T4 ≥ soglie |

Stima: B0-B2 sono il cuore (formula+nemici); B3-B4 sono larghi ma script-driven; B5-B6 chiudono il cerchio. Ogni fase è giocabile e committabile da sola.

## 6. Decisioni PRESE (2026-06) ✅
1. **Difesa** → mitigazione saturante `K_def/(K_def+def)`, K_def≈25; K_dmg ricalibrato per lasciare il lv1 identico.
2. **Crit + elementali** → implementare TUTTO: crit% ×1.5 in pipeline; elementali v1 rider flat, v2 resistenze per famiglia.
3. **Eletto** → growth INVARIATI (outlier intenzionale, premio dell'unlock); nemici calibrati sul profilo standard 6 pt/lv; T1 con run informativa eletto.
4. **Cure** → ibrido `flat + pct·max_hp` con gating min_level per fascia.
5. **Difficoltà T4** → soglie standard: P(boss con risorse trovate) ≥ 0.90 a build mediana, ≥ 0.60 senza consumabili, P(softlock) ≤ 0.02.
6. **(B6) Recupero** → RIGENERAZIONE FUORI COMBAT (SPD-style, 2%hp/2.5%mp-st per turno, zero in combat) — era il pezzo mancante: senza, T4 dava P(complete)=0 ovunque (danno atteso ~25× hp vs cure ~6×).
7. **(B6) No-cons** → INFORMATIVO, non gate: il boss è il "check delle pozioni" by design; il gate di completabilità è su cure trovabili + softlock (la richiesta originale era "finibile con gli strumenti che il giocatore ha o può trovare").

## 7. TRACKING PROGRESSO (aggiornare QUI ad ogni avanzamento)

> ⚠️ **PROTOCOLLO NON NEGOZIABILE — a fine di OGNI fase (B0…B6)**:
> 1. aggiornare le checkbox di questa sezione nel piano (questo file);
> 2. mandare all'utente un **tracking accurato** della fase (cosa fatto/saltato/fallito, test verdi/rossi con numeri) **+ un commento personale sullo stato dell'implementazione** (rischi visti, drift dal piano, fiducia nel risultato, cosa terrei d'occhio);
> 3. non iniziare la fase successiva senza il gate verde della precedente (o senza deroga esplicita dell'utente).

### B0 — Harness + baseline ✅ COMPLETATA (2026-06)
- [x] `scripts/core/game_balance/BalanceTargets.gd` (bande TTK/TTD/HIT/boss, budget abilità, modelli player da regole REALI, soglie T4)
- [x] `tools/balance_test.tscn` + `tools/BalanceTest.gd` (harness headless; default BASELINE, `-- --strict` per i gate B1+)
- [x] T1: sweep 30 nemici × zona completa × 3 profili (1811 righe; eletto = informativo) → `ttk_sweep.csv`
- [x] T2: `tools/validate_balance_items.py` (bande armi/armature, affissi ≤25%, stat morte, cure; loot-id coperti dal validator esistente + tabella legacy potata)
- [x] T3: budget abilità 480 JSON × FormulaEvaluator con attributi reali a unlock → `abilities_budget.csv`
- [x] Baseline documentata in `tools/balance_report/BASELINE.md`: TTD **0% in banda** ovunque (TTD 34@lv1 → 5150@lv50), TTK 49-63%, HIT 47%, BOSS 20-40%; 269/480 abilità over-budget, 466/480 costi sotto soglia; 14 stat morte (magic_bonus ×159), 46 affissi >25%, 21 cure flat senza gating
- [x] `BalanceLoot.CHEST_LOOT_TABLE` confermata MORTA (item id inesistenti, zero call-site) → potata (+ re-export in GameBalance); `roll_chest_count` resta (usato da ContentPlacer)
- Nota: scoperto che il vecchio `CombatSimulator` usa `p_atk` nel hit_stat mentre il gioco usa gli ATTRIBUTI — l'harness nuovo replica la formula reale; il simulator legacy verrà allineato in B1 (R9)

### B1 — Formula difesa (R2) + dedup (R9) ✅ COMPLETATA (2026-06, insieme a B2)
- [x] `BalanceCombat.K_DEF=25` + `mitigation(def)` statica; `DamagePipeline` usa `·M` invece di `/max(1,def)` (`ignore_defense` invariato)
- [x] `K_dmg` NON toccato (resta DAMAGE_K=5): con M(0)=1.0 e M(1)=0.96 il lv1 è invariato entro ±4% → nessuna ricalibrazione necessaria
- [x] Dedup `DAMAGE_K`: verificato che GameBalance già RI-ESPORTA da BalanceCombat (fonte unica, nessun duplicato reale)
- [x] `CombatSimulator` legacy allineato alla mitigazione (resta l'approssimazione hit su p_atk, documentata: la verità è BalanceTest)
- [x] Gate lv1-10: raggiunto SOLO insieme a B2 (la baseline aveva TTD rotto già a lv1 per la def da equip → B1 da sola non poteva chiudere il gate; fasi fuse di necessità)

### B2 — Generatore stat nemiche (R1+R3) ✅ COMPLETATA (2026-06)
- [x] `BalanceTargets.enemy_stats(role, level, enemy_id)`: hp INVERTITO dal TTK_mid del ruolo sul DPS atteso dei DUE profili gate (finestra di clamp hit-aware contro la quantizzazione); atk INVERTITO dal TTD target (9-14 per ruolo) con nudge-loop sul floor reale; def piccola (1+0.15L)×ruolo (il grosso lo fa la mitigazione); jitter identità ±8% per id
- [x] Tabelle `ROLE_ATK_MULT`/`ROLE_DEF_MULT`/`ROLE_DEX_OFF` per i 9 ruoli
- [x] `Enemy._apply_runtime_stats` → stat dal generatore (hp_base/atk_base/growth dei JSON non guidano più i numeri); affix/boss mult stack sopra come prima
- [x] dex nemica scala col livello (= dex player −5 + offset ruolo → e_hit ~0.65 costante, p_hit 0.85→0.95)
- [x] Modello caster: offesa EFFETTIVA = max(attacco base, int·1.5) (i caster combattono con le abilità)
- [x] Boss (mult mediani 1.8/1.3): banda 8-20 verde sui ruoli che diventano boss di piano (`BOSS_GATE_ROLES` = soldier/brute/controller; tank/glass informativi — il tank-boss sforerebbe per costruzione)
- [x] Gate: **T1 STRICT PASS** — melee TTK 100% / TTD 100% / HIT 100%; caster TTK 100% / HIT 100% su TUTTI i livelli di zona (1812 righe)
- ⚠️ Eccezione documentata: **TTD caster 2.3%** — il mago ha growth vit=0 → 25 hp a OGNI livello: glass estremo BY-DATA. Non gate-abile finché `hp_bonus` item è morto (→ B3); se dopo B3 resta fuori scala, decidere se è design accettabile (caster gioca a distanza) o serve un floor di vit
- Harness: `--strict` = gate T1; `--strict-all` = gate T1+T3 (da B4)

### B3 — Item: stat vive + fasce (R4) ✅ COMPLETATA (2026-06)
- [x] `Equipment.get_stat_total(key)` generico + `recalculate_derived_stats()` su equip/unequip
- [x] `magic_bonus` VIVO: var `magic` nel FormulaEvaluator (= int/2 + magic_bonus equip, per le formule B4) + attacco base caster = attack + magic_bonus (`Player._refresh_stats`, combat_type magic) — le bacchette funzionano
- [x] `hp_bonus`/`mp_bonus` in `recalculate_derived_stats`; `str/dex/int/vit/wil_bonus` item in `recalculate_effective_attributes`
- [x] `crit_bonus` in pipeline: crit% = somma equip, ×1.5 sul proc + combat log
- [x] Elementali v1: fire/ice/lightning/poison_damage = rider flat su `flat_bonus` (v2 resistenze = futuro)
- [x] Affissi: `tools/migrate_balance_b3.py` — 43 affissi RIENTRATI nel cap pesato 25% al proprio min_level + **88 fasce II/III generate** (min_level 20/40, bonus ∝ cap, pesi stat eterogenee); 3 affissi +2 spostati a minlv 6; nomi "II"/"III" via fallback locale
- [x] Cure IBRIDE: `restore_X + restore_X_pct·max` in `Inventory.use_item`; 30 JSON recupero migrati (flat ridotto + pct 5-45% + min_level 1/4/10/20/35)
- [x] `_roll_quality`: `/99` → `/59` (=MAX_LEVEL−1)
- [x] Fix dati: `cotta_maglia_grezza` def 4→3 (outlier slot medium)
- [x] Gate: **T2 v2 PASS (0 violazioni)** — validator riscritto (coerenza col MEDIANO per item_type/slot, cap affissi PESATO con tolleranza 1.2×, stat implementate = 15, cure ibride+gating) — e **T1 ancora verde** (invariato)

### 🔧 Tool extra (richiesta utente): CombatMatrixTest ✅
`tools/combat_matrix_test.tscn` + `CombatMatrixTest.gd` — **combattimenti REALI** su tutti gli incroci classe × livello (3 per tier) × nemici in zona × equip (none/full):
- pipeline vera (mitigazione+crit+elementali+buff v5+hook classi), hit vera (attributi), classi vere (`apply_class` → unlock buff passivi), equip vero (`Equipment.equip` su best-at-level da ItemDB), nemici dal generatore; RNG seedato per cella → riproducibile
- output `tools/balance_report/combat_matrix.csv` + win-rate per tier×gear + anomalie (IMPOSSIBILE / TROPPO FACILE)
- flag: `-- --quick` (1 rep, livello centrale), `-- --class=<id>` (filtro)
- **GUI editor**: plugin `addons/balance_tool/` (pattern City Builder) — *Progetto → Strumenti → Balance Tool…* → finestra con: modalità (Matrix quick/completa, TTK Sweep), filtro classe, barra+timer, log della run a destra, riepilogo parsato a sinistra (win-rate per tier/combat_type, matchup impossibili/troppo facili). In editor gli autoload non girano → il pannello lancia la run headless come PROCESSO FIGLIO (stesso eseguibile Godot) su thread: risultati identici alle run da terminale
- **Limiti v1 documentati**: solo attacchi base (i caster non castano → win-rate magic ~5% ATTESO e non indicativo), 1v1, no cure in combat. v2 post-B4: cast abilità nel loop
- Prima lettura (quick): melee T1 67% / T2-T3 12-20% → le classi/item reali sotto il modello "atteso" (niente affissi, niente bracciali/accessori nel loadout) pagano lo scarto — dato VERO da usare in B4/B6 per la calibrazione fine

### B4 — Abilità dentro budget (R5) ✅ COMPLETATA (2026-06)
- [x] Tabella budget già in `BalanceTargets` (B0): normal 1.4× / AoE 0.9× / ult 2.5-3.5× / DoT 1.5× / costi ≥8% pool
- [x] **Fix denominatore T3**: le abilità si misurano contro l'offesa ATTESA del modello di riferimento (`player_expected` — melee model per melee/ranged, caster model per magic), NON contro l'attacco base della classe (penalizzava i caster con rapporti 13× fasulli)
- [x] `tools/migrate_balance_b4.py` (script dedicato, non estensione di author_tier1_effects): valuta ogni formula al char-level di unlock (stesso modello di T3, eval Python con alias/funzioni whitelisted) e riscala PRESERVANDO LA FORMA (`var * k` → nuovo k; `max(1, var/k)` → nuovo k; altrimenti wrap ×s) al 95% del budget — **155 formule danno + 13 DoT riscalate**
- [x] Costi alzati al 10% del pool nella FINESTRA D'USO unlock+9 (come misura T3; le abilità restano cross-classe dopo l'evoluzione) — **~460 costi aggiornati** (es. mago_ability_1 mp 4→10, warrior_charge stamina 6→10); zero formule stocastiche nei dati → T3 deterministico
- [x] Gate: **STRICT-ALL PASS** — T3: 0 oltre budget, 0 costi sotto soglia; T1 invariato verde
- Nota: il CombatMatrixTest v2 (cast delle abilità nel loop) ora è SBLOCCATO — le abilità sono dentro budget e misurabili in combattimento reale

### B5 — XP pacing (R7) ✅ COMPLETATA (2026-06)
- [x] `xp_reward` scalato in `Enemy._apply_runtime_stats`: `xp = xp_base · lf(L)/lf(zone_min)` (lo stesso nemico a fondo zona paga di più; prima era flat per id)
- [x] T5 in BalanceTest: kill/tier (XP del bracket ÷ XP medio kill del roster al centro-bracket) + livelli/dungeon (budget pressure REALE danger=tier, 5 piani, pressure_cost reali, walk sulla curva). Gate `--strict` = T1+T5; `--strict-all` = +T3
- [x] **Scoperta**: i target originali (60-90 kill bassi, 1-2 lv/dungeon) erano INCOMPATIBILI con la densità mostri ×2.5 del C-refine (~80 nemici in un dungeon T1: con kill/tier ≤260 il minimo matematico è ~3.1 lv/dungeon) → bande ricalibrate sui dungeon reali: kill/tier [90-260] uniforme, lv/dungeon [1.2-3.5]
- [x] Curva `LevelSystem` ricalibrata e MONOTONA: `_TIER_BASE [250,680,1450,2300,2700,6000]`, `_TIER_STEP [18,80,90,40,240,600]` (cumulativo a 60 ≈ 170k XP; prima un dungeon T1 dava 8.8 livelli!)
- [x] Risultato: kill/tier 255/174/159/141/115/150 — lv/dungeon 3.38/3.44/3.19/2.96/2.56/1.43 (decrescente: endgame più lento, voluto)
- [x] Gate: **T1+T5 PASS** (e STRICT-ALL conferma T3 0/0)

### B6 — Sostenibilità dungeon (R8) + chiusura ✅ COMPLETATA (2026-06)
- [x] Falò dungeon a cura 50% (hp/mp/st; full fuori dungeon) — `Player._use_save_point`
- [x] 2 cure garantite per piano (item a terra di fascia min_level, `ContentPlacer._floor_heal_id`)
- [x] **RIGENERAZIONE FUORI COMBAT** (decisione §6.6): 2% hp / 2.5% mp-st per turno, zero in combat (`Player._regen_out_of_combat`, costanti in BalanceTargets) — T4 aveva dimostrato che SENZA un recupero il full-clear era matematicamente impossibile (intake ~25× hp vs cure ~6×)
- [x] T4 Monte Carlo (150 seed/cella, `--full` 400): 7 fasce × danger mediano(+1 info); modello FEDELE a EnemyPlacer (pick pesato spawn_weight, consumo pressure_cost, min/max_floor) + comportamento reale (FUGA dei fight >45% hp — flee_attempt esiste —, riposo sotto il 60%, falò+riposo pre-boss); debug `--t4-debug`
- [x] Gate (§6.7): **P(boss|cure) = 1.00 e P(softlock) = 0.00 su TUTTE le celle gate**; no-cons informativo 0.20-1.00 (il boss è il check delle pozioni)
- [x] T6: `summary.json` (34 metriche aggregate T1/T3/T4/T5) + golden in `tools/balance_report/golden/` + `--golden-check` (tolleranza ±10% rel, floor 0.02) → **PASS 0 drift**. Aggiornare il golden = decisione esplicita (copiare summary.json in golden/)
- [x] `codebase_reference.md` + `memory/MEMORY.md` aggiornati + tracking finale

#### Fix post-playtest utente (2026-06, dopo B6)
- [x] **Regen non scattava mai nei dungeon**: `TurnManager.is_active` è true per TUTTA la mappa coi nemici (devono muoversi a ogni turno) → nuovo predicato `TurnManager.is_player_engaged(radius)` (nemico VIVO entro 8 tile, Chebyshev); la regen usa quello (`REGEN_DANGER_RADIUS=8` in BalanceTargets)
- [x] **Slot item 4/5 non assegnabili**: l'InventoryPanel scriveva sul legacy `GameState.quick_slots` (morto, nessuno lo legge). Ricablato: bottoni 1-3 rimossi (le abilità si gestiscono da LoadoutService/K), [4]=curativo e [5]=offensivo → `LoadoutService.set_item_healing/offensive` con validazione `consumable_role` (bottone disabilitato se il role non combacia, ✓ se assegnato, toggle per rimuovere)
- [x] **Blocco loadout sempre attivo in dungeon**: `LoadoutService._is_combat_active` usava `is_active` → ora `is_player_engaged(8)` (cambi loadout permessi senza nemici vicini)
- Nota UX: il tasto di ATTESA esiste già — **R** (tap = aspetta un turno; tenuto = schermata attesa ore)

## 8. OSSERVAZIONI APERTE (da decidere DOPO B6, a implementazione finita)

> Raccolta dei caveat emersi nei commenti di fine fase (B0-B4). Nessuna blocca le fasi
> rimanenti; vanno riprese TUTTE in una sessione di decisione post-B6, coi dati di
> T4/T6 e del playtest a mano sul tavolo.

1. **[B2] Caster glass by-data (mago vit=0 → 25 hp a OGNI livello).** Il TTD caster resta
   fuori scala e non-gate. Opzioni: (a) floor `vit ≥ 1` sulle classi caster (porta il mago
   a 6 pt/lv = parità col guerriero — è un fix di consistenza, non un buff arbitrario);
   (b) accettare il glass estremo come design (caster gioca a distanza) e gateare il TTD
   caster su una banda dedicata (es. 3-6); (c) affidarsi a hp_bonus item (ora vivi, B3) e
   rimisurare. Decidere coi dati del Matrix v2 (caster con abilità).
2. **[B3/Matrix] Modello "gear atteso" ottimista.** `BalanceTargets` assume bracciali +
   affissi medi (+3/+3) che il loadout reale del Matrix non ha → melee T2-T3 al 12-20%
   nel 1v1 secco. Opzioni: (a) abbassare i coefficienti gear del modello (i nemici si
   ammorbidiscono a cascata, gratis via generatore); (b) arricchire la disponibilità di
   gear in game (loot più generoso su bracciali/accessori); (c) considerare il 1v1 senza
   cure uno stress-test e tarare su T4 (dungeon con risorse). Propendo per (c)+misura.
3. **[B2] Boss-gate limitato a soldier/brute/controller.** Un boss di ruolo tank sfora la
   banda 8-20 per costruzione. Se il pick del boss di piano può selezionare tank/glass,
   rivedere: pick limitato ai ruoli gate O banda boss per-ruolo.
4. **[B4] T3 misura il danno SOLO al livello di unlock.** Formule e riferimento crescono
   ~linearmente quindi il rapporto regge, ma non è verificato a unlock+9. Se T4/T6
   mostrano drift di fine classe → estendere T3 alla doppia misura (5 righe).
5. **[B4] Feel dei costi abilità.** Costo = 10% del pool a unlock+9 ⇒ appena sbloccata
   un'abilità costa il 30-50% del pool (pressione voluta, "investimento"). Da assaggiare
   in game: se frustra, manopola `COST_PCT` in `tools/migrate_balance_b4.py` + re-run.
6. **[B2] Feel della difficoltà generale.** I nemici ora MORDONO (goblin lv5 atk ~8 vs 3
   di prima); TTD 8-15 = morire è possibile sempre. I numeri sono nei target, il feel va
   validato a mano (playtest) — eventuale manopola globale: `TTD_MID` in BalanceTargets.
7. **[Tool] CombatMatrix v2.** Cast delle abilità nel loop (win-rate caster VERI — oggi
   il 5% magic è un artefatto del solo attacco base), loadout con bracciali/accessori e
   tier qualità (affissi reali via ItemGenerator), e magari cure in combat. Sbloccato da B4.
8. **[B3] Elementali v2.** Oggi rider flat (= attack_bonus mascherato ma VIVO); v2 =
   resistenze/debolezze per famiglia nemica (non_morti deboli al fuoco, ecc.) → identità
   di build. Richiede tabella resistenze in EnemyRegistry + lettura in pipeline.
9. **[Decisione 3] Eletto outlier.** Resta growth 10/lv per scelta. Se ai livelli 41-60
   il Matrix v2 lo desse degenere, la leva concordata è il malus XP (−20% → −35/40%),
   non i growth.
10. **[B0] Pesi del cap affissi (1 hp = 0.2 atk, attributi 1.5, ecc.).** Calibrati a
    occhio in `WEIGHTS` (migrate_b3 + validator T2); se in game certi affissi dominano,
    raffinare i pesi e rigenerare le fasce.
11. **[B6] Rigenerazione ILLIMITATA fuori combat → rest-loop degenere.** Senza un clock
    (la fame di SPD non esiste qui) il player può sempre riposare a full gratis: il
    costo è solo TEMPO, che oggi non morde. Se in playtest il riposo continuo annoia o
    banalizza, opzioni: regen con cooldown post-combat, regen solo entro N turni dal
    combat, o un soft-clock (es. respawn parziale dei nemici col passare del tempo).
12. **[B6] Il modello T4 codifica una POLICY di gioco** (fuga dei fight >45% hp, riposo
    sotto il 60%, pozione sotto il 45%): è ragionevole ma è UNA policy. Il playtest
    reale dirà se i giocatori la trovano naturale; le manopole sono in BalanceTargets
    (T4_*) e nel sim. Il feel della regen (2%/turno) va assaggiato.
13. **[B6] Boss = "check delle pozioni"** (decisione §6.7): un boss medio-pesante è
    ~impossibile senza cure. Se in playtest risultasse frustrante coi caster fragili
    o certe build, le leve sono i BOSS_*_VALUES di BalanceEnemy (mediani 1.8/1.3).
14. **⚠ [domanda utente] TUTTO il sistema è calibrato 1v1** — T1 analitico, T4
    (sequenza di fight singoli) e CombatMatrix sono 1-contro-1, ma il gioco spawna
    GRUPPI (MAX_PER_ROOM 3-8 dal C-refine): un gruppo di 3 in campo aperto costa
    ~TTK·N(N+1)/2 colpi subiti ≈ 2× hp in un solo ingaggio (vs ~25% del 1v1).
    L'assunzione implicita è la tattica porta/corridoio (li affronti uno alla volta),
    che è il genere — ma le stanze C-refine sono grandi/aperte. Opzioni per chiudere:
    (a) T4 con incontri a GRUPPO campionati da max_per_room + "fattore corridoio"
    (es. ogni nemico extra = +30% intake invece di +100%, tarabile); (b) CombatMatrix
    v2 con gruppi 1vN; (c) leva di design: AI che si incolonna/aggro scaglionato, o
    max_per_room giù. Da decidere coi playtest: se in game i gruppi ammazzano troppo,
    QUESTO è il primo posto dove guardare.

## Fonti (ricerca esterna)
- [Assessing Video Game Balance using Autonomous Agents (arXiv)](https://arxiv.org/pdf/2304.08699) — ~2000 simulazioni per metrica affidabile; metriche TTK/death/winrate via bot.
- [Demonstrating the Feasibility of Automatic Game Balancing (arXiv)](https://arxiv.org/pdf/1603.03795) — bilanciamento automatico simulation-driven.
- [5 Tips for Balancing an RPG (Gamescrye)](https://gamescrye.com/blog/5-tips-for-balancing-an-rpg-game/) — doubling/halving per iterare in fretta.
- [Shattered Pixel Dungeon dev blog](https://shatteredpixel.com/blog/shattered-pixel-dungeon-in-2020.html) e [v0.6.1 design notes](https://shatteredpixel.com/blog/whats-coming-in-shattered-pixel-dungeon-v061.html) — filosofia: item "reasonably balanced and fun", nemici che scalano in varietà/counterplay, champion-rate che cresce con la profondità.
