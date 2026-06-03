# Piano — Redesign generazione procedurale dungeon (SPD-style)

**Data**: 2026-06-02
**Branch**: `project-redesign`
**Stato**: **APPROVATO** + review esterno recepito + Q&A di design chiuso (2026-06-02). Pronto per la **Macro-fase A** al tuo via.
**Vincolo cardine**: non rompere i **sistemi che consumano il generatore** (enemy generation, balance, loot, rendering, save) — si estende per addizione. La BC coi *salvataggi vecchi* **non** è un requisito (nessuna partita salvata); il vincolo forte è la **persistenza deterministica dei dungeon nel mondo** (§0).
**Fonti studiate** (codice reale): repo `00-Evan/shattered-pixel-dungeon`, cartelle `levels/{rooms,builders,painters}` + `RegularLevel.java`, `Dungeon.java`. Vedi §2 e Sorgenti.

---

## 0. TL;DR

Il generatore attuale è un **BSP di rettangoli identici + MST di corridoi a L**: stanze tutte uguali, nessun tipo, nessuna varietà di tile, topologia poco intenzionale. SPD usa **Initialize → Build → Paint**: Room tipizzate, Builder di topologia (loop/figure-8/linea), Painter tematici. Si porta qui **senza toccare lo stack enemy/balance/loot**: `DungeonRoom` espone un `Rect2i` e si emettono i 3 indici (entrance/boss/exit) → `EnemyPlacer`/`ContentPlacer` invariati; gli arricchimenti sono additivi. Balance numerico = **fuori scope**.

### Determinismo & persistenza (requisito FORTE)
- Un dungeon si genera **una sola volta** (seed `world_seed ^ hash(site_id)` + stride per floor), si **serializza nel mondo** (`MapData`) e **non si rigenera mai più**.
- Garanzia: **stesso mondo = stesso dungeon**, per lo stesso personaggio, per **altri personaggi nello stesso mondo**, e attraverso **save/load**.
- Doppia rete: (a) persistenza (già generato → caricato as-is); (b) generazione deterministica da `(world_seed, site_id)`. Il pipeline dev'essere **puramente seeded** (niente `Time`/`randi` globale/ordine da instance-id).
- BC coi salvataggi vecchi: **non** è un requisito.

### Decisioni approvate (2026-06-02)
- **Ambizione**: redesign **completo** (Macro-fasi A→F).
- **Tile/terreno**: vocabolario **City Builder** (`categoria*16+variante`), **cosmetico** (collisione per categoria, `BLOCKED_CATS=[1,2,3,4,7]`; **buca = bloccante**). Stesso set delle città → un solo tileset.
- **Tile a livelli (z-index)**: il modello tile è **multi-layer** — layer base (terreno) + layer overlay per oggetti/decori, con **z-index** dato dall'ordine dei layer. Il renderer **compone dal basso in alto** → si possono mettere **oggetti sopra qualunque tile** (e in futuro sprite sovrapposti, es. pavimento + tappeto + vaso). Le entità/props si disegnano sopra tutti i layer.
- **Dimensioni**: dungeon **più grandi/più piani** (retune `BalanceDungeon.gd`), strutturale, non balance.
- **BSP**: affiancato come fallback.
- **Invariante Entrance → Boss → Exit** (fallback se <3 stanze).
- **Debug subito**: viewer + sezione DebugScreen + validator/metriche già in Macro-fase A.

