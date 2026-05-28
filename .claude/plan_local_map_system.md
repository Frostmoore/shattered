# Piano: Local Map System (v2)

**Stato**: **PROMOSSO A CENTRALE** post-redesign (`redesign_system.md`). Tutta la varietà di gameplay (combat, NPC, loot, quest, dungeon entry) vive qui.

**Dipendenze**: Overworld System v2 (espone siti) · Enemy System ✓ · Loot System ✓ · NPC System · Item System

---

## Obiettivo

Le **local map** sono il **vero spazio di gioco**. L'overworld 300×300 è solo un hub di navigazione: il player non combatte mai lì sopra. Quando arriva su un **sito** dell'overworld preme un tasto (`E`) ed entra nella local map associata.

Una local map è una **scena di gioco** (BaseMap-based) con:
- NPC interagibili
- Nemici (quando applicabile)
- Loot
- Eventuali ingressi a sub-location (taverna, magazzino, tempio) o **ingresso a un dungeon**
- Transizione di uscita verso l'overworld

---

## Tipi di local map

| Tipo | Site su overworld | Dimensione | Contenuto | Persistenza |
|------|---|------------|-----------|--------------|
| `city` | ✓ | ~100×100 | NPC, vendor, quest giver, vie, edifici, ingressi sub-location | ✓ persistente (NPC, edifici) |
| `settlement` | ✓ | ~70×70 | NPC ridotti, 1-2 vendor, no servizi avanzati | ✓ persistente |
| `dungeon_entrance` | ✓ | ~50×50 | Mini-mappa di superficie (es. ingresso grotta, rovina di superficie, scala). Pochi/zero NPC. Una "scala/porta" verso il dungeon vero. | ✓ persistente |
| `wild_site` | ✓ | ~40×60 | Accampamento bandit, tana bestie, rovina minore. Combat + loot. | ✓ persistente (clear state) |
| **`encounter` (?)** | ✗ | piccola | **DA DECIDERE**: in v2 niente random encounter sull'overworld. Se servono encounter narrativi (forced quest), si usano comunque local map ma triggerate da quest, non da movimento. | varia |

**Niente più**: `clearing` random, `wilderness_camp` (camping rimosso), incontri durante fast-travel.

---

## Workflow

```
Player su tile sito overworld → preme E → BaseMap si carica
                                             ↓
                              ┌────────────────────────────────┐
                              │  LocationRegistry.get_or_      │
                              │  generate(site.local_map_id)   │
                              └────────────┬───────────────────┘
                                           ↓
                            Hand-crafted template?           Procedural?
                                   ↓                              ↓
                            Carica MapData              EncounterGenerator
                            dal template                .generate(site_type, rng)
                                           ↓
                                     player spawnato sul tile entry
                                           ↓
                                Esplori, parli, combatti, looti
                                           ↓
                          Premi E sulla transition exit → torni overworld
                          (lo stato della local map è salvato in LocationRegistry)
```

---

## Templates handcrafted

Le **city**, **settlement**, **dungeon_entrance** e alcuni **wild_site** sono **template handcrafted** piazzati proceduralmente sull'overworld:

- I template vivono in `data/local_maps/<tipo>/<nome>.json` o come `.tscn` con MapData embedded
- Esempio: `data/local_maps/settlement/village_alpine.tscn` = layout di un villaggio di montagna
- Per ogni tipo di sito ci sono **5-8 template** variati per stile (montano, costiero, fluviale, boscoso, ecc.)
- WorldGenerator pesca il template appropriato per ecoregione + signoria + tipo di sito
- Il template ha **slot di personalizzazione** procedurale: NPC sostituibili, oggetti randomizzati, faction-coloring

I **wild_site** procedurali (campi banditi non specifici di una quest) restano generati da `EncounterGenerator` (vedi sotto).

---

## EncounterGenerator (resta utile)

Per i **wild_site** procedurali (foreste, grotte esterne, accampamenti banditi minori) si riusa il generatore:

```gdscript
# scripts/world/generators/EncounterGenerator.gd
static func generate(type: String, rng: RandomNumberGenerator,
        player_level: int, params: Dictionary) -> MapData:
    match type:
        "bandit_camp":   return _gen_camp(rng, player_level, params)
        "creature_lair": return _gen_lair(rng, player_level, params)
        "surface_ruins": return _gen_ruins(rng, player_level, params)
    push_error("EncounterGenerator: tipo sconosciuto: " + type)
    return MapData.new()
```

Sub-tipi `clearing` e `wilderness_camp` **rimossi** (no encounter random, no camping).

---

## Persistenza

| Tipo | Persistenza |
|------|-------------|
| `city`, `settlement`, `dungeon_entrance`, `wild_site` | **Tutti persistenti** — registrati in `LocationRegistry` con stable ID (es. `site_<seed>_<x>_<y>`). Stato (nemici morti, loot prelevato, NPC morti, quest flags) salvato in `LocationState`. |
| **wild_site clear**: una volta sconfitti i nemici, il sito può cambiare aspetto sull'overworld (glyph diverso) o restare visitabile per loot residuo. |
| Niente più local map "throwaway" (no random encounter, no clearing). |

---

## Rendering local map

Stesso `MapRenderer` esistente. `map_type` accettati:
- `"city"` (palette city già esiste)
- `"village"` o `"settlement"` (palette village)
- `"building"` (palette interno, per sub-location dentro città)
- `"encounter"` o `"wild_site"` (palette outdoor wild)
- `"dungeon_entrance"` = `"village"` palette se è una piccola comunità sul posto, o `"encounter"` se è solo una bocca di grotta

