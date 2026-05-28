extends Node
# Gestisce la condizione meteo globale e gli aggiornamenti giornalieri.
# Triggerato da TimeManager.advance() al cambio giorno.
#
# [redesign-v2 Fase 2 — display only]
# Il meteo è puramente cosmetico: rolling giornaliero + HUD display.
# Nessun moltiplicatore meccanico (no movement cost, no NeedsManager,
# no encounter modifier, no temperature). WEATHER_MOVE_MULT,
# WEATHER_TEMP_OFFSETS, WEATHER_FOW_PENALTY in OverworldConstants
# restano definite ma non più referenziate dal gameplay.

const _OvConsts = preload("res://scripts/world/OverworldConstants.gd")


func _ready() -> void:
	# Inizializza con meteo di default per la stagione corrente (se non già caricato dal save)
	if GameState.weather_day < 0:
		GameState.current_weather = _OvConsts.Weather.SERENO
		GameState.weather_day = TimeManager.get_absolute_day()


func maybe_update_weather() -> void:
	# Chiamato da TimeManager.advance() al cambio giorno
	var today: int = TimeManager.get_absolute_day()
	if GameState.weather_day == today:
		return  # già aggiornato oggi
	GameState.weather_day = today

	# Persistenza: 70% di probabilità di mantenere il meteo del giorno precedente
	if randf() < _OvConsts.WEATHER_PERSISTENCE:
		return

	var season: int = TimeManager.get_current_season()
	var new_weather: int = _roll_weather(season)
	_set_weather(new_weather)


# ── API debug / set forzato ───────────────────────────────────────────────────

func force_weather(weather_id: int) -> void:
	# Forza il meteo (DebugScreen / quest scripted)
	_set_weather(weather_id)
	GameState.weather_day = TimeManager.get_absolute_day()


func get_current_weather() -> int:
	return GameState.current_weather


func get_weather_name() -> String:
	return LocaleManager.t(_OvConsts.WEATHER_KEYS[GameState.current_weather])


# ── Internals ────────────────────────────────────────────────────────────────

func _set_weather(new_weather: int) -> void:
	if new_weather == GameState.current_weather:
		return
	GameState.current_weather = new_weather
	EventBus.weather_changed.emit(new_weather)


func _roll_weather(season: int) -> int:
	# Pesi per stagione: [Sereno, Pioggia, Tempesta, Neve]
	var weights: Array = _OvConsts.WEATHER_WEIGHTS_BY_SEASON[season]
	# Neve va scalata a Pioggia se l'ecoregione corrente non la permette
	var eco: String = GameState.current_ecoregion
	var snow_w: int = int(weights[3])
	var rain_w: int = int(weights[1])
	if snow_w > 0 and eco != "" and not _OvConsts.snow_allowed_in(eco):
		rain_w += snow_w
		snow_w = 0
	var total: int = int(weights[0]) + rain_w + int(weights[2]) + snow_w
	if total <= 0:
		return _OvConsts.Weather.SERENO

	var roll: int = randi() % total
	var cum: int = int(weights[0])
	if roll < cum:
		return _OvConsts.Weather.SERENO
	cum += rain_w
	if roll < cum:
		return _OvConsts.Weather.PIOGGIA
	cum += int(weights[2])
	if roll < cum:
		return _OvConsts.Weather.TEMPESTA
	return _OvConsts.Weather.NEVE
