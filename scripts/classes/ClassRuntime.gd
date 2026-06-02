extends Node

# [17a] Schema dual passive+active: la runtime istanzia fino a due script
# (uno per la passiva, uno per l'attiva). Se lo stesso id compare in entrambe
# le slot (es. classi storiche con passive_and_active) lo script viene
# caricato una sola volta e usato per entrambi i ruoli.

# [M9] Le special 17a-e (passiva + active Q) sono DISATTIVATE: il sistema
# abilità v5 (AbilityRuntime + BuffRuntime) possiede ora tutto il combat di
# classe. Tenerle attive causava doppio conteggio (es. Furia ATK×1.5 applicata
# sia da WarriorFury.gd sia dal buff v5 warrior_fury). ClassRuntime resta vivo
# SOLO come host del targeting overlay (start_targeting_v5 / confirm_targeting).
# Mettere a true solo per debug/confronto col vecchio sistema.
const LEGACY_SPECIALS_ENABLED: bool = false

var _passive_script: Object = null   # istanza ClassSpecial per la passiva
var _active_script:  Object = null   # istanza ClassSpecial per l'attiva
var _active_class_id: String = ""
var _tracker: Object = null          # AbilityUseTracker per l'attiva (null se nessun limite)
var _targeting_overlay: Node = null
var _targeting_player: Node  = null
# [M1e+] Quando settato, confirm_targeting fa cast v5 invece del flow legacy.
var _pending_v5_ability_id: String = ""
# [throwables] Quando settato, confirm_targeting lancia un consumabile.
var _pending_throwable_id: String = ""
var _menu_player: Node       = null

var hook_counters: Dictionary = {
	"before_attack":  0,
	"after_attack":   0,
	"before_damaged": 0,
	"after_damaged":  0,
	"enemy_killed":   0,
}


func _ready() -> void:
	EventBus.combat_started.connect(_on_combat_started)
	EventBus.map_changed.connect(_on_map_changed)
	EventBus.turn_ended.connect(_on_turn_ended)
	EventBus.player_moved.connect(_on_player_moved)


# ── Gestione classe attiva ────────────────────────────────────────────────────

func set_active_class(class_id: String) -> void:
	_passive_script  = null
	_active_script   = null
	_tracker         = null
	_active_class_id = class_id

	if class_id.is_empty():
		return

	# [M9] Specials legacy disattivate: scripts restano null → tutti gli hook
	# combat (via _dispatch) sono no-op. Il combat di classe passa per v5.
	if not LEGACY_SPECIALS_ENABLED:
		return

	var reg: Node = get_node_or_null("/root/ClassRegistry")
	if not reg:
		return

	var class_data: Dictionary = reg.call("get_class_data", class_id)

	var passive_data: Dictionary = (class_data.get("passive", {}) as Dictionary)
	var active_data:  Dictionary = (class_data.get("active",  {}) as Dictionary)
	var passive_id: String = str(passive_data.get("id", ""))
	var active_id:  String = str(active_data.get("id",  ""))

	if not passive_id.is_empty():
		_passive_script = _try_load_special(passive_id)
	# Stesso id sui due slot → riusa la stessa istanza (passive_and_active legacy).
	if not active_id.is_empty():
		if active_id == passive_id and _passive_script != null:
			_active_script = _passive_script
		else:
			_active_script = _try_load_special(active_id)

	# Tracker: deriva dall'attiva (cooldown/uses).
	if _active_script != null:
		var usage_config: Dictionary = _active_script.call("get_usage_config")
		if not usage_config.is_empty():
			_tracker = load("res://scripts/classes/AbilityUseTracker.gd").new()
			_tracker.call("setup", usage_config)

	print("ClassRuntime: classe '%s' attiva (passive: %s, active: %s)" % [
		class_id,
		passive_id if passive_id else "-",
		active_id  if active_id  else "-",
	])


# Carica e istanzia uno script special_id; ritorna null se manca il file.
func _try_load_special(special_id: String) -> Object:
	if special_id.is_empty():
		return null
	var path: String = "res://scripts/classes/specials/%s.gd" % _to_pascal(special_id)
	if not ResourceLoader.exists(path):
		return null
	var script: Script = load(path) as Script
	if not script:
		return null
	var inst: Object = script.new()
	inst.call("init_with_runtime", self)
	return inst


