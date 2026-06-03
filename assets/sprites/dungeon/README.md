# Dungeon sprites — drop folder

Metti **qui dentro** tutte le immagini generate (spritesheet e/o singole sprite ritagliate).

## Specifiche tecniche (NON negoziabili)
- **Tile di gioco reale = 16×16 px** (`MapRenderer.BASE__cell = 16`).
- **Le sprite vanno disegnate a 32×32 px** = **2×** la dimensione reale (poi il renderer le scala).
- Vista **top-down ortogonale** (dall'alto), pixel-art, palette dark-fantasy "antico e pericoloso".
- **Terreni/muri/acqua/voragine = TILEABLE** (bordi che si ripetono senza cuciture) e sfondo opaco.
- **Overlay/decor e prop = sfondo TRASPARENTE** (PNG con alpha), disegnati sopra il pavimento.

## ⚙️ Config centralizzato — `sprite_map.json` (EDITABILE)
La scelta dei PNG è in **`sprite_map.json`**: due dizionari `tiles` (chiave `cat_var`) e
`entities` (chiave logica: `chest_closed`, `stair_up`, `torch`, …) → **nome file**.
- Cambia il nome file per **swappare** una sprite (utile in fase di test).
- Chiave **assente** → default (`tile_<cat>_<var>.png` / `entity_<key>.png`).
- Valore **`""`** → nessuna sprite (fallback ASCII).
- Le sprite **sorgente** (spritesheet intere) vanno in `_source/` (contiene `.gdignore` → Godot non le importa).

## FOV & torce (dungeon)
- **FOV a gradiente** (come le città): il buio sfuma con la distanza dalle luci (player + torce, con LOS); aree esplorate fuori vista = buio di memoria; mai viste = nero.
- **Torce** (`entity_torch`): piazzate gen-time sui muri delle stanze (0-2/stanza), sorgenti di luce calda. *(Solo i dungeon generati DOPO questa modifica le hanno.)*

## Naming (per la futura integrazione nel renderer)
- **Tile terreno/overlay**: `tile_<categoria>_<variante>.png` → mappa diretta a `value = categoria*16 + variante` di `TileVocabulary`.
- **Prop/entità**: `entity_<kind>[_<stato>].png`.
> Quando ritagli la spritesheet, salva i singoli file con questi nomi (32×32 ciascuno).
> ✅ **Integrazione LIVE COMPLETA** (solo mappe `dungeon`, filtro NEAREST, **fallback ASCII** se un file manca):
> - **AUTOTILE** (sheet 4×5 = 64×80, `<mat>_autotile.png`): **voragine** (cat 7), **pavimenti** (cat 0: `floor_dirt/stone/moss/sand/cracked`), **muri** (cat 1-2: `wall_stone/moss/dark/cave/wood`), **acqua** (cat 13), **vegetazione** (cat 10). Membership per *classe* (muri/pavimenti diversi = massa unica senza rim) ma sheet per tipo. Disattiva un materiale con valore `""` in `sprite_map.json → autotile` (→ fallback al tile singolo).
> - **Tile singolo** (`tile_<cat>_<var>`): sentiero/solco/staccionata/barricata + overlay detriti/ossa/cenere/cristalli (`tile_11..15_*`).
> - **Scale** (`entity_stair_up/down`), **falò** (`entity_save_point`).
> - **Prop/entità** per classe+stato: casse, porte (normale/aperta/**vault locked**), **segrete** (nascosta=muro adiacente / **rivelata**), **chiave vault**, altari/iscrizioni/tombe, barili/casse.
> - **NPC/nemici/player** restano ASCII (passata "personaggi" futura).
> - Inutilizzati per ora (l'entità sparisce quando "morta"): `entity_chest_open`, `entity_barrel_broken`, `entity_crate_broken` (cassa saccheggiata/prop rotto → `is_dead` → nascosto). `entity_torch` non ancora piazzato (le luci usano un glyph).

---

## Elenco COMPLETO sprite (mappate al codice)

### A) TERRENI / MURI — opachi, tileable (`tile_<cat>_<var>.png`)
| file | cosa | palette indicativa |
|------|------|--------------------|
| tile_0_0 | Pavimento terra battuta | #66543D |
| tile_0_1 | Pavimento pietra (lastre grigie) | #666670 |
| tile_0_2 | Pavimento muschioso (verde) | #527047 |
| tile_0_3 | Pavimento sabbia | #8C7A57 |
| tile_0_4 | Pavimento pietra scura crepata | #403D45 |
| tile_1_0 | Muro pietra grigia | #8C8C9E |
| tile_1_1 | Muro pietra muschiosa | #5C805C |
| tile_1_2 | Muro scuro/crepato | #4D4A59 |
| tile_1_3 | Muro roccia di caverna (grezza) | #755E4A |
| tile_2_0 | Muro di legno (assi) | #85663D |
| tile_3_0 | Staccionata/ringhiera bassa di legno | #806B42 |
| tile_4_0 | Barricata di assi (croce a X) | #806138 |
| tile_5_0 | Sentiero di terra consumato | #807357 |
| tile_6_0 | Solco/canaletta scavata nella pietra | #756642 |
| tile_7_0 | Voragine — vuoto profondo (quasi nero) | #0F0F1A |
| tile_7_1 | Voragine — bordo che frana (crepe) | #2B2B40 |

### B) OVERLAY / DECOR — sfondo trasparente (`tile_<cat>_<var>.png`)
| file | cosa | palette |
|------|------|---------|
| tile_13_0 | Acqua profonda (blu scuro) | #264A82 |
| tile_13_1 | Acqua media | #3D70A3 |
| tile_13_2 | Acqua bassa / riva (chiara) | #6194C4 |
| tile_10_0 | Vegetazione fitta (rampicanti/foglie) | #2E8029 |
| tile_10_1 | Erba/muschio medio | #4D9447 |
| tile_10_2 | Filamenti d'erba radi | #70A866 |
| tile_11_0 | Macerie/detriti di roccia (var. 0) | #80786B |
| tile_11_1 | Macerie (var. 1) | #80786B |
| tile_11_2 | Macerie (var. 2) | #80786B |
| tile_12_0 | Ossa/teschi sparsi (var. 0) | #CCC7AD |
| tile_12_1 | Ossa (var. 1) | #CCC7AD |
| tile_12_2 | Ossa (var. 2) | #CCC7AD |
| tile_15_0 | Cenere / crepe sul pavimento (var. 0) | #6B665C |
| tile_15_1 | Cenere / crepe (var. 1) | #6B665C |
| tile_14_0 | Cristallo/fungo luminescente (teal) | #66C7A8 |

### C) STRUTTURE & PROP — sfondo trasparente (`entity_<kind>.png`)
| file | cosa |
|------|------|
| entity_stair_up | Scala in salita (uscita verso l'alto) |
| entity_stair_down | Scala in discesa (verso il piano sotto) |
| entity_save_point | Falò / accampamento (punto di salvataggio, bagliore caldo) |
| entity_chest_closed | Forziere chiuso (legno + borchie d'oro) |
| entity_chest_open | Forziere aperto/vuoto |
| entity_door_closed | Porta di dungeon (legno) chiusa |
| entity_door_open | Porta aperta (vano) |
| entity_vaultdoor | Porta del vault, **chiusa a chiave** (ferro/ornata, pesante) |
| entity_secret_revealed | Passaggio segreto rivelato (muro incrinato con apertura) |
| entity_vault_key | Chiave ornata (dorata) |
| entity_altar | Altare di pietra (santuario) |
| entity_inscription | Iscrizione runica incisa su lastra/muro |
| entity_tomb | Lapide / piccolo sarcofago |
| entity_barrel | Barile di legno (integro) |
| entity_barrel_broken | Barile sfondato (doghe + detriti) |
| entity_crate | Cassa di legno (integra) |
| entity_crate_broken | Cassa sfondata |
| entity_torch | Torcia a muro (sorgente di luce) — opzionale |

### D) PERSONAGGI — *foglio separato consigliato*
Player e i 30 nemici (famiglie: bestie / non_morti / fuorilegge / costrutti / aberrazioni)
NON sono in questo foglio: chiedi un prompt dedicato (troppi per un'immagine coerente).

---

## Prompt per ChatGPT (image generation)
Vedi `PROMPT.md` in questa cartella (stesso contenuto fornito in chat). Puoi generarlo in
**un colpo solo** oppure in **3 passate** (Terreni / Overlay / Prop) riusando l'intestazione di stile.
