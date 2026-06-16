#!/usr/bin/env python3
"""[balance B4] Re-emit dei JSON abilità dentro budget (memory/balance_plan.md R5).

Per ogni ability (kind=ability) in data/abilities:
  1. valuta il danno al char-level di unlock (stesso modello di tools/BalanceTest.gd T3)
  2. se oltre budget (normal 1.4× / AoE 0.9× / ult 2.5-3.5× / DoT 1.5× dell'offesa
     attesa del modello di riferimento) → RISCALA le formule (k del moltiplicatore)
  3. costi: alza al 10% del pool di FINE classe (8% = soglia gate; hp: 8%) — la
     pressione risorse non evapora coi pool che crescono

Idempotente (riscala solo ciò che è fuori). Uso: python tools/migrate_balance_b4.py
"""

import json
import math
import re
import sys
from pathlib import Path

sys.stdout.reconfigure(encoding="utf-8", errors="replace")

ROOT = Path(__file__).resolve().parent.parent
ABILITIES = ROOT / "data" / "abilities"
CLASSES = ROOT / "data" / "classes"

BUDGET = {"normal_single": 1.4, "normal_aoe": 0.9, "ultimate_combat": 2.5,
          "ultimate_long": 3.5, "dot_total": 1.5}
FILL = 0.95          # target = budget × FILL (margine sul gate)
COST_PCT = 0.10      # costo target = 10% del pool a fine classe (gate: ≥8%)
COST_PCT_HP = 0.08

ALIASES = {"dex": "dexterity", "wil": "willpower", "vit": "vitality",
           "hp": "current_hp", "mp": "current_mp", "st": "current_stamina",
           "max_st": "max_stamina"}

MODELS = {  # = BalanceTargets.PLAYER_MODELS (riferimento offesa)
    "melee":  {"growth": {"str": 2, "dex": 1, "int": 0, "vit": 2, "wil": 1},
               "gear_atk": (0.85, 2.0)},
    "caster": {"growth": {"str": 0, "dex": 1, "int": 2, "vit": 0, "wil": 2},
               "gear_atk": (0.30, 1.0)},
}


def lf(level: int) -> float:
    return 0.4 * level + 2.0


def ref_offense(combat_type: str, L: int) -> float:
    m = MODELS["caster" if combat_type in ("magic", "caster") else "melee"]
    g = m["growth"]
    a = {k: 5 + g[k] * (L - 1) for k in g}
    gear = round(m["gear_atk"][0] * L + m["gear_atk"][1]) + (3 if L > 10 else 0)
    basic = 2 + int(a["str"] * 0.5) + gear
    if combat_type in ("magic", "caster"):
        return float(max(basic, round(a["int"] * 1.5), 1))
    return float(max(basic, 1))


def ctx_for_class(cdata: dict, char_lv: int) -> dict:
    g = cdata.get("growth") or {}
    a = {k: 5 + int(g.get(k, 1)) * (char_lv - 1) for k in ("str", "dex", "int", "vit", "wil")}
    ct = str(cdata.get("combat_type", "melee"))
    m = MODELS["caster" if ct in ("magic", "caster") else "melee"]
    gear = round(m["gear_atk"][0] * char_lv + m["gear_atk"][1]) + (3 if char_lv > 10 else 0)
    max_hp, max_mp = a["vit"] * 5, (a["int"] + a["wil"]) * 2
    max_st = (a["str"] + a["dex"]) * 2
    return {
        "char_level": char_lv, "class_level": ((char_lv - 1) % 10) + 1,
        "strength": a["str"], "dexterity": a["dex"], "intelligence": a["int"],
        "vitality": a["vit"], "willpower": a["wil"],
        "attack": 2 + int(a["str"] * 0.5) + gear, "defense": int(a["vit"] * 0.25),
        "magic": int(a["int"] * 0.5),
        "max_hp": max_hp, "current_hp": max_hp, "missing_hp": 0, "hp_percent": 100.0,
        "max_mp": max_mp, "current_mp": max_mp, "missing_mp": 0, "mp_percent": 100.0,
        "max_stamina": max_st, "current_stamina": max_st, "missing_stamina": 0,
        "target_hp": round(15.0 * lf(char_lv) / lf(1)),
        "target_max_hp": round(15.0 * lf(char_lv) / lf(1)),
        "target_hp_percent": 100.0, "target_defense": 1 + int(char_lv / 12),
    }


def evaluate(formula: str, ctx: dict) -> float:
    f = formula
    for alias, full in ALIASES.items():
        f = re.sub(rf"\b{alias}\b", full, f)
    env = dict(ctx)
    env.update({"min": min, "max": max, "floor": math.floor, "ceil": math.ceil,
                "round": round, "abs": abs,
                "clamp": lambda x, lo, hi: max(lo, min(hi, x)),
                "PI": math.pi, "TAU": math.tau, "INF": math.inf})
    try:
        return float(eval(f, {"__builtins__": {}}, env))  # noqa: S307 (vars whitelisted)
    except Exception as e:  # noqa: BLE001
        print(f"  [WARN] formula non valutabile '{formula}': {e}")
        return 0.0


