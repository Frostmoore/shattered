# Piano — WorldGenerator v2 (overworld 400×400 + idrologia realistica)

**Data**: 2026-05-29
**Branch**: `project-redesign`
**Stato**: PROPOSTO — da approvare prima dell'implementazione
**Predecessore**: `WorldGenerator` v1 (Fase 7, redesign-v2). Resta come reference; verrà sostituito da v2.
**Documenti correlati**: `plan_overworld_system.md` (specifica funzionale overworld), `redesign_system.md` (contesto redesign).

---

## 0. Obiettivi

### 0.1 Diagnosi v1 (problemi attuali)

| Problema | Causa nel codice v1 | Conseguenza |
|----------|---------------------|-------------|
| Mappa banale, sempre terra-nord/mare-sud | `_step_shape` con `land_bias = north_bias * 1.4 - 0.4` | Orientamento del continente fisso, niente varietà tra seed |
| Una sola dorsale, sempre allo stesso posto | `RIDGE_NORTH_Y_FRAC = 0.20` + `ridge_bonus * 0.60` | Geografia ripetitiva, montagne sempre orizzontali |
| Niente laghi | `_step_rivers` fa solo steepest descent + `break` sui pit | Bacini ignorati, niente water bodies interni |
| Fiumi che non arrivano al mare | Nessun depression filling pre-rivers | Fiumi muoiono nelle valli interne |
| Niente confluenze | Ogni source traccia indipendentemente | Fiumi paralleli, mai uniti |
| Coastline smooth | Smoothing 3×3 majority sulla mask | Coste artificiali, no penisole/baie/isole |
| Fiumi tutti uguali | Niente flow accumulation | Visivamente piatti, niente "fiume principale vs affluente" |

### 0.2 Goal funzionali

- **Continente variato**: forma diversa per ogni seed (penisole, baie, golfi, isole offshore opzionali)
- **2-3 catene montuose** orientate liberamente (non più 1 orizzontale fissa)
- **2-8 laghi** naturali in depressioni significative del terreno
- **5-12 fiumi** con confluenze automatiche; ogni fiume raggiunge garantito mare o lago-che-drena
- **Fiumi gerarchici**: i big-river (flow_accum alto) renderizzati 2-tile di larghezza
- **Determinismo**: stesso seed = stessa mappa, anche con +1 nuova feature

### 0.3 Goal non-funzionali

- **Performance**: generation < 2.5s su 400×400 (160k tile) in debug build
- **Memoria**: WorldData stays ~1.3 MB binary (vs 720 KB v1 — +78% dovuto al +78% tile)
- **API stabile**: `WorldData.get_tile(x, y)` retro-compatibile (aggiungiamo campi, non rimuoviamo)
- **Save/load**: binary format version bump, backward compat = "force regen" su load vecchio

---

## 1. Decisioni di design (locked-in dopo risposte utente)

| Decisione | Valore | Motivazione |
|-----------|--------|-------------|
| Dimensione mondo | 400×400 = 160.000 tile | Richiesta utente; consente più varietà sites |
| Isole offshore | **Permesse** | Blob secondari piccoli sopravvissuti al smoothing |
| Tipo laghi | **Solo drainage-lakes** (mai endorheici) | Richiesta utente. Lakes con outlet → river esce sempre verso mare |
| Big river rendering | **2-tile di larghezza** | Richiesta utente |
| Determinismo | **Seed-based, riproducibile** | Richiesta utente; ogni RNG via `seed XOR phase_seed` |
| Algoritmo depressioni | **Priority-Flood + Epsilon** (Barnes 2014) | Standard accademico, O(n log n), garantisce drainage |
| Flow algorithm | **D8 steepest descent + topo-sort accumulation** | Semplice, deterministico, confluenze naturali |
| Lake formation | **Filled basin detection post Priority-Flood** | Distingue laghi reali (depressioni grandi) dal mero pit-fill |

### 1.1 Nuove ecoregioni / flag

| Nome | Tipo | Note |
|------|------|------|
| `Ecoregion.LAKE` | enum value = 12 | Nuova ecoregione, **impassable** (no walking) |
| `FLAG_BIG_RIVER` | flag bit = 16 | Aggiuntivo a FLAG_RIVER, per rendering 2-tile |
| `FLAG_BRIDGE` | flag bit = 32 | Sui RIVER tile dove c'è un ponte. Rende il tile **walkable** (override del default river=impassable) |

`FLAG_LAKE` (=8) esisteva già in WorldData ma non era usato — ora viene popolato in Step 5.

### 1.2 Walkability rules (player movement)

| Tile / Flag | Walkable | Note |
|-------------|----------|------|
| `SEA` | ❌ | Mai (no nuoto, no barche per ora) |
| `LAKE` | ❌ | Mai (no nuoto) |
| `MOUNTAIN_PEAK` | ❌ | Mai (troppo ripido) |
| `DENSE_FOREST` | ❌ | Come v1 |
| Cell con `FLAG_RIVER` ma senza `FLAG_BRIDGE` | ❌ | Fiume non guadabile, serve un ponte |
| Cell con `FLAG_RIVER` **+** `FLAG_BRIDGE` | ✅ | Tile fiume con ponte = transitabile |
| Tutto il resto | ✅ | |

**Conseguenza chiave**: nessun site (city/settlement/dungeon/wild) può essere piazzato su tile impassable. Il filter `WorldData.is_walkable()` in Step 11 esclude automaticamente SEA/LAKE/MOUNTAIN_PEAK/DENSE_FOREST/RIVER-senza-bridge. Quindi nessun local_map entry point su acqua, picco o fiume non-pontato.

---

## 2. Modifiche schema dati

### 2.1 `OverworldConstants.gd`

```gdscript
# Modifiche:
const WORLD_SIZE_TILES   : int = 400        # era 300
const WORLD_TOTAL_TILES  : int = 160_000    # era 90_000
const FOW_BYTES          : int = 20_000     # era 11_250 (= 160k/8)

# Aggiunte:
enum Ecoregion {
    SEA = 0, COAST = 1, PLAINS = 2, RIVERLAND = 3, HILLS = 4,
    FOREST = 5, DENSE_FOREST = 6, WETLANDS = 7, HIGHLANDS = 8,
    MOUNTAIN = 9, MOUNTAIN_PEAK = 10, DRY_HILLS = 11,
    LAKE = 12,   # NUOVO
}

const ECOREGION_NAMES : Array[String] = [
    ..., "lake",  # idx 12
]

const ECOREGION_LOCALE_KEYS : Array[String] = [
    ..., "ECOREGION_LAKE",
]

const ECOREGION_CHARS : Dictionary = {
    ...
    "lake": "~",   # come river ma colore diverso
}

const ECOREGION_COLORS : Dictionary = {
    ...
    "lake": Color(0.20, 0.40, 0.65),   # più scuro/saturo del mare per distinguere
}

# Nuove costanti rendering
const BIG_RIVER_CHAR  : String = "~"        # stesso char, colore diverso
const BIG_RIVER_COLOR : Color  = Color(0.15, 0.40, 0.85)  # più saturo del normale river

# Bridge rendering (overlay sopra il river tile)
const BRIDGE_CHAR  : String = "="           # passerella in legno
const BRIDGE_COLOR : Color  = Color(0.55, 0.40, 0.20)   # marrone legno
```

### 2.2 `WorldData.gd`

```gdscript
# Nuovi flag
const FLAG_BIG_RIVER: int = 16
const FLAG_BRIDGE:    int = 32

# is_walkable() v2: aggiornata per LAKE impassable + RIVER-senza-bridge impassable.
func is_walkable(x: int, y: int) -> bool:
    if not is_initialized or not in_bounds(x, y):
        return false
    var i: int = idx(x, y)
    var eco: int = ecoregion[i]
    if eco == _OvConsts.Ecoregion.SEA \
            or eco == _OvConsts.Ecoregion.LAKE \
            or eco == _OvConsts.Ecoregion.MOUNTAIN_PEAK \
            or eco == _OvConsts.Ecoregion.DENSE_FOREST:
        return false
    var f: int = flags[i]
    if (f & FLAG_RIVER) != 0 and (f & FLAG_BRIDGE) == 0:
        return false
    return true

# Bump version per detect save vecchi
const FORMAT_VERSION: int = 2   # era 1

# Backward compat: se versione caricata < 2 → return false (forza regen del world)
# Il save personaggio resta valido, solo il world va rigenerato (improbabile in pratica
# data la fase pre-release del gioco).
```

