extends Node

# AbilityRuntime: esegue ability v5 in modo data-driven.
#
# API (M1d):
#   can_cast(id) -> { ok, reason }
#   cast(id, target_info) -> { ok, error, effects_applied }
#   is_on_cooldown(id) -> bool
#   get_cooldown_remaining(id) -> int
#
# Core effects supportati:
#   damage | heal | restore_mp | restore_stamina
#   status_apply | status_remove | buff_self
#   conditional_modifier (delegato a BuffRuntime M2 — no-op qui)
#
# Movement (M2b) e subsystem (M3a/b/c) loggano warning e ritornano false.
#
# Cooldown:
#   turns        — decremento su turn_ended (solo player), filtrato per tick_policy
#   per_combat   — reset su combat_started
#   per_floor    — reset su map_changed
#   per_dungeon  — reset all'ingresso in un nuovo dungeon (root diverso)
#   per_run      — reset solo a inizio nuova run (Main._reset_game_state)

const _DAMAGE_CTX_PATH := "res://scripts/combat/DamageContext.gd"
const DANGER_RADIUS:    int    = 8

# [M10] Radice del dungeon corrente (es. "dungeon_site42"), per il reset
# dei cooldown per_dungeon. "" quando non si è in un dungeon.
var _last_dungeon_root: String = ""


func _ready() -> void:
	EventBus.turn_ended.connect(_on_turn_ended)
	EventBus.combat_started.connect(_on_combat_started)
	EventBus.combat_ended.connect(_on_combat_ended)
	EventBus.map_changed.connect(_on_map_changed)


# ── Cooldown queries ──────────────────────────────────────────────

func is_on_cooldown(ability_id: String) -> bool:
	var v: int = int(GameState.ability_cooldowns.get(ability_id, 0))
	return v != 0   # >0 = turns left, -1 = consumed (per_combat/floor/run)


func get_cooldown_remaining(ability_id: String) -> int:
	return int(GameState.ability_cooldowns.get(ability_id, 0))


# ── Cooldown lifecycle ────────────────────────────────────────────

const PLAYER_DOT_STATUSES: Array[String] = ["burn", "bleed", "poison"]


func _on_turn_ended(actor: Variant) -> void:
	# Decrementa solo a fine turno del player.
	if not (actor is Node) or str((actor as Node).get("faction")) != "player":
		return
	_tick_turn_cooldowns()
	_process_player_statuses(actor as Node)


# [M5b] Il player non aveva un processing dei propri status (a differenza
# di Enemy.take_turn): qui applichiamo i DoT e decrementiamo le durate a
# fine turno del player. Senza questo i buff temporanei (buff_self) non
# scadevano mai e i DoT sul player non facevano danno.
func _process_player_statuses(player: Node) -> void:
	var sem: Node = get_node_or_null("/root/StatusEffectManager")
	if sem == null or not is_instance_valid(player):
		return
	# DoT: burn/bleed/poison usano data.dmg_per_turn.
	for sid: String in PLAYER_DOT_STATUSES:
		if not bool(sem.call("has_effect", player, sid)):
			continue
		var eff: Dictionary = sem.call("get_effect", player, sid) as Dictionary
		var dmg: int = int((eff.get("data", {}) as Dictionary).get("dmg_per_turn", 0))
		if dmg > 0:
			GameState.damage_player(dmg)
			EventBus.combat_log.emit("Subisci %d danni da %s." % [dmg, sid])
	# Decrementa le durate di tutti gli status del player.
	sem.call("tick", player)


func _on_combat_started() -> void:
	_reset_cooldowns_by_type("per_combat")


# [M9] A fine combattimento i cooldown `turns` si azzerano: ogni scontro
# inizia con le abilità pronte. Dentro il combat il `tick_policy:danger_only`
# impedisce comunque lo spam, e fuori combat i `turns` non scalavano (quindi
# senza questo reset restavano "congelati" allo stato di fine fight).
func _on_combat_ended() -> void:
	_reset_cooldowns_by_type("turns")


func _on_map_changed(map_id: String) -> void:
	_reset_cooldowns_by_type("per_floor")
	# [M10] per_dungeon: reset solo quando si ENTRA in un dungeon diverso da
	# quello corrente (non tra i piani dello stesso dungeon). "dungeon root"
	# = map_id senza il suffisso "_floor_<n>".
	var root: String = _dungeon_root(map_id)
	if not root.is_empty() and root != _last_dungeon_root:
		_reset_cooldowns_by_type("per_dungeon")
	_last_dungeon_root = root


