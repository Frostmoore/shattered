extends Node2D

const BASE__cell: int = 16
const BASE__font_size: int = 13
const BASE__baseline_y: int = 12

var _cell: int = 16
var _font_size: int = 13
var _baseline_y: int = 12

var _font: SystemFont

const _SPRITE_DIR := "res://assets/sprites/dungeon/"
const _SPRITE_MAP_PATH := "res://assets/sprites/dungeon/sprite_map.json"
# [sprite] mappa EDITABILE chiave→file (da sprite_map.json): {tiles:{}, entities:{}}.
var _sprite_map: Dictionary = {"tiles": {}, "entities": {}, "autotile": {}}
# [autotile] cache materiale → { idx(1..N): AtlasTexture } (sheet 4×5 affettata 1 volta).
var _autotile: Dictionary = {}
# [sprite] cache value(cat*16+var) → Texture2D | null.
var _tile_textures: Dictionary = {}
# [sprite] cache chiave-entità → Texture2D | null.
var _entity_textures: Dictionary = {}
# [FOW] celle "disegnabili" del dungeon = pavimenti + muri ADIACENTI al pavimento.
# La roccia profonda (oltre i muri di confine) resta nera. Calcolato una volta per mappa.
var _renderable: Dictionary = {}
var _renderable_built: bool = false

# [FOV gradiente] Falloff del buio (dungeon + città notte): alpha = MAX_DARK·(dist/radius)^EXP.
# EXP > 1 → centro luminoso a lungo e bordo che precipita nel buio (FOV "aggressivo"
# alle distanze estreme). Il buio è disegnato come gradiente LISCIO (quad per cella con
# alpha interpolato ai 4 vertici), non più a celle piatte.
const _GRAD_MAX_DARK: float = 0.97   # buio massimo al raggio pieno (quasi nero)
const _GRAD_EXP: float      = 2.6    # curvatura: più alto = bordo più scuro/aggressivo
const _GRAD_MEMORY: float   = 0.82   # tile viste ma fuori dal FOV (memoria, piatta)
const _GRAD_DEFAULT: float  = 0.85   # default per celle senza dato (per lo smoothing)


