#!/usr/bin/env python3
# Rinomina gli `_plus.json` degli ultimate per le 8 T1 (id dipende
# dall'`active` 17a-e originale).

import json
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]

ULT_RENAMES: dict = {
    "alchimista/alchemist_brew_plus.json":       ("Combustione Alchemica", "Esplosione alchemica potenziata."),
    "barbaro/barbarian_cleave_plus.json":        ("Furia Primordiale",     "Furia dilagante, danni accresciuti."),
    "bardo/bard_song_plus.json":                 ("Concerto Devastante",   "Ultimate musicale potenziata."),
    "druido/druid_shapeshift_plus.json":         ("Ira della Foresta",     "Ultimate naturale potenziata."),
    "ladro/rogue_veil_plus.json":                ("Esecuzione Silente",    "Ultimate furtiva potenziata."),
    "mago/mage_arcane_bolt_plus.json":           ("Catastrofe Arcana",     "Ultimate arcano amplificato."),
    "monaco/monk_flying_kick_plus.json":         ("Esplosione del Chi",    "Ultimate marziale amplificata."),
    "ranger/ranger_command_plus.json":           ("Sussurro del Falco",    "Ultimate del cacciatore."),
}


def main() -> int:
    total = 0
    base = REPO / "data" / "abilities"
    for rel, (name, desc) in ULT_RENAMES.items():
        path = base / rel
        if not path.exists():
            print(f"  WARN: missing {rel}")
            continue
        with path.open("r", encoding="utf-8") as f:
            data = json.load(f)
        data["name"] = name
        data["desc"] = desc
        with path.open("w", encoding="utf-8") as f:
            json.dump(data, f, indent=2, ensure_ascii=False)
            f.write("\n")
        total += 1
        print(f"ok: {rel}  ->  {name}")
    print(f"\nDone. Renamed {total} files.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