func _dungeon_root(map_id: String) -> String:
	var idx: int = map_id.find("_floor_")
	if map_id.begins_with("dungeon") and idx != -1:
		return map_id.substr(0, idx)
	return ""   # non è un piano di dungeon


func _tick_turn_cooldowns() -> void:
	var reg: Node = get_node_or_null("/root/AbilityRegistry")
	if reg == null:
		return
	var to_clear: Array[String] = []
	for id_v: Variant in GameState.ability_cooldowns.keys():
		var id: String = str(id_v)
		var rem: int = int(GameState.ability_cooldowns[id])
		if rem <= 0:
			continue  # -1 = consumed, 0 = già libero
		var data: Dictionary = reg.call("get_ability", id) as Dictionary
		if data.is_empty():
			continue
		var cd: Dictionary = data.get("cooldown", {}) as Dictionary
		if str(cd.get("type", "")) != "turns":
			continue
		var tp: String = str(cd.get("tick_policy", "always"))
		if not _should_tick(tp):
			continue
		rem -= 1
		if rem <= 0:
			to_clear.append(id)
		else:
			GameState.ability_cooldowns[id] = rem
	for id: String in to_clear:
		GameState.ability_cooldowns.erase(id)


func _should_tick(tick_policy: String) -> bool:
	match tick_policy:
		"always":       return true
		"combat_only":  return _is_in_combat()
		"danger_only":  return _is_enemy_in_range(DANGER_RADIUS)
		"manual_reset": return false
		_:              return true


func _reset_cooldowns_by_type(cd_type: String) -> void:
	var reg: Node = get_node_or_null("/root/AbilityRegistry")
	if reg == null:
		return
	var to_erase: Array[String] = []
	for id_v: Variant in GameState.ability_cooldowns.keys():
		var id: String = str(id_v)
		var data: Dictionary = reg.call("get_ability", id) as Dictionary
		if data.is_empty():
			continue
		var cd: Dictionary = data.get("cooldown", {}) as Dictionary
		if str(cd.get("type", "")) == cd_type:
			to_erase.append(id)
	for id: String in to_erase:
		GameState.ability_cooldowns.erase(id)


# ── Targeting helpers ─────────────────────────────────────────────

# Calcola i tile validi per un'ability v5 (target tile/enemy/ally).
# Usato dal targeting overlay (via ClassRuntime.start_targeting_v5).
# Per target=self/direction/menu ritorna []. Per target=tile/enemy/ally
# applica anche range opzionale (formula in data.range.formula).
func compute_valid_targets_for_ability(ability_id: String) -> Array:
	var reg: Node = get_node_or_null("/root/AbilityRegistry")
	if reg == null:
		return []
	var data: Dictionary = reg.call("get_ability", ability_id) as Dictionary
	if data.is_empty():
		return []
	var target_kind: String = str(data.get("target", "self"))
	if target_kind in ["self", "direction", "menu", "none"]:
		return []
	var wm: Node = get_node_or_null("/root/WorldManager")
	if wm == null:
		return []
	var map: Node = wm.call("get_current_map")
	if map == null:
		return []

	var w: int = int(map.get("map_width"))
	var h: int = int(map.get("map_height"))
	var pp: Vector2i = GameState.player_position
	var max_range: int = _compute_max_range(data)

	var result: Array = []
	for y: int in range(h):
		for x: int in range(w):
			var t := Vector2i(x, y)
			if abs(t.x - pp.x) + abs(t.y - pp.y) > max_range:
				continue
			if int(map.call("is_tile_visible", t)) == 0:
				continue
			match target_kind:
				"enemy":
					var e: Node = map.call("get_entity_at", t) as Node
					if e == null or not is_instance_valid(e):
						continue
					if str(e.get("faction")) != "enemy" or bool(e.get("is_dead")):
						continue
					result.append(t)
				"ally":
					var ent: Node = map.call("get_entity_at", t) as Node
					if ent == null or not is_instance_valid(ent):
						continue
					var fac: String = str(ent.get("faction"))
					if fac != "player_summon" and fac != "ally":
						continue
					result.append(t)
				"tile":
					if bool(map.call("is_walkable", t)):
						result.append(t)
				_:
					pass
	return result


