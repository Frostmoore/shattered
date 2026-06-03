# Prompt per ChatGPT — spritesheet dungeon (32×32)

> Consiglio: i modelli immagine NON producono griglie pixel-perfette. Genera in
> **3 passate** (A Terreni, B Overlay, C Prop) riusando l'**intestazione di stile**;
> poi ritaglia a 32×32 e rinomina come da `README.md`. (Oppure tutto in 1 colpo.)

---

## ⬛ INTESTAZIONE DI STILE (incolla sempre, in cima a ogni passata)

```
Crea una SPRITESHEET di pixel-art per un roguelike fantasy dark, vista TOP-DOWN
ortogonale (dall'alto), stile 16-bit. Ogni sprite occupa una cella di 32×32 px
(il doppio della tile di gioco da 16 px). Disponi le sprite in una GRIGLIA pulita
e regolare, una sprite per cella, allineate, SENZA testo/etichette, SENZA linee di
griglia, SENZA numeri, SENZA ombre esterne che escono dalla cella. Palette limitata
e coesa, mood "antico e pericoloso" (pietra umida, muschio, penombra). Niente 3D,
niente prospettiva isometrica, niente anti-aliasing sfocato: pixel netti.
I PAVIMENTI, i MURI, l'ACQUA e la VORAGINE devono essere TILEABLE (ripetibili senza
cuciture, il bordo combacia con sé stesso). Esporta PNG.
```

---

## 🟫 PASSATA A — TERRENI & MURI (sfondo OPACO, tileable)
```
[INTESTAZIONE DI STILE]
Genera questi 16 tile di terreno/muro (top-down, tileable, sfondo opaco), in griglia 4×4:
1. Pavimento di terra battuta, marrone (#66543D).
2. Pavimento di lastre di pietra grigia (#666670).
3. Pavimento di pietra coperto di muschio verde (#527047).
4. Pavimento sabbioso (#8C7A57).
5. Pavimento di pietra scura, crepata (#403D45).
6. Muro di pietra grigia squadrata (#8C8C9E).
7. Muro di pietra con muschio (#5C805C).
8. Muro scuro e crepato (#4D4A59).
9. Muro di roccia di caverna, grezza e irregolare (#755E4A).
10. Muro di assi di legno (#85663D).
11. Staccionata/ringhiera bassa di legno (#806B42).
12. Barricata di assi inchiodate a croce (#806138).
13. Sentiero di terra consumato (#807357).
14. Solco/canaletta scavato nella pietra (#756642).
15. Voragine: vuoto profondo quasi nero, senso di abisso (#0F0F1A).
16. Bordo di voragine che frana, pietra incrinata sull'orlo del vuoto (#2B2B40).
```

## 🟦 PASSATA B — OVERLAY / DECOR (sfondo TRASPARENTE)
```
[INTESTAZIONE DI STILE]
Genera questi 15 overlay decorativi da sovrapporre al pavimento (top-down, sfondo
TRASPARENTE, alpha), in griglia 5×3. Devono leggersi bene sopra qualsiasi pavimento:
1. Acqua profonda, blu scuro, leggermente increspata (#264A82) — tileable.
2. Acqua media (#3D70A3) — tileable.
3. Acqua bassa/riva, azzurra chiara con riflessi (#6194C4) — tileable.
4. Vegetazione fitta: rampicanti e foglie folte (#2E8029).
5. Erba/muschio di media densità (#4D9447).
6. Ciuffi d'erba radi (#70A866).
7. Macerie e detriti di roccia, mucchietto (#80786B), variante A.
8. Macerie, variante B (disposizione diversa).
9. Macerie, variante C.
10. Ossa e frammenti di teschio sparsi (#CCC7AD), variante A.
11. Ossa sparse, variante B.
12. Ossa sparse, variante C.
13. Cenere e crepe sottili sul pavimento (#6B665C), variante A.
14. Cenere e crepe, variante B.
15. Grappolo di cristalli/funghi luminescenti color verde-acqua (#66C7A8).
```

