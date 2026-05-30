# Class Abilities — Passive + Active

Stato: **design in approvazione** (Fase 17b). Tutte e 60 le classi devono
avere una **passiva** (sempre attiva, no hotkey) e un'**attiva** (Q hotkey).

## Regole di game design (vincoli)

1. **Tick = 1 round**: ogni movimento conta 1 round. Quindi:
   - Effetti di durata 1-2 turni sono troppo brevi (finiscono prima di essere utili)
   - Durate minime: stun **2t**, buff **3t**, debuff **3t**
2. **Passiva e attiva devono essere utili anche da sole**: la sinergia è un
   bonus, non un requisito. Una passiva che funziona solo se usi l'attiva
   (o viceversa) tanto vale fonderle in una sola active. Quindi:
   - Niente passive "+X% danno vs target marcato" se solo l'attiva marca
   - Le passive devono avere trigger naturali (HP, kill, ambiente, frequenza)
3. **Fantasy coerente**: ogni classe ha una domanda di design a cui
   risponde. Es. "come gioca il guerriero quando sta male" → Furia + Carica.
4. **No overlap categorie** (preferibile, non assoluto): passiva e attiva
   di categorie diverse per garantire varietà. Eccezione: DPS pure (es.
   Barbaro DMG+DMG) se i due effetti sono qualitativamente diversi.
5. **Hotkey Q sempre = attiva**. Le passive non hanno hotkey.
6. **Costi**: mix MP / Stamina / charges-per-combat in base al combat_type
   della classe. HP cost solo per le forti (blood-magic vibe).

## Tassonomia (categorie)

| Cat | Significato | Esempi |
|---|---|---|
| **DMG** | Damage (single/AoE/DoT/burst) | crit chance, DoT, AoE |
| **MOB** | Mobility (dash, blink, phase) | charge, teleport, walk-through |
| **CTRL** | Control (stun/slow/root/fear/taunt) | stun, debuff, ridurre stat |
| **SUS** | Sustain (heal/regen/shield/lifesteal) | heal, regen, shield, debuff resist |
| **UTIL** | Utility (scout/identify/summon/lock) | mappa, pet, summon, info |
| **TRA** | Transform (shape-shift, form) | beast, wraith, undead |
| **RES** | Resource economy (MP/ST/HP/charges) | mana regen, charges, conversioni |

## Schema JSON (proposta 17a)

Nuovo formato sostitutivo del monolitico `special_*`:

```json
{
  "id": "guerriero",
  "passive": {
    "id": "warrior_fury",
    "name": "Furia",
    "category": "DMG",
    "desc": "Sotto 30% HP: ATK ×1.5."
  },
  "active": {
    "id": "warrior_charge",
    "name": "Carica",
    "category": "MOB",
    "key": "q",
    "cost": { "stamina": 6 },
    "cooldown": { "type": "per_combat", "value": 1 },
    "target": "direction",
    "desc": "Dash 3 tile in linea retta + colpo."
  }
}
```

Migration one-shot via script Python. Le 7 classi già con
`passive_and_active` splittate; le altre 53 il vecchio `special_*` diventa
una delle due, e l'altra implementata da zero.

## Tabella combo approvata — 60 classi

Notazione: ✓ = esistente da mantenere/aggiornare, 🆕 = nuovo da implementare.

### T0
| Classe | Passiva | Attiva (Q) |
|---|---|---|
| Contadino | ✓ **Adattamento** (UTIL) — equipaggia tutto, no req classe | 🆕 **Manico di Vanga** (CTRL) — colpo che stordisce 2t, 5 ST |

### T1
| Classe | Passiva | Attiva (Q) |
|---|---|---|
| Alchimista | 🆕 **Tolleranza Alchemica** (RES) — consumabili +20% effetto | ✓ **Mistura** (UTIL) — combina 2 consumabili |
| Barbaro | 🆕 **Sangue Bollente** (DMG) — ogni colpo subito: +5% ATK fino a fine combat | 🆕 **Spaccata** (DMG AoE) — colpo a tutti i nemici adiacenti = ATK, 1/combat, 8 ST |
| Bardo | 🆕 **Eco della Musica** (UTIL) — buff durano +2t | ✓ **Ballata Ispiratrice** (SUS) — ATK/DEF/DEX ×1.2 5t |
| Druido | 🆕 **Sangue di Natura** (SUS) — regen 1HP/3step fuori combat in tile natura | ✓ **Forma Animale** (TRA) — cicla orso/lupo |
| Guerriero | ✓ **Furia** (DMG) — <30% HP: ATK ×1.5 | 🆕 **Carica** (MOB) — dash 3 tile + colpo, 6 ST |
| Ladro | ✓ **Pugnalata** (DMG) — primo colpo fuori-combat ×3 (no apri serrature) | 🆕 **Velo** (MOB) — invisibilità 7t, colpo rompe = "primo" |
| Mago | 🆕 **Filo di Magia** (RES) — ogni kill +3 MP | ✓ **Proiettile Arcano** (DMG) — INT ranged, 5 MP |
| Monaco | ✓ **Schivata** (SUS) — DEX/100 evade (cap 40%) | 🆕 **Calcio Volante** (MOB+CTRL) — dash 2 tile + stun 2t, 5 ST |
| Ranger | ✓ **Compagno Lupo** (UTIL) — pet permanente | 🆕 **Comando Animale** (CTRL) — lupo frenetico 3t (+50% ATK), cooldown 5t, ST crescente per livello |