I campi transient `flow_dir` e `flow_accum` **NON sono serializzati**: vengono usati solo durante generation e poi scartati. Le info derivate (river/lake flags, ecoregion) sì.

### 2.3 `Site.gd`

Nessuna modifica al modello Site. Tutti i tipi esistenti restano validi.

### 2.4 `GameState.gd`

Nessuna modifica diretta. `current_signoria_id` continua a funzionare via `power_id` lookup.

---

## 3. Pipeline 11-step dettagliata

### Step 1 — Shape mask v2 (multi-blob radial + domain warp)

**Obiettivo**: generare una land/sea mask con forma organica, no più bias direzionale.

**Input**: phase_seed
**Output**: `WorldData.ecoregion[i]` = PLAINS (land) o SEA. `FLAG_COAST` su land-adjacent-to-sea.

**Parametri**:
- `N_BLOBS_MIN = 2, N_BLOBS_MAX = 4` (numero blob continente)
- `BLOB_RADIUS_MIN_FRAC = 0.20, BLOB_RADIUS_MAX_FRAC = 0.35` (raggio relativo al world size)
- `BLOB_CENTER_MARGIN = 0.20` (i centri stanno tra 20% e 80% del mondo)
- `ISLAND_BLOB_CHANCE = 0.40` (40% chance di un blob piccolo offshore)
- `ISLAND_RADIUS_FRAC = 0.05..0.10`
- `WARP_AMPLITUDE = 25.0` (in tile)
- `DETAIL_NOISE_AMP = 0.30`

**Algoritmo**:

```
rng = RandomNumberGenerator(phase_seed)
n_blobs = rng.randi_range(N_BLOBS_MIN, N_BLOBS_MAX)
blobs = []

# Blob principali
for i in n_blobs:
    bx = rng.randf_range(0.20, 0.80) * w
    by = rng.randf_range(0.20, 0.80) * w
    br = rng.randf_range(0.20, 0.35) * w
    blobs.append({pos: Vector2(bx, by), radius: br, is_island: false})

# Eventuale blob isolato (isola offshore)
if rng.randf() < 0.40:
    # Cerca posizione lontana dai blob principali
    for tries in 20:
        ix = rng.randf_range(0.10, 0.90) * w
        iy = rng.randf_range(0.10, 0.90) * w
        ir = rng.randf_range(0.05, 0.10) * w
        min_d = INF
        for b in blobs: min_d = min(min_d, dist((ix,iy), b.pos) - b.radius)
        if min_d > ir + 15.0:   # gap di 15 tile
            blobs.append({pos: (ix, iy), radius: ir, is_island: true})
            break

# Noise warp + detail
warp_x = FastNoiseLite(seed=phase_seed XOR 0xA1, freq=0.008, octaves=2)
warp_y = FastNoiseLite(seed=phase_seed XOR 0xB2, freq=0.008, octaves=2)
detail = FastNoiseLite(seed=phase_seed XOR 0xC3, freq=0.020, octaves=3)

land_mask = PackedByteArray(n)
for y in w:
    for x in w:
        wx = float(x) + warp_x.get_noise_2d(x, y) * WARP_AMPLITUDE
        wy = float(y) + warp_y.get_noise_2d(x, y) * WARP_AMPLITUDE
        
        # Per ogni blob: 1.0 - (dist normalizzata al raggio). >0 = dentro, <0 = fuori.
        # Prendi il MASSIMO (così basta essere dentro un solo blob).
        max_inside = -INF
        for b in blobs:
            d = Vector2(wx - b.pos.x, wy - b.pos.y).length() / b.radius
            inside = 1.0 - d
            max_inside = max(max_inside, inside)
        
        n = detail.get_noise_2d(x, y)   # -1..1
        score = max_inside + n * DETAIL_NOISE_AMP
        land_mask[y*w + x] = 1 if score > 0.0 else 0

# Smoothing 3×3 majority ×2 pass (come v1, mantiene coste navigabili)
# NOTA: in v2 il smoothing è solo 1 pass invece di 2 → coastline più frattale
for pass_i in 1:
    [come v1]

# Scrivi PLAINS/SEA in ecoregion, mark coast
for i: ecoregion[i] = PLAINS if land[i] else SEA
mark_coast()  # land adj 4-conn a sea → FLAG_COAST
```

**Edge case**:
- Se tutti i blob cadono troppo vicini al bordo → niente. Lascia che capiti, l'utente capirà che ha un seed strano e rerolla.
- Blob isola che si sovrappone al mainland dopo warp: ok, diventa una penisola.
- Smoothing single-pass può lasciare 1-2 isolette di 1-2 tile: ok per "scogli", non interferiscono.

**Verifica**: Eseguire 5 seed diversi → 5 forme percettibilmente diverse di continente.

---

### Step 2 — Elevation v2 (multi-ridge)

**Obiettivo**: assegnare elevation 0..1 alla terra, con 2-3 catene montuose orientate liberamente.

**Input**: phase_seed, shape mask già scritta.
**Output**: `WorldData.elevation[i]` ∈ [0.02, 1.0] su land, 0.0 su sea.

**Parametri**:
- `N_RIDGES_MIN = 2, N_RIDGES_MAX = 3`
- `RIDGE_CONTROL_POINTS = 3..5` per spina
- `RIDGE_INFLUENCE_RADIUS = 35.0` tile (dist max per ridge bonus)
- `RIDGE_BONUS_WEIGHT = 0.55`
- `NOISE_LO_FREQ = 0.008`, `NOISE_HI_FREQ = 0.025`
- `BASE_ELEV = 0.20`
- `COAST_ELEV_CAP = 0.12`

**Algoritmo**:

```
rng = RandomNumberGenerator(phase_seed)
ridges = []
n_ridges = rng.randi_range(N_RIDGES_MIN, N_RIDGES_MAX)

# Genera spine come polilinee. Control points all'interno della terra.
land_cells = [tutti i (x,y) dove ecoregion == PLAINS, escludendo COAST]
for r in n_ridges:
    cp_count = rng.randi_range(3, 5)
    ridge_points = []
    # Primo control point: random nella terra interna
    p0 = random_pick(land_cells)
    ridge_points.append(p0)
    # Punti successivi: random walk di lunghezza ~30-50 tile
    for k in cp_count - 1:
        prev = ridge_points[-1]
        # direzione random ma con bias di continuità (~40 gradi spread)
        angle = rng.randf_range(0, TAU)
        if k > 0:
            prev_dir = angle_of(ridge_points[-1] - ridge_points[-2])
            angle = prev_dir + rng.randf_range(-0.7, 0.7)   # ~40°
        length = rng.randf_range(30, 50)
        nx = prev.x + cos(angle) * length
        ny = prev.y + sin(angle) * length
        # Snap to land
        candidate = clamp_to_world(nx, ny)
        if not is_land(candidate): candidate = nearest_land(candidate, max_search=10)
        ridge_points.append(candidate)
    ridges.append(ridge_points)

noise_lo = FastNoiseLite(seed=phase_seed XOR 0x10, freq=0.008, oct=3)
noise_hi = FastNoiseLite(seed=phase_seed XOR 0x20, freq=0.025, oct=4)

for y in w:
    for x in w:
        i = y*w + x
        if ecoregion[i] == SEA: elevation[i] = 0.0; continue
        
        # Min distance to any ridge segment
        min_dist = INF
        for ridge in ridges:
            for seg in 0..ridge.size-2:
                d = point_to_segment_dist(Vector2(x,y), ridge[seg], ridge[seg+1])
                min_dist = min(min_dist, d)
        
        ridge_bonus = clamp(1.0 - min_dist / RIDGE_INFLUENCE_RADIUS, 0.0, 1.0)
        # Ease-in cubico per dorsali più marcate al centro
        ridge_bonus = ridge_bonus * ridge_bonus * (3.0 - 2.0 * ridge_bonus)
        
        n_lo = (noise_lo.get_noise_2d(x, y) + 1.0) * 0.5
        n_hi = (noise_hi.get_noise_2d(x, y) + 1.0) * 0.5
        noise_mix = n_lo * 0.6 + n_hi * 0.4
        
        elev = BASE_ELEV + ridge_bonus * RIDGE_BONUS_WEIGHT + noise_mix * 0.25
        
        if (flags[i] & FLAG_COAST) != 0:
            elev = min(elev, COAST_ELEV_CAP)
        elevation[i] = clamp(elev, 0.02, 1.0)
```

