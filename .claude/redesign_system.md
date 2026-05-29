# Redesign — Shattered v2

**Branch**: `project-redesign`
**Data decisione**: 2026-05-28
**Stato precedente**: WorldSkeleton 1200×1200 km completo + needs/travel/temperature/weather in piano

Questo documento è la **fonte di verità del redesign**. Sostituisce tutte le decisioni di design precedenti dove in conflitto. I `plan_*_system.md` vanno allineati a questo file.

---

## Tagline

Un CRPG **lore-heavy single-character** a struttura a strati: **overworld compatto** come hub di navigazione, **gameplay reale nelle local map** (insediamenti, siti, dungeon). Class system profondo, combat tattico, loot, crafting, quest scritte. L'overworld non è "il gioco" ma "la cartina del gioco".

---

## Decisioni chiave (locked-in)

### Architettura spaziale

```
[ Overworld 300×300 tile ]   ← navigazione + fast-travel, NO combat
     │
     ├─→ [ Insediamento ]   ← local map, hand-crafted template piazzato proceduralmente
     │        ├─ NPC, vendor, quest giver, librerie/lore
     │        └─ ingressi sub-location (taverna, tempio, magazzino)
     │
     ├─→ [ Sito wild ]      ← local map: foresta/grotta esterna/rovina superficie
     │        └─ combat + loot + lore minore
     │
     └─→ [ Dungeon ]        ← multi-piano persistenti, layout procedurale
              └─ accessibili SOLO da una local map
```

**Regola d'oro**: zero combat sull'overworld. Ingressi dungeon mai sull'overworld — sempre dentro una local map.

### Dimensioni

| Layer | Dimensione | Note |
|-------|-----------|------|
| Overworld | **300×300 tile** | Walking compatto. Schermo mostra ~170 tile, ~2 schermate per lato. |
| Local map (insediamento) | TBD (~80×80?) | Hand-crafted template (es. 5-8 layout per tipo) |
| Local map (sito wild) | TBD (~60×60?) | Hand-crafted template, contenuto procedurale |
| Dungeon piano | come ora | Procedural layout, persistenti |

Niente più chunk streaming, niente skeleton km-based. La mappa intera sta in RAM.

### Scala tile

1 tile overworld ≈ "un'unità di viaggio" — niente più conversione metri/km. Il tempo che passa attraversando un tile è cosmetico (giorno/notte avanza per flavor, niente needs).

---

## Sistemi — risposta puntuale alle domande

### 1. Solo-PG
Niente party. Un solo personaggio per tutta la run.

### 2. Walking compatto
Overworld 300×300 tile. Si cammina (turn-based, una mossa = una cella). Premi un tasto su un sito → entri nella sua local map. Fast-travel su location già scoperte (lista o click su mappa).

### 3. Time of day
Resta come **flavor visivo**: cambia palette/illuminazione tra giorno/sera/notte. Nessuna meccanica: niente needs, niente penalty/bonus, niente encounter modifier.

### 4. Permadeath toggleable
All'inizio del gioco scegli: classic (save normale) o ironman (permadeath). Sceglierlo blocca opzioni di save liberale in dungeon.

### 5. Combat as-is
Tattico turn-based su griglia. **Si lascia com'è ora**. Eventuale approfondimento più avanti (status layered, reazioni, ecc.) — non in questo redesign.

### 6. Dungeon procedurali
Layout procedurale, spawn procedurale. Eccezione: dungeon legati a una quest specifica = handcrafted. Multi-piano persistenti (lo stato del piano resta tra ingressi).

### 7. Niente skill check fuori dal combat
No persuasione/lockpicking/intimidate skill check. Le interazioni narrative sono dirette (scegli una linea di dialogo, succede quello).

### 8. Magic system
Particolare, **da definire in seguito**. Non bloccante per le altre decisioni.

---

## Contenuto previsto sul 300×300

- **3 signorie** (era 10 + chiesa = 11) — territori politici via Voronoi semplificato
- **1 Canone** (la chiesa) — non è una signoria territoriale ma un'entità trasversale
- **3-5 città** principali
- **15-25 insediamenti minori** (villaggi, avamposti, eremi, monasteri, mulini) — hand-crafted templates piazzati proceduralmente in base a ecoregione/signoria
- **8-12 dungeon** con tematica forte, procedurali
- **20-30 siti wild** (rovine superficie, grotte esterne, accampamenti banditi)

Tutto piazzato con un sistema **anchor-based** ridotto: pochi tipi di anchor rilevanti (settlement_spot, dungeon_entrance, wild_site).

---

## Sistemi confermati

### Class system → **60 classi** (era 22)
Aggiornare `plan_class_system.md`. Il roster esistente va espanso. Le 60 classi sono il **fulcro** del gameplay: ogni run è diversa per via della classe scelta.

### Item system → invariato
`plan_item_system.md` resta valido (Diablo-like affissi). Non si tocca per ora.

### Crafting system → **NUOVO, semplice**
- Solo **armi e armature** (no alchemy, no inscription, no cooking, no enchanting per ora)
- Workflow: vai dal vendor crafter, vedi lista delle ricette, ogni ricetta mostra materiali necessari
- Se hai i materiali → puoi craftare. Se no → ricetta grigia con materiali mancanti elencati
- Materiali = item nell'inventario (drop dai nemici / vendor / scavenging in dungeon)
- Niente skill di crafting, niente leveling: ricetta accessibile se hai materiali, basta
- Vendor crafter = NPC speciale in città (fabbro, armaiolo)

### Quest system → invariato
`plan_quest_system.md` resta valido. Branching, faction-tied, multi-stage.

### Faction system → **drasticamente ridotto**
Fazioni territoriali (3 signorie + Canone) + 2 corporazioni joinable.

**Fazioni territoriali (4):**
- **`cattedra_canone`** (chiesa, entità trasversale, non territoriale)
- **`signoria_almerici`** (blocco canonico-agrario, alleato Canone)
- **`signoria_valtieri`** (blocco mercantile-finanziario, pragmatica)
- **`signoria_malcorvi`** (blocco militare-frontiera, autonomista)

**Corporazioni joinable (2):**
- **`corporazione_camere`** — Camere di Condotta. **OBBLIGATORIA all'inizio**. Funge anche da **"Gilda degli Avventurieri"**: dà quest generiche di esplorazione (vedi sotto), in più i suoi quest "ufficiali" specifici. È il quest hub principale del gioco.
- **`corporazione_maghi`** — **EX Signoria Guidalotti, riconvertita in corporazione magica/accademica**. Il vecchio territorio dei Guidalotti scompare come signoria; la famiglia diventa la "casata fondatrice" di un'accademia magica trasversale. Storicamente avevano accademie e biblioteche → ora sono la corporazione che certifica e organizza l'arte magica.

**NON joinable:**
- **Compagnia delle Strade** (`compagnia_ponti`) → niente più ruolo meccanico. Archiviata come NPC flavor / vendor / quest-giver background.

Tutte le altre corporazioni del roster originale sono **archiviate come lore-only**.

