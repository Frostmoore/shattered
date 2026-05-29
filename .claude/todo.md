# Lista di attività da completare in futuro

---

## Note visive / polish

- **HUD V2 — restyling grafico**: l'HUD funziona ma è brutto. Rifare l'aspetto quando si inizia a integrare assets grafici (font, icone, sfondo).

---

## Ordine implementazione sistemi

L'ordine rispecchia le dipendenze tecniche. Ogni sistema è implementabile solo se i predecessori sono completi.

### Da implementare

- [x] **Time System** *(completo — plan_time_system.md)*
  `total_minutes`, `TimeManager`, hook in `Player._action_done()`, HUD label, WaitScreen, save/load, continuità temporale multi-personaggio per mondo.

- [x] **Needs System** *(plan_needs_system.md — completo FASI 0–5)*
  Fame, sete, exhaustion, temperatura, malattie (32), item consumabili, save point rest, cure automatiche, disease-on-hit da nemici.

- [x] **Overworld System** *(plan_worldgen_v2.md — completo per scopi correnti via redesign-16a..16l)*
  Mappa 400×400 (160k tile), 4 signorie con quadrant placement o capital handcrafted, Priority-Flood drainage (Barnes 2014), D8 flow accumulation rivers, multi-ridge elevation con domain warp ("pennarello"), lake BFS detection, bridge integrato in road A*, 12 ecoregioni + LAKE, weighted wild sub_type picker, format v2 binario con FOW bitmask globale.
  - [x] Demolition piano vecchio (Fase 0 obsoleta: niente più needs/travel/weather, signorie 4 invece di 10, no skeleton 1200×1200).
  - [x] Redesign v2 (commits redesign-16a..16l) — vedi `plan_worldgen_v2.md`.
  - → **Rivedere**: zonazione climatica + cycle stagioni quando Time System richiede; eventi mondo (background_events) quando ritorneremo su quel sistema.

- [x] **Dungeons System** *(plan_dungeons_system.md — completo per scopi correnti via redesign-11)*
  Per-site dungeon (lazy generation), dungeon_<site>_floor_<n>, stub bridge tra entrance e floor 1, balance per signoria/danger_rating dal world seed.
  → **Rivedere**: typing dungeon per ecoregion (cave/crypt/tower) quando aggiungeremo template manuali dungeon (vedi Fase 16+); `dungeon_bosses_defeated` dict per quest reward.

- [x] **Local Map System** *(plan_local_map_system.md — completo via redesign-12 + 16h + 16i)*
  Wild sites procedurali (bandit_camp/creature_lair/surface_ruins), random encounters durante esplorazione (5% per step, cooldown 8, min dist 5 dai site), manual templates handcrafted dal CityBuilder con pipeline manuale-prima-procedurale.
  → **Rivedere**: integrazione con Camping System; manual dungeon_entrance template (Fase 16i finale).

- [ ] **Camping System** *(plan_camping_system.md)*
  Bivacco su overworld/dungeon/local map. Recovery risorse, rischio incontro, bonus classe, limiti per dungeon. Dipende da Overworld + Dungeons + Local Map.

- [ ] **NPC System — Fase 2** *(plan_npc_system.md)*
  Routine NPC, accumulator, schedule venditori (`open_slot`/`close_slot`, `is_open()`). Dipende da Time System.

- [ ] **Vendor System** *(plan_vendor_system.md)*
  Compra/vendi item, prezzi, stock. Dipende da NPC System Fase 2.

- [ ] **Quest System — espansioni** *(plan_quest_system.md)*
  Deadline via `total_minutes`, quest con effetti world-persistent, quest a catena. Dipende da Time System + NPC System + Vendor System.

- [ ] **Background Events System** *(plan_background_events_system.md — ancora da progettare)*
  Eventi world che avanzano mentre il player è altrove (WorldActor). Dipende da Overworld System.

- [ ] **Travel System** *(plan_travel_system.md)*
  Viaggio organizzato: carovane, compagni, fermate in dungeon/local map, acquisto risorse, consumo needs. Dipende da tutto: Overworld + Dungeons + Local Map + Camping + NPC + Vendor.

