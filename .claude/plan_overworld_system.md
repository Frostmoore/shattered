# Piano: Overworld System (v2)

**Stato**: Redesign post-pivot (vedi `redesign_system.md`). Implementazione da iniziare da zero — il vecchio `WorldSkeleton` 1200×1200 sarà demolito.

**Dipendenze**: Time System (flavor) · Local Map System · Faction System (signorie ridotte)

---

## Cos'è

L'overworld v2 è una **mappa compatta tile-based 300×300** che funge da **hub di navigazione**:
- Il player cammina (turn-based) per esplorarla.
- **Nessun combat sull'overworld.** Niente encounter random.
- **Nessun bisogno consumato** mentre si cammina.
- Quando arriva su un sito (insediamento / dungeon-entrance-site / wild site), preme un tasto e **entra nella local map** corrispondente.
- **Fast-travel** disponibile su qualsiasi sito già scoperto.

Tutta la varietà di gameplay (combat, dialoghi, loot, quest, dungeon) vive nelle **local map**, non sull'overworld.

---

## Scala e dimensioni

- **Overworld: 300×300 tile = 90.000 tile** (sta interamente in RAM, niente chunk)
- 1 tile non ha una scala metrica precisa — è un'unità di viaggio astratta. Niente più conversione km↔tile.
- Schermo mostra ~170 tile per lato → l'overworld è ~2 schermate per lato. Esplorabile in pochi minuti.

**Confronto con vecchia versione:**
| Versione | Lato | Tile totali | Note |
|----------|------|-------------|------|
| v1 (rimossa) | 12.000 tile | 144.000.000 | Skeleton km-based, chunk streaming, 90s gen |
| **v2 (corrente)** | **300 tile** | **90.000** | Tutto in RAM, gen ~istantanea |

---

## Layout

L'overworld v2 ha **una sola regione geopolitica** (non multi-penisola):
- Una **regione interna o costiera unica** — la forma esatta è da decidere (penisola piccola? bacino chiuso da montagne? isola unica?)
- **3 signorie** territoriali in Voronoi semplificato (non più 10+chiesa)
- **1 Canone** non-territoriale (la chiesa esiste come faction trasversale, non occupa territorio)
- Ecoregioni: **mantenute** dal vecchio design (12 tipi: sea, coast, plains, riverland, hills, forest, dense_forest, wetlands, highlands, mountain, mountain_peak, dry_hills) — danno colore al biome di ogni tile

Forma proposta (da confermare): una regione di **terraferma con accesso costiero su almeno un lato**, montagne al bordo opposto, fiumi che attraversano. Niente isole multiple (overcomplicate per 300×300).

---

## Contenuto sull'overworld

| Tipo | Quantità | Rappresentazione |
|------|----------|------------------|
| Città | 3-5 | Sito grande, capoluogo di signoria o santuario Canone |
| Insediamenti minori | 15-25 | Villaggi, avamposti, eremi, monasteri, mulini, fattorie fortificate |
| Dungeon entrance sites | 8-12 | Local map "ingresso" da cui si scende nel dungeon (es. una grotta visibile, una rovina di superficie con scala) |
| Siti wild | 20-30 | Foreste, grotte esterne, accampamenti banditi, rovine minori |

Tutti sono **template handcrafted piazzati proceduralmente** in base a ecoregione e signoria.

**Distanza minima tra siti**: 10-15 tile (per evitare sovrapposizioni e dare respiro al viaggio).

---

## Pipeline di generazione

Riusabile dal vecchio design **in piccolo**, dove ha senso:

