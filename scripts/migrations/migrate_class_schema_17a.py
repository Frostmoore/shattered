# Fase 17a — Migration JSON classi: schema monolitico -> schema dual passive+active.
#
# Per ogni classe in data/classes/tier*/ riscrive il JSON:
#   - rimuove: special_id, special_type, special_name, special_desc, top-level implementation
#   - inserisce: blocchi "passive" {id, name, category, desc, implementation}
#                e "active" {id, name, category, key, cost, cooldown, target, desc, implementation}
#
# implementation.status per slot:
#   - "implemented" se il file scripts/classes/specials/PascalCase(id).gd esiste
#   - "planned"     altrimenti
#
# Tabelle dati ricavate da .claude/plan_class_abilities.md (tabella combo approvata).
# Per i valori cost/cooldown/target sono stati usati defaults sensati dove la
# tabella non specifica numeri esatti; verranno bilanciati nelle fasi 17c-17e.

from __future__ import annotations

import json
import os
import sys
from pathlib import Path
from typing import Any, Dict

ROOT = Path(__file__).resolve().parents[2]
CLASSES_DIR = ROOT / "data" / "classes"
SPECIALS_DIR = ROOT / "scripts" / "classes" / "specials"


def snake_to_pascal(snake: str) -> str:
    return "".join(part[:1].upper() + part[1:] for part in snake.split("_") if part)


def script_exists(special_id: str) -> bool:
    if not special_id:
        return False
    return (SPECIALS_DIR / f"{snake_to_pascal(special_id)}.gd").is_file()


# ── Tabelle combo (passive + active) per tutte le 60 classi ──────────────────

# Helper costruttori per restare concisi:
def P(_id: str, name: str, cat: str, desc: str) -> Dict[str, Any]:
    return {"id": _id, "name": name, "category": cat, "desc": desc}


def A(_id: str, name: str, cat: str, target: str, desc: str,
      cost: Dict[str, int] | None = None,
      cd_type: str = "none", cd_value: int = 0) -> Dict[str, Any]:
    return {
        "id": _id,
        "name": name,
        "category": cat,
        "key": "q",
        "cost": cost or {},
        "cooldown": {"type": cd_type, "value": cd_value},
        "target": target,
        "desc": desc,
    }


# ── TIER 0 ────────────────────────────────────────────────────────────────────
T0 = {
    "contadino": {
        "passive": P("contadino_adattamento", "Adattamento", "UTIL",
                     "Nessun requisito di classe su equipaggiamento. Può usare la Licenza di Classe senza penalità."),
        "active":  A("contadino_shovel_smack", "Manico di Vanga", "CTRL", "enemy",
                     "Colpo che stordisce 2 turni.",
                     cost={"stamina": 5}, cd_type="per_combat", cd_value=1),
    },
}

