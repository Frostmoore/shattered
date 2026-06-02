#!/usr/bin/env python3
# Rinomina i `name` e `desc` degli stub generati per contadino e guerriero
# (le due classi visibili al new game / prima evoluzione). Le altre 58
# classi restano con nomi stub finché non sono progettate in M5-M8.

import json
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]

RENAMES: dict = {
    # contadino — T0
    "data/abilities/contadino/contadino_ability_1.json":      ("Vangata",          "Un fendente d'urgenza con l'attrezzo da lavoro."),
    "data/abilities/contadino/contadino_ability_1_plus.json": ("Vangata Sicura",   "Vangata con maggior portata grazie alla pratica."),
    "data/abilities/contadino/contadino_ability_2.json":      ("Lavoro Duro",      "Stringe i denti: +20% ATK per 3 turni."),
    "data/abilities/contadino/contadino_ability_2_plus.json": ("Lavoro Duro Esperto", "Bonus ATK esteso e più potente."),
    "data/abilities/contadino/contadino_ability_3.json":      ("Sgambetto",        "Spinta laterale che fa inciampare il nemico."),
    "data/abilities/contadino/contadino_ability_3_plus.json": ("Sgambetto Cattivo", "Sgambetto che applica stordimento breve."),
    "data/abilities/contadino/contadino_shovel_smack_plus.json": ("Manico di Vanga Letale", "Colpo di vanga che stordisce più a lungo."),
    "data/buffs/contadino/contadino_buff_b.json":             ("Tempra Contadina", "Resistenza naturale ai colpi: +5 HP max."),

    # guerriero — T1
    "data/abilities/guerriero/guerriero_ability_1.json":      ("Affondo",          "Colpo concentrato in una direzione, ATK ×1.2."),
    "data/abilities/guerriero/guerriero_ability_1_plus.json": ("Affondo Veloce",   "Affondo con range esteso e cooldown ridotto."),
    "data/abilities/guerriero/guerriero_ability_2.json":      ("Postura Difensiva","Stringe la guardia: +25% ATK per 3 turni."),
    "data/abilities/guerriero/guerriero_ability_2_plus.json": ("Postura Marziale", "Bonus ATK più potente."),
    "data/abilities/guerriero/guerriero_ability_3.json":      ("Spallata",         "Carica con la spalla: danno fisico aumentato."),
    "data/abilities/guerriero/guerriero_ability_3_plus.json": ("Spallata Pesante", "Spallata con range esteso."),
    "data/abilities/guerriero/warrior_charge_plus.json":      ("Carica Inarrestabile", "Carica più lunga e potente."),
    "data/buffs/guerriero/guerriero_buff_b.json":             ("Resilienza",       "Recupero in combat: +5 HP max."),
}


def main() -> int:
    n = 0
    for rel, (new_name, new_desc) in RENAMES.items():
        path = REPO / rel
        if not path.exists():
            print(f"skip (missing): {rel}")
            continue
        with path.open("r", encoding="utf-8") as f:
            data = json.load(f)
        data["name"] = new_name
        data["desc"] = new_desc
        with path.open("w", encoding="utf-8") as f:
            json.dump(data, f, indent=2, ensure_ascii=False)
            f.write("\n")
        n += 1
        print(f"ok: {rel}  ->  {new_name}")
    print(f"\nDone. Renamed {n} files.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