**Edge case**:
- Se `nearest_land` non trova nulla → il control point resta sul mare. Il segmento finisce nel mare, ridge bonus naturalmente decresce → no problema.
- 2 ridge che si intersecano: ok, è realistico (catena a Y).

**Verifica**: viewer debug renderizzato in topo-mode mostra 2-3 spine distinguibili, non più una sola.

---

### Step 3 — Coast detection (rifinitura)

**Obiettivo**: marcare FLAG_COAST su land adiacente a sea, considerando shape post-smoothing.

**Già fatto in Step 1** (`mark_coast()` chiamato alla fine). Step 3 esiste come fase logica ma non ha codice dedicato; è il `mark_coast()` di Step 1 nella sua forma finale.

---

### Step 4 — Priority-Flood + Epsilon

**Obiettivo**: garantire che ogni tile land abbia un percorso downhill al mare. Riempire le depressioni con +ε.

**Input**: `elevation` post-Step 2.
**Output**: `elevation` modificato (depressioni riempite); side-array `was_filled[i]: bool` (per Step 5 lake detection).

**Algoritmo** (Barnes-Lehman-Mulla 2014, "Priority-Flood + Epsilon"):

```
EPS = 1e-5
n = WORLD_TOTAL_TILES

# Snapshot per lake detection
elevation_orig = elevation.duplicate()
was_filled = PackedByteArray(n)   # 1 = cella alzata dal flood

open_heap = MinHeap()    # (priority=elevation, idx) — min-heap
pit_queue = []           # FIFO di idx
closed = PackedByteArray(n)

# Push all SEA cells onto Open (sono gli outlet)
for i in n:
    if ecoregion[i] == SEA:
        open_heap.push(elevation[i], i)
        closed[i] = 1

# Flood inland
while open_heap not empty or pit_queue not empty:
    if pit_queue not empty:
        c_idx = pit_queue.pop_front()
    else:
        c_idx, _ = open_heap.pop()
    cx, cy = idx_to_xy(c_idx)
    
    # 4-connected D4 (sufficienti per drainage topologico)
    for off in [(-1,0),(1,0),(0,-1),(0,1)]:
        nx = cx + off.x; ny = cy + off.y
        if not in_bounds(nx, ny): continue
        n_idx = ny*w + nx
        if closed[n_idx]: continue
        closed[n_idx] = 1
        
        if elevation[n_idx] <= elevation[c_idx]:
            # depression — alza appena sopra il vicino corrente
            elevation[n_idx] = elevation[c_idx] + EPS
            was_filled[n_idx] = 1
            pit_queue.push(n_idx)
        else:
            open_heap.push(elevation[n_idx], n_idx)
```

**Strutture dati**:
- `MinHeap` implementato come binary heap in array di `[priority, value]`. Operazioni push/pop O(log n). Implementazione ~40 righe GDScript.
- `pit_queue` come Array semplice (FIFO via append + pop_front). Per 160k tile l'overhead è accettabile.

**Edge case**:
- Tile completamente isolati (es. isola di 1 tile dopo smoothing): il flood non li raggiunge (no border sea adj). Soluzione: prima del flood, scan iniziale → ogni land tile che ha tutti i vicini=sea è uno scoglio. Marcalo come elevazione bassa (=0.05) e push in open_heap come outlet locale.

**Verifica**: dopo lo step, per ogni land tile, esiste un vicino D4 con elevation strettamente minore. Test runtime: `assert(no land tile is local minimum)`.

**Perf**: O(n log n). Stima 300-400ms per 160k tile.

---

### Step 5 — Lake detection (filled-basin → lago)

**Obiettivo**: convertire i bacini riempiti significativi in laghi navigabili.

**Input**: `elevation` (post-fill), `elevation_orig`, `was_filled`.
**Output**: tile con `ecoregion = LAKE` + `flags |= FLAG_LAKE`.

**Parametri**:
- `LAKE_DEPTH_MIN = 0.02` (cella era almeno 0.02 più bassa del livello fill)
- `LAKE_MIN_AREA = 8` (cluster ≥ 8 tile contigui)

**Algoritmo**:

```
# Step 5a: trova celle "fill significativo"
lake_candidate = PackedByteArray(n)
for i in n:
    if ecoregion[i] == SEA: continue
    if was_filled[i] == 0: continue
    if (elevation[i] - elevation_orig[i]) >= LAKE_DEPTH_MIN:
        lake_candidate[i] = 1

# Step 5b: BFS flood-fill cluster
visited = PackedByteArray(n)
clusters = []
for i in n:
    if lake_candidate[i] == 0: continue
    if visited[i]: continue
    cluster = []
    queue = [i]
    while queue not empty:
        c = queue.pop_front()
        if visited[c]: continue
        visited[c] = 1
        cluster.append(c)
        cx, cy = idx_to_xy(c)
        for off in [(-1,0),(1,0),(0,-1),(0,1)]:
            nx, ny = cx+off.x, cy+off.y
            if not in_bounds(nx, ny): continue
            n_idx = ny*w + nx
            if lake_candidate[n_idx] and not visited[n_idx]:
                queue.append(n_idx)
    if cluster.size >= LAKE_MIN_AREA:
        clusters.append(cluster)

# Step 5c: applica LAKE eco + flag
for cluster in clusters:
    for c_idx in cluster:
        ecoregion[c_idx] = LAKE
        flags[c_idx] |= FLAG_LAKE
```

**Razionale tecnico**:
- Solo bacini "veri" (depressione profonda + area ampia) diventano laghi. Le piccole concavità riempite con +ε restano PLAINS.
- Il lago drena al mare automaticamente perché `elevation` post-fill è monotona decrescente verso il mare (proprietà di Priority-Flood). L'outlet del lago è il primo tile fuori dal cluster a elevation = filled-level.

**Edge case**:
- Cluster sul confine con il mare: improbabile (sea cells sono già outlet). Se succede → cluster piccolo, filtrato da LAKE_MIN_AREA.
- Due bacini adiacenti ma con outlet diversi: BFS li separa correttamente perché lake_candidate condition è su `was_filled + depth_diff`, e la frontiera ha celle non-filled.

**Verifica**: viewer debug mostra 2-8 laghi su seed tipici, ognuno > 8 tile, con outlet visibile.

---

### Step 6 — Flow direction (D8)

**Obiettivo**: per ogni land tile, determinare l'idx del vicino D8 a cui drena.

**Input**: `elevation` (post Priority-Flood, monotona).
**Output**: `flow_dir: PackedInt32Array(n)`. `-1` per SEA/LAKE (no outflow per LAKE = trattato come sink).

NOTA SU LAKE: il lago è un sink locale per il flow algorithm. L'outlet del lago è gestito separatamente: durante Step 8 (rivers) tracciamo un river dal centro/border del lago verso il prossimo tile più basso che NON è LAKE.

**Algoritmo**:

```
DIAG_COST = sqrt(2)
flow_dir = PackedInt32Array(n) filled with -1
for i in n:
    if ecoregion[i] == SEA or ecoregion[i] == LAKE:
        continue
    cx, cy = idx_to_xy(i)
    ce = elevation[i]
    best_slope = 0.0
    best_n = -1
    for off in 8_neighbors:
        nx, ny = cx+off.x, cy+off.y
        if not in_bounds(nx, ny): continue
        n_idx = ny*w + nx
        ne = elevation[n_idx]
        if ne >= ce: continue
        dist = DIAG_COST if (off.x != 0 and off.y != 0) else 1.0
        slope = (ce - ne) / dist
        if slope > best_slope:
            best_slope = slope
            best_n = n_idx
    flow_dir[i] = best_n
```

