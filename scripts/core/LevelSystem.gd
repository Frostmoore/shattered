extends Node

# [M4.1] Cap allineato al piano v5: 6 tier × 10 class_level = 60.
const MAX_LEVEL: int = 60

# [M4] Curva XP piecewise per bracket-tier (10 livelli ciascuno). Ogni tier
# ha un costo base + incremento per livello, calibrato sui reward dei nemici
# del tier corrispondente (T1~10, T2~22, T3~44, T4~75, T5~135, T6~250 XP).
# Pacing atteso: ~75-130 kill per tier ai bassi livelli, ~280-350 agli alti.
#   tier_base[t] = XP del primo livello del tier; tier_step[t] = incremento/lv.
const _TIER_BASE: Array[int] = [   30,  150,  450, 1100, 2600, 6000]
const _TIER_STEP: Array[int] = [   10,   30,   60,  120,  250,  600]


func add_xp(amount: int, context: String = "") -> void:
	if amount <= 0 or GameState.level >= MAX_LEVEL:
		return
	var mult: float = FactionEffects.get_xp_multiplier(context)
	var final_amount: int = roundi(float(amount) * mult) if mult != 1.0 else amount
	GameState.xp += final_amount
	EventBus.xp_gained.emit(final_amount)
	_check_level_up()


func xp_for_next_level(level: int) -> int:
	if level >= MAX_LEVEL:
		return 0
	# Tier = bracket di 10 livelli (clamp a 5 per sicurezza oltre cap).
	@warning_ignore("integer_division")
	var tier: int  = clampi((level - 1) / 10, 0, _TIER_BASE.size() - 1)
	var local: int = (level - 1) % 10   # 0..9 dentro il tier
	return _TIER_BASE[tier] + _TIER_STEP[tier] * local


func get_xp_progress() -> float:
	var needed: int = xp_for_next_level(GameState.level)
	if needed <= 0:
		return 1.0
	return clampf(float(GameState.xp) / float(needed), 0.0, 1.0)


func _check_level_up() -> void:
	while GameState.level < MAX_LEVEL:
		var needed: int = xp_for_next_level(GameState.level)
		if GameState.xp < needed:
			break
		GameState.xp -= needed
		GameState.level += 1
		_apply_level_up()


func _apply_level_up() -> void:
	var gains: Dictionary = GameState.apply_level_up_growth()
	GameState.recalculate_derived_stats()
	# Heal all resources to full on level up
	GameState.player_stats["hp"]      = int(GameState.player_stats["max_hp"])
	GameState.player_stats["mp"]      = int(GameState.player_stats["max_mp"])
	GameState.player_stats["stamina"] = int(GameState.player_stats["max_stamina"])
	EventBus.player_leveled_up.emit(GameState.level)
	EventBus.player_stats_changed.emit()
	EventBus.notification_shown.emit(Notification.level_up(GameState.level, gains))