### T2
| Classe | Passiva | Attiva (Q) |
|---|---|---|
| Assassino | ✓ **Esecuzione/Ombra** (DMG+MOB) — kill <20% HP + invis 1t | 🆕 **Lama Avvelenata** (CTRL) — DoT 3t INT/3, 5 ST |
| Biomante | 🆕 **Simbiosi** (SUS) — consumabili curativi +30% efficacia | 🆕 **Spore Velenose** (CTRL) — AoE 2 tile, DoT 4t, 8 MP |
| Cacciatore Taglie | 🆕 **Cacciatore di Teste** (RES) — uccidere nemici dà +50% oro/loot | ✓ **Marchio** (DMG amp) — target +30% danno ricevuto |
| Cavaliere | ✓ **Carica** (DMG) — linea retta ×2 dmg + stun 2t | 🆕 **Postura Difensiva** (SUS) — 3t: DEF +50%, ATK -25%, 1/combat, 6 ST |
| Gladiatore | ✓ **Adrenalina** (DMG) — +1 ATK/kill (max +10), decay 1 stack ogni 3t senza kill | 🆕 **Rappresaglia** (CTRL) — prossimo turno ogni attacco subito ritorna 50%, 5 ST |
| Inventore | 🆕 **Ingegno** (UTIL) — apre porte + identifica gratis | ✓ **Trappola** (CTRL) — fino a 3 trappole, INT×2 dmg |
| Negromante | 🆕 **Carogna** (RES) — +5 MP per cadavere adiacente quando muovi | ✓ **Risurrezione** (UTIL/DMG) — raise enemy INT/2t |
| Paladino | 🆕 **Aura di Luce** (DMG) — +30% dmg vs non-morti/demoni; oggetti sacri +50% effetto su di te | ✓ **Imposizione delle Mani** (SUS) — VIT×3 HP, 1/piano |
| Sacerdote | ✓ **Benedizione** (SUS) — regen + immune curse | 🆕 **Esorcismo** (CTRL) — terrore vs undead/demoni 4t (no dmg bonus), 10 MP |
| Sciamano | 🆕 **Compagno Spirituale** (UTIL) — +10% schivata + 1 visione range | ✓ **Totem Curativo** (SUS) — heal area |
| Stregone | 🆕 **Tributo di Sangue** (DMG/RES) — danno magico +1% per ogni 1% HP mancante (cap +100%) | ✓ **Patto Oscuro** (RES) — HP→MP, ATK boost |
| Templare | ✓ **Aura Sacra** (CTRL) — nemici 2 tile -15% ATK | ✓ **Luce Sacra** (DMG) — AoE sacro WIL×1.5 |