# ── TIER 1 ────────────────────────────────────────────────────────────────────
T1 = {
    "alchimista": {
        "passive": P("alchemist_tolerance", "Tolleranza Alchemica", "RES",
                     "Consumabili +20% effetto."),
        "active":  A("alchemist_brew", "Mistura", "UTIL", "menu",
                     "Combina 2 consumabili in un effetto unico."),
    },
    "barbaro": {
        "passive": P("barbarian_boiling_blood", "Sangue Bollente", "DMG",
                     "Ogni colpo subito: +5% ATK fino a fine combattimento."),
        "active":  A("barbarian_cleave", "Spaccata", "DMG", "self",
                     "Colpo a tutti i nemici adiacenti pari ad ATK.",
                     cost={"stamina": 8}, cd_type="per_combat", cd_value=1),
    },
    "bardo": {
        "passive": P("bard_echo", "Eco della Musica", "UTIL",
                     "I buff durano +2 turni."),
        "active":  A("bard_song", "Ballata Ispiratrice", "SUS", "self",
                     "ATK/DEF/DEX ×1.2 per 5 turni.",
                     cost={"stamina": 8}, cd_type="per_combat", cd_value=1),
    },
    "druido": {
        "passive": P("druid_nature_blood", "Sangue di Natura", "SUS",
                     "Regen 1 HP ogni 3 step fuori combattimento su tile natura."),
        "active":  A("druid_shapeshift", "Forma Animale", "TRA", "menu",
                     "Cicla forma orso/lupo."),
    },
    "guerriero": {
        "passive": P("warrior_fury", "Furia", "DMG",
                     "Sotto 30% HP: ATK ×1.5."),
        "active":  A("warrior_charge", "Carica", "MOB", "direction",
                     "Dash 3 tile in linea retta + colpo.",
                     cost={"stamina": 6}, cd_type="per_combat", cd_value=1),
    },
    "ladro": {
        "passive": P("rogue_backstab", "Pugnalata", "DMG",
                     "Primo colpo fuori combattimento ×3 danno."),
        "active":  A("rogue_veil", "Velo", "MOB", "self",
                     "Invisibilità per 7 turni; il colpo rompe e conta come primo.",
                     cost={"stamina": 8}, cd_type="per_combat", cd_value=1),
    },
    "mago": {
        "passive": P("mage_thread_of_magic", "Filo di Magia", "RES",
                     "Ogni kill: +3 MP."),
        "active":  A("mage_arcane_bolt", "Proiettile Arcano", "DMG", "enemy",
                     "Proiettile arcano INT ranged.",
                     cost={"mp": 5}),
    },
    "monaco": {
        "passive": P("monk_dodge", "Schivata", "SUS",
                     "DEX/100 chance di evadere (cap 40%)."),
        "active":  A("monk_flying_kick", "Calcio Volante", "MOB", "direction",
                     "Dash 2 tile + stun 2 turni.",
                     cost={"stamina": 5}, cd_type="per_combat", cd_value=1),
    },
    "ranger": {
        "passive": P("ranger_companion", "Compagno Lupo", "UTIL",
                     "Pet permanente al fianco."),
        "active":  A("ranger_command", "Comando Animale", "CTRL", "self",
                     "Lupo frenetico 3 turni (+50% ATK).",
                     cost={"stamina": 4}, cd_type="turns", cd_value=5),
    },
}

