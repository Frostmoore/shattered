#!/usr/bin/env python3
# CI validator del sistema abilità v5 (§17 plan_magic_system.md).
#
# Controlli strutturali (NO valutazione formule — quella è GDScript-side):
#   - ogni ability/buff ha i campi obbligatori
#   - slot_type/unlock_level coerenti (normal 1/2/4/7/8/9, ultimate 5/10, buff 3/6)
#   - archetype, category, stacking_policy, cooldown.tick_policy validi
#   - upgrade_of punta a id esistente nella stessa owner_class
#   - ogni classe ha 8 abilità + 2 buff (coverage)
#   - reachability: ogni classe tier<5 raggiunge T5 via evolves_to
#
# Exit code 0 = OK, 1 = errori trovati. Pensato per pre-commit / CI.
#
# Uso:  python tools/validate_ability_system.py [--strict]
#   --strict: i warning di coverage diventano errori (exit 1).

import json
import sys
from pathlib import Path

REPO          = Path(__file__).resolve().parents[1]
CLASSES_DIR   = REPO / "data" / "classes"
ABILITIES_DIR = REPO / "data" / "abilities"
BUFFS_DIR     = REPO / "data" / "buffs"

VALID_ARCHETYPES = {
    "directional_damage", "single_target_spell", "aoe_damage", "self_buff",
    "enemy_debuff", "dash_attack", "ranged_projectile", "heal_self",
    "heal_target", "summon_minion", "transform_form", "trap_place",
    "reveal_area", "execute_low_hp", "lifesteal_hit", "counter_stance",
    "movement_utility", "charge_resource", "chain_damage",
    "direction_dash_dmg", "random_chaos",
}
VALID_CATEGORIES        = {"DMG", "MOB", "CTRL", "SUS", "UTIL", "TRA", "RES"}
VALID_SLOT_TYPES        = {"normal", "ultimate"}
VALID_TARGETS           = {"self", "direction", "tile", "ally", "enemy", "menu", "aoe", "none"}
VALID_COST_KEYS         = {"stamina", "mp", "hp", "charges"}
VALID_COOLDOWN_TYPES    = {"none", "turns", "per_combat", "per_floor", "per_dungeon", "per_run"}
VALID_TICK_POLICIES     = {"always", "combat_only", "danger_only", "manual_reset"}
VALID_IMPL_STATUS       = {"implemented", "planned"}
VALID_STACKING_POLICIES = {"additive", "highest_only", "multiplicative_limited", "unique", "independent_proc"}

NORMAL_LEVELS   = {1, 2, 4, 7, 8, 9}
ULTIMATE_LEVELS = {5, 10}
BUFF_LEVELS     = {3, 6}
UPGRADE_LEVELS  = {7, 8, 9, 10}

EXPECTED_ABILITIES_PER_CLASS = 8
EXPECTED_BUFFS_PER_CLASS     = 2

errors:   list = []
warnings: list = []


def load_json(path: Path) -> dict:
    with path.open("r", encoding="utf-8-sig") as f:
        return json.load(f)


def err(msg: str) -> None:
    errors.append(msg)


def warn(msg: str) -> None:
    warnings.append(msg)


def validate_ability(d: dict, path: str) -> None:
    p = f"[{path}] "
    for field in ("id", "schema_version", "content_version", "owner_class",
                  "name", "desc", "archetype", "slot_type", "unlock_level",
                  "category", "target", "cost", "cooldown", "effects",
                  "implementation"):
        if field not in d:
            err(p + f"campo mancante: {field}")

    if d.get("archetype") not in VALID_ARCHETYPES:
        err(p + f"archetype invalido: {d.get('archetype')}")
    if d.get("category") not in VALID_CATEGORIES:
        err(p + f"category invalida: {d.get('category')}")
    if d.get("target") not in VALID_TARGETS:
        err(p + f"target invalido: {d.get('target')}")

    slot = d.get("slot_type")
    ul   = d.get("unlock_level")
    if slot not in VALID_SLOT_TYPES:
        err(p + f"slot_type invalido: {slot}")
    elif slot == "normal" and ul not in NORMAL_LEVELS:
        err(p + f"normal a unlock_level {ul} (atteso 1/2/4/7/8/9)")
    elif slot == "ultimate" and ul not in ULTIMATE_LEVELS:
        err(p + f"ultimate a unlock_level {ul} (atteso 5/10)")

    if d.get("upgrade_of"):
        if ul not in UPGRADE_LEVELS:
            err(p + f"upgrade_of presente ma unlock_level {ul} (atteso 7/8/9/10)")

    cost = d.get("cost", {})
    if isinstance(cost, dict):
        for k in cost:
            if k not in VALID_COST_KEYS:
                err(p + f"cost chiave invalida: {k}")
    cd = d.get("cooldown", {})
    if isinstance(cd, dict):
        if cd.get("type") not in VALID_COOLDOWN_TYPES:
            err(p + f"cooldown.type invalido: {cd.get('type')}")
        if cd.get("type") == "turns" and cd.get("tick_policy") not in VALID_TICK_POLICIES:
            err(p + f"cooldown.tick_policy invalido: {cd.get('tick_policy')}")

    impl = d.get("implementation", {})
    if not isinstance(impl, dict) or impl.get("status") not in VALID_IMPL_STATUS:
        err(p + f"implementation.status invalido")