### T3
| Classe | Passiva | Attiva (Q) |
|---|---|---|
| Arcanista | ✓ **Assorbimento Arcano** (RES) — 25% dmg mag → MP | 🆕 **Catena Arcana** (DMG) — fino 3 nemici, INT×0.5 ceil/cad, 8 MP |
| Arciere | 🆕 **Tiro Doppio** (DMG) — 25% chance attacco ranged scocca un secondo dardo | ✓ **Freccia Precisa** (DMG) — DEX ranged, cd 2t |
| Berserker | ✓ **Frenesia Totale** (DMG) — +40% ATK se ≥2 nemici adiacenti | 🆕 **Carica Selvaggia** (MOB+DMG) — dash 4 tile, dmg = HP mancante/4, 1/combat |
| Cacc. di Draghi | ✓ **Lama Antipaura** (DMG) — +50% vs nemici con HP > player_max_hp×2 | 🆕 **Affondo Cacciatore** (DMG burst) — colpo ×2 dmg vs big targets, 1/combat, 6 ST |
| Corsaro | ✓ **Colpo Sporco** (CTRL) — 35% chance stun 3t | 🆕 **Sgambetto** (MOB) — swap con nemico adiacente, free action |
| Cronomante | 🆕 **Tessitura Temporale** (RES) — i tuoi cooldown si riducono di 1 ogni 3 turni | ✓ **Rallentamento** (CTRL) — target salta turni alterni INT/2t, 15 MP |
| Custode | 🆕 **Sentinella** (CTRL) — chi ti attacca -10% precisione | ✓ **Scudo Divino** (SUS+DMG) — assorbe VIT×2 + INT/3 riflessi sui nemici adiacenti, 1/piano |
| Demonista | 🆕 **Marchio Demoniaco** (DMG) — ogni 3° colpo: +50% danno | ✓ **Servo Demoniaco** (UTIL) — evoca demone ATK×1.5 HP×0.5, WIL/2t, 20 MP |
| Esploratore | ✓ **Senso del Dungeon** (UTIL) — mappa intera rivelata + 25% XP dungeon | 🆕 **Esplorazione Profonda** (UTIL) — rivela tutti mob e chest del piano, 1/piano |
| Evocatore | 🆕 **Affinità Elementale** (DMG) — evocati infliggono +30% danno | ✓ **Spirito Elementale** (UTIL menu) — fuoco/acqua/terra |
| Geomante | 🆕 **Pelle di Pietra** (SUS) — durante turni in cui non ti muovi, +30% DEF | ✓ **Muro di Terra** (CTRL) — parete temp VIT/3t |
| Illusionista | 🆕 **Tela d'Illusione** (CTRL) — 20% chance attacco subito → colpisce un sosia | ✓ **Sosia** (CTRL) — decoy DEX/4t, 10 MP |
| Inquisitore | 🆕 **Giudizio** (DMG) — vs nemici analizzati: +30% danno | ✓ **Analisi** (UTIL) — rivela stat target, azione libera |
| Mannaro | ✓ **Licantropia** (TRA) — dungeon mode boost | 🆕 **Ululato** (CTRL) — terrore 3 tile 3t, 1/combat |
| Oracolo | ✓ **Presagio P** (UTIL) — vede HP nemici in vista | ✓ **Presagio A** (SUS) — schiva automaticamente prossimi 3 attacchi |
| Piromante | 🆕 **Calore Latente** (DMG) — fisici applicano scottatura 1 dmg/t 3t, stacka fino a 5 | ✓ **Pirobola** (DMG+DoT) — INT dmg + INT/3 DoT 3t, 8 MP |
| Predatore | 🆕 **Sangue di Caccia** (DMG) — dopo aver ucciso, prossimo attacco entro 3t: +50% dmg | ✓ **Primo Colpo** (UTIL) — rivela posizioni nemici del piano |
| Sentinella | ✓ **Posizione di Guardia** (SUS) — DEF stack +1 per turno senza muoverti né attaccare, max 5 stack | 🆕 **Lancia di Posizione** (DMG) — range 3, ×2 dmg se stack pieno (5), 1/combat |
| Spellblade | 🆕 **Tempra Magica** (SUS/RES) — danni magici subiti: 25% → MP | ✓ **Lama Incantata** (DMG) — prossimi 3 attacchi +INT dmg ignora DEF, 12 MP |
| Strega | 🆕 **Sangue Maledetto** (DMG) — maledetti subiscono +25% danno da ogni fonte | ✓ **Maledizione** (CTRL AoE) — AoE 4 tile, target -20% stat 5t, 10 MP |
| Vampiro | ✓ **Morso Vitale** (SUS) — lifesteal 10% ceil danno inferto | 🆕 **Volo di Pipistrello** (MOB) — sorvola nemici (cammina attraverso tile occupate) 4t, 10 HP |
| Viandante | ✓ **Passo Furtivo** (UTIL) — nemici non si allertano entro 5 tile | 🆕 **Vento alle Spalle** (UTIL) — prossimi 3 turni: ogni movimento è azione libera (non consuma turno), 5 ST |

