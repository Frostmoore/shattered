#!/usr/bin/env python3
"""[balance B3] T2 v2 — Validator data-only di item/affissi (memory/balance_plan.md §4).

Checks:
  - armi:     coerenza col MEDIANO del proprio item_type (dev ≤40%) + sanity globale
  - armature: coerenza col mediano del proprio slot (dev ≤50%); esenzione starter
  - affissi:  totale PESATO ≤ cap 25% del potere-arma al min_level (tolleranza 1.2×)
  - stat:     ogni chiave deve essere in IMPLEMENTED_STATS (post-B3: tutte vive)
  - cure:     ibride (flat+pct) e con min_level

Default = report (exit 0 se zero violazioni, 1 altrimenti con --strict).
Da B3 questo validator è un GATE: exit 1 su violazioni anche senza --strict.
Uso:  python tools/validate_balance_items.py
"""

import json
import sys
from pathlib import Path
from statistics import median

sys.stdout.reconfigure(encoding="utf-8", errors="replace")

ROOT = Path(__file__).resolve().parent.parent
ITEMS = ROOT / "data" / "items"
AFFIXES = ROOT / "data" / "item_affixes"

# [B3] Stat consumate dal combat/derivate (Equipment.get_stat_total + pipeline + GameState).
IMPLEMENTED_STATS = {
    "attack_bonus", "defense_bonus", "magic_bonus",
    "hp_bonus", "mp_bonus", "crit_bonus",
    "fire_damage", "ice_damage", "lightning_damage", "poison_damage",
    "str_bonus", "dex_bonus", "int_bonus", "vit_bonus", "wil_bonus",
}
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


def load_json(p: Path):
    try:
        return json.loads(p.read_text(encoding="utf-8"))
    except Exception as e:  # noqa: BLE001
        print(f"  [ERR] JSON invalido: {p}: {e}")
        return None


def walk(d: Path):
    yield from sorted(d.rglob("*.json"))


