#!/usr/bin/env python3
# Throwable system — aggiunge un blocco `throw` v5 ai consumabili offensivi.
# Schema:
#   "throw": { "range": 10, "effects": [ {damage ±aoe}, {status_apply}? ] }
# target implicito = tile. `aoe` (se presente) nel damage effect → esplosione.
# Il vecchio `effect` resta nel JSON (display/retrocompat) ma non è più usato
# per la logica del lancio.

import json
from pathlib import Path

REPO = Path(__file__).resolve().parents[1] if (Path(__file__).resolve().parents[1] / "data").exists() else Path(__file__).resolve().parents[2]
ROOT = REPO / "data" / "items" / "consumables" / "throwable"
THROW_RANGE = 10


def dmg(n, dtype, aoe=None):
    e = {"type": "damage", "formula": str(n), "damage_type": dtype}
    if aoe is not None:
        e["aoe"] = {"radius": aoe}
    return e

def dot(sid, dur, per_turn):
    return {"type": "status_apply", "id": sid, "duration": dur, "stacking": "refresh",
            "data": {"dmg_per_turn": per_turn}}

def st(sid, dur, data=None):
    return {"type": "status_apply", "id": sid, "duration": dur, "stacking": "refresh",
            "data": data if data is not None else {}}


# id → effects list (range 10 per tutti). aoe radius nel damage effect.
DESIGN = {
    # ── pure damage AoE (granate) ───────────────────────────────
    "sasso":              [dmg(2,  "physical")],
    "bomba_cuoio":        [dmg(12, "physical", aoe=1)],
    "granata_ferro":      [dmg(20, "physical", aoe=1)],
    "granata_rinforzata": [dmg(35, "physical", aoe=1)],
    "granata_magica":     [dmg(45, "magic",    aoe=1)],
    "grande_granata":     [dmg(90, "physical", aoe=2)],
    "granata_vuoto":      [dmg(60, "magic",    aoe=1), st("slow", 2)],
    # ── single-target fiale ─────────────────────────────────────
    "fiala_fulmine":      [dmg(22, "magic"), st("stun", 1)],
    "fiala_gelante":      [dmg(18, "magic"), st("slow", 2)],
    "fiala_incendiaria":  [dmg(15, "magic"), dot("burn", 5, 3)],
    "fiala_acido":        [dmg(8,  "magic"), st("marked", 4, {"dmg_taken_mult": 1.3})],
    "fiala_morte":        [dmg(30, "magic"), dot("poison", 4, 8)],
    "fiala_orrore":       [dmg(5,  "magic", aoe=1), st("atk_down", 3, {"atk_mult": 0.6})],
    "fiala_oblio":        [dmg(3,  "magic"), st("slow", 3)],
    # ── status AoE bombe ────────────────────────────────────────
    "bomba_brace":        [dmg(6,  "magic", aoe=1), dot("burn", 4, 3)],
    "bomba_gelo":         [dmg(6,  "magic", aoe=1), st("slow", 3)],
    "bomba_putrida":      [dmg(5,  "magic", aoe=1), dot("poison", 4, 3)],
    "bomba_sonora":       [dmg(4,  "physical", aoe=2), st("stun", 1)],
    "bomba_fumo":         [dmg(3,  "physical", aoe=1), st("atk_down", 4, {"atk_mult": 0.6})],
    "bomba_caos":         [dmg(20, "magic", aoe=2), dot("burn", 3, 4)],
}


def main():
    if not ROOT.exists():
        print(f"ERROR: {ROOT} not found"); return 1
    total = 0
    for jp in sorted(ROOT.glob("*.json")):
        data = json.load(open(jp, encoding="utf-8"))
        iid = data.get("id", jp.stem)
        if iid not in DESIGN:
            print(f"  SKIP {iid} (nessun design)"); continue
        data["throw"] = {"range": THROW_RANGE, "effects": DESIGN[iid]}
        with open(jp, "w", encoding="utf-8") as f:
            json.dump(data, f, indent=2, ensure_ascii=False); f.write("\n")
        total += 1
        print(f"  ok {iid}")
    print(f"\nDone. {total} throwable aggiornati.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
