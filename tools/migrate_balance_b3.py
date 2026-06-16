#!/usr/bin/env python3
"""[balance B3] Migrazione dati item (vedi memory/balance_plan.md R4):
  1. CURE → ibride flat+pct con gating min_level (consumables/recupero)
  2. AFFISSI → rientro nel cap 25% al proprio min_level + fasce II/III (min_level 20/40)

Idempotente: salta cure già ibride e i file _ii/_iii; riscrive le fasce generate.
Uso:  python tools/migrate_balance_b3.py
"""

import json
import sys
from pathlib import Path

sys.stdout.reconfigure(encoding="utf-8", errors="replace")

ROOT = Path(__file__).resolve().parent.parent
RECUPERO = ROOT / "data" / "items" / "consumables" / "recupero"
AFFIXES = ROOT / "data" / "item_affixes"

# Pesi per confrontare stat eterogenee in "unità potere-arma" (1 ≈ 1 attack_bonus).
WEIGHTS = {
    "attack_bonus": 1.0, "defense_bonus": 1.0, "magic_bonus": 1.0,
    "crit_bonus": 0.5,
    "fire_damage": 1.0, "ice_damage": 1.0, "lightning_damage": 1.0, "poison_damage": 1.0,
    "str_bonus": 1.5, "dex_bonus": 1.5, "int_bonus": 1.5, "vit_bonus": 1.5, "wil_bonus": 1.5,
    "hp_bonus": 0.2, "mp_bonus": 0.15,
}
WEAPON_COEF, WEAPON_BASE = 0.85, 2.0


def cap(lv: int) -> float:
    return max(1.0, 0.25 * (WEAPON_COEF * lv + WEAPON_BASE))


def weighted(bons: dict) -> float:
    return sum(abs(float(v)) * WEIGHTS.get(k, 1.0) for k, v in bons.items()
               if isinstance(v, (int, float)))


def scale_bonuses(bons: dict, target_w: float) -> dict:
    """Scala proporzionalmente i bonus interi perché il totale pesato sia ≤ target."""
    w = weighted(bons)
    if w <= 0:
        return dict(bons)
    f = target_w / w
    out = {}
    for k, v in bons.items():
        if not isinstance(v, (int, float)):
            out[k] = v
            continue
        nv = round(float(v) * f)
        if nv == 0 and v != 0:
            nv = 1 if v > 0 else -1   # niente stat azzerate: minimo ±1
        out[k] = int(nv)
    # se i minimi ±1 sforano ancora, togli le stat più pesanti finché rientra (max 3 pass)
    for _ in range(3):
        if weighted(out) <= target_w * 1.15 or len([k for k in out if out[k]]) <= 1:
            break
        heaviest = max((k for k in out if isinstance(out[k], int) and out[k] != 0),
                       key=lambda k: WEIGHTS.get(k, 1.0) * abs(out[k]))
        out[heaviest] = 0
    return {k: v for k, v in out.items() if v != 0}


def migrate_cures() -> int:
    n = 0
    for p in sorted(RECUPERO.glob("*.json")):
        j = json.loads(p.read_text(encoding="utf-8"))
        eff = j.get("effect") or {}
        changed = False
        for res, pct_key in (("restore_hp", "restore_hp_pct"),
                             ("restore_mp", "restore_mp_pct"),
                             ("restore_stamina", "restore_stamina_pct")):
            flat = eff.get(res)
            if flat is None or pct_key in eff:
                continue
            f = int(flat)
            if f <= 10:
                eff[res], eff[pct_key], minlv = f, 5, 1
            elif f <= 30:
                eff[res], eff[pct_key], minlv = round(f / 2), 10, 4
            elif f <= 60:
                eff[res], eff[pct_key], minlv = round(f / 3), 20, 10
            elif f <= 120:
                eff[res], eff[pct_key], minlv = round(f / 4), 30, 20
            else:
                eff[res], eff[pct_key], minlv = round(f / 5), 45, 35
            j.setdefault("min_level", minlv)
            changed = True
        if changed:
            j["effect"] = eff
            p.write_text(json.dumps(j, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
            n += 1
    return n


def migrate_affixes() -> tuple[int, int]:
    rescaled = 0
    tiers = 0
    for p in sorted(AFFIXES.rglob("*.json")):
        if p.stem.endswith("_ii") or p.stem.endswith("_iii"):
            continue
        j = json.loads(p.read_text(encoding="utf-8"))
        bons = j.get("bonuses") or {}
        if not bons:
            continue
        lv = max(1, int(j.get("min_level") or 1))

        # 1) fascia I: rientro nel cap al min_level originale
        target = cap(lv)
        if weighted(bons) > target * 1.05:
            j["bonuses"] = scale_bonuses(bons, target)
            p.write_text(json.dumps(j, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
            rescaled += 1
            bons = j["bonuses"]

        # 2) fasce II/III (solo per affissi che nascono sotto il lv 20/40)
        for suffix, tier_lv, fill in (("_ii", 20, 0.8), ("_iii", 40, 0.8)):
            if lv >= tier_lv:
                continue
            out = dict(j)
            out["id"] = f"{j['id']}{suffix}"
            out["min_level"] = tier_lv
            out["bonuses"] = scale_bonuses(bons, cap(tier_lv) * fill)
            roman = "II" if suffix == "_ii" else "III"
            for nk in ("name_m", "name_f"):
                if nk in out:
                    out[nk] = f"{j[nk]} {roman}"
            out["weight"] = max(3, int(j.get("weight") or 10) // 2)
            if suffix == "_iii":
                out["allowed_tiers"] = [t for t in (j.get("allowed_tiers") or [])
                                        if t in ("raro", "epico", "leggendario")] or ["epico", "leggendario"]
            (p.parent / f"{p.stem}{suffix}.json").write_text(
                json.dumps(out, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
            tiers += 1
    return rescaled, tiers


def main() -> int:
    cures = migrate_cures()
    rescaled, tiers = migrate_affixes()
    print(f"[migrate_balance_b3] cure ibridate: {cures} | affissi rientrati nel cap: {rescaled} | fasce II/III generate: {tiers}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
