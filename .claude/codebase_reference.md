# Shattered — Codebase Reference

Godot 4.4 · GDScript · roguelike ASCII turn-based · CELL = 16 px

---

## ⚠ POST-REDESIGN v2 (2026-05-28) — Feature Rimosse

**Branch corrente**: `project-redesign`. Vedi `redesign_system.md` per il contesto completo.

I seguenti sottosistemi e API sono **MARCATI PER RIMOZIONE**. Il codice esiste ancora nel repo ma **non va più esteso** e verrà demolito nella fase di "demolition" del redesign. Tutte le tabelle, sezioni e descrizioni che li menzionano sotto sono **legacy reference**.

| Sistema / Autoload | Status | Note |
|--------------------|--------|------|
| `NeedsManager` | **Feature rimossa (hard-cleaned Fase 4 ✅)** | File eliminato. Tutti i call site rimossi: Player (_action_done, rest, _on_needs_damage), CombatManager (_check_disease_on_hit, needs_modifiers atk/wil/int/accuracy), DamagePipeline (needs_modifiers, exhaustion), BaseMap (vision_penalty), Inventory (dispatch needs/disease_cure), TimeManager (tick call, get_season_temperature_offset, get_encounter_modifier), SaveManager (serialize+load), Main (_setup_quick_food_menu, _connect_needs_signals, handlers), DebugScreen (sezione needs + 350+ righe tools). Rimossi anche: DiseaseRegistry, QuickFoodMenu, data/diseases/, hud_show_needs in SettingsManager/HUDSettings/HUDOptionsPanel, autoload da project.godot. |
| `WeatherManager` | **Display-only (Fase 2 ✅ + 2b ✅)** | Mantenuto come display visivo: rolling giornaliero pesato per stagione + persistenza 70%. `Player._get_move_cost_overworld()` non usa più `WEATHER_MOVE_MULT`. **HUD indicator** in `WorldInfoPanel.refresh_weather()`: glyph (☀/☂/⚡/❄) + nome localizzato, color-coded; auto-refresh su `EventBus.weather_changed`. Costanti morte in `OverworldConstants` (`WEATHER_MOVE_MULT`, `WEATHER_TEMP_OFFSETS`, `WEATHER_FOW_PENALTY`, `WEATHER_STOPS_AUTOTRAVEL`) restano definite ma senza più referenze gameplay (verranno rimosse in Fase 4). Viewport effects (rain/snow/lightning particles) → Fase 8b dopo OverworldMap v2. |
| `WorldSkeleton`, `WorldSkeletonGenerator`, `WorldSkeletonViewer` | **Feature rimossa (Fase 3 ✅)** | File eliminati dal repo. DebugScreen ripulito (bottone "Show WorldSkeleton" + handler `_on_show_world_skeleton` rimossi). Sostituito in Fase 7 da `WorldGenerator` v2 (overworld 300×300). Costanti morte `SKELETON_CELL_TO_TILE`/`SKELETON_WIDTH_CELLS`/`SKELETON_HEIGHT_CELLS` in `OverworldConstants` rimosse in Fase 4. |
| `ChunkStreamingSystem`, `ChunkData`, `ChunkGenerator` | **Feature rimossa** | Mai stati creati in pratica. La nuova mappa 300×300 sta in RAM, no streaming. |
| `OverworldConstants.OVERWORLD_TILE_COST` (tile cost per ecoregion) | **Feature rimossa** | Tutti i tile uniformi. Resta solo `ECOREGION_CHARS/COLORS` per rendering. |
| `OverworldConstants.MOUNT_MULT` / `MOUNT_ALLOWED_ECOS` | **Feature rimossa** | Mount system eliminato. |
| `OverworldConstants.ECOREGION_TEMP_TARGETS` / `ECOREGION_APPROACH_RATE` | **Feature rimossa** | Temperatura corporea eliminata con NeedsManager. |
| `OverworldConstants.ENCOUNTER_CHANCES` | **Feature rimossa** | Niente encounter random sull'overworld. |
| `OverworldConstants.ECOREGION_FOW_MOD` | **Feature rimossa** | FOV raggio costante (no più mod per ecoregione/weather/classe). |
| `GameState.temperature` | **Feature rimossa** | |
| `GameState.active_diseases` | **Feature rimossa** | Sistema malattie legato a needs/disease cures, eliminato. |
| `GameState.needs_modifiers` | **Feature rimossa** | |
| `GameState.current_mount` / `parked_mounts` | **Feature rimossa** | |
| `DiseaseRegistry` | **Feature rimossa** | Tutte le 32 malattie in `data/diseases/` sono lore-only ora, niente runtime. |
| `EventBus.needs_changed` / `player_took_needs_damage` | **Feature rimossa** | |
| `EventBus.weather_changed` | **Feature rimossa parziale** | Solo se WeatherManager viene mantenuto come display. |
| `EventBus.chunk_loaded/unloaded` | **Feature rimossa** | |
| `EventBus.mount_acquired/parked/retrieved` | **Feature rimossa** | |
| `EventBus.gabella_paid` | **Feature rimossa** | Niente gabelle. |
| `EventBus.carovana_event` | **Feature rimossa** | Niente travel/carovane. |
| `Player._get_move_cost_overworld()` (formula `240 × terrain × mount`) | **Da semplificare** | Diventa "1 turno per tile, time advance = 5 min costante". |
| `TimeManager.get_encounter_modifier()` | **Feature rimossa** | |
| `TimeManager.get_season_temperature_offset()` | **Feature rimossa** | |
| `Inventory.use_item()` dispatch `"needs"` | **Feature rimossa** | |
| `CombatManager._check_disease_on_hit()` | **Feature rimossa** | |
| Faction system — propagazione gerarchica + matrice laterale completa | **Drasticamente ridotta (Fase 5 ✅)** | 13 fazioni attive: `cattedra_canone`, signoria_almerici/valtieri/malcorvi, corporazione_camere, **corporazione_maghi (NUOVA, ex guidalotti)**, 7 nemiche. Tutto il resto (27 fazioni) spostato in `data/factions/_archived/` come lore-only. `FactionRegistry._scan_directory` ignora `_archived/`. `relations.json` ridotto a matrice ~9×9. |
| `FactionActionsService.try_reduce_bounty_tsn()` | **Feature rimossa (Fase 5 ✅)** | TSN archiviata. L'unico modo di cancellare un crimine attivo è l'arresto. |
| `FactionEconomy` periodic tax | **Ridotto (Fase 5 ✅)** | PERIODIC_TAX ora solo `corporazione_camere` (25g) e `corporazione_maghi` (20g, placeholder). Sconto officine, deposit tax cartografi, compagnia_ponti check rimossi. `collect_deposit_tax` eliminata. |
| `FactionEffects` dispatch | **Ridotto (Fase 5 ✅)** | apply/remove_join_passive solo per corporazione_camere e corporazione_maghi (placeholder passive "Lente d'Inchiostro" / "Bazar Arcano" / "Affix Reveal" / "Rare Tomes"). `get_attack_mult` e `get_gold_multiplier` ritornano sempre 1.0 (cacciatori_rogna e corrieri_sigillo archiviati). |
| `CrimeSystem` rep target | **Retargeted (Fase 5 ✅)** | Rep penalty su `GameState.current_signoria_id` invece di `milizia_campane` (archiviata). Helper `_apply_rep_to_local_signoria(delta, reason)` con fallback su `cattedra_canone`. `_apply_post_crime_rep_penalty` itera factions_to_penalize partendo dalla signoria locale. |
| Safe house / black market (TSN) | **Feature rimossa (Fase 5 ✅)** | `WorldManager._on_map_changed` non controlla più safe_house refuge. `NPC.interact` ignora flag `black_market`. WorldState.discovered_safe_houses persiste come dead storage (no trigger). |

**Cosa RIMANE attivo invariato:**
- Class system (espansione 22→60 in corso, vedi `plan_class_system.md`)
- Item system (Diablo-like affissi) — `plan_item_system.md`
- Combat system as-is
- Dungeon system (multi-piano persistenti, procedural)
- Crime system (semplificato a solo murder, vedi `plan_crime_system.md`)
- TimeManager (solo flavor, no needs hook)
- NPC + Vendor system (vendor crafter aggiunto per nuovo Crafting System)
- Quest system

**Cosa è NUOVO:**
- Crafting system semplice (`plan_crafting_system.md`)
- Overworld v2 compatto 300×300 tile (`plan_overworld_system.md`)
- Local map promosso a centrale (`plan_local_map_system.md`)

**Fase 13 ✅ — Crafting system**:
- **`data/items/materials/*.json`** (6 file): `ingot_iron`, `ingot_steel`, `wood_oak`, `hide_deer`, `leather_strip`, `cloth_linen`. Schema standard ItemDB con `item_category: "material"`. Stackable, `loot_weight: 0` (no drop random, sono materiali raccolti specifici).
- **`data/crafting/recipes/*.json`** (7 file starter): `rec_rusty_sword`, `rec_ascia_ferro`, `rec_coltellino`, `rec_ascia_acciaio`, `rec_leather_armor`, `rec_leather_helm`, `rec_leather_boots`. Schema: `id`, `result_item_id` (item esistente), `result_quantity`, `category` (weapon/armor), `subcategory`, `materials[]`, `gold_cost`, `required_vendor_type` (blacksmith/armorer), `tier`.
- **`scripts/crafting/CraftingDB.gd`** autoload: scan ricorsivo di `res://data/crafting/recipes`, indicizza per id / vendor_type / category. API: `get_recipe(id)`, `get_recipes_for_vendor(vt)`, `get_all_recipes()`.
- **`scripts/crafting/CraftingService.gd`** autoload: `check(recipe_id) -> {ok, missing_materials, missing_gold}`, `craft(recipe_id) -> bool`. Consuma materiali via `Inventory.remove_item`, deduce gold via `GameState.modify_gold`, produce risultato via `Inventory.add_item`. Signal `recipe_crafted(recipe_id, item_id)`.
- **`scripts/ui/CraftingMenu.gd`**: CanvasLayer panel modale. `open(vendor_type)` filtra ricette per quel tipo. Ogni entry mostra: nome risultato + tier + gold + ✓/✗, lista materiali (`name × N (hai M)` color-coded), bottone Forgia (disabilitato se non craftabile). ESC chiude.
- **`scripts/entities/NPC.gd`**: nuovo campo `crafter_type: String` ("blacksmith" | "armorer" | ""). Su `interact()`, se `crafter_type` non vuoto → apre CraftingMenu invece del dialogo standard. Lazy-instantia il menu come child di `/root/Main`.
- **`scripts/world/LocationRegistry.gd`**: city template ha 2 NPC con `crafter_type` (Fabbro + Armaiolo). Settlement template ha 1 (Fabbro).
- **`scripts/ui/Main.gd._reset_game_state`**: aggiunti materiali starter (5×iron, 2×steel, 4×wood, ecc.) + 100g per testare crafting subito.
- **`project.godot`**: `CraftingDB` e `CraftingService` registrati come autoload dopo `WorldData`.

**Fase 14 ✅ — Adventurer's Guild (Camere di Condotta) + Crime retarget + Maghi**:
- **`data/quests/templates/*.json`** (5 file): `tpl_kill_bandits`, `tpl_kill_kobolds`, `tpl_kill_undead`, `tpl_kill_spiders`, `tpl_kill_boss`. Schema: `id`, `type`, `title`, `description` (con `{count}` placeholder), `target_enemy_id`, `count_min/max`, `rewards.xp_per_kill/gold_min/gold_max/faction_rep`.
- **`scripts/quests/QuestTemplateDB.gd`** autoload: scan `res://data/quests/templates/`, index per id. API: `get_template(id)`, `get_all()`.
- **`scripts/quests/QuestGenerator.gd`** autoload: `generate_board() -> Array` — Fisher-Yates shuffle dei template, genera BOARD_SIZE=5 quest concrete (id `bq_<idx>_<tpl_id>`, count randomizzato in range, xp=xp_per_kill×count, gold in range). Ogni quest ha `completion_mode: "auto"`, objectives `kill_enemy`.
- **`scripts/ui/QuestBoardMenu.gd`**: CanvasLayer modale (layer 10). `open()` → lazy genera board se vuota, poi `_rebuild()`. Mostra 5 commissioni: titolo, descrizione, ricompensa (xp · gold · rep), bottone "Accetta" (→ `QuestManager.start_quest`). Stato: ✓ Completata / ● In corso / Disponibile. Bottone "Aggiorna Bacheca" (cooldown 7 giorni, disabilitato se ci sono commissioni attive). ESC / click su overlay chiude.
- **`scripts/core/GameState.gd`**: aggiunti `board_quests: Array` e `board_last_refresh_day: int`.
- **`scripts/dialogue/QuestManager.gd`**: aggiunti `register_dynamic_quest(data)` (inietta quest runtime in `_quests`) e `reload_board_quests()` (ri-registra dal `GameState.board_quests` post-load).
- **`scripts/core/SaveManager.gd`**: serializzati/deserializzati `board_quests` e `board_last_refresh_day`; chiamata `QuestManager.reload_board_quests()` al termine di `_apply_save_data`.
- **`scripts/entities/NPC.gd`**: campo `quest_board: bool`; in `interact()` se `quest_board` → lazy-instantia `QuestBoardMenu` come child di Main e chiama `open()`.
- **`scripts/world/LocationRegistry.gd`**: city template ora include NPC `"Delegato delle Camere"` a (25, 15) con `quest_board: true` e `primary_faction_id: "corporazione_camere"`.
- **`scripts/core/EventBus.gd`**: aggiunto segnale `quest_board_refreshed`.
- **Crime retarget**: già completato in Fase 5 (`_apply_rep_to_local_signoria` + fallback `cattedra_canone`).
- **Corporazione Maghi passive**: già completata in Fase 5 (placeholder "Lente d'Inchiostro" / "Bazar Arcano" in `FactionEffects`).

**Fase 15 ✅ — Save/Load + balance + polish**:
- **`scripts/ui/Main.gd._reset_game_state`**: rimossi tutti i debug starter items (spada_dell_alba, pergamena_identificazione, 6 materiali crafting). Oro ridotto da 100g a 25g. Aggiunte pozioni piccole ×2 al posto del legendary test item. Aggiunti reset `GameState.board_quests = []` e `GameState.board_last_refresh_day = -1` nel blocco quests reset.
- Redesign v2 COMPLETO ✅.

**Fase 12 ✅ — Wild site procedurale (bandit/lair/ruins)**:
- `WorldGenerator._step_sites`: ogni wild_site riceve `local_map_template` deterministico in base a ecoregione + jitter:
  - `bandit_camp` per ecoregioni abitabili (plains/hills/forest/dry_hills/coast/riverland)
  - `creature_lair` per ecoregioni selvagge (mountain/highlands/wetlands/dense_forest/peak)
  - `surface_ruins` con probabilità ~15% ovunque (rovine sparse rare)
- Display name aggiornato per riconoscere il sub-type (`Accampamento Fuorilegge` / `Tana di Bestie` / `Rovine`).
- `LocationRegistry._gen_wild_template` ora è un dispatcher su `site.local_map_template` → uno dei 4 sub-generators:
  - **`_gen_bandit_camp`** (30×30): 3 tende come `add_blocked_rect` 3×3, 4-6 `bandit` + 1-2 `kobold`, 1 chest sussidiario. Spawn a (15, 25) sud.
  - **`_gen_creature_lair`** (30×30): 10 macigni 1-tile random, 3-5 nemici dal pool dell'ecoregione. Pool: mountain/peak/highlands → `bat/spider/giant_spider`; forest/dense → `spider/giant_spider/bat`; wetlands → `slime/zombie/rat`; dry_hills → `spider/skeleton/rat`.
  - **`_gen_surface_ruins`** (25×25): pattern di mura "rotte" probabilistiche, 3-4 chest (loot abbondante per compensare low combat), 1-2 undead (`skeleton/zombie`).
  - **`_gen_wild_generic`** (25×25): fallback originale per siti senza sub-type.
- Seed deterministico per wild site = `world_seed XOR hash(site_id)` → stesso layout ad ogni rigenerazione.
- Helper `_scatter_enemies(data, rng, count, enemy_id, x_min..y_max, placed)` randomizza posizioni evitando sovrapposizioni.
- Enemy params minimi: `{id, detection_range: 5}` → `Enemy.setup()` poi recupera dal `EnemyRegistry` (stesso pattern usato in `EnemyPlacer`).

**Fase 11 ✅ — Per-site dungeon (lazy) + stub bridge**:
- Ogni `dungeon_entrance` site ora ha **il proprio dungeon dedicato** identificato come `dungeon_<site_id>_floor_<n>`. Niente più dungeon hardcoded condiviso.
- `LocationRegistry._generate_site_dungeon(dungeon_prefix)`: lazy generation al primo accesso di un floor. Seed deterministico = `world_seed XOR hash(site_id)`. Genera tutti i floor in un colpo (roll_floor_count + pressure budgets + FloorGenerator per floor + link transition). Tutti registrati come `register_prebuilt` (serializzati al save).
- `LocationRegistry.get_or_generate(id)` detecta IDs `dungeon_<site_id>_floor_<n>` non registrati → invoca `_generate_site_dungeon(prefix)`.
- **Floor 1 stair UP** target = `loc_<site_id>` stub (la dungeon_entrance) alla tile (10, 10) = posizione della scala down dentro la stub. Il player esce dal dungeon nella stub e da lì può scendere di nuovo o uscire via transition cardinali.
- **Last floor stair DOWN** target = stub (`loc_<site_id>` (10, 10)) come safety exit (in futuro: boss room/dead end).
- `_gen_dungeon_entrance_template` ora setta target del down stair su `dungeon_<site_id>_floor_1` (era `dungeon_01_floor_1` condiviso).
- `WorldSaveManager.generate_new_world`: rimossa la pre-generazione di `dungeon_01` (60+ righe). Sostituita da default `GameBalance.roll_enemy_balance` per persistenza danger_rating/budget_curve. Rimosse `_generate_dungeon_floors` e `_link_floor_transitions` (logica spostata in LocationRegistry).
- `WorldManager._rewrite_dungeon_exit_if_from_stub` (hotfix Fase 10) rimossa — non più necessaria perché ogni dungeon ha già target corretto al generation time.

**[dungeon-redesign Macro-A ✅] Generazione dungeon v2 (pipeline a fasi, SPD-style)** — piano: `.claude/plan_dungeon_redesign.md` (macro-fasi A→F):
- `FloorGenerator.generate(rng, floor_num, total_floors, player_level, enemy_balance)` riscritto come **pipeline a fasi**, **stessa firma/return** `{data, entrance_pos, exit_pos}`: INITIALIZE (stub: sizing params) → BUILD (`BspBuilder`) → PAINT (`BasePainter`) → shim `Array[Rect2i]` + indici dai ruoli → `ContentPlacer` → `EnemyPlacer` (INVARIATI). **Pipeline puramente seeded**, ordine rng preservato → output **byte-identico alla v1** per lo stesso seed (zero cambi gameplay; persistenza/determinismo nel mondo intatti).
- `scripts/world/dungeon/rooms/DungeonRoom.gd` (`class_name DungeonRoom`): `id`/`rect`/`type` (enum `Type`)/`role`/`size_cat`/`neighbour_ids`/`archetype_hint`/`content_tags`/`paint_style` + `center()`. Espone `rect` → shim col vecchio `Array[Rect2i]`; in Macro-A `id` = indice.
- `scripts/world/dungeon/rooms/DungeonConnection.gd` (`class_name DungeonConnection`): `from_room_id`/`to_room_id`/`door_pos`/`corridor_cells`/`door_type` (enum `DoorType` NONE/NORMAL/LOCKED/SECRET). In Macro-A solo from/to popolati.
- `scripts/world/dungeon/builders/BspBuilder.gd` (`class_name BspBuilder`): `build(rng, bounds:Vector2i, params) -> {rooms, connections, role_to_room_id}`. Incapsula `RoomPlacer.place_rooms` + `CorridorBuilder.compute_edges`; assegna ruoli entrance(0)/boss(farthest)/exit(2nd). Resta come **fallback** dei builder SPD-style futuri.
- `scripts/world/dungeon/painters/BasePainter.gd` (`class_name BasePainter`): `paint(rooms, connections, width, height) -> wall_set:Dictionary`. Scava interni stanze + corridoi (via `CorridorBuilder.carve_edges`). Niente tile-grid/decori ancora (Macro-C).
- `CorridorBuilder` **splittato**: `compute_edges(rng, rooms, loop_frac) -> Array` (MST Prim + loop extra, **usa rng**) + `carve_edges(wall_set, rooms, edges)` (scavo a L, **deterministico**); `build()` resta come wrapper.
- `MapData.metadata["dungeon_gen"]` = `{builder, rooms:[{id,role,type,rect,neighbours}], role_to_room_id, connections:[{from,to,door_type}]}` (solo tipi semplici, save-safe) — consumato da viewer/validator.
- `scripts/world/dungeon/DungeonValidator.gd` (`class_name DungeonValidator`): `validate(data) -> Array[String]` (OOB · overlap stanze · grafo connesso BFS · entrance→exit · boss raggiungibile · entity su floor · no entity su scala) + `metrics(data) -> Dictionary` (area camminabile, muri/floor, path E→X, stanze/nemici/chest).
- `scripts/debug/DungeonViewer.gd` (CanvasLayer, come `WorldViewer`): seed + Generate + selettore floor ◀▶ + render a celle + "Valida 50 seed". Replica il setup pressure-budget di `LocationRegistry` (`meta_rng = seed ^ 0x9E3779B9`; `frng = seed + i*FLOOR_SEED_STRIDE`) → la preview è identica al dungeon in-game per quel seed. Lanciato dal `DebugScreen` tile **DUNGEON** ("Show Dungeon").
- `tools/dungeon_gen_test.tscn` + `tools/DungeonGenTest.gd`: harness di validazione **headless** (eseguito come scena, così gli autoload sono caricati — un `-s` MainLoop NON li carica). `Godot --headless --path . res://tools/dungeon_gen_test.tscn` → genera 50 seed, valida ogni floor, stampa PASS/FAIL. Risultato Macro-A: **129 floor, 0 violazioni**.
- **Fix** (esposto dal `DungeonValidator`): `ContentPlacer` piazzava il falò sul centro della entrance room (= scala su) quando il floor aveva solo entrance/boss/exit (nessuna stanza eleggibile). Ora usa `_free_tile_in_room()` che evita scale/entità. Era un bug **pre-esistente** alla v1, non introdotto dal redesign.

**[dungeon-redesign Macro-B ✅] Topologia & stanze**:
- `scripts/world/dungeon/builders/LoopBuilder.gd` (`class_name LoopBuilder`, stessa interfaccia di `BspBuilder`): layout a **griglia di macro-celle** (stanze in celle disgiunte → niente overlap by-construction). Celle di bordo = **anello/loop** (ciclo), celle interne = **branch**; entrance/exit ai capi opposti dell'anello, boss su una foglia. `FloorGenerator._build` usa LoopBuilder di default, **fallback `BspBuilder`** se l'output non è valido (`_build_ok`).
- `scripts/world/dungeon/RoomInitializer.gd` (`class_name RoomInitializer`): `tag_specials(rng, rooms, role_map, floor_num)` taggа stanze non-critiche come `treasure`/`guard` (economia di spawn: rarità/max-per-floor/leaf-only). Chiamato da `FloorGenerator` dopo il build (uniforme per Loop/Bsp). Tipi in `_special_defs()` (GDScript; JSON futuro).
- `scripts/world/dungeon/DoorPlacer.gd` (`class_name DoorPlacer`): **unico proprietario delle porte**. `place(data, rooms, connections)` → 1 porta per connessione alla "bocca" del corridoio (prima cella fuori da entrambe le stanze), evita celle occupate (scale/chest/falò/nemici). Eseguito dopo Content/Enemy. (LOCKED/SECRET in D/E.)
- `BasePainter` ora scava **per-connessione** e registra `DungeonConnection.corridor_cells` (via `CorridorBuilder.carve_one`) → input del DoorPlacer.
- `EnemyPlacer.place(..., rooms_meta := [])`: se la stanza ha `archetype_hint` (es. guard→`bastion`) lo **forza** se affordable (`_select_encounter_roles_hinted`), altrimenti random. Additivo/retro-compatibile.
- `ContentPlacer.place(..., player_level, rooms_meta := [])`: **niente più porte** (→ DoorPlacer); `guaranteed_chest` nelle TreasureRoom; `wall_set` rimosso dalla firma.
- `metadata["dungeon_gen"].builder` = `"loop"|"bsp"`. **Rimosso** `scripts/world/generators/DungeonGenerator.gd` (stub 24×24, dead code) + ramo `"dungeon"` in `LocationRegistry._generate`.
- Verifica headless (`tools/dungeon_gen_test.tscn`): 129 floor / 50 seed → **0 violazioni**; loop confermato (edges≥rooms), treasure/guard/chest/porte ok.