**Edge case**:
- Cella con tutti i vicini ≥ ce: impossibile dopo Priority-Flood (eccetto SEA/LAKE già skippate). Se capita = bug, abort generation.

**Verifica**: per ogni land tile non-LAKE, `flow_dir[i] >= 0`.

---

### Step 7 — Flow accumulation

**Obiettivo**: calcolare per ogni tile quante celle a monte drenano attraverso (= "portata" del fiume).

**Input**: `flow_dir`.
**Output**: `flow_accum: PackedFloat32Array(n)`. 1.0 sui sources, cresce verso valle.

**Algoritmo** (topological sort by elevation desc):

```
flow_accum = PackedFloat32Array(n) filled with 1.0   # 1 unità pioggia per cella

# Sort celle land per elevation DESCENDING
# Usa indici, non copia delle elevation
indices = []
for i in n:
    if ecoregion[i] != SEA and ecoregion[i] != LAKE:
        indices.append(i)
indices.sort_custom(func(a, b): return elevation[a] > elevation[b])

# Pour downstream
for i in indices:
    target = flow_dir[i]
    if target != -1:
        flow_accum[target] += flow_accum[i]
```

**Perf**: O(n log n) per il sort. ~200ms su 160k.

**Verifica**: il tile foce del fiume più grande ha `flow_accum` ≥ N (dove N = area del bacino drenante).

---

### Step 8 — Rivers (threshold) + Big rivers (2-tile thickening)

**Obiettivo**: marcare FLAG_RIVER e FLAG_BIG_RIVER. Espandere big river a 2 tile di larghezza per rendering.

**Input**: `flow_accum`, `flow_dir`, lake clusters da Step 5.
**Output**: `flags[i] |= FLAG_RIVER` (e opzionale FLAG_BIG_RIVER).

**Parametri**:
- `RIVER_THRESHOLD = 80` (calibrare empiricamente; 80 tile drenanti = ruscello stabile)
- `BIG_RIVER_THRESHOLD = 400`

**Algoritmo**:

```
# 8a. Mark river/big_river by threshold
for i in n:
    if ecoregion[i] == SEA: continue
    # LAKE non si flagga river (è già water), MA il river entra e esce dal lago
    if ecoregion[i] == LAKE: continue
    if flow_accum[i] >= BIG_RIVER_THRESHOLD:
        flags[i] |= FLAG_RIVER | FLAG_BIG_RIVER
    elif flow_accum[i] >= RIVER_THRESHOLD:
        flags[i] |= FLAG_RIVER

# 8b. Big river thickening: per ogni tile BIG_RIVER, espandi a 1 vicino perpendicolare al flow.
# Direzione perpendicolare scelta deterministicamente via parity (x+y) % 2.
for i in n:
    if (flags[i] & FLAG_BIG_RIVER) == 0: continue
    fd = flow_dir[i]
    if fd == -1: continue
    cx, cy = idx_to_xy(i)
    fx, fy = idx_to_xy(fd)
    dx, dy = fx - cx, fy - cy
    
    # Perpendicolari (in 2D): (-dy, dx) e (dy, -dx)
    perp_a = (-dy, dx)
    perp_b = (dy, -dx)
    chosen = perp_a if (cx + cy) % 2 == 0 else perp_b
    
    nx, ny = cx + chosen.x, cy + chosen.y
    if not in_bounds(nx, ny): continue
    n_idx = ny*w + nx
    # Solo se è land e non già water/peak
    if ecoregion[n_idx] in [SEA, LAKE, MOUNTAIN_PEAK]: continue
    if flags[n_idx] & FLAG_RIVER: continue   # già fiume, skip
    flags[n_idx] |= FLAG_RIVER   # non BIG, solo "river-adj"

# 8c. Lake outflow: per ogni lago, trova outlet tile e marca il river che esce
# (l'outlet dovrebbe già essere FLAG_RIVER per Step 8a se il lago accumula abbastanza,
# ma garantiamolo esplicitamente)
for cluster in lake_clusters:
    outlet_idx = find_lake_outlet(cluster)   # cella adj al cluster con elev minore
    if outlet_idx != -1:
        flags[outlet_idx] |= FLAG_RIVER
```

**Edge case**:
- Big river adiacente al mare (foce): la cella perp può cadere nel mare → skip (controllo nel branch).
- Big river adiacente a un altro big river: skip per non disegnare 4-tile larghezza.
- Big river vicino a una montagna: l'espansione perpendicolare può cadere su MOUNTAIN_PEAK → skip.

**Verifica**:
- River count: 5-12 fiumi visibili in viewer debug.
- Confluenze: visibili come tile con flow_accum che salta da N a N+M (un secondo affluente).
- Big rivers: 1-3 fiumi principali con rendering 2-tile.
- Ogni river termina nel mare o in un lago (e dal lago un altro river esce).

---

### Step 9 — Ecoregions (con LAKE)

**Obiettivo**: classificare ogni tile in ecoregione. Riusa logica v1 con aggiunte per LAKE.

**Input**: `elevation`, `flags`, lake clusters.
**Output**: `ecoregion[i]` finalizzato.

**Algoritmo**:

```
# Lake already set in Step 5 — NON sovrascrivere
# Per le altre celle land, classificazione standard
dist_sea = BFS_distance(sources = SEA cells)
dist_river = BFS_distance(sources = FLAG_RIVER | FLAG_LAKE cells)

noise = FastNoiseLite(phase_seed XOR 0xF0, freq=0.025, oct=3)

for i in n:
    if ecoregion[i] == SEA: continue
    if ecoregion[i] == LAKE: continue   # già classificato
    
    ds_norm = clamp(dist_sea[i] / 60.0, 0, 1)
    dr_norm = clamp(dist_river[i] / 30.0, 0, 1)
    sea_moist = 1.0 - ds_norm
    river_moist = 1.0 - dr_norm
    noise_moist = (noise.get_noise_2d(x,y) + 1.0) * 0.5
    moisture = clamp(0.20 + 0.40 * sea_moist + 0.40 * river_moist + 0.15 * noise_moist, 0, 1)
    
    elev = elevation[i]
    f = flags[i]
    eco = PLAINS
    
    if (f & FLAG_COAST) != 0:        eco = COAST
    elif (f & FLAG_RIVER) != 0:      eco = RIVERLAND
    elif elev > 0.88:                eco = MOUNTAIN_PEAK
    elif elev > 0.70:                eco = MOUNTAIN
    elif elev > 0.55:                eco = HIGHLANDS
    elif elev > 0.38:
        if moisture > 0.65:           eco = FOREST
        elif moisture < 0.30:         eco = DRY_HILLS
        else:                          eco = HILLS
    else:
        if elev < 0.15 and moisture > 0.70: eco = WETLANDS
        elif moisture > 0.65:               eco = FOREST
        elif moisture < 0.25:                eco = DRY_HILLS
        else:                                 eco = PLAINS
    
    ecoregion[i] = eco

# Dense forest pass: forest cells con >=6 vicini forest → DENSE_FOREST (come v1)
```

**Cambiamenti vs v1**:
- `dist_river` ora include FLAG_LAKE come source (così le terre intorno al lago sono più umide → riverland/wetlands/forest)
- Niente classificazione altre per LAKE (già fatto)

---

### Step 10 — Power centers (come v1, con bonus near-lake/river)

**Obiettivo**: scegliere 4 power center (cattedra + 3 signorie). Logica v1 con piccole modifiche.

**Modifiche vs v1**:
- Bonus +1.5 score se `dist_to_lake <= 5` (i laghi sono ottimi siti urbani)
- Bonus +2.0 (già esistente) se `FLAG_RIVER` su cella
- `MIN_CITY_DIST = 45` (era 35) — scala più grande, più spazio fra capoluoghi

```
# Score function:
score = 0
match eco:
    PLAINS:    +4.0
    RIVERLAND: +3.0
    HILLS:     +2.0
    COAST:     +1.5
    FOREST:    +0.5
    HIGHLANDS: +0.5
    DRY_HILLS: +1.0
if FLAG_RIVER: +2.0
if dist_to_lake <= 5: +1.5      # NUOVO
if dist_sea > 30: +1.5
edge_penalty: come v1
```

---