# ── TIER 2 ────────────────────────────────────────────────────────────────────
T2 = {
    "assassino": {
        "passive": P("assassin_execute", "Esecuzione/Ombra", "DMG",
                     "Kill istantaneo a nemici sotto 20% HP + invisibilità 1 turno."),
        "active":  A("assassin_poison_blade", "Lama Avvelenata", "CTRL", "enemy",
                     "DoT 3 turni pari a INT/3.",
                     cost={"stamina": 5}, cd_type="per_combat", cd_value=1),
    },
    "biomante": {
        "passive": P("biomancer_symbiosis", "Simbiosi", "SUS",
                     "Consumabili curativi +30% efficacia."),
        "active":  A("biomancer_poison_spores", "Spore Velenose", "CTRL", "tile",
                     "AoE 2 tile, DoT 4 turni.",
                     cost={"mp": 8}, cd_type="per_combat", cd_value=1),
    },
    "cacciatore_di_taglie": {
        "passive": P("bounty_hunter_headhunter", "Cacciatore di Teste", "RES",
                     "Uccidere nemici dà +50% oro/loot."),
        "active":  A("bounty_hunter_mark", "Marchio", "DMG", "enemy",
                     "Target marchiato +30% danno ricevuto.",
                     cost={"stamina": 4}, cd_type="per_combat", cd_value=1),
    },
    "cavaliere": {
        "passive": P("knight_charge", "Carica", "DMG",
                     "Movimento in linea retta: ×2 danno + stun 2 turni."),
        "active":  A("knight_defensive_stance", "Postura Difensiva", "SUS", "self",
                     "Per 3 turni: DEF +50%, ATK -25%.",
                     cost={"stamina": 6}, cd_type="per_combat", cd_value=1),
    },
    "gladiatore": {
        "passive": P("gladiator_adrenaline", "Adrenalina", "DMG",
                     "+1 ATK per kill (max +10), decay 1 stack ogni 3 turni senza kill."),
        "active":  A("gladiator_retaliation", "Rappresaglia", "CTRL", "self",
                     "Prossimo turno: ogni attacco subito ritorna 50%.",
                     cost={"stamina": 5}, cd_type="per_combat", cd_value=1),
    },
    "inventore": {
        "passive": P("inventor_ingenuity", "Ingegno", "UTIL",
                     "Apre porte e identifica oggetti senza costo."),
        "active":  A("inventor_trap", "Trappola", "CTRL", "tile",
                     "Piazza fino a 3 trappole, INT×2 danno.",
                     cost={"stamina": 4}),
    },
    "negromante": {
        "passive": P("necro_carrion", "Carogna", "RES",
                     "+5 MP per cadavere adiacente quando ti muovi."),
        "active":  A("necro_raise_dead", "Risurrezione", "UTIL", "tile",
                     "Risolleva un nemico per INT/2 turni.",
                     cost={"mp": 15}, cd_type="per_combat", cd_value=1),
    },
    "paladino": {
        "passive": P("paladin_light_aura", "Aura di Luce", "DMG",
                     "+30% danno vs non-morti/demoni; oggetti sacri +50% efficacia."),
        "active":  A("paladin_lay_on_hands", "Imposizione delle Mani", "SUS", "self",
                     "Cura VIT×3 HP.",
                     cd_type="per_floor", cd_value=1),
    },
    "sacerdote": {
        "passive": P("priest_blessing", "Benedizione", "SUS",
                     "Regen costante + immunità a maledizioni."),
        "active":  A("priest_exorcism", "Esorcismo", "CTRL", "enemy",
                     "Terrore 4 turni vs undead/demoni.",
                     cost={"mp": 10}, cd_type="per_combat", cd_value=1),
    },
    "sciamano": {
        "passive": P("shaman_spirit_companion", "Compagno Spirituale", "UTIL",
                     "+10% schivata e +1 di range visione."),
        "active":  A("shaman_totem", "Totem Curativo", "SUS", "tile",
                     "Piazza un totem che cura l'area circostante.",
                     cost={"mp": 10}, cd_type="per_combat", cd_value=1),
    },
    "stregone": {
        "passive": P("warlock_blood_tribute", "Tributo di Sangue", "DMG",
                     "Danno magico +1% per ogni 1% HP mancante (cap +100%)."),
        "active":  A("warlock_dark_pact", "Patto Oscuro", "RES", "self",
                     "Converte HP in MP e potenzia ATK.",
                     cost={"hp": 10}, cd_type="per_combat", cd_value=1),
    },
    "templare": {
        # passive_and_active: stesso script id su entrambi gli slot, così
        # ClassRuntime carica un'unica istanza di TemplarHolyAura.gd.
        "passive": P("templar_holy_aura", "Aura Sacra", "CTRL",
                     "Nemici entro 2 tile: -15% ATK."),
        "active":  A("templar_holy_aura", "Luce Sacra", "DMG", "self",
                     "AoE sacro pari a WIL×1.5 su tutti i nemici in vista.",
                     cost={"mp": 20}, cd_type="turns", cd_value=5),
    },
}

