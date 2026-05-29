extends Node2D

const BASE__cell: int = 16
const BASE__font_size: int = 13
const BASE__baseline_y: int = 12

var _cell: int = 16
var _font_size: int = 13
var _baseline_y: int = 12

var _font: SystemFont


func _ready() -> void:
	z_index = -5
	_font = SystemFont.new()
	_font.font_names = PackedStringArray([
		"Courier New", "Courier", "Consolas",
		"DejaVu Sans Mono", "Liberation Mono", "Lucida Console"
	])
	_font.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	_font.hinting      = TextServer.HINTING_NONE
	_update_sizes()
	EventBus.player_moved.connect(_on_redraw_needed)
	EventBus.map_changed.connect(_on_redraw_needed)
	EventBus.enemy_died.connect(_on_redraw_needed)
	EventBus.turn_ended.connect(_on_redraw_needed)
	EventBus.day_slot_changed.connect(_on_redraw_needed)
	EventBus.settings_changed.connect(_on_settings_changed)


func _update_sizes() -> void:
	var z: float = SettingsManager.zoom_level
	_cell       = int(BASE__cell * z)
	_font_size  = int(BASE__font_size * z)
	_baseline_y = int(BASE__baseline_y * z)


func _on_settings_changed(_ignore: Variant = null) -> void:
	_update_sizes()
	queue_redraw()


func _on_redraw_needed(_arg: Variant = null) -> void:
	queue_redraw()


func _draw() -> void:
	var map: BaseMap = get_parent() as BaseMap
	if map == null or _font == null:
		return

	# [redesign-v2 Fase 8] Overworld v2: branch dedicato.
	if map.map_type == "overworld":
		_draw_overworld(map)
		return

	var theme: Dictionary = _get_theme(map.map_type)
	draw_rect(Rect2(0, 0, map.map_width * _cell, map.map_height * _cell), theme["bg"])

	# Night overlay mode: village/city with active lights.
	# Tiles are drawn at full color; a per-tile black gradient overlay is applied on top.
	# Player and each light source cast a circular gradient (0.0 at center → 0.85 at edge).
	var night_overlay_mode: bool = map._lights_active and map.map_type in ["village", "city"]

	# Dungeon: traditional binary FOV dim.
	var use_fov: bool = map.map_type == "dungeon"

	var tile_overlay: Dictionary = {}   # Vector2i → float (only populated in night_overlay_mode)
	if night_overlay_mode:
		_fill_overlay(map, tile_overlay, GameState.player_position, GameBalance.FOV_RADIUS)
		for ls: Dictionary in map._light_sources:
			_fill_overlay(map, tile_overlay, ls["pos"] as Vector2i, int(ls["radius"]))

	for y: int in range(map.map_height):
		for x: int in range(map.map_width):
			var pos: Vector2i = Vector2i(x, y)
			var visible: int = map.is_tile_visible(pos)
			var seen: int    = map.is_tile_seen(pos)

			if use_fov and seen == 0:
				continue  # never seen — leave as background (dark, dungeon only)

			var dim: bool = use_fov and visible == 0  # dungeon: seen but not in FOV

			var ch: String
			var col: Color

			if map.is_blocked_tile(pos):
				ch  = theme["wall_char"]
				col = theme["wall_color"]
			else:
				var trans: Variant = map.get_transition_at(pos)
				if trans != null:
					var t: Dictionary = trans as Dictionary
					var stair_type: String = str(t.get("stair_type", ""))
					if stair_type == "down":
						ch  = ">"
						col = Color(1.0, 0.48, 0.12, 1)
					elif stair_type == "up":
						ch  = "<"
						col = Color(0.42, 0.95, 0.42, 1)
					else:
						match str(t.get("target_type", "")):
							"village":
								ch  = "V"
								col = Color(1.0, 0.88, 0.22, 1)
							"dungeon":
								ch  = ">"
								col = Color(1.0, 0.48, 0.12, 1)
							_:
								ch  = "<"
								col = Color(0.42, 0.95, 0.42, 1)
				elif map.has_save_point_at(pos):
					ch  = "Ω"
					col = Color(0.4, 0.88, 0.95, 1)
				else:
					ch  = theme["floor_char"]
					col = theme["floor_color"]

			if dim:
				col = col * GameBalance.FOV_MEMORY_ALPHA
				col.a = 1.0

			draw_string(
				_font,
				Vector2(x * _cell, y * _cell + _baseline_y),
				ch,
				HORIZONTAL_ALIGNMENT_CENTER,
				_cell, _font_size,
				col
			)

			if night_overlay_mode:
				var ov: float = tile_overlay.get(pos, 0.85) as float
				if ov > 0.0:
					draw_rect(Rect2(x * _cell, y * _cell, _cell, _cell), Color(0.0, 0.0, 0.0, ov))

	# Corpses
	_draw_corpses(map, use_fov, tile_overlay if night_overlay_mode else {})

	# Entities
	_draw_entities(map, use_fov, tile_overlay if night_overlay_mode else {})

	# Light source glyphs always on top (full brightness, never overlaid)
	if map._lights_active:
		for ls: Dictionary in map._light_sources:
			var lp: Vector2i = ls["pos"] as Vector2i
			var lc: Color = ls.get("color", Color(1.0, 0.82, 0.20)) as Color
			draw_string(_font,
				Vector2(lp.x * _cell, lp.y * _cell + _baseline_y),
				"*", HORIZONTAL_ALIGNMENT_CENTER, _cell, _font_size, lc)