func _ready() -> void:
	z_index = -5
	# [sprite] pixel-art crisp anche scalando 32→cell (no blur).
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite_map = _load_sprite_map()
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

	# Gradiente di oscurità: villaggi/città di NOTTE e DUNGEON (sempre bui).
	# Le tile esplorate sono disegnate a colori pieni; un rettangolo nero per-tile le
	# scurisce in base alla distanza dalle LUCI (player FOV + sorgenti/torce, con LOS):
	# 0.0 al centro → 0.85 al bordo; le tile non illuminate restano scure (memoria).
	var night_overlay_mode: bool = map._lights_active and map.map_type in ["village", "city"]
	var use_fov: bool = map.map_type == "dungeon"          # FOW: salta le tile mai viste
	var use_sprites: bool = map.map_type == "dungeon"
	var gradient_mode: bool = night_overlay_mode or use_fov

	var tile_overlay: Dictionary = {}   # Vector2i → float (0.0 chiaro … 0.85 buio)
	if gradient_mode:
		_fill_overlay(map, tile_overlay, GameState.player_position, GameBalance.FOV_RADIUS)
		for ls: Dictionary in map._light_sources:
			_fill_overlay(map, tile_overlay, ls["pos"] as Vector2i, int(ls["radius"]))
		# Dungeon: la luce (anche delle torce) vale solo nel FOV CORRENTE; le tile
		# esplorate ma fuori vista restano un buio uniforme di memoria (niente glow a distanza).
		if use_fov:
			for t: Vector2i in tile_overlay.keys():
				if map.is_tile_visible(t) == 0:
					tile_overlay[t] = _GRAD_MEMORY

	# [FOW] Calcola una volta il footprint scavato (pavimenti + muri di confine).
	if use_fov and not _renderable_built:
		_build_renderable(map)
		_renderable_built = true

	for y: int in range(map.map_height):
		for x: int in range(map.map_width):
			var pos: Vector2i = Vector2i(x, y)
			# [FOW] Disegna solo il layout SCAVATO (pavimenti + muri di confine); la
			# roccia profonda oltre i muri resta NERA. Nessuna scoperta progressiva: il
			# layout è già visibile, dimmato dal gradiente fuori dal FOV (come in città).
			# La FOW vive solo nella minimap (is_tile_seen) e per le entità (solo nel FOV).
			if use_fov and not _renderable.has(pos):
				continue

			var ch: String
			var col: Color
			var skip_glyph: bool = false

			# [sprite] Setup comune + terreno BASE (pavimenti/muri/voragine).
			# skip_glyph viene deciso DENTRO i rami (così scale/save/overlay non
			# vengono soppressi per errore).
			var cell_rect := Rect2(x * _cell, y * _cell, _cell, _cell)
			var smod: Color = Color.WHITE   # gradiente applicato dopo via tile_overlay
			var base_drawn: bool = false
			if use_sprites:
				var bv: int = map.get_base_tile(x, y)
				# [autotile base] voragine (cat 7) / muri (cat 1-2) / pavimenti (cat 0)
				# usano lo stesso autotiling 16-tile (membership per CLASSE: chasm/wall/
				# floor); ogni tipo specifico (es. wall_moss) sceglie la propria sheet.
				# Tutto il resto (sentiero/solco/staccionata…) = tile singolo.
				var bcat: int = bv >> 4
				var base_tex: Texture2D = null
				if bcat == 7:
					base_tex = _autotile_sprite(map, pos, "chasm", "chasm")
				elif _FLOOR_MAT.has(bv):
					base_tex = _autotile_sprite(map, pos, _FLOOR_MAT[bv], "floor")
				elif _WALL_MAT.has(bv):
					base_tex = _autotile_sprite(map, pos, _WALL_MAT[bv], "wall")
				if base_tex == null:
					base_tex = _tile_sprite(bv)
				if base_tex != null:
					draw_texture_rect(base_tex, cell_rect, false, smod)
					base_drawn = true

			if map.is_blocked_tile(pos):
				if base_drawn:
					skip_glyph = true   # muro/voragine: la sprite copre tutto
				else:
					var tw: Array = _tile_render(map, pos)
					if not tw.is_empty():
						ch  = tw[0]
						col = tw[1]
					else:
						ch  = theme["wall_char"]
						col = theme["wall_color"]
			else:
				var trans: Variant = map.get_transition_at(pos)
				if trans != null:
					var t: Dictionary = trans as Dictionary
					var stair_type: String = str(t.get("stair_type", ""))
					var sname: String = "stair_down" if stair_type == "down" else ("stair_up" if stair_type == "up" else "")
					var stex: Texture2D = _entity_texture(sname) if (use_sprites and sname != "") else null
					if stex != null:
						draw_texture_rect(stex, cell_rect, false, smod)
						skip_glyph = true
					elif stair_type == "down":
						ch = ">"; col = Color(1.0, 0.48, 0.12, 1)
					elif stair_type == "up":
						ch = "<"; col = Color(0.42, 0.95, 0.42, 1)
					else:
						match str(t.get("target_type", "")):
							"village": ch = "V"; col = Color(1.0, 0.88, 0.22, 1)
							"dungeon": ch = ">"; col = Color(1.0, 0.48, 0.12, 1)
							_:         ch = "<"; col = Color(0.42, 0.95, 0.42, 1)
				elif map.has_save_point_at(pos):
					var svtex: Texture2D = _entity_texture("save_point") if use_sprites else null
					if svtex != null:
						draw_texture_rect(svtex, cell_rect, false, smod)
						skip_glyph = true
					else:
						ch = "Ω"; col = Color(0.4, 0.88, 0.95, 1)
				else:
					var topv: int = map.get_top_tile(x, y)
					var basev: int = map.get_base_tile(x, y)
					if use_sprites and topv >= 0 and topv != basev:
						# overlay sopra il pavimento: acqua/vegetazione = AUTOTILE; detriti = tile singolo.
						var ocat: int = topv >> 4
						var otex: Texture2D
						if ocat == 13:   otex = _autotile_sprite(map, pos, "water", "water")
						elif ocat == 10: otex = _autotile_sprite(map, pos, "vine", "vine")
						else:            otex = _tile_sprite(topv)
						if otex != null:
							draw_texture_rect(otex, cell_rect, false, smod)
							skip_glyph = true
						else:
							var tfo: Array = _tile_render(map, pos)
							if not tfo.is_empty():
								ch = tfo[0]; col = tfo[1]
					elif base_drawn:
						skip_glyph = true   # pavimento nudo → la sprite basta
					else:
						var tf: Array = _tile_render(map, pos)
						if not tf.is_empty():
							ch  = tf[0]
							col = tf[1]
						else:
							ch  = theme["floor_char"]
							col = theme["floor_color"]

			if not skip_glyph:
				draw_string(
					_font,
					Vector2(x * _cell, y * _cell + _baseline_y),
					ch,
					HORIZONTAL_ALIGNMENT_CENTER,
					_cell, _font_size,
					col
				)

			if gradient_mode:
				_draw_gradient_cell(tile_overlay, x, y)

	# Corpses
	_draw_corpses(map, use_fov, tile_overlay if gradient_mode else {})

	# Entities
	_draw_entities(map, use_fov, tile_overlay if gradient_mode else {})

	# [sprite] Torce/sorgenti di luce SOPRA: sprite nei dungeon (sempre), "*" altrove
	# di notte. Solo su tile esplorate (FOW).
	if map._lights_active or map.map_type == "dungeon":
		var torch_tex: Texture2D = _entity_texture("torch")
		for ls: Dictionary in map._light_sources:
			var lp: Vector2i = ls["pos"] as Vector2i
			var lov: float = tile_overlay.get(lp, 0.85) as float   # torce fuori dal FOV = dimmate
			if torch_tex != null:
				draw_texture_rect(torch_tex, Rect2(lp.x * _cell, lp.y * _cell, _cell, _cell), false, Color.WHITE)
				if lov > 0.0:
					draw_rect(Rect2(lp.x * _cell, lp.y * _cell, _cell, _cell), Color(0.0, 0.0, 0.0, lov * 0.5))
			else:
				var lc: Color = ls.get("color", Color(1.0, 0.82, 0.20)) as Color
				draw_string(_font,
					Vector2(lp.x * _cell, lp.y * _cell + _baseline_y),
					"*", HORIZONTAL_ALIGNMENT_CENTER, _cell, _font_size, lc)