### Scelte di design — Q&A (2026-06-02)
- **A1** Ingresso: si **tiene il piano di superficie** (`loc_<site>`) come oggi.
- **A2** Navigazione: **libera su/giù** tra i piani.
- **A3** Difficoltà: **sistema a budget basato sul livello del personaggio** (già esistente: pressure-budget + stat nemici calcolate all'ingresso) — **preservato**. Dimensioni di riferimento ok (rebilanciabili).
- **A4** Boss: **all'ultimo piano**; **mini-boss** opzionali per tipo; il tipo **`lair`** è **mono-piano** col boss.
- **B1** Tipo dungeon (cave/ruin/crypt/tower/lair): **bioma overworld + `danger_rating` + un po' di random**.
- **B2** Tile: **set tematici ricchi** per tipo (non solo il set base).
- **B3** Props: **interagibili dove ha senso** — barili/casse **rompibili** (attaccandoli), chest lootabili, altari/lapidi/iscrizioni con **testo**. → richiede un **sistema flavor-text** (§5.9).
- **C1** Special room: **opzionali, su rami laterali** (mai obbligatorie/sulla critical path).
- **C2** Vault: la **chiave sta su un piano PRECEDENTE** (cross-floor) e **sempre su un tile raggiungibile apertamente** (mai in una stanza segreta, mai dietro un'altra porta chiusa). **Regola anti-softlock**: la critical path (entrance→exit/boss) **non richiede chiavi**; se una porta chiusa fosse *obbligatoria* per proseguire, la sua chiave è **garantita raggiungibile prima** della porta su percorso aperto. Le chiavi non finiscono **mai** in stanze segrete. Verificato dal `DungeonValidator`.
- **C3** Stanze segrete: **scoperta passiva** (per prossimità).
- **C4** **Level feelings: SÌ** (large/dark/secrets/lush…). **Trappole: NO** (escluse del tutto dal redesign).

---

## 1. Obiettivo e motivazione

| | Attuale | Target (SPD-style) |
|---|---|---|
| Stanze | Rettangoli identici (BSP) | Oggetti tipizzati con forme e ruoli diversi |
| Topologia | MST + loop random, corridoi a L | Builder intenzionali (loop/figure-8/linea), entrance↔exit agli estremi |
| Entrance/Boss/Exit | Euristica "stanza più lontana" | Posizionati dal builder by-design |
| Porte | 30% random | `DoorPlacer` sulle connessioni reali (incl. chiuse/segrete) |
| Tile | Solo muro/pavimento (1 livello) | Vocabolario City Builder, **a livelli (z-index)** + set tematici ricchi per tipo |
| Props | Solo chest | Barili/casse rompibili, altari/iscrizioni con testo (flavor-text) |
| Dimensioni | Piccoli/brevi (low-level → `tiny` 35×25, 2 piani) | Più grandi, più piani, profili per tipo |
| Tipi dungeon | Non differenziati | cave/ruin/crypt/tower/lair → builder+painter+stanze diversi |
| Stanze speciali | Nessuna | Tesoro, guardia, santuario, segrete, vault con chiave |
| "Feeling" globale | Nessuno | Large/dark/secrets/lush (NO trappole) |

---

## 2. Come funziona SPD (studio del codice)

### 2.1 Tre fasi in `Level.create()`
1. **Initialize** — `RegularLevel.initRooms()` decide *quali* stanze esistono: 1 `EntranceRoom`, 1 `ExitRoom`, N `StandardRoom`, M `SpecialRoom`, eventuali `SecretRoom`/`ShopRoom`. Quantità da depth + *feeling*.
2. **Build** — `RegularLevel.builder()` assegna **coordinate** evitando overlap e definisce le **connessioni** (grafo).
3. **Paint** — un `Painter` di regione scrive il terreno nell'array `map`, piazza le **porte** sulle connessioni, aggiunge decori; `buildFlagMaps()` deriva i bool-array (passable/solid/los).

### 2.2 Gerarchia `Room`
`Room` (astratta: `connected`, `neighbours`, taglia NORMAL/LARGE/GIANT, min/max W/H) → `EntranceRoom`/`ExitRoom`, `StandardRoom` (tante forme), `ConnectionRoom` (corridoi di prima classe), `SpecialRoom` (Treasure/Armory/Library/Statue/Pit/Vault/Crypt…), `SecretRoom`, `ShopRoom`.

### 2.3 Builder
`Builder` (helper overlap/neighbours) → `RegularBuilder` (pesa branch vs loop, posiziona entrance/exit/shop) → `LoopBuilder` (anello + branch, entrance/exit opposti), `FigureEightBuilder` (due anelli), `LineBuilder` (catena).

### 2.4 Painter
`Painter` (base + helper `fill/set/drawLine`) → painter di regione (acqua/erba/decori per depth + feeling; porte sulle connessioni).

### 2.5 Distribuzione contenuto
`createMobs()` (mobLimit per feeling, perimetro sicurezza all'entrance, rotation per depth, campioni, 25% spawn secondario) e `createItems()` (heap/chest/mimic, drop limitati, item speciali).

### 2.6 Seeding
`Dungeon.seedForDepth(depth, branch)`: seed per piano con look-ahead, push/pop dello stato RNG → riproducibilità.

> **Nota**: il nostro `EnemyPlacer` (pressure-budget + archetipi per ruolo) è più avanzato di `createMobs()`. Lo **agganciamo**, non lo buttiamo. Idem affissi/loot-budget.

---

## 3. Sistema attuale (analisi)

### 3.1 Flusso
`LocationRegistry._generate_site_dungeon(prefix)` (lazy, primo ingresso, **seed = `world_seed ^ hash(site_id)`**, condiviso da tutti i personaggi del mondo): roll floor_count + enemy_balance → pressure budgets → per floor `FloorGenerator.generate(rng, floor_num, total_floors, player_level, enemy_balance)` (size → BSP rooms → MST+loop corridoi → entrance=0/boss=farthest/exit=2nd → ContentPlacer scale/falò/chest/porte 30% → EnemyPlacer archetipi/pressure/boss/affissi → walls) → ricuce transition → **`register_prebuilt` + serializza nel mondo** (persistenza).

### 3.2 Formato `MapData`
Wall-list binario: `walls`, `transitions` (`[0]`=up, `[1]`=down), `entity_defs` (`enemy|chest|door|save_point`), `metadata` (`encounters`, `seed`), `player_start`. **Nessun layer tile**.

### 3.3 Cosa è già buono — **DA PRESERVARE**
Pressure-budget **per livello personaggio** + per floor/stanza, **archetipi per ruolo**, nemici come **spawn-template** (stat a runtime via `Enemy.setup()`), **affissi** deterministici, **determinismo+persistenza**, **encounter groups** per respawn, loot via `roll_chest_count`.

### 3.4 Cosa manca (vs SPD)
Stanze tipizzate, builder di topologia, tile-grid ricca, porte sulle connessioni, special/secret/vault/quest rooms, feelings, props interagibili, differenziazione per tipo, dimensioni adeguate.

---

## 4. Mappa degli intrecci

| Sistema / file | Ruolo | Impatto | Garanzia |
|---|---|---|---|
| `FloorGenerator.gd` | Orchestratore floor | **Riscritto** (pipeline a fasi) | Stessa firma/return |
| `RoomPlacer`/`CorridorBuilder` | BSP + MST | Incapsulati in `BspBuilder` | Conservati come fallback |
| `EnemyPlacer.gd` | Nemici | **Invariato**; opz. `archetype_hint` | Consuma `Array[Rect2i]` + 3 indici |
| `ContentPlacer.gd` | Chest/falò/scale | **Le porte escono** → `DoorPlacer`; opz. `content_tags` | Resta chest/falò/scale |
| `DoorPlacer.gd` (nuovo) | Porte su connessioni | **Nuovo** (Macro-B) | Unico proprietario delle porte |
| `MapData.gd` | Formato mappa | **Esteso** con `tile_layers` (multi-layer, z-index) | `walls` resta verità collisione (layer base) |
| `MapRenderer.gd` | Disegno | **Compositing per z-index** (base → overlay → entità), gated | Senza `tile_layers` → binario |
| City Builder encoding | Vocabolario tile | **Riusato** | Un solo tileset |
| `BalanceDungeon.gd` | Size + floor count | **Retune** (più grandi/più piani) | Solo costanti |
| `Entity`/`Inventory`/loot | Props interagibili | **Esteso**: barili rompibili, altari con testo | Nuovi `kind` entità; additivo |
| flavor-text JSON (nuovo) | Testi altari/iscrizioni | **Nuovo** `data/dungeon/flavor_text/` | Editabile a mano; random no-repeat |
| `LocationRegistry.gd` | Lazy gen + **persistenza** + stitching + respawn + **coordinamento cross-floor (chiave/vault)** | Esteso (post-pass vault/chiave) | Persistenza intatta |
| `WorldSaveManager.gd` | Save/load floor prebuilt | **Invariato** | Dungeon identico dopo save/load |
| `LocationState.gd` | Stato per-location persistito | **Esteso** (Macro-E): stato per-uid `destroyed`/`opened`/`discovered` | Riusa dead_entity_uids; salvato col mondo |
| `EnemyRegistry`/`AffixRegistry`/`Enemy.setup()` | Pool/stat/affissi | **Intoccati** | — |

### 🔑 Principio guida
> `DungeonRoom` (`id:int`, tipo, ruolo) + `DungeonConnection` (grafo fisico). La pipeline emette comunque `Array[Rect2i]` + indici entrance/boss/exit (dai ruoli) → `EnemyPlacer`/`ContentPlacer` non cambiano. Arricchimenti = campi opzionali.

---

## 5. Architettura target

### 5.1 `DungeonRoom` + `DungeonConnection`
`DungeonRoom`: `id:int`, `rect:Rect2i` (shim), `type:int`, `role:String`, `size_cat`, `neighbour_ids:Array[int]`, `archetype_hint`, `content_tags`, `paint_style`. `DungeonConnection`: `from_room_id`, `to_room_id`, `door_pos`, `corridor_cells`, `door_type` (NONE/NORMAL/LOCKED/SECRET). Builder ritorna `rooms` + `connections` + `role_to_room_id`. Indici shim **derivati dai ruoli**.

### 5.2 Room types — `const` prima, JSON poi
Enum: `ENTRANCE, EXIT, BOSS, STANDARD, CONNECTION, TREASURE, GUARD, SHRINE, SECRET, (SHOP)`. Campi: taglia, peso spawn per tipo, `archetype_hint`, `content_tags`, painter, **economia di spawn** (`rarity`, `min_floor`, `max_per_floor`, `requires_branch_leaf`, `requires_key`, `blocks_main_path`). Si parte con `const ROOM_TYPES = {…}`, JSON quando lo schema è stabile.

### 5.3 Builder interface
`build(rng, rooms, bounds) -> {rooms, connections, role_to_room_id}`. Implementazioni (una alla volta): `BspBuilder` (fallback), `LoopBuilder` (main path + branch), `LineBuilder` (tower/crypt), `FigureEightBuilder` (ultimo/opzionale).

### 5.4 Painter + tile-grid a livelli (vocabolario City Builder, z-index)
`BasePainter` (scava walls). Theme painters (`Cave/Crypt/Ruin/Tower`) emettono il **tile-grid tematico ricco**. **Modello a livelli**: `MapData.tile_layers: Array[PackedByteArray]` opzionale — ogni layer è una griglia width×height di valori `cat*16+var` (come City Builder), e l'**indice del layer = z-index** (0 = terreno base, >0 = overlay oggetti/decori; cella 0 in un overlay = trasparente). `MapRenderer` **compone dal basso verso l'alto** (base → overlay → poi le entità). Collisione sempre da `walls`, derivate dalle categorie in `BLOCKED_CATS` **sul layer base**; **buca=bloccante**. Fallback al tema binario se non ci sono layer.

### 5.5 Pipeline `FloorGenerator` v2 (stessa firma!)
`DungeonTheme.resolve(...)` → Initialize → Build → Paint → `DoorPlacer` → shim `Rect2i`+indici → ContentPlacer → EnemyPlacer → return. `rng` seeded da `LocationRegistry` → persistenza/determinismo garantiti.

### 5.6 Aggancio additivo Content/Enemy
`EnemyPlacer`: param opz `rooms_meta` → `archetype_hint`. `ContentPlacer`: `content_tags` (`guaranteed_chest`…). Le porte **non** sono più sue.

### 5.7 `DoorPlacer` — proprietà unica delle porte
Builder decide connessione → Painter scava corridoio → **`DoorPlacer`** mette l'entità porta (NORMAL/LOCKED/SECRET). Fuori da `ContentPlacer`.

### 5.8 Tooling debug — `DungeonViewer` + sezione DebugScreen
Tile "DUNGEON" in `DebugScreen.TILE_DEFS` (dati floor + metriche) + `scripts/debug/DungeonViewer.gd` (CanvasLayer come `WorldViewer`: seed `LineEdit` + Generate + selettore floor + render-mode; misura tempo gen). Lanciato come il WorldViewer.

### 5.9 Props interagibili + sistema flavor-text *(nuovo)*
- **Props interagibili** come nuovi `kind` entità in `entity_defs` (additivo): `barrel`/`crate` **rompibili** (hp basso; attaccandoli si distruggono, drop loot minore opzionale via loot budget), `altar`/`inscription`/`tomb` **testuali**, ecc. Solo dove ha senso (un altare in una shrine room, barili in un magazzino…). Render + interazione integrati con `Entity`/combat/`Inventory` esistenti. I **decori statici** (non interagibili) stanno su un **layer overlay** del tile-grid (§5.4, z-index); i **props interagibili** sono **entità** disegnate sopra tutti i layer.
- **Flavor-text pool**: file **JSON editabili a mano** in `data/dungeon/flavor_text/` (categorie es. `altar`, `inscription`, `tomb`, `note`): liste di stringhe. Selezione **casuale senza ripetizioni** (no-repeat) — dedup almeno **per dungeon** (configurabile), **seeded** (così resta persistente/identico). Se i testi finiscono → fallback generico. L'utente aggiunge testi liberamente senza toccare il codice.

### 5.10 Cross-floor: vault & chiave
La **chiave** di un vault sta su un **piano precedente** a quello del vault. Coordinamento a livello multi-floor (in `LocationRegistry._generate_site_dungeon`, dopo aver generato tutti i floor): un **post-pass** sceglie un floor `j` con vault (LOCKED) e piazza la chiave (come item/entity) su un floor `i < j`. Deterministico (seeded).
**Garanzia anti-softlock**: la chiave va su un **tile raggiungibile apertamente** del floor `i` (mai in stanza segreta, mai dietro un'altra porta chiusa). I vault sono **opzionali su branch** (C1) → anche se la chiave non si trovasse, la progressione non si blocca. Porte chiuse **obbligatorie** (sulla critical path) ammesse **solo** con chiave garantita raggiungibile prima della porta.

---

## 6. Gap analysis sintetica

| Capacità | Ora | Macro-fase |
|---|---|---|
| Pipeline a fasi + `DungeonRoom`/`DungeonConnection` | ❌ | A |
| Viewer + validator + metriche (base) | ❌ | A → completo in F |
| Room roles (`const`) | ❌ | B |
| Builder topologia (Loop → Line → Fig-8) | ❌ | B (Loop) · C (Line) · F (Fig-8) |
| Porte su connessioni (`DoorPlacer`) | ❌ (30% random) | B |
| Tile-grid **a livelli (z-index)** + set tematici ricchi | ❌ (binario, 1 livello) | C |
| Tipi dungeon + dungeon più grandi | parziale | C |
| Special rooms · feelings · altari+flavor-text · quest template (gen-time) | ❌ | D |
| **Persistenza stato** (destroyed/opened/discovered) | ❌ | E (fondazione) |
| Props rompibili · segrete (scoperta+persist) · vault+chiave | ❌ | E |
| Validator completo + test/metriche | ❌ | F |

---

## 7. 🔒 PROTOCOLLO DI FINE MACRO-FASE — NON NEGOZIABILE

Al termine di **OGNI** macro-fase (A, B, C, D, E, F), **prima** di dichiararla chiusa, vanno svolte **ESATTAMENTE** queste 4 cose, in quest'ordine. Sono **assolutamente non negoziabili**:

1. **Aggiornare questo piano** (`.claude/plan_dungeon_redesign.md`): spuntare i checkbox completati (sottofasi → fase → macro-fase), aggiornare la tabella di stato §11.
2. **Aggiornare `.claude/codebase_reference.md`**: documentare nuovi file/sistemi/contratti/entità introdotti.
3. **Aggiornare `.claude/todo.md`**: riflettere l'avanzamento (fatto / da fare).
4. **Inviare in chat un MESSAGGIO DI RIEPILOGO ossessivamente dettagliato** — **SEMPRE**, senza eccezioni — contenente:
   - **cosa è stato fatto** nella macro-fase: file creati/modificati, decisioni prese, problemi incontrati e fix;
   - la **lista COMPLETA di tutti i checkbox del piano**, sia **passati (✅)** sia **futuri (⏳)** — *non solo* quelli della macro-fase corrente;
   - un mio **commento critico** sull'implementazione (cosa funziona, rischi, cosa tenere d'occhio, debito tecnico).

> Il **messaggio di riepilogo è la parte più importante** e va inviato in modo ossessivamente dettagliato ogni singola volta. Niente "fatto, vai avanti": sempre il riepilogo completo.

---

## 8. Progress — Macro-fasi / Fasi / Sottofasi

Legenda: ⬜ da fare · 🟦 in corso · ✅ fatto. (Ogni macro-fase chiude col **Protocollo §7**.)

### ✅ MACRO-FASE A — Fondamenta & tooling
*Refactor della pipeline a fasi senza cambi di gameplay, + gli strumenti per vedere/validare tutto il resto.*

- **✅ Fase A.1 — Refactor compatibile**
  - ✅ `rooms/DungeonRoom.gd` (`id:int`, rect, type, role, neighbour_ids, …) + `rooms/DungeonConnection.gd` (from/to id, door_pos, corridor_cells, door_type) + `RoomType` enum.
  - ✅ `builders/BspBuilder.gd`: wrappa `RoomPlacer`+`CorridorBuilder`; ritorna rooms + connections (da MST/loop) + `role_to_room_id` (entrance=0/boss=farthest/exit=2nd).
  - ✅ `painters/BasePainter.gd`: scava stanze+corridoi in `walls` (da rooms+connections). `CorridorBuilder` splittato in `compute_edges` (rng) + `carve_edges` (deterministico).
  - ✅ `FloorGenerator.generate` v2 (Initialize stub → Build(Bsp) → Paint(Base) → shim Rect2i+indici → Content → Enemy). **Stessa firma/return.** Porte ancora in `ContentPlacer`. Metadata `dungeon_gen` (ruoli/connessioni) per viewer/validator.
  - ✅ Pipeline **puramente seeded**; ordine rng preservato → output **byte-identico** alla v1 per lo stesso seed (zero cambi gameplay).
- **✅ Fase A.2 — Tooling minimo**
  - ✅ `scripts/debug/DungeonViewer.gd` (seed + Generate + selettore floor ◀▶ + render a celle + "Valida 50 seed") + tile "DUNGEON" nel DebugScreen.
  - ✅ Sezione "Dungeon" nel DebugScreen (mappa corrente, in-dungeon, + bottone Show Dungeon).
  - ✅ `DungeonValidator.validate()` **minimo**: OOB, overlap stanze, grafo connesso (BFS), entrance→exit, boss raggiungibile, entity su floor valido, niente entity su scala.
  - ✅ `DungeonValidator.metrics()` (area camminabile, muri/floor, path E→X, stanze/nemici/chest).
  - ✅ Harness headless `tools/dungeon_gen_test.tscn` (+ `.gd`): genera 50 seed e valida ogni floor (eseguito come **scena** → autoload presenti). Base per il test massivo di Macro-F.
  - ✅ **Fix esposto dal validator** (bug pre-esistente): `ContentPlacer` non piazza più il falò **sopra la scala su** nei dungeon a poche stanze — sceglie una cella libera via `_free_tile_in_room` (evita scale/entità).
- **Verifica A**: compile-clean project-wide ✅; determinismo **by-construction** ✅; **`DungeonValidator`: 0 violazioni su 50 seed / 129 floor** (headless) ✅. ▶ resta da fare tu: playtest di un dungeon reale in-game (DebugScreen `È` → DUNGEON → Show Dungeon).
- **🔒 FINE MACRO-FASE A** → Protocollo §7: ✅ 1.plan · ✅ 2.codebase_reference · ✅ 3.todo.md · ✅ 4.**riepilogo ossessivo**.

### ✅ MACRO-FASE B — Topologia & stanze
*I tipi di stanza, il primo builder "vero" (loop), e le porte sulle connessioni reali.*

- **✅ Fase B.1 — Room roles + Initialize**
  - ✅ `RoomInitializer.tag_specials()` (adattato: i builder creano le stanze; qui si taggano treasure/guard con economia di spawn — rarità/max-per-floor/leaf-only). Type table in `_special_defs()` (GDScript; JSON rimandato).
  - ✅ Tag applicato **uniformemente** da `FloorGenerator` dopo il build (vale per Loop e Bsp).
  - ✅ `EnemyPlacer` param opz `rooms_meta` → usa `archetype_hint` (es. GuardRoom→`bastion`) via `_select_encounter_roles_hinted` (fallback random). `ContentPlacer` param `rooms_meta` → `guaranteed_chest` nelle TreasureRoom.
- **✅ Fase B.2 — `LoopBuilder`**
  - ✅ `builders/LoopBuilder.gd`: layout a **griglia di macro-celle** (stanze in celle disgiunte → no-overlap by-construction); anello di celle di bordo = loop, celle interne = branch; entrance/exit ai capi opposti; boss su una foglia. *(Helper di placement inline; nessun `RegularBuilderBase` separato.)*
  - ✅ **Invariante hard Entrance→Boss→Exit** (ruoli distinti).
  - ✅ Selezione builder in `FloorGenerator._build`: **LoopBuilder** di default, **fallback `BspBuilder`** se l'output non è valido. *(DungeonTheme bioma/danger → Macro-C.)*
- **✅ Fase B.3 — `DoorPlacer`**
  - ✅ `BasePainter` scava per-connessione e registra `corridor_cells` (`CorridorBuilder.carve_one`). `DoorPlacer.place()` mette **1 porta per connessione** alla "bocca" del corridoio (fuori da entrambe le stanze), evitando celle occupate. **Porte rimosse da `ContentPlacer`** (resta chest/falò/scale).
- **✅ Pulizia**: rimosso il vecchio `DungeonGenerator.gd` (stub hardcoded, dead code) + ramo dispatch in `LocationRegistry`.
- **Verifica B** ✅ (headless `tools/dungeon_gen_test.tscn`): **129 floor, 0 violazioni**; `builder=loop` attivo, **loop=YES** (edges≥rooms → ciclo), treasure/guard taggate, chest garantite nelle treasure, 1 porta/connessione. ▶ resta: giro in-game col viewer.
- **🔒 FINE MACRO-FASE B** → Protocollo §7: ✅ 1.plan · ✅ 2.codebase_reference · ✅ 3.todo.md · ✅ 4.**riepilogo ossessivo**.

### ✅ MACRO-FASE C — Estetica & temi
*La varietà visiva: tile-grid a livelli (vocabolario City Builder), painter tematici, tipi di dungeon e dimensioni maggiori.*

- **✅ Fase C.1 — Tile-grid a livelli (z-index) + `MapRenderer`**
  - ✅ `MapData.tile_layers: Array[PackedByteArray]` opzionale (`cat*16+var`, **cat≤15** per stare nel byte; layer 0 = base, >0 = overlay con 0=trasparente); serialize/from_dict **RLE** (round-trip verificato → persistenza tile su save/load).
  - ✅ `BaseMap.get_top_tile()` + `TileVocabulary` (cat→glyph/colore). `MapRenderer` **compositing per z-index** (gated: niente `tile_layers` → tema binario → città/overworld invariati).
  - ✅ Collisione sempre da `walls`; il painter mette categorie bloccanti SOLO sui muri (no "cammino sulla buca").
- **✅ Fase C.2 — Painter tematici**
  - ✅ `painters/ThemePainter.gd` (un painter con tabella temi cave/crypt/ruin/tower): base (muri pietra/legno + floor con varianti) + overlay decor (muschio/macerie/ossa/pozza/…). *(Un file con theme-data invece di 4 file separati.)*
- **✅ Fase C.3 — Tipi dungeon + theming + dungeon più grandi**
  - ✅ `DungeonTheme.resolve(rng, ecoregione, danger)` (per-dungeon, da `LocationRegistry`) → tema; `builder_for` (tower/crypt→line, resto→loop); `family_bias`.
  - ✅ **Retune `BalanceDungeon`**: size più grandi (tiny 46×34 … huge 150×116; pesi spostati su small/medium a basso livello), floor count **MIN 3 / MAX 8**. Budget per livello preservato.
  - ✅ `builders/LineBuilder.gd` (snake attraverso la griglia) per tower/crypt.
  - ✅ Bias pool nemici per tema in `EnemyPlacer` (filtro additivo + fallback se vuoto); `ecoregion` del sito → tema.
- **✅ C-refine (feedback in-game)**:
  - **Densità mostri ~2.5-3×** (era troppo bassa): `BalancePressure` base/per-floor +2.5×, `MAX_PER_ROOM_VALUES=[3,4,6,8]`, scaling budget per n. stanze in `EnemyPlacer` (×1–2.5), curva "rising" meno affamata sul floor 1. Verifica: enemies 13-27/floor (era 7-8).
  - **Atmosfera / tile** (era "tutto grigio"): palette **distinte per tema** (terra/pietra/muschio/sabbia/crepato; muri grigi/muschiosi/scuri/roccia), + **acqua** (pozze), **rampicanti/muschio**, ossa, macerie; + **voragini (chasm)** bloccanti interne (cave/crypt/ruin) che danno un look "antico e pericoloso".
- **✅ C-refine 2 (feedback in-game #2)** — *acqua/vegetazione/voragine non più "pozzanghere sparse e piante in mezzo alla stanza"*:
  - Studiato il **sorgente reale di Shattered Pixel Dungeon** (`Patch.java`, `RegularPainter.paintWater/paintGrass`): SPD NON sparge decor per-tile, usa **noise + N passi di cellular-automata "majority smoothing"** (`2*count ≥ neighbours`) → fonde le celle isolate in **blob connessi organici**, con `forceFillRate` che mantiene la copertura ≈ `fill`.
  - Portato fedelmente in `ThemePainter._patch()`. Acqua e vegetazione ora sono blob; la **variante (look)** dipende dai **vicini-8 nel blob** → gradiente *profonda/bassa* (acqua) e *fitta/rada* (vegetazione), come l'HIGH_GRASS di SPD. Detriti (ossa/macerie/cenere) restano scatter leggero (sono naturalmente sparsi).
  - **Voragine** rifatta organica: blob irregolare (stesso `_patch`) confinato a una regione **inset di 2** dai bordi della stanza → cornice percorribile garantita (no disconnessioni), con **bordo/rim** marcato (variante 1). Fino a 2 voragini su floor grandi.
  - `TileVocabulary`: acqua(13) e vegetazione(10) ora hanno **varianti per profondità/densità**; chasm(7) ha vuoto+rim.
  - Verifica headless: **193 floor / 50 seed, 0 violazioni**, round-trip **PASS**, ~3s. Blob ORGANICI confermati: acqua 100-300 celle in **6-15 blob** (~15-27 celle/blob), non più centinaia di celle isolate; chasm irregolari (8-192 celle).
- **✅ C-refine 3 (feedback in-game #3)** — *acqua/chasm "mai visti" + patch troppo sparse + richiesta muri interni*:
  - **Causa "mai acqua/chasm"** (diagnosi): `tower` aveva water=0/chasm=0; fill bassi (0.05-0.22) concentrati in pochi blob → col **FOV** facili da mancare; chasm su 1 sola stanza ≥7×7 (rara a basso livello). Il **rendering NON era il problema** — overlay (acqua/veg) e chasm passano da `MapRenderer._tile_render`/ramo `is_blocked_tile`→`TileVocabulary` (verificato leggendo `MapRenderer.gd`).
  - **Fix copertura**: TUTTI i temi hanno acqua (anche `tower` 0.10) e prob. chasm (`tower` 0.30). Fill alzati (cave water 0.28/veg 0.22; ruin 0.20/0.30; crypt 0.14/0.16) + smoothing 5 → blob più ampi/coesi (meno "sparso"). Verifica: **water su 100% dei floor di OGNI tema**.
  - **Chasm più presente**: candidati ≥6×6 (fallback ≥5×5), 1-3 pit per floor. Verifica: chasm su **26% (tower) – 85% (cave)** dei floor.
  - **NUOVO — muri interni "non portanti"** (`ThemePainter._add_interior_walls`): divisore lineare (h/v) con **UN varco** che taglia la stanza in due ambienti per rendere più difficile avanzare; salta porte/scale/entità+vicini (`protected`); **BFS locale `_interior_connected`** verifica che l'interno resti 1 componente PRIMA di confermare → 0 disconnessioni. Solo stanze standard (no entrance/boss/exit), ≠ stanze con chasm (`used`).
  - Verifica headless: **193 floor / 50 seed, 0 violazioni**, ROUNDTRIP PASS, ~3.4s; tabella per-tema (water 100%, chasm 26-85%, iwall ~90%).
- **Verifica C** ✅ (headless): **193 floor / 50 seed, 0 violazioni**; tema coerente per-dungeon (tower→line, loop per cave/ruin), `tiles=2L` + decor, **chasm** presenti (8-12 celle), **round-trip serialize/load PASS**, dungeon più grandi/più piani. ▶ resta: giro in-game (DungeonViewer colorato + dungeon reale).
- **🔒 FINE MACRO-FASE C** → Protocollo §7: ✅ 1.plan · ✅ 2.codebase_reference · ✅ 3.todo.md · ✅ 4.**riepilogo ossessivo**.

### ✅ MACRO-FASE D — Contenuto generato (data-driven, gen-time)
*Contenuto deciso alla **generazione** e serializzato come oggi — **nessuno stato mutabile nuovo**. Basso rischio.*

- **✅ Fase D.1 — Special rooms (su branch)**
  - ✅ `RoomInitializer` esteso: aggiunto **shrine** (content_tag `altar`, leaf_only) a treasure/guard. Esclusione **critical path** via `_critical_path` (BFS entrance→exit + entrance→boss sul grafo `neighbour_ids`) usata come filtro a **cascata** (off-path+leaf → off-path → any): le special preferiscono i rami laterali; rilassamento automatico per i layout **lineari** (line builder = snake, quasi tutto on-path → impossibile altrimenti).
- **✅ Fase D.2 — Level feelings (NO trappole)**
  - ✅ `DungeonFeeling` (none/large/lush/flooded/dark), rollato seeded in `FloorGenerator`, **niente trappole**. Modula gen-time: LARGE = mappa +15% & +1 chest; LUSH = vegetazione ×1.6; FLOODED = acqua ×1.7; DARK = voragini +0.2 & vegetazione ×0.5. Boss floor → none. Salvato in `metadata.dungeon_gen.feeling`. **Annuncio** al giocatore in `WorldManager.change_map` (notifica entrando nel piano).
- **✅ Fase D.3 — Altari/iscrizioni testuali + flavor-text pool** *(read-only)*
  - ✅ `kind` entità `altar`/`inscription`/`tomb` → entità `LoreProp` (bloccante, `interact()` mostra il testo via `Notification`); **read-only**, nessuno stato persistito. Wire in `BaseMap._spawn_entity`.
  - ✅ `FlavorText`: carica `data/dungeon/flavor_text/{altars,inscriptions,tombs}.json` (editabili, forma `{"texts":[…]}`); selezione **seeded senza ripetizioni** (dedup **per-dungeon** via `enemy_balance["flavor_used"]` condiviso cross-floor; reset quando il pool si esaurisce). Testo **bakato** nei params → persistente/deterministico.
  - ✅ `PropPlacer` (owner unico): altari nelle shrine room; iscrizioni/tombe sparse per tema (crypt→tombe, ruin/tower→iscrizioni, cave→rare) in stanze non critiche, su celle libere (riusa gli helper di `ContentPlacer`). Chiamato in `FloorGenerator` dopo Door.
- **✅ Fase D.4 — Quest dungeon handcrafted**
  - ✅ `TemplateBuilder`: legge `data/dungeon/templates/<id>.json` (rect+role+connections) → stessa struttura dei builder procedurali → **stessa pipeline** Paint/Content/Enemy/Door/Props/Theme. Opt-in via `enemy_balance["template"]`; size dal template. Esempio `example_crossroads.json`. *(Capability pronta; nessun quest-system la richiede ancora — vedi nota.)*
- **✅ Verifica D** (headless): special preferiscono branch (shrine su foglia); feeling rollato+annunciato e visibile nei tile (lush→vine 600+, dark→chasm su); altari/iscrizioni/tombe piazzati (props 0-3/floor) con testo bakato; **template** passa l'intera pipeline → `builder=template 46×30 rooms=7 chests=2 props=4 issues=[]`. **193 floor / 50 seed, 0 violazioni**, ROUNDTRIP PASS. Tutto deterministico/rigenerabile, **nessuno stato runtime nuovo**.
- **🔒 FINE MACRO-FASE D** → Protocollo §7: ✅ 1.plan · ✅ 2.codebase_reference · ✅ 3.todo.md · ✅ 4.**riepilogo ossessivo**.
  - ⚠ *Nota onesta D.4*: il `TemplateBuilder` è una **capability** verificata end-to-end, ma **nessun sistema quest** richiede ancora un template dungeon (manca il path "quest → enemy_balance['template']"). Wiring a un quest reale → triviale quando il quest-system lo richiederà.

### ✅ MACRO-FASE E — Contenuto interattivo & stato (interazione + persistenza + validazione)
*Tutto ciò che ha **stato mutabile a runtime** che DEVE sopravvivere a save/load. Qui abita il demonio: una cassa rotta non deve respawnare. La **persistenza si fa per prima** (E.1), poi tutto vi si aggancia. Ogni feature ha il suo **test save/load** obbligatorio.*

- **✅ Fase E.1 — Pattern di persistenza dello stato (FONDAZIONE)**
  - ✅ `LocationState.entity_states` (uid → {key:value}) serializzato/deserializzato (JSON-safe). Coesiste coi meccanismi esistenti `dead_entity_uids`/`open_entity_uids` (chest/door invariati).
  - ✅ API generica `BaseMap.mark_entity_state(uid, key, value)`: `destroyed`→delega a `dead_entity_uids` (skip-on-load esistente); ogni altra chiave→`entity_states`. Persiste SUBITO nel registry (re-entry/save a metà mappa).
  - ✅ Applicazione al load: `_add_entity` (choke point unico) chiama `node.apply_state(dict)` se presente. `save_location_state` fa carry-forward + refresh dai nodi vivi via `get_persistent_state()`.
  - ✅ **Test fondante** (harness `_persistence_check`): marca destroyed/opened/discovered → serialize → JSON → deserialize → **tutto preservato** (PASS).
- **✅ Fase E.2 — Props rompibili**
  - ✅ `barrel`/`crate` → entità `Breakable` (bloccante); **bump-to-break** in `Player._try_move`. Rottura → `is_dead`+`mark_entity_state(uid,"destroyed",true)` → NON respawna (persistito; world-state). `PropPlacer` ne sparge 2-5/floor in stanze non critiche. *(loot: hook opzionale, per ora flavor)*
  - ✅ **Test**: harness `brk=2-5`/floor; 0 violazioni (i breakable sono entità, mai blocco permanente). Save/load via dead_entity_uids (stesso path delle chest). *(playtest rotto→ricarica in-game da fare)*
- **✅ Fase E.3 — Stanze segrete (scoperta passiva + persistenza)**
  - ✅ `RoomInitializer` tipo "secret" (foglia, **strict_offpath**: mai sulla critical path — se manca un ramo, non si piazza). `FloorGenerator._mark_special_connections` → connessione SECRET; `DoorPlacer` piazza `secret_door`.
  - ✅ `SecretDoor` = finto muro (bloccante) → **scoperta passiva per prossimità** (`BaseMap._reveal_secret_doors_near`, raggio 1; hook per stat percezione) → passaggio percorribile. `discovered` persistito (E.1: `get_persistent_state`/`apply_state`/`mark_entity_state`).
  - ✅ Contengono **solo ricompense** (`guaranteed_chest`), **MAI chiavi** (anti-softlock).
  - ✅ **Test**: harness `secret`/`sdoor` (1 porta per foglia); 0 violazioni. *(playtest scopri→ricarica in-game da fare)*
- **✅ Fase E.4 — Vault + chiave cross-floor (stato porta + anti-softlock)**
  - ✅ Vault deciso a **livello-dungeon** in `LocationRegistry._generate_site_dungeon` (1/dungeon, 60%, solo se ≥2 floor): `vault_floor=j≥2`, `vault_key_floor=i<j`. `FloorGenerator._force_vault_room` converte una **foglia** (off-path) in vault (fallback: converte una foglia treasure/guard/shrine) → porta **LOCKED** (`DoorPlacer`, key_id `chiave_vault`).
  - ✅ `FloorGenerator._place_vault_key` piazza l'entità `VaultKey` su floor `i` in stanza **non critica/non segreta/non vault** → apertamente raggiungibile (chiave SEMPRE prima della porta).
  - ✅ Apertura: `Door` locked → `Inventory.has_item`/`remove_item("chiave_vault")` → `open()` → `mark_door_open` (persistito, meccanismo esistente).
  - ✅ **Anti-softlock by-construction**: vault = foglia off-path (critical path key-free); chiave su floor precedente, openly reachable; chiave mai in segreta. (Validator formale in F.1.)
  - ✅ **Test** (harness `_vault_check`): vault foglia + porta LOCKED su f3, **chiave su f1**, floor valido → **PASS**. *(playtest apri→ricarica in-game da fare)*
- **✅ Verifica E** (headless): **193 floor / 50 seed, 0 violazioni** (batch include vault+segrete+breakable+props), `_persistence_check` **PASS**, `_vault_check` **PASS**, template 0 issues, compile-clean. Persistenza E.1 round-trip OK. ▶ resta: playtest in-game rompi/scopri/apri → save/load.
- **🔒 FINE MACRO-FASE E** → Protocollo §7: ✅ 1.plan · ✅ 2.codebase_reference · ✅ 3.todo.md · ✅ 4.**riepilogo ossessivo**.

### ✅ MACRO-FASE F — Validazione & rifinitura
*Validator completo, viewer avanzato, test massivo con metriche. (Balance numerico resta fuori scope.)*

- **✅ Fase F.1 — `DungeonValidator` completo**
  - ✅ Oltre agli invarianti base: **special rooms raggiungibili** (catch stanza murata); **ANTI-SOFTLOCK** — porte LOCKED e SECRET trattate come muri → entrance→exit **e** entrance→boss devono restare raggiungibili (critical path key-free); **nessuna chiave (`vault_key`) dentro una stanza segreta**.
  - ✅ Nuova `validate_dungeon(floors)` **cross-floor**: ogni floor con porta LOCKED ha una `vault_key` su un floor PRECEDENTE (anti-softlock chiave-prima-della-porta).
  - ✅ Verifica: **0 violazioni / 193 floor / 50 seed** con TUTTE queste check attive → il design D/E è formalmente softlock-free.
- **✅ Fase F.2 — Viewer + builder**
  - ✅ `DungeonViewer`: genera anche i **vault** (decisione cross-floor come LocationRegistry) e ha **colori distinti** per le nuove entità (altari/iscrizioni/tombe, barili/casse, porte segrete, chiave/porta vault) → ispezione visiva di D/E. (Tile già colorati da `TileVocabulary`.)
  - ✅ `FigureEightBuilder`: topologia a "8" = **due anelli impilati** (righe disgiunte → no-overlap, riusa la macchina di `LoopBuilder`) connessi da una sola **vita/bridge** centrale (porta NORMALE → sta sulla critical path ma è anti-softlock-safe; vault/segrete restano sulle foglie). Wired in `FloorGenerator._build` (i temi loop lo usano ~35%). Verifica: `builder` line=69/**figure8=49**/loop=75 su 193 floor; floor a 8 = `rooms=12 edges=13` (2 cicli indipendenti), **0 violazioni**.
- **✅ Fase F.3 — Test headless + metriche**
  - ✅ `DungeonGenTest` esteso: `_metrics_report` (min/avg/max su 85 floor: stanze, walkable, E→X, dead-ends, branch, special, porte, nemici) + `_persistence_check` (round-trip JSON) + `_vault_check` (cross-floor) + `validate_dungeon` nel batch. *(istogrammi = sintesi min/avg/max; sufficiente a individuare outlier degeneri.)*
  - ⚠ Osservazione metriche: `enemies` min=0 su qualche floor piccolo/budget basso → **balance** (rimandato), non un bug di gen.
- **✅ Fase F.4 — Doc finale**
  - ✅ Aggiornati `codebase_reference.md` (blocchi Macro A→F "Generazione dungeon v2") e questo `plan_dungeon_redesign.md`. (`plan_dungeons_system.md`: nota di rimando al redesign.)
- **✅ Verifica F**: **193 floor / 50 seed → 0 violazioni** (con anti-softlock + cross-floor attivi); metriche entro range; persistenza round-trip OK; compile-clean.
- **🔒 FINE MACRO-FASE F** → Protocollo §7: ✅ 1.plan · ✅ 2.codebase_reference · ✅ 3.todo.md · ✅ 4.**riepilogo ossessivo** + **REDESIGN COMPLETO** 🎉.

> **Balance pass** numerico: fuori scope (a dungeon "completo del tutto").

---

## 9. Decisioni ancora aperte (minori)
- **Dimensioni esatte** (size categories + floor count): numeri in Macro-C, da affinare a vista col `DungeonViewer`.
- **Scope dedup flavor-text**: per-dungeon (proposto) o per-mondo/per-run.
- **Numero di layer overlay**: base + 1 overlay (decori) basta per ora, o servono più overlay (es. terreno + decoro + oggetto)? Proposta: base + 1 overlay, estendibile.
- **Stanze a forma libera** (anelli/croci/cave organiche): rettangoli in A-B, eventuali forme come "carving" nei painter (C).
- **Quest dungeon**: riusare CityBuilder/template delle local map o formato dedicato (D.6).

---

## 10. Rischi e mitigazioni

| Rischio | Mitigazione |
|---|---|
| Rompere lo stack enemy/loot | Shim `Rect2i[]`+indici invariato; arricchimenti additivi |
| **Persistenza/determinismo** rotti | Pipeline **puramente seeded**; `LocationRegistry` serializza una volta; test: 2 personaggi stesso mondo → stesso dungeon + save/load identico |
| **Stato runtime non persistito** (cassa rotta respawna, segreta si "ri-nasconde", vault si richiude) | Macro-E parte dal **pattern di persistenza** (`LocationState`: destroyed/opened/discovered) **prima** dei contenuti; **test save/load obbligatorio** per ogni feature stateful + smoke test in F |
| Oggetti-stanza come chiavi Dict (fragile) | `id:int` + `DungeonConnection` espliciti |
| Porte sparse Painter/Content | `DoorPlacer` unico; `ContentPlacer` = solo chest/falò/scale |
| Tile-grid rompe collisione/FOV/render | Collisione da `walls` (`BLOCKED_CATS`); render gated; città non regrediscono |
| **Softlock** da porta chiusa / chiave irraggiungibile | Critical path **senza chiavi**; chiavi su tile **aperti** (mai in segrete/dietro lock); validator: chiave raggiungibile **prima** della porta. Vault opzionali su branch |
| Flavor-text ripetuti/finiti | Selezione no-repeat seeded + fallback generico |
| Dungeon più grandi → tempo gen | Tunable; il viewer misura il tempo; cap sulle dimensioni |
| Scope creep (SPD enorme) | Macro A-B danno il grosso; C-E indipendenti |

---

## 11. Stato macro-fasi

| Macro-fase | Contenuto | Status |
|---|---|---|
| A | Fondamenta & tooling (refactor + viewer/validator/metriche) | ✅ codice + compile-clean · ▶ verifica in-game |
| B | Topologia & stanze (room roles + LoopBuilder + DoorPlacer) | ✅ codice + harness 0 violazioni · ▶ verifica in-game |
| C | Estetica & temi (tile-grid a livelli + painter tematici + dungeon più grandi) | ✅ codice + harness 0 violazioni · ✅ verifica in-game (C-refine 1/2/3: densità, acqua/chasm/muri organici — "perfetto") |
| D | Contenuto generato — gen-time (special / feelings / altari+flavor-text / quest) | ✅ codice + harness 0 violazioni (template 0 issues) · ✅ in-game (fix priorità interazione porta vs prop) |
| E | Contenuto interattivo & stato (persistenza + props rompibili / segrete / vault) | ✅ codice + harness 0 violazioni · E.1 persistenza PASS · E.4 vault PASS · ▶ playtest save/load |
| F | Validazione & rifinitura (validator + viewer avanzato + test/metriche) | ✅ codice + harness 0 violazioni (anti-softlock + cross-floor) · metriche · ✅ `FigureEightBuilder` (figure8=49/193 floor) |

> **🎉 REDESIGN DUNGEON COMPLETO** (macro-fasi A→F, builder Loop/Line/Bsp/Template/**FigureEight**). Resta solo: playtest in-game di D/E (props/segrete/vault save-load). **Sblocca il balance numerico.**

**Legenda**: ⬜ da fare · 🟦 in corso · ✅ fatto.

---

## Sorgenti

- Repo SPD: <https://github.com/00-Evan/shattered-pixel-dungeon> (`levels/{rooms,builders,painters}`, `RegularLevel.java`, `Dungeon.java`)
- DeepWiki — Level Generation: <https://deepwiki.com/00-Evan/shattered-pixel-dungeon/2.3-level-generation>
- Blog SPD — "Levelgen Refinements", "What's coming in v0.6.0 pt.1/2": <https://shatteredpixel.com/blog/>
