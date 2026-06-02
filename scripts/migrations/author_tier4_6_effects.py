#!/usr/bin/env python3
# M8 — Autoraggio effetti reali per le 16 classi T4 (10) + T5 (5) + T6 (1).
# Aggiunge: ignore_defense (vuoto), doppio colpo (dio_guerra), divinità come
# "dio del controllo" (il danno della divinità è capato a 1 in DamagePipeline
# by design, quindi kit basato su stun/heal/buff). Role-mapping come T1-T3.

import json, re
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
CLASSES_DIR = REPO / "data" / "classes"
ABIL = REPO / "data" / "abilities"
BUFF = REPO / "data" / "buffs"
CASTER_TYPES = {"magic", "caster", "psy"}


def dmg(mult, aoe=None, lifesteal=None, ignore_def=False):
    e = {"type": "damage", "formula": f"MAIN * {mult}", "damage_type": "DTYPE"}
    if aoe is not None: e["aoe"] = {"radius": aoe}
    if lifesteal is not None: e["lifesteal"] = lifesteal
    if ignore_def: e["ignore_defense"] = True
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

def b_attr(cid, attr, n=2, desc=None): return bf(cid+"_passive","unique",10, desc or f"+{n} {attr.upper()}.", cond({attr+"_add":n}), category="UTIL")
def b_hp(cid, n=15):  return bf(cid+"_buff_b","unique",10, f"+{n} HP max.", cond({"max_hp_add":n}))
def b_mp(cid, n=15):  return bf(cid+"_buff_b","unique",10, f"+{n} MP max.", cond({"max_mp_add":n}))
def b_atk(cid, n=3):  return bf(cid+"_buff_b","unique",10, f"+{n} ATK.", cond({"attack_add":n}))
def b_def(cid, n=4):  return bf(cid+"_buff_b","unique",10, f"+{n} DIF.", cond({"defense_add":n}))
def b_lowhp(pri, mult, thr): return bf("low_hp_damage_bonus","highest_only",pri, f"Sotto il {thr}% dei PV: ATK ×{mult}.", cond({"attack_multiplier":mult}, f"hp_percent < {thr}"), archetype="execute_low_hp", category="DMG")