# [dungeon-redesign C.1] Glyph/colore della tile più in alto (tile_layers), o []
# se la mappa non ha tile_layers (→ il chiamante usa il tema binario). Gated:
# le mappe esistenti (overworld/città/villaggi) non hanno tile_layers → invariate.
func _tile_render(map: BaseMap, pos: Vector2i) -> Array:
	var v: int = map.get_top_tile(pos.x, pos.y)
	if v < 0:
		return []
	return TileVocabulary.render(v)


# [sprite] Texture2D del tile `value` (cat*16+var) da assets/sprites/dungeon/
# (file `tile_<cat>_<var>.png`), cache-ata. null se il file manca → fallback ASCII.
func _tile_sprite(value: int) -> Texture2D:
	if value < 0:
		return null
	if _tile_textures.has(value):
		return _tile_textures[value] as Texture2D
	var key: String = "%d_%d" % [value >> 4, value & 0xF]
	var fname: String = str((_sprite_map["tiles"] as Dictionary).get(key, "tile_%s.png" % key))
	var tex: Texture2D = _load_sprite(fname)
	_tile_textures[value] = tex
	return tex


# [sprite] Texture2D di un prop/struttura per CHIAVE logica (es. "chest_closed",
# "stair_up", "torch"); filename dal config, default `entity_<key>.png`. Cache-ata.
func _entity_texture(key: String) -> Texture2D:
	if key == "":
		return null
	if _entity_textures.has(key):
		return _entity_textures[key] as Texture2D
	var fname: String = str((_sprite_map["entities"] as Dictionary).get(key, "entity_%s.png" % key))
	var tex: Texture2D = _load_sprite(fname)
	_entity_textures[key] = tex
	return tex


# [sprite] Carica una texture dal nome file in _SPRITE_DIR; "" = nessuna (ASCII).
func _load_sprite(fname: String) -> Texture2D:
	if fname == "":
		return null
	var path: String = _SPRITE_DIR + fname
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	return null


