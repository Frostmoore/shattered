class_name ClassValidator
extends RefCounted

const VALID_ATTRS := ["str", "dex", "int", "vit", "wil"]
const VALID_UNLOCK_TYPES := [
	"always", "level", "kills_total", "kills_boss", "dungeons_completed",
	"dungeons_completed_no_death", "deaths_total", "damage_dealt_total",
	"damage_taken_total", "scrolls_collected", "chests_opened", "quests_completed",
	"npcs_spoken", "consumables_used", "consumable_types_used", "items_collected_unique",
	"items_identified", "overworld_tiles", "overworld_zones_explored",
	"overworld_zones_visited", "dungeon_floors_total", "dungeon_floor_no_damage",
	"dungeon_rooms_explored", "dungeon_clear_no_death", "tiles_explored_total",
	"combat_wins_no_items", "equip_full_set", "stat_threshold", "dual_stat_threshold",
	"near_death_survived", "survived_at_1hp", "attacks_dodged_total",
	"damage_absorbed_total", "gold_accumulated", "boss_killed_no_damage",
	"boss_killed_no_items", "class_respec_count", "kills_enemy_type_all",
	"save_points_used", "enemies_seen_die", "all_classes_completed",
]

# [17a] Schema dual passive+active.
const VALID_CATEGORIES := ["DMG", "MOB", "CTRL", "SUS", "UTIL", "TRA", "RES"]
const VALID_COST_KEYS  := ["stamina", "mp", "hp", "charges"]
const VALID_COOLDOWN_TYPES := ["none", "per_combat", "per_floor", "per_run", "turns"]
const VALID_TARGETS := ["self", "direction", "tile", "ally", "enemy", "menu"]
const VALID_IMPL_STATUS := ["implemented", "planned"]

# [§17] Coverage attesa per classe v5: 8 abilità (3 normal + 1 ultimate + 4
# upgrade) + 2 buff = 10 unlock totali.
const EXPECTED_ABILITIES_PER_CLASS: int = 8
const EXPECTED_BUFFS_PER_CLASS:     int = 2


static func validate(classes: Dictionary) -> void:
	var errors: Array[String] = []
	var seen_ids: Dictionary  = {}

	for id: String in classes:
		var d: Dictionary  = classes[id]
		var prefix: String = "Classe '%s': " % id

		if seen_ids.has(id):
			errors.append(prefix + "id duplicato")
		seen_ids[id] = true

		_check_dict_keys(d, "growth",       errors, prefix)
		_check_dict_keys(d, "respec_bonus", errors, prefix)

		_validate_passive(d, errors, prefix)
		_validate_active(d, errors, prefix)

		var unlock: Variant = d.get("unlock", {})
		if unlock is Dictionary:
			var utype: String = str((unlock as Dictionary).get("type", ""))
			if utype not in VALID_UNLOCK_TYPES:
				errors.append(prefix + "unlock.type non valido: '%s'" % utype)

		# [16l] evolves_to: tutti gli id devono esistere; il tier deve essere
		# coerente (target tier == self.tier + 1, salvo T0 → T1 e T6 senza).
		var ev_raw: Variant = d.get("evolves_to", [])
		if ev_raw is Array:
			var self_tier: int = int(d.get("tier", 0))
			for target_v: Variant in (ev_raw as Array):
				var target_id: String = str(target_v)
				if not classes.has(target_id):
					errors.append(prefix + "evolves_to punta a id sconosciuto: '%s'" % target_id)
					continue
				var target_tier: int = int((classes[target_id] as Dictionary).get("tier", 0))
				if target_tier != self_tier + 1:
					errors.append(prefix + "evolves_to '%s' tier %d (atteso %d)" % [target_id, target_tier, self_tier + 1])

	if errors.is_empty():
		print("ClassValidator: OK (%d classi)" % classes.size())
	else:
		for err: String in errors:
			push_error("ClassValidator: " + err)


# [§17] Cross-check globali sul sistema abilità v5. Richiede l'accesso agli
# autoload AbilityRegistry/BuffRegistry (caricati prima di ClassRegistry).
# Usa push_warning: sono check di completezza content, non errori fatali.
# Conta atteso per classe: EXPECTED_ABILITIES_PER_CLASS + EXPECTED_BUFFS_PER_CLASS (vedi top).
static func validate_coverage(classes: Dictionary, tree: SceneTree) -> void:
	if tree == null:
		return
	var root: Node = tree.root
	var ability_reg: Node = root.get_node_or_null("AbilityRegistry")
	var buff_reg:    Node = root.get_node_or_null("BuffRegistry")
	var warnings: Array[String] = []

	# 1. Reachability T5: ogni classe con tier < 5 deve poter raggiungere T5.
	var memo: Dictionary = {}
	for id: String in classes:
		var tier: int = int((classes[id] as Dictionary).get("tier", 0))
		if tier >= 5:
			continue
		if not _reaches_tier5(id, classes, memo):
			warnings.append("Classe '%s' (T%d) è un dead-end: non raggiunge T5." % [id, tier])

	# 2. Coverage unlock: ogni classe ha 8 abilità + 2 buff.
	if ability_reg != null and buff_reg != null:
		for id: String in classes:
			var ab_count: int = (ability_reg.call("get_by_owner_class", id) as Array).size()
			var bf_count: int = (buff_reg.call("get_by_owner_class", id) as Array).size()
			if ab_count != EXPECTED_ABILITIES_PER_CLASS:
				warnings.append("Classe '%s': %d abilità (attese %d)." % [
					id, ab_count, EXPECTED_ABILITIES_PER_CLASS])
			if bf_count != EXPECTED_BUFFS_PER_CLASS:
				warnings.append("Classe '%s': %d buff (attesi %d)." % [
					id, bf_count, EXPECTED_BUFFS_PER_CLASS])

	if warnings.is_empty():
		print("ClassValidator: coverage OK (%d classi, 8 abilità + 2 buff ciascuna, no dead-end)" % classes.size())
	else:
		for w: String in warnings:
			push_warning("ClassValidator coverage: " + w)


