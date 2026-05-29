# Piano: Crafting System (v2)

**Stato**: NUOVO — design semplice post-redesign (`redesign_system.md`).
**Dipendenze**: Item System ✓, Vendor System ✗, Faction System (parziale).

---

## Cos'è

Sistema di crafting **semplice e diretto**: il player va da un vendor crafter (fabbro, armaiolo), vede la lista delle ricette disponibili, e cratta quello per cui ha i materiali. Niente skill di crafting, niente leveling, niente esperimenti.

**Scope**: **solo armi e armature**. Niente alchemy, niente cooking, niente enchanting, niente inscription (per ora — eventuale espansione futura).

---

## Workflow

```
Player → entra in negozio del fabbro/armaiolo → interagisce con NPC crafter
                                                          ↓
                                                ┌─────────────────────────┐
                                                │  CraftingMenu UI        │
                                                │  - Tab "Armi"           │
                                                │  - Tab "Armature"       │
                                                │  Lista ricette:         │
                                                │  ✓ Spada di Ferro       │
                                                │    (1 lingotto ferro)   │
                                                │  ✗ Spada d'Acciaio       │
                                                │    (1 lingotto acciaio  │
                                                │     [mancante])         │
                                                │  ✓ Cotta di Maglia      │
                                                │    (3 anelli ferro)     │
                                                └──────────┬──────────────┘
                                                           ↓
                                              Click su ricetta verde → conferma
                                                           ↓
                                              Materiali consumati, oggetto creato
                                                           ↓
                                              Aggiunto all'inventario player
```

**Regola d'oro**: se hai i materiali → puoi craftare. Se non hai → ricetta grigiata + lista materiali mancanti visibile. **Zero RNG, zero skill check.**

---

## Specifiche

### Lista ricette
- Vive in JSON: `data/crafting/recipes/*.json` (uno per ricetta, o file aggregato)
- Schema:
  ```json
  {
    "id": "spada_ferro",
    "result_item_id": "weapon_sword_iron",
    "result_quantity": 1,
    "category": "weapon",       // "weapon" | "armor"
    "subcategory": "sword",     // sword, axe, mace, dagger, bow, ... / helmet, chest, gloves, ...
    "materials": [
      {"item_id": "ingot_iron", "quantity": 1},
      {"item_id": "wood_oak",   "quantity": 1}
    ],
    "gold_cost": 10,            // opzionale, fee del fabbro
    "required_vendor_type": "blacksmith",  // "blacksmith" | "armorer" | entrambi accettano
    "tier": 1,                  // tier dell'oggetto risultante
    "unlock": {                 // opzionale
      "type": "always",         // "always" | "faction_rank" | "quest_complete" | ...
      "value": null
    }
  }
  ```

### Vendor crafter
- Tipo NPC: `blacksmith` (fa armi), `armorer` (fa armature). Eventualmente un singolo NPC `craftsman` può fare entrambi.
- Definito nei JSON città / insediamento come tipo NPC esistente, con un nuovo campo `crafter_type`.
- Ricette disponibili = filtrare `recipes` per `required_vendor_type` (e per `unlock` raggiunto).

### Materiali
- Sono **item normali** nell'inventario player (es. `ingot_iron`, `wood_oak`, `leather_strip`, `silk_thread`, `mythril_dust`).
- **Fonti**: drop nemici, vendor (materie prime base), scavenging in dungeon, ricompense quest.
- Niente sistema di "mining" o "gathering" separato — i materiali sono loot, basta.

### Gold cost (opzionale)
- Alcune ricette possono richiedere un gold fee (compenso del fabbro per il lavoro).
- Si somma al costo dei materiali. Se gold insufficiente → ricetta grigiata anche se hai i materiali.

---

## UI — CraftingMenu

```
┌──────────────────────────────────────────────────────┐
│  Fabbro — Maestro Aldobrando                      X  │
│                                                      │
│  [ Armi ]  [ Armature ]                              │
│                                                      │
│  ┌────────────────────────────────────────────────┐  │
│  │ ✓ Spada di Ferro                               │  │
│  │   Tier 1 · 1d6+1 danno                         │  │
│  │   Materiali: 1× Lingotto di Ferro, 1× Quercia  │  │
│  │   Costo manodopera: 10 g                       │  │
│  │   [ Crafta ]                                   │  │
│  ├────────────────────────────────────────────────┤  │
│  │ ✗ Spada d'Acciaio                              │  │
│  │   Tier 2 · 1d8+2 danno                         │  │
│  │   Materiali: 1× Lingotto d'Acciaio (manca)     │  │
│  │              1× Quercia                        │  │
│  │   Costo manodopera: 25 g                       │  │
│  └────────────────────────────────────────────────┘  │
│                                                      │
│  Inventario materiali pertinenti:                    │
│  • Lingotto di Ferro × 3                             │
│  • Quercia × 5                                       │
│                                                      │
└──────────────────────────────────────────────────────┘
```