# ── TIER 3 ────────────────────────────────────────────────────────────────────
T3 = {
    "arcanista": {
        "passive": P("arcanist_absorb", "Assorbimento Arcano", "RES",
                     "25% del danno magico subito convertito in MP."),
        "active":  A("arcanist_chain", "Catena Arcana", "DMG", "enemy",
                     "Fino a 3 nemici a catena, INT×0.5 ceil ciascuno.",
                     cost={"mp": 8}, cd_type="per_combat", cd_value=1),
    },
    "arciere": {
        "passive": P("archer_double_shot", "Tiro Doppio", "DMG",
                     "25% chance che un attacco ranged scocchi un secondo dardo."),
        "active":  A("archer_arrow", "Freccia Precisa", "DMG", "enemy",
                     "Attacco ranged DEX-based ad alta precisione.",
                     cd_type="turns", cd_value=2),
    },
    "berserker": {
        "passive": P("berserker_frenzy", "Frenesia Totale", "DMG",
                     "+40% ATK se ci sono almeno 2 nemici adiacenti."),
        "active":  A("berserker_wild_charge", "Carica Selvaggia", "MOB", "direction",
                     "Dash 4 tile, danno = HP mancante/4.",
                     cd_type="per_combat", cd_value=1),
    },
    "cacciatore_di_draghi": {
        "passive": P("dragonhunter_slayer", "Lama Antipaura", "DMG",
                     "+50% danno vs nemici con HP > 2× HP max del player."),
        "active":  A("dragonhunter_thrust", "Affondo Cacciatore", "DMG", "enemy",
                     "Colpo ×2 vs nemici grandi.",
                     cost={"stamina": 6}, cd_type="per_combat", cd_value=1),
    },
    "corsaro": {
        "passive": P("corsair_dirty_hit", "Colpo Sporco", "CTRL",
                     "35% chance di stunnare il bersaglio per 3 turni."),
        "active":  A("corsair_trip", "Sgambetto", "MOB", "enemy",
                     "Scambia posizione col nemico adiacente (free action)."),
    },
    "cronomante": {
        "passive": P("chrono_weave", "Tessitura Temporale", "RES",
                     "I tuoi cooldown si riducono di 1 ogni 3 turni."),
        "active":  A("chrono_slow", "Rallentamento", "CTRL", "enemy",
                     "Target salta turni alterni per INT/2 turni.",
                     cost={"mp": 15}, cd_type="per_combat", cd_value=1),
    },
    "custode": {
        "passive": P("guardian_sentinel", "Sentinella", "CTRL",
                     "Chi ti attacca: -10% precisione."),
        "active":  A("guardian_shield", "Scudo Divino", "SUS", "self",
                     "Assorbe VIT×2 e riflette INT/3 ai nemici adiacenti.",
                     cd_type="per_floor", cd_value=1),
    },
    "demonista": {
        "passive": P("demonist_mark", "Marchio Demoniaco", "DMG",
                     "Ogni 3° colpo: +50% danno."),
        "active":  A("demonist_summon", "Servo Demoniaco", "UTIL", "self",
                     "Evoca un demone con ATK×1.5 e HP×0.5 per WIL/2 turni.",
                     cost={"mp": 20}, cd_type="per_combat", cd_value=1),
    },
    "esploratore": {
        "passive": P("explorer_sense", "Senso del Dungeon", "UTIL",
                     "Mappa intera rivelata all'ingresso, +25% XP dungeon."),
        "active":  A("explorer_deep_scan", "Esplorazione Profonda", "UTIL", "self",
                     "Rivela tutti i mob e i chest del piano.",
                     cd_type="per_floor", cd_value=1),
    },
    "evocatore": {
        "passive": P("summoner_affinity", "Affinità Elementale", "DMG",
                     "Evocati infliggono +30% danno."),
        "active":  A("summoner_elemental", "Spirito Elementale", "UTIL", "menu",
                     "Evoca spirito di fuoco/acqua/terra."),
    },
    "geomante": {
        "passive": P("geo_stoneskin", "Pelle di Pietra", "SUS",
                     "Nei turni in cui non ti muovi, +30% DEF."),
        "active":  A("geo_wall", "Muro di Terra", "CTRL", "tile",
                     "Crea una parete temporanea per VIT/3 turni.",
                     cost={"mp": 10}, cd_type="per_combat", cd_value=1),
    },
    "illusionista": {
        "passive": P("illusionist_canvas", "Tela d'Illusione", "CTRL",
                     "20% chance che un attacco subito colpisca un sosia."),
        "active":  A("illusionist_double", "Sosia", "CTRL", "tile",
                     "Decoy che dura DEX/4 turni.",
                     cost={"mp": 10}, cd_type="per_combat", cd_value=1),
    },
    "inquisitore": {
        "passive": P("inquisitor_judgment", "Giudizio", "DMG",
                     "+30% danno vs nemici analizzati."),
        "active":  A("inquisitor_analyze", "Analisi", "UTIL", "enemy",
                     "Rivela le stat del bersaglio. Azione libera."),
    },
    "mannaro": {
        "passive": P("werewolf_form", "Licantropia", "TRA",
                     "Boost stat in modalità dungeon."),
        "active":  A("werewolf_howl", "Ululato", "CTRL", "self",
                     "Terrore in 3 tile per 3 turni.",
                     cost={"stamina": 8}, cd_type="per_combat", cd_value=1),
    },
    "oracolo": {
        "passive": P("oracle_foresight", "Presagio", "UTIL",
                     "Vede gli HP di tutti i nemici in vista."),
        "active":  A("oracle_foresight", "Presagio", "SUS", "self",
                     "Schiva automaticamente i prossimi 3 attacchi.",
                     cd_type="per_combat", cd_value=1),
    },
    "piromante": {
        "passive": P("pyromancer_latent_heat", "Calore Latente", "DMG",
                     "Gli attacchi fisici applicano scottatura 1 dmg/t 3t (stack 5)."),
        "active":  A("pyromancer_fireball", "Pirobola", "DMG", "enemy",
                     "INT danno + INT/3 DoT 3 turni.",
                     cost={"mp": 8}, cd_type="per_combat", cd_value=1),
    },
    "predatore": {
        "passive": P("predator_blood_hunt", "Sangue di Caccia", "DMG",
                     "Dopo aver ucciso: prossimo attacco entro 3 turni +50% danno."),
        "active":  A("predator_first_strike", "Primo Colpo", "UTIL", "self",
                     "Rivela le posizioni di tutti i nemici del piano.",
                     cd_type="per_floor", cd_value=1),
    },
    "sentinella": {
        "passive": P("sentinel_guard", "Posizione di Guardia", "SUS",
                     "DEF +1 stack per turno senza muoverti o attaccare, max 5."),
        "active":  A("sentinel_position_spear", "Lancia di Posizione", "DMG", "enemy",
                     "Range 3, danno ×2 se stack pieno (5).",
                     cd_type="per_combat", cd_value=1),
    },
    "spellblade": {
        "passive": P("spellblade_magic_temper", "Tempra Magica", "SUS",
                     "25% dei danni magici subiti convertiti in MP."),
        "active":  A("spellblade_enchant", "Lama Incantata", "DMG", "self",
                     "Prossimi 3 attacchi +INT danno, ignora DEF.",
                     cost={"mp": 12}, cd_type="per_combat", cd_value=1),
    },
    "strega": {
        "passive": P("witch_cursed_blood", "Sangue Maledetto", "DMG",
                     "Bersagli maledetti subiscono +25% danno da ogni fonte."),
        "active":  A("witch_curse", "Maledizione", "CTRL", "tile",
                     "AoE 4 tile, target -20% stat per 5 turni.",
                     cost={"mp": 10}, cd_type="per_combat", cd_value=1),
    },
    "vampiro": {
        "passive": P("vampire_lifesteal", "Morso Vitale", "SUS",
                     "Lifesteal 10% ceil del danno inferto."),
        "active":  A("vampire_bat_flight", "Volo di Pipistrello", "MOB", "self",
                     "Sorvola nemici (passi attraverso tile occupate) per 4 turni.",
                     cost={"hp": 10}, cd_type="per_combat", cd_value=1),
    },
    "viandante": {
        "passive": P("wanderer_stealth", "Passo Furtivo", "UTIL",
                     "I nemici non si allertano entro 5 tile."),
        "active":  A("wanderer_tailwind", "Vento alle Spalle", "UTIL", "self",
                     "Prossimi 3 turni: ogni movimento è azione libera.",
                     cost={"stamina": 5}, cd_type="per_combat", cd_value=1),
    },
}