# [M6] Range dichiarato dall'ability (valutato), default 1. Usato dalla
# DirectionPreview per disegnare i raggi della giusta lunghezza.
func get_ability_range(ability_id: String) -> int:
	var reg: Node = get_node_or_null("/root/AbilityRegistry")
	if reg == null:
		return 1
	var data: Dictionary = reg.call("get_ability", ability_id) as Dictionary
	if data.is_empty():
		return 1
	return _compute_max_range_capped(data)


func _compute_max_range_capped(data: Dictionary) -> int:
	var r: int = _compute_max_range(data)
	# 999 = "nessun limite" (range assente): per il preview direzionale usa 1.
	return 1 if r >= 999 else maxi(1, r)


# [M6] Raggio AoE massimo dichiarato negli effects dell'ability (0 se nessuno).
# Usato dal targeting overlay per l'anteprima dell'area.
func get_ability_aoe_radius(ability_id: String) -> int:
	var reg: Node = get_node_or_null("/root/AbilityRegistry")
	if reg == null:
		return 0
	var data: Dictionary = reg.call("get_ability", ability_id) as Dictionary
	if data.is_empty():
		return 0
	var best: int = 0
	for eff_v: Variant in (data.get("effects", []) as Array):
		if not eff_v is Dictionary:
			continue
		var aoe: Variant = (eff_v as Dictionary).get("aoe", null)
		if aoe is Dictionary:
			best = maxi(best, int((aoe as Dictionary).get("radius", 0)))
	return best


func _compute_max_range(data: Dictionary) -> int:
	var rng_v: Variant = data.get("range", null)
	if not rng_v is Dictionary:
		return 999
	var f: String = str((rng_v as Dictionary).get("formula", ""))
	if f.is_empty():
		return 999
	var fe: Node = get_node_or_null("/root/FormulaEvaluator")
	if fe == null:
		return 999
	var ctx: Dictionary = fe.call("make_ctx_from_gamestate") as Dictionary
	return maxi(1, int(fe.call("evaluate", f, ctx)))


# ── Cast: check ──────────────────────────────────────────────────

# Verifica se il cast è possibile. Ritorna {ok: bool, reason: String}.
# reason ∈ {"empty_id", "unknown_ability", "not_unlocked", "on_cooldown",
#           "no_stamina", "no_mp", "no_hp", "registry_unavailable"}
func can_cast(ability_id: String) -> Dictionary:
	if ability_id.is_empty():
		return {"ok": false, "reason": "empty_id"}
	var reg: Node = get_node_or_null("/root/AbilityRegistry")
	if reg == null:
		return {"ok": false, "reason": "registry_unavailable"}
	var data: Dictionary = reg.call("get_ability", ability_id) as Dictionary
	if data.is_empty():
		return {"ok": false, "reason": "unknown_ability"}
	if not GameState.unlocked_abilities.has(ability_id):
		return {"ok": false, "reason": "not_unlocked"}
	if is_on_cooldown(ability_id):
		return {"ok": false, "reason": "on_cooldown"}

	var cost: Dictionary = data.get("cost", {}) as Dictionary
	if int(cost.get("stamina", 0)) > int(GameState.player_stats.get("stamina", 0)):
		return {"ok": false, "reason": "no_stamina"}
	if int(cost.get("mp", 0)) > int(GameState.player_stats.get("mp", 0)):
		return {"ok": false, "reason": "no_mp"}
	if int(cost.get("hp", 0)) >= int(GameState.player_stats.get("hp", 0)):
		return {"ok": false, "reason": "no_hp"}

	return {"ok": true, "reason": ""}


# ── Cast: execute ─────────────────────────────────────────────────