# Ritorna true se `class_id` può raggiungere un percorso fino a T5 seguendo
# `evolves_to`. Memoizzato per evitare ricomputo.
static func _reaches_tier5(class_id: String, classes: Dictionary, memo: Dictionary) -> bool:
	if memo.has(class_id):
		return bool(memo[class_id])
	var d: Dictionary = classes.get(class_id, {}) as Dictionary
	if int(d.get("tier", 0)) >= 5:
		memo[class_id] = true
		return true
	# Marca in-progress come false per spezzare eventuali cicli.
	memo[class_id] = false
	var evos: Variant = d.get("evolves_to", [])
	if evos is Array:
		for target_v: Variant in (evos as Array):
			var target: String = str(target_v)
			if classes.has(target) and _reaches_tier5(target, classes, memo):
				memo[class_id] = true
				return true
	return false


# [17a] Validazione del blocco passive.
static func _validate_passive(d: Dictionary, errors: Array[String], prefix: String) -> void:
	var raw: Variant = d.get("passive", null)
	if not raw is Dictionary:
		errors.append(prefix + "'passive' mancante o non Dictionary")
		return
	var p: Dictionary = raw as Dictionary
	var sub: String = prefix + "passive."

	if str(p.get("id", "")).is_empty():
		errors.append(sub + "id mancante")
	if str(p.get("name", "")).is_empty():
		errors.append(sub + "name mancante")
	if str(p.get("desc", "")).is_empty():
		errors.append(sub + "desc mancante")

	var cat: String = str(p.get("category", ""))
	if cat not in VALID_CATEGORIES:
		errors.append(sub + "category non valida: '%s'" % cat)

	_validate_implementation(p, errors, sub)


# [17a] Validazione del blocco active.
static func _validate_active(d: Dictionary, errors: Array[String], prefix: String) -> void:
	var raw: Variant = d.get("active", null)
	if not raw is Dictionary:
		errors.append(prefix + "'active' mancante o non Dictionary")
		return
	var a: Dictionary = raw as Dictionary
	var sub: String = prefix + "active."

	if str(a.get("id", "")).is_empty():
		errors.append(sub + "id mancante")
	if str(a.get("name", "")).is_empty():
		errors.append(sub + "name mancante")
	if str(a.get("desc", "")).is_empty():
		errors.append(sub + "desc mancante")

	var cat: String = str(a.get("category", ""))
	if cat not in VALID_CATEGORIES:
		errors.append(sub + "category non valida: '%s'" % cat)

	var key: String = str(a.get("key", ""))
	if key != "q":
		errors.append(sub + "key inattesa (atteso 'q'): '%s'" % key)

	var target: String = str(a.get("target", ""))
	if target not in VALID_TARGETS:
		errors.append(sub + "target non valido: '%s'" % target)

	# cost: dict con solo chiavi valide e int >= 0.
	var cost_raw: Variant = a.get("cost", null)
	if not cost_raw is Dictionary:
		errors.append(sub + "cost mancante o non Dictionary")
	else:
		for k: String in (cost_raw as Dictionary).keys():
			if k not in VALID_COST_KEYS:
				errors.append(sub + "cost ha chiave non valida: '%s'" % k)
			elif int((cost_raw as Dictionary)[k]) < 0:
				errors.append(sub + "cost.%s negativo" % k)

	# cooldown: { type, value }.
	var cd_raw: Variant = a.get("cooldown", null)
	if not cd_raw is Dictionary:
		errors.append(sub + "cooldown mancante o non Dictionary")
	else:
		var cd: Dictionary = cd_raw as Dictionary
		var ctype: String = str(cd.get("type", ""))
		if ctype not in VALID_COOLDOWN_TYPES:
			errors.append(sub + "cooldown.type non valido: '%s'" % ctype)
		if int(cd.get("value", 0)) < 0:
			errors.append(sub + "cooldown.value negativo")

	_validate_implementation(a, errors, sub)


static func _validate_implementation(slot: Dictionary, errors: Array[String], prefix: String) -> void:
	var impl: Variant = slot.get("implementation", null)
	if not impl is Dictionary:
		errors.append(prefix + "implementation mancante o non Dictionary")
		return
	var status: String = str((impl as Dictionary).get("status", ""))
	if status not in VALID_IMPL_STATUS:
		errors.append(prefix + "implementation.status non valido: '%s'" % status)


static func _check_dict_keys(data: Dictionary, field: String,
		errors: Array[String], prefix: String) -> void:
	var val: Variant = data.get(field, null)
	if not val is Dictionary:
		errors.append(prefix + "'%s' mancante o non Dictionary" % field)
		return
	for attr: String in VALID_ATTRS:
		if not (val as Dictionary).has(attr):
			errors.append(prefix + "'%s' manca chiave '%s'" % [field, attr])