func can_use_active() -> bool:
	# [M9] Active legacy (Q) disattivata: la Q v5 passa per equipped_ultimate.
	if not LEGACY_SPECIALS_ENABLED:
		return false
	var reg: Node = get_node_or_null("/root/ClassRegistry")
	if not reg:
		return false
	var active_data: Dictionary = reg.call("get_active_data", _active_class_id)
	if active_data.is_empty():
		return false
	var impl: Variant = active_data.get("implementation", {})
	if not impl is Dictionary or str((impl as Dictionary).get("status", "")) != "implemented":
		return false
	# Per target=enemy/tile servono i tile validi (overlay): valida sempre.
	# Per altri target/menu serve lo script caricato.
	var target: String = str(active_data.get("target", "self"))
	if target in ["enemy", "tile"]:
		return true
	return _active_script != null


# ── Dispatch hook ──────────────────────────────────────────────────────────────

func on_before_player_attack(ctx: Object) -> void:
	hook_counters["before_attack"] += 1
	_dispatch("on_before_player_attack", [ctx])


func on_after_player_attack(ctx: Object) -> void:
	hook_counters["after_attack"] += 1
	_dispatch("on_after_player_attack", [ctx])


func on_before_player_damaged(ctx: Object) -> void:
	hook_counters["before_damaged"] += 1
	_dispatch("on_before_player_damaged", [ctx])


func on_before_damage_apply(ctx: Object) -> void:
	_dispatch("on_before_damage_apply", [ctx])


func on_after_player_damaged(ctx: Object) -> void:
	hook_counters["after_damaged"] += 1
	_dispatch("on_after_player_damaged", [ctx])


func on_enemy_killed(ctx: Object) -> void:
	hook_counters["enemy_killed"] += 1
	_dispatch("on_enemy_killed", [ctx])


func on_turn_end() -> void:
	if _tracker:
		_tracker.call("on_turn_end")
	_dispatch("on_turn_end", [])


func on_floor_changed() -> void:
	if _tracker:
		_tracker.call("on_floor_changed")
	_dispatch("on_floor_changed", [])


func on_combat_start() -> void:
	if _tracker:
		_tracker.call("on_combat_start")
	_dispatch("on_combat_start", [])


func use_active() -> void:
	if not can_use_active():
		return
	if _tracker and not _tracker.call("can_use"):
		EventBus.notification_shown.emit(
			Notification.warning("Abilità non disponibile."))
		return
	if _active_script != null and _active_script.has_method("use_active"):
		_active_script.use_active()
	if _tracker:
		_tracker.call("record_use")


func use_targeted(tile: Vector2i) -> void:
	if _active_script != null and _active_script.has_method("use_targeted"):
		_active_script.use_targeted(tile)


func is_valid_target(tile: Vector2i) -> bool:
	if _active_script != null and _active_script.has_method("is_valid_target"):
		return bool(_active_script.is_valid_target(tile))
	return false


func get_active_special_id() -> String:
	return _active_class_id


func get_tracker() -> Object:
	return _tracker


# ── Targeting ─────────────────────────────────────────────────────────────────

func uses_menu() -> bool:
	return _active_script != null \
		and _active_script.has_method("uses_menu") \
		and bool(_active_script.uses_menu())


func can_phase_walls() -> bool:
	# Phase può venire da passive (es. Spettro) o da active toggle (es. Vuoto).
	if _passive_script != null and _passive_script.has_method("can_phase_walls") and bool(_passive_script.can_phase_walls()):
		return true
	if _active_script != null and _active_script != _passive_script \
			and _active_script.has_method("can_phase_walls") and bool(_active_script.can_phase_walls()):
		return true
	return false


func can_enter_wall_at(map: Node, target: Vector2i) -> bool:
	if not can_phase_walls():
		return false
	if _passive_script != null and _passive_script.has_method("can_enter_wall_at"):
		return bool(_passive_script.call("can_enter_wall_at", map, target))
	if _active_script != null and _active_script != _passive_script \
			and _active_script.has_method("can_enter_wall_at"):
		return bool(_active_script.call("can_enter_wall_at", map, target))
	return true


func get_detection_range_cap() -> int:
	# La passiva tipicamente determina range di stealth/detection.
	if _passive_script != null and _passive_script.has_method("get_detection_range_cap"):
		var cap: int = int(_passive_script.get_detection_range_cap())
		if cap >= 0:
			return cap
	if _active_script != null and _active_script != _passive_script \
			and _active_script.has_method("get_detection_range_cap"):
		return int(_active_script.get_detection_range_cap())
	return -1


func start_menu(player: Node) -> void:
	_menu_player = player
	if _active_script != null and _active_script.has_method("use_active"):
		_active_script.use_active()


func confirm_menu() -> void:
	if _menu_player and is_instance_valid(_menu_player):
		_menu_player.call("_action_done")
	_menu_player = null