def main() -> int:
    issues = 0
    dead: dict[str, int] = {}

    print("=" * 100)
    print("[validate_balance_items] T2 v2 — gate B3")
    print("=" * 100)

    # ── Armi: coerenza per item_type (coefficiente = potere/atteso(lv)) ──────
    by_type: dict[str, list] = {}
    for p in walk(ITEMS / "weapons"):
        j = load_json(p)
        if not j:
            continue
        lv = max(1, int(j.get("min_level") or 1))
        bs = j.get("base_stats") or {}
        power = sum(int(bs.get(k) or 0) for k in ("attack_bonus", "magic_bonus"))
        coef = power / (WEAPON_COEF * lv + WEAPON_BASE)
        by_type.setdefault(str(j.get("item_type") or "?"), []).append((j.get("id"), lv, power, coef))
        for k in bs:
            if k not in IMPLEMENTED_STATS:
                dead[k] = dead.get(k, 0) + 1
    w_out = []
    for t, rows in by_type.items():
        med = median(c for _, _, _, c in rows)
        for rid, lv, power, coef in rows:
            if lv <= 2 and power <= 3:
                continue   # starter trash: ok sotto banda
            if med > 0 and abs(coef - med) / med > 0.40:
                w_out.append((rid, t, lv, power, round(coef, 2), round(med, 2)))
            elif not (0.15 <= coef <= 1.7):
                w_out.append((rid, t, lv, power, round(coef, 2), round(med, 2)))
    print(f"\n── Armi incoerenti col mediano del proprio tipo (dev >40%): {len(w_out)}")
    for rid, t, lv, power, coef, med in w_out[:15]:
        print(f"    {rid:24s} {t:16s} lv{lv:3d} potere={power:3d} coef={coef} (mediano tipo {med})")
    issues += len(w_out)

    # ── Armature: coerenza per slot ──────────────────────────────────────────
    a_out = []
    for slot_dir in (ITEMS / "armor").iterdir():
        if not slot_dir.is_dir():
            continue
        rows = []
        for p in walk(slot_dir):
            j = load_json(p)
            if not j:
                continue
            lv = max(1, int(j.get("min_level") or 1))
            bs = j.get("base_stats") or {}
            df = int(bs.get("defense_bonus") or 0)
            rows.append((j.get("id"), lv, df, df / lv))
            for k in bs:
                if k not in IMPLEMENTED_STATS:
                    dead[k] = dead.get(k, 0) + 1
        ratios = [r for _, lv, df, r in rows if df > 0]
        if not ratios:
            continue
        med = median(ratios)
        for rid, lv, df, r in rows:
            if df <= 2 and lv <= 4:
                continue   # starter / vesti caster: def simbolica ok
            if med > 0 and abs(r - med) / med > 0.50:
                a_out.append((rid, slot_dir.name, lv, df, round(r, 2), round(med, 2)))
    print(f"\n── Armature incoerenti col mediano del proprio slot (dev >50%): {len(a_out)}")
    for rid, slot, lv, df, r, med in a_out[:15]:
        print(f"    {rid:24s} {slot:8s} lv{lv:3d} def={df:3d} ratio={r} (mediano slot {med})")
    issues += len(a_out)

    # ── Accessori: censimento stat ───────────────────────────────────────────
    for p in walk(ITEMS / "accessories"):
        j = load_json(p)
        if not j:
            continue
        for k in (j.get("base_stats") or {}):
            if k not in IMPLEMENTED_STATS:
                dead[k] = dead.get(k, 0) + 1

    # ── Affissi: cap PESATO ≤25% al min_level (tolleranza 1.2×) ─────────────
    af_out = []
    for p in walk(AFFIXES):
        j = load_json(p)
        if not j:
            continue
        lv = max(1, int(j.get("min_level") or 1))
        bons = j.get("bonuses") or {}
        w = weighted(bons)
        if w > cap(lv) * 1.2:
            af_out.append((j.get("id"), lv, round(w, 1), round(cap(lv), 1)))
        for k in bons:
            if k not in IMPLEMENTED_STATS:
                dead[k] = dead.get(k, 0) + 1
    print(f"\n── Affissi oltre il cap pesato (25% potere-arma al min_level, tol 1.2×): {len(af_out)}")
    for rid, lv, w, c in af_out[:15]:
        print(f"    {rid:22s} minlv{lv:3d}  peso={w}  cap={c}")
    issues += len(af_out)

    # ── Stat non implementate ────────────────────────────────────────────────
    print(f"\n── Stat NON implementate in uso: {len(dead)}")
    for k, n in sorted(dead.items(), key=lambda kv: -kv[1]):
        print(f"    {k:22s} usata da {n:4d} definizioni")
    issues += len(dead)

    # ── Cure: ibride + gating ────────────────────────────────────────────────
    c_out = 0
    for p in walk(ITEMS / "consumables" / "recupero"):
        j = load_json(p)
        if not j:
            continue
        eff = j.get("effect") or {}
        for res, pk in (("restore_hp", "restore_hp_pct"), ("restore_mp", "restore_mp_pct"),
                        ("restore_stamina", "restore_stamina_pct")):
            if eff.get(res) is not None and eff.get(pk) is None:
                print(f"    [cure] {j.get('id')}: {res} flat senza {pk}")
                c_out += 1
        has_restore = any(eff.get(r) is not None for r, _ in
                          (("restore_hp", 0), ("restore_mp", 0), ("restore_stamina", 0)))
        if has_restore and not j.get("min_level"):
            print(f"    [cure] {j.get('id')}: manca min_level (gating fasce)")
            c_out += 1
    print(f"\n── Cure non ibride / senza gating: {c_out}")
    issues += c_out

    print("\n" + "=" * 100)
    print(f"[validate_balance_items] TOTALE violazioni: {issues}  → {'GATE FAIL' if issues else 'GATE PASS'}")
    print("=" * 100)
    return 1 if issues else 0


if __name__ == "__main__":
    sys.exit(main())