# target_info opzionale, schema:
#   { "tile": Vector2i }
#   { "target_node": Node }
#   { "direction": Vector2i }
# Ritorna {ok: bool, error: String, effects_applied: int}.
func cast(ability_id: String, target_info: Dictionary = {}) -> Dictionary:
	var check: Dictionary = can_cast(ability_id)
	if not bool(check.get("ok", false)):
		return {"ok": false, "error": str(check.get("reason", "")), "effects_applied": 0}

	var reg: Node = get_node_or_null("/root/AbilityRegistry")
	var data: Dictionary = reg.call("get_ability", ability_id) as Dictionary

	var cost: Dictionary = data.get("cost", {}) as Dictionary
	_pay_cost(cost)

	var fe: Node = get_node_or_null("/root/FormulaEvaluator")
	var ctx: Dictionary = {}
	if fe != null:
		ctx = fe.call("make_ctx_from_gamestate", _ctx_target_dict(target_info)) as Dictionary

	var effects: Array = data.get("effects", []) as Array
	var applied: int = 0
	for eff_v: Variant in effects:
		if not eff_v is Dictionary:
			continue
		if _apply_effect(eff_v as Dictionary, ctx, target_info, fe, data):
			applied += 1

	# [M1e+] Transactional: se nessun effect è andato a buon fine (es.
	# damage in direction senza nemico), refund cost e niente cooldown.
	if applied == 0:
		_refund_cost(cost)
		EventBus.player_stats_changed.emit()
		EventBus.notification_shown.emit(
			Notification.warning("Nessun effetto applicato."))
		return {"ok": false, "error": "no_effect_applied", "effects_applied": 0}

	_set_cooldown(ability_id, data.get("cooldown", {}) as Dictionary)
	EventBus.player_stats_changed.emit()
	return {"ok": true, "error": "", "effects_applied": applied}


# ── Effect dispatch ───────────────────────────────────────────────

func _apply_effect(eff: Dictionary, ctx: Dictionary, target_info: Dictionary, fe: Node,
		ability_data: Dictionary = {}) -> bool:
	var etype: String = str(eff.get("type", ""))
	match etype:
		"damage":          return _apply_damage(eff, ctx, target_info, fe, ability_data)
		"heal":            return _apply_heal(eff, ctx, fe)
		"restore_mp":      return _apply_restore(eff, "mp", "max_mp", ctx, fe)
		"restore_stamina": return _apply_restore(eff, "stamina", "max_stamina", ctx, fe)
		"status_apply":    return _apply_status_apply(eff, ctx, target_info, fe)
		"status_remove":   return _apply_status_remove(eff, target_info)
		"buff_self":       return _apply_buff_self(eff, ctx, fe)
		"conditional_modifier":
			# Delegato al BuffRuntime (M2). I buff con conditional_modifier
			# sono registrati passivamente, non castati come effect.
			return false
		"dash", "teleport", "reveal":
			return _apply_movement_effect(etype, eff, ctx, target_info, fe)
		"summon":
			return _apply_summon(eff)
		"transform":
			return _apply_transform(eff)
		"passive_trigger":
			# Registrato dal PassiveEventBus al level-up, non castato.
			return false
		_:
			push_warning("AbilityRuntime: effect type sconosciuto '%s'" % etype)
			return false


func _apply_damage(eff: Dictionary, ctx: Dictionary, target_info: Dictionary, fe: Node,
		ability_data: Dictionary = {}) -> bool:
	if fe == null:
		return false
	var target: Node = _resolve_target_node(target_info)
	var dmg: int = maxi(1, int(fe.call("evaluate", str(eff.get("formula", "1")), ctx)))
	var ignore_def: bool = bool(eff.get("ignore_defense", false))
	var dtype: String = str(eff.get("damage_type", "magic"))
	var ability_name: String = str(ability_data.get("name", "Ability"))
	var ability_id: String   = str(ability_data.get("id", ""))

	# [M5b] AoE: se l'effetto dichiara `aoe.radius`, colpisce tutti i nemici
	# entro quel raggio (manhattan) dal centro. Centro = tile bersaglio (se
	# target=tile, anche vuota → la bomba/sfera atterra lì), altrimenti la
	# posizione dell'entità risolta (direction/enemy). Senza nessuno dei due
	# (direction a vuoto) → whiff.
	var aoe: Variant = eff.get("aoe", null)
	if aoe is Dictionary:
		var center: Vector2i
		if target_info.has("tile") and target_info["tile"] is Vector2i:
			center = target_info["tile"] as Vector2i
		elif target != null and is_instance_valid(target):
			center = _node_tile(target)
		else:
			return false   # AoE direzionale/enemy senza bersaglio
		var radius: int = int((aoe as Dictionary).get("radius", 1))
		if (aoe as Dictionary).has("radius_formula"):
			radius = maxi(0, int(fe.call("evaluate", str((aoe as Dictionary)["radius_formula"]), ctx)))
		_spawn_aoe_flash(center, radius, Color(1.0, 0.45, 0.1, 0.5))   # arancio = danno
		var hits: Array = _enemies_in_radius(center, radius)
		var total: int = 0
		for e_v: Variant in hits:
			var e: Node = e_v as Node
			if e == null or not is_instance_valid(e):
				continue
			total += _deal_damage(e, dmg, ignore_def, dtype)
		EventBus.combat_log.emit("%s colpisce %d nemici (%d danni totali)." % [
			ability_name, hits.size(), total])
		EventBus.damage_dealt.emit(total, "ability:" + ability_id)
		_apply_lifesteal(eff, total)
		return true

	# Danno singolo: serve un bersaglio valido.
	if target == null or not is_instance_valid(target):
		return false
	var final_dmg: int = _deal_damage(target, dmg, ignore_def, dtype)

	# [M1e+] Feedback: combat log + damage_dealt event + visual line.
	var target_name: String  = str(target.get("display_name")) if "display_name" in target \
		else str(target.name) if "name" in target else "bersaglio"
	EventBus.combat_log.emit("%s colpisce %s per %d danni!" % [
		ability_name, target_name, final_dmg])
	EventBus.damage_dealt.emit(final_dmg, "ability:" + ability_id)
	_apply_lifesteal(eff, final_dmg)
	_spawn_cast_line(target)
	return true


