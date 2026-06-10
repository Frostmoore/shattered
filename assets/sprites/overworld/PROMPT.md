# Prompt ChatGPT — sprite OVERWORLD (16×16, mappa del mondo)

> **Drop-zone**: metti qui i PNG generati. **Tile reale = 16×16 px** (stesso `_cell` del
> renderer). Vista MAPPA dall'alto (world map di un RPG 16-bit), pixel-art dark-fantasy
> coesa con i dungeon. Quando wiringo il renderer aggiungerò `sprite_map.json` (come per i
> dungeon) + le classi ecoregione in `MapRenderer._autotile_sprite`.
>
> Tre famiglie: **A) terreni = 13 tileset autotile** (mass-fill, 64×80), **B) feature lineari =
> 3 autotile** (road/river/bigriver, 64×80) + **ponti** (singoli), **C) siti = 6 icone** (singole).
> Modello dati: `OverworldConstants.Ecoregion` (13), `WorldData.flags` (road/bridge/big_river/river),
> `Site` (city/settlement/dungeon_entrance/wild → sub `bandit_camp`/`creature_lair`/`surface_ruins`).

---

## ⬛ INTESTAZIONE DI STILE (in cima a OGNI passata)
```
Crea una SPRITESHEET di pixel-art per la MAPPA DEL MONDO (overworld) di un RPG
fantasy dark, vista dall'alto stile 16-bit. Ogni cella è di 16×16 px ESATTI. Griglia
pulita e regolare, una sprite per cella, allineate, SENZA testo/numeri/linee di
griglia/ombre che escono dalla cella. Pixel netti, niente anti-aliasing sfocato,
niente 3D né prospettiva isometrica. Palette coesa, mood "antico e pericoloso".
I TERRENI e le FEATURE devono essere TILEABLE (ripetibili senza cuciture).
```

## 🧩 DISPOSIZIONE AUTOTILE — "MASS" (terreni), griglia 4×5 = 64×80
> Identica al sistema dungeon (`floor_*`/`wall_*`). 20 celle in QUEST'ORDINE: una macchia
> del bioma su sfondo "altro terreno". Lato "BORDO" = orlo del bioma verso un bioma diverso;
> lato "CONTINUA" = il bioma esce fino al margine e si fonde col vicino uguale.
```
Riga 1:  1) BORDO 4 lati = patch ISOLATA  · 2) BORDO alto+sin+des, CONTINUA basso
         3) BORDO basso+sin+des, CONT. alto · 4) BORDO sin+des, CONT. alto+basso (verticale)
Riga 2:  5) BORDO sin+alto+basso, CONT. des · 6) BORDO des+alto+basso, CONT. sin
         7) BORDO alto+basso, CONT. sin+des (orizzontale) · 8) BORDO alto+sin (angolo ↘)
Riga 3:  9) BORDO alto+des (angolo ↙) · 10) BORDO basso+sin (angolo ↗) · 11) BORDO basso+des (angolo ↖)
         12) BORDO solo ALTO (lato sup.)
Riga 4: 13) BORDO solo DES · 14) BORDO solo BASSO · 15) BORDO solo SIN · 16) NESSUN bordo (INTERNO/riempimento)
Riga 5: 17-20) come 16 (interno, tileable) con 4 variazioni di texture
```

## 🧩 DISPOSIZIONE AUTOTILE — "LINE" (road/river/bigriver), griglia 4×5 = 64×80
> Stesso ORDINE di celle ma artwork a LINEA: ogni cella connette il tratto verso i lati
> dove c'è un vicino dello stesso tipo (le altre direzioni terminano). Stesso indice del
> mass-fill (così il renderer è identico), solo disegno diverso.
```
Riga 1:  1) nodo isolato (nessuna connessione) · 2) connette solo BASSO (moncone) · 3) solo ALTO · 4) DRITTO verticale │
Riga 2:  5) connette solo DESTRA · 6) solo SINISTRA · 7) DRITTO orizzontale ─ · 8) curva BASSO+DESTRA ┌
Riga 3:  9) curva BASSO+SIN ┐ · 10) curva ALTO+DES └ · 11) curva ALTO+SIN ┘ · 12) T BASSO+SIN+DES ┬
Riga 4: 13) T ALTO+BASSO+SIN ┤ · 14) T ALTO+SIN+DES ┴ · 15) T ALTO+BASSO+DES ├ · 16) CROCE ┼
Riga 5: 17-20) varianti della croce / micro-variazioni del tratto
```

---

