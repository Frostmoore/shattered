#!/usr/bin/env python3
# M6 — Autoraggio effetti reali per le 12 classi T2.
# Stesso approccio di author_tier1_effects.py (role-mapping), con supporto
# per: cost HP (stregone), summon (negromante/sciamano), passive_trigger
# (raise-dead, regen, momentum), AoE status (aura templare).
#
# Placeholder: MAIN→attack|intelligence, DTYPE→physical|magic, RES→stamina|mp.

import json, re
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
CLASSES_DIR = REPO / "data" / "classes"
ABIL = REPO / "data" / "abilities"
BUFF = REPO / "data" / "buffs"
CASTER_TYPES = {"magic", "caster", "psy"}


# ── costruttori effetto ───────────────────────────────────────────
def dmg(mult, aoe=None):
    e = {"type": "damage", "formula": f"MAIN * {mult}", "damage_type": "DTYPE"}
    if aoe is not None:
        e["aoe"] = {"radius": aoe}
    return e

def status(sid, dur, data=None, aoe=None):
    e = {"type": "status_apply", "id": sid, "duration": dur, "stacking": "refresh",
         "data": data if data is not None else {}}
    if aoe is not None:
        e["aoe"] = {"radius": aoe}
    return e

def dot(sid, dur, per_turn_formula):
    return {"type": "status_apply", "id": sid, "duration": dur, "stacking": "refresh",
            "data": {"dmg_per_turn_formula": per_turn_formula}}

def buff_atk(mult, dur):
    return {"type": "buff_self", "stat": "atk", "mult": mult, "duration": dur}

def defend(mult_taken, dur):
    return {"type": "status_apply", "id": "defend", "duration": dur, "stacking": "refresh",
            "data": {"dmg_taken_mult": mult_taken}}

def heal(formula):
    return {"type": "heal", "formula": formula}

def restore_mp(formula):
    return {"type": "restore_mp", "formula": formula}

def restore_st(formula):
    return {"type": "restore_stamina", "formula": formula}

def summon(sid):
    return {"type": "summon", "summon_id": sid}

def dash(dist):
    return {"type": "dash", "max_distance": dist, "direction": "input"}

def cond(modifier, condition=None):
    e = {"type": "conditional_modifier", "modifier": modifier}
    if condition is not None:
        e["condition"] = condition
    return e

def ab(arch, cat, target, cost, cd, rng, effects, desc, hpc=0):
    return {"_kind": "ability", "archetype": arch, "category": cat, "target": target,
            "cost": cost, "hpc": hpc, "cooldown": cd, "range": rng,
            "effects": effects, "desc": desc}

def bf(stack_group, policy, priority, desc, modifier_effect=None,
       archetype="self_buff", category="SUS", trigger=None, effects=None):
    d = {"_kind": "buff", "stack_group": stack_group, "stacking_policy": policy,
         "priority": priority, "archetype": archetype, "category": category, "desc": desc}
    if trigger is not None:
        d["trigger"] = trigger
    d["effects"] = effects if effects is not None else [modifier_effect]
    return d

CD_T = lambda v: {"type": "turns", "value": v, "tick_policy": "danger_only"}
CD_PC = {"type": "per_combat", "value": 1}
ON_KILL = {"event": "on_kill", "filters": {"killer": "player"}}
ON_LOWHP = {"event": "on_low_hp"}


