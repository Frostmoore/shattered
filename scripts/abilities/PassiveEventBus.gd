extends Node

# PassiveEventBus: orchestratore dei buff data-driven con trigger event.
#
# I buff con campo `trigger.event` sono registrati al level-up e scattano
# quando un evento canonico viene emesso (on_kill, on_turn_start, ecc.).
# Il PassiveEventBus mappa gli eventi globali (EventBus) ai trigger.
#
# Schema buff atteso (v5):
#   "trigger": { "event": "on_kill", "filters": { "killer": "player" } }
#   "effects": [...]                            (eseguiti via AbilityRuntime)
#   "handler": { "type": "custom_hook", "hook_id": "..." }   (alternativa)
#
# I custom hook devono essere registrati in HOOK_REGISTRY (whitelist).

# Whitelist degli hook custom (id → script path). Solo per logica non
# esprimibile coi soli effect data-driven (es. scaling sulle stat della
# vittima). Aggiungere qui id → path per abilitarne l'uso dai buff.
const HOOK_REGISTRY: Dictionary = {
	"soul_harvest": "res://scripts/hooks/soul_harvest.gd",
}

# Eventi canonici supportati (per validazione futura nel ClassValidator).
const KNOWN_EVENTS: Array = [
	"on_turn_start", "on_turn_end",
	"on_combat_start", "on_combat_end",
	"on_damage_dealt", "on_damage_taken",
	"on_kill", "on_enemy_killed_nearby",
	"on_status_applied", "on_status_received",
	"on_enter_floor", "on_exit_floor",
	"on_low_hp", "on_spell_cast",
	"on_melee_attack", "on_ranged_attack",
	"on_dodge", "on_block",
	"on_item_used", "on_move",
	"on_class_change",
]

var _trigger_index: Dictionary = {}  # event_name → Array[buff data Dictionary]


func _ready() -> void:
	EventBus.buff_unlocked.connect(func(_a: String, _b: String, _c: int): _recompute_index())
	EventBus.ability_replaced.connect(func(_a: String, _b: String): _recompute_index())
	EventBus.player_class_changed.connect(func(_a: String): _recompute_index())
	call_deferred("_recompute_index")

	# ── Bridge EventBus → passive events canonici ────────────────
	EventBus.combat_started.connect(func(): emit_passive_event("on_combat_start", {}))
	EventBus.combat_ended.connect(func(): emit_passive_event("on_combat_end", {}))
	EventBus.player_turn_started.connect(func(): emit_passive_event("on_turn_start", {}))
	EventBus.turn_ended.connect(_on_turn_ended)
	EventBus.enemy_died.connect(_on_enemy_died)
	EventBus.damage_dealt.connect(func(amt: int, src: String):
		emit_passive_event("on_damage_dealt", {"amount": amt, "source": src}))
	EventBus.damage_taken.connect(func(amt: int):
		emit_passive_event("on_damage_taken", {"amount": amt})
		_maybe_emit_low_hp())
	EventBus.map_changed.connect(func(_id: String): emit_passive_event("on_enter_floor", {}))


# ── Public API ────────────────────────────────────────────────────

# [M5b] Ricostruisce l'indice dei trigger. Chiamato dal SaveManager dopo
# un load (i segnali di unlock non scattano in quel caso).
func recompute() -> void:
	_recompute_index()


# Punto d'ingresso unico per gli eventi passivi. I componenti del gioco
# possono chiamarlo direttamente se serve un trigger non bridged.
func emit_passive_event(event_name: String, data: Dictionary) -> void:
	if not _trigger_index.has(event_name):
		return
	for buff_v: Variant in _trigger_index[event_name]:
		var buff: Dictionary = buff_v as Dictionary
		var trig: Dictionary = buff.get("trigger", {}) as Dictionary
		if not _filters_match(trig.get("filters", null), data):
			continue
		_execute_buff_effects(buff, data)


# ── Index management ──────────────────────────────────────────────