# ── TIER 4 ────────────────────────────────────────────────────────────────────
T4 = {
    "arcicacciatore": {
        "passive": P("archunter_pierce", "Perforazione", "DMG",
                     "Gli attacchi fisici ignorano la DEF."),
        "active":  A("archunter_master_shot", "Tiro del Maestro", "DMG", "enemy",
                     "Colpo DEX×3 con range 5.",
                     cd_type="per_combat", cd_value=1),
    },
    "arcimago": {
        "passive": P("archmage_wisdom", "Saggezza Magica", "RES",
                     "+50% MP max (no regen)."),
        "active":  A("archmage_repertoire", "Repertorio Arcano", "DMG", "menu",
                     "Cicla proiettile / bruciatura / rallentamento.",
                     cost={"mp": 10}, cd_type="turns", cd_value=2),
    },
    "cacciatore_anime": {
        "passive": P("soul_harvest", "Raccolta Anime", "RES",
                     "1 anima per kill, max INT/2."),
        "active":  A("soul_harvest", "Consumo", "SUS", "self",
                     "Spendi 1 anima per WIL HP o +5 ATK."),
    },
    "campione": {
        "passive": P("champion_divine", "Grazia Divina", "SUS",
                     "Revive a 50% HP, 1 volta per run."),
        "active":  A("champion_divine", "Benedizione Divina", "DMG", "self",
                     "ATK/DEF ×1.5 per 5 turni.",
                     cd_type="per_combat", cd_value=1),
    },
    "colosso": {
        "passive": P("colossus_resilience", "Resilienza", "SUS",
                     "Immune a stun/slow/fear (no regen)."),
        "active":  A("colossus_quake", "Sisma", "CTRL", "self",
                     "AoE raggio 1 attorno al player: stun + INT/2 danno.",
                     cd_type="per_combat", cd_value=1),
    },
    "dio_guerra": {
        "passive": P("war_god_double", "Doppio Colpo", "DMG",
                     "Ogni attacco fisico colpisce 2 volte (secondo al 50%)."),
        "active":  A("war_god_relentless_charge", "Carica Implacabile", "MOB", "direction",
                     "Dash 5 tile, danno cumulativo per tile.",
                     cd_type="per_combat", cd_value=1),
    },
    "dominatore": {
        "passive": P("dominator_dark_charisma", "Carisma Oscuro", "UTIL",
                     "Nemici controllati durano +50% e +30% ATK."),
        "active":  A("dominator_control", "Controllo Mentale", "CTRL", "enemy",
                     "Controlla un nemico per WIL/3 turni.",
                     cost={"mp": 25}, cd_type="per_floor", cd_value=1),
    },
    "lich": {
        "passive": P("liche_army", "Esercito Non-Morto", "UTIL",
                     "Scheletro per kill, max INT/4."),
        "active":  A("liche_death_touch", "Tocco della Morte", "DMG", "enemy",
                     "WIL×3 danno + nemico trasformato in scheletro.",
                     cost={"mp": 20}, cd_type="per_combat", cd_value=1),
    },
    "maestro_tempo": {
        "passive": P("time_memory", "Memoria del Tempo", "UTIL",
                     "Registra HP/MP/ST/pos del player ogni turno (history max 5)."),
        "active":  A("time_rewind", "Riavvolgimento", "UTIL", "self",
                     "Riporta il player allo stato di N turni fa (max 5).",
                     cost={"mp": 20}, cd_type="per_floor", cd_value=1),
    },
    "spettro": {
        "passive": P("specter_phase", "Incorporeità", "MOB",
                     "Phase walls + nemici 50% miss."),
        "active":  A("specter_touch", "Tocco Spettrale", "DMG", "enemy",
                     "WIL×2 danno + drena 1 buff dal nemico.",
                     cost={"mp": 8}, cd_type="per_combat", cd_value=1),
    },
}