### Adventurer's Guild — quest exploration templates
La `corporazione_camere` diventa il **quest hub principale**:
- Quest ufficiali specifiche (handcrafted per la main story)
- **Quest generiche procedurali**: template randomizzati ("esplora il dungeon X", "sconfiggi il boss Y", "ripulisci accampamento Z", "raccogli N campioni W", "scorta NPC Q a location R")
- Le quest generiche danno XP, oro, e una piccola rep con `corporazione_camere`. Non avanzano la main story ma incentivano l'esplorazione del mondo (i siti dell'overworld).
- Sistema di reroll: ogni N giorni (o ogni visita?) la bacheca delle quest generiche viene rigenerata.

### Crime system → **SOLO omicidio NPC**
- Uccidi un NPC dichiarato amichevole/neutrale → taglia
- Niente furto (non si può rubare nulla)
- Niente sconfinamento / trespass
- Niente smuggling / contrabbando
- Niente forensic / heat / disguise
- Guardie ti riconoscono se ti hanno visto / sentito dell'incidente, ti attaccano o ti chiedono il pagamento taglia

### Dungeon system → procedural, multi-piano, persistenti
Vedi `plan_dungeons_system.md`. Già allineato in spirito; verificare che non ci siano riferimenti a needs/temperature dentro.

### NPC system → invariato in spirito
NPC con dialoghi keyword-based stile *Morrowind* per lore. Vendor, quest giver.

### Vendor system → da estendere per crafting
Aggiungere il vendor crafter come tipo.

### Local map system → diventa **centrale**
`plan_local_map_system.md` da promuovere a priorità alta. Tutta la varietà di gameplay vive qui.

---

## Sistemi rimossi

| Sistema | Plan file | Note |
|---------|-----------|------|
| Needs (food/water/sleep/temperature) | `plan_needs_system.md` | **RIMOSSO** dal repo |
| Camping | `plan_camping_system.md` | **RIMOSSO** dal repo |
| Travel (carovane, navi, encounter movimento) | `plan_travel_system.md` | **RIMOSSO** dal repo |
| Weather con meccaniche | parte di Time | `WeatherManager` mantenuto **come display visivo only**: continua a roll-are condizioni meteo per HUD/atmosfera, ma niente più moltiplicatori su combat/movement/needs |
| Mount system | parte di Travel | RIMOSSO concettualmente |
| Gabelle / border crossing tax | parte di Faction/Crime | RIMOSSO |
| ChunkStreamingSystem | parte di Overworld | RIMOSSO (mappa piccola, sta in RAM) |
| WorldSkeleton 1200×1200 + pipeline 16-step | parte di Overworld | RIMOSSO (ne resta il design come reference, ma il codice attuale verrà demolito) |
| Encounter rates random | parte di Overworld | RIMOSSO (zero combat su overworld) |

---

## Sistemi da approfondire (priorità)

1. **Class system** — espansione a 60 classi
2. **Crafting system** — nuovo, semplice
3. **Local map system** — promosso a centrale
4. **Overworld system** — riscritto compatto

Combat / magic / dungeon-expansion → **NON in questo redesign**, eventualmente più avanti.

---

## Lore delivery — canali confermati

1. **Codex** in-game (auto-popola scoprendo cose) — persone, luoghi, eventi, creature, oggetti unici, fazioni, divinità
2. **Libri leggibili** in local map (full text, non one-liner)
3. **Dialoghi NPC keyword-based** stile *Morrowind*
4. **Iscrizioni ambientali** (rune, lapidi, monumenti)
5. **Found notes** (lettere, diari, indizi)
6. **Quest text** narrativamente ricco
7. **Item flavor text** (unici/set)

---

## Piano di esecuzione del redesign — sintesi

**Step 0 — Allineamento doc** (completato 2026-05-28):
1. ✅ Branch `project-redesign` creato
2. ✅ `redesign_system.md` (questo doc) + 4 decisioni chiave
3. ✅ Rimossi `plan_needs_system.md`, `plan_camping_system.md`, `plan_travel_system.md`
4. ✅ Riscritto `plan_overworld_system.md` (300×300 v2)
5. ✅ Update `plan_class_system.md` (header redesign)
6. ✅ Update `plan_factions_system.md` (header redesign + Guidalotti→Maghi)
7. ✅ Update `plan_crime_system.md` (header redesign, TSN eliminata)
8. ✅ Creazione `plan_crafting_system.md`
9. ✅ Update `plan_local_map_system.md` (promosso centrale)
10. ✅ Update `plan_time_system.md` (flavor only)
11. ✅ Update `plan_dev_phases.md` (header redesign)
12. ✅ Update `codebase_reference.md` (tabella "Feature rimossa")

**Step 1+ — Esecuzione tecnica** (da qui in poi, vedi "Piano di Ristrutturazione" sotto).

---

## Questioni risolte (2026-05-28)

| Q | A |
|---|---|
| Nomi delle 3 signorie | Almerici / Valtieri / Malcorvi |
| Corporazione dei Maghi | Guidalotti riconvertita (era signoria, diventa corporazione magica) |
| Compagnia delle Strade joinable? | **NO**. La funzione di "gilda avventurieri quest-driven" la copre la **Camere di Condotta** con quest generiche procedurali |
| WeatherManager | **Tenuto come display visivo only** (niente moltiplicatori meccanici) |

## Questioni ancora aperte

- **Magic system design** (rimandato — sarà costruito attorno a `corporazione_maghi`/Guidalotti)
- **Combat system approfondimento** (rimandato)
- **Dimensioni esatte local map** per insediamento / sito wild (proposte: city 100×100, settlement 70×70, dungeon_entrance 50×50, wild_site 40×60)
- **Numero di template per tipo di insediamento** (proposta: 5-8 per city/settlement)
- **Layout dell'overworld 300×300**: forma (penisola? regione interna?), distribuzione ecoregioni (decidere durante WorldGenerator)
- **Reroll bacheca quest generiche**: ogni N giorni o ogni rest in inn?

---

## Riferimenti

- `plan_overworld_system.md` (v2) — riscritto da zero per 300×300
- `plan_local_map_system.md` — promosso a centrale
- `plan_crafting_system.md` — nuovo
- `plan_class_system.md` (60 classi) — priorità #1
- `plan_factions_system.md` — header POST-REDESIGN, archivio lore preservato
- `plan_crime_system.md` — header POST-REDESIGN
- `plan_time_system.md` — header POST-REDESIGN (flavor only)
- Memorie: `MEMORY.md`, `project_redesign.md`, `project_todo.md`, `project_class_system.md`

---

# Piano di Ristrutturazione (esecuzione tecnica)

Il piano è diviso in **15 fasi** numerate. Ogni fase è un blocco di lavoro autonomo che:
- Ha **pre-requisiti** espliciti (quali fasi devono essere finite prima)
- Lascia il gioco in **stato funzionante** quando termina (build verde, demo giocabile)
- Termina con un **commit dedicato** sulla branch `project-redesign` (così se qualcosa va male si fa revert chirurgico)
- Ha criteri di **verifica testabili**
- Aggiorna **questo file** (checklist sotto) e **`codebase_reference.md`**