# ── DESIGN T2 ─────────────────────────────────────────────────────
DESIGN = {
  "assassino": {
    "ability_1": ab("directional_damage","DMG","direction",4,CD_T(2),1,
        [dmg(1.7), dot("bleed",3,"max(1, attack / 4)")], "Pugnalata mortale: MAIN ×1.7 + sanguinamento 3t."),
    "ability_2": ab("self_buff","DMG","self",4,CD_T(6),None,
        [buff_atk(1.7,2)], "Ombra: +70% ATK per 2 turni (colpo a sorpresa)."),
    "ability_3": ab("directional_damage","CTRL","direction",4,CD_T(4),1,
        [dmg(1.3), status("stun",1)], "Lama alla gola: MAIN ×1.3 e stordisce 1t."),
    "ultimate": ab("execute_low_hp","DMG","enemy",6,CD_PC,4,
        [dmg(3.0), dot("bleed",4,"max(1, attack / 3)")], "Esecuzione: MAIN ×3 + emorragia 4t."),
    "buff_a": bf("assassino_passive","unique",10,"Letalità: +1 DEX.", cond({"dex_add":1}), category="UTIL"),
    "buff_b": bf("assassino_buff_b","unique",10,"Lama affilata: +2 ATK.", cond({"attack_add":2})),
  },
  "biomante": {
    "ability_1": ab("single_target_spell","DMG","enemy",4,CD_T(2),5,
        [dmg(1.4)], "Lancia biotica: MAIN ×1.4."),
    "ability_2": ab("heal_self","SUS","self",4,CD_T(4),None,
        [heal("12 + intelligence * 2")], "Rigenerazione: recupera 12 + INT×2 PV."),
    "ability_3": ab("self_buff","SUS","self",4,CD_T(5),None,
        [defend(0.5,3)], "Membrana corazzata: -50% danni subiti per 3t."),
    "ultimate": ab("heal_self","SUS","self",8,CD_PC,None,
        [heal("intelligence * 4 + 25"), buff_atk(1.3,4)], "Apoteosi biotica: cura enorme e +30% ATK per 4t."),
    "buff_a": bf("biomante_passive","unique",10,"Rigenerazione critica: a HP bassi recupera PV.",
        archetype="lifesteal_hit", category="SUS", trigger=ON_LOWHP,
        effects=[heal("intelligence + 8")]),
    "buff_b": bf("biomante_buff_b","unique",10,"Carne resistente: +15 HP max.", cond({"max_hp_add":15})),
  },
  "cacciatore_di_taglie": {
    "ability_1": ab("ranged_projectile","DMG","enemy",4,CD_T(2),6,
        [dmg(1.5)], "Colpo studiato: MAIN ×1.5 a distanza."),
    "ability_2": ab("enemy_debuff","CTRL","enemy",3,CD_T(4),6,
        [status("marked",4,{"dmg_taken_mult":1.3})], "Marchio: il bersaglio subisce +30% danni per 4t."),
    "ability_3": ab("ranged_projectile","CTRL","enemy",4,CD_T(4),6,
        [dmg(1.3), status("slow",2)], "Tiro alle gambe: MAIN ×1.3 e rallenta 2t."),
    "ultimate": ab("execute_low_hp","DMG","enemy",6,CD_PC,6,
        [dmg(2.6), status("marked",4,{"dmg_taken_mult":1.4})], "Taglia riscossa: MAIN ×2.6 e marchio pesante 4t."),
    "buff_a": bf("cdt_passive","unique",10,"Occhio clinico: +1 DEX.", cond({"dex_add":1}), category="UTIL"),
    "buff_b": bf("cdt_buff_b","unique",10,"Mira esperta: +2 ATK.", cond({"attack_add":2})),
  },
  "cavaliere": {
    "ability_1": ab("directional_damage","DMG","direction",3,CD_T(2),1,
        [dmg(1.5)], "Fendente cavalleresco: MAIN ×1.5."),
    "ability_2": ab("self_buff","SUS","self",3,CD_T(5),None,
        [defend(0.5,4)], "Scudo in resta: -50% danni subiti per 4t."),
    "ability_3": ab("directional_damage","CTRL","direction",4,CD_T(4),1,
        [dmg(1.3), status("stun",1)], "Colpo di scudo: MAIN ×1.3 e stordisce 1t."),
    "ultimate": ab("dash_attack","MOB","direction",6,CD_PC,4,
        [dash(4), dmg(2.2), status("stun",2)], "Carica del cavaliere: scatta 4 tile, MAIN ×2.2 e stordisce 2t."),
    "buff_a": bf("cavaliere_passive","unique",10,"Tempra d'acciaio: +12 HP max.", cond({"max_hp_add":12})),
    "buff_b": bf("cavaliere_buff_b","unique",10,"Disciplina: +2 DIF.", cond({"defense_add":2})),
  },
  "gladiatore": {
    "ability_1": ab("directional_damage","DMG","direction",3,CD_T(2),1,
        [dmg(1.6)], "Affondo da arena: MAIN ×1.6."),
    "ability_2": ab("self_buff","DMG","self",3,CD_T(5),None,
        [buff_atk(1.4,3)], "Furore della folla: +40% ATK per 3t."),
    "ability_3": ab("directional_damage","DMG","direction",4,CD_T(4),1,
        [dmg(1.4), dot("bleed",2,"max(1, attack / 4)")], "Taglio profondo: MAIN ×1.4 + sanguinamento 2t."),
    "ultimate": ab("aoe_damage","DMG","direction",6,CD_PC,1,
        [dmg(2.2,aoe=1)], "Spazzata: MAIN ×2.2 ai nemici vicini."),
    "buff_a": bf("gladiatore_passive","unique",10,"Slancio: ogni uccisione restituisce 3 stamina.",
        archetype="self_buff", category="RES", trigger=ON_KILL, effects=[restore_st("3")]),
    "buff_b": bf("gladiatore_buff_b","unique",10,"Muscoli d'arena: +2 ATK.", cond({"attack_add":2})),
  },
  "inventore": {
    "ability_1": ab("ranged_projectile","DMG","enemy",3,CD_T(2),6,
        [dmg(1.4)], "Balestra a ripetizione: MAIN ×1.4 a distanza."),
    "ability_2": ab("aoe_damage","DMG","tile",5,CD_T(4),5,
        [dmg(1.4,aoe=1), dot("burn",2,"max(1, attack / 3)")], "Bomba incendiaria: MAIN ×1.4 in area + incendio 2t."),
    "ability_3": ab("ranged_projectile","CTRL","enemy",4,CD_T(4),5,
        [dmg(1.0), status("stun",1)], "Trappola a rete: MAIN ×1.0 e blocca 1t."),
    "ultimate": ab("aoe_damage","DMG","tile",6,CD_PC,5,
        [dmg(2.0,aoe=2), dot("burn",3,"max(1, attack / 2)")], "Ordigno devastante: MAIN ×2 in area ampia + incendio 3t."),
    "buff_a": bf("inventore_passive","unique",10,"Ingegno: +1 DEX.", cond({"dex_add":1}), category="UTIL"),
    "buff_b": bf("inventore_buff_b","unique",10,"Bandoliera: +8 stamina max.", cond({"max_stamina_add":8})),
  },
  "negromante": {
    "ability_1": ab("single_target_spell","DMG","enemy",4,CD_T(2),5,
        [dmg(1.5)], "Dardo di morte: MAIN ×1.5."),
    "ability_2": ab("summon_minion","MOB","self",5,CD_T(4),None,
        [summon("summon_skeleton")], "Rianima Scheletro: evoca uno scheletro guerriero."),
    "ability_3": ab("single_target_spell","CTRL","enemy",4,CD_T(4),5,
        [dmg(1.2), status("curse",3,{"atk_mult":0.7})], "Maledizione: MAIN ×1.2 e indebolisce l'ATK nemico 3t."),
    "ultimate": ab("summon_minion","MOB","tile",8,CD_PC,5,
        [dmg(2.0,aoe=2), summon("summon_skeleton")], "Ondata di morte: MAIN ×2 in area ed evoca uno scheletro."),
    "buff_a": bf("negromante_passive","unique",10,"Signore dei morti: ogni uccisione rianima uno scheletro.",
        archetype="summon_minion", category="MOB", trigger=ON_KILL, effects=[summon("summon_skeleton")]),
    "buff_b": bf("negromante_buff_b","unique",10,"Sapienza necrotica: +1 INT.", cond({"int_add":1}), category="UTIL"),
  },
  "paladino": {
    "ability_1": ab("directional_damage","DMG","direction",3,CD_T(2),1,
        [dmg(1.5)], "Colpo sacro: MAIN ×1.5."),
    "ability_2": ab("heal_self","SUS","self",4,CD_T(4),None,
        [heal("10 + attack")], "Imposizione delle mani: recupera 10 + ATK PV."),
    "ability_3": ab("self_buff","SUS","self",3,CD_T(5),None,
        [defend(0.5,3)], "Egida sacra: -50% danni subiti per 3t."),
    "ultimate": ab("heal_self","SUS","self",6,CD_PC,None,
        [heal("attack * 2 + 25"), buff_atk(1.3,4)], "Benedizione del campione: grande cura e +30% ATK per 4t."),
    "buff_a": bf("paladino_passive","unique",10,"Vigore sacro: +12 HP max.", cond({"max_hp_add":12})),
    "buff_b": bf("paladino_buff_b","unique",10,"Fede incrollabile: +2 DIF.", cond({"defense_add":2})),
  },
  "sacerdote": {
    "ability_1": ab("single_target_spell","DMG","enemy",4,CD_T(2),5,
        [dmg(1.3)], "Punizione divina: MAIN ×1.3."),
    "ability_2": ab("heal_self","SUS","self",4,CD_T(3),None,
        [heal("15 + intelligence * 2")], "Guarigione: recupera 15 + INT×2 PV."),
    "ability_3": ab("self_buff","DMG","self",4,CD_T(5),None,
        [buff_atk(1.3,4)], "Benedizione: +30% ATK per 4t."),
    "ultimate": ab("heal_self","SUS","self",8,CD_PC,None,
        [heal("intelligence * 4 + 30"), restore_mp("intelligence * 2")], "Miracolo: cura enorme e recupera MP."),
    "buff_a": bf("sacerdote_passive","unique",10,"Devozione: +1 WIL.", cond({"wil_add":1}), category="UTIL"),
    "buff_b": bf("sacerdote_buff_b","unique",10,"Spirito sano: +12 HP max.", cond({"max_hp_add":12})),
  },
  "sciamano": {
    "ability_1": ab("single_target_spell","DMG","enemy",4,CD_T(2),5,
        [dmg(1.4)], "Fulmine spiritico: MAIN ×1.4."),
    "ability_2": ab("summon_minion","MOB","self",5,CD_T(4),None,
        [summon("summon_spirit")], "Invoca Spirito: evoca uno spirito che insegue i nemici."),
    "ability_3": ab("single_target_spell","CTRL","enemy",4,CD_T(4),5,
        [dmg(1.3), status("slow",2)], "Vincolo spiritico: MAIN ×1.3 e rallenta 2t."),
    "ultimate": ab("summon_minion","MOB","self",8,CD_PC,None,
        [summon("summon_spirit"), buff_atk(1.4,4)], "Assemblea degli spiriti: evoca uno spirito e +40% ATK per 4t."),
    "buff_a": bf("sciamano_passive","unique",10,"Sintonia spirituale: +1 INT.", cond({"int_add":1}), category="UTIL"),
    "buff_b": bf("sciamano_buff_b","unique",10,"Eco ancestrale: +10 MP max.", cond({"max_mp_add":10})),
  },
  "stregone": {
    "ability_1": ab("single_target_spell","DMG","enemy",2,CD_T(2),5,
        [dmg(1.8)], "Dardo oscuro: MAIN ×1.8 (alimentato dal sangue).", hpc=3),
    "ability_2": ab("charge_resource","RES","self",0,CD_T(4),None,
        [restore_mp("12")], "Patto di sangue: sacrifica 8 PV per 12 MP.", hpc=8),
    "ability_3": ab("single_target_spell","CTRL","enemy",3,CD_T(4),5,
        [dmg(1.5), status("curse",3,{"atk_mult":0.7})], "Maledizione oscura: MAIN ×1.5 e indebolisce l'ATK 3t."),
    "ultimate": ab("single_target_spell","DMG","enemy",4,CD_PC,5,
        [dmg(3.5)], "Cataclisma proibito: MAIN ×3.5 a costo del proprio sangue.", hpc=10),
    "buff_a": bf("stregone_passive","unique",10,"Conoscenza proibita: +1 INT.", cond({"int_add":1}), category="UTIL"),
    "buff_b": bf("stregone_buff_b","unique",10,"Riserve oscure: +10 MP max.", cond({"max_mp_add":10})),
  },
  "templare": {
    "ability_1": ab("directional_damage","DMG","direction",3,CD_T(2),1,
        [dmg(1.5)], "Colpo consacrato: MAIN ×1.5."),
    "ability_2": ab("enemy_debuff","CTRL","enemy",3,CD_T(4),4,
        [status("atk_down",3,{"atk_mult":0.7})], "Parola di fede: indebolisce l'ATK del nemico 3t."),
    "ability_3": ab("self_buff","SUS","self",3,CD_T(5),None,
        [defend(0.6,3)], "Postura del crociato: -40% danni subiti per 3t."),
    "ultimate": ab("enemy_debuff","CTRL","self",6,CD_PC,None,
        [status("atk_down",3,{"atk_mult":0.6},aoe=2)], "Aura sacra: tutti i nemici entro 2 tile hanno ATK ridotto 3t."),
    "buff_a": bf("templare_passive","unique",10,"Aura debole costante: +1 WIL.", cond({"wil_add":1}), category="UTIL"),
    "buff_b": bf("templare_buff_b","unique",10,"Corpo benedetto: +12 HP max.", cond({"max_hp_add":12})),
  },
}


