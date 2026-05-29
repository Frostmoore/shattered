class_name WorldInfoPanel
extends PanelContainer

const _FONT_REG: String = "res://assets/fonts/Roboto-Regular.ttf"

# [redesign-v2 Fase 2b] Glyph + colore per condizione meteo
const _WEATHER_GLYPHS: Array[String] = ["☀", "☂", "⚡", "❄"]
const _WEATHER_COLORS: Array[Color] = [
	Color(0.95, 0.85, 0.35),   # Sereno — giallo caldo
	Color(0.55, 0.75, 0.95),   # Pioggia — blu chiaro
	Color(0.75, 0.55, 0.95),   # Tempesta — viola
	Color(0.92, 0.95, 1.00),   # Neve — bianco freddo
]

var _zone_lbl:    Label = null
var _eco_lbl:     Label = null   # [redesign-v2 Fase 8 hotfix] ecoregione + signoria su overworld
var _weather_lbl: Label = null
var _time_lbl:    Label = null

# Nomi localizzati ecoregione (chiavi ECOREGION_LOCALE_KEYS)
const _ECO_NAMES_IT: Dictionary = {
	"sea":           "Mare",
	"coast":         "Costa",
	"plains":        "Pianura",
	"riverland":     "Fiumi",
	"hills":         "Colline",
	"forest":        "Foresta",
	"dense_forest":  "Foresta Fitta",
	"wetlands":      "Paludi",
	"highlands":     "Altopiano",
	"mountain":      "Montagna",
	"mountain_peak": "Vetta",
	"dry_hills":     "Colline Aride",
}
const _SIGNORIA_NAMES: Dictionary = {
	"cattedra_canone":   "Canone",
	"signoria_almerici": "Almerici",
	"signoria_valtieri": "Valtieri",
	"signoria_malcorvi": "Malcorvi",
}


func _ready() -> void:
	_build_ui()


func _build_ui() -> void:
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.08, 0.08, 0.10, 0.95)
	panel_style.border_color = Color(0.75, 0.62, 0.20, 0.80)
	panel_style.set_border_width_all(0)
	panel_style.border_width_bottom = 1
	add_theme_stylebox_override("panel", panel_style)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left",  6)
	margin.add_theme_constant_override("margin_right", 6)
	margin.add_theme_constant_override("margin_top",   2)
	margin.add_theme_constant_override("margin_bottom", 2)
	add_child(margin)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 12)
	margin.add_child(hbox)

	_zone_lbl = Label.new()
	_zone_lbl.name = "ZoneLabel"
	_zone_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_zone_lbl.add_theme_font_override("font", load(_FONT_REG))
	_zone_lbl.add_theme_font_size_override("font_size", 11)
	_zone_lbl.add_theme_color_override("font_color", Color(0.75, 0.75, 0.75))
	_zone_lbl.text = "—"
	hbox.add_child(_zone_lbl)

	# [redesign-v2 Fase 8 hotfix] Ecoregione + signoria (mostrata solo su overworld)
	_eco_lbl = Label.new()
	_eco_lbl.name = "EcoLabel"
	_eco_lbl.add_theme_font_override("font", load(_FONT_REG))
	_eco_lbl.add_theme_font_size_override("font_size", 11)
	_eco_lbl.add_theme_color_override("font_color", Color(0.55, 0.78, 0.45))
	_eco_lbl.text = ""
	hbox.add_child(_eco_lbl)

	# [redesign-v2 Fase 2b] Meteo: glyph + nome localizzato
	_weather_lbl = Label.new()
	_weather_lbl.name = "WeatherLabel"
	_weather_lbl.add_theme_font_override("font", load(_FONT_REG))
	_weather_lbl.add_theme_font_size_override("font_size", 11)
	_weather_lbl.text = ""
	hbox.add_child(_weather_lbl)

	_time_lbl = Label.new()
	_time_lbl.name = "TimeLabel"
	_time_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_time_lbl.add_theme_font_override("font", load(_FONT_REG))
	_time_lbl.add_theme_font_size_override("font_size", 11)
	_time_lbl.add_theme_color_override("font_color", Color(0.72, 0.60, 0.18))
	hbox.add_child(_time_lbl)


func refresh_zone(map_id: String) -> void:
	if map_id == "":
		_zone_lbl.text = "—"
		return
	var map_data: MapData = LocationRegistry.get_or_generate(map_id)
	if map_data == null:
		_zone_lbl.text = map_id
		return
	var zone_name: String = map_data.metadata.get("name", "")
	if zone_name == "":
		zone_name = LocaleManager.t_or("ZONE_" + map_id.to_upper(), map_id)
	_zone_lbl.text = zone_name


func refresh_time() -> void:
	_time_lbl.text = TimeManager.format_time()


# [redesign-v2 Fase 8 hotfix] Refresh ecoregione + signoria (solo overworld).
func refresh_ecoregion() -> void:
	if GameState.current_map_id != "overworld":
		_eco_lbl.text = ""
		return
	var eco_id: String = GameState.current_ecoregion
	var sig_id: String = GameState.current_signoria_id
	if eco_id == "" and sig_id == "":
		_eco_lbl.text = ""
		return
	var eco_name: String = str(_ECO_NAMES_IT.get(eco_id, eco_id))
	var sig_name: String = str(_SIGNORIA_NAMES.get(sig_id, ""))
	if sig_name != "":
		_eco_lbl.text = "%s · %s" % [eco_name, sig_name]
	else:
		_eco_lbl.text = eco_name


# [redesign-v2 Fase 2b] Refresh display meteo da GameState.current_weather
func refresh_weather() -> void:
	var w: int = clampi(GameState.current_weather, 0, 3)
	var glyph: String = _WEATHER_GLYPHS[w]
	var weather_name: String = LocaleManager.t_or(_OvConsts_get_weather_key(w), "")
	_weather_lbl.text = "%s %s" % [glyph, weather_name]
	_weather_lbl.add_theme_color_override("font_color", _WEATHER_COLORS[w])


func _OvConsts_get_weather_key(idx: int) -> String:
	# Inline mini-lookup per evitare preload di OverworldConstants in questo file
	match idx:
		0: return "WEATHER_SERENO"
		1: return "WEATHER_PIOGGIA"
		2: return "WEATHER_TEMPESTA"
		3: return "WEATHER_NEVE"
	return "WEATHER_SERENO"