**Convenzione tracking**: alla fine di ogni fase l'AI manda un messaggio in chat con:
- ✅ Cosa è stato fatto (lista puntata dei deliverable)
- 📁 File modificati / creati / rimossi
- ⚠ Note / problemi / decisioni prese durante l'esecuzione
- 🔍 Verifica eseguita (cosa è stato testato)
- ➡ Prossima fase

Poi aggiorna:
1. La checklist `Stato fasi` in fondo a questo file (✅ alla fase chiusa)
2. La sezione corrispondente in `codebase_reference.md` (nuovi/rimossi sistemi)
3. Eventuali memorie obsolete

---

## Strategia generale

L'ordinamento delle fasi è scelto per garantire che **il gioco resti runnable a ogni fase**:

1. **Fasi 1-5 = Demolition**: rimozione codice dei sistemi morti. Iniziamo dalle cose meno integrate (WorldSkeleton, mai usato in gameplay) e procediamo verso quelle più integrate (NeedsManager). Ogni step verifica che il gioco funzioni ancora.
2. **Fasi 6-10 = Build overworld v2**: nuovo storage piatto 300×300, generator, rendering, FOW, fast-travel, site placement. Il vecchio OverworldMap viene sostituito.
3. **Fasi 11-13 = Local map system**: trasforma il sistema "tile = scena" attuale in "site → local map" con persistence.
4. **Fasi 14-15 = Crafting + Adventurer's Guild + polish**.

---

## Fase 1 — Soft-disable NeedsManager + DiseaseRegistry

### Obiettivo
Rendere `NeedsManager` e `DiseaseRegistry` **no-op senza romperli** (stub). Tutte le chiamate `consume()` / `tick()` / `add_disease()` etc. continuano a esistere ma non fanno nulla. UI dei bisogni nascosta. **Niente decay**.

### Pre-requisiti
Step 0 (doc allineata) ✅.