## 🟩 PASSATA OW-A — TERRENI (13 tileset autotile MASS, sfondo OPACO)
> Una sheet 64×80 per ecoregione, ordine MASS. Nome file = `eco_<name>_autotile.png`.
```
[INTESTAZIONE] + [DISPOSIZIONE MASS]. Materiale: <descrizione>, colore base <hex>.
Il BORDO è una transizione morbida verso terreno diverso; l'INTERNO ha la texture del bioma
con 4 varianti per spezzare la ripetizione.
```
| file | bioma | colore | texture |
|------|-------|--------|---------|
| `eco_sea_autotile.png`          | mare profondo | #2659B2 | acqua blu con leggere onde; BORDO = schiuma/battigia |
| `eco_lake_autotile.png`         | lago | #3366A6 | acqua più chiara e calma del mare |
| `eco_coast_autotile.png`        | costa/spiaggia | #BFBF73 | sabbia chiara granulosa |
| `eco_plains_autotile.png`       | pianura | #8CB259 | prateria erbosa verde-chiaro |
| `eco_riverland_autotile.png`    | terre fluviali | #4D8CB2 | terra fertile umida, verde-azzurra |
| `eco_hills_autotile.png`        | colline | #998C59 | dossi erbosi ocra-verde, ombre morbide |
| `eco_forest_autotile.png`       | foresta | #217321 | chiome d'albero verdi compatte |
| `eco_dense_forest_autotile.png` | foresta fitta | #144714 | chiome verde molto scuro, fitte |
| `eco_wetlands_autotile.png`     | paludi | #4D7333 | acquitrini verde-fango, pozze |
| `eco_highlands_autotile.png`    | altopiani | #808059 | erba secca e roccia affiorante |
| `eco_mountain_autotile.png`     | montagna | #999999 | roccia grigia, creste |
| `eco_mountain_peak_autotile.png`| vette | #666666 | roccia scura con neve sulle cime |
| `eco_dry_hills_autotile.png`    | colline aride | #A68C4D | terra ocra screpolata, cespugli radi |

## 🟦 PASSATA OW-B — FEATURE LINEARI (sfondo TRASPARENTE)
> 3 autotile LINE (64×80, ordine LINE) + 2 ponti singoli (16×16). Si disegnano SOPRA il terreno.
```
[INTESTAZIONE] + [DISPOSIZIONE LINE]. Tratto: <descrizione>, colore <hex>, leggermente
più stretto della cella così resta visibile il terreno ai bordi.
```
| file | feature | colore |
|------|---------|--------|
| `feat_road_autotile.png`     | strada di terra battuta/ciottoli | #B2A673 |
| `feat_river_autotile.png`    | fiume (corso d'acqua stretto) | #4080D9 |
| `feat_bigriver_autotile.png` | grande fiume (più largo) | #2666D9 |

Ponti (singoli, transparenti, sopra il fiume):
| file | cosa |
|------|------|
| `feat_bridge_h.png` | ponte di legno/pietra, campata ORIZZONTALE |
| `feat_bridge_v.png` | ponte, campata VERTICALE |

## 🟨 PASSATA OW-C — SITI (6 icone singole 16×16, sfondo TRASPARENTE)
> Marker leggibili su QUALSIASI terreno: silhouette chiara con sottile contorno scuro. Centrati.
```
[INTESTAZIONE] — 6 icone-marker di mappa (sfondo TRASPARENTE), una per cella 16×16,
con piccolo contorno scuro per leggibilità su ogni terreno:
1. CITTÀ PRINCIPALE: gruppo di edifici con mura e torri, bandiera; imponente, accento dorato.
2. VILLAGGIO: 2-3 casette con tetti spioventi e filo di fumo; piccolo, modesto.
3. INGRESSO DUNGEON: bocca di caverna ad arco di pietra scura nel terreno, ominosa (torce/teschio).
4. ACCAMPAMENTO BANDITI: tende + falò dietro una palizzata di legno appuntita, bandiera stracciata.
5. TANA DI CREATURA: tana/buco scuro tra le rocce con ossa sparse e segni di artigli.
6. ROVINE DI SUPERFICIE: colonne spezzate e mura crollate, ricoperte d'edera.
```
| file | sito | mappa codice |
|------|------|--------------|
| `site_city.png`             | città principale | `Site.TYPE_CITY` |
| `site_settlement.png`       | villaggio | `Site.TYPE_SETTLEMENT` |
| `site_dungeon_entrance.png` | ingresso dungeon | `Site.TYPE_DUNGEON_ENTRANCE` |
| `site_bandit_camp.png`      | accampamento banditi | wild · `bandit_camp` |
| `site_creature_lair.png`    | tana di creatura | wild · `creature_lair` |
| `site_surface_ruins.png`    | rovine | wild · `surface_ruins` |

---

## Dopo la generazione
1. Salva tutti i PNG in `assets/sprites/overworld/` (autotile interi a 64×80, NON ritagliati; icone/ponti 16×16).
2. Le sheet autotile (A + B-lineari) le affetta il renderer (4×5 → 16 tile + 4 varianti), come per i dungeon.
3. (Wiring, dopo) `sprite_map.json` overworld + rami in `MapRenderer._draw_overworld` (oggi ASCII glyph + colore).
