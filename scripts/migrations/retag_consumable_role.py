#!/usr/bin/env python3
# Retag bulk del campo `consumable_role` sui consumabili esistenti:
#   recupero/*  -> healing   (pozioni, elisir, unguenti, bende)
#   throwable/* -> offensive (bombe, fiale, granate)
#   scrolls/*   -> offensive (per le pergamene di danno) o other
#   buff/*, cibo/*, materiali/*, keys/*, poison/*, rune/* -> lasciato come "other"
#
# Mantiene gli altri campi invariati e preserva file già taggati.

import json
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
ROOT = REPO / "data" / "items" / "consumables"

# Mapping directory -> role default per i file SENZA `consumable_role`
DIR_ROLE: dict = {
    "recupero":   "healing",
    "throwable":  "offensive",
}

# Pergamene "offensive": tutte tranne le utility puramente neutre.
# Per ora, marcatura conservativa: solo quelle chiaramente damage.
SCROLLS_OFFENSIVE: set = {
    "pergamena_fulmine",
    "pergamena_terrore",
    "pergamena_vuoto",
    "pergamena_muro_fuoco",
    "pergamena_confusione",
    "pergamena_maledizione",
    "pergamena_oblio",
}


def process(path: Path, role: str) -> bool:
    with path.open("r", encoding="utf-8") as f:
        data = json.load(f)
    if "consumable_role" in data:
        return False    # gia` taggato
    if data.get("item_category", "") != "consumable":
        return False
    # Inserisci consumable_role dopo item_subtype (preferenza estetica).
    new_data: dict = {}
    for k, v in data.items():
        new_data[k] = v
        if k == "item_subtype":
            new_data["consumable_role"] = role
    if "consumable_role" not in new_data:
        new_data["consumable_role"] = role
    with path.open("w", encoding="utf-8") as f:
        json.dump(new_data, f, indent=2, ensure_ascii=False)
        f.write("\n")
    return True


def main() -> int:
    if not ROOT.exists():
        print(f"ERROR: {ROOT} not found")
        return 1
    total: dict = {"healing": 0, "offensive": 0, "skipped": 0}

    for sub, role in DIR_ROLE.items():
        d = ROOT / sub
        if not d.exists():
            continue
        for f in d.glob("*.json"):
            if process(f, role):
                total[role] += 1
            else:
                total["skipped"] += 1

    # Scrolls: solo offensive whitelisted.
    scrolls_dir = ROOT / "scrolls"
    if scrolls_dir.exists():
        for f in scrolls_dir.glob("*.json"):
            if f.stem in SCROLLS_OFFENSIVE:
                if process(f, "offensive"):
                    total["offensive"] += 1
                else:
                    total["skipped"] += 1

    print(f"Done. healing={total['healing']}, offensive={total['offensive']}, skipped={total['skipped']}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