# [M7] Lifesteal: cura il player per una frazione del danno inflitto.
# `eff.lifesteal` ∈ (0,1]. Es. vampiro 0.5 = +50% del danno come PV.
func _apply_lifesteal(eff: Dictionary, damage_dealt: int) -> void:
	var frac: float = float(eff.get("lifesteal", 0.0))
	if frac <= 0.0 or damage_dealt <= 0:
		return
	var heal_amt: int = maxi(1, int(round(float(damage_dealt) * frac)))
	var max_hp: int = int(GameState.player_stats.get("max_hp", 0))
	var cur: int    = int(GameState.player_stats.get("hp", 0))
	GameState.player_stats["hp"] = mini(cur + heal_amt, max_hp)
	EventBus.combat_log.emit("Assorbi %d PV." % heal_amt)


# [M5b] Tile occupata da un nodo (grid_position), fallback a player_position.
func _node_tile(n: Node) -> Vector2i:
	if n != null and is_instance_valid(n):
		var p: Variant = n.get("grid_position")
		if p is Vector2i:
			return p as Vector2i
	return GameState.player_position


# [M5b] Tutti i nemici vivi entro `radius` (manhattan) dal centro.
func _enemies_in_radius(center: Vector2i, radius: int) -> Array:
	var result: Array = []
	var wm: Node = get_node_or_null("/root/WorldManager")
	if wm == null:
		return result
	var map: Node = wm.call("get_current_map")
	if map == null:
		return result
	for dy: int in range(-radius, radius + 1):
		for dx: int in range(-radius, radius + 1):
			if abs(dx) + abs(dy) > radius:
				continue
			var t: Vector2i = center + Vector2i(dx, dy)
			var e: Node = map.call("get_entity_at", t) as Node
			if e == null or not is_instance_valid(e):
				continue
			if str(e.get("faction")) == "enemy" and not bool(e.get("is_dead")):
				result.append(e)
	return result


# [M1e+] Effetto visivo: linea breve dal player al target per feedback
# di "colpo a distanza" delle ability senza dash. Auto-cleanup dopo 0.25s.
func _spawn_cast_line(target: Node) -> void:
	var wm: Node = get_node_or_null("/root/WorldManager")
	if wm == null:
		return
	var map: Node = wm.call("get_current_map") as Node
	if map == null:
		return
	var tile_size: int = int(wm.get("tile_size"))
	var pp: Vector2i = GameState.player_position
	var tp_v: Variant = target.get("grid_position")
	if not tp_v is Vector2i:
		return
	var tp: Vector2i = tp_v as Vector2i
	var line := Line2D.new()
	line.width = 2.0
	line.default_color = Color(1.0, 0.85, 0.2, 0.9)
	line.add_point(Vector2(pp.x, pp.y) * float(tile_size) + Vector2(tile_size, tile_size) * 0.5)
	line.add_point(Vector2(tp.x, tp.y) * float(tile_size) + Vector2(tile_size, tile_size) * 0.5)
	line.z_index = 100
	map.add_child(line)
	var tw: Tween = create_tween()
	tw.tween_property(line, "modulate:a", 0.0, 0.25)
	tw.tween_callback(line.queue_free)


# [M6] Visivo ad area: flash sui tile entro raggio manhattan dal centro.
const _AOE_FLASH := preload("res://scripts/abilities/AoeFlash.gd")