### Step 11 — Voronoi + Sites + Bridges + Roads

#### 11a. Voronoi

Identico a v1, ma con LAKE come impassable (`cost = 1e9`). I confini di signoria possono attraversare fiumi (i fiumi non bloccano il territorio politico, solo il movimento fisico del player).

#### 11b. Sites placement

**Filtro chiave**: `WorldData.is_walkable(pos)` deve essere true. Questo esclude automaticamente:
- SEA / LAKE / MOUNTAIN_PEAK / DENSE_FOREST
- Tile con FLAG_RIVER (senza bridge, dato che i bridge non sono ancora piazzati a questo punto)

**Conseguenza**: nessun city/settlement/dungeon/wild su acqua, picco, foresta densa o fiume. Niente local_map entry point su tile impassable.

Tweak score (vs v1):
- Settlement candidate: score boost +1.0 se `dist_to_river <= 3` oppure `dist_to_lake <= 5` (i centri preferiscono stare vicini all'acqua, anche se non SOPRA l'acqua)
- Cities: piazzate su power center (come v1). **Safety check**: se la cella del power center non è walkable (es. cade per puro pelo su un river tile dopo il routing), pick la nearest walkable cell entro 5 tile.
- Dungeon entrance: nessuna modifica algoritmica oltre al filtro walkable
- Wild site: nessuna modifica algoritmica oltre al filtro walkable

#### 11c. Bridges placement (NUOVO)

**Obiettivo**: piazzare ponti sui fiumi vicini agli insediamenti, garantendo accesso del player attraverso i fiumi (altrimenti impassable).

**Input**: sites (cities + settlements), tile con FLAG_RIVER.
**Output**: `flags[i] |= FLAG_BRIDGE` sui tile selezionati. Quei tile diventano walkable.

**Parametri**:
- `MAX_BRIDGE_DIST = 20` (tile) — distanza max fra fiume e site per spawnare un ponte
- `MIN_BRIDGE_SPACING = 8` (tile) — distanza minima fra ponti per evitare cluster
- `BRIDGE_PRIORITY_TYPES = [CITY, SETTLEMENT]` (no ponti dedicati a dungeon/wild)

**Algoritmo**:

```
# Per ogni site rilevante, trova il river tile più vicino
candidate_bridges = []
for site in WorldData.sites:
    if site.site_type not in BRIDGE_PRIORITY_TYPES: continue
    
    best_river_idx = -1
    best_dist = INF
    for i in n:
        if (flags[i] & FLAG_RIVER) == 0: continue
        if ecoregion[i] == LAKE: continue        # le celle del lago non sono bridgeable
        rx, ry = idx_to_xy(i)
        d = abs(rx - site.pos.x) + abs(ry - site.pos.y)    # manhattan
        if d < best_dist:
            best_dist = d
            best_river_idx = i
    
    if best_river_idx != -1 and best_dist <= MAX_BRIDGE_DIST:
        candidate_bridges.append({river_idx: best_river_idx, dist: best_dist, site: site})

# Sort by dist asc: priorità ai ponti più "naturali" (più vicini al loro site)
candidate_bridges.sort_custom(func(a, b): return a.dist < b.dist)

# Piazza con spacing minimo (evita cluster di ponti su stesso fiume)
placed_positions = []
for c in candidate_bridges:
    pos = Vector2i(idx_to_x(c.river_idx), idx_to_y(c.river_idx))
    too_close = false
    for p in placed_positions:
        dx = pos.x - p.x; dy = pos.y - p.y
        if dx*dx + dy*dy < MIN_BRIDGE_SPACING * MIN_BRIDGE_SPACING:
            too_close = true; break
    if not too_close:
        flags[c.river_idx] |= FLAG_BRIDGE
        placed_positions.append(pos)
```

