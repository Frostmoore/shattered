#!/usr/bin/env python3
# M5b — Autoraggio effetti reali per le 7 classi T1 rimanenti
# (alchimista, barbaro, bardo, druido, ladro, monaco, ranger).
# contadino/guerriero/mago sono già fatti a mano.
#
# Mappa ogni file al suo "ruolo" via slot_type + unlock_level (robusto ai
# nomi), poi applica una design per-classe. Preserva `name` (naming già
# fatto), riscrive `desc`, imposta effects/target/cost/cooldown/archetype/
# category/range e implementation=implemented.
#
# Placeholder nelle formule:
#   MAIN → "attack" (melee/ranged) | "intelligence" (caster)
#   RES  → "stamina" | "mp"   (chiave di cost)
#   DTYPE→ "physical" | "magic"

import json
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
CLASSES_DIR = REPO / "data" / "classes"
ABIL = REPO / "data" / "abilities"
BUFF = REPO / "data" / "buffs"

CASTER_TYPES = {"magic", "caster", "psy"}


# ── Helper costruttori effetto (MAIN/DTYPE risolti dopo) ──────────
def dmg(mult, aoe=None):
    e = {"type": "damage", "formula": f"MAIN * {mult}", "damage_type": "DTYPE"}
    if aoe is not None:
        e["aoe"] = {"radius": aoe}
    return e

def status(sid, dur, data=None):
    e = {"type": "status_apply", "id": sid, "duration": dur, "stacking": "refresh",
         "data": data if data is not None else {}}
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

def summon(sid):
    return {"type": "summon", "summon_id": sid}

def dash(dist):
    return {"type": "dash", "max_distance": dist, "direction": "input"}

def cond(modifier, condition=None):
    e = {"type": "conditional_modifier", "modifier": modifier}
    if condition is not None:
        e["condition"] = condition
    return e


# spec ability: (archetype, category, target, cost, cooldown, range, effects, desc)
def ab(arch, cat, target, cost, cd, rng, effects, desc):
    return {"_kind": "ability", "archetype": arch, "category": cat, "target": target,
            "cost": cost, "cooldown": cd, "range": rng, "effects": effects, "desc": desc}

def bf(stack_group, policy, priority, modifier_effect, desc, archetype="self_buff",
       category="SUS", trigger=None, effects=None):
    d = {"_kind": "buff", "stack_group": stack_group, "stacking_policy": policy,
         "priority": priority, "archetype": archetype, "category": category, "desc": desc}
    if trigger is not None:
        d["trigger"] = trigger
    d["effects"] = effects if effects is not None else [modifier_effect]
    return d

CD_T = lambda v: {"type": "turns", "value": v, "tick_policy": "danger_only"}
CD_PC = {"type": "per_combat", "value": 1}