### T4
| Classe | Passiva | Attiva (Q) |
|---|---|---|
| Arcicacciatore | ✓ **Perforazione** (DMG) — attacchi fisici ignorano DEF | 🆕 **Tiro del Maestro** (DMG burst) — colpo DEX×3 range 5, 1/combat |
| Arcimago | 🆕 **Saggezza Magica** (RES) — +50% MP max (no regen) | ✓ **Repertorio Arcano** (DMG cycler) — proiettile/bruciatura/rallentamento |
| Cacc. Anime | ✓ **Raccolta Anime** (RES) — 1 anima per kill, max INT/2 | ✓ **Consumo** (SUS/DMG) — spendi 1 anima per WIL HP o +5 ATK |
| Campione | ✓ **Grazia Divina** (SUS) — revive 50% HP 1/run | ✓ **Benedizione Divina** (DMG) — ATK/DEF ×1.5 per 5t |
| Colosso | ✓ **Resilienza** (SUS) — immune stun/slow/fear (no regen) | 🆕 **Sisma** (CTRL+DMG) — AoE intorno al player (raggio 1), stun + INT/2 dmg, 1/combat |
| Dio Guerra | ✓ **Doppio Colpo** (DMG) — ogni attacco fisico colpisce 2 volte (2° = 50%) | 🆕 **Carica Implacabile** (MOB+DMG) — dash 5 tile, dmg cumul per tile, 1/combat |
| Dominatore | 🆕 **Carisma Oscuro** (UTIL) — controllati durano +50% e +30% ATK | ✓ **Controllo Mentale** (CTRL) — WIL/3t, 1/piano |
| Lich | ✓ **Esercito Non-Morto** (UTIL) — scheletro per kill, max INT/4 | 🆕 **Tocco della Morte** (DMG+UTIL) — WIL×3 + nemico trasforma in scheletro, 1/combat |
| Maestro Tempo | 🆕 **Memoria del Tempo** (UTIL) — registra stato pg (HP/MP/ST/pos) ogni turno, history max 5t | 🆕 **Riavvolgimento** (UTIL) — riporta pg allo stato esatto di N turni fa (max 5), 1/piano, 20 MP |
| Spettro | ✓ **Incorporeità** (MOB) — phase walls + nemici 50% miss | 🆕 **Tocco Spettrale** (DMG+UTIL) — WIL×2 + drena 1 buff dal nemico, 8 MP |

### T5
| Classe | Passiva | Attiva (Q) |
|---|---|---|
| Eletto | ✓ **Prescelto** (UTIL) — tutti gli attr a 10, +2/lv, XP -20% | 🆕 **Plot Armor** (SUS+DMG) — reset HP/MP/ST/cooldowns + immunità 3t, 1/run |
| Morte Incarnata | ✓ **Falce della Morte** (DMG) — kill istantaneo <33% player max_hp | ✓ **Aura Mortale** (DMG_AoE) — nemici entro 1 tile dmg/t |
| Paradosso | ✓ **Caos Assoluto** (RES random) — effetto random ogni turno | 🆕 **Iattura** (CTRL) — effetto random grave su target, 1/combat |
| Specchio Abisso | ✓ **Riflesso dell'Abisso** (DMG reflect) — 100% danno subito → tutti i nemici in vista | 🆕 **Riflesso Oscuro** (DMG) — danno INT×3 su target, 1/combat |
| Vuoto | ✓ **Forma del Vuoto** (SUS) — alla morte rinasce 1 HP 1/run, +1 WIL permanente per combat vinto | ✓ **Intangibilità** (MOB) — phase per X turni |

### T6
| Classe | Passiva | Attiva (Q) |
|---|---|---|
| Divinità | ✓ **God Mode** (UTIL) — immortale, no FOW, 1 dmg per colpo | 🆕 **Decreto** (DMG) — nemico in vista muore istantaneamente, 1/piano |

## Conteggio finale

- **47 abilità nuove** da implementare (passive + active mancanti)
- **6 mantenute come passive_and_active esistenti** (Templare, Esploratore→
  rinominate, Oracolo, Predatore, Cacc. Anime, Campione, Vuoto)
- **0 overlap di categoria** nelle nuove combo (eccezione voluta: Barbaro
  DMG+DMG = puro DPS)

## Roadmap implementazione

| Fase | Cosa | Output |
|---|---|---|
| **17a** | Schema JSON nuovo (passive+active) + ClassRuntime + Validator | Migration Python, schema dual, ClassRuntime supporta entrambi |
| **17b** | ✓ Catalogo combo (questo documento) | Tabella finale approvata |
| **17c** | Implementazione T0+T1 (10 classi) | Scripts in `scripts/classes/specials/`, JSON, locale |
| **17d** | T2+T3 (34 classi) | Batch grosso |
| **17e** | T4+T5+T6 (16 classi) + balance pass | Cinematiche, balance |

## Promemoria game design

- **Movimento = 1 round**: ogni `+N movement` non funziona; servono
  meccaniche come "azione libera" o "dash multi-tile in 1 round" o
  "movement teleport on rivelato".
- **Effetti minimi 3 turni** per stun e debuff: 1-2 turni finiscono prima
  di essere utili (il nemico salta solo 1 attacco).
- **Indipendenza**: ogni abilità deve avere uso da sola. Sinergia = bonus.
- **Barbaro = DPS** (non tank). Coerente col fantasy europeo classico.