Day phase tint funziona normalmente (giorno/sera/notte) — è solo flavor visivo (vedi `plan_time_system.md`).

---

## Time avanzamento entrando in local map

- Entrare in un sito da overworld: **costo time TBD** (probabilmente piccolo, es. 15 min) — solo per far avanzare day phase
- Niente needs decay (sistema needs rimosso)
- Combattere / esplorare dentro la local map: avanza time normale come nei dungeon (1 turno = N minuti dipende dal contesto)
- Uscire: torni sul tile overworld di origine

---

## Uscita

Ogni local map ha **almeno una** transition verso `target_id = "overworld"` `target_position = <tile overworld del sito>`. Player la usa come una scala normale.

Dentro `city`/`settlement` ci possono essere **multiple uscite verso overworld** (porte cittadine), opzionalmente.

---

## NPC nelle local map

- NPC interactabili come oggi (dialogo, vendor, quest giver)
- Vendor crafter (`blacksmith`/`armorer`) interagiscono → apre `CraftingMenu` (vedi `plan_crafting_system.md`)
- Vendor normali → apre `VendorMenu`
- Quest giver → apre dialogo + offre quest
- Crime system attivo dentro city/settlement con NPC civili → vedi `plan_crime_system.md`

---

## Sub-location (taverne, templi, magazzini)

Dentro una `city` o `settlement` ci possono essere **edifici interagibili** che sono **mini-local-map separate**:
- Tile speciale con glyph (es. `T` per taverna, `+` per tempio, `$` per banco)
- Player preme E → carica `data/local_maps/building/<nome>.tscn`
- Esempio: taverna ha proprio NPC, eventuali quest giver dedicati
- Uscita ritorna nella city/settlement parent

Queste sono **`map_type = "building"`**.

---

## Dungeon entrance

Il `dungeon_entrance` è un caso speciale: una local map di superficie piccola (~50×50) che contiene **un solo elemento chiave**: l'ingresso al dungeon (una scala, una porta, un portale).

- Il player entra dal site sull'overworld
- Esplora la local map (può esserci qualche nemico di scorta o NPC tipo "guardiano della rovina")
- Trova l'ingresso → preme E → entra nel **dungeon vero** (multi-piano persistenti)
- Uscita dal piano 1 del dungeon ritorna nel `dungeon_entrance`, non sull'overworld
- Solo uscendo dal `dungeon_entrance` torni all'overworld

Questa struttura a **3 livelli** (overworld → dungeon entrance → dungeon piani) garantisce che **gli ingressi dungeon non siano mai sull'overworld** come voluto dal redesign.

---

## Fasi di implementazione

### Fase 1 — Infrastruttura base
- [ ] Definire i `site_type` nel Site struct (vedi `plan_overworld_system.md`)
- [ ] Estendere `LocationRegistry.get_or_generate` per riconoscere ID di tipo `site_<...>` e caricare template / generare procedurale
- [ ] Aggiungere `local_map_state` Dictionary al Site (salvato in WorldData)
- [ ] Hook in WorldManager: tile overworld con sito → premi E → `change_map(site.local_map_id)`

### Fase 2 — Wild site procedurali
- [ ] Riusare `EncounterGenerator` rimuovendo `clearing` e `wilderness_camp`
- [ ] Sub-tipi: `bandit_camp`, `creature_lair`, `surface_ruins`
- [ ] Pool nemici per ecoregione/faction (default: `fuorilegge` per camp, `bestie` per lair, vario per ruins)

### Fase 3 — Template handcrafted
- [ ] Creare cartella `data/local_maps/<tipo>/`
- [ ] 1-2 template di prova per `city` e `settlement`
- [ ] Sistema di slot personalizzazione (NPC pool, faction tinting)
- [ ] Loader nel WorldGenerator: scegli template per ecoregione + faction

### Fase 4 — Sub-location (building)
- [ ] Tile glyph per edifici (T, +, $)
- [ ] Transizione city → building
- [ ] Almeno una taverna template + un tempio template

### Fase 5 — Dungeon entrance
- [ ] Template `dungeon_entrance` outdoor
- [ ] Transizione `dungeon_entrance` → dungeon piano 1 (riusa sistema dungeon esistente)
- [ ] Transizione di ritorno: piano 1 esce nel dungeon_entrance, non sull'overworld

### Fase 6 — Verifica
- [ ] Camminare overworld → premere E su site → caricare local map corretta
- [ ] Uscire dalla local map → tornare sul tile overworld di origine
- [ ] Stato persistente: nemici uccisi restano morti, loot prelevato resta prelevato
- [ ] Combat dentro local map funziona come oggi nei dungeon
- [ ] Dungeon entrance → dungeon piano 1 → uscita ritorna in dungeon entrance

---

## Sistemi rimossi rispetto al v1

- ❌ Random encounter durante movimento overworld → no, zero combat su overworld
- ❌ `clearing` encounter type → rimosso
- ❌ `wilderness_camp` (camping) → rimosso
- ❌ Hook needs system (food/water/temperature in clearing) → rimosso
- ❌ Hook travel system → rimosso

---

## Questioni aperte

- **Dimensioni esatte per ogni tipo** (city 100×100? Vediamo se basta)
- **Quanti template per tipo** (proposta: 5-8 per `city`/`settlement`, 3-5 per `dungeon_entrance`)
- **Wild site post-clear**: il glyph sull'overworld cambia? Si possono respawnare i nemici dopo X giorni? Default: no respawn, sito resta visitabile per loot residuo finché non si esce dal mondo
- **Locked sites**: alcuni site possono richiedere una quest per essere accessibili? (Es. un monastero accessibile solo dopo aver ricevuto invito)
