#!/usr/bin/env python3
# M7 — Autoraggio effetti reali per le 22 classi T3 (role-mapping).
# Aggiunge a T1/T2: reveal (esploratore/inquisitore/viandante), transform
# (mannaro), lifesteal (vampiro/berserker/mannaro), summon elementale/demone.
# Placeholder: MAIN→attack|intelligence, DTYPE→physical|magic, RES→stamina|mp.

import json, re
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
CLASSES_DIR = REPO / "data" / "classes"
ABIL = REPO / "data" / "abilities"
BUFF = REPO / "data" / "buffs"
CASTER_TYPES = {"magic", "caster", "psy"}


def dmg(mult, aoe=None, lifesteal=None):
    e = {"type": "damage", "formula": f"MAIN * {mult}", "damage_type": "DTYPE"}
    if aoe is not None: e["aoe"] = {"radius": aoe}
    if lifesteal is not None: e["lifesteal"] = lifesteal
    return e

def status(sid, dur, data=None, aoe=None):
    e = {"type": "status_apply", "id": sid, "duration": dur, "stacking": "refresh",
         "data": data if data is not None else {}}
    if aoe is not None: e["aoe"] = {"radius": aoe}
    return e

def dot(sid, dur, ptf):
    return {"type": "status_apply", "id": sid, "duration": dur, "stacking": "refresh",
            "data": {"dmg_per_turn_formula": ptf}}

def buff_atk(mult, dur): return {"type": "buff_self", "stat": "atk", "mult": mult, "duration": dur}
def defend(mt, dur):     return {"type": "status_apply", "id": "defend", "duration": dur, "stacking": "refresh", "data": {"dmg_taken_mult": mt}}
def heal(f):             return {"type": "heal", "formula": f}
def restore_mp(f):       return {"type": "restore_mp", "formula": f}
def summon(sid):         return {"type": "summon", "summon_id": sid}
def transform(fid):      return {"type": "transform", "form_id": fid}
def reveal(mode, radius=None):
    e = {"type": "reveal", "mode": mode}
    if radius is not None: e["radius"] = radius
    return e
def cond(modifier, condition=None):
    e = {"type": "conditional_modifier", "modifier": modifier}
    if condition is not None: e["condition"] = condition
    return e

def ab(arch, cat, target, cost, cd, rng, effects, desc, hpc=0):
    return {"_kind": "ability", "archetype": arch, "category": cat, "target": target,
            "cost": cost, "hpc": hpc, "cooldown": cd, "range": rng, "effects": effects, "desc": desc}

def bf(sg, pol, pri, desc, mod=None, archetype="self_buff", category="SUS", trigger=None, effects=None):
    d = {"_kind": "buff", "stack_group": sg, "stacking_policy": pol, "priority": pri,
         "archetype": archetype, "category": category, "desc": desc}
    if trigger is not None: d["trigger"] = trigger
    d["effects"] = effects if effects is not None else [mod]
    return d

CD_T = lambda v: {"type": "turns", "value": v, "tick_policy": "danger_only"}
CD_PC = {"type": "per_combat", "value": 1}
ON_KILL = {"event": "on_kill", "filters": {"killer": "player"}}

# Buff comuni
def b_attr(cid, attr, n=1, desc=None):
    return bf(cid+"_passive","unique",10, desc or f"+{n} {attr.upper()}.", cond({attr+"_add":n}), category="UTIL")
def b_hp(cid, n=12):  return bf(cid+"_buff_b","unique",10, f"+{n} HP max.", cond({"max_hp_add":n}))
def b_mp(cid, n=12):  return bf(cid+"_buff_b","unique",10, f"+{n} MP max.", cond({"max_mp_add":n}))
def b_atk(cid, n=2):  return bf(cid+"_buff_b","unique",10, f"+{n} ATK.", cond({"attack_add":n}))
def b_def(cid, n=2):  return bf(cid+"_buff_b","unique",10, f"+{n} DIF.", cond({"defense_add":n}))
def b_lowhp(pri=9, mult=1.5, thr=40):
    return bf("low_hp_damage_bonus","highest_only",pri, f"Sotto il {thr}% dei PV: ATK ×{mult}.",
              cond({"attack_multiplier":mult}, f"hp_percent < {thr}"), archetype="execute_low_hp", category="DMG")