1. **Shape mask** — definisce land/sea sul 300×300 (semplice: noise + smoothing, niente più multi-spine peninsula)
2. **Elevation** — gradient + noise + ridge boost (1 dorsale principale, non 3)
3. **Rivers** — 3-6 fiumi che attraversano la regione (semplificato)
4. **Ecoregions** — classify per moisture + elevation (riuso del lookup esistente)
5. **Power centers** — 3 signorie + 1 Canone capitale, con Voronoi semplificato
6. **Site placement** — anchor-based per insediamenti / dungeon-entrance-sites / wild sites
7. **Roads** — MST tra città principali (riuso semplificato dell'A* lo-res)

**Tempo target di generazione**: <2 secondi (vs ~90s del vecchio).

---

## Tile rendering

- Carattere ASCII per ecoregione (mantenere palette esistente in `OverworldConstants.gd`):
  ```
  plains        →  .
  coast         →  .   (colore più tendente al sabbioso)
  riverland     →  ~
  hills         →  n
  forest        →  T
  dense_forest  →  #
  wetlands      →  %
  highlands     →  ^
  mountain      →  M
  mountain_peak →  ▲
  dry_hills     →  "
  sea           →  ~
  ```
- Overlay road = `=`, overlay river = `~` (colorato diverso da sea)
- Tile con sito = simbolo dedicato (es. `□` per insediamento, `▼` per dungeon entrance, `?` per wild non visitato)
- **Time of day** modifica palette globale (sunset arancione, night scuro) — solo flavor

---

## FOW (Fog of War)

- Bitmask 1 bit per tile su `WorldData.world_revealed_tiles` → **11.250 byte** (vs 18 MB della v1)
- Esplorata = visibile in colori dimezzati
- Non esplorata = nera
- FOV circolare attorno al player (raggio ~10-15 tile, niente più mod ecoregione/weather/classe)

---

## Fast-travel

- Tasto dedicato → apre lista delle location scoperte
- Click su una location → time-skip cosmetico (advance day o due per flavor, niente needs decay) → player teletrasportato sul tile di quella location
- Funziona da qualsiasi tile dell'overworld
- Non disponibile dentro local map / dungeon (devi prima uscire all'overworld)

**Costo**: zero risorse, zero rischi. Il fast-travel è una **comodità UI**, non una meccanica di gioco.

---

## Sistemi rimossi

Tutto ciò che riguardava costo tile, encounter, needs, mount, gabelle è **eliminato**:

- ❌ Costo tile per ecoregione (tutti i tile costano 1 mossa)
- ❌ Mount system (compatibilità, retrieve/park, ecc.)
- ❌ Random encounter sul movimento
- ❌ Weather con effetti meccanici (resta solo display visivo se decidiamo)
- ❌ Carovane / navi (no travel system separato)
- ❌ Border crossing gabelle
- ❌ NeedsManager hook su `TimeManager.advance(...)`
- ❌ Temperature target per ecoregione
- ❌ ProximityRevealSystem (rivelazione progressiva di anchor) → semplificato: scopri un sito quando il FOV lo include
- ❌ ChunkStreamingSystem / ChunkData / ChunkGenerator (mappa intera in RAM)
- ❌ WorldSkeletonViewer (era debug del vecchio skeleton km-based) — verrà sostituito da un viewer 300×300 più semplice

---

## Strutture dati

### WorldData (autoload)
```gdscript
class_name WorldData extends Node

var world_seed: int
var land_mask: PackedByteArray         # 90.000 byte
var ecoregion: PackedByteArray         # 90.000 byte
var elevation: PackedFloat32Array      # 90.000 × 4 byte
var flags: PackedByteArray             # 90.000 byte (river, road, coast, lake)
var power_id: PackedByteArray          # 90.000 byte (0=nessuno, 1-3 signorie)
var sites: Array[Site]                 # ~50-70 entries
var world_revealed_tiles: PackedByteArray  # bitmask FOW, 11.250 byte
```

### Site
```gdscript
class_name Site extends Resource

@export var id: String
@export var position: Vector2i
@export var site_type: String          # "city" | "settlement" | "dungeon_entrance" | "wild"
@export var local_map_template: String # ID del template di local map
@export var faction_id: String         # signoria o Canone
@export var name: String               # generato proceduralmente dal pool lore
@export var discovered: bool
@export var local_map_state: Dictionary  # persistente quando il player entra
```

---

## Fasi di implementazione

### Fase 1 — Demolizione vecchio
- [ ] Rimuovere `WorldSkeleton.gd`, `WorldSkeletonGenerator.gd`, `WorldSkeletonViewer.gd`
- [ ] Rimuovere `ChunkStreamingSystem.gd`, `ChunkData.gd`, `ChunkGenerator.gd` (se creati)
- [ ] Pulire `OverworldConstants.gd` (rimuovere tile cost tables, encounter rates, mount tables)
- [ ] Pulire `GameState.gd` (rimuovere campi mount/signoria-tracking-complesso)
- [ ] Pulire `Player.gd` da `_get_move_cost_overworld` complesso (resta una semplice "1 mossa per tile")

### Fase 2 — Generator nuovo
- [x] `scripts/world/WorldGenerator.gd` (statico, ~550 righe)
- [x] Pipeline **8-step**: shape, elevation, rivers, ecoregions, power centers, voronoi, sites, roads
- [x] `WorldData` autoload con storage piatto (Fase 6 redesign)
- [x] Test viewer `scripts/debug/WorldViewer.gd` (300×300 → ImageTexture, 4 modi)

### Fase 3 — Rendering overworld (Fase 8 redesign ✅)
- [x] `OverworldMap.gd` legge da `WorldData` (no più ChunkStreaming)
- [x] `MapRenderer._draw_overworld()` disegna viewport visibile dai dati piatti
- [x] FOW bitmask globale (`WorldData.world_revealed_tiles` 11.25 KB), FOV circolare semplice raggio 12
- [x] MinimapPanel su `world_revealed_tiles`
- [x] Fast-travel UI (tasto T → lista siti scoperti → click teleport)
- [x] Site overlay: simboli dedicati per type (□ settlement, ▼ dungeon, ★ city, ? wild)
- [x] River overlay `~`, road overlay `=`
- [x] Aggiorna `current_ecoregion` + `current_signoria_id` su player move

### Fase 4 — Siti + ingresso local map (Fase 9 redesign ✅ infrastruttura)
- [x] Site placement nel WorldGenerator (Fase 7 redesign)
- [x] Player su tile sito → premi E → carica local map del sito (stub Fase 9)
- [x] Salvataggio `local_map_state` del sito al ritorno sull'overworld (via LocationRegistry._states)
- [x] Fast-travel UI → spostato in Fase 8 redesign (parte del rendering overworld)
- [ ] Template handcrafted veri (Fase 10-12 redesign): settlement, city, dungeon_entrance, wild_site

### Fase 5 — Save/load
- [ ] Salva `WorldData` interamente (è piccolo, niente streaming)
- [ ] Restore tile esplorati, sites scoperti, local_map_state per sito

---

## Verifica

- [ ] Generation < 2 secondi
- [ ] FPS stabile in rendering overworld (no chunk loading hitches)
- [ ] Esplorare 300×300 tile dura realisticamente 5-15 minuti gameplay
- [ ] 3 signorie chiaramente distinguibili nei colori politics-mode
- [ ] Tutti i siti accessibili tramite tile camminabili (no isole isolate)
- [ ] Fast-travel funzionante su tutti i siti scoperti
- [ ] Save/load preserva esplorazione + stato siti
