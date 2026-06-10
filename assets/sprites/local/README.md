# Local map / città sprites — drop folder

Tile delle **local map** (città, villaggi, edifici, wild sites). Palette = quella del
**City Builder** (`addons/city_builder/CityBuilderPanel.gd`, `TILE_CATS`): `value = categoria*16 + variante`.

## Specifiche
- **16×16 px** per tile (= tile reale del renderer).
- Vista **top-down ortogonale**, pixel-art, mood **villaggio/città diurno** (caldo, vivibile), NON dungeon.
- **Terreni/strutture** (cat 0-7): sfondo OPACO; pavimenti/sentieri/solchi TILEABLE.
- **Decorazioni** (cat 10-16) e **prop** (entity_*): sfondo TRASPARENTE, centrati.

## Categorie (= City Builder)
| cat | nome | n. varianti | naming |
|-----|------|-------------|--------|
| 0 | Pavimento | 10 | `tile_0_0..9` |
| 1 | Muro Pietra | 10 | `tile_1_0..9` |
| 2 | Muro Legno | 10 | `tile_2_0..9` |
| 3 | Staccionata | 10 | `tile_3_0..9` |
| 4 | Barricata | 10 | `tile_4_0..9` |
| 5 | Sentiero | 10 | `tile_5_0..9` |
| 6 | Solchi | 10 | `tile_6_0..9` |
| 7 | Buca | 10 | `tile_7_0..9` |
| 8 | Entità | — | `entity_<kind>.png` (door/well/plant/port/save_point/item/torch) |
| 9 | Marker | — | editor-only (nessuna sprite) |
| 10 | Contenitori | 16 | `tile_10_0..15` |
| 11 | Mobili | 16 | `tile_11_0..15` |
| 12 | Artigianato | 16 | `tile_12_0..15` |
| 13 | Cibo/Agricoltura | 16 | `tile_13_0..15` |
| 14 | Decorazioni | 16 | `tile_14_0..15` |
| 15 | Natura | 16 | `tile_15_0..15` |
| 16 | Strutture | 16 | `tile_16_0..15` |

Totale: **80 terreni + 112 decorazioni + ~7 prop** (l'elenco esatto dei nomi è in `PROMPT.md`).

## Naming
- Terreno/struttura/decor: `tile_<categoria>_<variante>.png` (mappa diretta al `value` del City Builder).
- Prop funzionali: `entity_<kind>.png`.
- Spritesheet sorgente → `_source/` (`.gdignore` → Godot non le importa).

## Stato
- ✅ **Generati e importati** (199: 192 `tile_<cat>_<var>` + 7 `entity_*`, tutti 16×16; griglia completa).
  Sheet/preview/dump sorgente in `_source/`.
- ⏳ **Wiring renderer = prossima sessione**: MapRenderer userà questo set per mappe
  `village`/`city`/`building`/wild (dir sprite per tipo-mappa) + `sprite_map.json` locale.