DESIGN = {
  "arcanista": {
    "ability_1": ab("single_target_spell","DMG","enemy",4,CD_T(2),5,[dmg(1.6)],"Raffica arcana: MAIN ×1.6."),
    "ability_2": ab("self_buff","DMG","self",4,CD_T(5),None,[buff_atk(1.4,3)],"Focus arcano: +40% potere per 3t."),
    "ability_3": ab("aoe_damage","DMG","tile",6,CD_T(4),4,[dmg(1.7,aoe=1)],"Detonazione: MAIN ×1.7 in area."),
    "ultimate":  ab("single_target_spell","DMG","enemy",8,CD_PC,5,[dmg(3.0),dot("burn",3,"max(1, intelligence / 2)")],"Annichilimento: MAIN ×3 + incendio."),
    "buff_a": b_attr("arcanista","int",1,"Erudizione magica: +1 INT."), "buff_b": b_mp("arcanista",12),
  },
  "arciere": {
    "ability_1": ab("ranged_projectile","DMG","enemy",3,CD_T(2),6,[dmg(1.6)],"Tiro preciso: MAIN ×1.6 a distanza."),
    "ability_2": ab("self_buff","DMG","self",3,CD_T(5),None,[buff_atk(1.4,3)],"Mira: +40% ATK per 3t."),
    "ability_3": ab("ranged_projectile","DMG","enemy",4,CD_T(4),6,[dmg(1.4),dot("bleed",3,"max(1, attack / 4)")],"Freccia lacerante: MAIN ×1.4 + sanguinamento."),
    "ultimate":  ab("ranged_projectile","DMG","enemy",6,CD_PC,7,[dmg(2.6)],"Colpo al cuore: MAIN ×2.6 a lunga gittata."),
    "buff_a": b_attr("arciere","dex"), "buff_b": b_atk("arciere",2),
  },
  "berserker": {
    "ability_1": ab("directional_damage","DMG","direction",3,CD_T(2),1,[dmg(1.7)],"Sfondamento: MAIN ×1.7."),
    "ability_2": ab("self_buff","DMG","self",3,CD_T(5),None,[buff_atk(1.5,3)],"Frenesia: +50% ATK per 3t."),
    "ability_3": ab("lifesteal_hit","DMG","direction",4,CD_T(3),1,[dmg(1.5,lifesteal=0.4)],"Morso furioso: MAIN ×1.5, assorbe il 40% come PV."),
    "ultimate":  ab("aoe_damage","DMG","direction",6,CD_PC,1,[dmg(2.4,aoe=1,lifesteal=0.4)],"Carneficina: MAIN ×2.4 in area, assorbe PV."),
    "buff_a": b_lowhp(9,1.5,40), "buff_b": b_hp("berserker",12),
  },
  "cacciatore_di_draghi": {
    "ability_1": ab("directional_damage","DMG","direction",3,CD_T(2),1,[dmg(1.7)],"Fendente da caccia: MAIN ×1.7."),
    "ability_2": ab("self_buff","SUS","self",3,CD_T(5),None,[defend(0.55,3)],"Guardia anti-bestia: -45% danni per 3t."),
    "ability_3": ab("directional_damage","DMG","direction",4,CD_T(4),1,[dmg(1.5),status("marked",3,{"dmg_taken_mult":1.3})],"Punto debole: MAIN ×1.5 + vulnerabilità."),
    "ultimate":  ab("execute_low_hp","DMG","enemy",6,CD_PC,1,[dmg(3.5)],"Colpo del cacciatore: MAIN ×3.5."),
    "buff_a": b_hp("cacciatore_di_draghi",12), "buff_b": b_atk("cacciatore_di_draghi",2),
  },
  "corsaro": {
    "ability_1": ab("directional_damage","DMG","direction",3,CD_T(2),1,[dmg(1.5),dot("bleed",3,"max(1, attack / 4)")],"Stoccata sleale: MAIN ×1.5 + sanguinamento."),
    "ability_2": ab("self_buff","DMG","self",3,CD_T(5),None,[buff_atk(1.4,3)],"Spavalderia: +40% ATK per 3t."),
    "ability_3": ab("directional_damage","CTRL","direction",4,CD_T(4),1,[dmg(1.2),status("slow",2)],"Sabbia negli occhi: MAIN ×1.2 e rallenta."),
    "ultimate":  ab("directional_damage","DMG","direction",6,CD_PC,1,[dmg(2.4),dot("bleed",4,"max(1, attack / 3)")],"Sventramento: MAIN ×2.4 + emorragia."),
    "buff_a": b_attr("corsaro","dex"), "buff_b": b_atk("corsaro",2),
  },
  "cronomante": {
    "ability_1": ab("single_target_spell","CTRL","enemy",4,CD_T(2),5,[dmg(1.5),status("slow",2)],"Distorsione: MAIN ×1.5 e rallenta."),
    "ability_2": ab("self_buff","DMG","self",4,CD_T(5),None,[buff_atk(1.4,3)],"Accelerazione: +40% potere per 3t."),
    "ability_3": ab("single_target_spell","CTRL","enemy",4,CD_T(4),5,[dmg(1.3),status("stun",1)],"Stasi: MAIN ×1.3 e ferma il tempo del nemico 1t."),
    "ultimate":  ab("aoe_damage","CTRL","tile",8,CD_PC,5,[dmg(2.4,aoe=1),status("slow",3,aoe=1)],"Frattura temporale: MAIN ×2.4 in area e rallenta tutti."),
    "buff_a": b_attr("cronomante","int",1,"Percezione temporale: +1 INT."), "buff_b": b_mp("cronomante",12),
  },
  "custode": {
    "ability_1": ab("directional_damage","DMG","direction",3,CD_T(2),1,[dmg(1.4)],"Colpo protettivo: MAIN ×1.4."),
    "ability_2": ab("self_buff","SUS","self",3,CD_T(5),None,[defend(0.4,4)],"Baluardo: -60% danni per 4t."),
    "ability_3": ab("directional_damage","CTRL","direction",4,CD_T(4),1,[dmg(1.3),status("stun",1)],"Scudata: MAIN ×1.3 e stordisce."),
    "ultimate":  ab("heal_self","SUS","self",6,CD_PC,None,[heal("attack * 2 + 25"),defend(0.4,3)],"Ultima difesa: grande cura e -60% danni 3t."),
    "buff_a": b_hp("custode",15), "buff_b": b_def("custode",2),
  },
  "demonista": {
    "ability_1": ab("single_target_spell","DMG","enemy",2,CD_T(2),5,[dmg(1.7)],"Fiamma abissale: MAIN ×1.7 (alimentata dal sangue).",hpc=2),
    "ability_2": ab("summon_minion","MOB","self",6,CD_T(5),None,[summon("summon_demon")],"Vincola Demone: evoca un demone combattente."),
    "ability_3": ab("single_target_spell","CTRL","enemy",4,CD_T(4),5,[dmg(1.4),status("curse",3,{"atk_mult":0.7})],"Patto debilitante: MAIN ×1.4 e indebolisce."),
    "ultimate":  ab("single_target_spell","DMG","enemy",4,CD_PC,5,[dmg(3.0)],"Cataclisma demoniaco: MAIN ×3 a costo del sangue.",hpc=8),
    "buff_a": b_attr("demonista","int",1,"Conoscenza proibita: +1 INT."), "buff_b": b_mp("demonista",12),
  },
  "esploratore": {
    "ability_1": ab("ranged_projectile","DMG","enemy",3,CD_T(2),6,[dmg(1.5)],"Tiro da ricognizione: MAIN ×1.5."),
    "ability_2": ab("reveal_area","UTIL","self",3,CD_T(6),None,[reveal("radius",8)],"Mappatura: rivela l'area circostante (raggio 8)."),
    "ability_3": ab("ranged_projectile","CTRL","enemy",4,CD_T(4),6,[dmg(1.3),status("slow",2)],"Tiro di disturbo: MAIN ×1.3 e rallenta."),
    "ultimate":  ab("ranged_projectile","DMG","enemy",6,CD_PC,7,[dmg(2.4)],"Colpo da maestro: MAIN ×2.4."),
    "buff_a": b_attr("esploratore","dex"), "buff_b": b_atk("esploratore",2),
  },
  "evocatore": {
    "ability_1": ab("single_target_spell","DMG","enemy",4,CD_T(2),5,[dmg(1.4)],"Scarica elementale: MAIN ×1.4."),
    "ability_2": ab("summon_minion","MOB","self",6,CD_T(5),None,[summon("summon_elemental")],"Evoca Elementale: chiama un elementale dal piano eterico."),
    "ability_3": ab("single_target_spell","CTRL","enemy",4,CD_T(4),5,[dmg(1.3),status("slow",2)],"Vincolo elementale: MAIN ×1.3 e rallenta."),
    "ultimate":  ab("summon_minion","MOB","self",8,CD_PC,None,[summon("summon_elemental"),buff_atk(1.4,4)],"Convergenza: evoca un elementale e +40% potere 4t."),
    "buff_a": b_attr("evocatore","int",1,"Legame eterico: +1 INT."), "buff_b": b_mp("evocatore",12),
  },
  "geomante": {
    "ability_1": ab("single_target_spell","DMG","enemy",4,CD_T(2),5,[dmg(1.5)],"Scheggia di roccia: MAIN ×1.5."),
    "ability_2": ab("self_buff","SUS","self",4,CD_T(5),None,[defend(0.5,4)],"Pelle di pietra: -50% danni per 4t."),
    "ability_3": ab("aoe_damage","CTRL","tile",6,CD_T(4),4,[dmg(1.4,aoe=1),status("stun",1,aoe=1)],"Sisma: MAIN ×1.4 in area e stordisce."),
    "ultimate":  ab("aoe_damage","CTRL","tile",8,CD_PC,4,[dmg(2.6,aoe=2),status("stun",2,aoe=2)],"Frattura tellurica: MAIN ×2.6 in area ampia e stordisce 2t."),
    "buff_a": b_attr("geomante","vit",1,"Radicamento: +1 VIT."), "buff_b": b_hp("geomante",12),
  },
  "illusionista": {
    "ability_1": ab("single_target_spell","DMG","enemy",4,CD_T(2),5,[dmg(1.4)],"Lama mentale: MAIN ×1.4."),
    "ability_2": ab("self_buff","SUS","self",4,CD_T(5),None,[defend(0.55,3)],"Immagine speculare: -45% danni per 3t."),
    "ability_3": ab("single_target_spell","CTRL","enemy",4,CD_T(4),5,[dmg(1.2),status("stun",1)],"Confusione: MAIN ×1.2 e stordisce 1t."),
    "ultimate":  ab("aoe_damage","CTRL","tile",8,CD_PC,5,[dmg(2.2,aoe=2),status("slow",3,aoe=2)],"Caleidoscopio: MAIN ×2.2 in area e rallenta tutti."),
    "buff_a": b_attr("illusionista","int",1,"Mente acuta: +1 INT."), "buff_b": b_mp("illusionista",10),
  },
  "inquisitore": {
    "ability_1": ab("directional_damage","DMG","direction",3,CD_T(2),1,[dmg(1.5)],"Castigo: MAIN ×1.5."),
    "ability_2": ab("reveal_area","UTIL","self",3,CD_T(6),None,[reveal("radius",6)],"Indagine: rivela l'area circostante (raggio 6)."),
    "ability_3": ab("directional_damage","CTRL","direction",4,CD_T(4),1,[dmg(1.3),status("marked",3,{"dmg_taken_mult":1.3})],"Marchio del peccato: MAIN ×1.3 + vulnerabilità."),
    "ultimate":  ab("directional_damage","DMG","direction",6,CD_PC,1,[dmg(2.6),status("marked",4,{"dmg_taken_mult":1.4})],"Giudizio: MAIN ×2.6 + marchio pesante."),
    "buff_a": b_attr("inquisitore","wil",1,"Ferrea volontà: +1 WIL."), "buff_b": b_hp("inquisitore",12),
  },
  "mannaro": {
    "ability_1": ab("directional_damage","DMG","direction",3,CD_T(2),1,[dmg(1.6),dot("bleed",3,"max(1, attack / 4)")],"Artigliata: MAIN ×1.6 + sanguinamento."),
    "ability_2": ab("self_buff","DMG","self",3,CD_T(5),None,[buff_atk(1.4,3)],"Ringhio: +40% ATK per 3t."),
    "ability_3": ab("lifesteal_hit","DMG","direction",4,CD_T(3),1,[dmg(1.5,lifesteal=0.3)],"Morso: MAIN ×1.5, assorbe il 30% come PV."),
    "ultimate":  ab("transform_form","TRA","self",6,CD_PC,None,[transform("form_werewolf")],"Licantropia: assumi la Forma Mannara (+FOR/DES/VIT) per 8t."),
    "buff_a": b_lowhp(9,1.5,40), "buff_b": b_hp("mannaro",15),
  },
  "oracolo": {
    "ability_1": ab("single_target_spell","DMG","enemy",4,CD_T(2),5,[dmg(1.5)],"Sguardo penetrante: MAIN ×1.5."),
    "ability_2": ab("self_buff","SUS","self",4,CD_T(5),None,[defend(0.5,3)],"Preveggenza: -50% danni per 3t (schivi il futuro)."),
    "ability_3": ab("single_target_spell","CTRL","enemy",4,CD_T(4),5,[dmg(1.3),status("slow",2)],"Destino lento: MAIN ×1.3 e rallenta."),
    "ultimate":  ab("aoe_damage","DMG","tile",8,CD_PC,5,[dmg(2.4,aoe=1),buff_atk(1.3,4)],"Profezia: MAIN ×2.4 in area e +30% potere 4t."),
    "buff_a": b_attr("oracolo","wil",1,"Terzo occhio: +1 WIL."), "buff_b": b_mp("oracolo",12),
  },
  "piromante": {
    "ability_1": ab("single_target_spell","DMG","enemy",4,CD_T(2),5,[dmg(1.5),dot("burn",3,"max(1, intelligence / 3)")],"Dardo infuocato: MAIN ×1.5 + incendio."),
    "ability_2": ab("self_buff","DMG","self",4,CD_T(5),None,[buff_atk(1.4,3)],"Calore interiore: +40% potere per 3t."),
    "ability_3": ab("aoe_damage","DMG","tile",6,CD_T(4),4,[dmg(1.4,aoe=1),dot("burn",3,"max(1, intelligence / 2)")],"Palla di fuoco: MAIN ×1.4 in area + incendio."),
    "ultimate":  ab("aoe_damage","DMG","tile",8,CD_PC,5,[dmg(2.6,aoe=2),dot("burn",4,"max(1, intelligence)")],"Inferno: MAIN ×2.6 in area ampia + incendio pesante."),
    "buff_a": b_attr("piromante","int",1,"Padronanza del fuoco: +1 INT."), "buff_b": b_mp("piromante",12),
  },
  "predatore": {
    "ability_1": ab("ranged_projectile","DMG","enemy",3,CD_T(2),6,[dmg(1.6)],"Agguato: MAIN ×1.6 a distanza."),
    "ability_2": ab("enemy_debuff","CTRL","enemy",3,CD_T(4),6,[status("marked",4,{"dmg_taken_mult":1.3})],"Preda segnata: +30% danni subiti dal bersaglio 4t."),
    "ability_3": ab("ranged_projectile","DMG","enemy",4,CD_T(4),6,[dmg(1.4),dot("bleed",3,"max(1, attack / 4)")],"Colpo lacerante: MAIN ×1.4 + sanguinamento."),
    "ultimate":  ab("ranged_projectile","DMG","enemy",6,CD_PC,6,[dmg(2.6),dot("bleed",4,"max(1, attack / 3)")],"Caccia mortale: MAIN ×2.6 + emorragia."),
    "buff_a": b_attr("predatore","dex"), "buff_b": b_atk("predatore",2),
  },
  "sentinella": {
    "ability_1": ab("directional_damage","DMG","direction",3,CD_T(2),1,[dmg(1.4)],"Colpo vigile: MAIN ×1.4."),
    "ability_2": ab("self_buff","SUS","self",3,CD_T(5),None,[defend(0.35,4)],"Fortezza: -65% danni per 4t."),
    "ability_3": ab("directional_damage","CTRL","direction",4,CD_T(4),1,[dmg(1.3),status("stun",1)],"Respinta: MAIN ×1.3 e stordisce."),
    "ultimate":  ab("heal_self","SUS","self",6,CD_PC,None,[defend(0.3,5),heal("attack + 20")],"Inespugnabile: -70% danni per 5t e recupero."),
    "buff_a": b_hp("sentinella",18), "buff_b": b_def("sentinella",3),
  },
  "spellblade": {
    "ability_1": ab("directional_damage","DMG","direction",3,CD_T(2),1,[dmg(1.6)],"Lama arcana: MAIN ×1.6."),
    "ability_2": ab("self_buff","DMG","self",3,CD_T(5),None,[buff_atk(1.4,3)],"Tempra incantata: +40% ATK per 3t."),
    "ability_3": ab("directional_damage","DMG","direction",4,CD_T(4),1,[dmg(1.4),dot("burn",3,"max(1, attack / 3)")],"Taglio fiammeggiante: MAIN ×1.4 + incendio."),
    "ultimate":  ab("directional_damage","DMG","direction",6,CD_PC,1,[dmg(2.6),dot("burn",4,"max(1, attack / 2)")],"Lama del cataclisma: MAIN ×2.6 + incendio pesante."),
    "buff_a": b_attr("spellblade","int",1,"Filo arcano: +1 INT."), "buff_b": b_atk("spellblade",2),
  },
  "strega": {
    "ability_1": ab("single_target_spell","CTRL","enemy",4,CD_T(2),5,[dmg(1.4),status("curse",3,{"atk_mult":0.7})],"Malocchio: MAIN ×1.4 e indebolisce l'ATK."),
    "ability_2": ab("enemy_debuff","CTRL","enemy",3,CD_T(4),5,[status("marked",4,{"dmg_taken_mult":1.3})],"Maledizione di fragilità: +30% danni subiti 4t."),
    "ability_3": ab("single_target_spell","DMG","enemy",4,CD_T(4),5,[dmg(1.3),dot("poison",3,"max(1, intelligence / 3)")],"Pozione velenosa: MAIN ×1.3 + veleno."),
    "ultimate":  ab("aoe_damage","CTRL","tile",8,CD_PC,5,[dmg(2.4,aoe=2),status("curse",3,{"atk_mult":0.6},aoe=2)],"Sabba: MAIN ×2.4 in area e maledice tutti."),
    "buff_a": b_attr("strega","int",1,"Sapienza occulta: +1 INT."), "buff_b": b_mp("strega",12),
  },
  "vampiro": {
    "ability_1": ab("lifesteal_hit","DMG","direction",3,CD_T(2),1,[dmg(1.5,lifesteal=0.5)],"Morso: MAIN ×1.5, assorbe il 50% come PV."),
    "ability_2": ab("self_buff","DMG","self",3,CD_T(5),None,[buff_atk(1.4,3)],"Sete di sangue: +40% ATK per 3t."),
    "ability_3": ab("lifesteal_hit","DMG","direction",4,CD_T(4),1,[dmg(1.4,lifesteal=0.5),dot("bleed",3,"max(1, attack / 4)")],"Squarcio: MAIN ×1.4 assorbe PV + sanguinamento."),
    "ultimate":  ab("lifesteal_hit","DMG","enemy",6,CD_PC,2,[dmg(2.6,lifesteal=0.6)],"Dissanguamento: MAIN ×2.6, assorbe il 60% come PV."),
    "buff_a": bf("vampiro_passive","unique",10,"Nutrimento: ogni uccisione recupera PV.",
        archetype="lifesteal_hit", category="SUS", trigger=ON_KILL, effects=[heal("attack + 6")]),
    "buff_b": b_hp("vampiro",12),
  },
  "viandante": {
    "ability_1": ab("ranged_projectile","DMG","enemy",3,CD_T(2),6,[dmg(1.5)],"Colpo di precisione: MAIN ×1.5."),
    "ability_2": ab("reveal_area","UTIL","self",3,CD_T(8),None,[reveal("floor")],"Conoscenza del territorio: rivela l'intera mappa."),
    "ability_3": ab("ranged_projectile","CTRL","enemy",4,CD_T(4),6,[dmg(1.3),status("slow",2)],"Tiro ostacolante: MAIN ×1.3 e rallenta."),
    "ultimate":  ab("ranged_projectile","DMG","enemy",6,CD_PC,7,[dmg(2.4)],"Colpo del viandante: MAIN ×2.4 a lunga gittata."),
    "buff_a": b_attr("viandante","dex"), "buff_b": b_atk("viandante",2),
  },
}