# Fills overlay[pos] = min(current, gradient_alpha) for all tiles in radius with LOS from origin.
func _fill_overlay(map: BaseMap, overlay: Dictionary, origin: Vector2i, radius: int) -> void:
	overlay[origin] = 0.0
	for dy: int in range(-radius, radius + 1):
		for dx: int in range(-radius, radius + 1):
			if dx * dx + dy * dy > radius * radius:
				continue
			var tp := Vector2i(origin.x + dx, origin.y + dy)
			if tp.x < 0 or tp.y < 0 or tp.x >= map.map_width or tp.y >= map.map_height:
				continue
			if not map.has_line_of_sight(origin, tp):
				continue
			var dist: float = Vector2(float(dx), float(dy)).length()
			var alpha: float = 0.85 * (dist / float(radius))
			if not overlay.has(tp) or (overlay[tp] as float) > alpha:
				overlay[tp] = alpha


func _draw_corpses(map: BaseMap, use_fov: bool, tile_overlay: Dictionary) -> void:
	var night_overlay_mode: bool = not tile_overlay.is_empty()
	for corpse: Dictionary in map._corpses:
		var pos: Vector2i = corpse["pos"] as Vector2i
		var col: Color    = corpse["color"] as Color
		if use_fov:
			if map.is_tile_seen(pos) == 0:
				continue
			if map.is_tile_visible(pos) == 0:
				col = col * GameBalance.FOV_MEMORY_ALPHA
				col.a = 1.0
		elif night_overlay_mode:
			var ov: float = tile_overlay.get(pos, 0.85) as float
			col = col.darkened(ov * 0.8)
		draw_string(
			_font,
			Vector2(pos.x * _cell, pos.y * _cell + _baseline_y),
			"_",
			HORIZONTAL_ALIGNMENT_CENTER,
			_cell, _font_size,
			col
		)