# ── DESIGN per classe: role → spec ───────────────────────────────
# role ∈ ability_1/2/3, ability_1/2/3_plus, ultimate, ultimate_plus, buff_a, buff_b
DESIGN = {
  "alchimista": {
    "ability_1": ab("single_target_spell","DMG","enemy",4,CD_T(2),5,
        [dmg(1.4), status("marked",3,{"dmg_taken_mult":1.2})],
        "Boccetta acida: MAIN ×1.4 e corrode la difesa (+20% danni subiti) per 3 turni."),
    "ability_2": ab("heal_self","SUS","self",4,CD_T(5),None,
        [heal("8 + intelligence")],
        "Distillato rinvigorente: recupera 8 + INT PV."),
    "ability_3": ab("aoe_damage","DMG","tile",6,CD_T(4),4,
        [dmg(1.2,aoe=1), dot("poison",3,"max(1, intelligence / 3)")],
        "Vapore tossico: MAIN ×1.2 in area (1 tile) e avvelena per 3 turni."),
    "ultimate":  ab("aoe_damage","DMG","tile",8,CD_PC,5,
        [dmg(2.0,aoe=2), dot("poison",4,"max(1, intelligence / 2)")],
        "Reazione alchemica: MAIN ×2 in area ampia (2 tile) e avvelena pesantemente per 4 turni."),
    "buff_a": bf("alchimista_passive","unique",10, cond({"int_add":1}),
        "Sapienza speziale: +1 INT.", category="UTIL"),
    "buff_b": bf("alchimista_buff_b","unique",10, cond({"max_mp_add":8}),
        "Riserve alchemiche: +8 MP max."),
  },
  "barbaro": {
    "ability_1": ab("directional_damage","DMG","direction",3,CD_T(2),1,
        [dmg(1.6)], "Fendente brutale: MAIN ×1.6."),
    "ability_2": ab("self_buff","DMG","self",3,CD_T(5),None,
        [buff_atk(1.4,3)], "Ira crescente: +40% ATK per 3 turni."),
    "ability_3": ab("dash_attack","MOB","direction",4,CD_T(4),2,
        [dash(2), dmg(1.4)], "Carica selvaggia: scatta 2 tile e travolge (MAIN ×1.4)."),
    "ultimate":  ab("aoe_damage","DMG","direction",6,CD_PC,1,
        [dmg(2.2,aoe=1), dot("bleed",3,"max(1, attack / 3)")],
        "Falciata: MAIN ×2.2 ai nemici vicini e li fa sanguinare per 3 turni."),
    "buff_a": bf("low_hp_damage_bonus","highest_only",8,
        cond({"attack_multiplier":1.4}, "hp_percent < 40"),
        "Sangue caldo: sotto il 40% dei PV, ATK ×1.4.",
        archetype="execute_low_hp", category="DMG"),
    "buff_b": bf("barbaro_buff_b","unique",10, cond({"max_hp_add":12}),
        "Costituzione ferina: +12 HP max."),
  },
  "bardo": {
    "ability_1": ab("directional_damage","DMG","direction",3,CD_T(2),1,
        [dmg(1.3)], "Stilettata: MAIN ×1.3."),
    "ability_2": ab("self_buff","DMG","self",3,CD_T(5),None,
        [buff_atk(1.3,4)], "Inno di coraggio: +30% ATK per 4 turni."),
    "ability_3": ab("enemy_debuff","CTRL","enemy",4,CD_T(4),4,
        [dmg(0.8), status("slow",2)], "Canto cacofonico: MAIN ×0.8 e rallenta per 2 turni."),
    "ultimate":  ab("self_buff","SUS","self",6,CD_PC,None,
        [buff_atk(1.5,5), heal("intelligence + 10")],
        "Inno epico: +50% ATK per 5 turni e recupera PV."),
    "buff_a": bf("bardo_passive","unique",10, cond({"wil_add":1}),
        "Eloquenza: +1 WIL.", category="UTIL"),
    "buff_b": bf("bardo_buff_b","unique",10, cond({"max_stamina_add":8}),
        "Fiato lungo: +8 stamina max."),
  },
  "druido": {
    "ability_1": ab("single_target_spell","CTRL","enemy",4,CD_T(2),5,
        [dmg(1.4), status("slow",2)], "Rovi crescenti: MAIN ×1.4 e intralcia per 2 turni."),
    "ability_2": ab("self_buff","SUS","self",4,CD_T(5),None,
        [defend(0.6,3)], "Pelle di corteccia: -40% danni subiti per 3 turni."),
    "ability_3": ab("single_target_spell","DMG","enemy",5,CD_T(4),5,
        [dmg(1.2), dot("poison",3,"max(1, intelligence / 3)")],
        "Spina velenosa: MAIN ×1.2 e avvelena per 3 turni."),
    "ultimate":  ab("aoe_damage","DMG","tile",8,CD_PC,5,
        [dmg(2.0,aoe=2), dot("poison",4,"max(1, intelligence / 2)")],
        "Ira della natura: MAIN ×2 in area ampia e avvelena per 4 turni."),
    "buff_a": bf("druido_passive","unique",10, cond({"vit_add":1}),
        "Comunione naturale: +1 VIT.", category="UTIL"),
    "buff_b": bf("druido_buff_b","unique",10, cond({"max_hp_add":10}),
        "Vigore silvestre: +10 HP max."),
  },
  "ladro": {
    "ability_1": ab("directional_damage","DMG","direction",3,CD_T(2),1,
        [dmg(1.5), dot("bleed",3,"max(1, attack / 4)")],
        "Pugnalata: MAIN ×1.5 e fa sanguinare per 3 turni."),
    "ability_2": ab("self_buff","DMG","self",3,CD_T(6),None,
        [buff_atk(1.5,2)], "Furtività: +50% ATK per 2 turni (colpo a sorpresa)."),
    "ability_3": ab("directional_damage","CTRL","direction",4,CD_T(4),1,
        [dmg(1.0), status("stun",1)], "Calci sleali: MAIN ×1.0 e stordisce per 1 turno."),
    "ultimate":  ab("execute_low_hp","DMG","enemy",6,CD_PC,4,
        [dmg(2.5), dot("bleed",4,"max(1, attack / 3)")],
        "Colpo dell'ombra: MAIN ×2.5 e fa sanguinare gravemente per 4 turni."),
    "buff_a": bf("ladro_passive","unique",10, cond({"dex_add":1}),
        "Mani veloci: +1 DEX.", category="UTIL"),
    "buff_b": bf("ladro_buff_b","unique",10, cond({"attack_add":1}),
        "Colpo affilato: +1 ATK."),
  },
  "monaco": {
    "ability_1": ab("directional_damage","DMG","direction",2,CD_T(1),1,
        [dmg(1.1)], "Colpo veloce: MAIN ×1.1, cooldown brevissimo."),
    "ability_2": ab("self_buff","SUS","self",3,CD_T(5),None,
        [defend(0.65,3)], "Postura del vento: -35% danni subiti per 3 turni."),
    "ability_3": ab("directional_damage","DMG","direction",4,CD_T(4),1,
        [dmg(1.6)], "Pugno spirituale: MAIN ×1.6."),
    "ultimate":  ab("dash_attack","MOB","direction",6,CD_PC,3,
        [dash(3), dmg(2.0), status("stun",2)],
        "Calcio volante: scatta 3 tile, MAIN ×2 e stordisce per 2 turni."),
    "buff_a": bf("monaco_passive","unique",10, cond({"wil_add":1}),
        "Centratura: +1 WIL.", category="UTIL"),
    "buff_b": bf("monaco_buff_b","unique",10, cond({"max_stamina_add":8}),
        "Respiro disciplinato: +8 stamina max."),
  },
  "ranger": {
    "ability_1": ab("ranged_projectile","DMG","enemy",3,CD_T(2),6,
        [dmg(1.4)], "Tiro mirato: MAIN ×1.4 a distanza."),
    "ability_2": ab("self_buff","DMG","self",3,CD_T(5),None,
        [buff_atk(1.4,3)], "Concentrazione: +40% ATK per 3 turni."),
    "ability_3": ab("aoe_damage","DMG","tile",4,CD_T(4),5,
        [dmg(1.2,aoe=1)], "Volata di frecce: MAIN ×1.2 ai nemici entro 1 tile."),
    "ultimate":  ab("summon_minion","MOB","self",6,CD_PC,None,
        [summon("summon_wolf_minor")],
        "Richiamo del compagno: evoca un lupo che combatte al tuo fianco."),
    "buff_a": bf("ranger_passive","unique",10, cond({"dex_add":1}),
        "Occhi del falco: +1 DEX.", category="UTIL"),
    "buff_b": bf("ranger_buff_b","unique",10, cond({"max_stamina_add":8}),
        "Passo del cacciatore: +8 stamina max."),
  },
}


