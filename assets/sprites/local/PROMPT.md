# Prompt ChatGPT — sprite LOCAL MAP / CITTÀ (16×16) — palette del City Builder

> Tile delle **local map** (città, villaggi, wild sites: bandit_camp/creature_lair/surface_ruins).
> Devono corrispondere **esattamente alla palette del City Builder** (`addons/city_builder/`),
> dove `value = categoria*16 + variante`. **Tile reale = 16×16 px.** Ambientazione
> **villaggio/città medievale vivibile** (luce diurna, toni caldi) — NON dungeon buio.
>
> ⚠️ I cat **10-16 qui sono DECORAZIONI** (diverse dai cat 10-15 dei dungeon = vegetazione/
> acqua/ossa). Per questo le local map hanno un set sprite SEPARATO in `assets/sprites/local/`.
>
> Naming: terreni/strutture/decor = `tile_<cat>_<var>.png`; prop funzionali = `entity_<kind>.png`.
> Genera **una spritesheet per categoria** riusando l'intestazione, poi ritaglia a 16×16.

---

## ⬛ INTESTAZIONE DI STILE (in cima a OGNI passata)
```
Crea una SPRITESHEET di pixel-art per un RPG fantasy, vista TOP-DOWN ortogonale (dall'alto),
stile 16-bit. Ambientazione VILLAGGIO/CITTÀ medievale vivibile: luce diurna, toni caldi,
materiali legno/pietra/terra/erba. Ogni sprite occupa una cella di 16×16 px ESATTI, in una
GRIGLIA pulita e regolare, una sprite per cella, allineate, SENZA testo/numeri/linee di
griglia/ombre fuori cella. Pixel netti, niente anti-aliasing sfocato, niente 3D né
prospettiva isometrica. Esporta PNG.
```

---