RE_MULT = re.compile(r"^\s*([a-z_]+)\s*\*\s*([0-9.]+)\s*$")
RE_DIV = re.compile(r"^\s*max\(\s*1\s*,\s*([a-z_]+)\s*/\s*([0-9.]+)\s*\)\s*$")


def rescale_formula(formula: str, s: float) -> str:
    """Riscala una formula del fattore s preservandone la forma."""
    m = RE_MULT.match(formula)
    if m:
        return f"{m.group(1)} * {round(float(m.group(2)) * s, 2)}"
    m = RE_DIV.match(formula)
    if m:
        return f"max(1, {m.group(1)} / {round(float(m.group(2)) / max(s, 0.001), 1)})"
    return f"({formula}) * {round(s, 3)}"


def load_classes() -> dict:
    out = {}
    for p in CLASSES.rglob("*.json"):
        j = json.loads(p.read_text(encoding="utf-8"))
        out[str(j.get("id"))] = j
    return out


def main() -> int:
    classes = load_classes()
    n_dmg = n_dot = n_cost = 0
    for p in sorted(ABILITIES.rglob("*.json")):
        j = json.loads(p.read_text(encoding="utf-8"))
        if str(j.get("kind", "ability")) != "ability":
            continue
        cdata = classes.get(str(j.get("owner_class", "")))
        if not cdata:
            continue
        tier = int(cdata.get("tier", 1))
        unlock = max(1, min(10, int(j.get("unlock_level", 1))))
        char_lv = (max(tier, 1) - 1) * 10 + unlock
        ctx = ctx_for_class(cdata, char_lv)
        ct = str(cdata.get("combat_type", "melee"))
        ref = ref_offense(ct, char_lv)
        changed = False

        # ── danno: misura → riscala se oltre budget ──────────────────────────
        effects = j.get("effects") or []
        dmg_fx, dot_fx = [], []
        dmg_total = dot_total = 0.0
        has_aoe = False
        for eff in effects:
            if not isinstance(eff, dict):
                continue
            if eff.get("type") == "damage" and eff.get("formula"):
                v = evaluate(str(eff["formula"]), ctx)
                dmg_fx.append(eff)
                dmg_total += v
                if isinstance(eff.get("aoe"), dict):
                    has_aoe = True
            elif eff.get("type") == "status_apply":
                sd = eff.get("data") or {}
                if sd.get("dmg_per_turn_formula"):
                    dot_fx.append(eff)
                    dot_total += evaluate(str(sd["dmg_per_turn_formula"]), ctx) * float(eff.get("duration", 3))
                elif sd.get("dmg_per_turn") is not None:
                    dot_total += float(sd["dmg_per_turn"]) * float(eff.get("duration", 3))

        slot = str(j.get("slot_type", "normal"))
        cd = j.get("cooldown") or {}
        if slot == "ultimate":
            bkey = "ultimate_combat" if str(cd.get("type", "")) == "per_combat" else "ultimate_long"
        else:
            bkey = "normal_aoe" if has_aoe else "normal_single"
        budget = BUDGET[bkey]

        if dmg_fx and dmg_total / ref > budget:
            s = budget * FILL * ref / dmg_total
            for eff in dmg_fx:
                eff["formula"] = rescale_formula(str(eff["formula"]), s)
            n_dmg += 1
            changed = True
        if dot_fx and dot_total / ref > BUDGET["dot_total"]:
            s = BUDGET["dot_total"] * FILL * ref / dot_total
            for eff in dot_fx:
                eff["data"]["dmg_per_turn_formula"] = rescale_formula(str(eff["data"]["dmg_per_turn_formula"]), s)
            n_dot += 1
            changed = True

        # ── costi: ≥10% del pool nella finestra d'uso (unlock+9, come T3 —
        # le abilità restano cross-classe dopo l'evoluzione) ──────────────────
        cost = j.get("cost") or {}
        char_end = min(char_lv + 9, 60)
        ctx_end = ctx_for_class(cdata, char_end)
        pools = {"mp": ctx_end["max_mp"], "stamina": ctx_end["max_stamina"], "hp": ctx_end["max_hp"]}
        for res, pool in pools.items():
            if res in cost:
                pct = COST_PCT_HP if res == "hp" else COST_PCT
                target = max(2, math.ceil(pct * pool))
                if int(cost[res]) < target:
                    cost[res] = target
                    n_cost += 1
                    changed = True

        if changed:
            p.write_text(json.dumps(j, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

    print(f"[migrate_balance_b4] formule danno riscalate: {n_dmg} | DoT riscalati: {n_dot} | costi alzati: {n_cost}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