func cancel_menu() -> void:
	_menu_player = null


func register_targeting_overlay(overlay: Node) -> void:
	_targeting_overlay = overlay


func uses_targeting() -> bool:
	var reg: Node = get_node_or_null("/root/ClassRegistry")
	if not reg:
		return false
	var active_data: Dictionary = reg.call("get_active_data", _active_class_id)
	if active_data.is_empty():
		return false
	var target: String = str(active_data.get("target", "self"))
	return target in ["enemy", "tile"]


# [17c] Indica se l'attiva richiede una direzione (freccia) dopo Q.
func uses_direction() -> bool:
	var reg: Node = get_node_or_null("/root/ClassRegistry")
	if not reg:
		return false
	var active_data: Dictionary = reg.call("get_active_data", _active_class_id)
	if active_data.is_empty():
		return false
	return str(active_data.get("target", "self")) == "direction"


# [17c] Esegue l'attiva direzionale con direzione scelta dal player.
func use_active_directional(dir: Vector2i) -> void:
	if not can_use_active():
		return
	if _tracker and not _tracker.call("can_use"):
		EventBus.notification_shown.emit(Notification.warning("Abilità non disponibile."))
		return
	if _active_script != null and _active_script.has_method("use_active_directional"):
		_active_script.use_active_directional(dir)
	if _tracker:
		_tracker.call("record_use")


func start_targeting(player: Node) -> void:
	if _tracker and not _tracker.call("can_use"):
		EventBus.notification_shown.emit(Notification.warning("Abilità non disponibile."))
		return
	if not _targeting_overlay:
		push_error("ClassRuntime: _targeting_overlay non registrato")
		return

	# Prova a ricaricare l'attiva se non è caricata (file aggiunto fuori dall'editor).
	if _active_script == null and not _active_class_id.is_empty():
		set_active_class(_active_class_id)

	_targeting_player = player

	var wm: Node = get_node_or_null("/root/WorldManager")
	var map: Node = wm.call("get_current_map") if wm else null
	if not map:
		EventBus.notification_shown.emit(Notification.warning("Nessuna mappa attiva."))
		_targeting_player = null
		return

	var gs: Node  = get_node_or_null("/root/GameState")
	var pp: Vector2i  = gs.get("player_position") if gs else Vector2i.ZERO
	var attrs: Dictionary = gs.get("effective_attributes") if gs else {}

	var valid: Array[Vector2i] = []
	if _active_script != null:
		var raw: Variant = _active_script.call("compute_valid_targets", map, pp, attrs)
		if raw is Array:
			for v: Variant in raw as Array:
				if v is Vector2i:
					valid.append(v as Vector2i)

	if valid.is_empty():
		EventBus.notification_shown.emit(
			Notification.warning("Nessun bersaglio valido nel raggio."))
		_targeting_player = null
		return

	_targeting_overlay.call("activate", valid)


func confirm_targeting(tile: Vector2i) -> void:
	# [throwables] Lancio di un consumabile offensivo (bomba/fiala).
	if not _pending_throwable_id.is_empty():
		var tid: String = _pending_throwable_id
		_pending_throwable_id = ""
		var throw_rt: Node = get_node_or_null("/root/ThrowableRuntime")
		if throw_rt:
			throw_rt.call("resolve", tid, tile)
		if _targeting_player and is_instance_valid(_targeting_player):
			_targeting_player.call("_action_done")
		_targeting_player = null
		return

	# [M1e+] Se è in corso un targeting per un'ability v5, devia il flow.
	if not _pending_v5_ability_id.is_empty():
		var id: String = _pending_v5_ability_id
		_pending_v5_ability_id = ""
		var ar: Node = get_node_or_null("/root/AbilityRuntime")
		if ar:
			ar.call("cast", id, {"tile": tile})
		if _targeting_player and is_instance_valid(_targeting_player):
			_targeting_player.call("_action_done")
		_targeting_player = null
		return

	if _active_script != null and _active_script.has_method("use_targeted"):
		_active_script.use_targeted(tile)
	elif _active_script == null:
		push_error("ClassRuntime: confirm_targeting senza active script per '%s'" % _active_class_id)
	if _tracker:
		_tracker.call("record_use")
	if _targeting_player and is_instance_valid(_targeting_player):
		_targeting_player.call("_action_done")
	_targeting_player = null