# ── TIER 5 ────────────────────────────────────────────────────────────────────
T5 = {
    "eletto": {
        "passive": P("chosen_one", "Prescelto", "UTIL",
                     "Tutti gli attributi a 10, +2 per livello, XP -20%."),
        "active":  A("chosen_plot_armor", "Plot Armor", "SUS", "self",
                     "Reset HP/MP/ST/cooldowns + immunità 3 turni.",
                     cd_type="per_run", cd_value=1),
    },
    "morte_incarnata": {
        "passive": P("death_incarnate", "Falce della Morte", "DMG",
                     "Kill istantaneo a nemici sotto 33% HP max del player."),
        "active":  A("death_incarnate", "Aura Mortale", "DMG", "self",
                     "Nemici entro 1 tile subiscono danno ogni turno."),
    },
    "paradosso": {
        "passive": P("paradox_chaos", "Caos Assoluto", "RES",
                     "Effetto random ogni turno."),
        "active":  A("paradox_jinx", "Iattura", "CTRL", "enemy",
                     "Effetto random grave sul bersaglio.",
                     cd_type="per_combat", cd_value=1),
    },
    "specchio_abisso": {
        "passive": P("abyss_mirror", "Riflesso dell'Abisso", "DMG",
                     "100% del danno subito riflesso su tutti i nemici in vista."),
        "active":  A("abyss_dark_reflection", "Riflesso Oscuro", "DMG", "enemy",
                     "INT×3 danno sul bersaglio.",
                     cd_type="per_combat", cd_value=1),
    },
    "vuoto": {
        "passive": P("void_form", "Forma del Vuoto", "SUS",
                     "Alla morte rinasce a 1 HP (1/run), +1 WIL permanente per combat vinto."),
        "active":  A("void_form", "Intangibilità", "MOB", "self",
                     "Phase per X turni."),
    },
}