# [sprite] Carica sprite_map.json (editabile) → {tiles:{}, entities:{}}.
func _load_sprite_map() -> Dictionary:
	var out: Dictionary = {"tiles": {}, "entities": {}, "autotile": {}}
	if FileAccess.file_exists(_SPRITE_MAP_PATH):
		var f := FileAccess.open(_SPRITE_MAP_PATH, FileAccess.READ)
		if f != null:
			var parsed: Variant = JSON.parse_string(f.get_as_text())
			f.close()
			if parsed is Dictionary:
				var p := parsed as Dictionary
				for k: String in ["tiles", "entities", "autotile"]:
					if p.get(k) is Dictionary:
						out[k] = p[k]
	return out


# [FOW] Footprint scavato: ogni cella PAVIMENTO + i suoi 8 vicini (muri di confine).
# La roccia profonda (oltre il primo muro) non è renderable → resta nera.
func _build_renderable(map: BaseMap) -> void:
	_renderable.clear()
	for y: int in range(map.map_height):
		for x: int in range(map.map_width):
			# seed = pavimento (non bloccato) OPPURE voragine (feature visibile).
			var seed_cell: bool = not map.is_blocked_tile(Vector2i(x, y))
			if not seed_cell and (map.get_base_tile(x, y) >> 4) == 7:
				seed_cell = true
			if not seed_cell:
				continue
			for dy: int in range(-1, 2):
				for dx: int in range(-1, 2):
					_renderable[Vector2i(x + dx, y + dy)] = true


# [autotile base] valore tile (cat*16+var) → chiave sheet autotile. La CLASSE di
# membership ("wall"/"floor") è invece comune al tipo, così muri/pavimenti diversi
# formano un'unica massa: ogni cella disegna però la propria sheet specifica.
const _WALL_MAT: Dictionary = {
	16: "wall_stone",  # 1_0 pietra grigia
	17: "wall_moss",   # 1_1 pietra muschiosa
	18: "wall_dark",   # 1_2 scuro/crepato
	19: "wall_cave",   # 1_3 roccia di caverna
	32: "wall_wood",   # 2_0 assi di legno
}
const _FLOOR_MAT: Dictionary = {
	0: "floor_dirt",     # 0_0 terra battuta
	1: "floor_stone",    # 0_1 lastre di pietra
	2: "floor_moss",     # 0_2 pietra muschiosa
	3: "floor_sand",     # 0_3 sabbia
	4: "floor_cracked",  # 0_4 pietra scura crepata
}


# [autotile] Sprite di una cella: u/d/l/r = lato "aperto" (vicino NON della CLASSE
# `cls` → c'è il rim). Mappa la combinazione dei 4 lati all'indice 1..16 della sheet
# 4×4 (riga0 1-4, riga1 5-8, riga2 9-12, riga3 13-16); per il "pieno" (idx 16) sceglie
# una VARIANTE (riga 5) con hash deterministico per-cella. `mat` = sheet specifica.
func _autotile_sprite(map: BaseMap, pos: Vector2i, mat: String, cls: String) -> Texture2D:
	var u: bool = not _is_class(map, pos + Vector2i(0, -1), cls)
	var d: bool = not _is_class(map, pos + Vector2i(0, 1), cls)
	var l: bool = not _is_class(map, pos + Vector2i(-1, 0), cls)
	var r: bool = not _is_class(map, pos + Vector2i(1, 0), cls)
	var idx: int = 16
	if u and r and d and l:  idx = 1
	elif u and l and r:      idx = 2
	elif d and l and r:      idx = 3
	elif l and u and d:      idx = 5
	elif r and u and d:      idx = 6
	elif l and r:            idx = 4
	elif u and d:            idx = 7
	elif u and l:            idx = 8
	elif u and r:            idx = 9
	elif d and l:            idx = 10
	elif d and r:            idx = 11
	elif u:                  idx = 12
	elif r:                  idx = 13
	elif d:                  idx = 14
	elif l:                  idx = 15
	if idx == 16:
		var fc: int = _mat_fill_count(mat)
		if fc > 1:
			idx = 16 + (_cell_hash(pos) % fc)
	return _mat_texture(mat, idx)