def role_of(data):
    kind = data.get("kind"); ul = int(data.get("unlock_level", 0))
    if kind == "buff": return "buff_a" if ul == 3 else ("buff_b" if ul == 6 else None)
    slot = data.get("slot_type"); is_up = bool(data.get("upgrade_of"))
    if slot == "ultimate": return "ultimate_plus" if (ul == 10 or is_up) else "ultimate"
    return {1:"ability_1",2:"ability_2",4:"ability_3",7:"ability_1_plus",8:"ability_2_plus",9:"ability_3_plus"}.get(ul)


def resolve(effects, main, dtype):
    out = []
    for e in effects:
        e2 = json.loads(json.dumps(e))
        if e2.get("damage_type") == "DTYPE": e2["damage_type"] = dtype
        if isinstance(e2.get("formula"), str): e2["formula"] = e2["formula"].replace("MAIN", main)
        out.append(e2)
    return out


def upgrade_spec(base, dmg_bonus=0.3):
    up = json.loads(json.dumps(base))
    for e in up["effects"]:
        if e.get("type") == "damage" and isinstance(e.get("formula"), str):
            m = re.search(r"MAIN \* ([0-9.]+)", e["formula"])
            if m: e["formula"] = f"MAIN * {round(float(m.group(1)) + dmg_bonus, 2)}"
            if "aoe" in e: e["aoe"]["radius"] = int(e["aoe"]["radius"]) + 1
        elif e.get("type") == "status_apply":
            e["duration"] = int(e.get("duration", 1)) + 1
        elif e.get("type") == "buff_self":
            e["mult"] = round(float(e.get("mult", 1.0)) + 0.1, 2); e["duration"] = int(e.get("duration", 3)) + 1
        elif e.get("type") == "dash":
            e["max_distance"] = int(e.get("max_distance", 1)) + 1
    if isinstance(up.get("range"), int): up["range"] = up["range"] + 1
    return up


