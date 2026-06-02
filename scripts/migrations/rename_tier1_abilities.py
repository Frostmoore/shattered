#!/usr/bin/env python3
# Rinomina i `name` e `desc` degli stub generati per le 8 T1 evolutions
# del contadino (escluso il guerriero, gia` fatto). Lascia gli altri tier
# stub finche` non vengono progettati in M5-M8.

import json
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]

# Mapping classe -> [(file_suffix, name, desc), ...]
TIER1_RENAMES: dict = {
    "alchimista": [
        ("ability_1",      "Boccetta Acida",     "Lancia una boccetta che corrode l'armatura nemica."),
        ("ability_1_plus", "Boccetta Corrosiva", "Boccetta acida con range esteso."),
        ("ability_2",      "Distillato Rinvigorente", "Sorso di tonico: +20% ATK per 3 turni."),
        ("ability_2_plus", "Elisir Potente",     "Distillato piu` denso, dura piu` a lungo."),
        ("ability_3",      "Vapore Tossico",     "Sbuffa un vapore acido in direzione."),
        ("ability_3_plus", "Nube Velenosa",      "Vapore con range esteso, applica veleno."),
        ("ultimate_plus",  "Combustione Alchemica", "Esplosione alchemica potenziata."),
        ("buff_b",         "Apprendista Speziale", "Conoscenza dei composti: +1 INT effettivo."),
    ],
    "barbaro": [
        ("ability_1",      "Fendente Brutale",   "Colpo con tutta la forza, ATK x1.4."),
        ("ability_1_plus", "Fendente Devastante", "Fendente con range esteso."),
        ("ability_2",      "Ira Crescente",      "Si infiamma: +30% ATK per 3 turni."),
        ("ability_2_plus", "Ira Indomabile",     "Bonus rabbia esteso e piu` potente."),
        ("ability_3",      "Carica Selvaggia",   "Sfodera la furia in direzione."),
        ("ability_3_plus", "Carica Sanguinaria", "Carica con sanguinamento al bersaglio."),
        ("ultimate_plus",  "Furia Primordiale",  "Furia dilagante, danni accresciuti."),
        ("buff_b",         "Pelle d'Orso",       "Resistenza fisica naturale: +1 DEF effettivo."),
    ],
    "bardo": [
        ("ability_1",      "Stilettata",         "Affondo veloce di pugnale."),
        ("ability_1_plus", "Stilettata Precisa", "Stilettata con range esteso."),
        ("ability_2",      "Inno di Coraggio",   "Si esalta cantando: +20% ATK per 3 turni."),
        ("ability_2_plus", "Inno Epico",         "Inno piu` potente e duraturo."),
        ("ability_3",      "Canto Cacofonico",   "Onda sonora che disturba il nemico."),
        ("ability_3_plus", "Canto Stridente",    "Cacofonia con range esteso."),
        ("ultimate_plus",  "Concerto Devastante", "Ultimate musicale potenziata."),
        ("buff_b",         "Eloquenza Magica",   "Carisma+pratica: +1 WIL effettivo."),
    ],
    "druido": [
        ("ability_1",      "Rovi Crescenti",     "Rovi spuntano verso il nemico."),
        ("ability_1_plus", "Rovi Spinosi",       "Rovi con range esteso."),
        ("ability_2",      "Pelle di Corteccia", "Indurisce la pelle: +20% ATK per 3 turni."),
        ("ability_2_plus", "Pelle d'Albero",     "Bonus difensivo esteso."),
        ("ability_3",      "Spina Velenosa",     "Lancia una spina avvelenata."),
        ("ability_3_plus", "Dardo Naturale",     "Spina con range esteso."),
        ("ultimate_plus",  "Ira della Foresta",  "Ultimate naturale potenziata."),
        ("buff_b",         "Comunione Naturale", "Affinita` con la natura: +1 VIT effettivo."),
    ],
    "ladro": [
        ("ability_1",      "Pugnalata",          "Affondo di pugnale, ATK x1.3."),
        ("ability_1_plus", "Pugnalata Mortale",  "Pugnalata con range esteso e sanguinamento."),
        ("ability_2",      "Furtivita`",         "Si nasconde: +25% ATK per 3 turni (sorpresa)."),
        ("ability_2_plus", "Ombra Densa",        "Furtivita` piu` potente."),
        ("ability_3",      "Calci Sleali",       "Calcio nelle parti molli."),
        ("ability_3_plus", "Disarmo Brutale",    "Calci che disarmano il nemico."),
        ("ultimate_plus",  "Esecuzione Silente", "Ultimate furtiva potenziata."),
        ("buff_b",         "Mani Veloci",        "Riflessi sopraffini: +1 DEX effettivo."),
    ],
    "mago": [
        ("ability_1",      "Saetta Arcana",      "Lancia una scarica magica."),
        ("ability_1_plus", "Saetta Sferica",     "Saetta con range esteso."),
        ("ability_2",      "Scudo Arcano",       "Barriera magica: +20% ATK per 3 turni."),
        ("ability_2_plus", "Scudo Stellare",     "Scudo piu` resistente."),
        ("ability_3",      "Sfera Caotica",      "Sfera di energia magica in area."),
        ("ability_3_plus", "Sfera Devastante",   "Sfera con area piu` ampia."),
        ("ultimate_plus",  "Catastrofe Arcana",  "Ultimate arcano amplificato."),
        ("buff_b",         "Memoria Antica",     "Saggezza arcana: +1 INT effettivo."),
    ],
    "monaco": [
        ("ability_1",      "Colpo Veloce",       "Pugno fulmineo, basso ATK ma cooldown corto."),
        ("ability_1_plus", "Colpo del Vento",    "Colpo veloce con range esteso."),
        ("ability_2",      "Postura del Vento",  "Concentrazione marziale: +20% ATK per 3 turni."),
        ("ability_2_plus", "Postura della Roccia", "Postura piu` solida e duratura."),
        ("ability_3",      "Pugno Spirituale",   "Colpo che canalizza energia interna."),
        ("ability_3_plus", "Pugno Celeste",      "Pugno spirituale potenziato."),
        ("ultimate_plus",  "Esplosione del Chi", "Ultimate marziale amplificata."),
        ("buff_b",         "Centratura",         "Disciplina del corpo: +1 WIL effettivo."),
    ],
    "ranger": [
        ("ability_1",      "Tiro Mirato",        "Freccia che colpisce nemico distante."),
        ("ability_1_plus", "Tiro Perforante",    "Tiro mirato a range esteso."),
        ("ability_2",      "Concentrazione",     "Mira fissa: +25% ATK per 3 turni."),
        ("ability_2_plus", "Concentrazione Letale", "Mira piu` potente."),
        ("ability_3",      "Volata di Frecce",   "Sequenza di tiri a raffica."),
        ("ability_3_plus", "Pioggia di Frecce",  "Raffica con range esteso."),
        ("ultimate_plus",  "Sussurro del Falco", "Ultimate del cacciatore."),
        ("buff_b",         "Occhi del Falco",    "Vista sopraffina: +1 DEX effettivo."),
    ],
}


def update_file(class_id: str, suffix: str, new_name: str, new_desc: str) -> bool:
    # Path candidate: ability vs buff (buff_b)
    candidates = [
        REPO / "data" / "abilities" / class_id / f"{class_id}_{suffix}.json",
        REPO / "data" / "buffs"     / class_id / f"{class_id}_{suffix}.json",
    ]
    for path in candidates:
        if path.exists():
            with path.open("r", encoding="utf-8") as f:
                data = json.load(f)
            data["name"] = new_name
            data["desc"] = new_desc
            with path.open("w", encoding="utf-8") as f:
                json.dump(data, f, indent=2, ensure_ascii=False)
                f.write("\n")
            return True
    print(f"  WARN: missing {class_id}_{suffix}.json")
    return False


def main() -> int:
    total = 0
    for class_id, entries in TIER1_RENAMES.items():
        print(f"== {class_id} ==")
        for suffix, name, desc in entries:
            if update_file(class_id, suffix, name, desc):
                total += 1
                print(f"  ok: {class_id}_{suffix}  ->  {name}")
    print(f"\nDone. Renamed {total} files.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