DESIGN = {
  # ── T4 ──────────────────────────────────────────────────────────
  "arcicacciatore": {
    "ability_1": ab("ranged_projectile","DMG","enemy",4,CD_T(2),7,[dmg(1.8)],"Tiro infallibile: MAIN ×1.8 a lunga gittata."),
    "ability_2": ab("enemy_debuff","CTRL","enemy",3,CD_T(4),7,[status("marked",4,{"dmg_taken_mult":1.4})],"Preda marchiata: +40% danni subiti 4t."),
    "ability_3": ab("ranged_projectile","DMG","enemy",4,CD_T(4),7,[dmg(1.6),dot("bleed",3,"max(1, attack / 4)")],"Freccia perforante: MAIN ×1.6 + sanguinamento."),
    "ultimate":  ab("ranged_projectile","DMG","enemy",6,CD_PC,7,[dmg(3.0),dot("bleed",4,"max(1, attack / 3)")],"Colpo definitivo: MAIN ×3 + emorragia."),
    "buff_a": b_attr("arcicacciatore","dex",2,"Occhio infallibile: +2 DEX."), "buff_b": b_atk("arcicacciatore",3),
  },
  "arcimago": {
    "ability_1": ab("single_target_spell","DMG","enemy",4,CD_T(2),6,[dmg(1.8)],"Dardo magistrale: MAIN ×1.8."),
    "ability_2": ab("self_buff","DMG","self",4,CD_T(5),None,[buff_atk(1.5,4)],"Padronanza: +50% potere per 4t."),
    "ability_3": ab("aoe_damage","DMG","tile",6,CD_T(4),5,[dmg(1.8,aoe=1)],"Esplosione magistrale: MAIN ×1.8 in area."),
    "ultimate":  ab("aoe_damage","DMG","tile",8,CD_PC,6,[dmg(3.5,aoe=2),dot("burn",3,"max(1, intelligence / 2)")],"Apocalisse arcana: MAIN ×3.5 in area ampia + incendio."),
    "buff_a": b_attr("arcimago","int",2,"Onniscienza: +2 INT."), "buff_b": b_mp("arcimago",15),
  },
  "cacciatore_anime": {
    "ability_1": ab("ranged_projectile","DMG","enemy",4,CD_T(2),6,[dmg(1.7,lifesteal=0.3)],"Colpo d'anima: MAIN ×1.7, assorbe il 30% come PV."),
    "ability_2": ab("enemy_debuff","CTRL","enemy",3,CD_T(4),6,[status("marked",4,{"dmg_taken_mult":1.4})],"Anima segnata: +40% danni subiti 4t."),
    "ability_3": ab("ranged_projectile","DMG","enemy",4,CD_T(4),6,[dmg(1.6),dot("bleed",3,"max(1, attack / 4)")],"Lacerazione spirituale: MAIN ×1.6 + sanguinamento."),
    "ultimate":  ab("lifesteal_hit","DMG","enemy",6,CD_PC,6,[dmg(2.8,lifesteal=0.5)],"Divorazione: MAIN ×2.8, assorbe il 50% come PV."),
    "buff_a": bf("cacciatore_anime_passive","unique",10,"Raccolta d'anime: ogni uccisione ridà 4 MP e cura 6 PV.",
        archetype="lifesteal_hit", category="RES", trigger=ON_KILL, effects=[restore_mp("4"), heal("6")]),
    "buff_b": b_atk("cacciatore_anime",3),
  },
  "campione": {
    "ability_1": ab("directional_damage","DMG","direction",3,CD_T(2),1,[dmg(1.7)],"Colpo del campione: MAIN ×1.7."),
    "ability_2": ab("self_buff","DMG","self",3,CD_T(5),None,[buff_atk(1.5,4)],"Favore divino: +50% ATK per 4t."),
    "ability_3": ab("directional_damage","CTRL","direction",4,CD_T(4),1,[dmg(1.6),status("stun",1)],"Colpo soggiogante: MAIN ×1.6 e stordisce."),
    "ultimate":  ab("directional_damage","DMG","direction",6,CD_PC,1,[dmg(3.0),heal("attack + 20")],"Possanza divina: MAIN ×3 e recupera PV."),
    "buff_a": b_lowhp(12,1.6,50), "buff_b": b_hp("campione",15),
  },
  "colosso": {
    "ability_1": ab("directional_damage","DMG","direction",3,CD_T(2),1,[dmg(1.6)],"Pugno del colosso: MAIN ×1.6."),
    "ability_2": ab("self_buff","SUS","self",3,CD_T(5),None,[defend(0.35,5)],"Pelle di titano: -65% danni per 5t."),
    "ability_3": ab("directional_damage","CTRL","direction",4,CD_T(4),1,[dmg(1.5),status("stun",1)],"Pestone: MAIN ×1.5 e stordisce."),
    "ultimate":  ab("aoe_damage","CTRL","direction",6,CD_PC,1,[dmg(2.6,aoe=1),status("stun",2,aoe=1)],"Terremoto vivente: MAIN ×2.6 in area e stordisce 2t."),
    "buff_a": b_hp("colosso",25), "buff_b": b_def("colosso",4),
  },
  "dio_guerra": {
    "ability_1": ab("directional_damage","DMG","direction",3,CD_T(2),1,[dmg(0.9),dmg(0.9)],"Doppio fendente: due colpi da MAIN ×0.9."),
    "ability_2": ab("self_buff","DMG","self",3,CD_T(5),None,[buff_atk(1.6,4)],"Furia bellica: +60% ATK per 4t."),
    "ability_3": ab("directional_damage","DMG","direction",4,CD_T(4),1,[dmg(1.8)],"Colpo di guerra: MAIN ×1.8."),
    "ultimate":  ab("directional_damage","DMG","direction",6,CD_PC,1,[dmg(1.6),dmg(1.6)],"Tempesta di lame: due colpi da MAIN ×1.6."),
    "buff_a": b_attr("dio_guerra","str",2,"Forza marziale: +2 FOR."), "buff_b": b_atk("dio_guerra",3),
  },
  "dominatore": {
    "ability_1": ab("single_target_spell","DMG","enemy",4,CD_T(2),5,[dmg(1.6)],"Pugno mentale: MAIN ×1.6."),
    "ability_2": ab("single_target_spell","CTRL","enemy",4,CD_T(4),5,[dmg(1.0),status("stun",2)],"Dominio: blocca la mente del nemico per 2t."),
    "ability_3": ab("single_target_spell","CTRL","enemy",4,CD_T(4),5,[dmg(1.4),status("atk_down",3,{"atk_mult":0.6})],"Sottomissione: MAIN ×1.4 e fiacca l'ATK nemico."),
    "ultimate":  ab("aoe_damage","CTRL","tile",8,CD_PC,5,[dmg(2.6,aoe=2),status("stun",2,aoe=2)],"Volontà schiacciante: MAIN ×2.6 in area e stordisce tutti 2t."),
    "buff_a": b_attr("dominatore","int",2,"Mente dominante: +2 INT."), "buff_b": b_mp("dominatore",15),
  },
  "lich": {
    "ability_1": ab("single_target_spell","DMG","enemy",4,CD_T(2),5,[dmg(1.7)],"Tocco gelido: MAIN ×1.7."),
    "ability_2": ab("summon_minion","MOB","self",6,CD_T(5),None,[summon("summon_skeleton")],"Servo non-morto: rianima uno scheletro."),
    "ability_3": ab("single_target_spell","CTRL","enemy",4,CD_T(4),5,[dmg(1.5),status("curse",3,{"atk_mult":0.6})],"Maledizione del lich: MAIN ×1.5 e indebolisce gravemente."),
    "ultimate":  ab("summon_minion","MOB","tile",8,CD_PC,5,[dmg(2.6,aoe=2),summon("summon_skeleton")],"Apocalisse non-morta: MAIN ×2.6 in area ed evoca uno scheletro."),
    "buff_a": bf("lich_passive","unique",10,"Esercito eterno: ogni uccisione rianima uno scheletro.",
        archetype="summon_minion", category="MOB", trigger=ON_KILL, effects=[summon("summon_skeleton")]),
    "buff_b": b_attr("lich","int",2,"Non-morte: +2 INT."),
  },
  "maestro_tempo": {
    "ability_1": ab("single_target_spell","CTRL","enemy",4,CD_T(2),5,[dmg(1.6),status("slow",2)],"Rallentamento: MAIN ×1.6 e rallenta."),
    "ability_2": ab("heal_self","SUS","self",4,CD_T(4),None,[heal("intelligence * 3 + 10")],"Riavvolgi ferite: recupera INT×3+10 PV."),
    "ability_3": ab("single_target_spell","CTRL","enemy",4,CD_T(4),5,[dmg(1.4),status("stun",1)],"Pausa temporale: MAIN ×1.4 e ferma il nemico 1t."),
    "ultimate":  ab("aoe_damage","CTRL","tile",8,CD_PC,5,[dmg(2.6,aoe=2),status("slow",3,aoe=2)],"Stasi assoluta: MAIN ×2.6 in area e rallenta tutti 3t."),
    "buff_a": b_attr("maestro_tempo","int",2,"Coscienza temporale: +2 INT."), "buff_b": b_mp("maestro_tempo",15),
  },
  "spettro": {
    "ability_1": ab("lifesteal_hit","DMG","direction",3,CD_T(2),1,[dmg(1.7,lifesteal=0.4)],"Tocco spettrale: MAIN ×1.7, drena il 40% come PV."),
    "ability_2": ab("self_buff","DMG","self",3,CD_T(5),None,[buff_atk(1.5,4)],"Forma eterea: +50% ATK per 4t."),
    "ability_3": ab("directional_damage","CTRL","direction",4,CD_T(4),1,[dmg(1.5),status("atk_down",3,{"atk_mult":0.6})],"Drenaggio: MAIN ×1.5 e fiacca l'ATK nemico."),
    "ultimate":  ab("lifesteal_hit","DMG","enemy",6,CD_PC,3,[dmg(2.8,lifesteal=0.5)],"Possessione: MAIN ×2.8, drena il 50% come PV."),
    "buff_a": b_attr("spettro","dex",2,"Inafferrabile: +2 DEX."), "buff_b": b_hp("spettro",12),
  },
  # ── T5 ──────────────────────────────────────────────────────────
  "eletto": {
    "ability_1": ab("directional_damage","DMG","direction",3,CD_T(2),1,[dmg(1.9)],"Colpo del prescelto: MAIN ×1.9."),
    "ability_2": ab("heal_self","SUS","self",3,CD_T(4),None,[defend(0.4,3),heal("attack + 15")],"Corazza del destino: -60% danni 3t e recupero."),
    "ability_3": ab("directional_damage","CTRL","direction",4,CD_T(4),1,[dmg(1.7),status("stun",1)],"Colpo eroico: MAIN ×1.7 e stordisce."),
    "ultimate":  ab("aoe_damage","DMG","direction",6,CD_PC,1,[dmg(3.5,aoe=1)],"Furia del destino: MAIN ×3.5 in area."),
    "buff_a": b_lowhp(14,1.8,50), "buff_b": b_hp("eletto",20),
  },
  "morte_incarnata": {
    "ability_1": ab("directional_damage","DMG","direction",3,CD_T(2),1,[dmg(1.9),dot("bleed",3,"max(1, attack / 3)")],"Falciata: MAIN ×1.9 + emorragia."),
    "ability_2": ab("self_buff","DMG","self",3,CD_T(5),None,[buff_atk(1.6,4)],"Aura mortale: +60% ATK per 4t."),
    "ability_3": ab("aoe_damage","DMG","direction",4,CD_T(4),1,[dmg(1.7,aoe=1)],"Mietitura: MAIN ×1.7 ai nemici vicini."),
    "ultimate":  ab("execute_low_hp","DMG","enemy",6,CD_PC,1,[dmg(4.0)],"Colpo di grazia: MAIN ×4."),
    "buff_a": bf("morte_incarnata_passive","unique",10,"Mietitore: ogni uccisione cura ATK+10 PV.",
        archetype="lifesteal_hit", category="SUS", trigger=ON_KILL, effects=[heal("attack + 10")]),
    "buff_b": b_atk("morte_incarnata",3),
  },
  "paradosso": {
    "ability_1": ab("single_target_spell","DMG","enemy",4,CD_T(2),5,[dmg(1.8)],"Scarica caotica: MAIN ×1.8."),
    "ability_2": ab("single_target_spell","CTRL","enemy",4,CD_T(4),5,[dmg(1.3),status("stun",2)],"Glitch temporale: MAIN ×1.3 e stordisce 2t."),
    "ability_3": ab("aoe_damage","DMG","tile",6,CD_T(4),5,[dmg(1.6,aoe=1),dot("burn",3,"max(1, intelligence / 2)")],"Anomalia: MAIN ×1.6 in area + incendio."),
    "ultimate":  ab("aoe_damage","CTRL","tile",8,CD_PC,5,[dmg(3.2,aoe=2),status("stun",2,aoe=2)],"Collasso del paradosso: MAIN ×3.2 in area e stordisce tutti."),
    "buff_a": b_attr("paradosso","int",2,"Mente paradossale: +2 INT."), "buff_b": b_mp("paradosso",15),
  },
  "specchio_abisso": {
    "ability_1": ab("single_target_spell","DMG","enemy",4,CD_T(2),5,[dmg(1.8)],"Riflesso doloroso: MAIN ×1.8."),
    "ability_2": ab("enemy_debuff","CTRL","enemy",3,CD_T(4),5,[status("marked",4,{"dmg_taken_mult":1.5})],"Specchio del dolore: +50% danni subiti 4t."),
    "ability_3": ab("aoe_damage","DMG","tile",6,CD_T(4),5,[dmg(1.5,aoe=1),status("marked",3,{"dmg_taken_mult":1.3},aoe=1)],"Eco di sofferenza: MAIN ×1.5 in area + vulnerabilità."),
    "ultimate":  ab("aoe_damage","DMG","tile",8,CD_PC,5,[dmg(3.0,aoe=2),status("marked",4,{"dmg_taken_mult":1.4},aoe=2)],"Abisso condiviso: MAIN ×3 in area + vulnerabilità diffusa."),
    "buff_a": b_attr("specchio_abisso","int",2,"Empatia abissale: +2 INT."), "buff_b": b_mp("specchio_abisso",15),
  },
  "vuoto": {
    "ability_1": ab("single_target_spell","DMG","enemy",4,CD_T(2),5,[dmg(1.8,ignore_def=True)],"Tocco del vuoto: MAIN ×1.8 ignora la difesa."),
    "ability_2": ab("self_buff","DMG","self",4,CD_T(5),None,[buff_atk(1.6,4)],"Nullificazione: +60% potere per 4t."),
    "ability_3": ab("single_target_spell","CTRL","enemy",4,CD_T(4),5,[dmg(1.6,ignore_def=True),status("stun",1)],"Vuoto assoluto: MAIN ×1.6 ignora difesa e stordisce."),
    "ultimate":  ab("aoe_damage","DMG","tile",8,CD_PC,5,[dmg(3.5,aoe=2,ignore_def=True)],"Oblio: MAIN ×3.5 in area, ignora ogni difesa."),
    "buff_a": b_attr("vuoto","int",2,"Coscienza vuota: +2 INT."), "buff_b": b_mp("vuoto",15),
  },
  # ── T6 ──────────────────────────────────────────────────────────
  # NB: il danno della divinità è capato a 1 in DamagePipeline (design
  # "dio annoiato"): kit basato su controllo/cura/buff, non sul danno.
  "divinita": {
    "ability_1": ab("enemy_debuff","CTRL","enemy",3,CD_T(2),6,[status("stun",2)],"Parola Divina: lo sguardo del dio paralizza il nemico 2t."),
    "ability_2": ab("heal_self","SUS","self",4,CD_T(4),None,[heal("max_hp")],"Grazia: recupero totale dei PV."),
    "ability_3": ab("aoe_damage","CTRL","tile",5,CD_T(4),6,[status("stun",2,aoe=2)],"Giudizio: tutti i nemici entro 2 tile sono paralizzati 2t."),
    "ultimate":  ab("self_buff","CTRL","self",6,CD_PC,None,[status("stun",3,{},aoe=4),buff_atk(2.0,5)],"Decreto: il mondo si ferma — stun a tutti entro 4 tile e potere ×2."),
    "buff_a": bf("divinita_passive","unique",10,"Corpo divino: +30 HP max.", cond({"max_hp_add":30})),
    "buff_b": bf("divinita_buff_b","unique",10,"Onnipotenza: +5 DIF.", cond({"defense_add":5})),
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


def upgrade_spec(base, dmg_bonus=0.4):
    up = json.loads(json.dumps(base))
    for e in up["effects"]:
        if e.get("type") == "damage" and isinstance(e.get("formula"), str):
            m = re.search(r"MAIN \* ([0-9.]+)", e["formula"])
            if m: e["formula"] = f"MAIN * {round(float(m.group(1)) + dmg_bonus, 2)}"
            if "aoe" in e: e["aoe"]["radius"] = int(e["aoe"]["radius"]) + 1
        elif e.get("type") == "status_apply":
            e["duration"] = int(e.get("duration", 1)) + 1
        elif e.get("type") == "buff_self":
            e["mult"] = round(float(e.get("mult", 1.0)) + 0.15, 2); e["duration"] = int(e.get("duration", 3)) + 1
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
        full["ultimate_plus"]  = upgrade_spec(design["ultimate"], dmg_bonus=0.6)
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
