# Lista di attività da completare in futuro

> Ordinata per dipendenze tecniche. Ultimo riordino: **2026-06-02** (allineato a `redesign_system.md`: rimossi i sistemi fuori scope). Ogni sistema è implementabile solo se i predecessori sono completi.

---

## Stato sintetico

- ✅ **Completi**: Time (flavor only), Overworld v2 (400×400), Dungeons (scopi correnti), Local Map (centrale), **Crafting**, Class System (A–L + branching + UI tree), **Sistema Abilità / Magic v5**, Item base (0–9), Enemy (30), Faction (13 attive), Quest base + **Adventurer's Guild** (quest procedurali).
- 🟡 **Quasi**: Crime System (solo omicidio NPC — alcune voci pending).
- ✅ **Redesign generazione dungeon COMPLETO** (SPD-style, `plan_dungeon_redesign.md` — macro-fasi **A→F tutte ✅**): pipeline Initialize→Build→Paint · builder Loop/Line/Bsp/Template/**FigureEight** · tile-grid a livelli+temi (acqua/vegetazione/voragini organiche stile `Patch.generate`)+muri interni · contenuto gen-time (shrine/feelings/altari+flavor-text/quest TemplateBuilder) · stato&persistenza (props rompibili/segrete/vault+chiave cross-floor) · validator **anti-softlock**+metriche. Harness 0 violazioni/193 floor. *(resta solo: playtest in-game D/E save/load)* → **sblocca il balance numerico**.
- 🔝 **In corso / prossimo**: **Item System — attributi personaggio** (STR/DEX/INT/VIT/WIL) e/o **balance numerico** abilità/classi (ora sbloccato dal dungeon system completo).
- 🔜 **Poi**: **Item System — attributi personaggio** (STR/DEX/INT/VIT/WIL) → NPC Fase 2 → Vendor (economia) → Quest espansioni.
- ⏳ **Bloccato di proposito**: balance numerico abilità/classi (serve un Dungeon System "completo del tutto").
- ⛔ **Rimossi dallo scope** (vedi sezione sotto): Needs, Camping, Travel, Mount, Weather meccanico.

---

## ⛔ Rimossi dallo scope (redesign v2, 2026-05-28 — NON reintrodurre)
*(fonte: `redesign_system.md` §"Sistemi rimossi"; codice già demolito nelle fasi redesign-1/3/4/5)*

- **Needs System** (fame/sete/sonno/temperatura/32 malattie) — rimosso dal repo. Il tempo passa solo come flavor visivo (giorno/notte), nessuna meccanica.
- **Camping System** — rimosso (`plan_camping_system.md` eliminato).
- **Travel System** (carovane, navi, fermate, consumo risorse in viaggio) — rimosso (`plan_travel_system.md` eliminato).
- **Mount System** — rimosso concettualmente.
- **Weather meccanico** — `WeatherManager` resta **solo display visivo** (niente moltiplicatori su combat/movement). Effetti grafici viewport = polish opzionale (§5).
- **Gabelle / tasse di confine** — rimosse.
- **ChunkStreaming + WorldSkeleton 1200×1200** — rimossi (mondo compatto sta tutto in RAM).
- **Combat / encounter random sull'overworld** — *zero combat sull'overworld*. Il combattimento vive solo in local map / wild site / dungeon. (Gli encounter di esplorazione esistono **nelle local map**, non sull'overworld.)

---

## 1. Sistemi da implementare (ordine per dipendenze)

- [~] **🔝 Redesign generazione procedurale dungeon** *(plan_dungeon_redesign.md — SPD-style, macro-fasi A→F)*
  Pipeline Initialize→Build→Paint, stanze tipizzate, builder di topologia (loop/figure-8), tile-grid a livelli (vocab City Builder) + painter tematici, special/secret/vault/quest rooms + props/flavor-text, tooling+validator. **Backwards-compatible** (firma `FloorGenerator.generate` + `MapData` + stack enemy/loot invariati; persistenza deterministica nel mondo).
  - [x] **Macro-A** — Fondamenta & tooling: pipeline a fasi (`DungeonRoom`/`DungeonConnection`/`BspBuilder`/`BasePainter`), `FloorGenerator` v2 byte-identico, `DungeonValidator` + `DungeonViewer` (DebugScreen tile DUNGEON) + harness headless. Compile-clean · **validator 0 violazioni/50 seed (129 floor)** · fix bug pre-esistente falò-su-scala (`ContentPlacer`). *(playtest dungeon reale in-game da fare)*
  - [x] **Macro-B** — Topologia & stanze: `LoopBuilder` (griglia/anello, no-overlap), room types treasure/guard (`RoomInitializer`), `DoorPlacer` (porte su connessioni), `EnemyPlacer`/`ContentPlacer` hint+guaranteed-chest. Rimosso `DungeonGenerator` legacy. Harness 0 violazioni/129 floor. *(playtest in-game da fare)*
  - [x] **Macro-C** — Estetica & temi: tile-grid a livelli (`tile_layers` z-index, vocab City Builder, RLE+round-trip) + `MapRenderer` gated, `TileVocabulary`, `ThemePainter` (cave/crypt/ruin/tower), `DungeonTheme`, `LineBuilder`, retune `BalanceDungeon` (più grandi/più piani). Harness 0 violazioni/193 floor. **+ C-refine** (feedback): densità mostri ~2.5-3×, palette tema distinte + acqua/rampicanti/**chasm** bloccanti. **+ C-refine 2**: acqua/vegetazione/voragine ora **organiche** via port di `Patch.generate` SPD (noise+cellular-automata→blob connessi, variante per vicini); harness blob 6-15/100-300 celle, 0 violazioni/193 floor. **+ C-refine 3**: acqua/chasm in **tutti i temi** (water 100% floor, chasm 26-85%), fill+smoothing più alti (meno sparso), chasm su stanze medie 1-3 pit, + **muri interni** "non portanti" con varco (BFS connettività). 0 violazioni/193 floor.
  - [x] **Macro-D** — Contenuto gen-time: special su branch (`RoomInitializer` + shrine + `_critical_path`), **level feelings** (`DungeonFeeling` none/large/lush/flooded/dark, modula sizing/painter/loot, annuncio in `WorldManager`), **props testuali** altari/iscrizioni/tombe (`LoreProp` + `FlavorText` da `data/dungeon/flavor_text/*.json` no-repeat seeded + `PropPlacer`), **quest dungeon** (`TemplateBuilder` + `data/dungeon/templates/*.json`). Harness 0 violazioni/193 floor + template 0 issues. *(D.4 capability pronta, nessun quest la usa ancora)*
  - [x] **Macro-E** — Stato interattivo & persistenza: **E.1** fondazione (`LocationState.entity_states` + `mark_entity_state`/`apply_state`/`get_persistent_state`, round-trip JSON PASS), **E.2** props rompibili (`Breakable` bump-to-break, non respawnano), **E.3** segrete (`SecretDoor` scoperta passiva, strict off-path, solo ricompense), **E.4** vault+chiave cross-floor (`LocationRegistry` decide j≥2/i<j, `VaultKey`+`Door` locked con `chiave_vault`, anti-softlock by-construction). Harness 0 violazioni/193 floor + persistence/vault PASS. *(playtest save/load in-game da fare)*
  - [x] **Macro-F** — Validazione & rifinitura: `DungeonValidator` completo (special raggiungibili · **anti-softlock**: porte locked/secret mai sulla critical path, nessuna chiave in segreta · `validate_dungeon` cross-floor chiave-prima-della-porta), `DungeonViewer` mostra vault+entità D/E, `_metrics_report` (min/avg/max), **`FigureEightBuilder`** (topologia a 8, figure8=49/193 floor). 0 violazioni/193 floor con tutto attivo.
  - **🎉 REDESIGN DUNGEON COMPLETO (A→F)**. Builder: Loop/Line/Bsp/Template/FigureEight. Resta solo: playtest in-game D/E (save/load props/segrete/vault). **Sblocca il balance numerico.**

- [ ] **Item System — attributi personaggio** *(plan_item_system.md)*
  STR/DEX/INT/VIT/WIL che scalano le stat. **Prerequisito** per: bilanciamento classi Tier 4–6, Licenza di Classe, requisiti-attributo sugli item, affissi con requisiti. Dipende da Class System (fatto).

- [ ] **NPC System — Fase 2** *(plan_npc_system.md)*
  Routine NPC keyword-based + accumulator, schedule venditori (`open_slot`/`close_slot`/`is_open()`). Dipende da Time System.

- [ ] **Vendor System — espansione economica** *(plan_vendor_system.md)*
  Il vendor base esiste (incl. vendor-crafter, redesign Fase 13). Manca: prezzi compra/vendita, stock/restock, **sconti per fazione** (`FactionEconomy.get_price_multiplier()`). Dipende da NPC Fase 2.

- [ ] **Quest System — espansioni** *(plan_quest_system.md)*
  `deadline` via `total_minutes`, quest world-persistent, quest a catena/condizionali. (L'Adventurer's Guild procedurale è già fatto — vedi §2.) Dipende da Time + NPC Fase 2 + Vendor.

- [ ] **Background Events System** *(plan_background_events_system.md — da progettare)* ⚠ *non esplicitato nel redesign — confermare se ancora in scope*
  Eventi mondo che avanzano mentre il player è altrove (WorldActor). Dipende da Overworld.

---

## 2. Sistemi completi — rivedere/integrare con i sistemi futuri

- [x] **Sistema Abilità / Magic v5** *(plan_magic_system.md — COMPLETO ~95%)*
  60 classi × (8 abilità + 2 buff), 6 slot, throwable slot 5, evoluzione forzata, ascensione T6, transform (3 forme) + summon (5), HOOK_REGISTRY custom, **UI Branch Tree visuale** (pannello K → tab "Albero classi"), CI 0 errori.
  → ⏳ **Balance numerico** rimandato a Dungeon System completo.
  → Nota di design: risolve la "questione aperta magic system" del redesign. Il concept "scuole di magia apprese via libri/maestri indipendenti dalla classe" è stato **assorbito** dalle abilità per-classe + branch tree (un eventuale spell-learning separato sarebbe un nuovo design da confermare).

- [x] **Class System — A–L + Branching + UI tree** *(plan_dev_phases.md, redesign-16l/17a-e, M10)*
  ClassRegistry/Runtime/Respec/AllyManager; 60 classi T0–T6; `evolves_to` + ClassValidator; **dual passive+active per OGNI classe**; **mantieni-passive al cambio classe** (collezione per-personaggio); branch tree visuale.
  → ⏳ Balance Tier 4–6 dopo Item-attributi. (opz.) UI loadout panel (L) / buff panel (B) — l'AbilitySlotBar copre già l'essenziale.

- [x] **Crafting System** *(plan_crafting_system.md — NUOVO, redesign Fase 13)*
  CraftingDB/Service/Menu, ricette armi+armature, materiali drop/vendor, vendor-crafter NPC (fabbro/armaiolo). Niente skill/leveling: ricetta accessibile se hai i materiali.
  → (opz.) Estensione futura ad altre categorie (alchemy/enchant) — esplicitamente fuori scope per ora.

- [x] **Item System base — Fasi 0–9** *(plan_item_system.md — invariato dal redesign)*
  Item, affissi, loot tables, LootScreen, identificazione, budget per floor/dungeon.
  → Rivedere: prezzi vendita/acquisto (Vendor); requisiti-attributo sugli item (Item-attributi); key items reali (Quest espansioni).

- [x] **Enemy System** *(30 nemici, tier 1–6, calibrati)*
  TTK validato, `rep_on_kill` + `faction_id` su tutti.
  → Rivedere: TTK dopo Item-attributi; **pool nemici per ecoregione nelle local map / wild site** (non sull'overworld — lì zero combat).

- [x] **Faction System** *(plan_factions_system.md — POST-REDESIGN: 13 attive)*
  4 territoriali (`cattedra_canone`, `signoria_almerici/valtieri/malcorvi`) + 2 joinable (`corporazione_camere`, `corporazione_maghi` ex-Guidalotti) + 7 nemiche. Le altre = lore-only archiviate (`_archived/`). Rep/membership/passive/effects/economy/screen/relations.
  → Rivedere: sconti shop per fazione (Vendor §1); trigger rep ambientali (§4).

- [x] **Quest System base + Adventurer's Guild** *(QuestManager + redesign Fase 14)*
  Start/complete, reward XP/oro/join_faction; **quest generiche procedurali** dalle Camere di Condotta (kill_boss/clear_camp/fetch/scout/escort) con reroll bacheca.
  → Rivedere: `deadline`, world-persistent, quest a catena (§1 espansioni).

- [~] **Crime System** *(plan_crime_system.md — SOLO omicidio NPC per redesign)*
  CrimeSystem autoload, Guard, arresto, fuga; rep penalty sulla **signoria locale** (retarget da milizia_campane, redesign Fase 14). Niente furto/sconfinamento/contrabbando (fuori scope).
  → Completare voci pending (§4), poi rivedere integrazione Time (guardie di notte? prescrizione?) e NPC (testimoni con routine).

- [x] **Time System** *(plan_time_system.md — flavor only)*
  `total_minutes`, `TimeManager`, hook in `Player._action_done()`, HUD label, WaitScreen, save/load, continuità multi-personaggio. **Nessuna meccanica** legata (no needs/encounter modifier).
  → Rivedere: zonazione climatica + stagioni se mai servisse (cosmetico).

- [x] **Overworld System v2** *(plan_worldgen_v2.md — redesign-16a..16l, 400×400)*
  4 signorie, Priority-Flood drainage, D8 rivers, multi-ridge elevation, laghi, ponti in road A*, 12 ecoregioni, format v2 binario con FOW, fast-travel, zero combat.
  → **Fix di generazione ancora aperti: vedi §3.**

- [x] **Dungeons System** *(plan_dungeons_system.md — scopi correnti, redesign-11)*
  Per-site lazy generation, `dungeon_<site>_floor_<n>`, dungeon_entrance bridge (cave_mouth/surface_ruin/abandoned_mine), balance per signoria/danger_rating.
  → Rivedere: typing per ecoregion (cave/crypt/tower); `dungeon_bosses_defeated` dict per quest reward. **Il "completo del tutto" qui sblocca il balance abilità/classi.**
  → 🔧 **Redesign generazione layout in corso** (macro-fasi A→F): `plan_dungeon_redesign.md`. **Macro-A ✅** (pipeline a fasi + tooling, compile-clean). Vedi §1.

- [x] **Local Map System** *(plan_local_map_system.md — CENTRALE, redesign-12/16h/16i)*
  Wild sites procedurali (bandit_camp/creature_lair/surface_ruins), encounter di esplorazione (5%/step, cooldown 8), template manuali dal CityBuilder (settlement/city), dungeon entrance.
  → Rivedere: **più template** per varietà insediamenti/wild (proposta redesign: 5–8 per tipo).

---

## 3. Overworld generation — fix da fare *(WorldGenerator, plan_worldgen_v2.md)*

- [ ] **Catene montuose mai adiacenti** — due catene non si devono mai toccare (sempre spazio percorribile tra loro).
- [ ] **Nessun power center irraggiungibile** — nessuna città può spawnare in un punto da cui il player non può raggiungerla.
- [ ] **Tutte le città collegate da strada** — ogni power center in un punto raggiungibile da strada; la rete stradale deve connettere tutte le città tra loro.
- [ ] **Probabilità spawn città su tile migliori** — più probabile lungo un fiume, vicino al mare (non troppo), all'incrocio di due fiumi.
- [ ] **Bordo continente = catena montuosa** — dove il continente esce dal canvas ci dev'essere una catena montuosa che parte da fuori mappa (evita il "muro invisibile").

---

## 4. Faction System — voci ancora mancanti
*(roster post-redesign: 13 attive. Vedi plan_factions_system.md)*

- [ ] **Shop benefits per fazione** — sconti/prezzi legati alla rep. Dipende da Vendor §1.
- [ ] **Sistema location-events** — es. "entra in un dungeon senza condotta" → penalità rep `corporazione_camere`; trigger ambientali per-location/fazione.
- [ ] **Trigger rep ambientali** (deferred, dipendono da sistemi specifici):
  - `cattedra_canone`: uso magia proibita / offerte in chiese (magic system ora c'è → **rivalutabile**)
  - `corporazione_camere`: contratti completati/falliti in tempo (dip. quest deadline §1)
  - `non_morti` / `bestie`: `rep_on_kill` negativo per negromante/ranger/druido (class system ora c'è → **rivalutabile**)

---

## 5. Quality / Polish

- [ ] **HUD V2 — restyling grafico** *(priorità: quando si integrano assets grafici — font, icone, sfondo)*. Funziona ma è brutto.
- [ ] **Viewport weather effects** *(redesign Fase 8b — ⏳ unica fase redesign non chiusa, cosmetica)*: pioggia/neve/lampi on-screen quando il meteo non è Sereno; niente effetti meccanici; off al chiuso.
- [ ] **AI differenziata** per controller/assassin/artillery — controller mantiene distanza, assassin approccio dal retro, artillery ranged.
- [ ] **Validazione TTK Tier 3–6** con CombatSimulator dopo qualche run reale.
- [ ] **Quest world-persistent dopo permadeath** — "la quest costa di più", "muore un NPC nel villaggio", "il dungeon diventa più difficile".
- [ ] **Armature storicamente accurate** (1100–1700) + qualche fantasy.
- [ ] **Armi storicamente accurate** (1100–1700) + qualche fantasy.
- [ ] **Più template local map** — varietà insediamenti/wild (5–8 per tipo).
- [ ] **Drop prestazioni minimappa** — controllare e profilare.
- [ ] **Drop prestazioni minimappa** — implementare tilemap Layer nativo di godot al posto dell'immediate mode draw().
- [ ] **Comportamento cadaveri** — per lootare si deve stare *sopra* il tile, non accanto.
- [ ] **FOV dungeon** — Il FOV nel dungeon deve essere a gradiente, non a celle.
- [ ] **Abilità — rifiniture opzionali** *(plan_magic_system.md, non bloccanti)*: UI loadout panel (L) + buff panel (B); level-up popup grafico (ora solo notification); pan/zoom del branch tree (ora statico/scrollabile); costo `charges` in `_pay_cost` (nessun content lo usa).
- [ ] **Schermata abilità** — Sistemare la schermata delle abilità in modo da poter assegnare le abilità delle nuove classi.
- [ ] **(opz.) Sprite porta aperta local** — `entity_door_open.png` in `assets/sprites/local/` per distinguere visivamente la porta aperta (ora chiuso/aperto riusano `entity_door.png`). *Non bloccante.* Le **chest local riusano già la tile del set dungeon** (`sprite_map.json` → `res://…dungeon…`), nessun asset chest richiesto. Logica entità local completa: door/chest/well/plant/port/item = `LocalProp`/`Chest` con collisione+interazione+sprite+persistenza; chest generic/inventario-fisso nel City Builder.
- [x] ~~**Blending floors dungeons**~~ ✅ FATTO — atlante floor pre-bakato a load (`_build_floor_atlas`), blend SS3 solo tiles centrali di materiale diverso, bordi invariati. Confermato "perfetto".
- [ ] **Overworld rendering — perf/feel** *(continua sessione 2026-06-04. GIÀ FATTI: movimento player tweened `Player._update_move_visual`/`MOVE_FOLLOW_SPEED`; bake del blend bordo-bioma SPALMATO su `MapRenderer._process` → no freeze/spike; cache blend PERSISTENTE su `WorldData.ow_blend_cache` → niente ribake a ogni rientro)*:
  - [ ] **FOV/luce "glide" col player** — *approccio DECISO: layer di luce separato* (overlay che segue la posizione VISIVA del player, solo riposizionato ogni frame, NON ridisegnato → glide perfetto + alto fps + rimuove i ~1300 poligoni del gradiente per-cella). Toccare `_draw_overworld`: Pass 1 (`ow_ov`), Pass 3 (`_draw_gradient_cell`), dimming siti Pass 4. Solo overworld (gradiente radiale, no LOS — il FOV dungeon è LOS, vedi voce separata sopra).
  - [ ] **Pop-in prima visita** — col bake-spread le celle di bordo "appena viste" restano non-blendate 1-2 frame (riempimento cella-per-cella visibile). Opzioni: persistenza su disco (`user://`, per `world_seed`) → bake una volta per sempre; oppure pre-bake al world-gen (durante il loading) → zero pop-in.
  - [ ] **Base ~15ms** — redraw overworld ~15ms costante anche senza bake (al limite budget 60fps): gradiente per-cella (risolto dal layer-luce sopra) + draw dei tile di bordo NON batchati → resta il batch dei tile di bordo (atlante bounded) dopo il layer-luce.

---

## 6. Doc / Reference da creare

- [~] **lore_reference.md** — scaffold creato con sezioni `[DA DEFINIRE]`; il contenuto narrativo è in attesa di decisioni utente (non inventare senza conferma).
- [ ] **game_engine_reference** — dettagli di tutti i sistemi/meccaniche, taglio "design" (non "da programmatore" come codebase_reference).
- [ ] **handcrafted_maps_reference.md** — catalogo location handcrafted (cities/settlements/wild) con location_type, signoria, capital flag.

---

## 7. Bug noti

- [ ] **LocaleManager.t_or()** — `TranslationServer.translate(key, _locale)` (linea ~47) passa `_locale` come argomento `context`, warning Godot. Fix: omettere il secondo argomento se non serve override locale.

---

## 8. Promemoria a Claude

- [ ] Ad ogni modifica oggetti/classi/sites/abilità: verificare che i validators siano coerenti (ClassValidator, AbilityValidator, item validator, CI `validate_ability_system.py`).
- [ ] **(Richiesto dall'utente, 2026-06-04)** Prossima sessione ricordare le **due cose** dell'overworld: **pop-in** (prima visita) + **ottimizzazione del base ~15ms**. (+ implementare il **layer di luce** per il FOV-glide, approccio già deciso.) Dettagli in §5 "Overworld rendering — perf/feel".

---

## 9. Già fatti — archive

- [x] ~~Sistema Abilità / Magic v5 completo (60 classi, 6 slot, throwable, ascensione T6, transform/summon, HOOK_REGISTRY)~~ ✅ M1–M10
- [x] ~~UI Branch Tree visuale (node-graph a riquadri, pannello K)~~ ✅ M10
- [x] ~~Ogni classe ha abilità attive + passive (dual schema)~~ ✅ redesign-17a..17e
- [x] ~~Al cambio classe si mantengono le passive/abilità sbloccate (collezione per-personaggio)~~ ✅ v5
- [x] ~~Crafting system (armi/armature, vendor-crafter)~~ ✅ redesign-13
- [x] ~~Adventurer's Guild — quest generiche procedurali (Camere di Condotta)~~ ✅ redesign-14
- [x] ~~Faction roster reduction a 13 attive + Guidalotti→corporazione_maghi~~ ✅ redesign-5
- [x] ~~Crime retarget su signoria locale~~ ✅ redesign-14
- [x] ~~Branching tree per le classi~~ ✅ redesign-16l
- [x] ~~Overworld v2 (WorldGenerator con Priority-Flood)~~ ✅ redesign-16a..16l
- [x] ~~Random encounter durante esplorazione local map~~ ✅ redesign-16h *(NB: non sull'overworld)*
- [x] ~~Exit dalle local map al bordo invece di trigger verde~~ ✅ redesign-16i
- [x] ~~CityBuilder pipeline manuale per cities/settlements/wild~~ ✅ redesign-16i
- [x] ~~CityBuilder refactor (dead code + UI)~~ ✅ redesign-16k
- [x] ~~Demolizione needs/mount/weather-meccanico/WorldSkeleton/chunk-streaming~~ ✅ redesign-1/3/4 *(vedi ⛔ sopra)*
- [x] ~~Schermata configurazione NPC nel CityBuilder~~ ✅