def role_of(data: dict):
    kind = data.get("kind")
    ul = int(data.get("unlock_level", 0))
    if kind == "buff":
        return "buff_a" if ul == 3 else ("buff_b" if ul == 6 else None)
    slot = data.get("slot_type")
    is_up = bool(data.get("upgrade_of"))
    if slot == "ultimate":
        return "ultimate_plus" if (ul == 10 or is_up) else "ultimate"
    # normal
    return {1: "ability_1", 2: "ability_2", 4: "ability_3",
            7: "ability_1_plus", 8: "ability_2_plus", 9: "ability_3_plus"}.get(ul)


def resolve(effects, main, dtype):
    """Sostituisce MAIN/DTYPE nelle formule e damage_type."""
    out = []
    for e in effects:
        e2 = json.loads(json.dumps(e))  # deep copy
        if e2.get("damage_type") == "DTYPE":
            e2["damage_type"] = dtype
        if isinstance(e2.get("formula"), str):
            e2["formula"] = e2["formula"].replace("MAIN", main)
        out.append(e2)
    return out


def upgrade_spec(base: dict, main_mult_bonus=0.3):
    """Genera l'upgrade di un'ability scalando danni/durate +1 e range +1."""
    up = json.loads(json.dumps(base))
    new_eff = []
    for e in up["effects"]:
        if e.get("type") == "damage" and isinstance(e.get("formula"), str):
            # MAIN * X → MAIN * (X+bonus)
            import re
            m = re.search(r"MAIN \* ([0-9.]+)", e["formula"])
            if m:
                x = float(m.group(1)) + main_mult_bonus
                e["formula"] = f"MAIN * {round(x, 2)}"
            if "aoe" in e:
                e["aoe"]["radius"] = int(e["aoe"]["radius"]) + 1
        elif e.get("type") == "status_apply":
            e["duration"] = int(e.get("duration", 1)) + 1
        elif e.get("type") == "buff_self":
            e["mult"] = round(float(e.get("mult", 1.0)) + 0.1, 2)
            e["duration"] = int(e.get("duration", 3)) + 1
        elif e.get("type") == "dash":
            e["max_distance"] = int(e.get("max_distance", 1)) + 1
        new_eff.append(e)
    up["effects"] = new_eff
    # range nelle DESIGN è sempre int o None: l'upgrade estende di +1 tile.
    if isinstance(up.get("range"), int):
        up["range"] = up["range"] + 1
    return up