# Appartenenza di una cella a una CLASSE di materiale (per il calcolo dei 4 lati
# aperti). chasm/floor = base layer; water/vine = overlay; wall = base cat 1 O 2
# (l'intera massa muraria, così muri di tipo diverso si connettono senza rim).
# Fuori mappa: per "wall" = muro (la massa prosegue oltre il bordo, niente rim sui
# muri di confine); per le altre classi = NON materiale (orlo al margine mappa).
func _is_class(map: BaseMap, p: Vector2i, cls: String) -> bool:
	if p.x < 0 or p.y < 0 or p.x >= map.map_width or p.y >= map.map_height:
		return cls == "wall"
	match cls:
		"chasm": return (map.get_base_tile(p.x, p.y) >> 4) == 7
		"floor": return (map.get_base_tile(p.x, p.y) >> 4) == 0
		"water": return (map.get_top_tile(p.x, p.y) >> 4) == 13
		"vine":  return (map.get_top_tile(p.x, p.y) >> 4) == 10
		"wall":
			var c: int = map.get_base_tile(p.x, p.y) >> 4
			return c == 1 or c == 2
	return false


# AtlasTexture del tile `idx` del materiale (slicing lazy + cache).
func _mat_texture(mat: String, idx: int) -> Texture2D:
	if not _autotile.has(mat):
		_autotile[mat] = _build_autotile(mat)
	return (_autotile[mat] as Dictionary).get(idx, null) as Texture2D


# Numero di varianti del "pieno" (idx 16..N): righe extra oltre le 4 dell'autotile.
func _mat_fill_count(mat: String) -> int:
	if not _autotile.has(mat):
		_autotile[mat] = _build_autotile(mat)
	return maxi(1, (_autotile[mat] as Dictionary).size() - 15)


# Affetta la sheet del materiale (4 colonne × N righe) in 4*N AtlasTexture (idx 1..4N).
# Righe 1-4 = i 16 tile autotile; righe extra = varianti del "pieno". ts = larghezza/4.
func _build_autotile(mat: String) -> Dictionary:
	var out: Dictionary = {}
	var fname: String = str((_sprite_map.get("autotile", {}) as Dictionary).get(mat, "%s_autotile.png" % mat))
	var sheet: Texture2D = _load_sprite(fname)
	if sheet == null:
		return out
	@warning_ignore("integer_division")
	var ts: int = sheet.get_width() / 4
	if ts <= 0:
		return out
	@warning_ignore("integer_division")
	var rows: int = sheet.get_height() / ts
	for i: int in range(4 * rows):
		var atex := AtlasTexture.new()
		atex.atlas = sheet
		@warning_ignore("integer_division")
		var row: int = i / 4
		atex.region = Rect2((i % 4) * ts, row * ts, ts, ts)
		out[i + 1] = atex
	return out


# Hash deterministico per-cella (per scegliere la variante del "pieno").
func _cell_hash(p: Vector2i) -> int:
	return absi(p.x * 374761393 + p.y * 668265263)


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
			# Falloff aggressivo: centro luminoso, bordo che precipita nel buio.
			var alpha: float = _GRAD_MAX_DARK * pow(clampf(dist / float(radius), 0.0, 1.0), _GRAD_EXP)
			if not overlay.has(tp) or (overlay[tp] as float) > alpha:
				overlay[tp] = alpha


# [FOV gradiente liscio] Disegna il buio di UNA cella come quad nero con alpha
# interpolato ai 4 vertici → niente più "scalini" tra celle (gradiente radiale vero).
func _draw_gradient_cell(tile_overlay: Dictionary, x: int, y: int) -> void:
	var a_tl: float = _vov(tile_overlay, x, y)
	var a_tr: float = _vov(tile_overlay, x + 1, y)
	var a_br: float = _vov(tile_overlay, x + 1, y + 1)
	var a_bl: float = _vov(tile_overlay, x, y + 1)
	if a_tl <= 0.0 and a_tr <= 0.0 and a_br <= 0.0 and a_bl <= 0.0:
		return
	var x0: float = float(x * _cell)
	var y0: float = float(y * _cell)
	var x1: float = x0 + float(_cell)
	var y1: float = y0 + float(_cell)
	var pts := PackedVector2Array([
		Vector2(x0, y0), Vector2(x1, y0), Vector2(x1, y1), Vector2(x0, y1)
	])
	var cols := PackedColorArray([
		Color(0.0, 0.0, 0.0, a_tl), Color(0.0, 0.0, 0.0, a_tr),
		Color(0.0, 0.0, 0.0, a_br), Color(0.0, 0.0, 0.0, a_bl)
	])
	draw_polygon(pts, cols)