def validate_buff(d: dict, path: str) -> None:
    p = f"[{path}] "
    required = ["id", "schema_version", "content_version", "owner_class",
                "name", "desc", "archetype", "unlock_level", "category",
                "stack_group", "stacking_policy", "priority", "implementation"]
    # [M10] `effects` opzionale se il buff usa un `handler` (custom hook).
    if not d.get("handler"):
        required.append("effects")
    for field in required:
        if field not in d:
            err(p + f"campo mancante: {field}")
    if d.get("archetype") not in VALID_ARCHETYPES:
        err(p + f"archetype invalido: {d.get('archetype')}")
    if d.get("category") not in VALID_CATEGORIES:
        err(p + f"category invalida: {d.get('category')}")
    if d.get("unlock_level") not in BUFF_LEVELS:
        err(p + f"buff a unlock_level {d.get('unlock_level')} (atteso 3/6)")
    if d.get("stacking_policy") not in VALID_STACKING_POLICIES:
        err(p + f"stacking_policy invalida: {d.get('stacking_policy')}")
    if d.get("stacking_policy") == "multiplicative_limited" and "max_multiplier" not in d:
        err(p + "multiplicative_limited richiede max_multiplier")


def main() -> int:
    strict = "--strict" in sys.argv

    # Carica classi.
    classes: dict = {}
    for tier_dir in sorted(CLASSES_DIR.glob("tier*")):
        for jp in sorted(tier_dir.glob("*.json")):
            try:
                classes[jp.stem] = load_json(jp)
            except Exception as e:
                err(f"[{jp}] JSON invalido: {e}")

    # Carica + valida abilità.
    abilities: dict = {}            # id -> data
    ability_by_class: dict = {}     # owner_class -> [id]
    for class_dir in sorted(ABILITIES_DIR.glob("*")):
        if not class_dir.is_dir():
            continue
        for jp in sorted(class_dir.glob("*.json")):
            try:
                d = load_json(jp)
            except Exception as e:
                err(f"[{jp}] JSON invalido: {e}")
                continue
            if d.get("kind") != "ability":
                continue
            rel = f"abilities/{class_dir.name}/{jp.name}"
            validate_ability(d, rel)
            aid = d.get("id", "")
            if aid in abilities:
                err(f"[{rel}] id duplicato: {aid}")
            abilities[aid] = d
            ability_by_class.setdefault(d.get("owner_class", ""), []).append(aid)

    # upgrade_of cross-check.
    for aid, d in abilities.items():
        uo = d.get("upgrade_of")
        if uo:
            if uo not in abilities:
                err(f"[{aid}] upgrade_of '{uo}' inesistente")
            elif abilities[uo].get("owner_class") != d.get("owner_class"):
                err(f"[{aid}] upgrade_of '{uo}' di owner_class diverso")

    # Carica + valida buff.
    buff_by_class: dict = {}
    seen_buffs: set = set()
    stackgroup_policy: dict = {}    # stack_group -> stacking_policy (coerenza)
    for class_dir in sorted(BUFFS_DIR.glob("*")):
        if not class_dir.is_dir():
            continue
        for jp in sorted(class_dir.glob("*.json")):
            try:
                d = load_json(jp)
            except Exception as e:
                err(f"[{jp}] JSON invalido: {e}")
                continue
            if d.get("kind") != "buff":
                continue
            rel = f"buffs/{class_dir.name}/{jp.name}"
            validate_buff(d, rel)
            bid = d.get("id", "")
            if bid in seen_buffs:
                err(f"[{rel}] id duplicato: {bid}")
            seen_buffs.add(bid)
            buff_by_class.setdefault(d.get("owner_class", ""), []).append(bid)
            # [M10] Coerenza policy per stack_group: tutti i buff di uno stesso
            # gruppo DEVONO dichiarare la stessa stacking_policy (BuffRuntime
            # assume una sola policy per gruppo quando aggrega).
            sg = d.get("stack_group", "")
            pol = d.get("stacking_policy", "")
            if sg:
                prev = stackgroup_policy.get(sg)
                if prev is None:
                    stackgroup_policy[sg] = pol
                elif prev != pol:
                    err(f"[{rel}] stack_group '{sg}' ha policy incoerente "
                        f"('{pol}' vs '{prev}')")

    # Coverage: 8 abilità + 2 buff per classe.
    for cid in classes:
        ab = len(ability_by_class.get(cid, []))
        bf = len(buff_by_class.get(cid, []))
        if ab != EXPECTED_ABILITIES_PER_CLASS:
            warn(f"Classe '{cid}': {ab} abilità (attese {EXPECTED_ABILITIES_PER_CLASS})")
        if bf != EXPECTED_BUFFS_PER_CLASS:
            warn(f"Classe '{cid}': {bf} buff (attesi {EXPECTED_BUFFS_PER_CLASS})")

    # Reachability T5.
    memo: dict = {}

    def reaches_t5(cid: str) -> bool:
        if cid in memo:
            return memo[cid]
        d = classes.get(cid, {})
        if int(d.get("tier", 0)) >= 5:
            memo[cid] = True
            return True
        memo[cid] = False
        for t in d.get("evolves_to", []):
            if t in classes and reaches_t5(t):
                memo[cid] = True
                return True
        return False

    for cid, d in classes.items():
        if int(d.get("tier", 0)) < 5 and not reaches_t5(cid):
            warn(f"Classe '{cid}' (T{d.get('tier')}) è dead-end: non raggiunge T5")

    # Report.
    print(f"Classi: {len(classes)} | Abilità: {len(abilities)} | Buff: {len(seen_buffs)}")
    for w in warnings:
        print(f"  WARN: {w}")
    for e in errors:
        print(f"  ERROR: {e}")

    if errors or (strict and warnings):
        print(f"\nFAIL: {len(errors)} errori, {len(warnings)} warning")
        return 1
    print(f"\nOK: 0 errori, {len(warnings)} warning")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