def role_of(data):
    kind = data.get("kind")
    ul = int(data.get("unlock_level", 0))
    if kind == "buff":
        return "buff_a" if ul == 3 else ("buff_b" if ul == 6 else None)
    slot = data.get("slot_type")
    is_up = bool(data.get("upgrade_of"))
    if slot == "ultimate":
        return "ultimate_plus" if (ul == 10 or is_up) else "ultimate"
    return {1:"ability_1",2:"ability_2",4:"ability_3",7:"ability_1_plus",8:"ability_2_plus",9:"ability_3_plus"}.get(ul)


def resolve(effects, main, dtype):
    out = []
    for e in effects:
        e2 = json.loads(json.dumps(e))
        if e2.get("damage_type") == "DTYPE":
            e2["damage_type"] = dtype
        if isinstance(e2.get("formula"), str):
            e2["formula"] = e2["formula"].replace("MAIN", main)
        out.append(e2)
    return out


def upgrade_spec(base, dmg_bonus=0.3):
    up = json.loads(json.dumps(base))
    for e in up["effects"]:
        if e.get("type") == "damage" and isinstance(e.get("formula"), str):
            m = re.search(r"MAIN \* ([0-9.]+)", e["formula"])
            if m:
                e["formula"] = f"MAIN * {round(float(m.group(1)) + dmg_bonus, 2)}"
            if "aoe" in e:
                e["aoe"]["radius"] = int(e["aoe"]["radius"]) + 1
        elif e.get("type") == "status_apply":
            e["duration"] = int(e.get("duration", 1)) + 1
        elif e.get("type") == "buff_self":
            e["mult"] = round(float(e.get("mult", 1.0)) + 0.1, 2)
            e["duration"] = int(e.get("duration", 3)) + 1
        elif e.get("type") == "dash":
            e["max_distance"] = int(e.get("max_distance", 1)) + 1
    if isinstance(up.get("range"), int):
        up["range"] = up["range"] + 1
    return up


def apply_to_file(path, spec, main, dtype, res_key):
    with path.open("r", encoding="utf-8") as f:
        data = json.load(f)
    if spec.get("_kind") == "buff":
        data["archetype"] = spec["archetype"]; data["category"] = spec["category"]
        data["stack_group"] = spec["stack_group"]; data["stacking_policy"] = spec["stacking_policy"]
        data["priority"] = spec["priority"]; data["desc"] = spec["desc"]
        if "trigger" in spec: data["trigger"] = spec["trigger"]
        elif "trigger" in data: del data["trigger"]
        data["effects"] = resolve(spec["effects"], main, dtype)
    else:
        data["archetype"] = spec["archetype"]; data["category"] = spec["category"]
        data["target"] = spec["target"]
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
    with path.open("w", encoding="utf-8") as f:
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
                print(f"  ok {cid}/{jp.name} [{role}]")
    print(f"\nDone. {total} file aggiornati.")


if __name__ == "__main__":
    raise SystemExit(main())