func _recompute_index() -> void:
	_trigger_index.clear()
	var reg: Node = get_node_or_null("/root/BuffRegistry")
	if reg == null:
		return
	for id_v: Variant in GameState.unlocked_buffs:
		var id: String = str(id_v)
		var d: Dictionary = reg.call("get_buff", id) as Dictionary
		if d.is_empty():
			continue
		var trig: Variant = d.get("trigger", null)
		if not trig is Dictionary:
			continue
		var ev: String = str((trig as Dictionary).get("event", ""))
		if ev.is_empty():
			continue
		if not _trigger_index.has(ev):
			_trigger_index[ev] = []
		(_trigger_index[ev] as Array).append(d)


# ── Filter DSL ────────────────────────────────────────────────────

# Filter dict: { key: expected_value }. Match se TUTTI i pair sono
# soddisfatti. expected_value può essere stringa (match exact) o array
# (match se actual è in array).
func _filters_match(filters: Variant, data: Dictionary) -> bool:
	if filters == null:
		return true
	if not filters is Dictionary:
		return true
	for k_v: Variant in (filters as Dictionary).keys():
		var k: String = str(k_v)
		var expected: Variant = (filters as Dictionary)[k]
		var actual: Variant = data.get(k, null)
		if expected is Array:
			var ok: bool = false
			for v: Variant in (expected as Array):
				if str(actual) == str(v):
					ok = true
					break
			if not ok:
				return false
		else:
			if str(actual) != str(expected):
				return false
	return true


# ── Effects dispatch ──────────────────────────────────────────────

func _execute_buff_effects(buff: Dictionary, data: Dictionary) -> void:
	# Custom hook ha priorità sugli effects standard.
	var handler: Variant = buff.get("handler", null)
	if handler is Dictionary:
		var ht: String = str((handler as Dictionary).get("type", ""))
		if ht == "custom_hook":
			_execute_custom_hook(
				str((handler as Dictionary).get("hook_id", "")), data)
			return

	var ar: Node = get_node_or_null("/root/AbilityRuntime")
	if ar == null:
		return
	var fe: Node = get_node_or_null("/root/FormulaEvaluator")
	var ctx: Dictionary = {}
	if fe != null:
		ctx = fe.call("make_ctx_from_gamestate") as Dictionary
	var target_info: Dictionary = {}
	# Costruisci target_info da event payload comune.
	if data.has("victim") and data["victim"] is Node:
		target_info["target_node"] = data["victim"]
	elif data.has("target") and data["target"] is Node:
		target_info["target_node"] = data["target"]

	for eff_v: Variant in (buff.get("effects", []) as Array):
		if not eff_v is Dictionary:
			continue
		ar.call("_apply_effect", eff_v as Dictionary, ctx, target_info, fe)


func _execute_custom_hook(hook_id: String, data: Dictionary) -> void:
	if hook_id.is_empty():
		return
	if not HOOK_REGISTRY.has(hook_id):
		push_warning("PassiveEventBus: hook_id '%s' non whitelistato" % hook_id)
		return
	var script_path: String = str(HOOK_REGISTRY[hook_id])
	var s: Script = load(script_path) as Script
	if s == null:
		push_warning("PassiveEventBus: script hook non caricabile '%s'" % script_path)
		return
	var instance: Object = s.new()
	if instance != null and instance.has_method("execute"):
		instance.call("execute", data)


# ── Bridge handlers ───────────────────────────────────────────────

func _on_turn_ended(actor: Variant) -> void:
	if not (actor is Node):
		return
	var faction: String = str((actor as Node).get("faction"))
	if faction == "player":
		emit_passive_event("on_turn_end", {})


func _on_enemy_died(enemy: Node) -> void:
	# Il killer è quasi sempre il player nel flusso attuale; estendere
	# se i compagni potessero accreditare kill al player.
	emit_passive_event("on_kill", {"killer": "player", "victim": enemy})


func _maybe_emit_low_hp() -> void:
	# Soglia 30% per convenzione (matchare con le condition tipiche).
	var hp: int = int(GameState.player_stats.get("hp", 1))
	var max_hp: int = int(GameState.player_stats.get("max_hp", 1))
	if max_hp <= 0:
		return
	if float(hp) / float(max_hp) < 0.3:
		emit_passive_event("on_low_hp", {"hp_percent": float(hp) / float(max_hp) * 100.0})