- [~] **Class System — Fasi K–L + Branching** *(plan_dev_phases.md + redesign-16l)*
  - [x] Tier 4–6 JSON completi (60 classi).
  - [x] **Branching tree** (redesign-16l): campo `evolves_to` su ogni JSON, contadino → T1 (9), T1 → T2 (3 cad.), T2 → T3, T3 → T4, T4 → T5 (Eletto + tematica), T5 → Divinità. ClassRegistry.get_evolutions(id), ClassValidator check coerenza tier. ClassPickerPanel filtra per evolves_to di contadino al new game.
  - [ ] **UI Branch Tree Visualizer**: schermata skill tree che mostri visualmente le evoluzioni della classe corrente (e magari l'intero tree con quelle raggiungibili evidenziate). Da fare DOPO il magic system perché useranno la stessa UI base.
  - [ ] UI dedicata per classi complesse (active+passive switch, hotbar custom).
  - [ ] Bilanciamento Tier 4–6 quando Item System attributi è completo.

- [ ] **Item System — attributi personaggio** *(plan_item_system.md)*
  STR/DEX/INT/VIT/WIL che scalano stat. Prerequisito per Licenza di Classe e affissi con requisiti. Dipende da Class System Fasi A–J (già fatto).

---

### Già implementati — da rileggere e verificare alla luce degli altri sistemi

- [x] **Class System — Fasi A–J** *(plan_dev_phases.md)*
  ClassRegistry, ClassRuntime, ClassSpecial, AbilityUseTracker, AllyManager, Respec implementati.
  → **Rivedere**: bilanciamento TTK dopo attributi personaggio (Item System); Licenza di Classe quando esiste; abilità attive/passive delle classi Tier 3+ da testare con il Time System (costo in turni/minuti).

- [x] **Item System base — Fasi 0–9** *(plan_item_system.md)*
  Item, affissi, loot tables, LootScreen, identificazione, budget per floor/dungeon implementati.
  → **Rivedere**: prezzi di vendita/acquisto quando Vendor System esiste; requisiti di attributo sugli item quando attributi personaggio esistono; key items reali quando Quest System espansioni esistono.

- [x] **Enemy System** *(30 nemici, tier 1–6, calibrati)*
  TTK validato, rep_on_kill popolato su tutti i nemici, faction_id assegnati.
  → **Rivedere**: TTK dopo introduzione attributi personaggio (le stat classe cambiano il calcolo); aggiungere nemici overworld/bioma-specifici quando Overworld System esiste; encounter rate per Camping System.

- [x] **Faction System** *(plan_factions_system.md)*
  Rep, membership, passive, effects, economy, screen, relations implementati. 7 fazioni joinabili complete.
  → **Rivedere**: hook NPC shop system (sconti, prezzi fazione) quando Vendor System esiste; trigger rep ambientali (uso magia, contratti, uccisioni speciali) quando sistemi dipendenti esistono; schedule negozi fazione quando NPC System Fase 2 esiste.

- [x] **Quest System base** *(QuestManager, reward, objectives)*
  Start/complete quest, XP/oro/join_faction reward, quest senza objectives implementati.
  → **Rivedere**: aggiungere `deadline` via `total_minutes` quando Time System esiste; quest con effetti world-persistent (village cambia dopo una quest) quando WorldState/Background Events esistono; quest a catena e condizionali quando NPC System Fase 2 esiste.

- [~] **Crime System** *(quasi completo — voci pending in todo.md)*
  CrimeSystem autoload, Guard, arresto, fuga, rep penalty implementati. Mancano alcune UI e debug tools.
  → **Completare** le voci pending prima di considerarlo chiuso, poi **rivedere**: integrazione con Time System (guardie che smontano di notte? crimini prescritti dopo X giorni?); integrazione con NPC System (NPC testimoni con routine proprie); meccaniche furto/minaccia quando NPC interaction è più ricca.

---

## Sistema Fazioni — cose ancora mancanti
*(vedi plan_factions_system.md per dettaglio; tutto il resto è completato)*

- [ ] **NPC shop system** — prerequisito per quasi tutti i benefici economici delle fazioni; sblocca: sconti Officine, prezzi FactionEconomy.get_price_multiplier(), mercato nero TSN, shop Locandieri
- [ ] **Sistema location-events** — "entra in dungeon senza condotta" → penalità rep CamereCondotta; trigger ambientali per-fazione; ricontrollare plan_factions_system dopo implementazione
- [ ] **Trigger rep ambientali** (deferred, dipendono da sistemi specifici):
  - milizia_campane: rep+ per crimini riportati da NPC (dipende da NPC AI)
  - cattedra_canone: uso magia proibita / offerte in chiese (dipende da magic system)
  - corporazione_camere: contratti completati/falliti in tempo (dipende da quest deadline)
  - non_morti/bestie: rep_on_kill negativo per classi speciali (negromante/ranger/druido) (dipende da class system Fase 7+)
- [ ] Crime system — roba deferred:
  - Furto, minaccia, omicidio come meccaniche distinte (dipende da NPC interaction system)
  - Pagare multa esplicitamente / scontare pena in turni (opzionale)
  - milizia_campane rep+ per crimini riportati

---

## Todo generici

### Sistemi maggiori da fare

- [ ] **Magic System con branching** — *prossimo grosso pezzo*. Analogo al Class System (redesign-16l): scuole/incantesimi organizzati ad albero con prerequisiti. Probabilmente: tier per scuola (fuoco/morte/illusione/...), spell tier-by-tier, learn via quest/reading/teacher, evolves_to su spell come per classi. Riusa il futuro UI Branch Tree Visualizer.
- [ ] **UI Branch Tree Visualizer** — schermata skill-tree shared tra class system e magic system. Da fare DOPO magic system in modo da supportare entrambi i casi d'uso al primo design pass.
- [ ] **Camping system** — accamparsi sull'overworld/dungeon per recuperare risorse e far passare il tempo (dipende da Time System).
- [ ] **Sistema di viaggio** — nell'overworld consumo risorse cibo/acqua (era nel plan_overworld vecchio, riscope come sistema separato post-redesign).
- [ ] **Sistema location-events** — "entra in dungeon senza condotta" → penalità rep CamereCondotta; trigger ambientali per-fazione (vedi anche plan_factions_system).
- [ ] **Manual dungeon entrance templates** — Fase 16i finale: pipeline CityBuilder → LocationRegistry per dungeon entry, decidere come connettere il dungeon procedurale dal template handcrafted.

### Quality / Polish

- [ ] **HUD V2 restyling** — funziona ma è brutto. Da fare quando si integrano assets grafici (font, icone, sfondo). Duplica nota in cima al file.
- [ ] **AI differenziata per controller/assassin/artillery** — controller mantiene distanza, assassin approccio dal retro, artillery ranged.
- [ ] **Validazione TTK Tier 3-6** con CombatSimulator dopo aver giocato qualche run.
- [ ] **Quest world-persistent dopo morte permadeath** — "la quest costa di più", "nel villaggio muore qualcuno", "il dungeon diventa più difficile perché i nemici si sono organizzati".
- [ ] **Armature storicamente accurate** (1100-1700) + qualche fantasy.
- [ ] **Armi storicamente accurate** (1100-1700) + qualche fantasy.
- [ ] **Drop prestazioni minimappa** — controllare e profilare.
- [ ] **Tutte le classi devono avere un'abilità attiva e una passiva** — completare passe/active per ognuna delle 60 classi (alcune sono solo passive o solo active).
- [ ] **Quando si cambia classe, si mantengono tutte le passive precedenti** — game design: scorrere il path branching dà permanent passives, l'active è solo della classe corrente. Implementabile dopo UI Branch Tree.

### Doc/Reference da creare

- [ ] **lore_reference.md** — ancora da scrivere.
- [ ] **game_engine_reference** — dettagli di tutti i sistemi e meccaniche, non approfondito e "da programmatore" come codebase_reference.
- [ ] **handcrafted_maps_reference.md** — catalogo delle location handcrafted (cities/settlements/wild) col loro location_type, signoria, capital flag.

### Bug noti

- [ ] **LocaleManager.t_or()** — `TranslationServer.translate(key, _locale)` linea 47 passa `_locale` come argomento `context`, warning Godot ("Translation class doesn't handle context"). Fix: usare `LocaleManager._locale` come override locale solo se necessario, altrimenti omettere il secondo argomento.

### Promemoria a Claude

- [ ] Ad ogni modifica oggetti/classi/sites: controllare che i validators siano coerenti (ClassValidator, item validator, etc.)

### Già fatti — archive

- [x] ~~Sviluppare un crime system e ricontrollare implementazione plan_factions_system~~ ✅
- [x] ~~Schermata configurazione NPC nel CityBuilder (nome, dialoghi, reputazione, fazioni primary/secondary, love interest, dialoghi condizionali)~~ ✅
- [x] ~~Sistema bisogni (fame, sete, sonno, stanchezza, malattia)~~ ✅
- [x] ~~Branching tree per le classi~~ ✅ redesign-16l (contadino, evolves_to, ClassPickerPanel filter)
- [x] ~~Overworld v2 (WorldGenerator nuovo con Priority-Flood)~~ ✅ redesign-16a..16l
- [x] ~~Random encounter sull'overworld~~ ✅ redesign-16h
- [x] ~~Exit dalle local map al bordo invece di trigger verde~~ ✅ redesign-16i
- [x] ~~CityBuilder pipeline manuale per cities/settlements/wild~~ ✅ redesign-16i
- [x] ~~CityBuilder refactor (dead code + UI)~~ ✅ redesign-16k