# ── TIER 6 ────────────────────────────────────────────────────────────────────
T6 = {
    "divinita": {
        "passive": P("god_mode", "God Mode", "UTIL",
                     "Immortale, niente fog of war, 1 danno per colpo subito."),
        "active":  A("divinity_decree", "Decreto", "DMG", "enemy",
                     "Nemico in vista muore istantaneamente.",
                     cd_type="per_floor", cd_value=1),
    },
}

CLASS_TABLE: Dict[str, Dict[str, Any]] = {}
for tier_table in (T0, T1, T2, T3, T4, T5, T6):
    CLASS_TABLE.update(tier_table)

# Chiavi del vecchio schema da rimuovere a livello top-level.
DEPRECATED_KEYS = ("special_id", "special_type", "special_name",
                   "special_desc", "implementation")

# Ordine canonico dei campi nel nuovo JSON (cosmetico, ma utile per diff).
NEW_FIELD_ORDER = [
    "id", "name", "desc", "tier", "combat_type", "primary",
    "growth", "growth_curve", "respec_bonus",
    "passive", "active",
    "unlock",
    "loot_archetype", "allowed_item_types",
    "evolves_to",
]


def reorder_dict(d: Dict[str, Any]) -> Dict[str, Any]:
    out: Dict[str, Any] = {}
    for k in NEW_FIELD_ORDER:
        if k in d:
            out[k] = d[k]
    for k, v in d.items():
        if k not in out:
            out[k] = v
    return out


def migrate_one(path: Path) -> tuple[bool, str]:
    # Alcuni JSON hanno BOM (es. contadino.json). utf-8-sig lo gestisce.
    raw = path.read_bytes().decode("utf-8-sig")
    data: Dict[str, Any] = json.loads(raw)
    cid = str(data.get("id", ""))
    if cid not in CLASS_TABLE:
        return False, f"  skip {path.name}: id '{cid}' non in tabella"

    new = CLASS_TABLE[cid]
    passive_block = dict(new["passive"])
    active_block  = dict(new["active"])

    # Implementation status per slot in base ai file presenti.
    passive_block["implementation"] = {
        "status": "implemented" if script_exists(passive_block["id"]) else "planned"
    }
    active_block["implementation"] = {
        "status": "implemented" if script_exists(active_block["id"]) else "planned"
    }

    # Rimuovo i campi vecchi e injetto i nuovi.
    for k in DEPRECATED_KEYS:
        data.pop(k, None)

    data["passive"] = passive_block
    data["active"]  = active_block

    data = reorder_dict(data)

    text = json.dumps(data, indent="\t", ensure_ascii=False)
    text = text.replace("\n", "\r\n") + "\r\n"
    path.write_bytes(text.encode("utf-8"))
    return True, f"  ok   {path.name} (passive={passive_block['implementation']['status']}, active={active_block['implementation']['status']})"


def main() -> int:
    if not CLASSES_DIR.is_dir():
        print(f"ERR: directory non trovata: {CLASSES_DIR}", file=sys.stderr)
        return 1

    total = 0
    migrated = 0
    skipped: list[str] = []

    for tier_dir in sorted(CLASSES_DIR.iterdir()):
        if not tier_dir.is_dir():
            continue
        print(f"\n== {tier_dir.name} ==")
        for path in sorted(tier_dir.glob("*.json")):
            total += 1
            ok, msg = migrate_one(path)
            print(msg)
            if ok:
                migrated += 1
            else:
                skipped.append(msg.strip())

    print(f"\n== Risultato ==")
    print(f"   totali:    {total}")
    print(f"   migrati:   {migrated}")
    print(f"   skippati:  {len(skipped)}")
    for s in skipped:
        print(f"   - {s}")

    # Sanity check copertura.
    not_in_table = [cid for cid in []]
    if migrated != len(CLASS_TABLE):
        print(f"\nWARN: classi in tabella ({len(CLASS_TABLE)}) != migrate ({migrated}).")
        return 2

    return 0


if __name__ == "__main__":
    sys.exit(main())