func _spawn_aoe_flash(center: Vector2i, radius: int, color: Color) -> void:
	var wm: Node = get_node_or_null("/root/WorldManager")
	if wm == null:
		return
	var map: Node = wm.call("get_current_map") as Node
	if map == null:
		return
	var tiles: Array = _manhattan_tiles(center, radius)
	var flash := _AOE_FLASH.new()
	map.add_child(flash)
	flash.call("setup", tiles, int(wm.get("tile_size")), color)


func _manhattan_tiles(center: Vector2i, radius: int) -> Array:
	var out: Array = []
	for dy: int in range(-radius, radius + 1):
		for dx: int in range(-radius, radius + 1):
			if abs(dx) + abs(dy) <= radius:
				out.append(center + Vector2i(dx, dy))
	return out


func _apply_heal(eff: Dictionary, ctx: Dictionary, fe: Node) -> bool:
	if fe == null:
		return false
	var amount: int = maxi(1, int(fe.call("evaluate", str(eff.get("formula", "1")), ctx)))
	var max_hp: int = int(GameState.player_stats.get("max_hp", 0))
	var cur: int    = int(GameState.player_stats.get("hp", 0))
	GameState.player_stats["hp"] = mini(cur + amount, max_hp)
	return true


func _apply_restore(eff: Dictionary, key: String, max_key: String, ctx: Dictionary, fe: Node) -> bool:
	if fe == null:
		return false
	var amount: int = maxi(1, int(fe.call("evaluate", str(eff.get("formula", "1")), ctx)))
	var max_v: int = int(GameState.player_stats.get(max_key, 0))
	var cur: int   = int(GameState.player_stats.get(key, 0))
	GameState.player_stats[key] = mini(cur + amount, max_v)
	return true


func _apply_status_apply(eff: Dictionary, ctx: Dictionary, target_info: Dictionary, fe: Node) -> bool:
	var target: Node = _resolve_status_target(target_info)
	if target == null:
		return false
	var sem: Node = get_node_or_null("/root/StatusEffectManager")
	if sem == null:
		return false
	var sid: String = str(eff.get("id", ""))
	var dur: int = 1
	var df: String = str(eff.get("duration_formula", ""))
	if not df.is_empty() and fe != null:
		dur = maxi(1, int(fe.call("evaluate", df, ctx)))
	elif eff.has("duration"):
		dur = maxi(1, int(eff.get("duration", 1)))
	var status_data: Dictionary = (eff.get("data", {}) as Dictionary).duplicate(true)
	if fe != null:
		_expand_data_formulas(status_data, ctx, fe)
	var payload: Dictionary = {
		"id":              sid,
		"source":          "ability",
		"duration_turns":  dur,
		"stacking":        str(eff.get("stacking", "refresh")),
		"data":            status_data,
	}

	# [M5b] AoE status: applica a tutti i nemici entro raggio dal centro
	# (target risolto, o player per ability self → "aura"). Es. templare.
	var aoe: Variant = eff.get("aoe", null)
	if aoe is Dictionary:
		var radius: int = int((aoe as Dictionary).get("radius", 1))
		if (aoe as Dictionary).has("radius_formula") and fe != null:
			radius = maxi(0, int(fe.call("evaluate", str((aoe as Dictionary)["radius_formula"]), ctx)))
		var center: Vector2i = _node_tile(target)
		_spawn_aoe_flash(center, radius, Color(0.7, 0.3, 0.9, 0.45))   # viola = aura/debuff
		var hits: Array = _enemies_in_radius(center, radius)
		if hits.is_empty():
			return false
		for e_v: Variant in hits:
			sem.call("apply", e_v as Node, payload.duplicate(true))
		return true

	sem.call("apply", target, payload)
	return true


func _apply_status_remove(eff: Dictionary, target_info: Dictionary) -> bool:
	var target: Node = _resolve_status_target(target_info)
	if target == null:
		return false
	var sem: Node = get_node_or_null("/root/StatusEffectManager")
	if sem == null:
		return false
	sem.call("remove", target, str(eff.get("id", "")))
	return true


# [M5b] Risolve il target di uno status. Per ability self (target_info
# vuoto) → player. Per ability direzionali/tile/enemy → l'entità risolta;
# se nessuna entità valida, ritorna null (lo status NON ricade sul player).
func _resolve_status_target(target_info: Dictionary) -> Node:
	if target_info.is_empty():
		return _get_player()
	return _resolve_target_node(target_info)


