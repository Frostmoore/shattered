#!/usr/bin/env python3
# M4.6 — Migrazione 60 classi 17a-e → 10 entries v5 per classe.
#
# Per ogni classe in `data/classes/*/<class>.json`, genera:
#   data/abilities/<class>/<class>_ability_1.json    (Lv 1, normal)
#   data/abilities/<class>/<class>_ability_2.json    (Lv 2, normal)
#   data/buffs/<class>/<class>_buff_a.json           (Lv 3, da passive 17a-e)
#   data/abilities/<class>/<class>_ability_3.json    (Lv 4, normal)
#   data/abilities/<class>/<class>_ultimate.json     (Lv 5, da active 17a-e)
#   data/buffs/<class>/<class>_buff_b.json           (Lv 6, stub additional)
#   data/abilities/<class>/<class>_ability_1_plus.json (Lv 7, upgrade)
#   data/abilities/<class>/<class>_ability_2_plus.json (Lv 8, upgrade)
#   data/abilities/<class>/<class>_ability_3_plus.json (Lv 9, upgrade)
#   data/abilities/<class>/<class>_ultimate_plus.json  (Lv 10, upgrade)
#
# Tutti gli stub hanno implementation.status="planned" e effects minimi
# coerenti col validatore. Il bilanciamento finale è M5-M8.
#
# Skippa file già esistenti (preserve manual edits like warrior_lunge).

import json
import os
import sys
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[2]
CLASSES_DIR  = REPO_ROOT / "data" / "classes"
ABILITIES_DIR = REPO_ROOT / "data" / "abilities"
BUFFS_DIR    = REPO_ROOT / "data" / "buffs"

SCHEMA_VERSION  = 1
CONTENT_VERSION = 1


def melee_template():
    return {
        "ability_1": {
            "archetype": "directional_damage",
            "target":    "direction",
            "cost":      {"stamina": 3},
            "cooldown":  {"type": "turns", "value": 2, "tick_policy": "danger_only"},
            "range":     {"formula": "1"},
            "effects": [
                {"type": "damage", "formula": "attack * 1.2", "damage_type": "physical"}
            ],
        },
        "ability_2": {
            "archetype": "self_buff",
            "target":    "self",
            "cost":      {"stamina": 3},
            "cooldown":  {"type": "turns", "value": 5, "tick_policy": "danger_only"},
            "effects": [
                {"type": "buff_self", "stat": "atk", "mult": 1.2, "duration": 3}
            ],
        },
        "ability_3": {
            "archetype": "directional_damage",
            "target":    "direction",
            "cost":      {"stamina": 4},
            "cooldown":  {"type": "turns", "value": 4, "tick_policy": "danger_only"},
            "range":     {"formula": "2"},
            "effects": [
                {"type": "damage", "formula": "attack * 1.5", "damage_type": "physical"}
            ],
        },
    }


def ranged_template():
    return {
        "ability_1": {
            "archetype": "ranged_projectile",
            "target":    "enemy",
            "cost":      {"stamina": 3},
            "cooldown":  {"type": "turns", "value": 2, "tick_policy": "danger_only"},
            "range":     {"formula": "5"},
            "effects": [
                {"type": "damage", "formula": "attack * 1.2", "damage_type": "physical"}
            ],
        },
        "ability_2": {
            "archetype": "self_buff",
            "target":    "self",
            "cost":      {"stamina": 3},
            "cooldown":  {"type": "turns", "value": 5, "tick_policy": "danger_only"},
            "effects": [
                {"type": "buff_self", "stat": "atk", "mult": 1.25, "duration": 3}
            ],
        },
        "ability_3": {
            "archetype": "ranged_projectile",
            "target":    "enemy",
            "cost":      {"stamina": 4},
            "cooldown":  {"type": "turns", "value": 4, "tick_policy": "danger_only"},
            "range":     {"formula": "6"},
            "effects": [
                {"type": "damage", "formula": "attack * 1.6", "damage_type": "physical"}
            ],
        },
    }


def caster_template():
    return {
        "ability_1": {
            "archetype": "single_target_spell",
            "target":    "enemy",
            "cost":      {"mp": 4},
            "cooldown":  {"type": "turns", "value": 2, "tick_policy": "danger_only"},
            "range":     {"formula": "5"},
            "effects": [
                {"type": "damage", "formula": "intelligence * 1.5", "damage_type": "magic"}
            ],
        },
        "ability_2": {
            "archetype": "self_buff",
            "target":    "self",
            "cost":      {"mp": 4},
            "cooldown":  {"type": "turns", "value": 5, "tick_policy": "danger_only"},
            "effects": [
                {"type": "buff_self", "stat": "atk", "mult": 1.2, "duration": 3}
            ],
        },
        "ability_3": {
            "archetype": "aoe_damage",
            "target":    "tile",
            "cost":      {"mp": 6},
            "cooldown":  {"type": "turns", "value": 4, "tick_policy": "danger_only"},
            "range":     {"formula": "4"},
            "effects": [
                {"type": "damage", "formula": "intelligence * 2", "damage_type": "magic"}
            ],
        },
    }