## 🟨 PASSATA C — STRUTTURE & PROP (sfondo TRASPARENTE)
```
[INTESTAZIONE DI STILE]
Genera questi 18 oggetti/prop di dungeon (top-down, sfondo TRASPARENTE), in griglia 6×3.
Ognuno centrato nella sua cella di 32×32:
1. Scala di pietra che SALE (gradini verso l'alto), leggero bagliore verde.
2. Scala di pietra che SCENDE (gradini verso il buio).
3. Falò/accampamento acceso (punto di salvataggio), bagliore caldo.
4. Forziere di legno chiuso con borchie e serratura dorate.
5. Forziere aperto e vuoto, coperchio sollevato.
6. Porta di dungeon in legno, chiusa.
7. Porta aperta (vano scuro).
8. Porta del caveau CHIUSA A CHIAVE: pesante, di ferro, ornata, con grossa serratura.
9. Passaggio segreto RIVELATO: muro incrinato con un'apertura scura.
10. Chiave ornata dorata.
11. Altare di pietra (santuario), con incisioni consumate.
12. Iscrizione runica incisa su una lastra di pietra.
13. Lapide / piccolo sarcofago di pietra.
14. Barile di legno integro.
15. Barile sfondato (doghe rotte e detriti a terra).
16. Cassa di legno integra.
17. Cassa sfondata (assi spezzate).
18. Torcia a muro accesa (sorgente di luce).
```

---

## 🧱 PASSATA D — AUTOTILE MURI & PAVIMENTI (16 tile + 4 varianti, tileable)

> Stesso identico sistema delle sheet `chasm`/`water`/`vine`. Genera **UNA sheet per
> materiale** (5 muri + 5 pavimenti = **10 sheet**), riusando il blocco "DISPOSIZIONE
> AUTOTILE" qui sotto e cambiando solo la riga del materiale. NON ritagliare: la sheet
> intera 64×80 va usata così com'è.

### Intestazione autotile (incolla in cima a OGNI sheet di questa passata)
```
Crea una SPRITESHEET autotile di pixel-art per un roguelike fantasy dark, vista
TOP-DOWN ortogonale (dall'alto), stile 16-bit. La sheet è una GRIGLIA di 4 colonne ×
5 righe = 20 celle; OGNI cella è di 16×16 px (sheet finale 64×80 px esatti). Una
sprite per cella, perfettamente allineate alla griglia, SENZA testo/numeri/linee di
griglia/ombre che escono dalla cella. Pixel netti, niente anti-aliasing sfocato,
niente 3D né prospettiva isometrica. Le celle devono essere TILEABLE: i lati "pieni"
combaciano senza cuciture con la cella adiacente. Palette dark-fantasy coesa.
```

### DISPOSIZIONE AUTOTILE — le 20 celle in ordine, riga per riga (4 per riga)
```
Immagina una MACCHIA del materiale su sfondo vuoto. Ogni cella mostra un pezzo diverso
del BORDO di quella macchia. Un lato "BORDO" è rifinito (l'orlo del materiale verso il
vuoto). Un lato "CONTINUA" ha il materiale che arriva fino al margine della cella e si
fonde col vicino. Disegna le 20 celle in QUEST'ORDINE preciso:

Riga 1
 1) BORDO su tutti e 4 i lati .................. blocco ISOLATO
 2) BORDO alto+sinistra+destra, CONTINUA basso . estremità SUPERIORE
 3) BORDO basso+sinistra+destra, CONTINUA alto . estremità INFERIORE
 4) BORDO sinistra+destra, CONTINUA alto+basso . tratto VERTICALE
Riga 2
 5) BORDO sinistra+alto+basso, CONTINUA destra . estremità SINISTRA
 6) BORDO destra+alto+basso, CONTINUA sinistra . estremità DESTRA
 7) BORDO alto+basso, CONTINUA sinistra+destra . tratto ORIZZONTALE
 8) BORDO alto+sinistra, CONTINUA basso+destra . angolo ALTO-SINISTRA
Riga 3
 9) BORDO alto+destra, CONTINUA basso+sinistra . angolo ALTO-DESTRA
10) BORDO basso+sinistra, CONTINUA alto+destra . angolo BASSO-SINISTRA
11) BORDO basso+destra, CONTINUA alto+sinistra . angolo BASSO-DESTRA
12) BORDO solo ALTO, CONTINUA destra+basso+sin. lato SUPERIORE
Riga 4
13) BORDO solo DESTRA ......................... lato DESTRO
14) BORDO solo BASSO .......................... lato INFERIORE
15) BORDO solo SINISTRA ....................... lato SINISTRO
16) NESSUN bordo, pieno su tutti i lati ....... INTERNO / riempimento
Riga 5 (4 varianti dell'interno, per spezzare la ripetizione)
17-20) come la 16 (nessun bordo, tileable su ogni lato) ma 4 piccole variazioni di texture

IMPORTANTE: le celle 16-20 NON hanno bordi (si ripetono all'infinito). Le celle 2-15
hanno il materiale che esce fino al margine sui lati "CONTINUA", così combaciano coi
vicini senza cuciture.
```