- Ricette ordinate per tier ascendente
- Ricette ✓ (craftabili) in cima, ✗ (mancano materiali) sotto, grigiate
- Tooltip su ogni materiale → "Hai X nell'inventario" o "Trovato da: drop banditi, vendor X"
- Niente preview affissi: gli item con affissi vengono generati al momento del crafting con seed deterministico o random (decisione TBD)

---

## Affissi sugli item craftati

**Domanda aperta**: gli item craftati hanno affissi (come da `plan_item_system.md`)?

Tre opzioni:
1. **Item craftati = base puliti, niente affissi**. Più semplice e prevedibile. Gli affissi si trovano solo sui drop.
2. **Item craftati = affissi random**. Coerente con il loot system ma toglie il senso di "scegliere cosa craftare".
3. **Item craftati = affissi scelti dal player** dentro un budget. Più ricco ma complica il UI. Probabilmente troppo.

**Proposta**: opzione **1** (no affissi sui craftati). Il loot resta la fonte principale di item interessanti; il crafting riempie i buchi e dà accesso a "base solide" quando non hai drop fortunati.

---

## Bilanciamento

- Item craftato è ~equivalente a un drop base di stesso tier
- Item dropato con affissi è **migliore** in media → il loot resta la prima scelta
- Il crafting è la rete di sicurezza: non hai trovato una buona spada? Ne cratti una decente
- Materiali base (ferro, legno) sono **comuni** (drop frequente, vendor a basso prezzo)
- Materiali alti tier (acciaio, argento, mythril) sono **rari** (drop da boss, vendor speciali, quest)

---

## Esempi di ricette (proposta per Tier 1)

| Ricetta | Risultato | Materiali | Gold |
|---------|-----------|-----------|------|
| Pugnale di Ferro | weapon_dagger_iron | 1× ingot_iron | 5g |
| Spada di Ferro | weapon_sword_iron | 1× ingot_iron + 1× wood_oak | 10g |
| Ascia da Battaglia | weapon_axe_iron | 2× ingot_iron + 1× wood_oak | 15g |
| Arco Corto | weapon_bow_short | 2× wood_oak + 1× hide_deer | 12g |
| Cotta di Maglia (light) | armor_chest_chainmail_light | 3× ring_iron + 1× cloth_linen | 20g |
| Elmo di Ferro | armor_head_helm_iron | 1× ingot_iron + 1× cloth_linen | 8g |
| Stivali di Cuoio | armor_feet_boots_leather | 2× hide_deer + 1× leather_strip | 6g |

---

## Fasi di implementazione

### Fase 1 — Dati ✅
- [x] Definire schema JSON ricette
- [x] Creare materiali base in `data/items/materials/` (ingot_iron, ingot_steel, wood_oak, hide_deer, leather_strip, cloth_linen — 6 file)
- [x] Definire 7 ricette starter (Tier 1-3): rusty_sword, ascia_ferro, coltellino, ascia_acciaio, leather_armor, leather_helm, leather_boots

### Fase 2 — Sistema runtime ✅
- [x] `scripts/crafting/CraftingDB.gd` — autoload, scan ricorsivo + indici per id/vendor_type/category
- [x] `scripts/crafting/CraftingService.gd` — `check(id)`, `craft(id)`. Consuma materiali + gold, produce risultato. Signal `recipe_crafted`.

### Fase 3 — UI ✅
- [x] `scripts/ui/CraftingMenu.gd` (no .tscn, costruita programmaticamente come altre UI redesign)
- [x] Lista ricette per vendor_type con ✓/✗ + lista materiali
- [x] Bottone Forgia disabilitato se non craftabile

### Fase 4 — Integrazione NPC vendor ✅
- [x] Campo `crafter_type` su NPC.gd ("blacksmith" / "armorer")
- [x] NPC.interact() apre CraftingMenu invece del dialogo se crafter_type ≠ ""
- [x] City template: Fabbro + Armaiolo
- [x] Settlement template: solo Fabbro

### Fase 5 — Verifica (Da testare in Godot)
- [ ] Player con materiali → cratta → item appare in inventario, materiali consumati
- [ ] Player senza materiali → bottone disabilitato, lista mancanti visibile
- [ ] Crafter `blacksmith` mostra solo armi, `armorer` solo armature
- [ ] Save/load preserva stato inventario post-crafting

---

## Fuori scope (per ora)

- Alchemy, cooking, enchanting, inscription
- Crafting skill / leveling
- Affissi sugli item craftati (vedi sopra — opzione 1)
- Drop di "ricette" da imparare (tutte le ricette sono sempre visibili nei vendor che le supportano)
- Workstations spostabili / portatili
- Crafting da player (senza NPC vendor) — solo via vendor
- Upgrade di item esistenti (es. trasformare Spada di Ferro → Spada Affilata) — eventuale futura espansione

---

## Questioni aperte

- Affissi sui craftati: opzione 1 conferma? (proposta sopra)
- Le ricette sono **tutte visibili da subito** o si **sbloccano per quest/rep**? Default: tutte visibili tranne Tier alto che richiede rep alto con la fazione del vendor.
- Riparazione armi/armature: in scope di questo sistema (vendor crafter ripara) o sistema separato? Default: vendor crafter ripara per X% del valore dell'item.