# [M1e+] Apre il targeting overlay per un'ability v5. Calcola i tile validi
# tramite AbilityRuntime e li passa all'overlay esistente.
func start_targeting_v5(player: Node, ability_id: String) -> void:
	if not _targeting_overlay:
		push_error("ClassRuntime: _targeting_overlay non registrato")
		return
	var ar: Node = get_node_or_null("/root/AbilityRuntime")
	if ar == null:
		return
	var valid_raw: Variant = ar.call("compute_valid_targets_for_ability", ability_id)
	var valid: Array[Vector2i] = []
	if valid_raw is Array:
		for v: Variant in valid_raw as Array:
			if v is Vector2i:
				valid.append(v as Vector2i)
	if valid.is_empty():
		EventBus.notification_shown.emit(
			Notification.warning("Nessun bersaglio valido nel raggio."))
		return
	_pending_v5_ability_id = ability_id
	_targeting_player      = player
	var aoe_radius: int = int(ar.call("get_ability_aoe_radius", ability_id))
	_targeting_overlay.call("activate", valid, aoe_radius)


# [throwables] Apre il targeting overlay per il lancio di un consumabile.
func start_targeting_throwable(player: Node, item_id: String) -> void:
	if not _targeting_overlay:
		push_error("ClassRuntime: _targeting_overlay non registrato")
		return
	var throw_rt: Node = get_node_or_null("/root/ThrowableRuntime")
	if throw_rt == null:
		return
	var valid_raw: Variant = throw_rt.call("compute_valid_tiles", item_id)
	var valid: Array[Vector2i] = []
	if valid_raw is Array:
		for v: Variant in valid_raw as Array:
			if v is Vector2i:
				valid.append(v as Vector2i)
	if valid.is_empty():
		EventBus.notification_shown.emit(
			Notification.warning("Nessun bersaglio valido a portata."))
		return
	_pending_throwable_id = item_id
	_targeting_player     = player
	_targeting_overlay.call("activate", valid, int(throw_rt.call("get_aoe_radius", item_id)))


func cancel_targeting() -> void:
	_targeting_player      = null
	_pending_v5_ability_id = ""
	_pending_throwable_id  = ""


func check_entity_at_position(entity: Node, pos: Vector2i) -> void:
	_dispatch("on_entity_at_position", [entity, pos])


# ── Item use ──────────────────────────────────────────────────────────────────

func can_use_item_in_combat() -> bool:
	# Blocco se anche solo uno dei due script lo richiede.
	if _passive_script != null and _passive_script.has_method("blocks_item_use_in_combat") \
			and bool(_passive_script.blocks_item_use_in_combat()):
		return false
	if _active_script != null and _active_script != _passive_script \
			and _active_script.has_method("blocks_item_use_in_combat") \
			and bool(_active_script.blocks_item_use_in_combat()):
		return false
	return true


func on_player_moved() -> void:
	_dispatch("on_player_moved", [])


# [17c] Inoltra l'apply di uno status effect al player ai due script.
func on_status_apply(effect: Dictionary) -> void:
	_dispatch("on_status_apply", [effect])


# [17c] Moltiplicatore complessivo dell'effetto consumabili. I due script
# si compongono moltiplicativamente.
func get_consumable_effect_mult() -> float:
	var mult: float = 1.0
	if _passive_script != null and _passive_script.has_method("get_consumable_effect_mult"):
		mult *= float(_passive_script.get_consumable_effect_mult())
	if _active_script != null and _active_script != _passive_script \
			and _active_script.has_method("get_consumable_effect_mult"):
		mult *= float(_active_script.get_consumable_effect_mult())
	return mult


# ── Connessioni EventBus ──────────────────────────────────────────────────────

func _on_combat_started() -> void:
	on_combat_start()


func _on_map_changed(_map_id: String) -> void:
	on_floor_changed()


func _on_turn_ended(actor: Variant) -> void:
	if not (actor is Node):
		return
	if str((actor as Node).get("faction")) != "player":
		return
	on_turn_end()


func _on_player_moved(_pos: Vector2i) -> void:
	on_player_moved()


# ── Utility ───────────────────────────────────────────────────────────────────

# Chiama `method` su passive_script e active_script (evitando doppio dispatch
# se è la stessa istanza).
func _dispatch(method: String, args: Array) -> void:
	if _passive_script != null and _passive_script.has_method(method):
		_passive_script.callv(method, args)
	if _active_script != null and _active_script != _passive_script \
			and _active_script.has_method(method):
		_active_script.callv(method, args)


func _to_pascal(snake: String) -> String:
	var result := ""
	for part: String in snake.split("_"):
		if not part.is_empty():
			result += part.substr(0, 1).to_upper() + part.substr(1)
	return result