func _draw_entities(map: BaseMap, use_fov: bool, tile_overlay: Dictionary) -> void:
	var night_overlay_mode: bool = not tile_overlay.is_empty()
	for child: Node in map.get_children():
		if not (child is Entity) or child is Player:
			continue
		var entity: Entity = child as Entity
		if entity.is_dead:
			entity.visible = false
			entity.modulate = Color.WHITE
			continue

		if night_overlay_mode:
			var ov: float = tile_overlay.get(entity.grid_position, 0.85) as float
			if entity is NPC or entity is Enemy or entity is Ally:
				entity.visible = ov < 0.5
				entity.modulate = Color.WHITE
			else:
				entity.visible = true
				entity.modulate = Color.WHITE.darkened(ov * 0.8)
		elif use_fov:
			# Dungeon: mostra solo se la tile è nel FOV corrente
			entity.visible = map.is_tile_visible(entity.grid_position) > 0
			entity.modulate = Color.WHITE
		else:
			# Giorno in villaggio/città/edificio: sempre visibile
			entity.visible = true
			entity.modulate = Color.WHITE


# ── [redesign-v2 Fase 8] Overworld v2 rendering ─────────────────────────────
# Itera solo viewport visible rect (non tutti i 90k tile).
# Tile da WorldData, FOW da WorldData.world_revealed_tiles bitmask.

const _OvConstsR = preload("res://scripts/world/OverworldConstants.gd")
const _SiteCls   = preload("res://scripts/world/Site.gd")

# Simboli sito per type
const _SITE_GLYPHS: Dictionary = {
	"city":             "★",
	"settlement":       "□",
	"dungeon_entrance": "▼",
	"wild":             "?",
}
const _SITE_COLORS: Dictionary = {
	"city":             Color(1.00, 0.85, 0.20),
	"settlement":       Color(0.92, 0.92, 0.92),
	"dungeon_entrance": Color(0.95, 0.30, 0.30),
	"wild":             Color(0.70, 0.50, 0.95),
}

# Bg colore overworld
const _OW_BG: Color = Color(0.04, 0.07, 0.10, 1.0)
const _OW_SEA: Color = Color(0.15, 0.35, 0.70, 1.0)
# Replica del FOV_RADIUS_OW di OverworldMap per evitare cross-class reference
# (LSP cache su class_name può ritardare). Tenere sincronizzato.
const _OW_FOV_RADIUS: int = 12