### I 10 materiali — una sheet ciascuno, stesso ordine di sopra
**Muri** (sfondo OPACO; il "BORDO" è la faccia/orlo del muro che dà sul pavimento):
- `wall_stone_autotile.png` — muro di pietra grigia squadrata (#8C8C9E). *(tile 1_0)*
- `wall_moss_autotile.png`  — muro di pietra con muschio verde (#5C805C). *(tile 1_1)*
- `wall_dark_autotile.png`  — muro scuro e crepato (#4D4A59). *(tile 1_2)*
- `wall_cave_autotile.png`  — muro di roccia di caverna, grezza/irregolare (#755E4A). *(tile 1_3)*
- `wall_wood_autotile.png`  — muro di assi di legno (#85663D). *(tile 2_0)*

**Pavimenti** (sfondo OPACO; il "BORDO" è l'orlo della zona di quel pavimento dove incontra un altro terreno):
- `floor_dirt_autotile.png`    — terra battuta marrone (#66543D). *(tile 0_0)*
- `floor_stone_autotile.png`   — lastre di pietra grigia (#666670). *(tile 0_1)*
- `floor_moss_autotile.png`    — pietra coperta di muschio (#527047). *(tile 0_2)*
- `floor_sand_autotile.png`    — pavimento sabbioso (#8C7A57). *(tile 0_3)*
- `floor_cracked_autotile.png` — pietra scura crepata (#403D45). *(tile 0_4)*

> Salva ogni sheet (64×80, intera) in `assets/sprites/dungeon/`. ✅ **Già collegate**:
> `sprite_map.json → autotile` ha le 10 chiavi e il renderer le usa (membership per
> classe muro/pavimento; vedi README). Rigenera una singola sheet e basta sostituirla.

---

## 🟪 PASSATA E — RIGENERAZIONE TILE SINGOLI (entità + decor + terreni singoli)

> Tutti i tile NON-autotile. **Già usati dal renderer** (stessi nomi file → `sprite_map.json`):
> basta sostituire i PNG. **Native 16×16** (= tile reale, 1:1 crisp; NON 32×32: con
> filtro NEAREST lo scaling 2:1 sgrana). Coerenti con lo stile dei nuovi autotile.

### Intestazione (incolla in cima a ogni gruppo)
```
Crea una SPRITESHEET di pixel-art per un roguelike fantasy dark, vista TOP-DOWN
ortogonale (dall'alto), stile 16-bit, coerente con tile di pietra/muschio/legno.
Ogni sprite occupa una cella di 16×16 px ESATTI. Griglia pulita e regolare, una
sprite per cella, allineate, SENZA testo/numeri/linee di griglia/ombre fuori cella.
Pixel netti, niente anti-aliasing sfocato, niente 3D/isometrico. Palette dark-fantasy
coesa ("antico e pericoloso"). Esporta PNG.
```

### E.1 — TERRENI SINGOLI (sfondo OPACO, tileable), griglia 4×1
```
[INTESTAZIONE] — 4 tile di terreno, tileable, sfondo opaco:
1. Staccionata/ringhiera bassa di legno (#806B42).        → tile_3_0.png
2. Barricata di assi inchiodate a croce (X) (#806138).    → tile_4_0.png
3. Sentiero di terra battuta consumato (#807357).         → tile_5_0.png
4. Solco/canaletta scavato nella pietra (#756642).        → tile_6_0.png
```

### E.2 — DECOR OVERLAY (sfondo TRASPARENTE, alpha), griglia 3×3
```
[INTESTAZIONE] — 9 overlay decorativi sopra il pavimento (sfondo TRASPARENTE),
leggibili su qualsiasi terreno. Le 3 varianti di ogni tipo = disposizioni diverse:
1. Macerie/detriti di roccia, mucchietto (#80786B) — var A.   → tile_11_0.png
2. Macerie — var B.                                            → tile_11_1.png
3. Macerie — var C.                                            → tile_11_2.png
4. Ossa e frammenti di teschio sparsi (#CCC7AD) — var A.       → tile_12_0.png
5. Ossa sparse — var B.                                        → tile_12_1.png
6. Ossa sparse — var C.                                        → tile_12_2.png
7. Cenere e crepe sottili sul pavimento (#6B665C) — var A.     → tile_15_0.png
8. Cenere e crepe — var B.                                     → tile_15_1.png
9. Grappolo di cristalli/funghi luminescenti verde-acqua (#66C7A8). → tile_14_0.png
```

### E.3 — ENTITÀ / PROP (sfondo TRASPARENTE), griglia 6×3
```
[INTESTAZIONE] — 18 prop di dungeon (sfondo TRASPARENTE), ognuno centrato in 16×16:
1.  Scala di pietra che SALE (gradini verso l'alto), bagliore verde tenue.  → entity_stair_up.png
2.  Scala di pietra che SCENDE (gradini verso il buio).                     → entity_stair_down.png
3.  Falò/accampamento acceso (punto di salvataggio), bagliore caldo.        → entity_save_point.png
4.  Forziere di legno CHIUSO con borchie/serratura dorate.                  → entity_chest_closed.png
5.  Forziere APERTO e vuoto, coperchio sollevato.                           → entity_chest_open.png
6.  Porta di dungeon in legno, CHIUSA.                                      → entity_door_closed.png
7.  Porta APERTA (vano scuro).                                             → entity_door_open.png
8.  Porta del caveau CHIUSA A CHIAVE: ferro, ornata, grossa serratura.      → entity_vaultdoor.png
9.  Passaggio segreto RIVELATO: muro incrinato con apertura scura.          → entity_secret_revealed.png
10. Chiave ornata dorata.                                                   → entity_vault_key.png
11. Altare di pietra (santuario) con incisioni consumate.                   → entity_altar.png
12. Iscrizione runica incisa su lastra di pietra.                           → entity_inscription.png
13. Lapide / piccolo sarcofago di pietra.                                   → entity_tomb.png
14. Barile di legno INTEGRO.                                                → entity_barrel.png
15. Barile SFONDATO (doghe rotte + detriti).                                → entity_barrel_broken.png
16. Cassa di legno INTEGRA.                                                 → entity_crate.png
17. Cassa SFONDATA (assi spezzate).                                         → entity_crate_broken.png
18. Torcia a muro ACCESA (fiamma viva, sorgente di luce calda).             → entity_torch.png
```

> Salva tutti i PNG (16×16) in `assets/sprites/dungeon/` con i nomi indicati. Sono già
> referenziati da `sprite_map.json` e usati dal renderer → nessun wiring necessario.

---

## Dopo la generazione
1. Salva le immagini in `assets/sprites/dungeon/`.
2. Ritaglia ogni cella a 32×32 e rinomina secondo `README.md`
   (`tile_<cat>_<var>.png` per i terreni/overlay, `entity_<kind>.png` per i prop).
3. Le **sheet autotile** (passata D + chasm/water/vine) NON si ritagliano: si salvano
   intere a 64×80 e il renderer le affetta da solo (4×5 → 16 tile + 4 varianti).
4. (Futuro) Aggiungere il ramo "sprite" in `MapRenderer` per usarle al posto dell'ASCII.