**[dungeon-redesign Macro-C ✅] Estetica & temi**:
- `MapData.tile_layers: Array[PackedByteArray]` (opzionale, z-index): layer 0 = base, >0 = overlay (0=trasparente). Valore = `cat*16+var` (vocab City Builder, **cat≤15** per stare nel byte). serialize/from_dict **RLE** (`_rle_encode`/`_rle_decode`, round-trip verificato). Assente → mappe esistenti invariate.
- `scripts/world/dungeon/TileVocabulary.gd` (`class_name TileVocabulary`): `render(value) -> [glyph, color]` per categoria/variante (la grafica futura userà lo stesso `value` di città+dungeon). `BLOCKED_CATS=[1,2,3,4,7]` (informativo).
- `BaseMap.get_top_tile(x,y) -> int` (tile più in alto o -1). `MapRenderer._tile_render()`: rende per categoria+variante se `tile_layers` presente, **fallback al tema binario** altrimenti (gated → overworld/città invariati). Collisione resta da `_blocked_tiles` (walls).
- `scripts/world/dungeon/painters/ThemePainter.gd` (`class_name ThemePainter`): `paint(rng, data, theme_id)` → base (muri pietra/legno + floor varianti) + overlay decor (muschio/macerie/ossa/pozza/…) per tema. Categorie bloccanti SOLO sui muri (coerente con collisione). Chiamato da `FloorGenerator` dopo che `walls` è finalizzato.
- `scripts/world/dungeon/DungeonTheme.gd` (`class_name DungeonTheme`): `resolve(rng, ecoregione, danger)` per-dungeon → cave/crypt/ruin/tower; `builder_for` (tower/crypt→`line`, resto→`loop`); `family_bias` (crypt→non_morti, cave→bestie…). Risolto in `LocationRegistry._generate_site_dungeon` (+ `_site_ecoregion(site_id)`), passato in `enemy_balance["theme"/"ecoregion"/"enemy_family_bias"]`.
- `scripts/world/dungeon/builders/LineBuilder.gd` (`class_name LineBuilder`): layout lineare a serpentina (boustrophedon) per tower/crypt; riusa gli helper di `LoopBuilder`. `FloorGenerator._build(rng, bounds, params, pref)` sceglie line/loop/bsp con fallback.
- `EnemyPlacer`: bias pool per `enemy_family_bias` (additivo, fallback se vuoto). `metadata["dungeon_gen"].theme` = tema.
- **Retune `BalanceDungeon`**: dungeon **più grandi** (tiny 46×34 … huge 150×116, pesi su small/medium a basso livello) e **più piani** (MIN 3 / MAX 8). `DungeonViewer._render` colora le celle dal `TileVocabulary`.
- Verifica headless: 193 floor / 50 seed → **0 violazioni**; round-trip serialize/load **PASS**.
- **C-refine (feedback)**: densità mostri **~2.5-3×** (`BalancePressure.PRESSURE_BASE/PER_FLOOR_BY_DANGER` +2.5×, `BalanceEnemy.MAX_PER_ROOM_VALUES=[3,4,6,8]`, `EnemyPlacer` scala il budget per n. stanze ×1–2.5, curva "rising" meno affamata). Tile **non più tutto grigio**: `TileVocabulary` ha varianti floor/wall con colori distinti + acqua(13)/rampicanti-muschio(10)/ossa(12)/macerie(11); `ThemePainter` palette per tema + **voragini (chasm, cat 7)** bloccanti interne a stanze grandi (aggiunte a `data.walls`, evitano entità/bordi → no disconnessione, validate). Vincolo `cat≤15`.
- **C-refine 2 (feedback)**: acqua/vegetazione/voragine ora **organiche** (prima erano rumore per-tile = pozzanghere sparse). `ThemePainter._patch()` è il **port fedele di `Patch.generate` di Shattered Pixel Dungeon** (noise seeding + N passi cellular-automata `2*count≥neighbours` + `forceFillRate`) → blob connessi. `_apply_blob` sceglie la **variante per vicini-8** (acqua profonda/bassa, vegetazione fitta/rada, come HIGH_GRASS). `_carve_chasm` rifatto: blob irregolare confinato a regione **inset 2** (cornice percorribile garantita) + **rim** (variante 1); fino a 2 pit su floor grandi. `TileVocabulary` cat 13/10 hanno varianti gradiente, cat 7 ha vuoto+rim. Detriti (11/12/15) restano scatter leggero. Harness: blob acqua 6-15 per 100-300 celle (organico), 0 violazioni/193 floor.
- **C-refine 3 (feedback)**: acqua/chasm erano "mai visti" in-game (causa: `tower` water/chasm=0, fill bassi + FOV, chasm solo su stanze ≥7×7). **Non** era un bug di rendering (overlay→`MapRenderer._tile_render`; chasm→ramo `is_blocked_tile`). Fix: **tutti i temi** hanno acqua (tower 0.10) + prob. chasm (tower 0.30); fill alzati (cave 0.28/0.22, ruin 0.20/0.30, crypt 0.14/0.16) + smoothing 5; chasm su candidati **≥6×6 (fallback ≥5×5), 1-3 pit/floor**. NUOVO **`_add_interior_walls`**: muri interni "non portanti" = divisore lineare con UN varco (salta `protected`=porte/scale/entità+vicini; **BFS `_interior_connected`** garantisce 1 sola componente prima di committare). Harness: **water su 100% dei floor di ogni tema**, chasm 26-85%, iwall ~90%, **0 violazioni/193 floor**. `DungeonGenTest` ha tabella per-tema + `_interior_wall_estimate`/`_blob_count`.
- **Macro-D ✅ (contenuto gen-time, nessuno stato runtime nuovo)**:
  - **D.1 special su branch**: `RoomInitializer` aggiunge **shrine** (content_tag `altar`) a treasure/guard; `_critical_path` (BFS entrance→exit+boss su `neighbour_ids`) filtra a cascata (off-path+leaf→off-path→any) così le special stanno sui rami (rilassa per i layout lineari).
  - **D.2 level feelings**: `DungeonFeeling` (none/large/lush/flooded/dark) rollato seeded in `FloorGenerator`, **niente trappole**. Modula sizing (+15% large), acqua/vegetazione/voragine (passati a `ThemePainter.paint(...,feeling)`), +1 chest (a `ContentPlacer.place(...,feeling)`). Salvato in `metadata.dungeon_gen.feeling`; **annunciato** in `WorldManager.change_map` (notifica all'ingresso del piano dungeon).
  - **D.3 props testuali read-only**: entità `altar`/`inscription`/`tomb` = `LoreProp` (Entity bloccante, `interact()`→`Notification` col testo); wire in `BaseMap._spawn_entity`. `FlavorText` carica `data/dungeon/flavor_text/{altars,inscriptions,tombs}.json` (editabili) e sceglie **seeded senza ripetizioni** (dedup per-dungeon via `enemy_balance["flavor_used"]`). `PropPlacer` (chiamato da `FloorGenerator` dopo Door): altari nelle shrine, iscrizioni/tombe per tema; testo **bakato** nei params (persistente). **Priorità interazione**: in `Player._try_interact` le interazioni funzionali (porte/casse) vincono; i `LoreProp` sono **fallback** → un prop sul lato opposto non blocca una porta adiacente.
  - **D.4 quest dungeon**: `TemplateBuilder` (builders/) legge `data/dungeon/templates/<id>.json` (rect+role+connections) → stessa struttura builder → **stessa pipeline**. Opt-in `enemy_balance["template"]`; `FloorGenerator` prende size dal template, salta size-mult del feeling. Esempio `example_crossroads.json`. *Capability pronta, nessun quest la usa ancora.*
  - Harness `DungeonGenTest`: aggiunti `feel=`/`shrine=`/`props=` + `_template_check` (template → pipeline → validator = 0 issues). **Nuovi `class_name` → serve `--editor --quit` per rigenerare la class-cache prima delle run headless.**
- **Macro-E ✅ (stato interattivo & persistenza — "il demonio nei dettagli")**:
  - **E.1 persistenza (fondazione)**: `LocationState.entity_states` (uid→{key:value}, JSON-safe) accanto a `dead_entity_uids`/`open_entity_uids` esistenti. `BaseMap.mark_entity_state(uid,key,value)`: `destroyed`→`dead_entity_uids` (skip-on-load), altro→`entity_states`; scrive SUBITO nel registry. Load: `_add_entity` (choke point) chiama `node.apply_state(dict)`. `save_location_state`: carry-forward + refresh dai nodi vivi via `node.get_persistent_state()`. Test `_persistence_check` (round-trip via JSON) PASS.
  - **E.2 props rompibili**: `Breakable` (barile/cassa, bloccante) → **bump-to-break** in `Player._try_move` → `is_dead`+`mark_entity_state(uid,"destroyed",true)` (non respawna). `PropPlacer` 2-5/floor.
  - **E.3 segrete**: `RoomInitializer` tipo "secret" (foglia, **strict_offpath** → mai critical path, niente rilassamento). `FloorGenerator._mark_special_connections` → SECRET; `DoorPlacer` → `secret_door`. `SecretDoor` finto-muro→passaggio, **scoperta passiva** `BaseMap._reveal_secret_doors_near` (raggio 1), `discovered` persistito (apply_state/get_persistent_state). Solo ricompense, mai chiavi.
  - **E.4 vault+chiave cross-floor**: deciso in `LocationRegistry._generate_site_dungeon` (1/dungeon, vault floor j≥2, key floor i<j). `FloorGenerator._force_vault_room` (foglia off-path → vault, fallback converte foglia reward) + porta **LOCKED** (`DoorPlacer` key_id `chiave_vault`). `_place_vault_key` → entità `VaultKey` su floor i (stanza non critica/non segreta) → `Inventory.add_item`. `Door` locked: `Inventory.has_item`/`remove_item`→`open()`→`mark_door_open`. Anti-softlock by-construction (vault off-path, chiave prima e openly reachable). Test `_vault_check` PASS.
  - Entità nuove: `Breakable`/`SecretDoor`/`VaultKey` (kind `barrel`/`crate`/`secret_door`/`vault_key` in `BaseMap._spawn_entity`). Harness: `secret`/`brk`/`sdoor` + `_persistence_check`/`_vault_check`. **0 violazioni/193 floor** (batch include vault+segrete+breakable).
- **Macro-F ✅ (validazione & rifinitura — REDESIGN COMPLETO 🎉)**:
  - **F.1 `DungeonValidator` completo**: oltre agli invarianti base → **special raggiungibili**; **ANTI-SOFTLOCK** (porte LOCKED/SECRET trattate come muri: entrance→exit **e** →boss devono restare raggiungibili = critical path key-free); **nessuna `vault_key` in stanza segreta**. Nuova `validate_dungeon(floors)` **cross-floor** (porta LOCKED ⇒ chiave su floor precedente). 0 violazioni/193 floor con TUTTO attivo.
  - **F.2**: `DungeonViewer` genera anche i vault + colori distinti per le entità D/E (lore/breakable/secret/vault-key/vault-door). **`FigureEightBuilder`** (builders/): due anelli impilati (righe disgiunte, riusa `LoopBuilder._room_in_cell`/`_connect`/`_pick_boss`) + bridge centrale (porta normale, anti-softlock-safe); wired in `FloorGenerator._build` (~35% sui temi loop). Verificato: figure8=49/193 floor, `rooms=12 edges=13` (2 cicli), 0 violazioni.
  - **F.3 metriche** (`DungeonGenTest._metrics_report`): min/avg/max su 85 floor (stanze 9-24, dead-end 1-5, branch 0-5, special 0-4, porte 8-24, E→X 55-489, nemici 0-82). `enemies` min=0 occasionale = balance (rimandato).
  - **Vincolo di processo**: i nuovi `class_name` richiedono `--editor --quit` (rigenera `global_script_class_cache.cfg`) prima delle run headless pure.

**Fase 10 ✅ — Local map templates (city/settlement/dungeon_entrance/wild)**:
- `LocationRegistry._generate_local_map_stub(map_id, site_id)` riscritta come dispatcher per `site.site_type`:
  - **city** → `_gen_city_template`: 50×50, 4 case interne (`add_blocked_rect`), save_point al centro (etichetta "Piazza"), 6 NPC sparsi + 2 vendor (Fabbro + Mercante), `signoria` + `city_id` metadata, 4 uscite.
  - **settlement** → `_gen_settlement_template`: 30×30, 2 case interne, save_point ("Fontana"), 3 NPC + 1 vendor, 4 uscite.
  - **dungeon_entrance** → `_gen_dungeon_entrance_template`: 20×20, stair-down centrale → `dungeon_01_floor_1` (riusa dungeon procedurale esistente), 4 uscite verso overworld. No NPC.
  - **wild** → `_gen_wild_template`: 25×25, alcuni alberi/ostacoli random, 4 uscite. No save, no NPC (zona selvatica).
- Helper condivisi: `_site_overworld_target`, `_site_display_name`, `_add_4_exits(data, site)` posiziona 4 transition cardinal sui bordi mediani.
- Tutti i template mantengono `type = "local_map_stub"` per scene routing (riusa VillageMap.tscn).
- NPC con `dialogue_id = "village_npc_01"` (esistente in `data/dialogue/`) + `primary_faction_id` = signoria del sito. Discorso e behaviour ancora placeholder.
- Vendor sono NPC con dialogue placeholder (Fase 13 collegherà CraftingMenu / VendorMenu reali).
- `dungeon_01_floor_1` esiste già (generato in `WorldSaveManager.generate_new_world` come dungeon procedurale). Tutti i `dungeon_entrance` stubs ci portano per ora — in futuro avranno dungeon dedicati per ognuno.

**Fase 9 ✅ — Site → local map transition system (stub)**:
- `Site.gd` — aggiunto `get_local_map_id() -> String` ritorna `"loc_" + id`. Prefisso `loc_` per distinguere dai map_id legacy.
- `LocationRegistry.get_or_generate(id)` — riconosce `loc_*` non registrato → auto-genera stub on-demand via `_generate_local_map_stub(map_id, site_id)` e auto-registra (così save/load lo trova). Tipo registrato: `"local_map_stub"`.
- `_generate_local_map_stub(map_id, site_id)` — stub 20×20 con border walls, `player_start = (10, 17)`, una transition a (10, 18) target `("overworld", "overworld", site.position)`. Metadata `{name: site.display_name, site_id, stub: true}`.
- `WorldManager.TYPE_SCENES` — aggiunto `"local_map_stub" → "res://scenes/world/VillageMap.tscn"` (riusa BaseMap-only scene).
- `Player._try_interact` su overworld + site tile → `WorldManager.change_map(site.get_local_map_id(), Vector2i(10, 17))`. Sostituisce la notifica stub precedente.
- **Flusso**: overworld → E su sito → carica stub local map 20×20 → player a (10, 17) → walk south su (10, 18) = transition → return overworld al tile del site.
- **Persistence**: LocationRegistry._cache + _states salvano stato per ogni `loc_<id>`. Re-entry stessa local map preserva (anche se lo stub corrente è vuoto). Save/load: `_definitions` con type `"local_map_stub"` deserializzato → rigenera stub on demand al primo accesso post-load.
- **Theme rendering**: stub usa fallback "dungeon" in MapRenderer._get_theme (grigio scuro). Va bene per placeholder. Sostituito quando templates handcrafted arrivano in Fase 10+.
- **Niente NPC/nemici/loot/save-point** nello stub. Just infrastructure per la transizione.

**Fase 8 ✅ — OverworldMap v2 + rendering + FOW + FOV + fast-travel**:
- `scripts/world/OverworldMap.gd` — riscritto da empty stub. Override `populate(_data, _state)` legge `WorldData`, ignora MapData entity_defs/walls. `is_blocked_tile(pos)` query `WorldData.is_walkable`. `is_tile_seen(pos)` query `WorldData.is_tile_revealed`. `is_tile_visible(pos)` check radius `FOV_RADIUS_OW = 12` da player. Override `_compute_fov` (no-op), `_on_day_slot_changed` (no light sources), `_get_player_fov_radius`. `_find_initial_spawn` → cattedra > prima city > centro mappa.
- `_on_player_moved(pos)` su overworld: `WorldData.reveal_around(x, y, 12)` (FOW bit), aggiorna `current_ecoregion` + `current_signoria_id` (lookup via `city_<pid>` site), emette `EventBus.ecoregion_changed` / `signoria_changed` / `location_revealed` su discovery sito.
- `MapRenderer._draw_overworld(map)` — branch dedicato in `_draw()`. Calcola viewport visible rect dal `get_canvas_transform()`, itera solo tile visibili (max ~few hundreds). Per tile: char + color da `ECOREGION_CHARS/COLORS`. Road overlay `=` ocra, river overlay `~` blu chiaro. Sea solid `Color(0.15, 0.35, 0.70)`. FOW skip non-revealed. Dim ×0.55 su tile seen ma fuori FOV corrente. Site overlay: `★` city giallo / `□` settlement bianco / `▼` dungeon rosso / `?` wild viola (solo `discovered`).
- `MinimapPanel.refresh_image()` — branch su `GameState.current_map_id == "overworld"` → `_refresh_image_overworld()` legge `WorldData.world_revealed_tiles` + `ECOREGION_COLORS` (dimmed ×0.55) + site markers gialli per scoperti. Legacy `_refresh_image_legacy()` per altre mappe.
- `scripts/ui/FastTravelMenu.gd` — CanvasLayer panel modale. Lista sites scoperti ordinati per distanza dal player. Click → teleport `GameState.player_position = site.position`, `WorldData.reveal_around(12)`, `TimeManager.advance(360)` (+6h cosmetiche), emit `player_moved`. Color-coded buttons per type.
- `Main.gd`: tasto `T` su overworld → `_open_fast_travel_menu()`. ESC/T richiude.
- Constanti: `OverworldMap.FOV_RADIUS_OW = 12`, `MapRenderer._OW_FOV_RADIUS = 12` (replica per evitare cross-class reference).

**Fase 7 ✅ — WorldGenerator pipeline completa**:
- `scripts/world/generators/WorldGenerator.gd` — `class_name WorldGenerator extends RefCounted`. Entry point statico `generate(seed)`. Pipeline 8-step deterministica:
  1. **Shape mask** — noise + bias direzionale (terra a nord, mare a sud) + smoothing 3×3 majority × 2 pass. Mark coast cells (FLAG_COAST).
  2. **Elevation** — gradient nord + noise lo/hi + ridge bonus al 20% dall'alto. Sea = 0.0, coast forzata a ≤0.12.
  3. **Rivers** — 3-5 source ad alta quota nella fascia ridge, trace steepest descent 8-conn fino a sea (max 600 step). Mark FLAG_RIVER.
  4. **Ecoregions** — BFS dist_sea + BFS dist_river → moisture 0..1 → lookup elev×moisture×flags. Pass densefoest: forest cells con ≥6 vicini forest → DENSE_FOREST.
  5. **Power centers** — 4 entry (cattedra_canone + signoria_almerici/valtieri/malcorvi). Score per ecoregione + river bonus + interno bonus + edge penalty. Greedy best-first + Poisson disk 35 tile, fallback 70%. Cattedra = quella più vicina al centroide della mainland.
  6. **Voronoi** — Dijkstra cost-weighted multi-source 4-conn. Costo per ecoregione (plains=1.0, riverland=1.0, hills=2.0, forest=2.5, highlands=4.0, mountain=8.0, dense_forest=4.0, wetlands=5.0, sea/peak=impassable). Scrive `power_id`.
  7. **Sites** — cities sui power centers (1 per signoria + cattedra) → ~20 settlement (Poisson 12 tile, skip mountain/wetlands) → ~10 dungeon_entrance (in forest/mountain/highlands/dry_hills) → ~25 wild_site (sparsi, distanza minima 8). Faction derivata da `power_id`.
  8. **Roads** — MST Kruskal tra cities (Euclidean weights) + A* cost-weighted 4-conn per ogni edge. Convergence bonus ×0.3 sulle cells già road. Mark FLAG_ROAD.
- Costanti pubbliche: `SEED_*` (XOR seed per fase), `N_POWER_CENTERS=4`, `N_SETTLEMENTS=20`, `N_DUNGEON_ENTRANCES=10`, `N_WILD_SITES=25`, `MIN_SITE_DIST=12`, `MIN_CITY_DIST=35`, `RIDGE_NORTH_Y_FRAC=0.20`.
- Performance target: <2s su 90k cells. Heap A*/Dijkstra è Array di Dictionary con linear-scan pop (sufficiente alla scala 300×300).
- `WorldSaveManager.generate_new_world` → `WorldGenerator.generate(seed)`. Stesso seed = stesso mondo (test 3 seed diversi).

**Debug viewer** — `scripts/debug/WorldViewer.gd`:
- CanvasLayer overlay. 4 modalità ciclate dal bottone "Mode": **Topo** (elevation gradient con palette deep-sea→snow-peak) / **Eco** (colori `ECOREGION_COLORS`) / **Politics** (color per `power_id`, cattedra in bianco-oro) / **Sites** (base topo desaturata + dot per ogni sito).
- Site overlay: city giallo oro 3×3+bordo nero, settlement bianco 3×3, dungeon rosso 3×3, wild viola 3×3.
- River overlay sempre attivo. Road overlay ocra in tutti i modi tranne sites.
- Input: seed editabile, bottone Generate, ESC chiude.
- DebugScreen: bottone "Show World" nella riga overworld → apre WorldViewer.

**Fase 6 ✅ — WorldData autoload (300×300)**:
- `scripts/world/WorldData.gd` — autoload registrato in `project.godot` dopo `WorldState`. Storage piatto: `ecoregion: PackedByteArray`, `elevation: PackedFloat32Array`, `flags: PackedByteArray`, `power_id: PackedByteArray` (tutti 90.000 entries), `sites: Array[Site]`, `world_revealed_tiles: PackedByteArray` (FOW bitmask 11.250 byte).
- API: `initialize(seed)`, `reset()`, `get_tile(x, y) -> Dictionary`, `is_walkable(x, y)`, `add_site/get_site_by_id/get_site_at`, `is_tile_revealed/set_tile_revealed/reveal_around(cx, cy, r)`, `save_to_file/load_from_file`.
- Flag bits: `FLAG_RIVER=1`, `FLAG_COAST=2`, `FLAG_ROAD=4`, `FLAG_LAKE=8`.
- `scripts/world/Site.gd` — `class_name Site extends Resource`. Campi: id, position (Vector2i), site_type, local_map_template, faction_id, display_name, discovered, local_map_state. Tipi: TYPE_CITY/TYPE_SETTLEMENT/TYPE_DUNGEON_ENTRANCE/TYPE_WILD. Helper `to_dict()` + static `from_dict()` per JSON-safe Vector2i.
- `OverworldConstants`: aggiunti `WORLD_SIZE_TILES = 300`, `WORLD_TOTAL_TILES = 90_000`, `FOW_BYTES = 11_250`.
- Save: file binario separato `user://saves/<world>/world_data.bin` (magic "WDAT" + version u32 + seed i64 + 4 array piatti + FOW + sites JSON con length prefix).
- `WorldSaveManager.generate_new_world` chiama `WorldData.initialize(seed)`. `save_world` salva il bin se `is_initialized`. `load_world` carica il bin se esiste, altrimenti `WorldData.reset()`.
- **Nessuna generation ancora** (Fase 7): dopo `generate_new_world` gli array sono pieni di zeri (sea/0/0/0) e `sites = []`.

---

## Autoload / Singleton

| Nome | File | Ruolo |
|------|------|-------|
| `LocaleManager` | `scripts/core/LocaleManager.gd` | i18n runtime: carica CSV da `locales/`; `t(key, params?)`, `t_or(key, fallback, params?)` |
| `GameState` | `scripts/core/GameState.gd` | Stato globale del run (livello, stats, mappa corrente, inventario, `character_faction_rep`, `character_faction_membership`, `faction_passive_flags`, `known_faction_members`). Campo tempo: `total_minutes: int = 480`; proprietà derivata `world_time` (`total_minutes % 1440`). |
| `WorldState` | `scripts/core/WorldState.gd` | Stato world-persistent fazioni (post station, safe houses, dungeon maps, servizi, village changes, `dungeon_archive`). Serializzato in `world.json` via `WorldSaveManager`. API completa: vedi sezione WorldState sotto. |
| `FactionActionsService` | `scripts/core/FactionActionsService.gd` | Azioni fazione world-persistent: `try_deposit_map()`, `try_build_post_station()`, `try_open_ambulatorio()`, `try_reduce_bounty_tsn()` (chiama `CrimeSystem.clear_crime(current_city_id)`). Trigger: tasti F5/F6/F7 + NPC `faction_action_id`. |
| `CrimeSystem` | `scripts/core/CrimeSystem.gd` | Autoload. Gestisce crimini nelle città. `register_crime(city_id)`, `arrest_player(city_id)`, `clear_crime(city_id)`, `is_crime_active(city_id)`, `has_witnesses(origin)`, `track_attacked_npc(npc)`, `get_criminal_record()`, `spawn_guards_debug(count)`, `apply_post_crime_rep_on_flee()`, `initialize_for_new_game()`. Costanti: `CRIME_FINE_PCT=0.25`, `CRIME_GUARD_COUNT=6`, `CRIME_GUARD_WAVE_TURNS=8`, `CRIME_GUARD_WAVE_SIZE=3`, `NPC_VIEW_RANGE=30`, `CRIME_NPC_REP_PENALTY=-50`, `CRIME_GUARD_MIN_HP=1`. |
| `FactionRegistry` | `scripts/core/FactionRegistry.gd` | Scan ricorsivo `data/factions/`; `get_faction(id)`, `get_all_factions()`, `get_factions_by_type/tier/tree()`, `get_relation(from,to)`, `are_enemies(a,b)`, `get_faction_children(parent)`, `get_siblings(id)` |
| `FactionReputation` | `scripts/core/FactionReputation.gd` | `get_rep(id)`, `set_rep(id,v)` (emette `faction_rep_changed`, `faction_state_changed`, `faction_supporter_gained/lost` + Notification al cambio soglia), `add_rep(id,delta,reason,propagate)` — gerarchica 10% (parent+figli diretti), laterale 30%×sign via matrice relazioni (soglia \|rel\|≥20), no cascade, delta<1 ignorato, log se `DEBUG_PROPAGATION`; `get_state_id(id)` → 6 stati |
| `FactionMembership` | `scripts/core/FactionMembership.gd` | `join_faction(id)` (chiama `FactionEffects.apply_join_passive()`), `leave_faction(id)` (-20 rep, chiama `remove_join_passive()`), `get_rank(id)`, `advance_rank(id)` (richiama passive), `is_member(id)`, `is_supporter(id)` (derivato), `wears_recognition_sign(id)` (controlla `recognition_item_id`/slot equipaggiato), `reapply_all_passives()` (chiamata al load) |
| `FactionDisplay` | `scripts/core/FactionDisplay.gd` | Helper i18n per fazioni: `get_display_name/desc/state/rank/passive_name/passive_desc/crime()` via `LocaleManager.t_or()` |
| `FactionEffects` | `scripts/core/FactionEffects.gd` | `apply_join_passive(id)` / `remove_join_passive(id)` — dispatch per 7 fazioni; `get_xp_multiplier(context)` — bonus XP Corporazione; `get_gold_multiplier(context)` — +25% oro Corrieri; `get_attack_mult(defender)` — moltiplicatore ATK Cacciatori; `has_active_passive(id)` — legge `faction_passive_flags` |
| `FactionEconomy` | `scripts/core/FactionEconomy.gd` | `get_price_multiplier(context)` — discount/rep/sign logic. `on_rest()` — deducte tasse periodiche per ogni fazione joined (chiamata da `Player._use_save_point()` prima del save). `collect_deposit_tax(base_reward)` — 20% sul reward deposito cartografi. `has_tax_restrictions(faction_id) -> bool` — true se `tax_debt >= 1`. Tasse per-fazione: camere 25g, rogna 10g, cartografi 20% deposito, ponti 15g (solo con stazioni), corrieri 10g, officine 10g, tavola 20g. |
| `TimeManager` | `scripts/core/TimeManager.gd` | Tempo di gioco. `advance(min)` — avanza `GameState.total_minutes`, emette i 4 segnali time. `get_slot()` → `"alba/mattina/pomeriggio/sera/notte"`. `format_time()` / `format_date()` / `format_date_from(min)` / `format_time_from(min)` — tutte via `LocaleManager.t()`. `get_action_cost(map_type, action_int)`. `get_vision_modifier(map_type)`. **Overworld (Fase 0)**: `get_current_season()` 0–3 (90 giorni/stagione), `get_season_name()`, `get_season_temperature_offset()` (offset T° per `NeedsManager`), `get_day_phase()` (DAY/SUNSET/NIGHT), `get_encounter_modifier(ecoregion)`. `advance()` passa `{ecoregion, weather, season}` nel context a `NeedsManager.tick()` e chiama `WeatherManager.maybe_update_weather()` al cambio giorno. Registrato **dopo** `EventBus` e **prima** di `WorldManager`. |
| `WeatherManager` | `scripts/core/WeatherManager.gd` | Autoload Fase 0. Gestisce condizione meteo (`GameState.current_weather`). `maybe_update_weather()` chiamato da `TimeManager.advance()` al cambio giorno; persistenza 70%, altrimenti roll pesato dalle probabilità stagionali (`WEATHER_WEIGHTS_BY_SEASON` in `OverworldConstants`). Neve scalata a Pioggia se ecoregione corrente non è in `SNOW_ALLOWED_ECOREGIONS`. API debug: `force_weather(id)`. Registrato dopo `TimeManager`. |
| `DiseaseRegistry` | `scripts/core/DiseaseRegistry.gd` | Carica tutti i `data/diseases/*.json` in `_ready()` via `DirAccess`. `get_def(id) → Dictionary` (empty dict se non trovato). `get_all_defs() → Array`. 32 malattie definite in `data/diseases/`. |
| `NeedsManager` | `scripts/core/NeedsManager.gd` | Bisogni sopravvivenza (FASE 1-5). `tick(minutes, ctx)` — avanzamento bisogni, segmentato in passi ≤60 min. `consume(changes)` — modifiche istantanee. `rest(type)` — "save_point" (exh −30), "inn" (exh=0 temp=0), "camp" (exh −50 temp=0); chiama `_check_rest_cures(type)`. `add_disease(id)` / `cure_disease(id)` / `cure_all_diseases()` / `cure_diseases_matching_item(item_id)` (controlla cure_triggers item_use+item_tag) / `rebuild_modifiers()`. Cure automatiche: `_check_time_cure_triggers` (accumula `_cure_time_acc`), `_check_need_cure_triggers` (need_above), `_check_rest_cures` (rest_type), `_check_natural_recovery` (riduce stage_index, accumula `_nat_recovery_acc`). |
| `WorldManager` | `scripts/core/WorldManager.gd` | Mappa attiva, cambio mappa; `change_map()` aggiorna `GameState.current_location_faction_id` dalla signoria + `current_city_id`; applica flee penalty (`CrimeSystem.apply_post_crime_rep_on_flee()`) quando si esce da una città con crimine attivo; spawna guardie di pattuglia al rientro |
| `LocationRegistry` | `scripts/world/LocationRegistry.gd` | Registro stati per-mappa (fog, morti, porte, cadaveri) |
| `SaveManager` | `scripts/core/SaveManager.gd` | Entry point save/load; serializza `faction_rep`, `faction_membership`, `known_faction_members`, `quick_slots` (5 elem), `explored_tiles` nel save personaggio |
| `SettingsManager` | `scripts/core/SettingsManager.gd` | Impostazioni persiste in `user://settings.json`. Campi: `window_mode`, `window_size_index`, `master_volume`, `zoom_level`, `language` + campi HUD: `hud_ui_mode` ("info"\|"style"), `hud_show_status/quest/minimap/worldinfo/needs: bool`, `hud_minimap_pos_x/y: float`. API: `save_settings()`, `load_settings()`, `apply_all()` |
| `WorldSaveManager` | `scripts/core/WorldSaveManager.gd` | Serializza LocationRegistry + metadati mondo + `WorldState` in `world.json`. Traccia `character_timestamps` (dict `char_name → total_minutes`) nel meta per la continuità temporale multi-personaggio. |
| `TurnManager` | `scripts/core/TurnManager.gd` | Gestione turni giocatore/nemici |
| `CombatManager` | `scripts/combat/CombatManager.gd` | Attacchi, calcolo hit, FloatingText. Gate NPC attacks: richiede `amuleto_del_sangue` equipaggiato. Dopo colpo non-cancelled su player da nemico: `_check_disease_on_hit(attacker)` — legge `disease_on_hit` + `disease_on_hit_chance` (default 0.30) dal JSON nemico tramite `EnemyRegistry`, chiama `NeedsManager.add_disease()` se randf() < chance. |
| `DamagePipeline` | `scripts/combat/DamagePipeline.gd` | Catena di modificatori danno, chiama `take_damage()` |
| `EnemyRegistry` | *(autoload)* | Lookup dati nemici da JSON; `get_enemy_data(id)`, `get_display_name(id)` — i JSON nemici hanno ora campo `faction_id` |
| `AffixRegistry` | *(autoload)* | Lookup affissi nemici; `get_affix(id)`, `get_display_prefix(id)` |
| `ClassRegistry` | `scripts/classes/ClassRegistry.gd` | Lookup dati classi da JSON; `get_class_data(id)`, `get_display_name/desc/special_name/special_desc(id)` |
| `EventBus` | `scripts/core/EventBus.gd` | Tutti i signal globali |
| `LevelSystem` | *(autoload)* | XP, level-up; `add_xp(amount, context="")` — context `"quest"` applica moltiplicatore `FactionEffects.get_xp_multiplier()` |
| `QuestManager` | `scripts/dialogue/QuestManager.gd` | Quest attive/completate. `get_active_quest_title()->String`, `get_active_quest_objective()->String` (prima quest attiva, primo obiettivo non completato; formato "Uccidi X (n/tot)" per `kill_enemy`). Reward: `join_faction` → PRIMA di xp/gold/items; oro con `FactionEffects.get_gold_multiplier("quest")` |
| `BalanceCombat` | `scripts/core/game_balance/BalanceCombat.gd` | Costanti di bilanciamento combattimento |
| `GameBalance` | *(autoload)* | FOV radius, memory alpha, ecc. |
| `ItemDB` | `scripts/items/ItemDB.gd` | Scan ricorsivo `data/items/`; `get_item(id)`, `get_by_type(t)`, `get_by_slot(s)`, `pick_random(cat, lv, min_quality)`, `get_display_name(id)`, `get_display_description(id)` |
| `ItemAffixDB` | `scripts/items/ItemAffixDB.gd` | Scan ricorsivo `data/item_affixes/`; `get_affix(id)`, `get_eligible(item_type, lv, quality)`, `get_display_name(id, gender)` |
| `LootTableDB` | `scripts/items/LootTableDB.gd` | Lazy load `data/loot/`; `get_enemy(class_id, tier, profile)`, `get_chest(class_id, tier)`, `get_ground(class_id, tier)`; fallback `class_id → archetypes/{archetype} → default` |
| `ItemGenerator` | `scripts/items/ItemGenerator.gd` | `drop(base_id, lv, rng, quality_bias)`, `identify(instance, lv)`, `resolve_stats(instance, lv)`, `get_quality_color(q)`, `get_id_threshold(q)` |
| `LootResolver` | `scripts/items/LootResolver.gd` | `resolve(ctx: Dictionary) → Array`; legge `drop_context`, risolve loot table, restituisce array di drop (item instance o `{type:"gold", amount:N}`) |
| `LootScreen` | `scripts/ui/LootScreen.gd` | CanvasLayer layer 80; si apre via `EventBus.loot_screen_open`; griglia con item, tooltip qualità, take-single, take-all, chiudi (Esc); blocca `_can_act` del player |
| `ItemTooltipBuilder` | `scripts/items/ItemTooltipBuilder.gd` | Classe statica. `build_instance(entry, qty)`, `build_instance_compare(entry, qty, compare_stats)`, `build_legacy(item_id, data, qty)`, `build_gold(amount)`, `build_empty_slot(slot_name)` → BBCode string per `RichTextLabel`. |
| `Inventory` | `scripts/items/Inventory.gd` | Autoload. `add_item(id, qty)`, `remove_item(id, qty)`, `has_item(id, qty)`, `add_item_instance(instance)`, `identify_instance(instance_id, lv)`, `use_item(id)` — dispatch su `effect.type`: `"needs"` → `NeedsManager.consume(changes)`, `"disease_cure"` → `cure_disease(id)`, `"disease_cure_by_item"` → `cure_diseases_matching_item(item_id)`; legacy keys (restore_hp/mp/stamina, restore_all, identify) sempre processate (supportano item ibridi) |
| `Equipment` | `scripts/items/Equipment.gd` | Autoload. `equip(item_id) → bool`, `unequip(slot)`, `is_equipped(id) → bool`, `get_equipped_slot(id)`, `get_stats(id)`, `get_base_data(id)`, `get_attack_bonus()`, `get_defense_bonus()` |

---

## Localizzazione (i18n)

### LocaleManager — `scripts/core/LocaleManager.gd`

Autoload. Primo in ordine di caricamento (disponibile quando tutti gli altri autoload inizializzano).

```gdscript
LocaleManager.t(key: String, params: Dictionary = {}) -> String
# Traduce key; usa String.format(params) se params non è vuoto.
# Emette warning in Output se key mancante, restituisce key.

LocaleManager.t_or(key: String, fallback: String, params: Dictionary = {}) -> String
# Come t() ma restituisce fallback senza warning se key mancante.
# Usato nei registry per auto-derivare chiavi senza toccare i JSON.
```

CSV caricati (in ordine):
```
locales/strings_ui.csv         — UI, HUD, menu + UI_FACTIONS_* (FactionScreen) + UI_FACTION_* (action feedback)
locales/strings_notifications.csv — notifiche generali + NOTIF_FACTION_* (stato/sostenitore/accesso) + NOTIF_TAX_* (tasse fazione) + NOTIF_CRIME_* (crimine, arresto, safe house)
locales/strings_data.csv       — tooltip stat, slot display, quality labels
locales/strings_dialogue.csv
locales/strings_classes.csv    — nomi/descrizioni delle 60 classi
locales/strings_items.csv      — nomi item base + affissi item (name_m/name_f)
locales/strings_enemies.csv    — nomi nemici, role/family label, affissi nemici
locales/strings_factions.csv   — nomi/desc fazioni (21 civili + 10 signorie + 8 nemici), stati rep, ranghi joinabili (0-5), passivi, tipi crimine
```

Formato CSV: `keys,it` come header; `#` come prima colonna = commento, riga ignorata.  
Valori con virgole vanno fra doppi apici: `CLASS_CAVALIERE_DESC,"Armatura pesante, disciplina totale."`

### Convenzione chiavi per sistema

| Sistema | Pattern chiave | Helper |
|---------|----------------|--------|
| Nemici — nome | `ENEMY_<ID_UPPER>_NAME` | `EnemyRegistry.get_display_name(id)` |
| Nemici — family | `ENEMY_FAMILY_<FAMILY_UPPER>` | `LocaleManager.t_or(…, raw.capitalize())` |
| Nemici — role | `ENEMY_ROLE_<ROLE_UPPER>` | `LocaleManager.t_or(…, raw.replace("_"," ").capitalize())` |
| Affissi nemici | `ENEMY_AFFIX_<ID_UPPER>_PREFIX` | `AffixRegistry.get_display_prefix(id)` |
| Classi — nome | `CLASS_<ID_UPPER>_NAME` | `ClassRegistry.get_display_name(id)` |
| Classi — desc | `CLASS_<ID_UPPER>_DESC` | `ClassRegistry.get_display_desc(id)` |
| Classi — special name | `CLASS_<ID_UPPER>_SPECIAL_NAME` | `ClassRegistry.get_display_special_name(id)` |
| Classi — special desc | `CLASS_<ID_UPPER>_SPECIAL_DESC` | `ClassRegistry.get_display_special_desc(id)` |
| Item base — nome | `ITEM_<ID_UPPER>_NAME` | `ItemDB.get_display_name(id)` |
| Item base — desc | `ITEM_<ID_UPPER>_DESC` | `ItemDB.get_display_description(id)` |
| Affissi item (masch.) | `ITEM_AFFIX_<ID_UPPER>_M` | `ItemAffixDB.get_display_name(id, "m")` |
| Affissi item (femm.) | `ITEM_AFFIX_<ID_UPPER>_F` | `ItemAffixDB.get_display_name(id, "f")` |
| Fazioni — nome | `FACTION_<ID_UPPER>_NAME` | `FactionDisplay.get_display_name(id)` |
| Fazioni — desc | `FACTION_<ID_UPPER>_DESC` | `FactionDisplay.get_display_desc(id)` |
| Fazioni — stato rep | `FACTION_STATE_<STATE_UPPER>` | `FactionDisplay.get_display_state(id)` — stati: `ENEMY_SWORN` `HOSTILE` `NEUTRAL` `FRIENDLY` `ALLIED` `TRUSTED` |
| Fazioni — rango | `FACTION_<ID_UPPER>_RANK_<n>` | `FactionDisplay.get_display_rank(id, n)` — n 0-indexed (0–5) |
| Passivi joinabili — nome | `PASSIVE_<join_passive_UPPER>_NAME` | `FactionDisplay.get_display_passive_name(id)` |
| Passivi joinabili — desc | `PASSIVE_<join_passive_UPPER>_DESC` | `FactionDisplay.get_display_passive_desc(id)` |
| Tipi crimine | `CRIME_<TYPE_UPPER>` | `FactionDisplay.get_display_crime(type)` |

`<ID_UPPER>` = `id.to_upper()` — gli underscore del campo `id` vengono preservati.  
Esempio: `cacciatore_anime` → `CLASS_CACCIATORE_ANIME_NAME`.

### Pattern registry con t_or

```gdscript
# Ogni registry espone helper che non richiedono modifiche ai JSON:
func get_display_name(id: String) -> String:
    var raw: String = str(_data.get(id, {}).get("name", id))
    return LocaleManager.t_or("PREFIX_" + id.to_upper() + "_NAME", raw)
# Se la chiave locale esiste → usa quella; altrimenti → raw dal JSON (graceful fallback).
```

---

## Sistema Item / Loot

### Schema item base (`data/items/**/*.json`)
```jsonc
{
  "id": "spada_corta", "name": "Spada Corta", "gender": "f", "icon": "/",
  "item_category": "weapon",      // weapon | armor | accessory | consumable | key_item | summon
  "item_type": "spada",           // vedi tabella tassonomia in plan_item_system.md
  "slot": "right_hand",           // slot principale
  "allowed_slots": ["right_hand", "left_hand"],  // solo per pugnale e anelli
  "tier": 1, "min_level": 1, "max_level": 12,
  "base_stats": { "attack_bonus": 3 },
  "scalable": false, "loot_weight": 25
}
```

### Schema item consumabile needs (`data/items/consumables/cibo/*.json`)
```jsonc
{
  "id": "pane_fresco", "name": "Pane Fresco", "gender": "m", "icon": "!",
  "item_category": "consumable", "item_subtype": "cibo",
  "effect": {
    "type": "needs",
    "changes": { "food": 20, "water": 2, "exhaustion": -3 },
    // Campi legacy opzionali (item ibridi come ambrosia):
    "restore_hp": 0, "restore_mp": 0
  },
  "stackable": true, "loot_weight": 18
}
// type: "disease_cure" → "disease_id": "veleno" (cura malattia specifica)
// type: "disease_cure_by_item" → cura malattie compatibili con il tag dell'oggetto (FASE 5)
// tag: ["alcohol"] → usato in futuro per effetti intossicazione
// tag: ["heat_source"] / ["cooling"] → usato in futuro per effetti ambientali
```

### Schema affisso item (`data/item_affixes/**/*.json`)
```jsonc
{
  "id": "affilato", "type": "prefix",
  "name_m": "Affilato", "name_f": "Affilata",   // localizzati via ITEM_AFFIX_AFFILATO_M/F
  "affix_category": "offensive",
  "allowed_item_types": ["spada", "ascia", ...],
  "min_level": 1, "allowed_tiers": ["magico", "raro", "epico"],
  "weight": 25, "bonuses": { "attack_bonus": 2 }
}
```
Nomi visualizzati sempre via `ItemAffixDB.get_display_name(id, gender)` — mai leggere `name_m`/`name_f` direttamente a display.

### drop_context (passato a `LootResolver.resolve()`)
```gdscript
var ctx = {
  "source_type":   "enemy",        # "enemy" | "chest" | "ground"
  "loot_profile":  "humanoid_low", # solo per enemy — corrisponde al file in enemies/
  "chest_variant": "comune",       # solo per chest — chiave in chest.json
  "player_class":  "guerriero",
  "player_level":  12,
  "floor":         2,
}
```

### Struttura loot tables (`data/loot/`)
```
data/loot/
  archetypes/
    martial/tier1/enemies/humanoid_low.json
    martial/tier1/chest.json          # contiene chiavi: comune, ricca, abbondante, boss, segreto
    martial/tier1/ground.json
  default/tier1/…
  {class_id}/tier1/…                  # override specifico per classe
```

### Inventory — formati nel `GameState.inventory`
- Stackabile: `{ "id": "pozione_piccola", "qty": 3 }` — usato da codice legacy e consumabili
- Istanza non identificata: `{ "instance_id": "...", "base_id": "spada_corta", "quality": "magico", "affix_seed": 12345, "identified": false, "name_unid": "??? spada magico" }`
- Istanza identificata: come sopra + `"name": "Spada Corta Affilata"`, `"affixes": ["affilato"]`, `"baked_stats": {"attack_bonus": 5}`
- NOTA: i JSON nuovi usano `item_category` (non `type`); leggere sempre con `data.get("type", data.get("item_category", ""))`; `weapon`/`armor`/`accessory` vanno normalizzati a `"equipment"` nei match
- **IMPORTANTE**: iterare `GameState.inventory` richiede guard `.get("id", "")` — le istanze non hanno "id". Usare `entry.get("id","")` e `entry.has("instance_id")` per distinguere i due formati.
- `Inventory.identify_instance(instance_id, player_level) → bool` — sostituisce l'entry in-place con versione identificata via `ItemGenerator.identify()`; emette `inventory_changed`. Consuma la pergamena separatamente con `remove_item()`.

### Budget loot (`DungeonLootBudget` / `FloorLootBudget`)

`DungeonLootBudget` (RefCounted) — cap per dungeon: `for_tier(tier)`, `equipment_ok()`, `consumable_ok()`, `unique_ok()`, `consume_*()`.  
`FloorLootBudget` (RefCounted) — cap per piano con slot separati chest/enemy/ground: `for_floor(dungeon_budget, floor_index, tier)`.  
Passati in `ctx["budget"]` al resolver come `Variant` (duck typing).

### EventBus — segnali loot
```gdscript
EventBus.loot_screen_open(drops: Array, source_label: String)
EventBus.loot_screen_closed(remaining: Array)   # remaining = drop non presi
```

### BaseMap — loot cadaveri
```gdscript
map.add_corpse(pos, color, loot_drops)   # loot_drops opzionale
map.has_corpse_at(pos) -> bool
map.get_corpse_loot_at(pos) -> Array
map.set_corpse_loot_at(pos, items)       # aggiorna loot rimasto sul cadavere
map.clear_corpse_loot_at(pos)
```

---

## Stato del giocatore — `GameState`

```
GameState.food                        # float 0–100 — fame; 100 = sazio
GameState.water                       # float 0–100 — idratazione; 100 = dissetato
GameState.exhaustion                  # float 0–100 — stanchezza; 100 = collasso
GameState.temperature                 # float −100…+100 — temperatura corporea; 0 = neutro
GameState.active_diseases             # Array di String (disease_id); gestiti da NeedsManager
GameState.needs_modifiers             # Dictionary — moltiplicatori derivati dai bisogni; ricreato da NeedsManager.rebuild_modifiers()
                                      # chiavi: atk_mult, dmg_taken_mult, action_cost_mult, int_mult, wil_mult,
                                      #         accuracy_penalty, vision_penalty, food_drain_mult_sum,
                                      #         exhaustion_gain_mult_sum, temp_zone (int −2..+2), temp_direction (String)
GameState.total_minutes               # int — contatore assoluto mai resettato; default 480 (= 08:00 del 1 Nevargento 472 C)
GameState.world_time                  # int — derivato: total_minutes % 1440; minuti nella giornata corrente (0–1439)
# Calendario e display sempre via TimeManager: format_time(), format_date(), get_slot(), is_night()
GameState.level                       # int, livello corrente
GameState.xp                          # int
GameState.current_map_id              # String, es. "dungeon_floor_1"
GameState.current_city_id             # String — root city ID stabile (es. "rivamola"); "" fuori da città; settato da WorldManager
GameState.current_location_faction_id # String — signoria del villaggio/città corrente; "" in dungeon/overworld
GameState.crime_state                 # {city_id: int} — livelli: 0=nessuno, 1=attivo, 2=arrestato; NON persiste nel save
GameState.criminal_record             # Array [{city_id, city_name, turn}] — persiste nel save
GameState.player_position             # Vector2i
GameState.player_stats                # {hp, max_hp, mp, max_mp, stamina, max_stamina, attack, defense, gold}
GameState.base_attributes             # {str, dex, int, vit, wil} — crescono con level-up
GameState.class_bonus                 # {str,…} — bonus fisso classe corrente (sostituito, mai accumulato)
GameState.effective_attributes        # base + class_bonus — usati dal gioco
GameState.current_class               # String, es. "warrior"
GameState.inventory                   # Array di item dict
GameState.equipped                    # {head, body, left_hand, right_hand, ring_1, ring_2, neck, feet, cloak, trinket, hands}
GameState.quick_slots                 # Array[String] di 5 item_id (slot rapidi consumabili LEGACY); pad a "" su save vecchi a 3
# [M1b/M1c — Sistema Abilità v5]
GameState.class_level                 # int 1–10 — class_level corrente nel tier; reset a 1 ad ogni evoluzione forzata
GameState.unlocked_abilities          # Array[String] — ability_id sbloccati cross-classe (preservati al cambio classe, azzerati solo dal respec)
GameState.unlocked_buffs              # Array[String] — buff_id permanenti sbloccati (idem)
GameState.ability_cooldowns           # Dictionary ability_id → int (turn_left), -1 = consumato (per_combat/floor/run); serializzato
GameState.equipped_normal             # Array[String] di 3 — ability_id slot 1/2/3 (slot_type="normal")
GameState.equipped_ultimate           # String — ability_id slot Q (slot_type="ultimate")
GameState.equipped_item_healing       # String — item_id slot 4 (consumable_role="healing")
GameState.equipped_item_offensive     # String — item_id slot 5 (consumable_role="offensive")
# Versioning const (in cima al file):
# GameState.SAVE_SCHEMA_VERSION, ABILITY_SCHEMA_VERSION, ABILITY_CONTENT_VERSION (tutti 1)
GameState.explored_tiles              # PackedByteArray bitmask 18 MB (lazy alloc al primo set_tile_explored); 12000×12000 = 144 M bit
# Helper FOW: GameState.is_tile_explored(x,y) / set_tile_explored(x,y) / clear_fow() / _ensure_fow_allocated()
GameState.current_weather             # int 0–3 (Sereno/Pioggia/Tempesta/Neve) — Fase 0 Overworld
GameState.weather_day                 # int giorno (total_minutes/1440) dell'ultimo update meteo
GameState.current_ecoregion           # String "plains"|"forest"|... — ecoregione corrente, "" fuori da overworld
GameState.current_mount               # String "mulo"|"cavallo"|"carretto"|"" (piedi)
GameState.parked_mounts               # Dictionary location_id → mount_type
GameState.current_signoria_id         # String signoria del tile overworld corrente (per gabelle)
GameState.world_flags                 # {intro_completed, dungeon_boss_defeated, …}
GameState.run_milestones              # {kills, deaths, save_points_used, …}
GameState.character_faction_rep       # Dictionary faction_id → int; fallback lazy a default_rep JSON
GameState.character_faction_membership # Dictionary faction_id → {rank: int, join_date: int, tax_debt: int}
                                      # tax_debt: 0=corrente, 1=in ritardo (warn+blocco rank), 2+=moroso (espulso)
GameState.faction_passive_flags       # Dictionary chiave → valore; DERIVATO, non persiste nel save
                                      # Ricreato da FactionMembership.reapply_all_passives() al load
GameState.known_faction_members       # {faction_id: {npc_id: display_name}} — NPC incontrati per fazione
GameState.record_known_member(faction_id, npc_id, name)  # helper che aggiorna known_faction_members
# Per leggere/scrivere rep usare sempre FactionReputation.get_rep/set_rep/add_rep
# Per membership usare sempre FactionMembership.is_member/join_faction/leave_faction
# Per check segno di riconoscimento: FactionMembership.wears_recognition_sign(faction_id)
```

### `GameState.recalculate_derived_stats()`

Chiamata da `apply_class()`, `LevelSystem.level_up()`, `NeedsManager._update_modifiers()` (ad ogni tick/consume/rest/disease change), e ogni volta che cambiano attributi o equipment. Ricalcola in questo ordine:

```gdscript
recalculate_effective_attributes()   # effective = base + class_bonus

max_hp      = vit * 5
# max_mp usa int_mult / wil_mult da needs_modifiers (FASE 2):
int_m   = 1.0 + needs_modifiers.get("int_mult", 0.0)
wil_m   = 1.0 + needs_modifiers.get("wil_mult", 0.0)
max_mp  = roundi((int * int_m + wil * wil_m) * 2.0)
max_stamina = (str + dex) * 2
attack      = 2 + int(str * 0.5)     # str guida il danno melee
defense     = int(vit * 0.25)        # vit guida la resistenza

# cap: hp/mp/stamina non superano il nuovo max
```

Equipment bonus (`Equipment.get_attack_bonus()` / `get_defense_bonus()`) sono aggiunti in `Player._refresh_stats()` quando le Entity fields vengono lette, **non** in `player_stats` direttamente.

### `Player._refresh_stats()`

Chiamata su `player_stats_changed` e `equipment_changed`. Sincronizza i campi Entity del player:

```gdscript
level   = GameState.level
dex     = GameState.effective_attributes["dex"]
hp      = GameState.player_stats["hp"]
max_hp  = GameState.player_stats["max_hp"]
attack  = GameState.player_stats["attack"] + Equipment.get_attack_bonus()
defense = GameState.player_stats["defense"] + Equipment.get_defense_bonus()
# mp e stamina vivono solo in GameState — nessun campo Entity corrispondente
```

**Nota**: `accuracy` e `evasion` su `Entity` sono sempre 0 per il player (non usati attivamente). I nemici li usano per specializzarsi (es. schivata).

---

## Sistema Abilità v5 (M1a – M4) — `scripts/abilities/`

Vedi `.claude/plan_magic_system.md` (v5) per il design completo. **Stato: infrastruttura M1-M4 completa (100%)** — M1a-M3c + M4.1-M4.6 (cap 60, evoluzione forzata, Licenza, respec wizard, content migration). Manca solo content reale degli effetti (M5b-M8) e polish (M9). Checklist puntuale in `plan_magic_system.md` §23.

### Autoload aggiunti

| Ordine `project.godot` | Autoload | Ruolo |
|---|---|---|
| dopo LocaleManager | `FormulaEvaluator` | Parser whitelisted (Expression + alias `dex/wil/vit/hp/mp/st`, `chance()` / `rand_range()` via inner `_FormulaContext`) |
| | `AbilityRegistry` | Scan `res://data/abilities/<class>/*.json`, indici per `owner_class`/`archetype`/`slot_type`/`unlock_level` |
| | `BuffRegistry` | Scan `res://data/buffs/<class>/*.json`, indici per `owner_class`/`stack_group`/`unlock_level` |
| dopo EventBus | `AbilityIdRemap` | Carica `res://data/migrations/ability_id_remap.json` per rinominare id deprecati al load save |
| | `AbilityUnlockService` | Hook `player_leveled_up` + `player_class_changed`; concede unlock + emette `evolution_required` ai char_lv 11/21/31/41/51 |
| dopo SaveManager | `LoadoutService` | Slot 1/2/3/Q ability + 4/5 item (healing/offensive); validazione `slot_type`; auto-replace base→upgrade; blocco in combat; `auto_equip_if_empty()` (level-up) + `resolve_item_slot(role)` (auto-assign primo consumabile col `consumable_role` corretto, svuota se esaurito) |
| | `AbilityRuntime` | Cast transazionale: `can_cast`/`cast(id, target_info)` con refund se nessun effect applicato; cooldown per turns/per_combat/per_floor/per_run con `tick_policy` (always/combat_only/danger_only/manual_reset); effect handlers core (damage/heal/restore_*/status_*/buff_self/conditional_modifier) + delega M2b/M3 |
| | `BuffRuntime` | Aggregazione buff permanenti con 5 stacking policy (`additive`/`highest_only`/`multiplicative_limited`/`unique`/`independent_proc`). API `get_multiplier(key)` consumata da DamagePipeline (`attack_multiplier`) |
| | `MovementEffects` | `dash` (collision-aware), `teleport` (mode tile/random_safe), `reveal` (mode floor/radius via formula) |
| | `SummonRegistry` + `SummonRuntime` | Blueprint da `res://data/summons/*.json`; spawn riusa `AllyManager.add_ally` con scaling formula |
| | `FormRegistry` + `TransformRuntime` | Blueprint da `res://data/forms/*.json`; snapshot+restore stat; ability_overrides + equipment/item/interaction policy; durata via `turn_ended` |
| | `PassiveEventBus` | Bridge EventBus → 20 trigger canonici (`on_kill`, `on_turn_start`, `on_damage_taken`, …); filter DSL (`{key: expected}`); custom hook whitelist `HOOK_REGISTRY` (es. `soul_harvest`) |
| | `ThrowableRuntime` | Lancio consumabili offensivi (slot 5): blocco `throw` sugli item, targeting tile range 10 con preview AoE, `resolve` via `AbilityRuntime._apply_effect` |

### Schema JSON (estratto — vedi piano §5)

```json
// data/abilities/<class>/<id>.json
{
  "id": "warrior_charge",
  "schema_version": 1, "content_version": 1,
  "owner_class": "guerriero",
  "archetype": "dash_attack",       // taxonomy §18
  "kind": "ability",                 // "ability" | "buff"
  "slot_type": "ultimate",           // "normal" | "ultimate"
  "unlock_level": 5,                 // 1/2/4/7/8/9 normal; 5/10 ultimate; 3/6 buff
  "upgrade_of": null,                // id base se è un upgrade (Lv 7-10)
  "name": "Carica", "desc": "...",
  "category": "MOB",                 // DMG | MOB | CTRL | SUS | UTIL | TRA | RES
  "target": "direction",             // self | direction | tile | enemy | ally | menu
  "cost":     { "stamina": 6 },
  "cooldown": { "type": "per_combat", "value": 1 },
                                     // type=turns richiede anche "tick_policy"
  "range":    { "formula": "3" },
  "effects":  [ ... ],
  "implementation": { "status": "implemented" }  // | "planned"
}
```

```json
// data/buffs/<class>/<id>.json (extra campi rispetto ability)
{
  "kind": "buff",
  "stack_group":     "low_hp_damage_bonus",
  "stacking_policy": "highest_only",  // 5 policy supportate
  "priority":        10,
  "max_stacks":      3,                // opz. (multiplicative_limited)
  "max_multiplier":  1.75,             // opz. (multiplicative_limited)
  "trigger":  { "event": "on_kill", "filters": {...} },  // opz. (passive_trigger)
  "handler":  { "type": "custom_hook", "hook_id": "..." } // opz. (whitelisted)
}
```

### Effect type supportati (`AbilityRuntime._apply_effect`)

| Type | Modulo | Note |
|---|---|---|
| `damage` | core | Risolve target via `tile`/`target_node`/`direction` (`_first_entity_in_direction`); emette `combat_log` + `damage_dealt` + linea visiva Line2D |
| `heal` | core | Player only, cap su `max_hp` |
| `restore_mp` / `restore_stamina` | core | Cap su max_* |
| `status_apply` | core | Via `StatusEffectManager.apply` con `_expand_data_formulas` (campi `*_formula` valutati) |
| `status_remove` | core | Via `StatusEffectManager.remove` |
| `buff_self` | core | Status temporaneo "buff_<stat>" con `<stat>_mult`. **`atk` è applicato** in DamagePipeline quando il player attacca (M5b fix). |
| `conditional_modifier` | BuffRuntime | NO-op nel cast — solo registrazione passiva da `BuffRuntime`. Modifier additivi (`max_hp_add`/`max_mp_add`/`max_stamina_add`/`attack_add`/`defense_add`) → `recalculate_derived_stats`; `attack_multiplier` conditional → DamagePipeline |
| `dash` / `teleport` / `reveal` | MovementEffects | Vedi §M2b piano |
| `summon` / `transform` / `passive_trigger` | M3 subsystem | Riferimenti a blueprint dedicati |

### Targeting v5

Player.gd `_try_cast_equipped_ability(id)` fa dispatch per `target`:

- **self** → cast immediato + `_action_done()`
- **direction** → `_awaiting_direction = true` + `_pending_v5_directional_id = id`. La prossima freccia chiama `AbilityRuntime.cast(id, {direction: dir})`. Esc cancella.
- **tile/enemy/ally** → `ClassRuntime.start_targeting_v5(player, id)` riusa il `TargetingOverlay`; al `confirm_targeting(tile)` ClassRuntime devia su `AbilityRuntime.cast(id, {tile: tile})` (campo `_pending_v5_ability_id`).
- **menu** → notification "non supportato" (unico target type non ancora gestito).

### Feedback visivo (M6)

- **TargetingOverlay** (`scripts/ui/TargetingOverlay.gd`): tile validi verdi, cursore giallo/rosso (WASD+mouse), e **anteprima area AoE** arancione attorno al cursore (`activate(valid, aoe_radius)`; il raggio viene da `AbilityRuntime.get_ability_aoe_radius`).
- **DirectionPreview** (`scripts/abilities/DirectionPreview.gd`, Node2D figlio della map): raggi ciano nelle 4 direzioni fino al `range` dell'ability, mostrati mentre il Player è in `_awaiting_direction`. Range v5 da `AbilityRuntime.get_ability_range`; legacy 17a-e default 3. Player `_show/_hide_direction_preview`.
- **AoeFlash** (`scripts/abilities/AoeFlash.gd`, Node2D one-shot): flash sui tile dell'area a risoluzione, arancio per il danno e viola per status/aura, fade ~0.45s. Spawnato da `AbilityRuntime._spawn_aoe_flash` in entrambi i rami AoE.
- **Cast line** (`_spawn_cast_line`): linea gialla player→bersaglio per i colpi singoli a distanza.

### HUD: AbilitySlotBar a 6 slot (M1e+)

`scripts/ui/hud/components/AbilitySlotBar.gd` (istanziato da HUDV2, niente `class_name`). Layout `[1][2][3][4][5][Q]`:
- 1/2/3 → ability normali (`LoadoutService.get_normal_slot`)
- 4 → item curativo, 5 → item offensivo (bordo verdastro; `LoadoutService.resolve_item_slot("healing"/"offensive")`, label con quantità `[4:Pozione×3]`)
- Q → ultimate (hotkey gestita in Player.gd per il turn system)
- hotkey 1-5 via `_unhandled_input`; press ability → `Player._try_cast_equipped_ability`; press item → `Inventory.use_item`

**Il `QuickSlotBar` legacy è stato RIMOSSO da HUDV2**: tutti i 6 hotkey sono gestiti da AbilitySlotBar. `GameState.quick_slots` resta serializzato per retro-compat ma non è più mostrato. NB: lo slot 5 usa `Inventory.use_item` che NON applica ancora il danno AoE delle bombe (throwable system = content separato, vedi TODO).

### Evoluzione forzata (M4.2)

`AbilityUnlockService._on_player_leveled_up`:
- se `new_char_level in [11, 21, 31, 41, 51]` e la classe corrente ha `evolves_to` non vuoto → emette `EventBus.evolution_required(from_class, new_char_level)` e fa early-return (no grant).
- `Main._on_evolution_required` apre `ClassPickerPanel.open_for_evolution(from_class)` (modalità bloccante, no bottone Indietro).
- `Main._on_class_confirmed` con `_pending_evolution=true` → `class_level = 1`, `apply_class(new_class)` → `player_class_changed` → grant ability/buff Lv 1 nuova classe.

`_compute_class_level(char_level)`: `((char - 1) % 10) + 1`. `MAX_CHAR_LEVEL = 60`, `MAX_CLASS_LEVEL = 10`.

### Respec v5 (M4.5)

`Licenza di Ripristino` (`data/items/consumables/keys/licenza_ripristino.json`) ha `effect.type: "respec_request"`. `Inventory.use_item` la riconosce e emette `EventBus.respec_screen_requested` SENZA consumarla.

`Main._on_respec_screen_requested` apre `RespecWizardScreen` (CanvasLayer layer 92):
1. **Intro dialog**: descrive il costo (1 Licenza + 5000 oro) e l'azzeramento collezione/slot
2. **Picking** (N stage): per ogni tier raggiungibile dal `char_level`, apre `ClassPickerPanel.open_for_evolution(from, allow_cancel=true)`; T0 contadino sempre implicito
3. **Preview**: catena scelta + numero unlock attesi (via `AbilityRegistry.get_for_class_at_level` per tier) + costo
4. **Commit**: chiama `ClassRespecService.respec_chain(chain, char_level)` che verifica oro+Licenza, paga, azzera tutto, `grant_unlocks_up_to(class, clampi(char_level - tier*10, 0, 10))` per ogni classe della catena, infine `apply_class(active_class)` dove `active_tier_idx = (char_level - 1) / 10`.

Tutti gli stage prima del Commit sono cancellabili senza consumo. Il wizard ha priorità sullo `ClassRespecScreen` legacy, che resta accessibile dal DebugScreen.

### Migration script — `scripts/migrations/migrate_classes_to_abilities_v5.py`

Legge `data/classes/<tier>/*.json` e genera 10 entries per classe in `data/abilities/<class>/` + `data/buffs/<class>/`:
- 3 ability normali (Lv 1, 2, 4) — template per `combat_type` (`melee`/`ranged`/`magic`/`caster`/`psy`)
- 3 upgrade (Lv 7, 8, 9) — `upgrade_of` puntato all'ability base
- 2 buff (Lv 3, 6) — Buff A da `passive` 17a-e, Buff B stub
- 1 ultimate (Lv 5) da `active` 17a-e + 1 ultimate upgrade (Lv 10)

Skippa file già esistenti (preserva edit manuali tipo `warrior_charge.json`). Output stub `implementation.status: "planned"` da bilanciare in M5-M8. Run: `python scripts/migrations/migrate_classes_to_abilities_v5.py`.

### Drop source Licenza

Aggiunta a `data/loot/default/tier4/chest.json` (weight 3) e `tier5/chest.json` (weight 5), level_band 41-999. Drop opzionale, non guaranteed. Più drop source previsti (quest boss, dungeon segreto) in M5+.

### Transform: persistenza + policy (M3b)

- **Save/load**: `SaveManager` serializza `transform_state` = `TransformRuntime.serialize()` ({} se non trasformato). Al load chiama `deserialize()` DOPO aver caricato `base_attributes` (deserialize ri-applica i modificatori forma sullo snapshot).
- **Policy rispettate**: `Equipment.equip/unequip` bloccano se `TransformRuntime.can_change_equipment()` è false (notification). `Inventory.use_item` blocca se `can_use_items()` è false — ECCETTO la Licenza di Ripristino (`effect.type == "respec_request"`), sempre permessa per non intrappolare il player.

### XP curve (M4) — `LevelSystem`

`MAX_LEVEL = 60`. Curva piecewise per bracket-tier (10 livelli ciascuno), NON più `100*level^1.4`:
```gdscript
_TIER_BASE = [30, 150, 450, 1100, 2600, 6000]   # XP del 1° livello del tier
_TIER_STEP = [10,  30,  60,  120,  250,  600]   # incremento per livello nel tier
xp_for_next_level(L) = _TIER_BASE[tier] + _TIER_STEP[tier] * local
  # tier = (L-1)/10 clamp 0..5;  local = (L-1)%10
```
Cumulativo a lv 60 ≈ 151k XP. Kill-count crescente per tier (~75 ai bassi → ~350 agli alti) calibrato sui reward nemici (T1~10 … T5~135).

### Validator coverage + CI (§17)

- `ClassValidator.validate_coverage(classes, tree)` (chiamato deferred da `ClassRegistry._ready`): reachability T5 via `_reaches_tier5` (no dead-end) + coverage 8 ability + 2 buff per classe. `push_warning` (non fatale).
- `tools/validate_ability_system.py` — validator strutturale standalone per CI (campi obbligatori, slot_type/unlock_level, archetype, upgrade_of, coverage, reachability). Exit 0/1, flag `--strict`. Stato: 60 classi / 480 ability / 120 buff / 0 errori.

### Segnali EventBus (M1b-M4)

```text
player_class_changed(class_id: String)              # emesso da GameState.apply_class
ability_unlocked(id: String, owner_class: String, class_level: int)
ability_replaced(old_id: String, new_id: String)    # upgrade replace
buff_unlocked(id: String, owner_class: String, class_level: int)
class_level_changed(new_class_level: int)
evolution_required(from_class: String, new_char_level: int)  # M4.2 popup forzato
loadout_changed(slot_kind: String, slot_index: int) # slot_kind ∈ {normal, ultimate, item_healing, item_offensive}
loadout_blocked_in_combat()
form_applied(form_id: String)                       # M3b transform
form_removed(form_id: String)
```

### Stato: infrastruttura M1-M4 COMPLETA (100%) + M5b pilota

Chiusi: item slot 4/5 (AbilitySlotBar a 6 slot, QuickSlotBar rimosso), transform save/load + policy, XP curve piecewise, validator coverage + CI tool. Naming reale 10 classi starter. `consumable_role` retaggato su 57 item.

**M5b: TUTTE le 10 classi starter (T0 contadino + 9 T1) hanno effetti reali.** contadino/guerriero/mago a mano; le altre 7 (alchimista/barbaro/bardo/druido/ladro/monaco/ranger) via `scripts/migrations/author_tier1_effects.py` (role-mapping per slot_type+unlock_level, risorsa/stat dal `combat_type`). 9 runtime fix che rendono "vivi" gli effetti data-driven:
1. `DamagePipeline`: il player attaccante applica i propri `atk_mult` (buff_self funziona)
2. `AbilityRuntime._process_player_statuses` (in `_on_turn_ended`): DoT su player (burn/bleed/poison) + tick durate status del player (prima mai ticckati → buff eterni)
3. `GameState.recalculate_derived_stats`: somma additivi `BuffRuntime.get_additive(...)` (max_hp/mp/stamina/attack/defense_add); `BuffRuntime._recompute` chiama recalc
4. `Enemy.gd`: DoT generico burn/bleed/poison (prima solo burn)
5. `AbilityRuntime._resolve_status_target`: status di ability direzionali a vuoto NON ricadono sul player (fallback a self solo se `target_info` vuoto)
6. `SaveManager`: dopo il load chiama `BuffRuntime.recompute()` + `PassiveEventBus.recompute()` (i segnali di unlock non scattano al load)
7. `GameState.recalculate_effective_attributes`: buff su attributi raw (`str_add`/`dex_add`/`int_add`/`vit_add`/`wil_add`) confluiscono in effective_attributes → influenzano stat derivate E formule
8. `AbilityRuntime._apply_buff_self`: stat `def` mappato a `dmg_taken_mult` inverso (riduzione danni reale)
9. `AbilityRuntime._apply_damage`: **AoE reale** — `damage` con `aoe.radius` colpisce tutti i nemici manhattan attorno al bersaglio (`_enemies_in_radius`)

Pattern di design effetti (riusabili per le altre classi):
- **Danno**: `damage` con formula (`attack*X` fisico, `intelligence*X` magico)
- **Controllo**: `status_apply` `stun`/`slow` (CTRL) su target direzionale/enemy
- **DoT**: `status_apply` `burn` con `data.dmg_per_turn_formula`
- **Debuff**: `status_apply` con `data.atk_mult<1` (indebolisce) o `data.dmg_taken_mult>1` (vulnerabilità)
- **Difesa**: `status_apply` self `defend` con `data.dmg_taken_mult<1` (riduzione danni)
- **Buff ATK temp**: `buff_self stat:atk mult:X`
- **Buff permanente stat**: `conditional_modifier` SENZA `condition`, `modifier:{max_hp_add:N, attack_add:N, ...}` o attributi raw `{str_add:1, int_add:1, ...}`
- **Buff condizionale**: `conditional_modifier` con `condition:"hp_percent < 30"`, `modifier:{attack_multiplier:X}` (stessa `stack_group:"low_hp_damage_bonus"` + `highest_only` per condividere il cap cross-classe)
- **Passive a evento**: buff con `trigger:{event:"on_kill",filters:{killer:"player"}}` + `effects:[restore_mp...]` (via PassiveEventBus)
- **AoE danno**: `damage` con `aoe:{radius:N}` (o `radius_formula`); colpisce tutti i nemici manhattan attorno al centro. Centro = la **tile** bersaglio se `target:tile` (atterra anche su tile vuota), altrimenti la posizione dell'entità risolta (direction/enemy); direction/enemy AoE senza bersaglio = whiff.
- **AoE status**: `status_apply` con `aoe:{radius:N}`; applica lo status a tutti i nemici in raggio dal centro (target risolto, o player per ability self → "aura", es. templare atk_down)
- **Throwable (slot 5)**: bombe/fiale in `data/items/consumables/throwable/` con blocco `throw:{range,effects}`. `ThrowableRuntime` (autoload) gestisce targeting (range 10, tile, preview AoE) + `resolve` (applica gli effetti con `AbilityRuntime._apply_effect`, consuma 1). Flusso: `Player._try_throw_item` → `ClassRuntime.start_targeting_throwable` → overlay → `confirm_targeting` (`_pending_throwable_id`) → `ThrowableRuntime.resolve`. `AbilitySlotBar` slot 5 instrada qui; slot 4 (heal) resta `use_item`.
- **Summon**: `summon` con `summon_id` (blueprint `data/summons/`: `summon_wolf_minor`, `summon_skeleton`, `summon_spirit`, `summon_elemental`, `summon_demon`); usato da ranger/negromante/sciamano/evocatore/demonista
- **Lifesteal**: `damage` con `lifesteal:0..1` cura il caster per quella frazione del danno totale (vampiro/berserker/mannaro)
- **Reveal**: `reveal` con `mode:"radius"`(+`radius`) o `"floor"` (esploratore/inquisitore/viandante) — via MovementEffects/BaseMap
- **Transform**: `transform` con `form_id` (blueprint `data/forms/`: `form_wolf`, `form_werewolf`); mannaro Licantropia
- **Ignore difesa**: `damage` con `ignore_defense:true` (vuoto)
- **Doppio colpo**: due effetti `damage` nello stesso array (dio_guerra) → due colpi sullo stesso bersaglio
- **Divinità (T6)**: il danno è capato a 1 in `DamagePipeline` (design "dio annoiato"); kit divinità = controllo/cura/buff (stun, full-heal, AoE-stun), non danno
- **Passive-trigger**: buff con `trigger:{event:...}` + `effects` — può anche evocare (negromante/lich raise-dead `on_kill`→summon), curare (biomante `on_low_hp`→heal, vampiro/morte_incarnata `on_kill`→heal) o ripristinare risorse (gladiatore `on_kill`→restore_stamina, cacciatore_anime `on_kill`→restore_mp+heal)
- **Costo HP**: `cost:{hp:N}` (stregone patto di sangue / dardi alimentati dal sangue); `can_cast` blocca se l'HP è insufficiente
- **Difesa temp**: `status_apply` self `defend` con `data.dmg_taken_mult<1`, oppure `buff_self stat:def mult:X` (mappato a dmg_taken_mult)
- **[M9+] Stealth**: `status_apply` self `stealth` `{detection_cap:N}`; `Enemy.gd` cappa il range di rilevamento del player che ce l'ha (ladro Furtività/Ombra Densa). tick_policy `always`.
- **[M9+] Phasing**: `status_apply` self `phasing`; `Player._try_move` permette di attraversare i muri (entro i bordi) se il player ha lo status (spettro Forma Eterea). tick `always`.
- **[M9+] Consumabili più efficaci**: buff `conditional_modifier` con `modifier:{consumable_effect_multiplier:1.25}`; `Inventory.use_item` legge `BuffRuntime.get_multiplier("consumable_effect_multiplier")` (alchimista Tolleranza Alchemica).
- **[M9+] Immunità (plot armor)**: `status_apply` self `immune`; `DamagePipeline` azzera il danno (bypassa DAMAGE_MIN) se il difensore ha `immune`. Eletto Corazza del Destino = ability `per_run` con heal `max_hp` + restore_mp/stamina pieni + `immune`.

### Status effect riconosciuti dall'engine (riepilogo)

| Status | Letto da | data |
|---|---|---|
| `stun` | Enemy (salta turno) | — |
| `slow` | Enemy (salta turno alterno) | `skip_this_turn` (interno) |
| `burn`/`bleed`/`poison` | Enemy + AbilityRuntime (player DoT) | `dmg_per_turn` |
| `atk_down`/`curse` | DamagePipeline (attaccante nemico) | `atk_mult` |
| `marked` | DamagePipeline (difensore) | `dmg_taken_mult>1` |
| `defend` | DamagePipeline (difensore) | `dmg_taken_mult<1` |
| `buff_atk` | DamagePipeline (player attaccante) | `atk_mult` |
| `stealth` | Enemy (detection cap) | `detection_cap` |
| `phasing` | Player._try_move | — |
| `immune` | DamagePipeline (danno→0) | — |

### Stato sistema abilità: COMPLETO tranne balance (~95%)

- **Content**: 60/60 classi (T0-T6) con effetti reali. **Ascensione T6** a char_lv 60: `AbilityUnlockService` emette `ascension_available`, `Main` apre picker cancellabile con la sola Divinità; se accettata concede subito tutti i 10 unlock (endgame). Soglie evoluzione forzata 11/21/31/41/51.
- **[M9] ClassRuntime legacy DISATTIVATO** (`LEGACY_SPECIALS_ENABLED = false`): le special 17a-e non si caricano (no doppio conteggio); ClassRuntime resta host del targeting overlay. Le 4 utility legacy re-implementate v5.
- **[M9] Cooldown lifecycle**: `turns`+`danger_only` scalano solo in combat con nemici ≤8 tile; reset a `combat_ended`. `per_combat`→`combat_started`. `per_floor`→`map_changed`. `per_dungeon`→ingresso dungeon root diverso (`_dungeon_root`, strip `_floor_N`). `per_run` mai resettato.
- **[M10] `AbilitySkillScreen`** (tasto **K**, layer 93): 2 tab. **Abilità** = i 10 unlock della classe con stato 🔒/✓/equipaggiato + tooltip. **Albero classi** = branch tree visuale dell'intero DAG (60 classi, 7 colonne per tier, riquadri + linee a gomito). Colonne ordinate col baricentro dei vicini (`_order_tiers`, Sugiyama semplificato) per ridurre gli incroci; classe attuale evidenziata (oro, ▶), origine `get_evolution_chain` in oro, evoluzioni `get_evolutions` in verde, resto attenuato. Le linee sono disegnate da un `Control` di sfondo via segnale `draw`. Toggle via `EventBus.toggle_ability_screen`.
- **HOOK_REGISTRY**: `PassiveEventBus.HOOK_REGISTRY` popolato con `soul_harvest` (`scripts/hooks/soul_harvest.gd`) — recupero MP scalato sui PV max della vittima (logica non data-driven). Usato da negromante buff_b. Validator (GD+Py): `effects` opzionale se c'è `handler`.
- **Esempi**: 5 summon (wolf/skeleton/spirit/elemental/demon), 3 forme (wolf/werewolf/bear). NB: `entity_blueprint` dei summon e `sprite` delle forme presuppongono asset risolti con fallback da AllyManager/renderer.
- **CI** (`tools/validate_ability_system.py`): valida campi/coverage 8+2/reachability T5 + coerenza `stacking_policy` per `stack_group`. Passa 60/480/120, 0 errori.

#### Resta solo (non-bloccante)

- ⏳ **Balance numerico** — rimandato di proposito a quando il Dungeon System sarà completo.
- (opz.) Costi `charges` non gestiti in `_pay_cost`; UI Loadout panel (L) / Buff panel (B) / level-up popup grafico; pan/zoom interattivi del branch tree (ora statico/scrollabile); AoE è manhattan (non LoS).

---

## HUD v2 (in costruzione — branch `test`)

Script infrastruttura già creati:

| File | Ruolo |
|------|-------|
| `scripts/ui/hud/HUDState.gd` | Buffer log 40 messaggi. `class LogEntry {text,category,timestamp}`. `push(text,cat)`, `get_latest()`, `static get_color(cat)->Color`. Enum `LogCategory {COMBAT,EXPLORATION,LOOT,QUEST,DIALOGUE,SYSTEM}` |
| `scripts/ui/hud/HUDSettings.gd` | Wrapper su campi HUD di SettingsManager. Getter: `get_ui_mode/is_info_mode/show_status/show_quest/show_minimap/show_worldinfo/show_needs/get_minimap_pos`. Setter: `set_ui_mode`, `toggle_*`, `save_minimap_pos`. `_toggle(field)` usa `SettingsManager.set/get()` |
| `scripts/ui/hud/components/ResourceBar.gd` | `PanelContainer`. `@export bar_color: Color`, `@export critical_threshold: float=0.25`. `set_value(cur,max)`: tween 0.25s EASE_OUT + pulse critico se ratio≤threshold. `apply_ui_mode("info"\|"style")`: info=label sempre visibile, style=label solo hover. `_fill_style: StyleBoxFlat` riusato nel `_process` per pulse — zero allocazioni per frame. Scene: `scenes/ui/hud/components/ResourceBar.tscn` |
| `scripts/ui/hud/components/PlayerStatusPanel.gd` | `PanelContainer` full-width, offset_top=16, h=26px. Costruisce UI in codice: HBox con nome·classe Lv+xp bar (3px gold) + 3×ResourceBar HP/MP/ST + 4 Label needs F/A/E/T°. `refresh()`: aggiorna tutto da GameState + LevelSystem.get_xp_progress() + ClassRegistry.get_display_name(). `refresh_needs()`: colora F/A (verde≥60/giallo≥30/rosso<30), E (verde<30/giallo<70/rosso≥70), T° (blu≤−10/ciano≤−2/grigio/giallo≤10/rosso>10). `apply_ui_mode()`: propaga ai 3 ResourceBar. `set_needs_visible(v: bool)`: mostra/nasconde `_needs_box`. Scene: `scenes/ui/hud/components/PlayerStatusPanel.tscn` |
| `scripts/ui/hud/components/WorldInfoPanel.gd` | `PanelContainer` full-width h=16px (anchor_bottom=16). Costruisce HBox: ZoneLabel (EXPAND_FILL, grigio, 11px) + TimeLabel (align RIGHT, oro tenue, 11px). `refresh_zone(map_id)`: legge `LocationRegistry.get_or_generate(id).metadata["name"]`, fallback `LocaleManager.t_or("ZONE_"+id.to_upper(), id)`. `refresh_time()`: `TimeManager.format_time()`. Scene: `scenes/ui/hud/components/WorldInfoPanel.tscn` |
| `scripts/ui/hud/components/QuickSlotBar.gd` | `HBoxContainer`. 5 Button creati in codice (EXPAND_FILL, h=16px, Roboto-Medium 11px, stile antracite+bordo oro). `refresh()`: aggiorna testo `[i:item_id]` da `GameState.quick_slots`. `_on_slot_pressed(idx)`: chiama `Inventory.use_item()` se slot non vuoto. `_unhandled_input`: `quick_slot_1`..`quick_slot_5`. Scene: `scenes/ui/hud/components/QuickSlotBar.tscn` |
| `scripts/ui/hud/components/ActionBar.gd` | `HBoxContainer`. Segnali: `use_item_requested`, `open_menu_requested`. 4 bottoni costruiti in codice (VBox icon Roboto-Bold 14px + key Roboto-Reg 9px): Wait(R), Flee(F, nascosto fuori combat), Inv(I), Menu(Esc). `set_combat_mode(bool)`: toggle `_in_combat` + visibilità FleeBtn. Wait-hold timer in `_process` (THRESHOLD=0.4s): tap→`_on_quick_wait()` (TimeManager.advance+TurnManager.on_player_action_done), hold→`_open_wait_screen()`. `_on_flee_pressed()`: solo in combat → `map.get_player().flee_attempt()`. `_unhandled_input`: `action_wait` (pressed/released), `action_flee` (solo combat). Scene: `scenes/ui/hud/components/ActionBar.tscn` |
| `scripts/ui/hud/components/MessageLog.gd` | `Control` (size_flags EXPAND_FILL). Costruisce in codice: PassiveLabel (RichTextLabel bbcode 12px, FULL_RECT) + ExpandPanel (Panel, anchor_bottom=0 offset_bottom=0 → si espande verso l'alto con tween su `offset_top` da 0 a -120, clip_contents). `show_entry(entry, color)`: bbcode push_color+reset fade_timer=5s. `update_entries(entries)`: aggiorna copia locale. `open_expanded(entries)`: slide-up 0.15s, riempie ExpandRTL con tutti i log colorati per categoria. `close_expanded()`: slide-down 0.15s. `_process`: fade alpha negli ultimi 0.5s. Click su riga passiva → `open_expanded`; click su ExpandPanel → `close_expanded`. Log: solo `combat_log` in EventBus; altri log pushati da HUDV2. Scene: `scenes/ui/hud/components/MessageLog.tscn` |
| `scripts/ui/hud/components/QuestTracker.gd` | `Control`, `custom_minimum_size=(200,0)`, sfondo trasparente (nessun panel style). Costruisce VBox(sep=2): TitleLabel (Roboto-Bold 12px, oro `#d9bf4d`) + ObjLabel (Roboto-Reg 11px, grigio) + ExpandBtn (flat, StyleBoxEmpty). `signal expand_requested()`. `refresh()`: legge `QuestManager.get_active_quest_title/objective()`, se vuoto → `visible=false`. Scene: `scenes/ui/hud/components/QuestTracker.tscn` (position=(4,46)) |
| `scripts/ui/hud/components/MinimapPanel.gd` | `Panel`, `custom_minimum_size=(166,185)`. Costruisce VBox: HeaderLabel (Roboto-Reg 10px, oro, clip) + TextureRect 160×160. `signal position_changed(pos)`. `Image` 160×160 FORMAT_RGBA8 + `ImageTexture` aggiornata in `refresh_image()`. `refresh_image()`: fill C_EMPTY(nero); per ogni px/py → tile = player_pos + (px-80, py-80); se `explored_tiles.has("tx,ty")` → C_EXPLORED; centro = C_PLAYER; `_texture.update(_image)`. `refresh_header()`: zone_name + " · " + `TimeManager.format_time()`. `mark_explored(tile)`: scrive `GameState.explored_tiles`. Drag con clamp viewport + `position_changed.emit()`. Dots location: deferred. Scene: `scenes/ui/hud/components/MinimapPanel.tscn` |
| `scripts/ui/hud/HUDV2.gd` | `CanvasLayer` layer=2. Segnali: `use_item_requested`, `open_menu_requested`. Istanzia tutti i componenti via `load(path).instantiate()` in `_build_components()` — nessun @onready. `_build_bottom_strip()`: PanelContainer anchor bottom full-width h=38px (VBox: Row1 h=19 MessageLog+ActionBar, Row2 h=19 QuickSlotBar). `_init_minimap_position()`: sentinel (-4,-4) → calcola bottom-right da viewport size. `_apply_settings_visibility()`: aggiorna visible di tutti i pannelli da HUDSettings; chiama `_status.set_needs_visible()` e `apply_ui_mode()`. `_wire_eventbus()`: wiring centralizzato di tutti i segnali EventBus (inclusi combat_started/ended → ActionBar.set_combat_mode). `_push_log(text, cat)`: push HUDState + update MessageLog. `_is_minimap_map(id)`: legge `MapData.metadata.get("minimap_enabled", false)`. Scene: `scenes/ui/hud/HUDV2.tscn` (con figli HUDState + HUDSettings) |
| `scripts/ui/HUDOptionsPanel.gd` | `Control` full-rect, visible=false. Costruisce pannello centrato (210px min-width): OptionButton modalità UI (Info/Style) + 5 CheckBox (status/quest/minimap/worldinfo/needs). Legge/scrive `SettingsManager` direttamente — nessuna dipendenza da HUDSettings. `refresh()`: usa `_block_signals=true` per evitare loop. `_on_bool_toggled(field, value)`: `SettingsManager.set(field,v)` + `save_settings()` + `EventBus.settings_changed.emit()`. Scene: `scenes/ui/HUDOptionsPanel.tscn` |

**OptionsMenu** (`scripts/ui/OptionsMenu.gd`): aggiunto pulsante "Opzioni HUD" (lazy-instantiate HUDOptionsPanel.tscn) e `_hud_panel: Control` come campo (tipizzato `Control` per evitare dipendenza forward sul tipo).

---

## HUD (legacy — ELIMINATO in F9) — `scenes/ui/HUD.tscn` / `scripts/ui/HUD.gd`

`CanvasLayer` sempre visibile durante il gioco. Aggiornato via `EventBus`.

| Nodo | Percorso | Aggiornato da |
|------|----------|---------------|
| HP / MP / ST bar + val | `Panel/VBox/{HP,MP,ST}Row/*` | `player_stats_changed`, `equipment_changed` |
| XP bar + level tag | `Panel/VBox/XPRow/*` | `xp_gained`, `player_leveled_up` |
| GoldLabel | `Panel/VBox/GoldLabel` | `player_stats_changed` |
| StatsLabel | `Panel/VBox/StatsLabel` | `player_stats_changed`, `equipment_changed` |
| MapLabel | `Panel/VBox/MapLabel` | `map_changed` |
| QuestLabel | `Panel/VBox/QuestLabel` | `quest_started`, `quest_completed` |
| **TimeLabel** | **figlio diretto di HUD** (non dentro Panel) | **`time_advanced`** → `TimeManager.format_time()` |

`TimeLabel`: `offset (0,4)→(640,18)`, `font_size=11`, `horizontal_alignment=CENTER` — mostra la data e la fase del giorno (es. `"1 Nevargento 472 C — Giorno"`) in alto al centro dello schermo, sopra tutto l'HUD.

---

## Mappa e Mondo

### WorldManager — `scripts/core/WorldManager.gd`

```gdscript
WorldManager.change_map(location_id, spawn_position)  # salva stato corrente, carica nuova mappa
WorldManager.get_current_map() -> BaseMap
```

Flusso `change_map`:
1. `current_map.save_location_state()` → flush in LocationRegistry
2. `current_map.queue_free()`
3. `_update_city_id(location_id, data)` → aggiorna `GameState.current_city_id`; se si lascia una città con crimine attivo chiama `CrimeSystem.apply_post_crime_rep_on_flee()`; se si rientra in una città con crimine già attivo spawna guardie di pattuglia; se si entra in un edificio che è safe house TSN con crimine attivo e `tsn_black_market` passive → `CrimeSystem.clear_crime()`
4. `LocationRegistry.get_or_generate(location_id)` → genera se prima visita
5. `scene.instantiate()` → `populate(data, state)` → `add_child`

`current_city_id` logic:
- `village`/`city` → `current_city_id = location_id`
- `building` → usa `metadata.city_id` se presente; altrimenti mantiene il valore precedente
- `dungeon`/`overworld` → `current_city_id = ""`

### BaseMap — `scripts/world/BaseMap.gd`

Nodo radice di ogni mappa. Esteso da `DungeonMap`, `OverworldMap`, `VillageMap`, `BuildingMap`.

```gdscript
# Campi principali
_entities: Array           # tutti i nodi Entity figli
_entity_uids: Dictionary   # entity_node → spawn_uid
_blocked_tiles: Dictionary # Vector2i → true, O(1) walkability
_corpses: Array[Dictionary] # {pos: Vector2i, color: Color}
_save_point_positions: Array[Vector2i]
_visible_tiles: PackedByteArray   # FOV corrente (0/1)
_seen_tiles: PackedByteArray      # memoria fog-of-war (0/1)

# Sorgenti di luce (sistema notte)
_light_sources: Array[Dictionary]  # [{pos: Vector2i, radius: int, color: Color}]
_lights_active: bool               # true durante sera/notte (settato da _on_day_slot_changed)

# Metodi chiave
populate(data: MapData, state: LocationState)   # chiamato da WorldManager prima di add_child
save_location_state()                           # flush → LocationRegistry (chiamato prima di cambiare mappa o salvare)
get_entity_at(pos: Vector2i) -> Node
is_walkable(pos: Vector2i) -> bool
is_tile_visible(pos: Vector2i) -> int           # 1 = in FOV
is_tile_seen(pos: Vector2i) -> int              # 1 = mai visto
add_corpse(pos: Vector2i, color: Color)
respawn_non_boss_enemies()                      # chiamato da save point; svuota anche _corpses
has_line_of_sight(from: Vector2i, to: Vector2i) -> bool  # pubblico; usato da CrimeSystem e MapRenderer
toggle_lights()                                 # debug — inverte _lights_active e ricomputa FOV
```

`_light_sources` viene popolato in `_spawn_entity()` per ogni entità `kind == "light_source"` letta dal JSON.  
`_on_day_slot_changed(slot)` (connesso a `EventBus.day_slot_changed`) imposta `_lights_active = slot in ["sera","notte"]` e ricomputa il FOV.  
`_ready()` chiama `_on_day_slot_changed(TimeManager.get_slot())` subito dopo la connessione al signal, per inizializzare `_lights_active` dallo stato corrente al momento del load (senza questo, il bool resterebbe `false` e la mappa apparirebbe sempre di giorno al caricamento di un salvataggio notturno).

Il FOV in `_compute_fov()` usa `_cast_fov_from(origin, radius)` (Bresenham + `_is_opaque()`) sia per il player che per ogni luce attiva. `_get_player_fov_radius()` applica `vision_penalty` da `needs_modifiers` (es. −2 da cecità) oltre al modificatore giorno/notte di TimeManager; risultato sempre ≥ 1. `_is_opaque()` controlla `_blocked_tiles` e porte chiuse (`GameBalance.FOV_DOORS_BLOCK_SIGHT`).

### MapData — struttura dati mappa (`scripts/world/MapData.gd`)

Generata da tutti i generator (`DungeonGenerator`, `CityGenerator`, ecc.).

```gdscript
var id: String
var type: String          # "village" | "city" | "building" | "dungeon" | "ruin" | "overworld"
var width, height: int
var walls: Array[Vector2i]
var transitions: Array[Dictionary]   # {position, target_id, target_type, target_position}
var entity_defs: Array[Dictionary]   # {kind, uid, pos:{x,y}, params}
var metadata: Dictionary
var player_start: Vector2i           # spawn default quando si entra in questa mappa (default Vector2i(1,1))
```

### LocationState — `scripts/world/LocationState.gd`

Stato persistito per ogni mappa visitata.

```
dead_entity_uids: Array[String]    # UID nemici/chest morti
entity_positions: Dictionary       # uid → {x,y} per entità che si sono spostate
open_entity_uids: Array[String]    # uid porte aperte
fog_of_war: PackedByteArray        # seen tiles (hex-encoded su disco)
corpse_defs: Array[Dictionary]     # [{x,y,color:[r,g,b,a]}, …]
```

### LocationRegistry — `scripts/world/LocationRegistry.gd`

```gdscript
LocationRegistry.get_state(map_id) -> LocationState
LocationRegistry.set_state(map_id, state)
LocationRegistry.get_or_generate(map_id) -> MapData
LocationRegistry.respawn_non_boss_enemies_in_unloaded_floors(exclude_map_id)
# ↑ chiamato da save point — svuota dead_entity_uids e corpse_defs dei piani non caricati
```

---

## City Builder — Editor Plugin

Plugin Godot (`addons/city_builder/`). Si apre da **Progetto → Strumenti → City Builder…** in una finestra floating.

### File

| File | Ruolo |
|------|-------|
| `plugin.gd` | `EditorPlugin`; registra la voce di menu, crea la `Window` floating |
| `CityBuilderPanel.gd` | UI completa (~1100 righe): palette, canvas, proprietà, salvataggio |
| `CityCanvas.gd` | `Control` minimale che delega `_draw` e `_gui_input` al pannello |

### Encoding tile

```
valore_cella = categoria * 16 + variante   (0–255)
categoria = valore >> 4
variante  = valore & 0xF
```

| ID | Costante | Descrizione | Blocca mov? |
|----|----------|-------------|-------------|
| 0 | `CAT_FLOOR` | Pavimento (10 var) | no |
| 1 | `CAT_WALL_ST` | Muro pietra (10 var) | **sì** |
| 2 | `CAT_WALL_WD` | Muro legno (10 var) | **sì** |
| 3 | `CAT_FENCE` | Staccionata (10 var) | **sì** |
| 4 | `CAT_BARRICADE` | Barricata (10 var) | **sì** |
| 5 | `CAT_PATH` | Sentiero (10 var) | no |
| 6 | `CAT_SOLCO` | Solchi agricoltura (10 var) | no |
| 7 | `CAT_BUCA` | Buca / voragine (10 var) | **sì** |
| 8 | `CAT_ENTITY` | Categoria palette entità (non tile) | — |
| 9 | `CAT_MARKER` | Categoria palette marker (non tile) | — |
| 10–16 | `CAT_DECO_*` | Decorativi estetici (7 cat × 16 var = 112 item) | no |

`BLOCKED_CATS = [1, 2, 3, 4, 7]`

### Entità (`CAT_ENTITY`)

| kind | char | note |
|------|------|------|
| `npc` | `N` giallo-oro | dialogo, quest |
| `save_point` | `Ω` ciano | posizioni in `_save_point_positions` |
| `transition` | `>` arancio | porta verso un'altra mappa |
| `port` | `P` blu | porto, viaggio via mare |
| `door` | `+` marrone | porta apribile, params: locked, key_id |
| `plant` | `♣` verde | pianta, params: blocks_movement |
| `well` | `o` azzurro | pozzo |
| `item` | `?` oro | oggetto sul suolo |
| `light_source` | `*` (colore variante) | sorgente di luce notturna; 8 varianti colore; NON spawna un nodo Entity — viene registrata in `BaseMap._light_sources` |

**8 varianti `light_source`** (stesso `kind`, colore e raggio diversi):

| Label | Colore | Raggio default |
|-------|--------|----------------|
| Torcia | `(1.00, 0.72, 0.10)` | 2 |
| Lanterna | `(1.00, 0.90, 0.60)` | 3 |
| Candela | `(0.95, 0.85, 0.50)` | 1 |
| Braciere | `(1.00, 0.52, 0.10)` | 4 |
| Fiamma Bianca | `(1.00, 0.95, 0.90)` | 3 |
| Luce Magica | `(0.38, 0.68, 1.00)` | 3 |
| Luce Verde | `(0.28, 1.00, 0.48)` | 3 |
| Luce Viola | `(0.75, 0.28, 1.00)` | 3 |

Le sorgenti di luce sono visibili solo di notte (`sera`/`notte`) — di giorno il glyph `*` non viene renderizzato.  
Il colore e il raggio vengono iniettati nei `params` al momento del piazzamento (`CityBuilderPanel._place_entity()`):
```jsonc
{ "kind": "light_source", "params": { "color": [r, g, b], "radius": 3 } }
```

**Preview notturna nel City Builder**: pulsante "🕯 Luci notte" nel pannello palette.  
Attiva un overlay nero per tile con gradiente (0.0 al centro luce → 0.85 fuori raggio).  
Usa LOS Bresenham (`_preview_has_los()`) che rispetta `BLOCKED_CATS` (muri, staccionate, buche).  
`NPC`, `enemy`, `guard` (`NIGHT_HIDDEN_KINDS`) diventano invisibili se overlay ≥ 0.5.

### Marker editor-only (`CAT_MARKER`) — invisibili in gioco

| kind | char | note |
|------|------|------|
| `spawn_point` | `S` verde | → `MapData.player_start` |
| `event_trigger` | `E` viola | ignorato da CityGenerator (futuro) |
| `exit` | `X` ciano | → `MapData.add_transition()` verso overworld |

### Formato JSON salvato (`data/cities/*.json`)

```jsonc
{
  "id": "villaggio_nord",
  "name": "Villaggio del Nord",
  "type": "village",           // village | city | building | dungeon | ruin
  "floors": [
    {
      "label": "Piano Terra",
      "width": 40, "height": 30,
      "tiles": [[...], ...],   // [y][x] = cat*16+var
      "entities": [{ "kind": "npc", "x": 5, "y": 8, "uid": "npc_5_8", "params": {...} }]
    },
    { "label": "Primo Piano", ... }
  ]
}
```

Campi opzionali a livello city (Fase 8):
```jsonc
{
  "signoria": "signoria_almerici",          // ID signoria governante; setta GameState.current_location_faction_id
  "corporazioni_presenti": ["arte_ferri", "mano_campi"]  // fazioni attive in questo insediamento
}
```
Entrambi letti da `CityGenerator._from_json()` → `MapData.metadata["signoria"]` e `MapData.metadata["corporazioni_presenti"]`.

Formato legacy (piatto `tiles`/`entities` senza `floors`) supportato in lettura da `CityGenerator`.

### Multi-piano nel builder

- Riga di navigazione sotto l'header: `◀ Piano N/Tot — Label ▶  + Piano  🗑`
- Ogni piano ha dimensioni proprie (W/H spinbox applicano al piano corrente)
- `_save_current_floor()` / `_load_floor(idx)` sincronizzano stato live ↔ `_floors[i]`

---

## CityGenerator — `scripts/world/generators/CityGenerator.gd`

```gdscript
CityGenerator.generate({"id": "city_id", "floor": 0}) -> MapData
```

- Legge `res://data/cities/{id}.json`
- Supporta formato multi-piano (`floors` array) e legacy flat
- Tile bloccate: `(valore >> 4) in [1,2,3,4,7]` → `data.walls`
- `spawn_point` → `data.player_start`
- `exit` o `transition` → `data.add_transition(...)`
- `event_trigger` → ignorato (solo editor)
- Tutto il resto → `data.add_entity(kind, uid, pos, params)`
- `signoria` → `data.metadata["signoria"]` — ID signoria (stringa) o assente
- `corporazioni_presenti` → `data.metadata["corporazioni_presenti"]` — Array di faction_id

Registrato in `LocationRegistry` come tipo `"city"`.

---

## Save / Load

### Flusso salvataggio

```
SaveManager.save_game()
  └─ WorldSaveManager.save_world(world_name)      # serializza LocationRegistry
  └─ _save_character(world_name, char_name)
       └─ current_map.save_location_state()       # flush mappa corrente prima di serializzare
       └─ scrive {level, xp, stats, inventory, position, total_minutes, …} in user://saves/<world>/<char>.json
```

### Flusso save point (Player.gd `_use_save_point`)

```
map.respawn_non_boss_enemies()                              # 1. respawn + clear corpses mappa corrente
LocationRegistry.respawn_non_boss_enemies_in_unloaded_floors(...)  # 2. clear altri piani
HP/MP/stamina ripristinati
SaveManager.save_game()                                     # 3. salva
EventBus.save_point_used.emit()
```

### Flusso caricamento

```
SaveManager.load_game(world_name, char_name)
  └─ WorldSaveManager.load_world(world_name)    # ripristina LocationRegistry
  └─ _load_character(…)                         # ripristina GameState, incluso total_minutes
→ WorldManager.change_map(GameState.current_map_id, GameState.player_position)
     └─ BaseMap._ready() → _on_day_slot_changed(TimeManager.get_slot())  # lights init post-load
```

**Nuova partita in mondo esistente** — `Main._start_new_game()` legge `WorldSaveManager.get_world_max_minutes(world_name)` e calcola `start_minutes = (giorno_max + 1) * 1440 + 480`, passandolo a `_reset_game_state()`. Ogni nuovo personaggio parte alle 08:00 del giorno successivo al massimo tra tutti i personaggi salvati in quel mondo.

**Nuova partita in mondo nuovo** — `has_world` = false (nessun `world.json`), quindi `start_minutes = 480` (08:00 del giorno 1) e viene chiamato `generate_new_world`.

**`WorldSaveManager.save_world()`** legge i timestamp esistenti via `_read_character_timestamps()`, aggiorna l'entry del personaggio corrente (`GameState.character_name → GameState.total_minutes`) e scrive il dizionario `character_timestamps` nel meta. Viene chiamato solo da `save_game()` (save point esplicito) — mai al semplice ritorno al menù principale.

**`WorldSaveManager._read_character_timestamps(world_name) -> Dictionary`** — helper interno; legge `meta.character_timestamps` dal `world.json` senza caricare il resto. Restituisce `{}` se il file non esiste o il campo manca.

**`WorldSaveManager.get_world_max_minutes(world_name) -> int`** — restituisce il massimo tra tutti i valori in `character_timestamps`. Backward compat: se il campo è assente, legge il vecchio scalare `world_max_minutes`. Restituisce 0 se non c'è nulla (mondo mai salvato).

---

## Entità

### Gerarchia

```
Entity (scripts/entities/Entity.gd)           ← Node2D, classe base
  ├── Enemy       (scripts/entities/Enemy.gd)
  ├── Player      (scripts/entities/Player.gd)
  ├── Ally        (scripts/entities/Ally.gd)
  ├── NPC         (scripts/entities/NPC.gd)
  ├── Guard       (scripts/entities/Guard.gd)   # estende Enemy; is_guard=true; die() senza XP/loot/rep
  ├── Door        (scripts/entities/Door.gd)
  ├── Chest       (scripts/entities/Chest.gd)
  ├── PostStation (scripts/entities/PostStation.gd)   # ⚑ giallo, cura HP, iniettata da WorldState
  └── Ambulatorio (scripts/entities/Ambulatorio.gd)   # + rosso, cura HP, iniettata da WorldState
```

### Entity — campi rilevanti

```gdscript
grid_position: Vector2i
hp, max_hp: int
attack: int        # danno base (player: da player_stats + equipment)
defense: int       # riduzione danno (player: da player_stats + equipment)
dex: int           # stat destrezza (player: da effective_attributes.dex)
accuracy: int      # bonus flat all'accuratezza (sommato pesato in _calc_hit)
evasion: int       # bonus flat alla schivata (sommato pesato in _calc_hit)
level: int
is_dead: bool
faction: String          # "player" | "enemy" | "neutral"
entity_char: String      # carattere ASCII
entity_color: Color      # colore originale
display_name: String

take_damage(amount)      # chiama die() se hp <= 0
die()                    # imposta is_dead=true, queue_free()
_setup_visual(char, col) # crea Label figlio con il carattere ASCII
```

### NPC — campi extra

```gdscript
npc_id: String
primary_faction_id: String    # da "faction_id" in entity params; fallback a GameState.current_location_faction_id se vuoto
secondary_faction_ids: Array[String]
linked_quest_id: String
black_market: bool            # richiede tsn_black_market passive flag per interagire
safe_house: bool              # registra WorldState.register_safe_house() al primo incontro
faction_action_id: String     # "deposit_map" | "build_post_station" | "open_ambulatorio" | "reduce_bounty"
is_guard_npc: bool            # NPC con ruolo guardia (city builder: is_guard)
gender: String                # "" | "m" | "f"
is_child: bool
```

`interact()` applica filtro sociale su `primary_faction_id`: stato `enemy_sworn` → emette `Notification.faction_access_denied()` e blocca il dialogo. Stato `hostile` consente il dialogo (variazioni tono future).

Se `faction_action_id != ""` → chiama `FactionActionsService` via `get_node_or_null("/root/FactionActionsService")` e torna (non procede col dialogo).

### Door — campi extra

```gdscript
door_uid: String
is_open: bool
faction_requirement: Dictionary   # {faction_id: String, min_rep: int, min_rank: int}
                                   # min_rep = 0 → nessun check rep; min_rank = -1 → nessun check rango
                                   # min_rank = 0 → qualsiasi membro (get_rank() >= 0)
```

`interact()` chiama `_check_faction_access()`: se fallisce emette `Notification.faction_access_denied(fname)`.  
Impostato nel CityBuilder tramite i campi `faction_req_fid`, `req_min_rep` (0–100), `req_min_rank` (-1 a 5).

### Enemy — campi extra

```gdscript
enemy_data_id: String   # chiave in EnemyRegistry
affixes: Array          # lista affix id applicati
is_boss: bool
xp_reward: int
detection_range: int
```

`Enemy.die()` registra il cadavere sulla mappa (`map.add_corpse`) prima di `queue_free()`.

### Cadaveri

Quando un Enemy muore: `BaseMap.add_corpse(pos, entity_color.darkened(0.5))`.  
Visualizzati come `_` in `MapRenderer._draw_corpses()` con supporto FOV.  
Persistono in `LocationState.corpse_defs`. Vengono azzerati al save point.

---

## Combattimento

### TurnManager

```gdscript
TurnManager.is_active: bool
TurnManager.is_player_turn: bool
TurnManager.activate(enemies)        # avvia combattimento
TurnManager.deactivate()             # fine combattimento (tutti i nemici morti)
TurnManager.on_player_action_done()  # scatena turni alleati + nemici
TurnManager.unregister_enemy(enemy)  # rimosso da die()
```

### Player — integrazione Time System

```gdscript
enum Action { MOVE = 0, ATTACK = 1, USE_ITEM = 2, INTERACT = 3, WAIT = 4 }
var _last_action: int = Action.MOVE

func _action_done(override_cost: int = -1) -> void:
    # Legge map.map_type, chiama TimeManager.advance(cost) PRIMA di TurnManager.on_player_action_done()
    # cost = override_cost se >= 0, altrimenti TimeManager.get_action_cost(map_type, _last_action)
    # action_cost_mult da needs_modifiers applicato al cost finale (FASE 2)
    # Se _last_action == ATTACK: NeedsManager.consume({"exhaustion": 0.1}) — fatica attacco (FASE 2)

func _get_move_cost_overworld() -> int:
    # ceili(240.0 * terrain_mult * mount_mult) — terrain/mount = 1.0 placeholder
```

`_last_action` è settato immediatamente prima di ogni `_action_done()`:
- Movimento (non-overworld): `Action.MOVE` → costo da `get_action_cost`
- Movimento overworld: `Action.MOVE` → `_action_done(_get_move_cost_overworld())`
- Attacco nemico / NPC: `Action.ATTACK`
- Abilità di classe (anche con targeting/menu): `Action.ATTACK`
- Interazione NPC / loot cadavere: `Action.INTERACT`
- Fuga (tutte le branch): `Action.MOVE`

### ActionBar — integrazione Time System (HUD v2)

Wait gestito in `ActionBar._process()` (threshold 0.4s):
- **Tap R** (< 0.4s): `_on_quick_wait()` → `TimeManager.advance(get_action_cost(map_type, 4))` + `TurnManager.on_player_action_done()`
- **Hold R** (≥ 0.4s): `_open_wait_screen()` → `get_node_or_null("/root/Main/WaitScreen").show()`
- `set_combat_mode(bool)`: toggle `_in_combat` + visibilità pulsante Flee (F)

### WaitScreen — `scenes/ui/WaitScreen.tscn` / `scripts/ui/WaitScreen.gd`

`CanvasLayer` layer=10 (sopra HUD). UI costruita a codice in `_ready()`. Aperta da `ActionBar` su hold R in esplorazione.

```gdscript
signal wait_completed           # emesso alla chiusura (sia conferma che annulla)
const WAIT_TICK_DELAY: float = 0.08   # secondi per ora simulata
const MAX_WAIT_HOURS:  int   = 8

func open() -> void             # apre la schermata; _start_minutes = GameState.total_minutes
func _on_wait_confirmed()       # disabilita input, avvia animazione
func _run_wait_animation()      # await loop: advance(60) per ora, aggiorna slider + NowLabel
func _finish()                  # Notification.wait_finished() + TurnManager.on_player_action_done() + hide() + emit wait_completed
func _on_cancel_pressed()       # solo se not _animating → hide() + emit wait_completed
```

**Fase selezione**: FromLabel "Da: [ora]", ToLabel "A: [ora target]", slider 1–8 ore, HoursLabel.  
**Fase animazione**: slider scorre da target→0, NowLabel "Ora: [ora corrente]" aggiornato ad ogni passo.  
ESC chiude durante la selezione (intercettato in `_unhandled_input`). Annulla disabilitato durante animazione.

---

## Combattimento — flusso completo

### Flusso attacco

```
CombatManager.attack(attacker, defender)
  └─ _calc_hit(attacker, defender) → {chance, is_dodge}
  └─ se mancato/schivato: combat_log + return
  └─ crea DamageContext; base_damage = attacker.attack
  └─ DamagePipeline.execute(ctx)
       ├─ ClassRuntime.on_before_player_attack(ctx)  [hook classi]
       ├─ StatusEffectManager: applica atk_mult effetti nemico se nemico attacca
       ├─ StatusEffectManager: applica dmg_taken_mult effetti difensore
       ├─ FactionEffects.get_attack_mult(defender)   [hook fazione]
       ├─ calcolo danno finale (vedi formula)
       ├─ guardie: cap danno a CRIME_GUARD_MIN_HP
       └─ ctx.defender.take_damage(final_damage)
```

### `DamageContext` — campi (`scripts/combat/DamageContext.gd`)

```gdscript
attacker:          Node    # entità attaccante
defender:          Node    # entità difensore
base_damage:       int     # = attacker.attack al momento del call
flat_bonus:        int     # bonus piatto (hook classi, default 0)
attack_multiplier: float   # moltiplicatore danno in uscita (default 1.0)
target_multiplier: float   # moltiplicatore danno ricevuto (default 1.0)
defense_bonus:     int     # bonus difesa temporaneo del difensore (default 0)
ignore_defense:    bool    # bypassa eff_def (default false)
damage_type:       String  # "physical" | "magic" | "pure"
tags:              Array   # tag extra per hook
min_damage:        int     # override al DAMAGE_MIN (default 1)
cancelled:         bool    # hook ha annullato l'attacco
instant_kill:      bool    # porta HP a 0 ignorando tutto
final_damage:      int     # valorizzato da pipeline, usato poi da take_damage
```

### Formula danno (`DamagePipeline`)

```
lf       = BalanceCombat.level_factor(attacker.level)   # = 2*level/5 + 2.0
out_mult = BalanceCombat.output_multiplier(attacker.level)

eff_def  = max(1.0, defender.defense + ctx.defense_bonus)
raw      = lf * (base_damage + flat_bonus) * attack_multiplier * target_multiplier / eff_def / DAMAGE_K
final    = max(DAMAGE_MIN, floor(raw * out_mult))
```

**Nota critica**: `max(1, eff_def)` — `defense=0` e `defense=1` producono lo stesso danno. Tenere `def_base` ≤ 2 nei nemici e usare `def_growth` per la progressione.

### `_calc_hit()` — accuratezza (`CombatManager`)

```gdscript
# Attaccante = player
match combat_type:  # letto da ClassRegistry.get_class_data(current_class)["combat_type"]
    "melee":  hit_stat = (effective_attributes["str"] + effective_attributes["dex"]) / 2.0
    "ranged": hit_stat = effective_attributes["dex"]
    "magic":  hit_stat = (effective_attributes["int"] + effective_attributes["wil"]) / 2.0
dodge_stat = defender.dex

# Attaccante = nemico
hit_stat   = attacker.dex
dodge_stat = effective_attributes["dex"]   # sempre dex del player

eff_hit   = hit_stat   + attacker.accuracy * BalanceCombat.accuracy_multiplier(attacker.dex)
eff_dodge = dodge_stat + defender.evasion  * BalanceCombat.accuracy_multiplier(defender.dex)

hit_chance = clamp(BASE_HIT_CHANCE + (eff_hit - eff_dodge) * ACCURACY_K, 0.10, 0.95)
is_dodge   = (eff_dodge > eff_hit)   # determina se il log dice "schivato" vs "mancato"
```

### Hook punti in DamagePipeline

| Quando | Campo modificato | Chi lo usa ora |
|--------|-----------------|----------------|
| Player attacca | `ctx.attack_multiplier *= mult` | FactionEffects, ClassRuntime |
| Nemico attacca player | `ctx.target_multiplier *= mult` | StatusEffectManager (dmg_taken_mult) |
| Qualsiasi | `ctx.flat_bonus += n` | ClassRuntime (ability bonus) |
| Qualsiasi | `ctx.defense_bonus += n` | ClassRuntime (Sentinella) |
| Qualsiasi | `ctx.cancelled = true` | ClassRuntime (schivata speciale) |
| Qualsiasi | `ctx.ignore_defense = true` | ClassRuntime (attacco puro) |

**Per i bisogni (FASE 2 — implementato)**: `atk_mult` da `needs_modifiers` applicato dopo FactionEffects su `attack_multiplier` (player attacca); `dmg_taken_mult` applicato su `target_multiplier` (player difende). Dopo `take_damage()`: se `final_damage * 10 > max_hp` → `NeedsManager.consume({"exhaustion": 0.2})`.

### Bilanciamento Combattimento

#### Costanti — `BalanceCombat` (`scripts/core/game_balance/BalanceCombat.gd`)

```gdscript
DAMAGE_K: float = 5.0
DAMAGE_MIN: int = 1
BASE_HIT_CHANCE: float = 0.75
ACCURACY_K: float = 0.02
MIN_HIT_CHANCE: float = 0.10
MAX_HIT_CHANCE: float = 0.95

level_factor(level) -> float           # = 2*level/5 + 2.0  (lf(1)=2.4)
output_multiplier(level) -> float      # scaling out danno per livello alto
accuracy_multiplier(dex) -> float      # peso dell'accuracy/evasion in base alla dex
```

#### Formule CombatSimulator (stima teorica)

```
lf          = level_factor(level)
hit_chance  = clamp(0.75 + (hit_stat - e_dex) * 0.02, 0.10, 0.95)
p_dmg       = max(1, floor(lf * p_atk / max(1.0, e_def) / DAMAGE_K))
e_hp_scaled = round(hp_base * lf / lf(1))
TTK         = ceil(e_hp_scaled / (hit_chance * p_dmg))
```

#### Target TTK per ruolo

| Ruolo | TTK min | TTK max |
|-------|---------|---------|
| swarm | 1 | 3 |
| skirmisher | 2 | 5 |
| soldier | 3 | 7 |
| glass_cannon | 2 | 5 |
| brute | 4 | 10 |
| tank | 5 | 12 |
| controller | 3 | 8 |
| assassin | 2 | 5 |
| elite | 6 | 12 |
| boss | 8 | 20 |

Testato a `zone_min_level`, profili primari: `melee_bruiser` e `caster_burst`.  
Eseguire `CombatSimulator.run_validation()` dal pulsante TTK Sim nel DebugScreen.

#### Profili classe (ClassCombatProfile — `scripts/tools/ClassCombatProfile.gd`)

| Profilo | atk_l1 | atk_growth | dex_l1 | dex_growth | tipo |
|---------|--------|-----------|--------|-----------|------|
| melee_bruiser | 6 | 0.45 | 5 | 0.04 | melee |
| caster_burst | 7 | 0.50 | 4 | 0.04 | magic |
| melee_tank | 4 | 0.30 | 3 | 0.02 | melee |
| evasion_based | 5 | 0.42 | 9 | 0.14 | melee |

---

## Dati Nemici — `data/enemies/tierN/*.json`

```jsonc
{
  "schema_version": 1,
  "id": "goblin",
  "name": "Goblin",
  "char": "g",
  "color": [r, g, b, 1.0],
  "family": "humanoid",   // humanoid | beast | undead | construct | dragon | demon | aberration
  "role": "skirmisher",   // vedi tabella TTK sopra
  "tier": 1,              // 1–6
  "tags": ["melee"],      // melee | magic | ranged | flying | large | slow | undead
  "biomes": ["cave"],
  "hp_base": 7,
  "atk_base": 3, "def_base": 0, "dex_base": 5,
  "atk_growth": 0.15, "def_growth": 0.05,
  "xp_reward": 15,
  "pressure_cost": 6,     // budget stanza
  "spawn_weight": 100,    // probabilità relativa spawn
  "min_floor": 1, "max_floor": 8,
  "zone_min_level": 1, "zone_max_level": 10,
  "detection": 5,
  "resistances": {},
  "abilities": [],
  "loot_profile": "humanoid_low"
}
```

30 nemici totali, organizzati in `data/enemies/tier1/` … `data/enemies/tier6/` (5 nemici per tier).  
`EnemyRegistry` scansiona ricorsivamente tutte le sottocartelle.  
Il campo `name` nel JSON è il fallback grezzo; a display usare sempre `EnemyRegistry.get_display_name(id)` (chiave `ENEMY_<ID_UPPER>_NAME`).  
Calibrazione TTK verificata con `CombatSimulator.run_validation()`.  
**`rep_on_kill` è popolato su tutti e 30 i nemici** (Fase 16): fuorilegge/non_morti/bestie −2, demoni/dragon_whelp/archlich −3, ancient_dragon −5, aberrazioni/costrutti −1.

---

## Rendering — `scripts/world/MapRenderer.gd`

- `z_index = -5` — disegna sotto i nodi Label delle entità (z=0)
- Trigger redraw: `enemy_died`, `player_moved`, `map_changed`, `turn_ended`, `day_slot_changed`
- `FOV_MEMORY_ALPHA`: moltiplicatore colore per tile viste ma fuori FOV (solo modalità dungeon)

### Sprite rendering (dungeon) + AUTOTILE

- Config editabile: `assets/sprites/dungeon/sprite_map.json` → `{tiles, entities, autotile}`. `_load_sprite_map()`; filtro `TEXTURE_FILTER_NEAREST`. Chiave assente → default (`tile_<cat>_<var>.png` / `entity_<key>.png` / `<mat>_autotile.png`); valore `""` → niente sprite (fallback ASCII / tile singolo).
- **Layer base** (`_draw` per cella): `bcat = bv>>4` → voragine (cat 7), pavimenti (cat 0, `_FLOOR_MAT`), muri (cat 1-2, `_WALL_MAT`) usano `_autotile_sprite(map,pos,mat,cls)`; tutto il resto (sentiero 5/solco 6/staccionata 3/barricata 4) = `_tile_sprite(bv)` singolo. Se l'autotile ritorna null → fallback `_tile_sprite`.
- **Overlay**: acqua (cat 13) / vegetazione (cat 10) = autotile; detriti/ossa/cenere/cristalli = tile singolo.
- **Autotile 16-tile** (`_autotile_sprite`): 4 lati ortogonali; lato "aperto" = vicino NON della stessa CLASSE (`_is_class`) → rim. Combinazione → idx 1..16 (sheet 4×4); idx 16 "pieno" → variante deterministica (`_cell_hash % _mat_fill_count`) dalle righe extra (riga 5 = +4 varianti). Sheet = 4 col × N righe (64×80 = 4×5), affettata lazy in `_build_autotile` → AtlasTexture cache in `_autotile[mat]`.
- **CLASSE vs sheet**: la membership (`_is_class`) è per *classe* (`wall` = base cat 1 **O** 2; `floor` = base cat 0; `chasm`/`water`/`vine` = cat 7/13/10) così muri/pavimenti di tipo diverso formano un'unica massa **senza rim**; la *sheet* (`mat`, da `_WALL_MAT`/`_FLOOR_MAT`) è invece per tipo specifico. OOB: `wall`→muro (la massa prosegue oltre il bordo), altre classi→non-materiale (orlo al margine). La roccia profonda è muro (cat 1/2: `BasePainter` riempie tutto a muro e scava) → i muri di confine hanno bordo corretto verso il pavimento.

### Modalità rendering

| Contesto | Modalità | Comportamento |
|----------|----------|---------------|
| `dungeon` | **FOV a gradiente** (come città) | Layout già visibile (cull `_renderable`: pavimenti + 1-ring muri + voragini; roccia profonda = nera); buio = gradiente liscio dalle luci; tile viste fuori FOV = `_GRAD_MEMORY` (piatto); entità visibili solo se tile in FOV corrente |
| `village`/`city` di giorno | **Tutto visibile** | Tile tutte al colore pieno; entità sempre visibili |
| `village`/`city` di notte (`_lights_active`) | **Night overlay** | **Tutti i tile sempre visibili** (nessun FOV/seen skip) + gradiente nero; entità mobili nascoste in zone buie (overlay ≥ 0.5) |

### Gradiente del buio (dungeon + città notte) — LISCIO

`_fill_overlay(map, overlay, origin, radius)`: per ogni tile con LOS da `origin`,
`alpha = _GRAD_MAX_DARK · (dist/radius)^_GRAD_EXP` (default **0.97** e **2.6**): centro luminoso,
bordo che precipita nel buio (FOV "aggressivo" alle distanze estreme — tunabile dai due const).
Sorgenti: player (`GameBalance.FOV_RADIUS`) + ogni `_light_source`; più sorgenti → si prende il minimo alpha (unione aloni).
Nei dungeon, le tile **viste ma fuori FOV** vengono poi forzate a `_GRAD_MEMORY` (0.82, piatto).
**Disegno liscio**: NON più un `draw_rect` a tinta unita per cella (faceva banding "a scalini"); ogni cella
è un **quad** (`_draw_gradient_cell`) con alpha interpolato ai 4 vertici (`_vov` = media delle ≤4 celle
adiacenti, default `_GRAD_DEFAULT`); i vertici condivisi danno continuità C0 → gradiente radiale vero.

**Sorgenti di luce dungeon (torce)**: `FloorGenerator._place_torches` (DOPO il popolamento di `data.walls`,
altrimenti 0 candidati) piazza 1-2 torce sui muri perimetrali per stanza (20% nessuna) → `data.add_entity("torch", …, {radius:4, color})`
→ `BaseMap._spawn_entity` le registra in `_light_sources`; lo sprite `entity_torch` è disegnato sopra da MapRenderer.

Il `has_line_of_sight()` di BaseMap viene chiamato per ogni tile in ogni raggio → stesso algoritmo usato dal FOV di gioco, muri e porte bloccano la luce.

### Entità in night overlay mode

| Tipo | Comportamento |
|------|---------------|
| `NPC`, `Enemy` (incluse Guard), `Ally` | `visible = false` se overlay ≥ 0.5 (oscurità totale) |
| `Door`, `Chest`, `PostStation`, `Ambulatorio` | Sempre visibili; `modulate` scurito proporzionalmente all'overlay |
| Sorgenti luce (`*`) | Disegnate in `_draw()` sul layer superiore, sempre al colore pieno |

`modulate` viene resettato a `Color.WHITE` al cambio modalità per evitare stale values.

### Ordine di rendering in `_draw()`

1. Background rect
2. Tile floor/wall (colore pieno)
3. Per-tile overlay rect `Color(0,0,0, alpha)` (solo night overlay mode)
4. `_draw_corpses()` — `_` con colore dimmed da overlay o FOV_MEMORY_ALPHA
5. `_draw_entities()` — visibilità e modulate per ogni entità
6. Glyph `*` sorgenti di luce (sopra tutto, mai overlaid)

---

## EventBus — signal chiave (`scripts/core/EventBus.gd`)

```gdscript
player_moved(pos: Vector2i)
map_changed(map_id: String)
turn_ended
combat_started / combat_ended
player_turn_started
enemy_died(entity: Entity)
player_stats_changed
save_point_used
damage_dealt(amount, source) / damage_taken(amount)
combat_log(text: String)
notification_shown(notif: Notification)

# Time System
time_advanced(minutes: int)          # emesso da TimeManager.advance() ad ogni avanzamento
day_changed(abs_day: int)            # emesso quando total_minutes supera un multiplo di 1440
day_slot_changed(slot: String)       # emesso al cambio slot interno ("alba","mattina","pomeriggio","sera","notte")
                                     # ↳ BaseMap._on_day_slot_changed() → aggiorna _lights_active + ricomputa FOV
                                     # ↳ MapRenderer._on_redraw_needed() → queue_redraw()
world_ticked(ticks: int, tick_size: int)  # emesso per avanzamenti ≥ 30 min; usato da WorldActor (futuro)

# Bisogni (FASE 1)
needs_changed                              # emesso da NeedsManager.tick() ad ogni aggiornamento
player_took_needs_damage(source: String, amount: int)  # fame/sete/malattia → Player.take_damage()
player_collapsed                           # esaurimento 100 → collasso; Main gestisce fade + penalità HP

# Overworld (Fase 0)
weather_changed(new_weather: int)          # 0–3 (Sereno/Pioggia/Tempesta/Neve) — emesso da WeatherManager
season_changed(new_season: int)            # 0–3 (Primavera/Estate/Autunno/Inverno) — emesso da TimeManager.advance()
ecoregion_changed(from_eco, to_eco)        # quando il player cambia ecoregione sull'overworld
signoria_changed(from_id, to_id)           # attraversamento confine signoria
chunk_loaded(cx, cy) / chunk_unloaded(cx, cy)  # ChunkStreamingSystem (Fase 2)
location_revealed(location_id)             # ProximityRevealSystem (Fase 5)
mount_acquired/mount_parked/mount_retrieved
gabella_paid(signoria_id, amount)          # Fase 9
carovana_event(event_type, data)           # Fase 7 — encounter|destination|weather_stop|...

# Fazioni (Fase 2–4)
faction_rep_changed(faction_id: String, old_val: int, new_val: int)
faction_state_changed(faction_id: String, old_state: String, new_state: String)
faction_supporter_gained(faction_id: String)   # rep attraversa +50 salendo
faction_supporter_lost(faction_id: String)     # rep attraversa +50 scendendo
faction_joined(faction_id: String)
faction_left(faction_id: String)
faction_world_action_completed(action: String, details: Dictionary)  # emesso da FactionActionsService
tax_collected(faction_id, amount) / tax_warning(faction_id) / tax_expelled(faction_id)
toggle_faction_screen()   # apre/chiude FactionScreen; emesso da PauseMenu.faction_screen_requested o tasto G
```

### Notification — tipi disponibili

```gdscript
Notification.faction_state(msg)           # giallo — cambio stato rep
Notification.faction_supporter_gained(msg)
Notification.faction_supporter_lost(msg)
Notification.faction_access_denied(fname) # rosso Color(0.9, 0.3, 0.25) — accesso negato
Notification.faction_action(msg)          # ciano Color(0.4, 0.85, 0.95) — azione faction world (F11+)
Notification.faction_rep_delta(name, delta) # verde/rosso — Δrep ≥5 senza cambio stato; durata 2s
Notification.wait_finished(hours, new_time) # azzurro — fine attesa; "Hai aspettato {hours} ore. {time}."
Notification.warning(msg)                 # arancio — warning generico
Notification.crime_committed()            # rosso — crimine commesso
Notification.player_arrested(fine)        # rosso — arrestato, mostra multa
Notification.crime_cleared()             # ciano — mandato cancellato
Notification.crime_safe_house()          # ciano — rifugio sicuro, mandato cancellato
```

### `data/factions/relations.json` — matrice laterale (Fase 16 completata)

Matrice **non simmetrica** faction_id → {faction_id → int}. Valori assenti = 0. Le relazioni Signorie (10 blocchi) e quelle civili principali (Milizia, Tavola, Fuorilegge) sono state completate nella Fase 16 con:
- Fazioni nemiche ↔ fazioni civili: `bestie`, `non_morti`, `demoni`, `cattedra_canone` (relazioni teologiche)
- Cross-corporazioni: `corrieri_sigillo ↔ compagnia_ponti`, `corporazione_camere ↔ milizia/banco`
- Fazioni bestie: `compagnia_bestie ↔ cacciatori_rogna`
- Natura: `mano_campi → natura`

Soglia propagazione laterale: `|rel_val| >= 20` (costante `LATERAL_THRESHOLD` in `FactionReputation.gd`).

### Schema JSON nemici — campi fazione

```jsonc
{
  "family": "humanoid",           // family biologica (non cambia)
  "faction_id": "fuorilegge",     // fazione nel sistema rep (può differire dalla family)
  "rep_on_kill": -2,              // delta diretto su faction_id al kill (default: 0); tutti e 30 i nemici popolati
  "rep_on_kill_targets": [        // effetti indiretti su altre fazioni al kill
    { "faction_id": "milizia_campane", "amount": 1 }
  ]
}
```

### Schema JSON quest — reward fazione

```jsonc
{
  "rewards": {
    "xp": 100,
    "join_faction": "corporazione_camere",  // chiama FactionMembership.join_faction()
    "faction_rep": [
      { "faction_id": "corporazione_camere", "amount": 10 }
    ]
  }
}
```

Quest senza objectives: se `"objectives": []` con `completion_mode: "turn_in"`, viene segnata ready subito al `start_quest()` (così richiede un secondo dialogo NPC per completarla).

### Schema JSON fazione joinabile — segno di riconoscimento

```jsonc
{
  "recognition_item_id": "patente_condotta",  // item_id da `data/items/factions/`
  "recognition_slot": "neck"                  // slot di GameState.equipped da controllare
}
```

Item segno (`data/items/factions/`): `loot_weight: 0` (non droppabile), `faction_sign: true`, `faction_id: <fazione>`. Item neutro senza `base_stats`.

`FactionMembership.wears_recognition_sign(id)` → `true` se membro E item corretto equipaggiato; se `recognition_item_id` è null → sempre `true`.

### Pattern passiva scalabile per rango (modello: `bestiari_della_rogna`)

`FactionEffects._apply_<passive>(rank)` è chiamata sia al join che ad ogni `advance_rank()`. Imposta sempre tutti i flag del rango corrente cancellando quelli dei ranghi superiori non ancora raggiunti. Questo garantisce che `GameState.faction_passive_flags` sia sempre consistente senza bisogno di confrontare il rank precedente.

**Convenzione flag** per fazione `<id>`:
- `<id>_flag_base: bool` — attivo dal rank 0
- `<id>_dmg_bonus_pct: int` — percentuale bonus danni
- `<id>_dmg_max_tier: int` — tier massimo nemico su cui si applica il bonus
- `<id>_improved_rewards: bool` — migliora qualità loot (via `quality_bias_bonus: 1` nel ctx LootResolver)
- `<id>_advanced_id: bool` — flag per identificazione avanzata (hook visivo futuro)

**Hook DamagePipeline** (`DamagePipeline.gd`): `FactionEffects.get_attack_mult(defender)` è chiamato prima del calcolo danno quando `player_attacks`. Legge `enemy_data_id` dal defender (via `Object.get()`), verifica il tier dal registro e restituisce il moltiplicatore.

**Hook LootResolver** (`LootResolver.gd`): il contesto può contenere `quality_bias_bonus: int`; viene sommato al `quality_bias` dei parametri della loot table. Impostato da `Enemy._generate_loot()` quando `rogna_improved_rewards` è attivo e il nemico è tier ≤ 2.

### WorldState — API world-persistent (`scripts/core/WorldState.gd`)

```gdscript
# 11.1 — Mappe dungeon depositate (collegio_cartografi)
WorldState.register_dungeon_map(map_id: String, floor_n: int)  # salva in registered_dungeon_maps
WorldState.has_registered_map(map_id: String) -> bool
WorldState.get_registered_map(map_id: String) -> Dictionary    # {floor_n, ...}
# Effetto: in BaseMap.populate(), se has_registered_map(map_id) → _seen_tiles.fill(1) (FOV bypass)

# 11.2 — Stazioni di posta (compagnia_ponti)
const POST_STATION_MIN_DIST: int = 30
WorldState.add_post_station(map_id: String, pos: Vector2i) -> bool  # false se troppo vicino
WorldState.get_post_stations_for_map(map_id: String) -> Array       # Array di {pos: {x,y}}
WorldState.has_post_station_near(map_id: String, pos: Vector2i, radius: int) -> bool

# 11.3 — Servizi convenzionati (congregazione_officine)
WorldState.open_service(location_id: String, service_type: String, data: Dictionary) -> bool
WorldState.has_service(location_id: String, service_type: String) -> bool
WorldState.get_service(location_id: String, service_type: String) -> Dictionary

# 11.4 — Safe house (tavola_senza_nome)
WorldState.register_safe_house(map_id: String, pos: Vector2i)  # emette Notification.faction_action()
WorldState.get_safe_houses_for_map(map_id: String) -> Array
WorldState.is_safe_house_location(map_id: String) -> bool
```

Tutto serializzato in `world.json` da `WorldSaveManager`. Le entity WorldState-derived (stazioni, ambulatori) vengono iniettate in `BaseMap._inject_world_persistent_entities()` chiamata al termine di `populate()`.

### FactionActionsService — azioni faction world (`scripts/core/FactionActionsService.gd`)

```gdscript
const MAP_DEPOSIT_GOLD_PER_FLOOR: int = 50
const POST_STATION_BUILD_COST:    int = 100
const AMBULATORIO_OPEN_COST:      int = 200

FactionActionsService.try_deposit_map() -> bool       # check carto_map_sellable; solo dungeon; reward oro
FactionActionsService.try_build_post_station() -> bool # check ponti_speed_bonus; 100g; distanza 30 tiles
FactionActionsService.try_open_ambulatorio() -> bool   # check officine_advanced_care; 200g; city/village
FactionActionsService.try_reduce_bounty_tsn() -> bool  # check tsn_bounty_reduction + 200g → CrimeSystem.clear_crime(city_id)
```

Trigger doppio: `Main._unhandled_input()` (F5/F6/F7) + `NPC.interact()` via `faction_action_id`.  
Acceduto via `get_node_or_null("/root/FactionActionsService")` per evitare errori LSP prima dell'indicizzazione.

### Fazioni joinabili — riepilogo implementate

| Fazione | Passive | Segno | Slot | Flag chiave | Hook deferred |
|---------|---------|-------|------|-------------|---------------|
| `corporazione_camere` | `patente_di_condotta` | `patente_condotta` | `neck` | `contract_access`, `camere_xp_bonus_pct` | UI archivio (Fase 15), tasse (Fase 12) |
| `cacciatori_rogna` | `bestiari_della_rogna` | `distintivo_cacciatore` | `trinket` | `rogna_dmg_bonus_pct`, `rogna_improved_rewards` | quirk infestation (Fase 10) |
| `collegio_cartografi` | `senso_cartografico` | `borsa_mappe` | `cloak` | `carto_fov_bonus`, `carto_map_purchase` | FOV hook, mappa world-persistent (Fase 10) |
| `compagnia_ponti` | `diritto_di_strada` | `spilla_strade` | `neck` | `ponti_speed_bonus`, `ponti_toll_discount` | overworld speed, stazioni posta (Fase 10) |
| `corrieri_sigillo` | `portatore_di_sigillo` | `anello_corrieri` | `ring_1` | `corrieri_quest_gold_bonus` | carovane, mount (Fase 10) |
| `congregazione_officine` | `arte_della_guarigione` | `fascia_officine` | `neck` | `officine_potion_discount`, `officine_hp_regen_bonus` | sconto NPC (Fase 12), regen hook |
| `tavola_senza_nome` | `rete_oscura` | `token_oscuro` | `trinket` | `tsn_black_market`, `tsn_bounty_reduction` | crime system (Fase 11) |

Item segni: tutti in `data/items/factions/`, `loot_weight: 0`, `faction_sign: true`. `token_oscuro` ha anche `faction_sign_hidden: true`.

---

### FactionScreen — `scripts/ui/FactionScreen.gd`

Pure-code `CanvasLayer` (layer=8), nessuna TSCN (stesso pattern di ClassPickerPanel/ClassRespecScreen).

- **Apertura**: `EventBus.toggle_faction_screen.emit()` oppure `PauseMenu.faction_screen_requested` → `Main._open_faction_screen()` → `FactionScreen.open()`; tasto G in Main._unhandled_input o in PauseMenu._unhandled_input
- **Tab**: Civili (`"civil"`) / Signorie (`"signoria"`) / Nemici (`"nemico"` + `"natura"` unificati)
- **Lista sinistra** (260 px, scrollabile): riga per fazione con nome, badge M/S se membro/supporter, stato colorato, barra ProgressBar rep -100…+100
- **Pannello dettaglio destra**: nome bold + stato + rep numerico, descrizione JSON, rango + passiva corrente (se membro), debito tasse (se presente), lista "Membri conosciuti" da `GameState.known_faction_members[fid]`
- **Chiusura**: G o Esc in `_unhandled_input`; `_go_to_main_menu()` forza `visible = false`
- **Colori stato** (costante `STATE_COLORS`): enemy_sworn=rosso scuro, hostile=arancio scuro, neutral=grigio, friendly=verde, allied=azzurro, trusted=oro

---

## Debug Tools

**DebugScreen** (`scripts/debug/DebugScreen.gd`) — accessibile in-game (tasto È).

Sezioni statiche (aggiornate ogni 0.5s da timer):
- **Sistema / ClassRegistry / GameState / ClassPicker / DamagePipeline / ClassRuntime / AbilityUseTracker / ClassSpecial / StatusEffects / Targeting / AllyManager / DruidForm / Milestones / Respec / LootDB / FactionDB / Time System**

`Time System` mostra: `total_minutes`, `world_time` (H:MM), `slot`, `display` (stringa localizzata), `abs_day`, data calendario (gg/mese/anno), `map_type` corrente, `action_costs` M/A/I/W, stato `WaitScreen` (se aperta), testo di `HUD/TimeLabel`.

Sezioni interattive (costruite una volta in `_build_*`, display aggiornato da `_refresh()`):
- **TTK Sim** → `CombatSimulator.run_validation()`
- **LootTools** — simula drop nemico/chest/ground, genera istanze, apre LootScreen, testa idempotenza identify, invalida cache
- **DevClassSwitch** — griglia per tier con bottoni per ogni classe (colore per tier, grigio = planned)
- **Validatori JSON** — esegue `validate_items/affixes/loot_tables/classes.gd` e mostra risultato inline
- **TimeTools** — `+1h` / `+8h` / `+1 giorno` (`TimeManager.advance(N)`) + `Reset` (`total_minutes = 480`); header collassabile azzurro
- **FactionTools** *(Fase 16)* — blocco collassabile viola:
  - *Rep table* (`_faction_rep_rtl`) — tutte le fazioni con rep numerica + colore per stato (`STATE_HEX`) + badge `M[rank]`/`S`
  - *Rep editor* — `OptionButton` (sorted) + delta ±10/±25/±50 + `CheckButton` propagazione + "Reset All Rep"
  - *Membership* — `_faction_member_rtl` ◆/★/○ per le 7 joinabili + bottoni Join/Leave/+Rank

**Costanti DebugScreen rilevanti:**
```gdscript
const STATE_HEX := { "enemy_sworn": "#d92525", "hostile": "#d97325", "neutral": "#aaaaaa",
                     "friendly": "#66d877", "allied": "#4db3ff", "trusted": "#e5cc33" }
const JOINABLE_FACTIONS: Array[String] = [
    "corporazione_camere", "cacciatori_rogna", "collegio_cartografi",
    "compagnia_ponti", "corrieri_sigillo", "congregazione_officine", "tavola_senza_nome" ]
```

**CombatSimulator** (`scripts/tools/CombatSimulator.gd`)  
Testa ogni nemico a `zone_min_level` contro i 4 profili classe.  
Verdict da profili primari (melee_bruiser, caster_burst) — secondari sono informativi.

### Validatori JSON (editor tool) — `scripts/tools/validators/`

Eseguire in Godot: apri il file → **File > Run Script**. Output nel pannello Output del motore. Non usano autoload: caricano i JSON direttamente via `FileAccess`/`DirAccess`.

| Script | Scansiona | Checks principali |
|--------|-----------|-------------------|
| `validate_items.gd` | `data/items/` + `items.json` | id unici, item_category/type validi, slot presente, scalable→scale+mode, consumable→effect, key_item→droppable/sellable false |
| `validate_affixes.gd` | `data/item_affixes/` | id unici, type prefix/suffix, allowed_item_types validi e non vuoti, allowed_tiers validi, bonuses non vuoto, weight > 0 |
| `validate_loot_tables.gd` | `data/loot/` | chest ha 5 varianti, level_bands senza gap, ultima a 999, item_id esistono, nothing weight ≤ 10 per chest |
| `validate_classes.gd` | `data/classes/` | noob ha noob_adaptability, non-noob hanno allowed_item_types non vuoto con tipi validi, loot_archetype → cartella esistente |

---

## Sistema Crimini — CrimeSystem

### Flusso crimine
1. Player attacca NPC → `CombatManager` controlla `amuleto_del_sangue` (slot neck via `Equipment.is_equipped()`)
2. Se equipaggiato: `CrimeSystem.track_attacked_npc(npc)` + check testimoni via `has_witnesses(player_pos)`
3. Se testimoni: `register_crime(city_id)` → rep -20 milizia, spawn 6 guardie, emette `crime_committed`
4. Guardie attaccano normalmente; se HP player ≤ 1 → `arrest_player(city_id)` → multa 25%, record, rep -10
5. Ondate: ogni 8 turni con crimine attivo → +3 guardie (via `EventBus.player_turn_started`)
6. Fuga dalla città (→overworld/dungeon) → `apply_post_crime_rep_on_flee()` → -50 rep a tutte le fazioni nel raggio 30 o attaccate
7. Rientro in città con crimine attivo → spawn nuova pattuglia

### Guard (`scripts/entities/Guard.gd`)
- `extends Enemy`, `is_guard: bool = true`
- `setup_guard(player_level)` → stats guerriero scalate
- `die()` → niente XP/loot/rep; solo `TurnManager.unregister_enemy + queue_free`

### Amuleto del Sangue
- File: `data/items/accessories/amulets/amuleto_del_sangue.json`
- Slot: `neck`, `loot_weight: 0` (non droppabile casualmente)
- Necessario per attaccare NPC; assenza → warning + blocco

### EventBus signals (crime)
```gdscript
EventBus.crime_committed(city_id: String)
EventBus.player_arrested(city_id: String, fine_amount: int)
EventBus.crime_cleared(city_id: String)
```

### Identificazione entità (duck typing)
- NPC: `node.get("npc_id") != null`
- Enemy (incluse guardie): `node.get("enemy_data_id") != null`
- Guard specifica: `node.get("is_guard") == true`

---

## Sistema Overworld (Fase 0 — Prerequisiti)

### OverworldConstants — `scripts/world/OverworldConstants.gd`

`class_name OverworldConstants` extends `RefCounted`. Tabelle e helper centralizzati per tutto il sistema overworld. Tutti i sistemi che lo usano fanno `const _OvConsts = preload("res://scripts/world/OverworldConstants.gd")` (autoload usano preload perché class_name può non essere ancora indicizzato).

**Scala**: `OVERWORLD_TILE_SIZE_M=100`, `CHUNK_SIZE_TILES=128`, `SKELETON_CELL_TO_TILE=10`, `WORLD_WIDTH_TILES=12000`, `WORLD_HEIGHT_TILES=12000`, `SKELETON_WIDTH_CELLS=1200`, `MIN_MAJOR_PLACE_TILES=300`.

**Enum**:
- `Season {PRIMAVERA=0, ESTATE=1, AUTUNNO=2, INVERNO=3}`
- `Weather {SERENO=0, PIOGGIA=1, TEMPESTA=2, NEVE=3}`
- `Ecoregion {SEA, COAST, PLAINS, RIVERLAND, HILLS, FOREST, DENSE_FOREST, WETLANDS, HIGHLANDS, MOUNTAIN, MOUNTAIN_PEAK, DRY_HILLS}`
- `DayPhase {DAY, SUNSET, NIGHT}`

**Tabelle principali**:
- `OVERWORLD_TILE_COST`: minuti per tile per ecoregione (plains 5, mountain 15, wetlands 12, ecc.); impassabili escluse.
- `WEATHER_MOVE_MULT`: [1.0, 1.2, 1.5, 1.4]
- `WEATHER_TEMP_OFFSETS`: [0, -5, -15, -20]
- `WEATHER_FOW_PENALTY`: [0, 0, 5, 3]
- `WEATHER_STOPS_AUTOTRAVEL`: [false, false, true, true]
- `WEATHER_WEIGHTS_BY_SEASON`: matrice 4×4 (stagione × condizione)
- `SEASON_TEMP_OFFSETS`: [0, +20, -5, -25]
- `ECOREGION_TEMP_TARGETS`: dict ecoregione → temperatura target NeedsManager
- `ECOREGION_APPROACH_RATE`: k per `lerpf` temperatura
- `ECOREGION_FOW_MOD`: modificatore raggio FOW per ecoregione (-8 dense_forest … +8 mountain_peak)
- `ECOREGION_CHARS` / `ECOREGION_COLORS`: rendering
- `ENCOUNTER_CHANCES`: chance per tile per ecoregione (3% plains, 12% mountain, ecc.)
- `MOUNT_MULT` / `MOUNT_ALLOWED_ECOS`: tabella mount

**Helper statici**:
- `ecoregion_index(name)` / `ecoregion_name(idx)`: enum ↔ string
- `is_impassable(eco)`: per sea, dense_forest, mountain_peak
- `mount_allowed_in(mount, eco)`: check restrizioni
- `effective_mount_mult(mount, eco)`: 1.0 se non compatibile (fallback piedi)
- `is_dangerous_night_eco(eco)`: per moltiplicatore encounter notte ×2
- `snow_allowed_in(eco)`: per WeatherManager (neve solo in mountain/highlands/forest)

### FOW bitmask — `GameState.explored_tiles`

Migrato da `Dictionary` ("x,y" → true) a `PackedByteArray` bitmask 18 MB.
- Lazy allocation: `_ensure_fow_allocated()` chiamato al primo `set_tile_explored()`.
- Indexing: `bit_idx = y * WORLD_WIDTH_TILES + x; byte_idx = bit_idx >> 3; mask = 1 << (bit_idx & 7)`.
- API: `GameState.is_tile_explored(x, y) -> bool`, `set_tile_explored(x, y)`, `clear_fow()`.
- SaveManager serializza come Base64 con `Marshalls.raw_to_base64()` / `base64_to_raw()`. Backward compat: legge ancora Dictionary vecchio formato e migra a bitmask.
- `MinimapPanel.refresh_image()` legge da `GameState.is_tile_explored()`; `mark_explored(tile)` → `set_tile_explored()`.

### WeatherManager — `scripts/core/WeatherManager.gd`

Autoload Fase 0. Aggiorna `GameState.current_weather` al cambio giorno (chiamato da `TimeManager.advance()`).
- 70% persistenza meteo giorno → giorno (`WEATHER_PERSISTENCE`).
- Roll pesato per stagione da `WEATHER_WEIGHTS_BY_SEASON`.
- Neve scalata a Pioggia se `current_ecoregion` non in `SNOW_ALLOWED_ECOREGIONS`.
- `force_weather(id)` per debug.

### City Builder — `biome_tags`

Aggiunto campo `_cbiome_tags: Array[String]` nello stato city. UI: riga "Biome tags" con label sommario + bottone "Modifica…" che apre PopupMenu multi-check con 12 ecoregioni.
- Costanti: `BIOME_TAG_IDS` (kebab-case), `BIOME_TAG_NAMES` (display IT).
- Funzioni: `_open_biome_menu(btn)`, `_on_biome_menu_pressed(id)`, `_update_biome_summary()`.
- Save in JSON: `data["biome_tags"] = _cbiome_tags.duplicate()` (assente se vuoto).
- `CityGenerator._from_json()`: `biome_tags` → `MapData.metadata["biome_tags"]`.

### Enemy data — `overworld_ecoregions`

Aggiunto campo opzionale `overworld_ecoregions: Array[String]` ai JSON nemici overworld-compatibili. Campo separato da `biomes` (che resta per i dungeon).
- 7 nemici popolati in Fase 0: goblin, bandit, slime, lizardman, orc, ogre, werewolf, witch.
- Altri nemici (dungeon-only) restano con `biomes` invariato.
- Pool encounter overworld (Fase 4) pesca solo da nemici con `overworld_ecoregions` non vuoto.

### Player — costo movimento overworld

`_get_move_cost_overworld()` rewrite:
```gdscript
base = OVERWORLD_TILE_COST[GameState.current_ecoregion]   # 5–15 min
road_mult = 0.8 if _is_on_road() else 1.0                  # placeholder fino a Fase 2
weather_mult = WEATHER_MOVE_MULT[current_weather]          # 1.0–1.5
mount_mult = OverworldConstants.effective_mount_mult(current_mount, eco)
return ceili(base * road_mult * weather_mult * mount_mult)
```
Fallback a 240 min se `current_ecoregion == ""` (compat con sistema vecchio durante migrazione).

### DebugScreen — tile "Overworld"

Nuovo tile con due sezioni:
- **Status**: pos player, ecoregione, signoria, meteo, stagione (+offset T°), fase giorno, mount, dim FOW bitmask.
- **ChunkStats**: placeholder fino a Fase 2.

**OverworldTools**:
- 4 bottoni meteo → `WeatherManager.force_weather()`.
- 4 bottoni stagione → `TimeManager.advance(diff * 90 * 1440)` salta alla stagione.
- OptionButton mount + Imposta.
- "Reveal Area (50 tile)" + "Reset FOW".
- OptionButton ecoregione + Forza (emette `ecoregion_changed`).

---

## Sistema Overworld (Fase 1 — WorldSkeleton) ✅

Generatore geografico low-res 1200×1200 km (1 cella = 1 km = 10×10 tile overworld). Gira una sola volta alla creazione del mondo, salva su file binario. Tutto il `WorldData`/`Chunk`/streaming in Fase 2+ deriva da questo skeleton.

**Stato roadmap overworld**: Fase 0 ✓ · Fase 1 ✓ (16 step) · Fasi 2-10 da implementare (vedi `plan_overworld_system.md`).

**Dimensione mondo — valutazione aperta**: 1200 km è la baseline corrente, dimensionata per "Italia-fantasy completa". 11 power center fissi (≥140 km l'uno dall'altro) impongono un floor pratico di ~600 km lato. La FOW bitmask globale `world_revealed_tiles` cresce O(L²): 18 MB a 1200 km, 4.5 MB a 600 km. Generation time è O(L²): ~90s a 1200, ~22s a 600, ~200s a 1800. Carovane (Fase 7, ×1.5 protetto) e navi (Fase 8, time-skip) sono progettate per rendere i 1200 km giocabili senza viaggio manuale costante. Vedi tabella in `plan_overworld_system.md` sezione "Scelta della dimensione".

### WorldSkeleton — `scripts/world/WorldSkeleton.gd`

`extends Resource`. Storage piatto della geografia. Tutti gli array sono `@export` PackedByteArray/PackedFloat32Array di size `width_km * height_km` (1.44M elementi su 1200×1200).

**Campi serializzati**:
- `width_km`, `height_km`, `world_seed: int`
- `land_mask: PackedByteArray` (0=sea, 1=land)
- `landmass_id: PackedByteArray` (LM_SEA/MAINLAND/BIG_ISLAND_1/2/SMALL_ISLAND_BASE+i)
- `elevation: PackedFloat32Array` (0.0–1.0)
- `moisture: PackedFloat32Array` (0.0–1.0, popolato in 1e)
- `ecoregion: PackedByteArray` (indice in `_OvConsts.Ecoregion`)
- `flags: PackedByteArray` (bitmask: FLAG_RIVER=1, FLAG_COAST=2, FLAG_ROAD_CANDIDATE=4, FLAG_BORDER=8, FLAG_LAKE=16)
- `power_id: PackedByteArray` (0=nessuno, 1+=power_centers[i-1])
- `power_centers/site_anchors/road_candidates: Array` (struct-array, popolati in 1f/g/h)
- `peninsula_spines: Array` (Array di Array[Vector2], salvati per riusarli in 1c)

**Helper accessor**: `get_land/set_land(x,y)`, `get_landmass/set_landmass`, `get_elevation/set_elevation`, `get_moisture/set_moisture`, `get_ecoregion/set_ecoregion`, `get_flags/set_flag/has_flag`, `get_power_id/set_power_id`. **PERF**: in hot loop fare accesso diretto `skel.land_mask[idx]` invece di `skel.get_land(x,y)` — risparmia ~1µs/call di method dispatch GDScript (vedi WorldSkeletonGenerator per esempi).

**Serializzazione**: `save_to_file(path)` / `load_from_file(path)`. Formato binario "WSKL" magic + version + dimensioni + JSON blobs per power_centers/site_anchors/road_candidates/peninsula_spines + buffer raw per gli array piatti. Versioning: v2=include peninsula_spines; v3=Vector2i normalizzati in power_centers/road_candidates; v4=Vector2i normalizzati anche in site_anchors (CORRENTE).

**Conversioni statiche**: `km_to_tile(km) = km * SKELETON_CELL_TO_TILE`, `tile_to_km(tile) = tile / SKELETON_CELL_TO_TILE`.

### WorldSkeletonGenerator — `scripts/world/generators/WorldSkeletonGenerator.gd`

`class_name WorldSkeletonGenerator extends RefCounted`. Statico, ~2100 righe. Pipeline orchestrata via `step_*()` con orchestrazione externa (viewer fa `await get_tree().process_frame` tra ogni step per progress bar reale).

**Pipeline (16 step, ~90-100s su 1200×1200)**:
1. `step_peninsula` — Multi-spine peninsulas (1-3 con coin flip 50/30/20%) + 1-3 branches perpendicolari per main spine + 7 bulges costieri. Catmull-Rom subdivision degli anchor + domain warping ±40km + width function smoothstep (380km max → 80km punta).
2. `step_big_islands` — 2 isole grandi composite (multi-blob), buffer 25km mainland, validazione perimetro doppia per non clipping.
3. `step_small_islands` — 8-18 isolette per big island + 15-30 costiere.
4. `step_smoothing` — 7 pass (3× 5×5 + 4× 3×3) erode/fill su land_mask, rimuove tendril/spike.
5. `step_mark_coast` — flag FLAG_COAST per land cells con almeno un 4-vicino sea.
6. `step_elevation` — Base noise + ridge boost per ogni spine (MAX accumulation con domain warping ±30km) + dome boost per big islands + hills perturbation + distance-from-coast cap (smoothstep 0.22 a 0km → 1.0 a 80km+). Produce gradient costa→plains→hills→highlands→mountain→peak realistico.
7. `step_rivers` — Vedi sezione dedicata sotto.
8. `step_river_erosion` — Channel -0.08, valley adjacent -0.04, MIN clamp.
9. `step_compute_moisture` — sea_moist (gradient da costa, range 80km) + river_moist (boost da fiumi/laghi, range 25km) + noise locale + rain shadow asimmetrico W→E (scan verso ovest, mountains scaricano pioggia). **Serial** per evitare CoW race intermittente.
10. `step_classify_ecoregions` — Lookup elev × moisture × flags → 12 ecoregioni. **Serial** per stesso motivo.
11. `step_mark_dense_forest` — FOREST cells con ≥6 forest neighbors → DENSE_FOREST. Serial.
12. `step_place_power_centers` — Allocazione adattiva 11 power centers (8-10 signorie mainland + 1 chiesa + 0-2 island). Score-based + Poisson disk best-first (140km min distance, fallback 80km). Vedi sezione dedicata.
13. `step_assign_political_regions` — Cost-weighted Voronoi (Dijkstra) 4-conn su land + assegnazione small islands al power center più vicino (preferenza big island se entro 150km).
14. `step_assign_coastal_enclaves` — 50% per ogni signoria insulare riceve un'enclave costiera mainland (60-140km coastline + 18km landward).
15. `step_generate_main_roads` — MAIN_ROAD City ↔ City via MST + A* cost-weighted con convergence bonus aggressivo. Vedi sezione dedicata.
16. `step_detect_site_anchors` — Site anchors (candidate locations per Village/Building futuri) — 12 type detection in singolo scan + Poisson disk filter. Vedi sezione dedicata.

(`step_classify_height_ecoregions` esiste come legacy/debug standalone, ma non è nella pipeline `generate()`.)

**Architettura tassonomica strade** (per future fasi): City = power_centers (1f); Village = satelliti economici (fase 2+ chunk-aware); Building = punti funzionali (fase 2+). Solo MAIN_ROAD generate in 1g.

**Strade principali (1g) — MAIN_ROAD City ↔ City**:
- `_compute_mst_kruskal(power_centers)`: MST via Kruskal con weight = Euclidean distance. Union-find con path compression. Ritorna n-1 edges (~10 per 11 power centers).
- `_road_cost_for_eco(eco_val)`: lookup cost per ecoregione. Plains/coast=1.0, riverland=1.1, hills=1.4, dry_hills=1.5, forest=1.6, dense_forest=2.5, highlands=2.5, wetlands=3.5, mountain=5.0, peak/sea=INF.
- **A* su griglia LOW-RES 600×600** (downsample 2×2 dal full-grid 1200×1200, `ROAD_LORES_SCALE = 2`). Pattern HPA* semplificato:
  - `_compute_road_lores_cost(skel)`: aggrega cost AVG dei 2×2 high-res cells per ogni macro-cell. INF se ≥50% delle high-res è impassable.
  - `_compute_lores_components(lo_cost, w_lo, h_lo)`: BFS flood-fill che etichetta connected components passable. Permette skip O(1) di A* cross-component (era causa di freeze).
  - `_trace_road_astar_lores(lo_cost, lo_road, w_lo, h_lo, from_lo, to_lo)`: A* cost-weighted 4-conn con **closed set** (skip stale heap entries → O(N log N) garantito). **Convergence bonus ×0.20** sulle macro-cells con `lo_road[idx] != 0`.
  - `_upsample_lores_path_to_hires(lo_path, w_lo, w_hi)`: converte path lo-res in path hi-res via Bresenham tra centri macro-cell, dedup via Dictionary.
- `_generate_main_roads(skel, seed)`:
  1. Compute lo-res cost.
  2. Compute lo-res connected components (per skip O(1) di A* cross-component).
  3. MST sui power_centers (Euclidean), sort per dist asc.
  4. Per ogni edge: pre-check cross-component (skip O(1) se diversi) → A* lo-res → upsample → mark FLAG_ROAD_CANDIDATE. Sea-blocked edge → skip silenzioso. Update `lo_road` per convergence.
  5. **Connectivity check Union-Find SOLO su power centers mainland/chiesa**: se >1 componente, aggiungi extra edges A* fino a connettere tutto. Power centers insulari ignorati. Safety break `n_pcs * 2` iterazioni max.
  6. Salva path in `skel.road_candidates` come `{from, to, length_cells, path}`.

**Site anchors (1h)** — candidate locations per Village/Building futuri (fase 2+):
- `_compute_distance_from_pc(skel)`: BFS multi-source 4-conn da `power_centers` su land cells. Restituisce `PackedInt32Array` con `dist_pc[idx]` in km.
- `_detect_site_anchors(skel, seed)`: singolo scan delle land cells (skip border) che alimenta 12 bucket di candidati per tipo:
  1. **`river_crossing`** — cell con `FLAG_RIVER` AND `FLAG_ROAD_CANDIDATE`.
  2. **`river_confluence`** — cell river con ≥3 vicini river (8-conn).
  3. **`mountain_pass`** — highlands/mountain con almeno 1 vicino più alto (Δelev ≥ +0.10) E almeno 1 più basso (Δelev ≥ −0.10). Cattura selle naturali.
  4. **`forest_edge`** — forest/dense_forest con vicino plains/hills/dry_hills.
  5. **`natural_harbor`** — coast con ≥50 sea-cells entro raggio 5km (concavità a baia).
  6. **`island_landing`** — coast cell su landmass non-mainland.
  7. **`border_crossing`** — road cell con vicino 4-conn di `power_id` diverso e > 0.
  8. **`fertile_valley`** — riverland adiacente a hills/highlands.
  9. **`mine_candidate`** — mountain con `dist_sea > 50km`.
  10. **`ridge_sanctuary`** — highlands isolato (≤2 highlands vicini su 8).
  11. **`old_ruin`** — vari biomi (plains/hills/forest/dense_forest/dry_hills) con `dist_pc > 80km`, sub-sample 1% via RNG.
  12. **`road_junction`** — road cell con ≥4 vicini road.
- `_poisson_pick_anchors(candidates, max_count=40, min_dist=30km)`: shuffle deterministico + greedy Poisson disk filter (rejection se entro 30km dal precedente picked).
- Output: `skel.site_anchors` Array di `{position: Vector2i, type: String, signoria_id: int, ecoregion: int, landmass_id: int, distance_from_power_center_km: int, tags: Array}`.
- Save/load JSON: `_normalize_site_anchors_for_json` / `_denormalize_site_anchors_from_json` (Vector2i ↔ [x, y]). `FORMAT_VERSION = 4` (bumpato da v3).
- Viewer: nuovo render mode `"anchors"` (cycle: topo → eco → moisture → politics → anchors → topo). Topo desaturato + dot 2×2 + bordo nero, 1 colore per tipo (12 colori distinti).
- Performance: ~1-2s totali (singolo scan O(W×H) + Poisson O(picked²) per type, capped a 40²).

**Sistema attraversamenti montani (DEFERRED)**: era stato implementato un meccanismo di "mountain pass detection + forced crossings" (linea Bresenham forzata per garantire 3 attraversamenti della dorsale), ma rimosso perché esteticamente incoerente. Verrà ripensato in futuro — in 1h ora c'è già il rilevamento `mountain_pass` come site_anchor, ma usato come candidate location, non per forzare road routing.
- **Score power center** (in 1f): `PC_SCORE_COAST = 0.5` (era 2.5), `PC_SCORE_PLAINS = 4.0` (era 3.0), `PC_SCORE_HILLS = 1.5` (era 1.0). `PC_SCORE_INTERIOR_BONUS = 1.5` se `dist_from_sea > 100km` → evita clustering coastal.
- **Performance**: ~3-5s totali (A* lo-res = 360k cells; 10-15 chiamate; lieve overhead di mountain pass detection + connectivity check). Heap di soli indici.
- Viewer overlay: cells FLAG_ROAD_CANDIDATE renderizzate marrone-ocra `Color(0.70, 0.55, 0.25)`. Sea cells con flag NON dilatate (le rotte navali sono nel travel system, non qui). **Road dilation 4-conn** per renderle 3-cell wide invece di 1-cell → visibili in tutte le modalità.

**Power centers + Voronoi politico (1f)**:
- `_place_power_centers(skel, seed)`: allocazione adattiva `mainland_count = 11 - big_islands_present`. Score candidates con `_score_power_center_candidate` (preferenza riverland/plains/coast, esclusione mountain/peak/sea, bonus città fluviale <5km, penalty bordo mappa <50km). Pick con `_pick_centers_best_first` (Poisson disk greedy + score desc). Chiesa = picked più vicino al centroide della mainland. Island signorie = highest-score single pick per ogni big island.
- `power_centers[i]` struct: `{id: int, type: "signoria_mainland"|"signoria_island"|"chiesa", position: Vector2i, home_landmass_id: int, controlled_landmasses: Array, coastal_enclaves: Array}`.
- `_assign_political_regions_voronoi(skel)`: Dijkstra cost-weighted multi-source 4-conn su `skel.power_id` (init 0). Costi per ecoregione: plains/coast/riverland=1, hills/forest/dry_hills=2, dense_forest=3, highlands=4, wetlands=5, mountain=10, peak=20. Mountain diventano confini naturali (caro attraversarle). Heap di soli indici (`_heap_push_idx/_heap_pop_idx`).
- `_assign_small_islands_to_nearest(skel)`: post-Voronoi, per ogni small island landmass con `power_id == 0`, computa centroide e assegna intera landmass al power center più vicino. Weight ×0.6 per island signorie entro 150km (preferenza). Aggiorna `controlled_landmasses` del power center.
- `_assign_coastal_enclaves(skel, seed)`: per ogni signoria insulare, 50% probabilità di ricevere enclave. Trova mainland-coast più vicina all'isola → BFS lungo costa (4-conn, solo FLAG_COAST mainland) per 60-140 km → BFS landward 18 km → override `power_id` su tutte le cells coinvolte.
- **Pipeline 1f è SERIAL** come 1e (stesso motivo CoW). Performance: ~3-5s totali su 1200×1200.

**Moisture + Ecoregioni (1e)**:
- `_compute_distance_from_river(skel)`: BFS multi-source con queue piatta di indici, partendo da FLAG_RIVER | FLAG_LAKE.
- `_compute_moisture(skel, seed)`: per ogni land cell, `moisture = 0.25 + 0.35×sea_moist + 0.30×river_moist + 0.15×noise − rain_shadow`. Rain shadow scanning verso ovest (prevailing wind W→E) entro 60km, se incontra `elev >= 0.62` → penalty fino a 0.45 (max a distanza 0, decresce linearmente). Mare interrompe lo scan (è source di moisture, non shadow).
- `_classify_ecoregions(skel)`: lookup elev × moisture × flags → 12 ecoregions. Priorità: peak (>0.85) → mountain (>0.65) → river/lake → highlands (>0.45) → coast → hills band (0.30-0.45, moisture-driven: forest/hills/dry_hills) → plains band (≤0.30, wetlands se `elev<0.25 AND moist>0.65`, altrimenti forest/plains/dry_hills).
- `_mark_dense_forest(skel)`: post-classify pass. FOREST cells con ≥6 FOREST vicini → DENSE_FOREST. Usa snapshot per evitare propagazione write-after-read.
- **Pipeline 1e è SERIAL** (no `_parallel_for`) — test ha mostrato crash intermittente con scritture parallele su `moisture[idx]` / `ecoregion[idx]` (CoW race). Costa ~3-5s in più ma stabilità garantita.

**Rivers (1d) — algoritmo finale**:
1. **`_compute_distance_from_sea(skel)`**: BFS Manhattan multi-source con queue piatta di indici (PackedInt32Array). Per cella terra = distanza km dal mare.
2. **`_compute_filled_elev(skel)`** (Priority Flood, Barnes 2014): copia "virtuale" di skel.elevation in cui ogni cella terra ha sempre un 8-vicino con `filled` strict-minore (pit-fill +EPS). NON modifica skel.elevation → terreno renderizzato resta smooth. Binary min-heap di soli indici (PackedInt32Array, comparato via `filled[idx]`).
3. **`_precompute_noise_grid(flow_noise, w, h)`**: pre-sample noise in PackedFloat32Array per evitare ~150M `get_noise_2d` call nei trace.
4. **Source selection**: elev > 0.62 + noise filter (~55%) + Poisson disk 55km.
5. **`_trace_river_downhill(skel, source, flow_noise_grid, dist_field, filled_elev)`**: strict descent su filled_elev (no `visited` Dictionary — monotonic descent garantisce no loop). Flow noise ampiezza 0.20 freq 0.009 4 octaves come tiebreak tra strict-lower neighbors → meander pronunciati. Dist-guidance fallback se nessun strict-lower (mai osservato in pratica).
6. **Apply flags serializzato** dopo trace parallel (ogni source indipendente, scrivono via path_results[i] poi merge serial).
7. **`_place_lakes_on_rivers`**: 40% dei fiumi ≥50km riceve un lago organico (radius 2-5km) a midpoint random.
8. **`_generate_island_rivers`**: 1-3 brevi fiumi per big island (Poisson 25km).

**Helper geometria**:
- `_nearest_on_polyline_fast(p, spine, seg_lens, cum_lens, total_len) -> Vector2(dist, t)`: distance-to-polyline con arc-length tables precomputate (no sqrt-per-cella ricalcolato).
- `_nearest_on_polyline_fast_sq(...) -> Vector2(dist_sq, t)`: variante squared (no sqrt nel hot loop, confronto vs threshold² → sqrt solo per le poche celle dentro la ridge).
- `_polyline_arclength_tables(points)`: precomputa seg_lens, seg_lens_sq, cum_lens, total_len una sola volta per polyline.

**Pattern di parallelismo**:
- `_parallel_for(count, fn)`: wrappa `WorkerThreadPool.add_group_task` + `wait_for_group_task_completion`. Soglia: `count < 32` → inline (evita overhead scheduling).
- **SAFE** scritture parallele via `skel.set_*()` o accesso diretto a `skel.land_mask[idx]/etc.` — i Packed* member di un Resource hanno refcount stabile tra threads, scritture su indici disgiunti funzionano (anche se il writeback alla proprietà serializza un po').
- **UNSAFE** scritture parallele su PackedArray LOCALI catturati da lambda — il CoW del Packed array si attiva quando refcount > 1, causa race "Out of bounds set index" o silent corruption. Esempio: `_compute_landmass_buffer` e `_apply_ridge_boost_into_buffer` restano serial perché scrivono a buffer locali.
- Costanti nidificate (`const POINTS: Array = [[...], [...]]`) sono **anch'esse unsafe** in lambda parallele: l'inner Array ha refcount non atomico → crash "Index 0 out of bounds size()=0". Workaround: flat `static var PackedFloat32Array`.

**Ottimizzazioni perf chiave** (da 130s baseline a 77s su 1200×1200):
- Direct array access (`skel.land_mask[idx]` invece di method call).
- BFS queue piatta PackedInt32Array (no Vector2i alloc, no layer-array churn).
- Noise grids precomputate (peninsula warp_x/y/noise_low/noise_high + ridge warp_x/y + flow_noise).
- Squared distance (no sqrt nel hot loop polyline).
- Min-heap di soli indici per Priority Flood (no `[float, idx]` Array per nodo).
- WorkerThreadPool su per-cell loop dove possibile.
- `_dominant_landmass_from_snapshot` rewrite senza Dictionary (doppio nested loop 3×3).

### WorldSkeletonViewer — `scripts/debug/WorldSkeletonViewer.gd`

`extends CanvasLayer`, modal layer=50. Debug viewer con:
- Seed input + Generate/Save/Load buttons + Chiudi (ESC).
- Progress bar reale: 9 step orchestrati con `await get_tree().process_frame` tra ciascuno.
- `_step_timings: Array` registra ms per step, stampato a fine generazione come "step timing breakdown".
- Render: 1 cella skeleton = 1 pixel (1200×1200 = 1.44M pixel).
- 20-step elevation LUT topografica (`ELEVATION_KEY_COLORS`: 17 colori chiave da deep sea a snow peak, interpolati).
- Override per FLAG_LAKE (blu medio) e FLAG_RIVER (cyan brillante per visibilità a 1px).

**Modalità di rendering** (toggle button "Mode" cicla Topo → Eco → Moisture → Politics → Topo):
- `Topo` (default): LUT topografica 20-step, da deep sea a snow peak.
- `Eco`: usa `_OvConsts.ECOREGION_COLORS` per visualizzare le 12 ecoregioni.
- `Moisture`: gradient brown (dry) → green (medio) → blu (wet), utile per debug del rain shadow.
- `Politics`: ogni cella colorata per `power_id` usando hue golden-ratio. Confini Voronoi visibili.

In tutte le modalità: river/lake overlay (cyan/blu) + power center anchors (dischi 3×3 con bordo nero 5×5, chiesa = bianco distintivo).

**Lancio**: DebugScreen → tile "Overworld" → bottone "Show WorldSkeleton" istanzia viewer al volo.

---

## Gotcha / Pattern importanti

- `Node.get(prop)` accetta **1 solo argomento** (diverso da `Dictionary.get(key, default)`)
- Duck-type check entità: `entity.get("enemy_data_id") != null`  
- `_draw_entities()` itera `map.get_children()` — NON `_entities` — quindi include anche porte/chest
- `BaseMap._entities` viene filtrato da `is_instance_valid` in `get_entity_at()` (lazy cleanup)
- Danno simulato usa `p_atk` raw per il calcolo, `hit_stat = floor((atk+dex)/2)` solo per l'accuratezza
- Enemy level nel gioco = `clamp(GameState.level + floor_bonus + (tier-3), zone_min, zone_max)`
- `lf(1) = 2.4` — usato come base per scalare hp_base a qualsiasi livello
- Coordinate griglia: `WorldManager.grid_to_world(pos)` = `pos * TILE_SIZE`
- Mouse → griglia: `camera_transform.affine_inverse() * screen_pos`, poi `/ CELL`