def apply_to_file(path: Path, spec: dict, main: str, dtype: str, res_key: str):
    with path.open("r", encoding="utf-8") as f:
        data = json.load(f)

    if spec.get("_kind") == "buff":
        data["archetype"] = spec["archetype"]
        data["category"] = spec["category"]
        data["stack_group"] = spec["stack_group"]
        data["stacking_policy"] = spec["stacking_policy"]
        data["priority"] = spec["priority"]
        data["desc"] = spec["desc"]
        if "trigger" in spec:
            data["trigger"] = spec["trigger"]
        elif "trigger" in data:
            del data["trigger"]
        data["effects"] = resolve(spec["effects"], main, dtype)
        data["implementation"] = {"status": "implemented"}
    else:
        data["archetype"] = spec["archetype"]
        data["category"] = spec["category"]
        data["target"] = spec["target"]
        data["cost"] = {res_key: spec["cost"]}
        data["cooldown"] = spec["cooldown"]
        if spec.get("range") is not None:
            data["range"] = {"formula": str(spec["range"])}
        elif "range" in data:
            del data["range"]
        data["effects"] = resolve(spec["effects"], main, dtype)
        data["desc"] = spec["desc"]
        data["implementation"] = {"status": "implemented"}

    with path.open("w", encoding="utf-8") as f:
        json.dump(data, f, indent=2, ensure_ascii=False)
        f.write("\n")


def main():
    total = 0
    for class_id, design in DESIGN.items():
        # combat_type per scegliere risorsa + stat principale
        ctype = "melee"
        for tier_dir in CLASSES_DIR.glob("tier*"):
            cf = tier_dir / f"{class_id}.json"
            if cf.exists():
                with cf.open("r", encoding="utf-8-sig") as f:
                    ctype = json.load(f).get("combat_type", "melee")
                break
        is_caster = ctype in CASTER_TYPES
        main = "intelligence" if is_caster else "attack"
        dtype = "magic" if is_caster else "physical"
        res_key = "mp" if is_caster else "stamina"

        # Precompute upgrade specs from base
        full = dict(design)
        full["ability_1_plus"] = upgrade_spec(design["ability_1"])
        full["ability_2_plus"] = upgrade_spec(design["ability_2"])
        full["ability_3_plus"] = upgrade_spec(design["ability_3"])
        full["ultimate_plus"]  = upgrade_spec(design["ultimate"], main_mult_bonus=0.5)

        for sub in ("abilities", "buffs"):
            d = (ABIL if sub == "abilities" else BUFF) / class_id
            if not d.exists():
                continue
            for jp in sorted(d.glob("*.json")):
                with jp.open("r", encoding="utf-8") as f:
                    data = json.load(f)
                role = role_of(data)
                if role is None or role not in full:
                    print(f"  SKIP {class_id}/{jp.name} (role={role})")
                    continue
                apply_to_file(jp, full[role], main, dtype, res_key)
                total += 1
                print(f"  ok {class_id}/{jp.name} [{role}]")
    print(f"\nDone. {total} file aggiornati.")


if __name__ == "__main__":
    raise SystemExit(main())