**Edge case**:
- Site senza river vicino entro 20 tile: no ponte per quel site. Le roads gireranno attorno (lungo coste / lake-shore) — oppure il site resta isolato e si raggiunge solo via fast-travel.
- Big river thickening (Step 8b) ha marcato 2 tile come FLAG_RIVER (uno principale + uno espanso): il bridge va solo sul tile con FLAG_BIG_RIVER. Il tile espanso resta river-only impassable. Visivamente il ponte appare "non coprire" tutta la larghezza, ma è accettabile a livello ASCII (passi sopra al `~` e a fianco c'è ancora `~` ma il player movement lo evita).
- Lake outflow tile (river che esce dal lago): può ricevere bridge come qualsiasi altro river tile.
- Cluster di settlement vicini (es. 3 a 15 tile fra loro lungo lo stesso fiume): `MIN_BRIDGE_SPACING` ne lascia 1-2.

**Output atteso**: 2-6 ponti per mappa tipica (1 per city + 1-3 settlement entro 20 tile da un fiume).

**Verifica**:
- Ogni cella con FLAG_BRIDGE ha anche FLAG_RIVER.
- `is_walkable()` ritorna `true` su tile bridge.
- Almeno 1 ponte presente in mappe con ≥3 settlement e ≥2 fiumi.

#### 11d. Roads

A* cost-weighted come v1, con regole aggiornate per i nuovi tile impassable + bridge:

| Tile / Flag | Cost road |
|-------------|-----------|
| SEA | 1e9 (impassable) |
| LAKE | 1e9 (impassable) |
| MOUNTAIN_PEAK | 1e9 (impassable) |
| DENSE_FOREST | 1e9 (impassable) |
| FLAG_RIVER senza FLAG_BRIDGE | 1e9 (impassable — non si attraversa il fiume) |
| FLAG_RIVER + FLAG_BRIDGE | base ecoregion cost (es. PLAINS = 1.0) — ponte transitabile |
| Tutto il resto | come v1 (PLAINS=1.0, HILLS=1.5, FOREST=2.0, HIGHLANDS=3.0, ecc.) |
| Convergenza: cella già FLAG_ROAD | cost ×0.3 (come v1) |

**Conseguenza naturale**: le roads convergono verso i ponti, perché sono gli unici river-crossing point. Una road che cerca di connettere due city su sponde opposte del fiume passerà necessariamente per il ponte.

**Note**:
- Le roads NON spawnano nuovi ponti — usano solo quelli già piazzati in Step 11c.
- Se due city sono separate da un fiume senza ponte raggiungibile (es. fiume troppo lontano da tutti i settlement intermedi), l'A* dell'MST edge fallisce → quell'edge non viene tracciato. I due hub restano disconnessi via road ma raggiungibili via fast-travel. Per evitare totalmente questo caso: aumentare `MAX_BRIDGE_DIST` a 30+, o aggiungere un fallback "spawn forced bridge sul fiume più vicino al midpoint dei due city" (out of scope per v2 base, eventuale tuning futuro).

---

## 4. Rendering & UI

### 4.1 `MapRenderer._draw_overworld()`

Ordine di overlay (basso → alto): ecoregion → road → river/big_river → bridge → site marker.

```gdscript
# Nuova ecoregione LAKE:
"lake": ("~", Color(0.20, 0.40, 0.65))   # più scuro del mare

# River vs Big River (overlay sopra l'ecoregione base):
if flag & FLAG_BIG_RIVER:
    char = "~"; color = Color(0.15, 0.40, 0.85)   # blu saturo
elif flag & FLAG_RIVER:
    char = "~"; color = Color(0.25, 0.50, 0.85)   # blu standard

# Bridge overlay (sopra il river — sostituisce il ~):
if flag & FLAG_BRIDGE:
    char = "="; color = Color(0.55, 0.40, 0.20)   # marrone legno
```

Site markers invariati (★ □ ▼ ?). Il bridge ha priorità sopra il river overlay — sul tile bridge l'utente vede `=` marrone invece di `~` blu, indicando visivamente "qui passi".

### 4.2 `MinimapPanel.refresh_image()`

Modifiche:
- `Ecoregion.LAKE` colore proprio in `ECOREGION_COLORS["lake"]`
- River drawn in colore blu chiaro (un po' più saturo per big river ma a livello minimap il dettaglio si perde)

### 4.3 LoadingScreen UI (nuovo)

**Obiettivo**: mostrare una progress bar animata durante la generazione del mondo (~2s). Senza UI il giocatore vede freeze; con UI ha feedback visivo.

#### 4.3.1 Architettura

- **`scenes/ui/LoadingScreen.tscn`** + script `scripts/ui/LoadingScreen.gd`
- CanvasLayer `layer = 100` (sopra ogni altra UI)
- Modale (blocca input)
- Visibile solo durante `WorldGenerator.generate(seed)`, autodismiss al termine

#### 4.3.2 Refactor WorldGenerator: RefCounted → Node autoload

Per supportare `await` (yield al main loop tra step → UI ridisegnata), `WorldGenerator` deve essere un Node (non RefCounted statico).

```gdscript
# scripts/world/generators/WorldGenerator.gd
extends Node
class_name WorldGeneratorClass    # nome class per evitare collisione

signal progress_updated(label: String, fraction: float)
signal generation_finished()

# Mappatura step → progress (cumulativo, fine-step)
const STEP_PROGRESS: Array = [
    {label = "Inizializzazione…",          frac = 0.00},
    {label = "Costa e continente…",        frac = 0.07},
    {label = "Catene montuose…",           frac = 0.19},
    {label = "Riempimento depressioni…",   frac = 0.36},
    {label = "Formazione laghi…",          frac = 0.38},
    {label = "Direzioni di flusso…",       frac = 0.42},
    {label = "Accumulo fiumi…",            frac = 0.52},
    {label = "Tracciamento fiumi…",        frac = 0.54},
    {label = "Ecoregioni…",                frac = 0.66},
    {label = "Centri di potere…",          frac = 0.70},
    {label = "Confini delle signorie…",    frac = 0.89},
    {label = "Insediamenti…",              frac = 0.93},
    {label = "Ponti…",                     frac = 0.94},
    {label = "Strade…",                    frac = 1.00},
]

# Coroutine async
func generate(seed: int) -> void:
    var t0 = Time.get_ticks_msec()
    WorldData.initialize(seed)
    
    _emit_step(0)
    await get_tree().process_frame    # yield → UI redraw
    
    _step_shape(seed ^ SEED_SHAPE)
    _emit_step(1)
    await get_tree().process_frame
    
    _step_elevation(seed ^ SEED_ELEV)
    _emit_step(2)
    await get_tree().process_frame
    
    _step_priority_flood(seed ^ SEED_PFLOOD)
    _emit_step(3)
    await get_tree().process_frame
    
    # ... (un await per step)
    
    _step_roads(seed ^ SEED_ROADS)
    _emit_step(13)
    
    print("[WorldGenerator] done in %d ms" % [Time.get_ticks_msec() - t0])
    generation_finished.emit()


func _emit_step(idx: int) -> void:
    var entry: Dictionary = STEP_PROGRESS[idx]
    progress_updated.emit(entry.label, entry.frac)
```

Registrato come autoload in `project.godot`:
```
WorldGenerator="*res://scripts/world/generators/WorldGenerator.gd"
```

**Nota perf**: l'`await get_tree().process_frame` aggiunge ~16ms per yield (1 frame @60fps). Con 14 yields → ~225ms extra. Total generation diventa ~2.3s — accettabile dato il feedback UI.

#### 4.3.3 Scene structure

```
LoadingScreen (CanvasLayer, layer=100)
├── BackgroundOverlay (ColorRect, full screen, Color(0, 0, 0, 1.0))
└── CenterContainer (anchors full)
    └── Panel (PanelContainer, StyleBoxFlat dark + gold border)
        └── VBoxContainer (separation 12)
            ├── Title (Label "Generazione del Mondo", 18px gold)
            ├── Spacer (Control, custom_min_size 0, 8)
            ├── StepLabel (Label "Inizializzazione…", 12px white) — dinamico
            ├── ProgressBar (min=0, max=1, value=0, custom_min_size 320, 16)
            ├── PercentLabel (Label "0%", 10px gray, h_align center)
            ├── Spacer
            └── SeedLabel (Label "Seed: 12345", 9px gray) — info debug
```

Style:
- Panel bg: `Color(0.07, 0.07, 0.10, 0.98)`
- Panel border: `Color(0.75, 0.62, 0.20, 0.90)` (oro, 2px)
- ProgressBar fill: gradient blu→verde (`Color(0.25, 0.50, 0.85)` → `Color(0.40, 0.75, 0.35)`)
- ProgressBar bg: `Color(0.15, 0.15, 0.20, 1.0)`

#### 4.3.4 Tween logic

```gdscript
# scripts/ui/LoadingScreen.gd
extends CanvasLayer

@onready var _bar: ProgressBar = $CenterContainer/Panel/VBox/ProgressBar
@onready var _step_lbl: Label = $CenterContainer/Panel/VBox/StepLabel
@onready var _pct_lbl: Label  = $CenterContainer/Panel/VBox/PercentLabel
@onready var _seed_lbl: Label = $CenterContainer/Panel/VBox/SeedLabel

var _current_tween: Tween = null

func show_with_seed(seed: int) -> void:
    _seed_lbl.text = "Seed: %d" % seed
    _bar.value = 0.0
    _step_lbl.text = "Inizializzazione…"
    _pct_lbl.text = "0%"
    visible = true

func on_progress(label: String, fraction: float) -> void:
    _step_lbl.text = label
    # Kill tween precedente per evitare overlap
    if _current_tween and _current_tween.is_valid():
        _current_tween.kill()
    _current_tween = create_tween()
    _current_tween.set_ease(Tween.EASE_OUT)
    _current_tween.set_trans(Tween.TRANS_CUBIC)
    _current_tween.tween_property(_bar, "value", fraction, 0.3)
    _current_tween.parallel().tween_method(_update_pct_label, _bar.value, fraction, 0.3)

func _update_pct_label(v: float) -> void:
    _pct_lbl.text = "%d%%" % int(v * 100.0)

func on_finished() -> void:
    # Riempi completamente, poi fade out
    if _current_tween and _current_tween.is_valid():
        _current_tween.kill()
    var fin_tween = create_tween()
    fin_tween.tween_property(_bar, "value", 1.0, 0.2)
    fin_tween.tween_interval(0.3)   # piccola pausa visiva a barra piena
    fin_tween.tween_property(self, "modulate:a", 0.0, 0.5)
    fin_tween.tween_callback(queue_free)
```

#### 4.3.5 Wire-up in WorldSaveManager

```gdscript
# scripts/core/WorldSaveManager.gd
func generate_new_world(seed: int) -> void:
    # Mostra LoadingScreen
    var loading_scene: PackedScene = preload("res://scenes/ui/LoadingScreen.tscn")
    var loading: CanvasLayer = loading_scene.instantiate()
    get_tree().root.add_child(loading)
    loading.call("show_with_seed", seed)
    
    # Connect progress
    WorldGenerator.progress_updated.connect(loading.on_progress)
    WorldGenerator.generation_finished.connect(loading.on_finished)
    
    # Async generation (yields al main loop tra ogni step)
    await WorldGenerator.generate(seed)
    
    # LoadingScreen si autodismiss via tween+queue_free in on_finished()
```

#### 4.3.6 Edge case

- **Generation crash mid-step**: LoadingScreen resta visibile. Mitigazione: timeout di safety di 10s che chiude la LoadingScreen automaticamente con messaggio errore.
- **Cache cold first-launch**: il primo `preload` di FastNoiseLite/altri asset può aggiungere 50-100ms al primo step. Il yield prima dello Step 1 dà tempo alla cache di riscaldarsi.
- **Window resize durante generation**: CenterContainer si auto-aggiusta, no problemi.

#### 4.3.7 Verifica

- [ ] Nuova partita: LoadingScreen appare immediatamente
- [ ] Progress bar avanza visibilmente tra gli step (no salti)
- [ ] StepLabel cambia ad ogni step
- [ ] Percent label sincronizzato col bar tween
- [ ] Al termine: bar piena → pausa 0.3s → fade out 0.5s → queue_free
- [ ] Tempo totale percepito coerente con stima (~2.3s con yield)
- [ ] Seed visibile a footer per debug

### 4.4 Site labels

Settlement spawned near lake potrebbe avere display_name "Borgo del Lago" — opzionale, feature aggiuntiva non bloccante.

---

## 5. Save/Load impact

### 5.1 Binary format version bump

`WorldData.FORMAT_VERSION: int = 2` (era 1).

**Layout binario** (`world_data.bin`):
```
4 byte MAGIC "WDAT"
4 byte FORMAT_VERSION (= 2)
8 byte world_seed
160_000 byte ecoregion (era 90_000)
160_000 * 4 byte elevation (era 90_000 * 4)
160_000 byte flags (era 90_000)
160_000 byte power_id (era 90_000)
20_000 byte world_revealed_tiles (era 11_250)
4 byte sites_count
N × (4 byte len + JSON bytes) sites
```

Totale stimato: ~1.3 MB (vs 720 KB v1).

### 5.2 Backward compat strategy

```gdscript
func load_from_file(path: String) -> bool:
    [...read magic...]
    var version = f.get_32()
    if version != FORMAT_VERSION:
        push_warning("WorldData: file version %d != %d, regenerating world" % [version, FORMAT_VERSION])
        f.close()
        return false   # caller deve generare nuovo mondo
    [...continua come v1 ma con WORLD_TOTAL_TILES = 160_000...]
```

Il `WorldSaveManager.load_world` riceve `false` da `WorldData.load_from_file` → invoca `WorldGenerator.generate(seed)` con il seed salvato in character.json.

**Conseguenza pratica**: save vecchi (1) ricaricano con `seed` salvato → mondo rigenerato 400×400. Il player position via `GameState.player_position` resta valido come Vector2i ma potrebbe finire su tile che non era posizione originale (probabile, le coordinate non matchano). Soluzione: dopo regen, snap player position a power_center 1 (cattedra).

Data la fase pre-release del gioco, questo è accettabile. Nota nel changelog.

### 5.3 Site IDs

Site IDs in v2 sono identici (`city_1`, `settlement_x_y`, etc.). I template local map associati restano validi. Non c'è migration di local_map_state perché il save vecchio viene scartato.

---

## 6. Determinismo

### 6.1 Seed propagation

Ogni step usa `seed XOR PHASE_CONSTANT`:

```gdscript
const SEED_SHAPE:    int = 0x5DA0_5E01
const SEED_ELEV:     int = 0xE1E0_AC30
const SEED_PFLOOD:   int = 0x91FE_2503   # NUOVO (era SEED_RIVERS, riusato)
const SEED_RIVERS:   int = 0x77BB_FE05   # NUOVO (post Priority-Flood)
const SEED_MOIST:    int = 0x5021_91A5
const SEED_POWERS:   int = 0xC0E0_25D1
const SEED_SITES:    int = 0xA0C0_E351
const SEED_ROADS:    int = 0x20AD_5CD2
```

### 6.2 RNG instances

Ogni step crea il proprio `RandomNumberGenerator` con seed appropriato. Non condividere RNG tra step (introduce coupling fragile).

### 6.3 Tie-breaking

Priority-Flood: in caso di empate elevation tra due celle (può capitare con noise discreto), il heap deve essere stabile. Implementazione: tie-break su `idx` (deterministico).

```gdscript
class HeapEntry:
    var priority: float
    var idx: int
    
    func less_than(other) -> bool:
        if priority != other.priority: return priority < other.priority
        return idx < other.idx   # tie-break deterministico
```

---

## 7. Performance budget

### 7.1 Stime per step

Su 400×400 = 160k tile, debug build, target macchina mid-range (i5-12400):

| Step | Complessità | Stima ms |
|------|-------------|----------|
| 1. Shape v2 (multi-blob + warp + smooth) | O(n) | 150 |
| 2. Elevation v2 (multi-ridge) | O(n × ridges × segments) ≈ O(n × 15) | 250 |
| 3. Coast detection | (parte di Step 1) | 0 |
| 4. Priority-Flood + Epsilon | O(n log n) | 350 |
| 5. Lake detection | O(n) | 50 |
| 6. Flow direction D8 | O(n) | 80 |
| 7. Flow accumulation (sort + pour) | O(n log n) | 200 |
| 8. Rivers + big river thickening | O(n) | 30 |
| 9. Ecoregions (2× BFS + classify + dense pass) | O(n) | 250 |
| 10. Power centers (score scan + greedy) | O(n) | 80 |
| 11a. Voronoi (Dijkstra multi-source) | O(n log n) | 400 |
| 11b. Sites placement | O(sites × n_existing) ≈ O(n) | 80 |
| 11c. Roads (MST + A*) | O(edges × A*(n)) ≈ O(8 × n log n) | 200 |
| **TOTALE** | | **~2.1 s** |

Margine sul target 2.5s. Se va oltre, ottimizzazioni:
- Binary heap nativo via PriorityQueue (Godot 4.4 non ne ha uno builtin; implementazione custom necessaria comunque)
- BFS in Step 9 può saltare se non ci sono cambiamenti significativi tra pass

### 7.2 Memoria runtime (durante generation)

- `elevation_orig` snapshot: 160k × 4 = 640 KB temporaneo
- `was_filled`: 160k = 160 KB
- `flow_dir`: 160k × 4 = 640 KB temporaneo
- `flow_accum`: 160k × 4 = 640 KB temporaneo
- `closed`, `lake_candidate`, `visited`: 160k × 3 = 480 KB temporaneo

Picco: ~2.5 MB extra durante generation. Dopo generation, tutto rilasciato.

### 7.3 Memoria persistente

WorldData binary: 1.3 MB su disco, ~1.3 MB in RAM.

---

## 8. Verifica & acceptance criteria

### 8.1 Test automatici (deterministici)

```gdscript
# Test 1: deterministic
seed1 = 12345
WorldGenerator.generate(seed1)
snap1 = WorldData.elevation.duplicate()
WorldGenerator.generate(seed1)
snap2 = WorldData.elevation.duplicate()
assert(snap1 == snap2, "Non-deterministic generation!")

# Test 2: every land tile has downstream
WorldGenerator.generate(seed1)
for i in n:
    if ecoregion[i] in [SEA, LAKE]: continue
    has_lower = false
    for n_idx in 4_neighbors(i):
        if elevation[n_idx] < elevation[i]: has_lower = true; break
    assert(has_lower, "Local min after PF!")

# Test 3: rivers reach sea or lake
for source_river in find_river_sources():
    pos = source_river
    steps = 0
    while steps < 10000:
        ecoregion_at = ecoregion[pos]
        if ecoregion_at in [SEA, LAKE]: break  # SUCCESS
        next_pos = flow_dir[pos]
        if next_pos == -1: fail("River dies inland")
        pos = next_pos; steps += 1
    assert(steps < 10000, "Infinite loop in flow!")
```

### 8.2 Test visivi (manuali)

Eseguire `WorldViewer.gd` debug con 5 seed diversi e verificare:

- [ ] Forma continente diversa per ogni seed (no più "nord/sud")
- [ ] 2-3 catene montuose visibili
- [ ] 2-8 laghi (varia per seed)
- [ ] 5-12 fiumi
- [ ] Confluenze visibili (2 rami che diventano 1)
- [ ] Almeno 1 big river 2-tile wide
- [ ] Tutti i fiumi finiscono in mare o lago
- [ ] No fiumi che muoiono inland
- [ ] Coastline frattale (no smooth artificiale)
- [ ] 0-2 isole offshore (dipende seed)

### 8.3 Test integration

- [ ] Nuova partita: spawn in capitale Almerici (power_center 1)
- [ ] Camminare overworld: niente crash, FOW si aggiorna
- [ ] Fast-travel a tutti i sites: funziona
- [ ] Site entry: tutti i tipi (city/settlement/dungeon/wild) caricano
- [ ] Save mondo nuovo, reload: identico
- [ ] Save vecchio v1 → regen automatico v2 (con warning console)

---

## 9. Migrazione & rollback

### 9.1 Rollback strategy

Se v2 ha bug bloccanti post-merge:
1. `git revert <commit hash di redesign-16>` ripristina v1
2. Save fatti durante v2 sono incompatibili con v1 → utente perde save (accettabile, pre-release)
3. Save fatti prima di v2 (v1 originali) restano validi

### 9.2 Feature flag (opzionale)

Per safety, considerare aggiunta di un autoload `WorldGenSettings`:
```gdscript
const USE_V2 = true   # toggle per fallback
```

In `WorldSaveManager.generate_new_world`:
```gdscript
if WorldGenSettings.USE_V2:
    WorldGenerator.generate(seed)
else:
    WorldGeneratorV1.generate(seed)
```

**Decisione**: NO feature flag. Lasciare codice pulito; il rollback via git revert è sufficiente.

---

## 10. Implementation order (fasi commit)

L'implementazione è troppo grande per un singolo commit. Splittata in 5 sub-fasi (Fase 16a-e) ciascuna self-contained e testabile:

### Fase 16a — Scaling 300→400 + nuove costanti
- `OverworldConstants.WORLD_SIZE_TILES = 400`
- `WORLD_TOTAL_TILES = 160_000`
- `FOW_BYTES = 20_000`
- `Ecoregion.LAKE` enum + ECOREGION_NAMES["lake"] + chars/colors/locale keys
- `WorldData.FLAG_BIG_RIVER = 16`
- `WorldData.FORMAT_VERSION = 2`
- `WorldData.load_from_file` con backward compat
- Test: gioco ancora funziona con generator v1 a 400×400 (genera shape v1 ma scala più grande)
- **Commit**: `redesign-16a: scale overworld 300→400 + LAKE eco + format v2`

### Fase 16b — Shape v2 + Elevation v2
- Riscrittura `_step_shape` con multi-blob + warp
- Riscrittura `_step_elevation` con multi-ridge
- Coast detection adattata
- Test: viewer mostra forme variate
- **Commit**: `redesign-16b: shape/elevation v2 (multi-blob + multi-ridge)`

### Fase 16c — Priority-Flood + Lake detection
- Implementazione `MinHeap` class
- `_step_priority_flood` nuovo
- `_step_lake_detection` nuovo
- Test: ogni cella ha vicino più basso; laghi visibili
- **Commit**: `redesign-16c: priority-flood depression filling + lake formation`

### Fase 16d — Flow direction + accumulation + Rivers
- `_step_flow_direction` nuovo
- `_step_flow_accumulation` nuovo
- `_step_rivers_v2` (sostituisce `_step_rivers` v1)
- Big river thickening
- Test: fiumi raggiungono mare/lago; big river 2-tile
- **Commit**: `redesign-16d: flow accumulation + drainage rivers + big rivers`

### Fase 16e — Ecoregions/Power/Sites/Bridges/Roads tweak + rendering
- `_step_ecoregions` con LAKE adj boost moisture
- `_step_power_centers` con lake bonus +1.5
- `_step_sites` con filtro `is_walkable()` (no SEA/LAKE/PEAK/DENSE_FOREST/RIVER) + bonus dist_to_river/lake
- **`_step_bridges` nuovo** (placement ponti per ogni city/settlement)
- `_step_roads` con LAKE/PEAK/DENSE_FOREST/RIVER-senza-bridge impassable + bridge come tile transitabile
- `WorldData.is_walkable` aggiornato (LAKE + RIVER-bridge logic)
- `MapRenderer._draw_overworld` con LAKE color + big river color + bridge overlay
- `MinimapPanel` LAKE color + bridge marker opzionale
- Test integration: nuova partita + tutti i flussi + bridge crossings funzionano
- **Commit**: `redesign-16e: ecoregions/sites/bridges/roads + rendering for v2`

### Fase 16f — LoadingScreen UI + WorldGenerator → Node autoload
- Refactor `WorldGenerator` da `RefCounted` statico a `Node` autoload (registrato in `project.godot`)
- Aggiunta `signal progress_updated(label, fraction)` + `signal generation_finished()`
- `generate(seed)` diventa coroutine async con `await get_tree().process_frame` tra ogni step
- Nuovo `scenes/ui/LoadingScreen.tscn` + `scripts/ui/LoadingScreen.gd` (CanvasLayer modale, ProgressBar tween)
- Wire-up in `WorldSaveManager.generate_new_world(seed)`: instantia LoadingScreen, connect signals, `await WorldGenerator.generate(seed)`
- Tween cubic-out 0.3s per step transition; fade-out 0.5s + queue_free al termine
- Test: nuova partita → LoadingScreen visibile, progress avanza, autodismiss
- **Commit**: `redesign-16f: WorldGenerator async + LoadingScreen UI`

Tempo stimato: 16a (1h), 16b (3h), 16c (4h), 16d (3h), 16e (3h), 16f (2h) — totale ~16h.

---

## 11. Open questions

Prima dell'implementazione, vorrei confermare:

1. **Threshold river/big_river** (`80` / `400`): da calibrare empiricamente sulla mappa 400×400. Tuning dopo prima generation funzionante.
2. **Numero laghi**: i parametri `LAKE_DEPTH_MIN = 0.02` e `LAKE_MIN_AREA = 8` puntano a 2-8 laghi. Se l'utente vuole più/meno laghi, aggiustare questi.
3. **Big river thickening**: scelta del lato perpendicolare via `(x+y)%2`. Alternativa più "naturale": noise direzionale o sempre lo stesso lato (es. nord o ovest). Decidere durante 16d test.
4. **Isole offshore**: `ISLAND_BLOB_CHANCE = 0.40` — circa 40% delle mappe avranno almeno 1 isola. Frequenza accettabile?
5. **Multi-ridge count**: `2-3` ridges. Posso aumentare a `2-4` se l'utente vuole più catene su mappe grandi.
6. **MAX_BRIDGE_DIST = 20**: se troppo basso → siti senza ponte vicino, connettività road sofferente. Se troppo alto → ponti "incongrui" lontani dal site di riferimento. Calibra empiricamente sui primi seed.
7. **MIN_BRIDGE_SPACING = 8**: distanza minima fra ponti. Se troppo basso → cluster di 2-3 ponti molto vicini sullo stesso fiume. Calibra durante 16e test.

Queste sono tuning, non bloccanti per iniziare. Si calibrano vedendo i primi output.

---

## 12. Risk register

| Rischio | Probabilità | Impatto | Mitigazione |
|---------|-------------|---------|-------------|
| Priority-Flood lento (>500ms) su 160k tile | Media | Alta | Implementare MinHeap come binary heap nativo, non Array sortato |
| Voronoi heap O(n²) (come v1) → 1-2s | Alta | Media | Usare lo stesso MinHeap per Dijkstra (riuso) |
| Determinismo rotto se RNG condiviso | Bassa | Alta | RNG dedicato per ogni step + seed XOR fase |
| Laghi troppo numerosi/scarsi | Media | Bassa | Calibrazione `LAKE_DEPTH_MIN` / `LAKE_MIN_AREA` |
| Big river thickening crea fiumi a Y dove non serve | Media | Bassa | Skip se vicino è già FLAG_RIVER (gestito) |
| Save v1 in produzione → crash al load | Bassa | Media | Backward compat con regen-on-mismatch implementato |
| Generation > 3s (oltre target) | Media | Bassa | Profile per step, ottimizza il bottleneck (probabile Voronoi) |

---

## 13. Out of scope (esplicitamente)

Cose **NON** in questo piano, da affrontare separatamente:

- Erosione idraulica (hydraulic erosion) — troppo costosa per il nostro scope
- Climate modeling con vento/orografia — moisture model attuale è sufficiente
- Biome blending continuo — usiamo classificazione discreta
- River meandering/oxbow lakes — il flow D8 è sufficiente per rendering ASCII
- Inland seas (mari interni) — solo laghi che drenano, decisione utente
- Endorheic lakes — esclusi per decisione utente
- Map regen in-game ("randomize world" senza new game) — futuro

---

## Riferimenti

- Barnes, R., Lehman, C., Mulla, D. (2014). *Priority-Flood: An Optimal Depression-Filling and Watershed-Labeling Algorithm for Digital Elevation Models*. arXiv:1511.04463
- McChesney, J. *How I generated artificial rivers on imaginary continents*. Universe Factory, Medium
- McD, N. (2020). *Procedural Hydrology: Dynamic Lake and River Simulation*. nickmcd.me
- Azgaar. *Fantasy Map Generator — Rivers and Water Features*
- Red Blob Games. *Procedural river drainage basins*
- Reference C++ implementation: github.com/r-barnes/Barnes2013-Depressions