func _apply_buff_self(eff: Dictionary, _ctx: Dictionary, _fe: Node) -> bool:
	var sem: Node = get_node_or_null("/root/StatusEffectManager")
	var player: Node = _get_player()
	if sem == null or player == null:
		return false
	var stat: String = str(eff.get("stat", "atk"))
	var mult: float  = float(eff.get("mult", 1.0))
	var dur: int     = int(eff.get("duration", 3))
	var sdata: Dictionary = {}
	# [M5b] Mappatura stat → chiave status consumata dal combat:
	#   atk → atk_mult (DamagePipeline, player attaccante)
	#   def → dmg_taken_mult inverso (DamagePipeline, player difensore):
	#         mult 1.3 = +30% difesa ≈ 0.77× danni subiti
	# Altri stat: chiave generica <stat>_mult (per usi futuri).
	match stat:
		"atk":
			sdata["atk_mult"] = mult
		"def":
			sdata["dmg_taken_mult"] = (1.0 / mult) if mult > 0.0 else 1.0
		_:
			sdata[stat + "_mult"] = mult
	sem.call("apply", player, {
		"id":              "buff_" + stat,
		"source":          "ability",
		"duration_turns":  dur,
		"stacking":        "refresh",
		"data":            sdata,
	})
	return true


# Espande in-place i campi *_formula in *_<base> con valori interi.
# Es. { "dmg_per_turn_formula": "attack/4" } → aggiunge "dmg_per_turn": <int>.
func _expand_data_formulas(d: Dictionary, ctx: Dictionary, fe: Node) -> void:
	var keys: Array = d.keys().duplicate()
	for k_v: Variant in keys:
		var k: String = str(k_v)
		var v: Variant = d[k]
		if k.ends_with("_formula") and v is String:
			var base_key: String = k.substr(0, k.length() - "_formula".length())
			var value: int = int(fe.call("evaluate", v as String, ctx))
			d[base_key] = value
		elif v is Dictionary:
			_expand_data_formulas(v as Dictionary, ctx, fe)


# ── Movement / Subsystem stubs (M2b/M3) ───────────────────────────

func _apply_movement_effect(etype: String, _eff: Dictionary, _ctx: Dictionary,
		_target_info: Dictionary, _fe: Node) -> bool:
	# Implementato in M2b — vedi MovementEffects.gd
	var me: Node = get_node_or_null("/root/MovementEffects")
	if me == null:
		push_warning("AbilityRuntime: '%s' richiede MovementEffects (M2b)" % etype)
		return false
	return bool(me.call("apply", etype, _eff, _ctx, _target_info, _fe))


func _apply_summon(eff: Dictionary) -> bool:
	var sr: Node = get_node_or_null("/root/SummonRuntime")
	if sr == null:
		push_warning("AbilityRuntime: summon richiede SummonRuntime (M3a)")
		return false
	return bool(sr.call("spawn", str(eff.get("summon_id", ""))))


func _apply_transform(eff: Dictionary) -> bool:
	var tform: Node = get_node_or_null("/root/TransformRuntime")
	if tform == null:
		push_warning("AbilityRuntime: transform richiede TransformRuntime (M3b)")
		return false
	return bool(tform.call("apply_form", str(eff.get("form_id", ""))))


# ── Cost / cooldown helpers ───────────────────────────────────────

func _pay_cost(cost: Dictionary) -> void:
	var stats: Dictionary = GameState.player_stats
	if cost.has("stamina"):
		stats["stamina"] = maxi(0, int(stats["stamina"]) - int(cost["stamina"]))
	if cost.has("mp"):
		stats["mp"] = maxi(0, int(stats["mp"]) - int(cost["mp"]))
	if cost.has("hp"):
		stats["hp"] = maxi(1, int(stats["hp"]) - int(cost["hp"]))
	# charges: gestito a livello item/ability custom (es. per_run sostituisce).


# [M1e+] Inverso di _pay_cost: usato dal rollback transazionale quando
# un'ability non applica nessun effetto. Cappa al max corrispondente.
func _refund_cost(cost: Dictionary) -> void:
	var stats: Dictionary = GameState.player_stats
	if cost.has("stamina"):
		stats["stamina"] = mini(
			int(stats.get("max_stamina", 999)),
			int(stats["stamina"]) + int(cost["stamina"]))
	if cost.has("mp"):
		stats["mp"] = mini(
			int(stats.get("max_mp", 999)),
			int(stats["mp"]) + int(cost["mp"]))
	if cost.has("hp"):
		stats["hp"] = mini(
			int(stats.get("max_hp", 999)),
			int(stats["hp"]) + int(cost["hp"]))