func _draw_overworld(map: BaseMap) -> void:
	draw_rect(Rect2(0, 0, map.map_width * _cell, map.map_height * _cell), _OW_BG)

	# [redesign-v2 Fase 8 hotfix2] Calcolo viewport rect direttamente dal player
	# (camera2D follow lo tiene centrato). Il canvas_transform al primo draw post-
	# load può non essere ancora sincronizzato → tutto nero. Player position +
	# viewport size è più robusto.
	var p: Vector2i = GameState.player_position
	var viewport_size: Vector2 = get_viewport_rect().size
	var half_tiles_x: int = int(ceil(viewport_size.x / float(_cell) * 0.5)) + 2
	var half_tiles_y: int = int(ceil(viewport_size.y / float(_cell) * 0.5)) + 2
	var x0: int = max(0, p.x - half_tiles_x)
	var y0: int = max(0, p.y - half_tiles_y)
	var x1: int = min(map.map_width - 1, p.x + half_tiles_x)
	var y1: int = min(map.map_height - 1, p.y + half_tiles_y)

	var fov2: int = _OW_FOV_RADIUS * _OW_FOV_RADIUS

	for y in range(y0, y1 + 1):
		var row_off: int = y * map.map_width
		for x in range(x0, x1 + 1):
			var i: int = row_off + x
			# FOW: skip se mai esplorato
			if not WorldData.is_tile_revealed(x, y):
				continue
			var eco: int = WorldData.ecoregion[i]
			var f: int   = WorldData.flags[i]
			var ch: String
			var col: Color

			# Sea / Lake → bg solido (no char)
			if eco == _OvConstsR.Ecoregion.SEA:
				draw_rect(Rect2(x * _cell, y * _cell, _cell, _cell), _OW_SEA)
				continue
			if eco == _OvConstsR.Ecoregion.LAKE:
				draw_rect(Rect2(x * _cell, y * _cell, _cell, _cell),
						_OvConstsR.ECOREGION_COLORS.get("lake", Color(0.20, 0.40, 0.65)) as Color)
				continue

			# Ordine overlay: road > bridge > big_river > river > ecoregion
			if (f & WorldData.FLAG_ROAD) != 0:
				ch  = _OvConstsR.ROAD_CHAR
				col = _OvConstsR.ROAD_COLOR
			elif (f & WorldData.FLAG_BRIDGE) != 0:
				ch  = _OvConstsR.BRIDGE_CHAR
				col = _OvConstsR.BRIDGE_COLOR
			elif (f & WorldData.FLAG_BIG_RIVER) != 0:
				ch  = _OvConstsR.BIG_RIVER_CHAR
				col = _OvConstsR.BIG_RIVER_COLOR
			elif (f & WorldData.FLAG_RIVER) != 0:
				ch  = _OvConstsR.RIVER_CHAR
				col = _OvConstsR.RIVER_COLOR
			else:
				var eco_name: String = _OvConstsR.ECOREGION_NAMES[eco]
				ch  = str(_OvConstsR.ECOREGION_CHARS.get(eco_name, "."))
				col = _OvConstsR.ECOREGION_COLORS.get(eco_name, Color.MAGENTA) as Color

			# Dim se fuori dal FOV corrente (memoria FOW)
			var dx: int = x - p.x
			var dy: int = y - p.y
			if dx * dx + dy * dy > fov2:
				col = col * 0.55
				col.a = 1.0

			draw_string(_font, Vector2(x * _cell, y * _cell + _baseline_y),
					ch, HORIZONTAL_ALIGNMENT_CENTER, _cell, _font_size, col)

	# Site overlay (solo scoperti)
	for s_v in WorldData.sites:
		var site: Site = s_v as Site
		if not site.discovered:
			continue
		var sp: Vector2i = site.position
		if sp.x < x0 or sp.x > x1 or sp.y < y0 or sp.y > y1:
			continue
		var glyph: String = str(_SITE_GLYPHS.get(site.site_type, "*"))
		var scol: Color = _SITE_COLORS.get(site.site_type, Color.MAGENTA) as Color
		var dx: int = sp.x - p.x
		var dy: int = sp.y - p.y
		if dx * dx + dy * dy > fov2:
			scol = scol * 0.65
			scol.a = 1.0
		draw_string(_font, Vector2(sp.x * _cell, sp.y * _cell + _baseline_y),
				glyph, HORIZONTAL_ALIGNMENT_CENTER, _cell, _font_size, scol)


func _get_theme(map_type: String) -> Dictionary:
	match map_type:
		"overworld":
			return {
				"bg":          Color(0.02, 0.06, 0.02, 1),
				"floor_char":  ",",
				"floor_color": Color(0.20, 0.42, 0.10, 1),
				"wall_char":   "^",
				"wall_color":  Color(0.50, 0.44, 0.28, 1),
			}
		"village":
			return {
				"bg":          Color(0.06, 0.05, 0.03, 1),
				"floor_char":  ".",
				"floor_color": Color(0.50, 0.42, 0.28, 1),
				"wall_char":   "#",
				"wall_color":  Color(0.75, 0.64, 0.46, 1),
			}
		"building":
			return {
				"bg":          Color(0.05, 0.04, 0.03, 1),
				"floor_char":  ".",
				"floor_color": Color(0.55, 0.48, 0.35, 1),
				"wall_char":   "#",
				"wall_color":  Color(0.65, 0.55, 0.40, 1),
			}
		_:  # dungeon + fallback
			return {
				"bg":          Color(0.03, 0.02, 0.04, 1),
				"floor_char":  ".",
				"floor_color": Color(0.28, 0.22, 0.33, 1),
				"wall_char":   "#",
				"wall_color":  Color(0.48, 0.42, 0.54, 1),
			}