def template_for(combat_type: str) -> dict:
    if combat_type in ("magic", "caster", "psy"):
        return caster_template()
    if combat_type in ("ranged", "marksman"):
        return ranged_template()
    return melee_template()


def make_ability(class_id: str, idx: int, unlock_level: int, slot_type: str,
                 tpl_part: dict, upgrade_of: str | None = None, name: str | None = None) -> dict:
    ability_id = f"{class_id}_ability_{idx}" if not upgrade_of else upgrade_of + "_plus"
    if slot_type == "ultimate":
        ability_id = f"{class_id}_ultimate" if not upgrade_of else f"{class_id}_ultimate_plus"
    ability_name = name or f"{class_id.replace('_', ' ').title()} Ability {idx}"
    if slot_type == "ultimate":
        ability_name = name or f"{class_id.replace('_', ' ').title()} Ultimate"
    desc = "Da bilanciare (stub generato da migration M4.6)."

    out: dict = {
        "id":              ability_id,
        "schema_version":  SCHEMA_VERSION,
        "content_version": CONTENT_VERSION,
        "owner_class":     class_id,
        "archetype":       tpl_part.get("archetype", "directional_damage"),
        "kind":            "ability",
        "slot_type":       slot_type,
        "unlock_level":    unlock_level,
        "upgrade_of":      upgrade_of,
        "name":            ability_name,
        "desc":            desc,
        "category":        "DMG",
        "target":          tpl_part.get("target", "enemy"),
        "cost":            tpl_part.get("cost", {"stamina": 3}),
        "cooldown":        tpl_part.get("cooldown", {"type": "turns", "value": 3, "tick_policy": "danger_only"}),
        "effects":         tpl_part.get("effects", []),
        "implementation":  {"status": "planned"},
    }
    if "range" in tpl_part:
        out["range"] = tpl_part["range"]
    return out


def make_buff_a_from_passive(class_id: str, passive: dict) -> dict:
    pid = passive.get("id", f"{class_id}_buff_a")
    return {
        "id":              pid,
        "schema_version":  SCHEMA_VERSION,
        "content_version": CONTENT_VERSION,
        "owner_class":     class_id,
        "archetype":       "execute_low_hp",
        "kind":            "buff",
        "unlock_level":    3,
        "name":            passive.get("name", "Passiva"),
        "desc":            passive.get("desc", "Da bilanciare (stub M4.6)."),
        "category":        passive.get("category", "DMG"),
        "stack_group":     f"{class_id}_passive",
        "stacking_policy": "unique",
        "priority":        10,
        "effects": [
            {
                "type": "conditional_modifier",
                "condition": "1",
                "modifier": {}
            }
        ],
        "implementation":  {"status": "planned"},
    }


def make_buff_b(class_id: str) -> dict:
    return {
        "id":              f"{class_id}_buff_b",
        "schema_version":  SCHEMA_VERSION,
        "content_version": CONTENT_VERSION,
        "owner_class":     class_id,
        "archetype":       "self_buff",
        "kind":            "buff",
        "unlock_level":    6,
        "name":            f"{class_id.replace('_', ' ').title()} Buff B",
        "desc":            "Da bilanciare (stub generato da migration M4.6).",
        "category":        "SUS",
        "stack_group":     f"{class_id}_buff_b",
        "stacking_policy": "unique",
        "priority":        10,
        "effects": [
            {
                "type": "conditional_modifier",
                "condition": "1",
                "modifier": {}
            }
        ],
        "implementation":  {"status": "planned"},
    }


def make_ultimate_from_active(class_id: str, active: dict, combat_type: str) -> dict:
    aid = active.get("id", f"{class_id}_ultimate")
    target  = active.get("target", "self")
    cost    = active.get("cost", {})
    cd_raw  = active.get("cooldown", {"type": "per_combat", "value": 1})
    cd: dict = dict(cd_raw)
    # tick_policy: per turns aggiungiamo "danger_only" come default piano.
    if cd.get("type") == "turns" and "tick_policy" not in cd:
        cd["tick_policy"] = "danger_only"

    dmg_formula = "intelligence * 2.5" if combat_type in ("magic", "caster") else "attack * 2"
    dtype       = "magic" if combat_type in ("magic", "caster") else "physical"

    effects: list = [
        {"type": "damage", "formula": dmg_formula, "damage_type": dtype}
    ]
    return {
        "id":              aid,
        "schema_version":  SCHEMA_VERSION,
        "content_version": CONTENT_VERSION,
        "owner_class":     class_id,
        "archetype":       "dash_attack" if target == "direction" else "single_target_spell",
        "kind":            "ability",
        "slot_type":       "ultimate",
        "unlock_level":    5,
        "upgrade_of":      None,
        "name":            active.get("name", "Ultimate"),
        "desc":            active.get("desc", "Da bilanciare (stub M4.6)."),
        "category":        active.get("category", "DMG"),
        "target":          target,
        "cost":            cost,
        "cooldown":        cd,
        "effects":         effects,
        "implementation":  {"status": "planned"},
    }