### File da modificare
- `scripts/core/NeedsManager.gd` → svuotare body delle public API mantenendo signatures
- `scripts/core/DiseaseRegistry.gd` → ritornare empty dict ovunque
- `scripts/core/Player.gd` → rimuovere chiamate `NeedsManager.consume()` da `_action_done()` e `take_damage()`
- `scripts/combat/CombatManager.gd` → rimuovere `_check_disease_on_hit()` call
- `scripts/core/Inventory.gd` → dispatch `"needs"` in `use_item()` → no-op (l'item si consuma ma niente effetto)
- `scripts/core/TimeManager.gd` → rimuovere chiamata `NeedsManager.tick()` da `advance()`
- HUD: `scripts/ui/StatusScreen.gd` + qualsiasi pannello che mostra fame/sete/sonno/temperatura → nascondere sezione needs
- `GameState.gd` → `temperature`, `active_diseases`, `needs_modifiers` lasciati come campi DEAD (rimossi in Fase 4)

### Passi
1. Identificare tutti i call site di `NeedsManager.*` con grep (~20 stimati)
2. Per ognuno: o rimuovere la chiamata, o stubare con commento `# [redesign-v2] no-op`
3. In `NeedsManager.gd`: mantenere class structure, svuotare `tick`, `consume`, `add_disease`, `cure_disease`, `rest`, `rebuild_modifiers` → restituiscono early senza fare nulla
4. `EventBus.needs_changed` / `player_took_needs_damage`: lasciare ma non emettere più
5. UI: nascondere `_needs_section` in StatusScreen (`visible = false`) — non rimuovere ancora il codice
6. Lanciare il gioco: entrare in dungeon, combattere, dormire al falò → verificare che niente crashi e i bisogni non decadano

### Verifica
- [ ] Avvio gioco → nessun errore console relativo a needs
- [ ] HUD non mostra più barre fame/sete/sonno/temperatura
- [ ] Movimento, attacco, item use → tempo avanza ma needs invariati
- [ ] Mangiare cibo → item consumato, niente effetto
- [ ] Rest al save point → HP/MP ripristinati (mantiene comportamento save), niente needs change
- [ ] Save/load → niente errori su needs_modifiers / temperature / active_diseases

### Done when
- [ ] Tutti i criteri di verifica ✓
- [ ] Commit `redesign-1: soft-disable needs system`
- [ ] Chat: tracking message (vedi convention sopra)
- [ ] Update `Stato fasi` in questo file
- [ ] Update `codebase_reference.md` (marker "Feature rimossa (soft)" su NeedsManager)

---

## Fase 2 — WeatherManager → display only

### Obiettivo
WeatherManager continua a girare ma **non influenza più nessuna meccanica**. Resta come variabile di display per HUD/atmosfera (es. "Pioggia leggera" nell'header).

### Pre-requisiti
Fase 1 ✅.

### File da modificare
- `scripts/core/WeatherManager.gd` → mantenere `maybe_update_weather()` e `force_weather()`, rimuovere qualsiasi side-effect su Player/Combat/NeedsManager
- Tutti i call site che leggono `GameState.current_weather` per moltiplicatori → rimuovere quel branch
- `scripts/world/OverworldConstants.gd` → rimuovere `SNOW_ALLOWED_ECOREGIONS` check? Probabilmente sì, weather può scegliere snow ovunque ora (è solo display)

### Passi
1. Grep `current_weather` nel codebase → lista call site
2. Per ognuno: se è display HUD, lasciare; se è moltiplicatore meccanico, rimuovere
3. Verificare che `_check_disease_on_hit` (già rimosso in Fase 1) non sia l'unico effetto rimasto
4. `WEATHER_WEIGHTS_BY_SEASON` può restare per varietà del display
5. Test: forzare Tempesta via debug → solo display cambia, niente effetto in combat

### Verifica
- [ ] Forzare ciascuno dei 4 weather → HUD aggiornato, niente effetto meccanico
- [ ] Niente moltiplicatori su attack/defense/movement legati a weather
- [ ] Niente trigger di malattia legati a weather

### Done when
- [ ] Verifica ✓ + commit `redesign-2: weather → display only`
- [ ] Tracking + update plan + update codebase_reference

---

## Fase 2b — Indicatore HUD weather

### Obiettivo
Mostrare il meteo corrente nel HUD (header) — il rolling giornaliero esiste già (Fase 2) ma nessuna parte visibile del gioco lo riporta. Solo HUD indicator, niente overlay viewport (quello è Fase 11b dopo OverworldMap v2).

### Pre-requisiti
Fase 2 ✅.

### File da modificare
- `scripts/ui/hud/HUDV2.gd` o sotto-component (probabilmente `WorldInfoPanel.gd` se esiste, altrimenti `PlayerStatusPanel` o un nuovo `WeatherIndicator.gd`)
- `locales/strings_ui.csv` (icone/abbreviazioni se servono)

### Passi
1. Identificare quale componente HUD ospita le info ambientali (giorno/notte, stagione, ecoregione)
2. Aggiungere una Label `_weather_lbl` accanto: mostra nome meteo localizzato + glyph
3. Glyph proposti (1 char ASCII):
   - Sereno → `☼` (o `*` se font non supporta)
   - Pioggia → `'`
   - Tempesta → `※`
   - Neve → `❄` (o `*`)
4. Color tint per condizione:
   - Sereno: giallo caldo
   - Pioggia: blu chiaro
   - Tempesta: viola scuro
   - Neve: bianco
5. Subscribe `EventBus.weather_changed` → refresh
6. Init: leggere `WeatherManager.get_weather_name()` al ready

### Verifica
- [ ] Avvio gioco → HUD mostra il meteo corrente
- [ ] DebugScreen → Force Weather su ognuno dei 4 → HUD aggiornato istantaneamente
- [ ] Cambio giorno (via debug time skip) con persistenza 70%: variazioni occasionali visibili

### Done when
- [ ] Verifica ✓ + commit `redesign-2b: HUD weather indicator`
- [ ] Tracking + update plan + update codebase_reference

---

## Fase 3 — Demolizione WorldSkeleton

### Obiettivo
Rimuovere **completamente** tutto il codice del WorldSkeleton 1200×1200 (mai integrato in gameplay, solo accessibile dal viewer debug). È la demolition più sicura perché niente in gameplay lo usa.

### Pre-requisiti
Fase 0 ✅.

### File da rimuovere (`git rm`)
- `scripts/world/WorldSkeleton.gd`
- `scripts/world/generators/WorldSkeletonGenerator.gd`
- `scripts/debug/WorldSkeletonViewer.gd`
- `scenes/debug/WorldSkeletonViewer.tscn` (se esiste)
- Qualsiasi save file `user://debug_skeleton.bin` legacy

### File da modificare
- `scripts/debug/DebugScreen.gd` → rimuovere bottone "Show WorldSkeleton" se presente
- `scripts/core/WorldSaveManager.gd` → rimuovere eventuale generazione/load di `world_skeleton.bin`
- `project.godot` → verificare nessuna scene o autoload rimanente

### Passi
1. Grep `WorldSkeleton` nel codebase → trovare ogni reference
2. Rimuovere import / preload / call
3. `git rm` dei 3-4 file
4. Compile check: aprire Godot, vedere se editor mostra errori
5. Lanciare gioco: lo stack di start (menu → nuova partita → village starter) deve funzionare come prima

### Verifica
- [ ] Editor Godot apre senza errori
- [ ] Gioco lancia senza crash al menu
- [ ] Nuova partita funziona
- [ ] Save/load funziona
- [ ] Nessun file binario `world_skeleton.bin` viene creato/letto

### Done when
- [ ] Verifica ✓ + commit `redesign-3: demolish WorldSkeleton`
- [ ] Tracking + update plan + update codebase_reference

---

## Fase 4 — Cleanup GameState / OverworldConstants / EventBus / Player

### Obiettivo
**Eliminare hard** tutti i campi/costanti/segnali morti. Da soft-disable a removed. Il codice deve essere pulito, non solo neutralizzato.

### Pre-requisiti
Fasi 1, 2, 3 ✅.

### File da modificare
**`GameState.gd`** — rimuovere:
- `temperature`, `active_diseases`, `needs_modifiers`
- `current_mount`, `parked_mounts`
- `current_weather` può restare (display)
- `current_signoria_id` resta (per crime system)
- `current_ecoregion` resta (per FOV/site context)
- `total_minutes`, `world_time` restano (time of day flavor)

**`scripts/world/OverworldConstants.gd`** — rimuovere:
- `OVERWORLD_TILE_COST` (per ecoregion)
- `MOUNT_MULT`, `MOUNT_ALLOWED_ECOS`
- `ECOREGION_TEMP_TARGETS`, `ECOREGION_APPROACH_RATE`
- `ECOREGION_FOW_MOD`
- `ENCOUNTER_CHANCES`
- Helper `is_impassable`, `mount_allowed_in`, `effective_mount_mult`, `snow_allowed_in`
- `SKELETON_*` const se ancora presenti

Tenere:
- `Ecoregion` enum
- `ECOREGION_NAMES`, `ECOREGION_CHARS`, `ECOREGION_COLORS`
- `OVERWORLD_TILE_SIZE_M` può restare ma diventa più cosmetica
- `MIN_MAJOR_PLACE_*` mantenuti per overworld v2 (ridimensionati: probabilmente `_TILES = 10`)
- `WEATHER_*` se WeatherManager resta come display

**`scripts/core/EventBus.gd`** — rimuovere segnali:
- `needs_changed`, `player_took_needs_damage`
- `mount_acquired`, `mount_parked`, `mount_retrieved`
- `gabella_paid`, `carovana_event`
- `chunk_loaded`, `chunk_unloaded`
- `encounter_triggered` (se era encounter random) — valutare riuso per wild_site
- Eventuali altri morti

**`scripts/core/Player.gd`** — rimuovere:
- `_get_move_cost_overworld()` formula complessa → diventa `return 5` o costante
- `_equip_mount`, `_park_mount`, `_retrieve_mount`
- Cleanup `_last_action` se solo serviva per needs

**`scripts/items/Inventory.gd`** — pulire dispatch `use_item()`:
- Rimuovere case `"needs"` (item con effetto needs ora sono lore-only o riassegnati)
- Rimuovere case `"disease_cure"` / `"disease_cure_by_item"`
- I JSON degli item con effetti needs vanno marcati per future rimozione/riassegnazione (es. cibi diventano flavor item, alcuni diventano materiali crafting)

**`scripts/combat/CombatManager.gd`** — rimuovere:
- `_check_disease_on_hit()` (già no-op da Fase 1)
- Codice morto su `dmg_taken_mult` da needs_modifiers

**`scripts/core/TimeManager.gd`** — rimuovere:
- `get_encounter_modifier()`
- `get_season_temperature_offset()`
- Hook su NeedsManager (già rimosso in Fase 1)
- Argomenti `ctx` passati a NeedsManager.tick

**`data/diseases/*.json`** — `git rm` tutta la cartella (32 file)

### Passi
1. Per ogni file modificato, grep dei symbol da rimuovere
2. Cleanup ordinato: dato-per-dato, verifica build/play dopo ogni mini-cleanup
3. Aggiornare schema save: `temperature`/`active_diseases` non più serializzati. Save legacy = ignorare campi unknown
4. Update `SaveManager.gd` per skip campi morti su load di save vecchi

### Verifica
- [ ] Build Godot pulito (no errori, no warning sui type)
- [ ] Save vecchio non rompe (load tollerante)
- [ ] Save nuovo non contiene più campi morti
- [ ] Gameplay base (nuova partita → dungeon → uscita) funziona

### Done when
- [ ] Verifica ✓ + commit `redesign-4: hard-cleanup needs/mount/encounter constants`
- [ ] Tracking + update plan + update codebase_reference

---

## Fase 5 — Faction system archivio

### Obiettivo
Ridurre il roster attivo del faction system a:
- 4 territoriali: `cattedra_canone`, `signoria_almerici`, `signoria_valtieri`, `signoria_malcorvi`
- 2 joinable: `corporazione_camere`, `corporazione_maghi` (ex Guidalotti)
- 7 nemiche: `non_morti`, `demoni`, `bestie`, `draghi`, `fuorilegge`, `aberrazioni`, `costrutti`

**Totale 13 fazioni attive**. Tutte le altre = lore-only (file JSON mantenuti per worldbuilding, ma `FactionRegistry` non le carica come attive).

### Pre-requisiti
Fase 4 ✅.

### File da modificare
- `data/factions/` → riorganizzare:
  - Creare `data/factions/_archived/` per le fazioni lore-only (cliente delle signorie, alberi corporazione, tavola_senza_nome, etc.)
  - Spostare i file delle archived nella nuova cartella
  - Mantenere attive: tier_s/cattedra_canone.json, signorie/almerici.json, valtieri.json, malcorvi.json, tier_a/corporazione_camere.json, **NUOVO** tier_a/corporazione_maghi.json (basato sui Guidalotti)
  - Spostare i 7 file nemici in `data/factions/nemici/` (probabilmente già lì)
- `scripts/core/FactionRegistry.gd` → skip `_archived/` nello scan
- `data/factions/relations.json` → ridurre a matrice ~13×13 (rimuovere righe/colonne archived)
- `scripts/core/FactionEconomy.gd` → rimuovere `PERIODIC_TAX` per fazioni morte; valutare se rimuovere tax completamente
- `scripts/core/FactionActionsService.gd` → rimuovere `try_reduce_bounty_tsn()` (TSN archived)
- `scripts/core/FactionEffects.gd` → ridurre dispatch a solo le 2 joinable attive
- Crime system: penalty rep → spostare da `milizia_campane` a signoria locale (vedi sotto Fase 14 per dettagli)

### Passi
1. Creare `data/factions/_archived/`
2. Spostare i file delle fazioni lore-only (lista esatta nel commit)
3. Creare `corporazione_maghi.json` clonando struttura da Camere + adattando descrizione lore (ex Guidalotti = accademia magica)
4. Aggiornare `relations.json` riducendo matrice
5. Aggiornare `FactionRegistry._scan_recursive` per skip `_archived`
6. Test: avvio gioco → `FactionRegistry.get_all_factions()` ritorna ~13 entry
7. Test: UI FactionScreen mostra solo le 13 attive
8. Test: NPC con `faction_id` di una archived → fallback a `civili_default` o equivalent
9. Aggiornare passive `corporazione_maghi` (placeholder: "Senso Arcano: vedi item magici a 1 tile di distanza" o simile — definire più precisamente quando si fa magic system)

### Verifica
- [ ] `FactionRegistry.get_all_factions().size() == 13`
- [ ] `FactionScreen` mostra 4 territoriali + 2 joinable + 7 nemiche
- [ ] Rep iniziale: 0 per signorie/canone, 0 per camere (member di default), 0 per maghi, -100 per nemiche
- [ ] Crime system applica penalty alla signoria locale corretta
- [ ] Save vecchio con rep su fazioni archived → load tollerante (skip)

### Done when
- [ ] Verifica ✓ + commit `redesign-5: faction roster reduction`
- [ ] Tracking + update plan + update codebase_reference + update plan_factions_system con il nuovo Guidalotti→Maghi

---

## Fase 6 — WorldData autoload + storage 300×300

### Obiettivo
Creare il **nuovo storage piatto** per overworld v2. Nessun rendering ancora, solo dati in memoria.

### Pre-requisiti
Fase 4 ✅ (constants pulite).

### File da creare
- `scripts/world/WorldData.gd` — autoload, vedi struct in `plan_overworld_system.md`
- `scripts/world/Site.gd` — Resource per i siti

### File da modificare
- `project.godot` → registrare `WorldData` come autoload (dopo `WorldState`)
- `scripts/core/WorldSaveManager.gd` → gancio per serialize/deserialize `WorldData`

### Passi
1. Definire `WorldData` con campi piatti (PackedByteArray/Float32Array per ecoregion/elevation/flags/power_id; Array per sites)
2. Costanti dimensioni: `WORLD_SIZE_TILES = 300`, `WORLD_TOTAL_TILES = 90000`
3. API `WorldData.get_tile(x, y) -> Dictionary` che ritorna `{ecoregion, elevation, flags, power_id, site_id_at_tile}`
4. API `WorldData.is_walkable(x, y) -> bool` (sea/peak/dense_forest = false)
5. `Site` resource con campi del piano (id, position, site_type, local_map_template, faction_id, name, discovered, local_map_state)
6. Save/load: serializzare blob piatti in binario + sites JSON (con Vector2i normalize come fatto in WorldSkeleton vecchio)
7. Initialize: `WorldData.initialize(seed)` → alloca arrays a 90000, tutto a 0
8. **Niente generation ancora** (Fase 7)
9. Test: load WorldData vuoto, `get_tile(0,0)` ritorna default

### Verifica
- [ ] Avvio gioco → WorldData autoload caricato senza errori
- [ ] `WorldData.is_initialized` = false al menu, true dopo new_game
- [ ] Save/load di WorldData vuoto = idempotente
- [ ] Memory footprint: ~720 KB su disco (90000 × ~8 byte/tile)

### Done when
- [ ] Verifica ✓ + commit `redesign-6: WorldData autoload + storage`
- [ ] Tracking + update

---

## Fase 7 — WorldGenerator pipeline completa

### Obiettivo
Generare un mondo 300×300 deterministico da seed, con tutti i dati (shape, elevation, rivers, ecoregions, power centers, sites, roads) popolati in WorldData. **Target tempo generazione: <2 secondi.**

### Pre-requisiti
Fase 6 ✅.

### File da creare
- `scripts/world/generators/WorldGenerator.gd` — statico, ~400-600 righe target

### File da modificare
- `scripts/core/WorldSaveManager.gd` → `generate_new_world(seed)` chiama `WorldGenerator.generate(seed)`
- Debug viewer (nuovo, leggero): `scripts/debug/WorldViewer.gd` — rendering 300×300 → png o ImageTexture, modalità topo/eco/politics/sites

### Passi (pipeline)
1. **Shape mask** — noise + smoothing su 300×300, definisce land/sea. Niente più multi-spine. Forma: regione costiera con coste su 1-2 lati, montagne all'opposto. Vedi `plan_overworld_system.md` per dettaglio.
2. **Elevation** — gradient + noise + 1 dorsale principale. Riusa logica esistente in piccolo (Priority Flood per pit fill).
3. **Rivers** — 3-6 fiumi, river trace dal high al sea. Riusa logica esistente semplificata.
4. **Ecoregions** — classify per elev × moisture. Riusa lookup esistente.
5. **Power centers** — 3 signorie + 1 cattedra del canone. Score-based + Poisson 30-50 tile min distance. Cattedra = capoluogo del Canone (un santuario, non una città politica).
6. **Voronoi** — assegnazione tile → power_id (signorie + Canone). Algoritmo come oggi, scala ridotta.
7. **Site placement** — anchor-based:
   - 3-5 cities (sui power centers)
   - 15-25 settlement (per ecoregione + signoria, distanza minima 10-15 tile dai capoluoghi e tra di loro)
   - 8-12 dungeon_entrance (in ecoregioni "wild", lontano da cities)
   - 20-30 wild_site (sparsi)
   - Tutti su tile walkable
8. **Roads** — MST tra le cities + Canone. A* cost-weighted su 300×300 (è piccolo, costo trascurabile).

### Verifica
- [ ] Generazione completa <2 secondi (target)
- [ ] WorldData popolato: 3 signorie con territori distinguibili in politics-mode
- [ ] 3-5 cities + 15-25 settlement + 8-12 dungeon_entrance + 20-30 wild_site presenti
- [ ] Tutti i siti raggiungibili via tile walkable (no isole isolate dai siti principali)
- [ ] Roads connettono almeno le cities
- [ ] Determinismo: stesso seed = stesso mondo (test con 3 seed diversi)
- [ ] Debug viewer mostra correttamente i 4 modi

### Done when
- [ ] Verifica ✓ + commit `redesign-7: WorldGenerator pipeline`
- [ ] Tracking + update

---

## Fase 8 — OverworldMap v2 + rendering + FOW + FOV + fast-travel UI

### Obiettivo
Il player può **camminare sulla mappa overworld v2**, vedere ecoregioni / siti / roads, FOW funzionante, fast-travel da menu.

### Pre-requisiti
Fase 7 ✅.

### File da modificare
- `scripts/world/OverworldMap.gd` — riscritto per leggere da `WorldData`
- `scripts/map/MapRenderer.gd` — branch `_draw_overworld()` legge WorldData
- `scripts/ui/MinimapPanel.gd` — bitmask FOW + colori ecoregione

### File da creare
- `scenes/ui/FastTravelMenu.tscn` + script

### Passi
1. `OverworldMap.populate(data, state)` carica `WorldData`, spawn player sul tile di start (es. capitale Almerici)
2. `OverworldMap._on_player_moved(pos)`:
   - Aggiorna FOW (bit set su `WorldData.world_revealed_tiles`)
   - Aggiorna `GameState.current_ecoregion`, `current_signoria_id` (da `power_id`)
   - Se tile contiene un site non-`discovered` → marca `discovered = true`, notifica
3. `MapRenderer._draw_overworld()`:
   - Compute viewport visible rect
   - Per ogni tile in rect: lookup WorldData.get_tile, scegli char + color
   - Overlay road `=`, river `~`
   - Site overlay: simbolo dedicato per tipo (`□` settlement, `▼` dungeon_entrance, `?` wild non scoperto)
   - Day phase tint (sunset/night via `TimeManager.get_day_phase()`)
   - FOW: skip tile non in `world_revealed_tiles`
4. FOV: circolare raggio 12 tile (costante, no più mod), set bit in revealed
5. `is_walkable(pos)`: query WorldData.is_walkable
6. **Fast-travel**: tasto `T` (TBD) apre `FastTravelMenu`:
   - Lista siti scoperti, ordinata per nome o distanza
   - Click → time advance cosmetico (es. +6 ore in-game), player teletrasportato sul tile del site
7. Minimap: refresh da `world_revealed_tiles`, colori ecoregione, puntini per site discovered

### Verifica
- [ ] Camminare avanti/indietro/lateralmente sul mondo overworld
- [ ] Tile esplorati restano visibili dimmed, tile non esplorati neri
- [ ] Cambio ecoregione → segnale `ecoregion_changed` emesso
- [ ] Cambio signoria → segnale `signoria_changed` emesso
- [ ] Roads visibili (overlay `=`)
- [ ] River visibile (overlay `~` colorato diverso da sea)
- [ ] Site simboli visibili quando in FOV
- [ ] Fast-travel: apri menu → click → teleport + time advance
- [ ] Minimap progressivo
- [ ] Day phase tint visibile a sunset/night

### Done when
- [ ] Verifica ✓ + commit `redesign-8: overworld v2 rendering + fast-travel`
- [ ] Tracking + update

---

## Fase 8b — Viewport weather effects (overworld + local map)

### Obiettivo
Effetti visivi atmosferici on-screen quando il meteo non è Sereno: pioggia animata, fiocchi di neve, lampi di tempesta. Solo cosmetico — niente effetti meccanici.

### Pre-requisiti
Fase 8 ✅ (OverworldMap v2 rendering esiste). Fase 2b ✅ (HUD indicator c'è).

### File da creare
- `scripts/ui/weather/WeatherOverlay.gd` (CanvasLayer o Control sopra il viewport)
- Eventuali `scripts/ui/weather/RainParticles.gd`, `SnowParticles.gd`, `LightningFlash.gd`

### Passi
1. `WeatherOverlay` come CanvasLayer alto (sopra MapRenderer ma sotto HUD)
2. Effetti per condizione:
   - **Pioggia**: random `'` cyan-blu che scendono verticalmente; densità media; 60-100 particelle simultanee
   - **Tempesta**: pioggia densa (150-200 particelle) + flash bianco/giallo occasionale (1 ogni 3-10 secondi)
   - **Neve**: `*` o `•` bianchi che scendono lentamente con leggera oscillazione orizzontale; densità bassa (40-60 particelle)
   - **Sereno**: nessun overlay (default)
3. Subscribe `EventBus.weather_changed` → switch effect attivo
4. Disabilitare overlay quando si entra in `building`/`dungeon` (siamo al chiuso)
5. Riattivare quando si torna in `overworld`/`village`/`city` outdoor
6. Performance: limitare a 200 particelle massime, reuse pool, no allocazione per frame

### Verifica
- [ ] Tempesta visibile sull'overworld
- [ ] Pioggia visibile nei villaggi outdoor
- [ ] Niente effetti in dungeon
- [ ] FPS stabile (60+ con effetti attivi)
- [ ] Cambio meteo via debug → transizione visiva immediata

### Done when
- [ ] Verifica ✓ + commit `redesign-8b: viewport weather effects`
- [ ] Tracking + update

---

## Fase 9 — Site → local map transition system

### Obiettivo
Premere `E` su un tile site dell'overworld → carica la local map associata. Persistence del `local_map_state` per ogni site.

### Pre-requisiti
Fase 8 ✅.

### File da modificare
- `scripts/core/WorldManager.gd` → riconoscere `site_id` come map_id e caricare la sua local map
- `scripts/world/LocationRegistry.gd` → estensione per supportare `site_<...>` IDs con state persistente
- `scripts/world/Site.gd` → metodi `get_local_map_id()`, `mark_visited()`

### Passi
1. Tile overworld con `site_id != ""` mostra prompt "Premi E per entrare"
2. Player preme E → `WorldManager.change_map(site.local_map_id, entry_position)`
3. `LocationRegistry.get_or_generate(site.local_map_id)`:
   - Lookup template per `site_type` + `ecoregion` + `signoria_id`
   - Carica MapData dal template (handcrafted) o genera procedurale (wild_site)
   - State persistente: nemici morti, NPC stato, loot prelevato
4. Player spawnato sul tile entry (definito dal template come transition `from_overworld`)
5. Local map ha una transition `to_overworld` → return su tile overworld del site
6. **Niente template ancora — solo infrastruttura** (Fase 10-12 creano i template)
7. Per testare: usare un template stub (es. una stanza vuota con un return-to-overworld transition)

### Verifica
- [ ] Premi E su site → carica local map stub
- [ ] Uscita dalla local map → torno sull'overworld nel tile giusto
- [ ] Re-entrata nello stesso site → state preservato
- [ ] Save/load durante la sessione local map → ricarica corretta

### Done when
- [ ] Verifica ✓ + commit `redesign-9: site → local map transition`
- [ ] Tracking + update

---

## Fase 10 — Local map templates handcrafted (settlement + city)

### Obiettivo
Creare i primi template handcrafted per **insediamenti** (settlement + city). Almeno 2-3 settlement variati e 1 city completa (es. capitale Almerici).

### Pre-requisiti
Fase 9 ✅.

### File da creare
- `data/local_maps/settlement/village_alpine.tscn` (e .gd se serve)
- `data/local_maps/settlement/village_coastal.tscn`
- `data/local_maps/settlement/village_woodland.tscn`
- `data/local_maps/city/almerici_capital.tscn`

### Passi
1. Definire MapData layout in editor (probabilmente esiste già un workflow CityBuilder)
2. Ogni template ha:
   - Tile mappa (dimensioni 70×70 per settlement, 100×100 per city)
   - Spawn point per player (entry from overworld)
   - NPC slot definiti (placeholder NPC, populate procedurale)
   - Vendor slot (1-2 per settlement, 4-6 per city)
   - Quest giver slot
   - Transition exit (`to_overworld`)
3. Sistema di slot personalizzazione: ogni slot ha `{type: "vendor_blacksmith"}` o `{type: "quest_giver_camere"}` e WorldGenerator/Loader popola con NPC reali dal pool
4. Faction-coloring: il template è "neutro", l'NPC che ci spawna ha la `faction` della signoria del site
5. Verifica: entra in 1 settlement → 5-8 NPC visibili, 1-2 vendor interagibili
6. Entra nella city Almerici → 15-20 NPC, 5+ vendor, quest giver Camere, accesso sub-location (taverna template)

### Verifica
- [ ] Settlement spawned con NPC corretti per faction
- [ ] Vendor interagibili (anche se vendor menu è quello esistente)
- [ ] City con sub-location (taverna apre come map building)
- [ ] Uscita → torno overworld
- [ ] Re-entrata: NPC vivi, oggetti acquistati restano nell'inventario player

### Done when
- [ ] Verifica ✓ + commit `redesign-10: settlement/city templates`
- [ ] Tracking + update

---

## Fase 11 — Dungeon entrance + bridge a dungeon system

### Obiettivo
Site di tipo `dungeon_entrance` carica una local map "di superficie" (es. una rovina, una bocca di grotta, un'entrata sotterranea). Dentro questa local map c'è una scala/porta che porta al **dungeon vero** (multi-piano, sistema esistente).

### Pre-requisiti
Fase 9 + sistema dungeon esistente ✓.

### File da creare
- `data/local_maps/dungeon_entrance/cave_mouth.tscn`
- `data/local_maps/dungeon_entrance/surface_ruin.tscn`
- `data/local_maps/dungeon_entrance/abandoned_mine.tscn`

### Passi
1. Template piccoli (~50×50)
2. Pochi NPC (max 1-2, es. un "guardiano della rovina" o vuoto)
3. Pochi nemici (max 2-3 di scorta)
4. **Una transition** verso il dungeon piano 1: target_id = `dungeon_<site_id>_floor_1`
5. Il dungeon si **rigenera proceduralmente al primo ingresso** (sistema esistente) ma il `dungeon_<site_id>` è stable → state persistente
6. Quest-linked dungeon: marcare il site come `is_quest_dungeon = true`, in tal caso usa layout handcrafted invece di procedurale
7. Uscita dal piano 1 → torno nel `dungeon_entrance` (non sull'overworld)
8. Uscita dal `dungeon_entrance` → overworld

### Verifica
- [ ] Entra in dungeon_entrance da overworld
- [ ] Esplora local map, eventuali nemici di scorta
- [ ] Trova scala → entra in dungeon piano 1 (procedurale)
- [ ] Sali la scala dal piano 1 → torno in dungeon_entrance
- [ ] Esco dal dungeon_entrance → torno overworld
- [ ] Stato dungeon persistente: nemici morti, loot raccolto

### Done when
- [ ] Verifica ✓ + commit `redesign-11: dungeon entrance bridge`
- [ ] Tracking + update

---

## Fase 12 — Wild site procedurale

### Obiettivo
Site di tipo `wild_site` → local map procedurale (riuso di `EncounterGenerator` snellito). Sub-tipi: `bandit_camp`, `creature_lair`, `surface_ruins`.

### Pre-requisiti
Fase 9 ✅.

### File da modificare
- `scripts/world/generators/EncounterGenerator.gd` — rimuovere `clearing`, `wilderness_camp`. Mantenere `bandit_camp`, `creature_lair`, `surface_ruins`.
- `scripts/world/LocationRegistry.gd` — riconoscere `site_wild_<id>` e chiamare EncounterGenerator

### Passi
1. Wild site ha `local_map_template = "wild_bandit_camp"` (o lair, ruins)
2. Al primo ingresso: EncounterGenerator genera mappa proceduralmente con seed = `site.id.hash()`
3. State persistente: nemici morti restano morti, loot prelevato resta prelevato
4. Pool nemici per `bandit_camp` = `fuorilegge`, per `creature_lair` = ecoregion-based (bestie/non_morti/aberrazioni), per `surface_ruins` = niente o pochi
5. **Loot abbondante in ruins** (compensa l'assenza di combat)

### Verifica
- [ ] Entra in wild bandit camp → ~5-8 bandit, leader, fuoco e tende
- [ ] Entra in creature lair → 3-6 bestie / non-morti
- [ ] Entra in surface ruins → loot ground/chest, pochi/zero nemici
- [ ] Uscita → overworld; re-entrata: nemici morti, loot prelevato
- [ ] Glyph overworld dopo clear: TBD (cambia o no?). Default: resta uguale.

### Done when
- [ ] Verifica ✓ + commit `redesign-12: wild site procedural`
- [ ] Tracking + update

---

## Fase 13 — Crafting system

### Obiettivo
Sistema crafting completo: DB ricette, service runtime, UI menu, integrazione NPC vendor (blacksmith/armorer).

### Pre-requisiti
Item system esistente ✓.

### File da creare
- `scripts/crafting/CraftingDB.gd` — autoload, carica ricette
- `scripts/crafting/CraftingService.gd` — `can_craft(recipe_id)`, `craft(recipe_id)`
- `scenes/ui/CraftingMenu.tscn` + script
- `data/crafting/recipes/*.json` — 10-15 ricette starter Tier 1
- `data/items/materials/*.json` — materiali base (ingot_iron, wood_oak, leather_strip, ecc.)

### File da modificare
- `scripts/entities/NPC.gd` → riconoscere `npc_type = "blacksmith"`/`"armorer"` → apre CraftingMenu
- Vendor system esistente: integrare CraftingMenu come modalità del vendor crafter

### Passi
1. Definire schema ricetta (vedi `plan_crafting_system.md`)
2. Creare 5-8 materiali base
3. Creare 10-15 ricette starter (Tier 1)
4. CraftingDB: scan ricursivo di `data/crafting/recipes/`
5. CraftingService: API
6. CraftingMenu: tab Armi/Armature, lista ✓/✗, conferma
7. NPC blacksmith/armorer in 2-3 settlement + nelle city
8. Test: vai dal fabbro → vedi lista → cratta → item in inventario

### Verifica
- [ ] Avvio gioco → CraftingDB carica N ricette
- [ ] Interagisci con NPC fabbro → CraftingMenu apre
- [ ] Ricette grigiate se mancano materiali, materiali mancanti listati
- [ ] Crafta → materiali consumati, item in inventario
- [ ] Save/load preserva inventario post-craft

### Done when
- [ ] Verifica ✓ + commit `redesign-13: crafting system`
- [ ] Tracking + update

---

## Fase 14 — Adventurer's Guild + Crime retargeting + Faction maghi

### Obiettivo
- **Camere di Condotta**: aggiungere quest generiche procedurali (Adventurer's Guild)
- **Crime system**: rep penalty target = signoria locale (non più milizia_campane)
- **Corporazione Maghi**: definire passive base + quest di ingresso (anche se senza magic system attivo)

### Pre-requisiti
Fasi 5, 8, 10 ✅.

### File da creare
- `scripts/quests/QuestTemplateDB.gd` — autoload, carica template
- `data/quests/templates/*.json` — template procedurali (kill_boss, clear_camp, fetch_items, scout_dungeon, escort_npc)
- `data/quests/templates_pool.json` — pool di varianti (nomi, ricompense, target)
- `scripts/quests/QuestGenerator.gd` — genera quest concreta da template + WorldData

### File da modificare
- `scripts/ui/QuestBoardMenu.tscn` o nuovo: bacheca quest delle Camere
- `scripts/core/CrimeSystem.gd` → rep penalty su `GameState.current_signoria_id`
- `data/factions/tier_a/corporazione_maghi.json` → passive base placeholder ("Lente d'Inchiostro: identifica item magici in tempo reale" o simili — non magic-system dependent)

### Passi
1. Definire schema template quest
2. 5-8 template starter:
   - `explore_dungeon` — esplora un dungeon site casuale → ricompensa XP + oro
   - `clear_camp` — wild_site bandit_camp → kill all + small reward
   - `kill_boss` — boss di un dungeon specifico
   - `fetch_materials` — porta N materiali al richiedente
   - `scout_settlement` — visita un settlement non ancora scoperto
3. QuestGenerator: random pick template, fill params dal WorldData
4. NPC Camere in capitale ha "Bacheca delle Condotte" interagibile → mostra 5 quest disponibili (refresh ogni X giorni o ogni rest)
5. Crime: aggiornare `_apply_post_crime_rep_penalty` per usare signoria locale invece di milizia_campane
6. Definire passive base maghi (placeholder, da riscrivere quando magic system arriva)

### Verifica
- [ ] Apri bacheca camere → 5 quest visibili con descrizione + ricompensa
- [ ] Accetta quest → quest log popolato
- [ ] Completa quest target → ricompensa data
- [ ] Crime in territorio Almerici → rep Almerici cala
- [ ] Join corporazione_maghi → passive applicata

### Done when
- [ ] Verifica ✓ + commit `redesign-14: adventurer guild + crime retarget + maghi`
- [ ] Tracking + update

---

## Fase 15 — Save/Load completo + balance + polish

### Obiettivo
Tutto persistente e bilanciato. Smoke test full loop. Fine del redesign.

### Pre-requisiti
Fasi 1-14 ✅.

### Passi
1. **Save**: WorldData (300×300, ~720 KB) + Sites Array (50-70 entries) + per ogni site visited il `local_map_state` (via LocationRegistry)
2. **Load**: ripristina WorldData, sites, sites_state, GameState (player pos, inventory, classe, attributes, faction rep, criminal record)
3. **Balance pass**:
   - Quanti tile in media servono per attraversare? Target 5-10 minuti gameplay
   - Quanti combat in media in un wild_site? Target 5-15 turni
   - Crafting cost: bilanciare con gold drops
   - Quest reward proporzionate a difficoltà
4. **Polish**:
   - HUD pulizia (rimuovere ultimi residui needs)
   - Notifiche aggiornate
   - Locale strings: aggiungere chiavi per nuovi sistemi
5. **Smoke test full loop**:
   - Nuova partita → spawn in capitale Almerici
   - Esplora settlement vicino
   - Accetta quest dalle Camere
   - Vai al wild site → combatti → loot
   - Cratta spada al fabbro
   - Trova dungeon entrance → entra dungeon → boss → uscita
   - Fast-travel a un altro settlement
   - Save → reload → tutto preservato

### Verifica
- [ ] Smoke test completo passes
- [ ] Nessun crash, nessun errore console
- [ ] Save < 5 secondi, load < 3 secondi
- [ ] HUD pulito (no needs, no temperature, no mount)
- [ ] FactionScreen mostra solo 13 fazioni attive

### Done when
- [ ] Verifica ✓ + commit `redesign-15: save/load + balance + polish`
- [ ] Tracking + update
- [ ] **Redesign v2 COMPLETO** 🎉

---

## Stato fasi

| # | Fase | Status |
|---|------|--------|
| 0 | Allineamento documentazione | ✅ |
| 1 | Soft-disable NeedsManager + DiseaseRegistry | ✅ |
| 2 | WeatherManager → display only | ✅ |
| 2b | Indicatore HUD weather | ✅ |
| 3 | Demolizione WorldSkeleton | ✅ |
| 4 | Cleanup GameState / OverworldConstants / EventBus / Player | ✅ |
| 5 | Faction system archivio | ✅ |
| 6 | WorldData autoload + storage 300×300 | ✅ |
| 7 | WorldGenerator pipeline completa | ✅ |
| 8 | OverworldMap v2 + rendering + FOW + FOV + fast-travel | ✅ |
| 8b | Viewport weather effects (rain/snow/lightning) | ⏳ |
| 9 | Site → local map transition | ✅ |
| 10 | Local map templates handcrafted (settlement + city) | ✅ |
| 11 | Dungeon entrance + bridge | ✅ |
| 12 | Wild site procedurale | ⏳ |
| 13 | Crafting system | ⏳ |
| 14 | Adventurer's Guild + Crime retarget + Maghi | ⏳ |
| 15 | Save/Load + balance + polish | ⏳ |

**Legenda**: ✅ done · ⏳ pending · 🚧 in progress · ⚠ blocked