## 🟫 PASSATA A — TERRENI & STRUTTURE BASE (sfondo OPACO; pavimenti/sentieri TILEABLE)
> Una sheet per categoria, **10 varianti** (variazioni di tono/usura/materiale, per dare varietà
> quando l'autore dipinge). Ritaglia in `tile_<cat>_<var>.png` (var 0-9).

| cat | file base | cosa generare (10 varianti) |
|-----|-----------|------------------------------|
| 0 | `tile_0_*`  | **Pavimento**: terra battuta / acciottolato di villaggio, toni marroni caldi — 10 variazioni tileable (terra liscia, ciottoli, lastre, sterrato, fango secco…). |
| 1 | `tile_1_*`  | **Muro di pietra** (case/mura del villaggio), pietra calda sabbia/ocra — 10 variazioni (liscio, a blocchi, intonacato, crepato…). |
| 2 | `tile_2_*`  | **Muro di legno** (assi/travi marroni) — 10 variazioni (assi verticali, orizzontali, a graticcio/X, travi…). |
| 3 | `tile_3_*`  | **Staccionata** bassa di legno — 10 variazioni (paletti, diagonale, incrociata, rotta…). |
| 4 | `tile_4_*`  | **Barricata** (assi/sacchi accatastati) — 10 variazioni. |
| 5 | `tile_5_*`  | **Sentiero** di terra/ghiaia consumato (più chiaro del pavimento) — 10 variazioni tileable. |
| 6 | `tile_6_*`  | **Solchi** (campo arato, terra scura) — 10 variazioni tileable. |
| 7 | `tile_7_*`  | **Buca** (foro scuro nel terreno) — 10 variazioni (diametri/forme diverse). |

## 🟩 PASSATA B — DECORAZIONI (sfondo TRASPARENTE; prop centrati nella cella)
> Una sheet per categoria, **16 prop** nell'ordine esatto. Ritaglia in `tile_<cat>_<var>.png` (var 0-15).

**cat 10 — `tile_10_*` Contenitori (16):**
`0 Barile · 1 Botte · 2 Barile piccolo · 3 Botte grande · 4 Sacco · 5 Sacchetto · 6 Urna · 7 Vaso · 8 Orcio · 9 Cestino · 10 Cesta · 11 Borsa di pelle · 12 Brocca · 13 Anfora · 14 Bottiglia · 15 Giara`

**cat 11 — `tile_11_*` Mobili (16):**
`0 Tavolo · 1 Tavolino · 2 Sedia · 3 Sgabello · 4 Panca · 5 Lettino · 6 Armadio · 7 Credenza · 8 Scrivania · 9 Bancone · 10 Libreria · 11 Scaffale · 12 Manichino · 13 Appendiabiti · 14 Trono · 15 Piedistallo`

**cat 12 — `tile_12_*` Artigianato (16):**
`0 Incudine · 1 Forgia (fuoco) · 2 Mola · 3 Piano da lavoro · 4 Telaio · 5 Filatoio · 6 Mantice · 7 Calderone · 8 Mortaio · 9 Torchio · 10 Sega da legno · 11 Morsa · 12 Fornace · 13 Forno da pane · 14 Pressa · 15 Bilancia`

**cat 13 — `tile_13_*` Cibo / Agricoltura (16):**
`0 Covone di grano · 1 Fascio di canne · 2 Fieno tagliato · 3 Erbe aromatiche · 4 Piantine · 5 Piantina da orto · 6 Mangiatoia · 7 Trogolo · 8 Arnia · 9 Rastrelliera vino · 10 Ceppo da macellaio · 11 Erba medica · 12 Barile salumi · 13 Filare da orto · 14 Pianta selvatica · 15 Rastrelliera fieno`

**cat 14 — `tile_14_*` Decorazioni (16):**
`0 Candelabro · 1 Portatorcia · 2 Stendardo · 3 Stemma araldico · 4 Statua piccola · 5 Statua grande · 6 Altare · 7 Insegna di palo · 8 Bacheca · 9 Meridiana · 10 Insegna appesa · 11 Monolite · 12 Dipinto · 13 Specchio · 14 Orologio · 15 Tappeto`

**cat 15 — `tile_15_*` Natura (16):**
`0 Cespuglio · 1 Cespuglio spinoso · 2 Fiore · 3 Alberello · 4 Erba alta · 5 Muschio · 6 Felce · 7 Rampicante · 8 Rovo · 9 Vite · 10 Alghe · 11 Ceppo secco · 12 Fungo grande · 13 Fungo piccolo · 14 Ossario · 15 Teschio`

**cat 16 — `tile_16_*` Strutture (16):**
`0 Pilastro · 1 Colonna · 2 Trave orizzontale · 3 Trave doppia · 4 Incrocio travi · 5 Croce strutturale · 6 Angolo architettonico · 7 Contrafforte · 8 Arco · 9 Arco inverso · 10 Guglia · 11 Stalattite · 12 Grata · 13 Feritoia · 14 Gradino · 15 Portale`

## 🟨 PASSATA C — PROP FUNZIONALI / ENTITÀ (sfondo TRASPARENTE) — `entity_<kind>.png`
> Oggetti interattivi piazzati come entità (cat 8 del builder). Centrati nella cella 16×16.
```
[INTESTAZIONE] — prop funzionali di villaggio, sfondo TRASPARENTE:
1. Porta di legno chiusa (con cardini).                         → entity_door.png
2. Pozzo di pietra (con secchio/copertura).                     → entity_well.png
3. Pianta in vaso / cespuglio coltivato.                        → entity_plant.png
4. Pontile/porto: assi di legno sull'acqua con bitta.           → entity_port.png
5. Falò/punto di sosta acceso (punto di salvataggio).           → entity_save_point.png
6. Oggetto a terra generico (sacchetto luccicante / "?" loot).  → entity_item.png
```
> **Sorgenti di luce** (torcia/lanterna/candela/braciere/fiamme colorate): un'unica sprite
> **fiamma** generica basta → `entity_torch.png` (il colore/raggio li dà il codice). NPC e
> nemici = foglio "personaggi" dedicato (non in questo set).

---

## Dopo la generazione
1. Salva i PNG (16×16) in `assets/sprites/local/` coi nomi indicati (`tile_<cat>_<var>` / `entity_<kind>`).
2. Le spritesheet sorgente intere → `assets/sprites/local/_source/` (ha `.gdignore`, Godot non le importa).
3. (Prossima sessione) Wiring: `MapRenderer` userà questo set per le mappe `village`/`city`/`building`/wild
   (dir sprite per tipo-mappa) + `sprite_map.json` locale. I cat 10-16 (decor) sono prop su pavimento.