def apply_to_file(path, spec, main, dtype, res_key):
    data = json.load(open(path, encoding="utf-8"))
    if spec.get("_kind") == "buff":
        for k in ("archetype","category","stack_group","stacking_policy","priority","desc"):
            data[k] = spec[k]
        if "trigger" in spec: data["trigger"] = spec["trigger"]
        elif "trigger" in data: del data["trigger"]
        data["effects"] = resolve(spec["effects"], main, dtype)
    else:
        data["archetype"] = spec["archetype"]; data["category"] = spec["category"]; data["target"] = spec["target"]
        cost = {}
        if spec["cost"] > 0: cost[res_key] = spec["cost"]
        if spec.get("hpc", 0) > 0: cost["hp"] = spec["hpc"]
        data["cost"] = cost
        data["cooldown"] = spec["cooldown"]
        if spec.get("range") is not None: data["range"] = {"formula": str(spec["range"])}
        elif "range" in data: del data["range"]
        data["effects"] = resolve(spec["effects"], main, dtype)
        data["desc"] = spec["desc"]
    data["implementation"] = {"status": "implemented"}
    with open(path, "w", encoding="utf-8") as f:
        json.dump(data, f, indent=2, ensure_ascii=False); f.write("\n")


def main():
    total = 0
    for cid, design in DESIGN.items():
        ctype = "melee"
        for tdir in CLASSES_DIR.glob("tier*"):
            cf = tdir / f"{cid}.json"
            if cf.exists():
                ctype = json.load(open(cf, encoding="utf-8-sig")).get("combat_type", "melee"); break
        is_caster = ctype in CASTER_TYPES
        main = "intelligence" if is_caster else "attack"
        dtype = "magic" if is_caster else "physical"
        res_key = "mp" if is_caster else "stamina"
        full = dict(design)
        full["ability_1_plus"] = upgrade_spec(design["ability_1"])
        full["ability_2_plus"] = upgrade_spec(design["ability_2"])
        full["ability_3_plus"] = upgrade_spec(design["ability_3"])
        full["ultimate_plus"]  = upgrade_spec(design["ultimate"], dmg_bonus=0.5)
        for sub in ("abilities", "buffs"):
            d = (ABIL if sub == "abilities" else BUFF) / cid
            if not d.exists(): continue
            for jp in sorted(d.glob("*.json")):
                data = json.load(open(jp, encoding="utf-8"))
                role = role_of(data)
                if role is None or role not in full:
                    print(f"  SKIP {cid}/{jp.name} (role={role})"); continue
                apply_to_file(jp, full[role], main, dtype, res_key)
                total += 1
    print(f"Done. {total} file aggiornati.")


if __name__ == "__main__":
    raise SystemExit(main())