# Alpha del buio a un VERTICE di griglia (vx,vy) = media delle (max 4) celle adiacenti
# (default _GRAD_DEFAULT). I vertici condivisi danno lo STESSO valore alle celle vicine
# → continuità C0 (nessuna cucitura) e gradiente liscio.
func _vov(tile_overlay: Dictionary, vx: int, vy: int) -> float:
	var s: float = 0.0
	s += float(tile_overlay.get(Vector2i(vx - 1, vy - 1), _GRAD_DEFAULT))
	s += float(tile_overlay.get(Vector2i(vx,     vy - 1), _GRAD_DEFAULT))
	s += float(tile_overlay.get(Vector2i(vx - 1, vy),     _GRAD_DEFAULT))
	s += float(tile_overlay.get(Vector2i(vx,     vy),     _GRAD_DEFAULT))
	return s * 0.25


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

		# Visibilità/modulate: gradiente (città notte / dungeon) o FOV binario.
		var vis: bool = true
		var mod: Color = Color.WHITE
		if night_overlay_mode:
			var ov: float = tile_overlay.get(entity.grid_position, 0.85) as float
			if use_fov:
				vis = map.is_tile_visible(entity.grid_position) > 0   # dungeon: solo FOV corrente
			elif entity is NPC or entity is Enemy or entity is Ally:
				vis = ov < 0.5                                        # città notte: nemici se illuminati
			mod = Color.WHITE.darkened(ov * 0.8)                     # scurito dal gradiente
		elif use_fov:
			vis = map.is_tile_visible(entity.grid_position) > 0

		# [sprite] Porta segreta NON scoperta → indistinguibile da un muro (sprite
		# del muro adiacente, se disponibile).
		if entity is SecretDoor and not (entity as SecretDoor).discovered:
			var wtex: Texture2D = _adjacent_wall_sprite(map, entity.grid_position)
			if wtex != null:
				entity.visible = false
				if vis:
					var gp0: Vector2i = entity.grid_position
					draw_texture_rect(wtex, Rect2(gp0.x * _cell, gp0.y * _cell, _cell, _cell), false, mod)
				continue
			entity.visible = vis
			entity.modulate = mod
			continue

		# [sprite] prop/struttura con sprite → disegna la sprite, nascondi il glyph ASCII.
		var sname: String = _entity_sprite_name(entity)
		var tex: Texture2D = _entity_texture(sname) if sname != "" else null
		if tex != null:
			entity.visible = false
			if vis:
				var gp: Vector2i = entity.grid_position
				draw_texture_rect(tex, Rect2(gp.x * _cell, gp.y * _cell, _cell, _cell), false, mod)
		else:
			entity.visible = vis
			entity.modulate = mod


# [sprite] Nome-file sprite per un'entità-prop (per classe + stato); "" se ASCII.
func _entity_sprite_name(e: Node) -> String:
	if e is Chest:
		return "chest_closed"
	if e is SecretDoor:
		return "secret_revealed" if (e as SecretDoor).discovered else ""
	if e is Door:
		var d := e as Door
		if d.is_open:
			return "door_open"
		return "vaultdoor" if d.is_locked else "door_closed"
	if e is Breakable:
		return "crate" if (e as Breakable).prop_kind == "crate" else "barrel"
	if e is LoreProp:
		match (e as LoreProp).prop_kind:
			"altar": return "altar"
			"tomb":  return "tomb"
			_:       return "inscription"
	if e is VaultKey:
		return "vault_key"
	return ""


# [sprite] Texture del muro di una cella bloccata adiacente (per mimetizzare le segrete).
func _adjacent_wall_sprite(map: BaseMap, gp: Vector2i) -> Texture2D:
	for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var n: Vector2i = gp + d
		if map.is_blocked_tile(n):
			var tex: Texture2D = _tile_sprite(map.get_base_tile(n.x, n.y))
			if tex != null:
				return tex
	return null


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