def make_upgrade(base: dict, plus_level: int) -> dict:
    upgrade_id = base["id"] + "_plus"
    upgraded   = dict(base)
    upgraded["id"]           = upgrade_id
    upgraded["unlock_level"] = plus_level
    upgraded["upgrade_of"]   = base["id"]
    upgraded["name"]         = base["name"] + "+"
    upgraded["desc"]         = base["desc"] + " (potenziata)"
    # Range/damage migliorati di un 20% indicativo.
    if "range" in upgraded and isinstance(upgraded["range"], dict):
        rng_old = upgraded["range"].get("formula", "1")
        # Non parsiamo formule: aggiungiamo "+1" come incremento testuale.
        upgraded["range"] = {"formula": f"({rng_old}) + 1"}
    upgraded["effects"] = [dict(e) for e in base.get("effects", [])]
    upgraded["implementation"] = {"status": "planned"}
    return upgraded


def write_json(path: Path, data: dict) -> bool:
    """Scrive solo se il file NON esiste già (preserve manual edits)."""
    if path.exists():
        return False
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("w", encoding="utf-8") as f:
        json.dump(data, f, indent=2, ensure_ascii=False)
        f.write("\n")
    return True


def process_class(class_path: Path) -> dict:
    with class_path.open("r", encoding="utf-8-sig") as f:
        cdata = json.load(f)

    class_id     = cdata.get("id", "")
    combat_type  = cdata.get("combat_type", "melee")
    passive      = cdata.get("passive", {})
    active       = cdata.get("active", {})

    abil_dir = ABILITIES_DIR / class_id
    buff_dir = BUFFS_DIR / class_id

    stats = {"written": 0, "skipped": 0}
    tpl   = template_for(combat_type)

    # Ability 1, 2, 3.
    ab1 = make_ability(class_id, 1, 1, "normal", tpl["ability_1"])
    ab2 = make_ability(class_id, 2, 2, "normal", tpl["ability_2"])
    ab3 = make_ability(class_id, 3, 4, "normal", tpl["ability_3"])

    # Buff A da passive 17a-e, Buff B aggiuntivo.
    buff_a = make_buff_a_from_passive(class_id, passive)
    buff_b = make_buff_b(class_id)

    # Ultimate da active 17a-e.
    ult = make_ultimate_from_active(class_id, active, combat_type)

    # Upgrade.
    ab1p = make_upgrade(ab1, 7)
    ab2p = make_upgrade(ab2, 8)
    ab3p = make_upgrade(ab3, 9)
    ultp = make_upgrade(ult, 10)

    files: list = [
        (abil_dir / (ab1["id"]   + ".json"), ab1),
        (abil_dir / (ab2["id"]   + ".json"), ab2),
        (abil_dir / (ab3["id"]   + ".json"), ab3),
        (buff_dir / (buff_a["id"] + ".json"), buff_a),
        (buff_dir / (buff_b["id"] + ".json"), buff_b),
        (abil_dir / (ult["id"]   + ".json"), ult),
        (abil_dir / (ab1p["id"]  + ".json"), ab1p),
        (abil_dir / (ab2p["id"]  + ".json"), ab2p),
        (abil_dir / (ab3p["id"]  + ".json"), ab3p),
        (abil_dir / (ultp["id"]  + ".json"), ultp),
    ]

    for path, data in files:
        if write_json(path, data):
            stats["written"] += 1
        else:
            stats["skipped"] += 1
    return stats


def main() -> int:
    print(f"Repo root: {REPO_ROOT}")
    if not CLASSES_DIR.exists():
        print(f"ERROR: classes dir not found: {CLASSES_DIR}", file=sys.stderr)
        return 1
    total = {"classes": 0, "written": 0, "skipped": 0}
    for tier_dir in sorted(CLASSES_DIR.iterdir()):
        if not tier_dir.is_dir():
            continue
        for jpath in sorted(tier_dir.glob("*.json")):
            stats = process_class(jpath)
            total["classes"] += 1
            total["written"] += stats["written"]
            total["skipped"] += stats["skipped"]
    print(f"Done. classes={total['classes']}, written={total['written']}, skipped={total['skipped']}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