func _set_cooldown(id: String, cd: Dictionary) -> void:
	var t: String = str(cd.get("type", "none"))
	match t:
		"none":
			pass
		"turns":
			GameState.ability_cooldowns[id] = int(cd.get("value", 0))
		"per_combat", "per_floor", "per_dungeon", "per_run":
			GameState.ability_cooldowns[id] = -1


# ── Context / target helpers ──────────────────────────────────────

func _ctx_target_dict(target_info: Dictionary) -> Dictionary:
	var t: Node = _resolve_target_node(target_info)
	if t == null:
		return {}
	var d: Dictionary = {
		"hp":      int(t.get("hp")),
		"max_hp":  int(t.get("max_hp")),
	}
	var def_v: Variant = t.get("defense")
	if def_v != null:
		d["defense"] = int(def_v)
	return d


func _resolve_target_node(target_info: Dictionary) -> Node:
	if target_info.has("target_node"):
		var n_v: Variant = target_info["target_node"]
		if n_v is Node and is_instance_valid(n_v):
			return n_v as Node
	var wm: Node = get_node_or_null("/root/WorldManager")
	if wm == null:
		return null
	var map: Node = wm.call("get_current_map")
	if map == null:
		return null
	if target_info.has("tile"):
		var tile_v: Variant = target_info["tile"]
		if tile_v is Vector2i:
			return map.call("get_entity_at", tile_v as Vector2i) as Node
	# [M1e+] direction: primo nemico (o entità) lungo la direzione, entro
	# il range max della mappa.
	if target_info.has("direction"):
		var d_v: Variant = target_info["direction"]
		if d_v is Vector2i and (d_v as Vector2i) != Vector2i.ZERO:
			return _first_entity_in_direction(map, d_v as Vector2i)
	return null


func _first_entity_in_direction(map: Node, dir: Vector2i) -> Node:
	var w: int = int(map.get("map_width"))
	var h: int = int(map.get("map_height"))
	var pp: Vector2i = GameState.player_position
	for step: int in range(1, maxi(w, h)):
		var t: Vector2i = pp + dir * step
		if t.x < 0 or t.y < 0 or t.x >= w or t.y >= h:
			return null
		var ent: Node = map.call("get_entity_at", t) as Node
		if ent != null and is_instance_valid(ent):
			return ent
		if not bool(map.call("is_walkable", t)):
			return null
	return null


func _get_player() -> Node:
	var wm: Node = get_node_or_null("/root/WorldManager")
	if wm == null:
		return null
	var map: Node = wm.call("get_current_map")
	if map == null:
		return null
	return map.call("get_player") as Node


func _deal_damage(target: Node, dmg: int, ignore_def: bool, dtype: String) -> int:
	var pipeline: Node = get_node_or_null("/root/DamagePipeline")
	if pipeline == null:
		if is_instance_valid(target):
			target.call("take_damage", dmg)
		return dmg
	var ctx: Object = load(_DAMAGE_CTX_PATH).new()
	ctx.set("attacker",       _get_player())
	ctx.set("defender",       target)
	ctx.set("base_damage",    dmg)
	ctx.set("ignore_defense", ignore_def)
	ctx.set("damage_type",    dtype)
	pipeline.execute(ctx)
	return int(ctx.get("final_damage"))


# ── Combat / danger checks ────────────────────────────────────────

func _is_in_combat() -> bool:
	var tm: Node = get_node_or_null("/root/TurnManager")
	if tm == null:
		return false
	var v: Variant = tm.get("is_active")
	return bool(v) if v != null else false


func _is_enemy_in_range(radius: int) -> bool:
	var tm: Node = get_node_or_null("/root/TurnManager")
	if tm == null:
		return false
	var enemies_v: Variant = tm.get("_enemies")
	if not enemies_v is Array:
		return false
	var pp: Vector2i = GameState.player_position
	for e_v: Variant in (enemies_v as Array):
		if not (e_v is Node) or not is_instance_valid(e_v):
			continue
		var e: Node = e_v as Node
		var pos_v: Variant = e.get("grid_position")
		if pos_v is Vector2i:
			var d: int = abs((pos_v as Vector2i).x - pp.x) + abs((pos_v as Vector2i).y - pp.y)
			if d <= radius:
				return true
	return false
