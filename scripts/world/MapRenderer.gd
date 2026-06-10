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
const _OW_SPRITE_DIR := "res://assets/sprites/overworld/"
const _OW_SPRITE_MAP_PATH := "res://assets/sprites/overworld/sprite_map.json"
const _SPRITE_DIR_LOCAL := "res://assets/sprites/local/"
# Dir sprite ATTIVA per questa mappa: dungeon → dungeon/, local map (village/city/building/
# stub) → local/. Selezionata in _ready dal map_type del parent. (Overworld usa _OW_* a parte.)
var _sprite_dir: String = _SPRITE_DIR
# [sprite] mappa EDITABILE chiave→file (da sprite_map.json): {tiles:{}, entities:{}}.
var _sprite_map: Dictionary = {"tiles": {}, "entities": {}, "autotile": {}}
# [autotile] cache materiale → { idx(1..N): AtlasTexture } (sheet 4×5 affettata 1 volta).
var _autotile: Dictionary = {}
# [overworld sprite] cache + config (lazy). _ow_sprites_on: -1 non controllato / 0 no / 1 sì.
var _ow_sprite_map: Dictionary = {"biomes": {}, "autotile": {}, "sites": {}, "bridges": {}}
var _ow_autotile: Dictionary = {}    # mat (feat_*) → { idx: AtlasTexture }
var _ow_eco_sheets: Dictionary = {}  # eco → { idx: AtlasTexture } (varianti bioma)
var _ow_img_cache: Dictionary = {}   # "b<eco>" → Image (sorgente variante-0 per shader/bake)
var _ow_site_tex: Dictionary = {}    # chiave (site/bridge) → Texture2D|null
var _ow_sprites_on: int = -1
var _ow_w: int = 0
var _ow_h: int = 0
# [blend] noise del bake CPU: oggi usato SOLO dall'atlante pavimenti dungeon (_blend_bake);
# l'overworld blenda su GPU (_OW_TERRAIN_SHADER_CODE).
var _ow_noise: FastNoiseLite = null
# [feel] Layer di luce overworld (radiale) che SEGUE la posizione visiva del player (glide),
# al posto del gradiente per-cella nel _draw (che "saltava" di cella in cella). Texture bakata
# una volta (static, in unità-cella); il nodo Sprite la riposiziona/scala ogni frame.
const _OW_LIGHT_R_CELLS: int = 150   # raggio coperto (celle): copre il viewport fino a ~4K
const _OW_LIGHT_TEX_N: int = 512     # risoluzione texture luce
static var _ow_light_tex: Texture2D = null
var _ow_light: Sprite2D = null
var _ow_player: Node2D = null        # ref lazy al player (per la posizione visiva)
# [shader] Terreno overworld su GPU: lo shader blenda i biomi per-pixel (no bake CPU).
const _OW_SHADER_ON: bool = true
const _FLOOR_SHADER_ON: bool = false   # [shader] blend pavimenti dungeon via shader (OFF: troppi artefatti, atlante funziona)
var _ow_biome_map_tex: Texture2D = null      # R8: indice eco per cella (mappa intera)
var _ow_biome_array: Texture2DArray = null   # variant-0 di ogni eco (16×16 per layer)
var _ow_terrain: Sprite2D = null             # quad intera-mappa con lo ShaderMaterial (GPU clippa il fuori-vista)
# [shader] Blend pavimenti dungeon su GPU (come overworld): material-map + texture-array materiali.
var _floor_mat_map_tex: Texture2D = null     # R8: materiale floor per cella interna (255 = bordo/non-floor)
var _floor_mat_array: Texture2DArray = null  # tile interna di ogni materiale _FLOOR_MAT
var _floor_terrain: Sprite2D = null          # quad con lo ShaderMaterial (sotto il _draw: muri/autotile/fog)
var _ow_v0_cache: Dictionary = {}          # eco → PackedByteArray (variante 0 16×16 RGBA, bake veloce)
var _floor_blend_cell_cache: Dictionary = {}  # Vector2i -> Texture2D (cella floor interna blendata ai confini di materiale)
var _floor_tile_cache: Dictionary = {}        # "<mat>#<idx>" -> PackedByteArray (16x16 RGBA del tile, per il blend)
# [perf] Atlante UNICO dei bake del blend pavimenti (costruito a load): tutte le celle in
# una sola texture → draw batched (draw_texture_rect_region) invece di N texture individuali.
var _floor_atlas: Texture2D = null
var _floor_atlas_region: Dictionary = {}      # Vector2i pos -> Rect2 (regione nell'atlante)
var _floor_atlas_built: bool = false
const _OW_BLEND_BAND: float = 0.30      # ampiezza transizione per lato (frazione di tile)
const _OW_BLEND_NOISE_AMP: float = 0.22 # spostamento del confine dal noise (organicità, low-freq)
# SPLAT + DITHER: il peso del crossfade viene perturbato per-pixel da un jitter a rumore
# → la banda non è più una "riga fangosa" uniforme ma una transizione granulosa/organica.
# 0 = solo splat liscio (fangoso ad alto contrasto); alto = confine più granuloso/dithered.
const _OW_DITHER_SPREAD: float = 0.6
# Supersampling del bake delle celle di bordo: la grana del dither è 1/SS della tile (più
# fine dello zoom overworld). Il colore del bioma resta pixel-art 16px. Costo bake ×SS².
const _OW_BLEND_SS: int = 3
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
	# [blend] noise del bake CPU (solo atlante pavimenti dungeon; overworld = shader GPU).
	_ow_noise = FastNoiseLite.new()
	_ow_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	_ow_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	_ow_noise.fractal_octaves = 2
	_ow_noise.frequency = 0.30
	_ow_noise.seed = 1337
	# [sprite] dir per tipo-mappa: local map (non dungeon, non overworld) → set local/.
	var _pm := get_parent() as BaseMap
	if _pm != null and _pm.map_type != "dungeon" and _pm.map_type != "overworld":
		_sprite_dir = _SPRITE_DIR_LOCAL
	_sprite_map = _load_sprite_map()
	# [perf] precompute atlante blend pavimenti: sprite_map caricato, _map_data gia
	# impostato (populate gira prima di _ready), _ready gira durante il load.
	if _pm != null and _pm.map_type == "dungeon":
		if _FLOOR_SHADER_ON:
			_setup_floor_terrain(_pm)
		else:
			_build_floor_atlas(_pm)
	_font = SystemFont.new()
	_font.font_names = PackedStringArray([
		"Courier New", "Courier", "Consolas",
		"DejaVu Sans Mono", "Liberation Mono", "Lucida Console"
	])
	_font.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	_font.hinting      = TextServer.HINTING_NONE
	_update_sizes()
	# [feel] overworld: layer di luce separato che SEGUE la posizione visiva del player (glide),
	# al posto del gradiente per-cella nel _draw. _draw_gradient_cell resta per i dungeon.
	if _pm != null and _pm.map_type == "overworld":
		_setup_ow_light()
		if _OW_SHADER_ON:
			_setup_ow_terrain(_pm)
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
	if _floor_terrain == null:   # con lo shader pavimenti (sotto, z-6) lo sfondo lo coprirebbe → salta
		draw_rect(Rect2(0, 0, map.map_width * _cell, map.map_height * _cell), theme["bg"])

	# Gradiente di oscurità: villaggi/città di NOTTE e DUNGEON (sempre bui).
	# Le tile esplorate sono disegnate a colori pieni; un rettangolo nero per-tile le
	# scurisce in base alla distanza dalle LUCI (player FOV + sorgenti/torce, con LOS):
	# 0.0 al centro → 0.85 al bordo; le tile non illuminate restano scure (memoria).
	var night_overlay_mode: bool = map._lights_active and map.map_type in ["village", "city"]
	# FOV/FOW a gradiente per dungeon E local map (village/city/building/stub): tile mai viste
	# saltate, FOV corrente illuminato, memoria dimmata. (Overworld ha già fatto return.)
	var use_fov: bool = true
	var is_dungeon: bool = map.map_type == "dungeon"
	var use_sprites: bool = true   # dungeon + local map; overworld ha già fatto return
	var gradient_mode: bool = night_overlay_mode or use_fov

	var tile_overlay: Dictionary = {}   # Vector2i → float (0.0 chiaro … 0.85 buio)
	if gradient_mode:
		_fill_overlay(map, tile_overlay, GameState.player_position, map._get_player_fov_radius(), _player_visual_cell(map), true)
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

	# [perf] viewport culling: itera solo le celle inquadrate (la camera segue il player,
	# zoom 1, nessun limite → finestra centrata sul player) invece di TUTTA la mappa.
	# Costo O(schermo) non O(mappa) — stesso principio dell'overworld.
	var _vp: Vector2 = get_viewport_rect().size
	var _hx: int = int(ceil(_vp.x / float(_cell) * 0.5)) + 2
	var _hy: int = int(ceil(_vp.y / float(_cell) * 0.5)) + 2
	var _pp: Vector2i = GameState.player_position
	for y: int in range(maxi(0, _pp.y - _hy), mini(map.map_height, _pp.y + _hy + 1)):
		for x: int in range(maxi(0, _pp.x - _hx), mini(map.map_width, _pp.x + _hx + 1)):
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
				var base_tex: Texture2D = null
				if is_dungeon:
					# [autotile dungeon] voragine (cat 7)/muri (1-2)/pavimenti (0) autotiled;
					# il resto (sentiero/solco/…) = tile singolo.
					var bcat: int = bv >> 4
					if bcat == 7:
						base_tex = _autotile_sprite(map, pos, "chasm", "chasm")
					elif _FLOOR_MAT.has(bv):
						if _floor_terrain != null and _floor_all_neighbors_floor(map, pos):
							base_drawn = true   # cella floor INTERNA → la disegna lo shader pavimenti (sotto)
						elif _floor_atlas != null and _floor_atlas_region.has(pos):
							draw_texture_rect_region(_floor_atlas, cell_rect, _floor_atlas_region[pos] as Rect2, smod)
							base_drawn = true
						else:
							base_tex = _autotile_sprite(map, pos, _FLOOR_MAT[bv], "floor")
					elif _WALL_MAT.has(bv):
						base_tex = _autotile_sprite(map, pos, _WALL_MAT[bv], "wall")
					if base_tex == null and not base_drawn:
						base_tex = _tile_sprite(bv)
				else:
					# [local map] tile SINGOLO per cella (valore INT del City Builder, set local/).
					# Se la cella non ha un tile (stub procedurali: tiles_int vuoto → -1) →
					# floor/wall di default da collisione (tile_0_0 / tile_1_0).
					var lv: int = map.get_cell_value(x, y)
					if lv >= 0:
						base_tex = _tile_sprite(lv)
					if base_tex == null:
						base_tex = _tile_sprite(16 if map.is_blocked_tile(pos) else 0)
				if base_tex != null:
					draw_texture_rect(base_tex, cell_rect, false, smod)
					base_drawn = true
				# [local map] layer OVERLAY: decorazione (cat 10-16) SOPRA il base; la
				# trasparenza rivela il terreno sotto (es. pianta sopra un solco).
				if not is_dungeon:
					var ov_v: int = map.get_overlay_value(x, y)
					if ov_v >= 0:
						var otex: Texture2D = _tile_sprite(ov_v)
						if otex != null:
							draw_texture_rect(otex, cell_rect, false, smod)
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

	# [sprite] Torce/sorgenti di luce: la SPRITE e' un prop piazzato -> sempre
	# visibile (dungeon + local, giorno e notte); "*" solo indicatore se manca la
	# sprite. Solo su tile renderable (FOW); dimmate dal gradiente.
	if not map._light_sources.is_empty():
		var torch_tex: Texture2D = _entity_texture("torch")
		var torch_glyph_ok: bool = map._lights_active or map.map_type == "dungeon"
		for ls: Dictionary in map._light_sources:
			var lp: Vector2i = ls["pos"] as Vector2i
			if use_fov and not _renderable.has(lp):
				continue
			var lov: float = tile_overlay.get(lp, 0.85) as float   # torce fuori dal FOV = dimmate
			if torch_tex != null:
				draw_texture_rect(torch_tex, Rect2(lp.x * _cell, lp.y * _cell, _cell, _cell), false, Color.WHITE)
				if lov > 0.0:
					draw_rect(Rect2(lp.x * _cell, lp.y * _cell, _cell, _cell), Color(0.0, 0.0, 0.0, lov * 0.5))
			elif torch_glyph_ok:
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
	# [sprite] Nemici: cartella dedicata map-type-independent (chiave "enemy:<id>[:<variante>]").
	var fname: String
	if key.begins_with("enemy:"):
		var parts: PackedStringArray = key.split(":")
		var base: String = "res://assets/sprites/enemies/entity_%s.png" % parts[1]
		if parts.size() >= 3 and parts[2] != "":
			fname = "res://assets/sprites/enemies/variants/entity_%s_%s.png" % [parts[1], parts[2]]
			if not ResourceLoader.exists(fname):
				fname = base   # variante mancante → sprite base (mai ASCII se la base c'è)
		else:
			fname = base
	else:
		fname = str((_sprite_map["entities"] as Dictionary).get(key, "entity_%s.png" % key))
	var tex: Texture2D = _load_sprite(fname)
	_entity_textures[key] = tex
	return tex


# [sprite] Carica una texture dal nome file in _sprite_dir (dungeon/ o local/); "" = ASCII.
func _load_sprite(fname: String) -> Texture2D:
	if fname == "":
		return null
	var path: String = fname if fname.begins_with("res://") else _sprite_dir + fname
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	return null


# [sprite] Carica sprite_map.json (editabile) dalla dir attiva → {tiles:{}, entities:{}}.
func _load_sprite_map() -> Dictionary:
	var out: Dictionary = {"tiles": {}, "entities": {}, "autotile": {}}
	var map_path: String = _sprite_dir + "sprite_map.json"
	if FileAccess.file_exists(map_path):
		var f := FileAccess.open(map_path, FileAccess.READ)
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


# [autotile] Indice 1..16 della sheet dai 4 lati "aperti" (u/d/l/r = vicino NON dello
# stesso materiale → rim). riga0 1-4, riga1 5-8, riga2 9-12, riga3 13-16. Condiviso da
# dungeon (_autotile_sprite) e overworld (_ow_*) → stesso ordine sheet ovunque.
func _autotile_index(u: bool, d: bool, l: bool, r: bool) -> int:
	if u and r and d and l:  return 1
	elif u and l and r:      return 2
	elif d and l and r:      return 3
	elif l and u and d:      return 5
	elif r and u and d:      return 6
	elif l and r:            return 4
	elif u and d:            return 7
	elif u and l:            return 8
	elif u and r:            return 9
	elif d and l:            return 10
	elif d and r:            return 11
	elif u:                  return 12
	elif r:                  return 13
	elif d:                  return 14
	elif l:                  return 15
	return 16


# [autotile] Sprite di una cella dungeon per CLASSE `cls`; `mat` = sheet specifica. Per
# il "pieno" (idx 16) sceglie una VARIANTE (riga 5) con hash deterministico per-cella.
func _autotile_sprite(map: BaseMap, pos: Vector2i, mat: String, cls: String) -> Texture2D:
	var u: bool = not _is_class(map, pos + Vector2i(0, -1), cls)
	var d: bool = not _is_class(map, pos + Vector2i(0, 1), cls)
	var l: bool = not _is_class(map, pos + Vector2i(-1, 0), cls)
	var r: bool = not _is_class(map, pos + Vector2i(1, 0), cls)
	var idx: int = _autotile_index(u, d, l, r)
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


func _build_autotile(mat: String) -> Dictionary:
	var fname: String = str((_sprite_map.get("autotile", {}) as Dictionary).get(mat, "%s_autotile.png" % mat))
	if fname == "":
		return {}
	return _slice_autotile(_sprite_dir + fname)


# Affetta una sheet autotile (4 colonne × N righe) → 4*N AtlasTexture (idx 1..4N). Righe
# 1-4 = i 16 tile; righe extra = varianti del "pieno". ts = larghezza/4. Path ASSOLUTO.
func _slice_autotile(path: String) -> Dictionary:
	var out: Dictionary = {}
	if not ResourceLoader.exists(path):
		return out
	var sheet: Texture2D = load(path) as Texture2D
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


# ── [overworld] layer SPRITE: autotile ecoregioni + feature lineari + icone sito ──
# Membership da WorldData (ecoregion[]/flags[]), NON dai tile della BaseMap. Riusa
# _autotile_index/_slice_autotile/_cell_hash. Sheet 64×80 (16 tile + varianti), come i dungeon.

func _ow_load_sprite_map() -> Dictionary:
	var out: Dictionary = {"biomes": {}, "autotile": {}, "sites": {}, "bridges": {}}
	if FileAccess.file_exists(_OW_SPRITE_MAP_PATH):
		var ff := FileAccess.open(_OW_SPRITE_MAP_PATH, FileAccess.READ)
		if ff != null:
			var parsed: Variant = JSON.parse_string(ff.get_as_text())
			ff.close()
			if parsed is Dictionary:
				for k: String in ["biomes", "autotile", "sites", "bridges"]:
					if (parsed as Dictionary).get(k) is Dictionary:
						out[k] = (parsed as Dictionary)[k]
	return out


# True se l'overworld ha le sheet (check eco_plains) + carica il config (1 volta).
func _ow_sprites_available() -> bool:
	if _ow_sprites_on < 0:
		_ow_sprite_map = _ow_load_sprite_map()
		_ow_sprites_on = 1 if ResourceLoader.exists(_OW_SPRITE_DIR + "eco_plains_texture.png") else 0
	return _ow_sprites_on == 1


func _ow_mat(mat: String) -> Dictionary:
	if not _ow_autotile.has(mat):
		var fname: String = str((_ow_sprite_map.get("autotile", {}) as Dictionary).get(mat, "%s_autotile.png" % mat))
		_ow_autotile[mat] = (_slice_autotile(_OW_SPRITE_DIR + fname) if fname != "" else {})
	return _ow_autotile[mat] as Dictionary


func _ow_autotile_tex(mat: String, x: int, y: int, u: bool, d: bool, l: bool, r: bool) -> Texture2D:
	var idx: int = _autotile_index(u, d, l, r)
	if idx == 16:
		var fc: int = maxi(1, _ow_mat(mat).size() - 15)
		if fc > 1:
			idx = 16 + (_cell_hash(Vector2i(x, y)) % fc)
	return _ow_mat(mat).get(idx, null) as Texture2D


func _ow_site_texture(key: String) -> Texture2D:
	if not _ow_site_tex.has(key):
		var fname: String = str((_ow_sprite_map.get("sites", {}) as Dictionary).get(key, "site_%s.png" % key))
		var path: String = _OW_SPRITE_DIR + fname
		_ow_site_tex[key] = (load(path) as Texture2D) if (fname != "" and ResourceLoader.exists(path)) else null
	return _ow_site_tex[key] as Texture2D


func _ow_bridge_texture(hv: String) -> Texture2D:
	var key: String = "bridge_" + hv
	if not _ow_site_tex.has(key):
		var fname: String = str((_ow_sprite_map.get("bridges", {}) as Dictionary).get(hv, "feat_bridge_%s.png" % hv))
		var path: String = _OW_SPRITE_DIR + fname
		_ow_site_tex[key] = (load(path) as Texture2D) if (fname != "" and ResourceLoader.exists(path)) else null
	return _ow_site_tex[key] as Texture2D


# Ecoregione a (x,y); -1 fuori mappa.
func _ow_eco_at(x: int, y: int) -> int:
	if x < 0 or y < 0 or x >= _ow_w or y >= _ow_h:
		return -1
	return int(WorldData.ecoregion[y * _ow_w + x])


# [blend] Bake supersamplato (R=16*SS) per l'atlante pavimenti dungeon: parte da bb (cella),
# crossfade verso i vicini diversi (v* = byte 16x16 RGBA, vuoto = salta); peso smoothstep+noise+dither.
func _blend_bake_bytes(x: int, y: int, bb: PackedByteArray, vN: PackedByteArray, vE: PackedByteArray, vS: PackedByteArray, vW: PackedByteArray, vNE: PackedByteArray, vNW: PackedByteArray, vSE: PackedByteArray, vSW: PackedByteArray, noise: FastNoiseLite) -> PackedByteArray:
	var ss: int = maxi(1, _OW_BLEND_SS)
	var r: int = 16 * ss
	var lo: float = 1.0 - _OW_BLEND_BAND
	var out := PackedByteArray()
	out.resize(r * r * 4)
	for py: int in range(r):
		@warning_ignore("integer_division")
		var ty: int = py / ss
		var fy: float = (py + 0.5) / float(r)
		for px: int in range(r):
			@warning_ignore("integer_division")
			var tx: int = px / ss
			var fx: float = (px + 0.5) / float(r)
			var ti: int = (ty * 16 + tx) * 4
			var rr: float = float(bb[ti])
			var gg: float = float(bb[ti + 1])
			var b2: float = float(bb[ti + 2])
			var nz: float = 0.0
			if noise != null:
				nz = noise.get_noise_2d(float(x) + fx, float(y) + fy) * _OW_BLEND_NOISE_AMP
			var base: float = nz + (float(_cell_hash(Vector2i(x * r + px, y * r + py)) % 4096) / 4096.0 - 0.5) * _OW_DITHER_SPREAD
			var t: float
			if not vN.is_empty():
				t = smoothstep(lo, 1.0, (1.0 - fy) + base) * 0.5
				if t > 0.004:
					rr += (float(vN[ti]) - rr) * t; gg += (float(vN[ti + 1]) - gg) * t; b2 += (float(vN[ti + 2]) - b2) * t
			if not vS.is_empty():
				t = smoothstep(lo, 1.0, fy + base) * 0.5
				if t > 0.004:
					rr += (float(vS[ti]) - rr) * t; gg += (float(vS[ti + 1]) - gg) * t; b2 += (float(vS[ti + 2]) - b2) * t
			if not vE.is_empty():
				t = smoothstep(lo, 1.0, fx + base) * 0.5
				if t > 0.004:
					rr += (float(vE[ti]) - rr) * t; gg += (float(vE[ti + 1]) - gg) * t; b2 += (float(vE[ti + 2]) - b2) * t
			if not vW.is_empty():
				t = smoothstep(lo, 1.0, (1.0 - fx) + base) * 0.5
				if t > 0.004:
					rr += (float(vW[ti]) - rr) * t; gg += (float(vW[ti + 1]) - gg) * t; b2 += (float(vW[ti + 2]) - b2) * t
			if not vNE.is_empty():
				t = smoothstep(lo, 1.0, minf(fx, 1.0 - fy) + base) * 0.5
				if t > 0.004:
					rr += (float(vNE[ti]) - rr) * t; gg += (float(vNE[ti + 1]) - gg) * t; b2 += (float(vNE[ti + 2]) - b2) * t
			if not vNW.is_empty():
				t = smoothstep(lo, 1.0, minf(1.0 - fx, 1.0 - fy) + base) * 0.5
				if t > 0.004:
					rr += (float(vNW[ti]) - rr) * t; gg += (float(vNW[ti + 1]) - gg) * t; b2 += (float(vNW[ti + 2]) - b2) * t
			if not vSE.is_empty():
				t = smoothstep(lo, 1.0, minf(fx, fy) + base) * 0.5
				if t > 0.004:
					rr += (float(vSE[ti]) - rr) * t; gg += (float(vSE[ti + 1]) - gg) * t; b2 += (float(vSE[ti + 2]) - b2) * t
			if not vSW.is_empty():
				t = smoothstep(lo, 1.0, minf(1.0 - fx, fy) + base) * 0.5
				if t > 0.004:
					rr += (float(vSW[ti]) - rr) * t; gg += (float(vSW[ti + 1]) - gg) * t; b2 += (float(vSW[ti + 2]) - b2) * t
			var oi: int = (py * r + px) * 4
			out[oi] = int(rr)
			out[oi + 1] = int(gg)
			out[oi + 2] = int(b2)
			out[oi + 3] = 255
	return out


# Wrapper: crea la Texture dai byte di `_blend_bake_bytes` (oggi solo atlante pavimenti dungeon).
func _blend_bake(x: int, y: int, bb: PackedByteArray, vN: PackedByteArray, vE: PackedByteArray, vS: PackedByteArray, vW: PackedByteArray, vNE: PackedByteArray, vNW: PackedByteArray, vSE: PackedByteArray, vSW: PackedByteArray) -> Texture2D:
	var out: PackedByteArray = _blend_bake_bytes(x, y, bb, vN, vE, vS, vW, vNE, vNW, vSE, vSW, _ow_noise)
	var r: int = 16 * maxi(1, _OW_BLEND_SS)
	return ImageTexture.create_from_image(Image.create_from_data(r, r, false, Image.FORMAT_RGBA8, out))


# [floor blend] Materiale (variante cat-0) del pavimento alla cella; -1 se non-floor / fuori mappa.
func _floor_mat_at(map: BaseMap, p: Vector2i) -> int:
	if p.x < 0 or p.y < 0 or p.x >= map.map_width or p.y >= map.map_height:
		return -1
	var v: int = map.get_base_tile(p.x, p.y)
	if (v >> 4) != 0:
		return -1
	return v & 0xF


# [floor blend] 16×16 RGBA del tile `idx` della sheet autotile del materiale (cache).
func _floor_tile_bytes(mat: String, idx: int) -> PackedByteArray:
	var key: String = "%s#%d" % [mat, idx]
	if _floor_tile_cache.has(key):
		return _floor_tile_cache[key]
	var out := PackedByteArray()
	var fname: String = str((_sprite_map.get("autotile", {}) as Dictionary).get(mat, "%s_autotile.png" % mat))
	if fname != "":
		var img := Image.new()
		if img.load(_sprite_dir + fname) == OK:
			img.convert(Image.FORMAT_RGBA8)
			var sw: int = img.get_width()
			@warning_ignore("integer_division")
			var ts: int = sw / 4
			var col: int = (idx - 1) % 4
			@warning_ignore("integer_division")
			var row: int = (idx - 1) / 4
			if ts == 16 and (row + 1) * 16 <= img.get_height():
				var src: PackedByteArray = img.get_data()
				out.resize(16 * 16 * 4)
				for ty: int in range(16):
					for tx: int in range(16):
						var si: int = ((row * 16 + ty) * sw + (col * 16 + tx)) * 4
						var di: int = (ty * 16 + tx) * 4
						out[di] = src[si]
						out[di + 1] = src[si + 1]
						out[di + 2] = src[si + 2]
						out[di + 3] = src[si + 3]
	_floor_tile_cache[key] = out
	return out


# [floor blend] byte variante-0 (idx 16) del materiale del vicino, se floor + materiale
# DIVERSO da self_m; vuoto altrimenti (= niente blend verso quel lato).
func _floor_mat_v0(mi: int, self_m: int) -> PackedByteArray:
	if mi < 0 or mi == self_m or not _FLOOR_MAT.has(mi):
		return PackedByteArray()
	return _floor_tile_bytes(str(_FLOOR_MAT[mi]), 16)


# [floor blend] La cella pavimento ha almeno un vicino floor (8-dir) di materiale DIVERSO?
# Gate del blend — sia al centro che ai bordi (i lati verso muro restano col rim autotile).
func _floor_needs_blend(map: BaseMap, pos: Vector2i, bv: int) -> bool:
	var m: int = bv & 0xF
	for d: Vector2i in [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, -1), Vector2i(-1, -1), Vector2i(1, 1), Vector2i(-1, 1)]:
		var mi: int = _floor_mat_at(map, pos + d)
		if mi >= 0 and mi != m:
			return true
	return false


# [floor blend] Bake cella pavimento: base = la tile autotile REALE della cella (RIM verso
# il muro ai bordi, "pieno"+variante all'interno, come _autotile_sprite); crossfade dithered
# verso i vicini-floor di materiale DIVERSO (target = variante-0 del vicino). Cosi anche le
# celle a bordo blendano i lati che danno su floor diverso, mantenendo il rim verso il muro.
# Cache per pos.
func _floor_blend_cell_tex(map: BaseMap, pos: Vector2i, bv: int) -> Texture2D:
	if _floor_blend_cell_cache.has(pos):
		return _floor_blend_cell_cache[pos] as Texture2D
	var tex: Texture2D = null
	var m: int = bv & 0xF
	var mat: String = str(_FLOOR_MAT.get(m, ""))
	var fc: int = _mat_fill_count(mat)
	var mN: int = _floor_mat_at(map, pos + Vector2i(0, -1))
	var mE: int = _floor_mat_at(map, pos + Vector2i(1, 0))
	var mS: int = _floor_mat_at(map, pos + Vector2i(0, 1))
	var mW: int = _floor_mat_at(map, pos + Vector2i(-1, 0))
	var mNE: int = _floor_mat_at(map, pos + Vector2i(1, -1))
	var mNW: int = _floor_mat_at(map, pos + Vector2i(-1, -1))
	var mSE: int = _floor_mat_at(map, pos + Vector2i(1, 1))
	var mSW: int = _floor_mat_at(map, pos + Vector2i(-1, 1))
	# idx autotile della cella: lato "aperto" = vicino NON floor (verso muro/bordo) -> rim.
	var idx: int = _autotile_index(mN < 0, mS < 0, mW < 0, mE < 0)
	if idx == 16 and fc > 1:
		idx = 16 + (_cell_hash(pos) % fc)
	var bb: PackedByteArray = _floor_tile_bytes(mat, idx)
	if bb.size() == 16 * 16 * 4:
		var vN := _floor_mat_v0(mN, m)
		var vE := _floor_mat_v0(mE, m)
		var vS := _floor_mat_v0(mS, m)
		var vW := _floor_mat_v0(mW, m)
		var vNE := _floor_mat_v0(mNE if (mNE != mN and mNE != mE) else -1, m)
		var vNW := _floor_mat_v0(mNW if (mNW != mN and mNW != mW) else -1, m)
		var vSE := _floor_mat_v0(mSE if (mSE != mS and mSE != mE) else -1, m)
		var vSW := _floor_mat_v0(mSW if (mSW != mS and mSW != mW) else -1, m)
		tex = _blend_bake(pos.x, pos.y, bb, vN, vE, vS, vW, vNE, vNW, vSE, vSW)
	_floor_blend_cell_cache[pos] = tex
	return tex


# [perf] Precompute a load: impacchetta TUTTI i bake del blend pavimenti in UN unico
# atlante (texture). A runtime il draw usa draw_texture_rect_region sullo stesso atlante →
# 1 batch invece di N texture diverse (era il crollo fps: N draw-call non battibili,
# ri-sottomesse ogni frame, scalanti con dimensione mappa + % esplorata).
func _build_floor_atlas(map: BaseMap) -> void:
	if _floor_atlas_built:
		return
	_floor_atlas_built = true
	if map.map_type != "dungeon":
		return
	var cells: Array = []
	for y: int in range(map.map_height):
		for x: int in range(map.map_width):
			var pos := Vector2i(x, y)
			var bv: int = map.get_base_tile(x, y)
			if not _FLOOR_MAT.has(bv):
				continue
			if not _floor_needs_blend(map, pos, bv):
				continue
			var t: Texture2D = _floor_blend_cell_tex(map, pos, bv)
			if t == null:
				continue
			var img: Image = t.get_image()
			if img == null:
				continue
			cells.append({"pos": pos, "img": img})
	if cells.is_empty():
		return
	var n: int = cells.size()
	var cs: int = 16 * maxi(1, _OW_BLEND_SS)
	var cols: int = int(ceil(sqrt(float(n))))
	var rows: int = int(ceil(float(n) / float(cols)))
	var atlas: Image = Image.create(cols * cs, rows * cs, false, Image.FORMAT_RGBA8)
	for i: int in range(n):
		var e: Dictionary = cells[i]
		var sx: int = (i % cols) * cs
		@warning_ignore("integer_division")
		var sy: int = (i / cols) * cs
		atlas.blit_rect(e["img"] as Image, Rect2i(0, 0, cs, cs), Vector2i(sx, sy))
		_floor_atlas_region[e["pos"]] = Rect2(float(sx), float(sy), float(cs), float(cs))
	_floor_atlas = ImageTexture.create_from_image(atlas)
	_floor_blend_cell_cache.clear()


func _ow_flag(x: int, y: int, mask: int) -> bool:
	if x < 0 or y < 0 or x >= _ow_w or y >= _ow_h:
		return false
	return (int(WorldData.flags[y * _ow_w + x]) & mask) != 0


# Nome file della texture-sheet di un bioma (20 varianti, 64×80, NESSUN bordo).
func _ow_biome_file(eco: int) -> String:
	var nm: String = _OvConstsR.ECOREGION_NAMES[eco]
	return str((_ow_sprite_map.get("biomes", {}) as Dictionary).get("eco_" + nm, "eco_%s_texture.png" % nm))


# Sheet del bioma affettata in varianti (riusa _slice_autotile: 4×5 = 20 celle).
func _ow_eco_sheet(eco: int) -> Dictionary:
	if not _ow_eco_sheets.has(eco):
		_ow_eco_sheets[eco] = _slice_autotile(_OW_SPRITE_DIR + _ow_biome_file(eco))
	return _ow_eco_sheets[eco] as Dictionary


# Texture base del bioma: SEMPRE la variante 0 → bioma uniforme/coerente (le 20 varianti
# non combaciano tra loro = patchwork; la variante 0 affianca sé stessa senza cuciture).
func _ow_eco_base(eco: int) -> Texture2D:
	var sheet: Dictionary = _ow_eco_sheet(eco)
	if sheet.size() <= 0:
		return null
	return sheet.get(1, null) as Texture2D


# Image SORGENTE (bioma / maschera) per il bake del blend. Cache.
func _ow_biome_img(eco: int) -> Image:
	var k: String = "b%d" % eco
	if not _ow_img_cache.has(k):
		var img := Image.new()
		if img.load(_OW_SPRITE_DIR + _ow_biome_file(eco)) == OK:
			img.convert(Image.FORMAT_RGBA8)   # garantisce 4 byte/px per get_data()
			_ow_img_cache[k] = img
		else:
			_ow_img_cache[k] = null
	return _ow_img_cache[k] as Image


# Variante 0 (16×16) del bioma come byte RGBA grezzi (cache) → bake veloce senza get_pixel.
func _ow_biome_v0(eco: int) -> PackedByteArray:
	if _ow_v0_cache.has(eco):
		return _ow_v0_cache[eco]
	var out := PackedByteArray()
	var img: Image = _ow_biome_img(eco)
	if img != null and img.get_width() >= 16 and img.get_height() >= 16:
		var src: PackedByteArray = img.get_data()
		var sw: int = img.get_width()
		out.resize(16 * 16 * 4)
		for ty: int in range(16):
			for tx: int in range(16):
				var si: int = (ty * sw + tx) * 4
				var di: int = (ty * 16 + tx) * 4
				out[di] = src[si]
				out[di + 1] = src[si + 1]
				out[di + 2] = src[si + 2]
				out[di + 3] = src[si + 3]
	_ow_v0_cache[eco] = out
	return out


func _ow_line_sprite(mat: String, x: int, y: int, mask: int) -> Texture2D:
	return _ow_autotile_tex(mat, x, y,
		not _ow_flag(x, y - 1, mask), not _ow_flag(x, y + 1, mask),
		not _ow_flag(x - 1, y, mask), not _ow_flag(x + 1, y, mask))


# Ponte orizzontale se il fiume scorre verticale (altrimenti segue la strada).
func _ow_bridge_h(x: int, y: int) -> bool:
	var rmask: int = WorldData.FLAG_RIVER | WorldData.FLAG_BIG_RIVER
	var rv: bool = _ow_flag(x, y - 1, rmask) or _ow_flag(x, y + 1, rmask)
	var rh: bool = _ow_flag(x - 1, y, rmask) or _ow_flag(x + 1, y, rmask)
	if rv and not rh: return true
	if rh and not rv: return false
	var amask: int = WorldData.FLAG_ROAD | WorldData.FLAG_BRIDGE
	return _ow_flag(x - 1, y, amask) or _ow_flag(x + 1, y, amask)


# Chiave icona sito (wild → sottotipo da local_map_template).
func _ow_site_key(site: Site) -> String:
	if site.site_type == _SiteCls.TYPE_WILD:
		var sub: String = site.local_map_template
		if sub == "bandit_camp" or sub == "creature_lair" or sub == "surface_ruins":
			return sub
		return "surface_ruins"
	return site.site_type


func _process(_delta: float) -> void:
	_update_ow_light()   # [feel] luce overworld segue il player visivo ogni frame
	_process_fov_glide()   # [feel] dungeon/local: ridisegna mentre la pozza di luce scivola col player


# [feel] Crea il layer di luce overworld (Sprite radiale). z effettivo -1 (relativo a -5 del
# renderer): sopra terreno/siti, sotto le entità (z=0) → come il vecchio gradiente.
func _setup_ow_light() -> void:
	if _ow_light_tex == null:
		_build_ow_light_texture()
	_ow_light = Sprite2D.new()
	_ow_light.texture = _ow_light_tex
	_ow_light.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR   # gradiente liscio (no nearest)
	_ow_light.centered = true
	_ow_light.z_index = 4
	_ow_light.scale = Vector2.ONE * (2.0 * float(_OW_LIGHT_R_CELLS) * float(_cell) / float(_OW_LIGHT_TEX_N))
	add_child(_ow_light)


# [feel] Ogni frame: la luce segue la posizione VISIVA del player (glide) + scala col _cell corrente.
func _update_ow_light() -> void:
	if _ow_light == null:
		return
	if _ow_player == null or not is_instance_valid(_ow_player):
		var bm := get_parent() as BaseMap
		_ow_player = (bm.get_player() as Node2D) if bm != null else null
		if _ow_player == null:
			return
	_ow_light.position = _ow_player.position
	_ow_light.scale = Vector2.ONE * (2.0 * float(_OW_LIGHT_R_CELLS) * float(_cell) / float(_OW_LIGHT_TEX_N))


# [perf] Bake (una volta, static) della texture radiale di luce in unità-cella: alpha = stessa
# formula del vecchio gradiente per-cella: minf(_GRAD_MEMORY, _GRAD_MAX_DARK * (r/radf)^_GRAD_EXP).
func _build_ow_light_texture() -> void:
	var n: int = _OW_LIGHT_TEX_N
	var rcells: float = float(_OW_LIGHT_R_CELLS)
	var radf: float = float(_OW_FOV_RADIUS)
	var half: float = n / 2.0
	var data: PackedByteArray = PackedByteArray()
	data.resize(n * n * 4)   # zero-fill → RGB neri, scrivo solo l'alpha
	var idx: int = 0
	for jj: int in n:
		var oy: float = (float(jj) + 0.5 - half) / half * rcells
		for ii: int in n:
			var ox: float = (float(ii) + 0.5 - half) / half * rcells
			var r: float = sqrt(ox * ox + oy * oy)
			var a: float = minf(_GRAD_MEMORY, _GRAD_MAX_DARK * pow(clampf(r / radf, 0.0, 1.0), _GRAD_EXP))
			data[idx + 3] = clampi(int(a * 255.0), 0, 255)
			idx += 4
	var img: Image = Image.create_from_data(n, n, false, Image.FORMAT_RGBA8, data)
	_ow_light_tex = ImageTexture.create_from_image(img)


# [shader] GLSL terreno overworld — PASSO 1: biomi, NO blend ancora. Mappa pixel→cella via UV,
# legge l'eco dalla biome-map (R8), campiona il bioma dalla texture-array (tiled per cella).
const _OW_TERRAIN_SHADER_CODE: String = """
shader_type canvas_item;
uniform sampler2D biome_map : filter_nearest;
uniform sampler2DArray biome_tex : filter_nearest;
uniform vec2 map_size = vec2(400.0, 400.0);
uniform float blend_band = 0.35;      // crossfade morbido FISSO e stretto (niente mezze-celle)
uniform float warp_amp = 0.6;         // [domain warp] spostamento del confine in celle = il "noise"
uniform float warp_freq = 0.5;        // scala del warp (più basso = onde più larghe)
uniform float dither_spread = 0.5;    // grana/speckle nella fascia (per-texel, casuale)

float eco_at(vec2 cell) {
	vec2 uv = (floor(cell) + vec2(0.5)) / map_size;
	return floor(texture(biome_map, uv).r * 255.0 + 0.5);
}
float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}
float fbm(vec2 p) {
	float v = 0.0;
	float amp = 0.5;
	for (int oct = 0; oct < 2; oct++) {
		v += amp * vnoise(p);
		p *= 2.0;
		amp *= 0.5;
	}
	return v * 2.0 - 1.0;
}

void fragment() {
	vec2 cell = UV * map_size;
	// DOMAIN WARP: sposto la posizione di campionamento con noise 2D → i confini dei biomi
	// ondulano organicamente in tutte le direzioni (l'idea "radiale"), non a fasce orto/diagonali.
	vec2 w = vec2(fbm(cell * warp_freq), fbm(cell * warp_freq + vec2(41.3, 23.7))) * warp_amp;
	vec2 sc = cell + w;
	vec2 fc = fract(sc);
	float eco = eco_at(sc);
	vec3 col = texture(biome_tex, vec3(fract(cell), eco)).rgb;   // texture sul grid REALE (pattern stabile)
	float lo = 1.0 - blend_band;
	float dth = (hash21(mod(floor(cell * 16.0), vec2(1024.0))) - 0.5) * dither_spread;
	float eN = eco_at(sc + vec2(0.0, -1.0));
	float eS = eco_at(sc + vec2(0.0, 1.0));
	float eE = eco_at(sc + vec2(1.0, 0.0));
	float eW = eco_at(sc + vec2(-1.0, 0.0));
	float eNE = eco_at(sc + vec2(1.0, -1.0));
	float eNW = eco_at(sc + vec2(-1.0, -1.0));
	float eSE = eco_at(sc + vec2(1.0, 1.0));
	float eSW = eco_at(sc + vec2(-1.0, 1.0));
	float t;
	if (eN != eco) { t = smoothstep(lo, 1.0, (1.0 - fc.y) + dth) * 0.5; col = mix(col, texture(biome_tex, vec3(fract(cell), eN)).rgb, t); }
	if (eS != eco) { t = smoothstep(lo, 1.0, fc.y + dth) * 0.5;         col = mix(col, texture(biome_tex, vec3(fract(cell), eS)).rgb, t); }
	if (eE != eco) { t = smoothstep(lo, 1.0, fc.x + dth) * 0.5;         col = mix(col, texture(biome_tex, vec3(fract(cell), eE)).rgb, t); }
	if (eW != eco) { t = smoothstep(lo, 1.0, (1.0 - fc.x) + dth) * 0.5; col = mix(col, texture(biome_tex, vec3(fract(cell), eW)).rgb, t); }
	if (eNE != eco && eNE != eN && eNE != eE) { t = smoothstep(lo, 1.0, min(fc.x, 1.0 - fc.y) + dth) * 0.5; col = mix(col, texture(biome_tex, vec3(fract(cell), eNE)).rgb, t); }
	if (eNW != eco && eNW != eN && eNW != eW) { t = smoothstep(lo, 1.0, min(1.0 - fc.x, 1.0 - fc.y) + dth) * 0.5; col = mix(col, texture(biome_tex, vec3(fract(cell), eNW)).rgb, t); }
	if (eSE != eco && eSE != eS && eSE != eE) { t = smoothstep(lo, 1.0, min(fc.x, fc.y) + dth) * 0.5; col = mix(col, texture(biome_tex, vec3(fract(cell), eSE)).rgb, t); }
	if (eSW != eco && eSW != eS && eSW != eW) { t = smoothstep(lo, 1.0, min(1.0 - fc.x, fc.y) + dth) * 0.5; col = mix(col, texture(biome_tex, vec3(fract(cell), eSW)).rgb, t); }
	COLOR = vec4(col, 1.0);
}
"""


# [shader] Costruisce gli input (biome-map R8 + texture-array biomi) e il nodo terreno: uno
# Sprite che copre l'INTERA mappa con lo ShaderMaterial — la GPU disegna solo la parte visibile,
# nessun bake CPU. Una volta, in _ready (overworld). z effettivo -6: sotto routes/siti/luce.
func _setup_ow_terrain(map: BaseMap) -> void:
	if not _ow_sprites_available():
		return
	_ow_w = map.map_width
	_ow_h = map.map_height
	# biome-map: indice eco per cella (R8, 1 byte/cella = ecoregion grezza)
	var bm: Image = Image.create_from_data(_ow_w, _ow_h, false, Image.FORMAT_R8, WorldData.ecoregion)
	_ow_biome_map_tex = ImageTexture.create_from_image(bm)
	# texture-array: variant-0 di ogni eco (fallback colore piatto se manca lo sheet)
	var imgs: Array[Image] = []
	for eco: int in range(_OvConstsR.ECOREGION_NAMES.size()):
		var v0: PackedByteArray = _ow_biome_v0(eco)
		var im: Image
		if v0.size() == 16 * 16 * 4:
			im = Image.create_from_data(16, 16, false, Image.FORMAT_RGBA8, v0)
		else:
			im = Image.create(16, 16, false, Image.FORMAT_RGBA8)
			im.fill(_OvConstsR.ECOREGION_COLORS.get(_OvConstsR.ECOREGION_NAMES[eco], Color.MAGENTA))
		imgs.append(im)
	_ow_biome_array = Texture2DArray.new()
	_ow_biome_array.create_from_images(imgs)
	# materiale shader + sprite intera-mappa
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = _OW_TERRAIN_SHADER_CODE
	mat.set_shader_parameter("biome_map", _ow_biome_map_tex)
	mat.set_shader_parameter("biome_tex", _ow_biome_array)
	mat.set_shader_parameter("map_size", Vector2(float(_ow_w), float(_ow_h)))
	var w_img: Image = Image.create(1, 1, false, Image.FORMAT_RGBA8)
	w_img.fill(Color.WHITE)
	_ow_terrain = Sprite2D.new()
	_ow_terrain.texture = ImageTexture.create_from_image(w_img)
	_ow_terrain.centered = false
	_ow_terrain.material = mat
	_ow_terrain.z_index = -1   # relativo a -5 del renderer → -6: sotto routes/siti/luce
	_ow_terrain.position = Vector2.ZERO
	_ow_terrain.scale = Vector2(float(_ow_w * _cell), float(_ow_h * _cell))
	add_child(_ow_terrain)


# [shader] GLSL blend pavimenti dungeon: come l'overworld (domain warp + crossfade + dither) ma con
# SENTINEL: le celle non-floor o di bordo-muro (255 nella material-map) fanno `discard` → le disegna
# il _draw (muri + autotile-rim). Lo shader fa solo le celle floor INTERNE (blend tra materiali).
const _FLOOR_TERRAIN_SHADER_CODE: String = """
shader_type canvas_item;
uniform sampler2D mat_map : filter_nearest;
uniform sampler2DArray mat_tex : filter_nearest;
uniform vec2 map_size = vec2(64.0, 64.0);
uniform float blend_band = 0.35;
uniform float warp_amp = 0.6;
uniform float warp_freq = 0.5;
uniform float dither_spread = 0.5;

float mat_at(vec2 cell) {
	vec2 uv = (floor(cell) + vec2(0.5)) / map_size;
	return floor(texture(mat_map, uv).r * 255.0 + 0.5);
}
float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}
float fbm(vec2 p) {
	float v = 0.0;
	float amp = 0.5;
	for (int oct = 0; oct < 2; oct++) {
		v += amp * vnoise(p);
		p *= 2.0;
		amp *= 0.5;
	}
	return v * 2.0 - 1.0;
}

void fragment() {
	vec2 cell = UV * map_size;
	float real = mat_at(cell);
	if (real > 250.0) { discard; }
	vec2 w = vec2(fbm(cell * warp_freq), fbm(cell * warp_freq + vec2(41.3, 23.7))) * warp_amp;
	vec2 sc = cell + w;
	vec2 fc = fract(sc);
	float m0 = mat_at(sc);
	if (m0 > 250.0) { m0 = real; }
	vec3 col = texture(mat_tex, vec3(fract(cell), m0)).rgb;
	float lo = 1.0 - blend_band;
	float dth = (hash21(mod(floor(cell * 16.0), vec2(1024.0))) - 0.5) * dither_spread;
	float eN = mat_at(sc + vec2(0.0, -1.0));
	float eS = mat_at(sc + vec2(0.0, 1.0));
	float eE = mat_at(sc + vec2(1.0, 0.0));
	float eW = mat_at(sc + vec2(-1.0, 0.0));
	float eNE = mat_at(sc + vec2(1.0, -1.0));
	float eNW = mat_at(sc + vec2(-1.0, -1.0));
	float eSE = mat_at(sc + vec2(1.0, 1.0));
	float eSW = mat_at(sc + vec2(-1.0, 1.0));
	float t;
	if (eN != m0 && eN < 250.0) { t = smoothstep(lo, 1.0, (1.0 - fc.y) + dth) * 0.5; col = mix(col, texture(mat_tex, vec3(fract(cell), eN)).rgb, t); }
	if (eS != m0 && eS < 250.0) { t = smoothstep(lo, 1.0, fc.y + dth) * 0.5; col = mix(col, texture(mat_tex, vec3(fract(cell), eS)).rgb, t); }
	if (eE != m0 && eE < 250.0) { t = smoothstep(lo, 1.0, fc.x + dth) * 0.5; col = mix(col, texture(mat_tex, vec3(fract(cell), eE)).rgb, t); }
	if (eW != m0 && eW < 250.0) { t = smoothstep(lo, 1.0, (1.0 - fc.x) + dth) * 0.5; col = mix(col, texture(mat_tex, vec3(fract(cell), eW)).rgb, t); }
	if (eNE != m0 && eNE < 250.0 && eNE != eN && eNE != eE) { t = smoothstep(lo, 1.0, min(fc.x, 1.0 - fc.y) + dth) * 0.5; col = mix(col, texture(mat_tex, vec3(fract(cell), eNE)).rgb, t); }
	if (eNW != m0 && eNW < 250.0 && eNW != eN && eNW != eW) { t = smoothstep(lo, 1.0, min(1.0 - fc.x, 1.0 - fc.y) + dth) * 0.5; col = mix(col, texture(mat_tex, vec3(fract(cell), eNW)).rgb, t); }
	if (eSE != m0 && eSE < 250.0 && eSE != eS && eSE != eE) { t = smoothstep(lo, 1.0, min(fc.x, fc.y) + dth) * 0.5; col = mix(col, texture(mat_tex, vec3(fract(cell), eSE)).rgb, t); }
	if (eSW != m0 && eSW < 250.0 && eSW != eS && eSW != eW) { t = smoothstep(lo, 1.0, min(1.0 - fc.x, fc.y) + dth) * 0.5; col = mix(col, texture(mat_tex, vec3(fract(cell), eSW)).rgb, t); }
	COLOR = vec4(col, 1.0);
}
"""


# [shader] Tutti gli 8 vicini sono floor? (= cella INTERNA, niente rim verso muro → la fa lo shader).
func _floor_all_neighbors_floor(map: BaseMap, pos: Vector2i) -> bool:
	for d: Vector2i in [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, -1), Vector2i(-1, -1), Vector2i(1, 1), Vector2i(-1, 1)]:
		var np: Vector2i = pos + d
		if not _renderable.has(np) or not _FLOOR_MAT.has(_floor_mat_at(map, np)):
			return false
	return true


# [shader] Costruisce material-map (R8) + texture-array materiali + nodo terreno pavimento (Sprite
# con lo ShaderMaterial, z sotto il _draw). Sostituisce _build_floor_atlas (niente freeze a load).
func _setup_floor_terrain(map: BaseMap) -> void:
	var w0: int = map.map_width
	var h0: int = map.map_height
	if w0 <= 0 or h0 <= 0:
		return
	if not _renderable_built:   # footprint scavato (pavimenti+muri di confine); il void NON c'è
		_build_renderable(map)
		_renderable_built = true
	var data: PackedByteArray = PackedByteArray()
	data.resize(w0 * h0)
	var any: bool = false
	for y: int in range(h0):
		for x: int in range(w0):
			var pos := Vector2i(x, y)
			var m: int = _floor_mat_at(map, pos)
			if _renderable.has(pos) and _FLOOR_MAT.has(m) and _floor_all_neighbors_floor(map, pos):
				data[y * w0 + x] = m
				any = true
			else:
				data[y * w0 + x] = 255
	if not any:
		return
	_floor_mat_map_tex = ImageTexture.create_from_image(Image.create_from_data(w0, h0, false, Image.FORMAT_R8, data))
	var imgs: Array[Image] = []
	for m: int in range(_FLOOR_MAT.size()):
		var v0: PackedByteArray = _floor_mat_v0(m, -1)
		var im: Image
		if v0.size() == 16 * 16 * 4:
			im = Image.create_from_data(16, 16, false, Image.FORMAT_RGBA8, v0)
		else:
			im = Image.create(16, 16, false, Image.FORMAT_RGBA8)
			im.fill(Color.MAGENTA)
		imgs.append(im)
	_floor_mat_array = Texture2DArray.new()
	_floor_mat_array.create_from_images(imgs)
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = _FLOOR_TERRAIN_SHADER_CODE
	mat.set_shader_parameter("mat_map", _floor_mat_map_tex)
	mat.set_shader_parameter("mat_tex", _floor_mat_array)
	mat.set_shader_parameter("map_size", Vector2(float(w0), float(h0)))
	var w_img: Image = Image.create(1, 1, false, Image.FORMAT_RGBA8)
	w_img.fill(Color.WHITE)
	_floor_terrain = Sprite2D.new()
	_floor_terrain.texture = ImageTexture.create_from_image(w_img)
	_floor_terrain.centered = false
	_floor_terrain.material = mat
	_floor_terrain.z_index = -1   # relativo a -5 del renderer → -6: sotto _draw (muri/autotile/fog)
	_floor_terrain.position = Vector2.ZERO
	_floor_terrain.scale = Vector2(float(w0 * _cell), float(h0 * _cell))
	add_child(_floor_terrain)


func _ow_draw_tile_sprite(x: int, y: int, eco: int) -> void:
	# Fallback (shader terreno non attivo): variante-0 uniforme, nessun blend di bordo
	# (il blend è dello shader GPU). Terreno a piena luce: il buio lo applica l'overlay.
	var cell_rect := Rect2(x * _cell, y * _cell, _cell, _cell)
	var tex: Texture2D = _ow_eco_base(eco)
	if tex != null:
		draw_texture_rect(tex, cell_rect, false, Color.WHITE)
	else:
		var bc: Color = _OvConstsR.ECOREGION_COLORS.get(_OvConstsR.ECOREGION_NAMES[eco], Color.MAGENTA) as Color
		bc.a = 1.0
		draw_rect(cell_rect, bc)


# Strade/fiumi come RETE di LINEE (curve agli angoli, con contorno) sopra il terreno —
# molto più evidenti dell'ASCII. 4-connesse (come le genera A*). Fiumi sotto, strade sopra
# (i ponti "attraversano"). I fiumi si connettono ATTRAVERSO i ponti (river_conn include BRIDGE).
func _ow_draw_routes(map: BaseMap, x0: int, y0: int, x1: int, y1: int) -> void:
	# Piena luce: il buio lo applica l'overlay a gradiente, dopo (come il terreno).
	var river_draw: int = WorldData.FLAG_RIVER | WorldData.FLAG_BIG_RIVER
	var river_conn: int = river_draw | WorldData.FLAG_BRIDGE
	var road_conn: int  = WorldData.FLAG_ROAD | WorldData.FLAG_BRIDGE
	for layer: int in range(2):
		for y: int in range(y0, y1 + 1):
			var row: int = y * map.map_width
			for x: int in range(x0, x1 + 1):
				var f: int = int(WorldData.flags[row + x])
				if layer == 0:
					if (f & river_draw) == 0:
						continue
					var big: bool = (f & WorldData.FLAG_BIG_RIVER) != 0
					var rc: Color = _OvConstsR.BIG_RIVER_COLOR if big else _OvConstsR.RIVER_COLOR
					_ow_draw_route_cell(x, y, river_conn, rc, 4.0 if big else 3.0)
				else:
					if (f & road_conn) == 0:
						continue
					_ow_draw_route_cell(x, y, road_conn, _OvConstsR.ROAD_COLOR, 3.0)


func _ow_draw_route_cell(x: int, y: int, netmask: int, col: Color, w: float) -> void:
	var c := Vector2(x * _cell + _cell * 0.5, y * _cell + _cell * 0.5)
	var h: float = _cell * 0.5
	# Connessioni ortogonali (centro→bordo) E diagonali (centro→angolo): senza le diagonali
	# i tratti in diagonale diventavano puntini isolati (celle adiacenti solo per angolo).
	var orth: Array[Vector2i] = []
	for d: Vector2i in [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]:
		if _ow_flag(x + d.x, y + d.y, netmask):
			orth.append(d)
	var diag: Array[Vector2i] = []
	for d: Vector2i in [Vector2i(1, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(-1, -1)]:
		# SOLO contatto puramente diagonale: il vicino diagonale è rete MA i due ortogonali
		# adiacenti NON lo sono. Evita le "X"/travi quando il fiume è spesso o due linee sono
		# vicine (lì la connettività ortogonale basta già).
		if _ow_flag(x + d.x, y + d.y, netmask) and not _ow_flag(x + d.x, y, netmask) and not _ow_flag(x, y + d.y, netmask):
			diag.append(d)
	var base: Color = col
	base.a = 1.0
	var outline: Color = base.darkened(0.55)
	outline.a = 1.0
	# Bézier solo nel caso pulito: 2 ortogonali perpendicolari e nessuna diagonale.
	if orth.size() == 2 and orth[0] != -orth[1] and diag.is_empty():
		var p0 := c + Vector2(orth[0]) * h
		var p2 := c + Vector2(orth[1]) * h
		var pts := PackedVector2Array()
		for i: int in range(7):
			var t: float = i / 6.0
			var omt: float = 1.0 - t
			pts.append(omt * omt * p0 + 2.0 * omt * t * c + t * t * p2)
		draw_polyline(pts, outline, w + 2.0, true)
		draw_polyline(pts, base, w, true)
		return
	# Segmenti: ortogonali centro→bordo, diagonali centro→angolo. Giunto tondo al centro.
	for d: Vector2i in orth:
		draw_line(c, c + Vector2(d) * h, outline, w + 2.0, true)
	for d: Vector2i in diag:
		draw_line(c, c + Vector2(d) * h, outline, w + 2.0, true)
	draw_circle(c, (w + 2.0) * 0.5, outline)
	for d: Vector2i in orth:
		draw_line(c, c + Vector2(d) * h, base, w, true)
	for d: Vector2i in diag:
		draw_line(c, c + Vector2(d) * h, base, w, true)
	draw_circle(c, w * 0.5, base)


# Fills overlay[pos] = min(current, gradient_alpha) for all tiles in radius with LOS from origin.
# [fov-glide] Posizione VISIVA del player in coordinate-cella frazionarie (cella interi + offset di
# glide). Il falloff radiale dell'overlay usa questa per inseguire il player mentre scivola.
func _player_visual_cell(map: BaseMap) -> Vector2:
	var pl := map.get_player() as Node2D
	if pl == null:
		return Vector2(GameState.player_position)
	var rest: Vector2 = WorldManager.grid_to_world(GameState.player_position)
	return Vector2(GameState.player_position) + (pl.position - rest) / float(WorldManager.tile_size)


# [fov-glide] Dungeon/local: mentre il player scivola tra celle la sua CELLA (e quindi il LOS) è
# ferma ma la posizione VISIVA cambia → ridisegno ogni frame così la pozza di luce lo insegue (il
# _draw ricalcola l'overlay centrato sulla cella visiva; FOV in cache = niente raycast per frame).
func _process_fov_glide() -> void:
	var bm := get_parent() as BaseMap
	if bm == null or bm.map_type == "overworld":
		return
	var pl := bm.get_player() as Node2D
	if pl == null:
		return
	if pl.position.distance_squared_to(WorldManager.grid_to_world(GameState.player_position)) > 1.0:
		queue_redraw()


func _fill_overlay(map: BaseMap, overlay: Dictionary, origin: Vector2i, radius: int, vorigin: Vector2 = Vector2.INF, cached_fov: bool = false) -> void:
	# [fov-glide] vorigin = centro VISIVO (cella frazionaria) per il falloff radiale (insegue il
	# player che scivola). cached_fov: usa il FOV già calcolato (is_tile_visible = LOS player su
	# mossa) invece di raycast freschi → redraw ogni frame durante il glide senza costo raycast.
	var vo: Vector2 = vorigin if vorigin != Vector2.INF else Vector2(origin)
	overlay[origin] = 0.0
	for dy: int in range(-radius, radius + 1):
		for dx: int in range(-radius, radius + 1):
			if dx * dx + dy * dy > radius * radius:
				continue
			var tp := Vector2i(origin.x + dx, origin.y + dy)
			if tp.x < 0 or tp.y < 0 or tp.x >= map.map_width or tp.y >= map.map_height:
				continue
			if cached_fov:
				if map.is_tile_visible(tp) == 0:
					continue
			elif not map.has_line_of_sight(origin, tp):
				continue
			var dist: float = Vector2(tp).distance_to(vo)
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


# [sprite] Affisso enemy → variante palette dello sprite (equivalente sprite del color_tint
# ASCII). Solo il PRIMO affisso mappato conta (come il tint: "last wins", qui first-match).
const _AFFIX_VARIANT: Dictionary = {
	"venomous":  "poison",     # verde tossico
	"enraged":   "blood",      # rosso sangue
	"berserker": "molten",     # arancio infernale
	"swift":     "frost",      # ciano gelo
	"armored":   "spectral",   # azzurro pallido
	"ironclad":  "shadow",     # scuro desaturato
	"tough":     "undead",     # grigio osso
}


# [sprite] Nome-file sprite per un'entità-prop (per classe + stato); "" se ASCII.
func _entity_sprite_name(e: Node) -> String:
	if e is Enemy:
		# Chiave "enemy:<id>[:<variante>]" → risolta in assets/sprites/enemies/.
		var en := e as Enemy
		var variant: String = ""
		if en.is_boss:
			variant = "elite"   # boss = palette dorata (sprite-equivalente del rosso ASCII)
		else:
			for aid: Variant in en.affixes:
				if _AFFIX_VARIANT.has(str(aid)):
					variant = str(_AFFIX_VARIANT[str(aid)])
					break
		return "enemy:" + en.enemy_data_id + (":" + variant if variant != "" else "")
	if e is Chest:
		return "chest_open" if (e as Chest).is_looted() else "chest_closed"
	if e is LocalProp:
		return (e as LocalProp).prop_kind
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
const _OW_FOV_RADIUS: int = 18


func _draw_overworld(map: BaseMap) -> void:
	if _ow_terrain == null:   # con lo shader il terreno copre tutta la mappa (niente BG sotto)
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

	_ow_w = map.map_width
	_ow_h = map.map_height
	var use_spr: bool = _ow_sprites_available()

	# Pass 1: terreno a PIENA LUCE. Il buio/FOV lo applica il layer di luce separato (_ow_light),
	# che segue la posizione VISIVA del player → glide, non più gradiente per-cella nel _draw.
	for y in range(y0, y1 + 1):
		var row_off: int = y * map.map_width
		for x in range(x0, x1 + 1):
			var i: int = row_off + x
			# Nessuna FOW sulla vista principale: l'overworld è già tutto caricato/visibile,
			# solo oscurato dal gradiente (come i dungeon mostrano l'intero layout dimmato).
			var eco: int = WorldData.ecoregion[i]

			if use_spr:
				if _ow_terrain == null:   # shader terreno attivo → il quad GPU disegna i biomi
					_ow_draw_tile_sprite(x, y, eco)
				continue

			# --- fallback ASCII (piena luce; il buio lo applica l'overlay) ---
			var f: int = WorldData.flags[i]
			if eco == _OvConstsR.Ecoregion.SEA:
				draw_rect(Rect2(x * _cell, y * _cell, _cell, _cell), _OW_SEA)
				continue
			if eco == _OvConstsR.Ecoregion.LAKE:
				draw_rect(Rect2(x * _cell, y * _cell, _cell, _cell),
						_OvConstsR.ECOREGION_COLORS.get("lake", Color(0.20, 0.40, 0.65)) as Color)
				continue
			var ch: String
			var col: Color
			if (f & WorldData.FLAG_ROAD) != 0:
				ch = _OvConstsR.ROAD_CHAR;       col = _OvConstsR.ROAD_COLOR
			elif (f & WorldData.FLAG_BRIDGE) != 0:
				ch = _OvConstsR.BRIDGE_CHAR;     col = _OvConstsR.BRIDGE_COLOR
			elif (f & WorldData.FLAG_BIG_RIVER) != 0:
				ch = _OvConstsR.BIG_RIVER_CHAR;  col = _OvConstsR.BIG_RIVER_COLOR
			elif (f & WorldData.FLAG_RIVER) != 0:
				ch = _OvConstsR.RIVER_CHAR;      col = _OvConstsR.RIVER_COLOR
			else:
				var eco_name: String = _OvConstsR.ECOREGION_NAMES[eco]
				ch = str(_OvConstsR.ECOREGION_CHARS.get(eco_name, "."))
				col = _OvConstsR.ECOREGION_COLORS.get(eco_name, Color.MAGENTA) as Color
			draw_string(_font, Vector2(x * _cell, y * _cell + _baseline_y),
					ch, HORIZONTAL_ALIGNMENT_CENTER, _cell, _font_size, col)

	# Pass 2: strade/fiumi (piena luce), sopra il terreno.
	if use_spr:
		_ow_draw_routes(map, x0, y0, x1, y1)

	# Pass 3: siti a piena luce (il buio/FOV lo applica il layer _ow_light, sopra di loro).
	for s_v in WorldData.sites:
		var site: Site = s_v as Site
		if not site.discovered:
			continue
		var sp: Vector2i = site.position
		if sp.x < x0 or sp.x > x1 or sp.y < y0 or sp.y > y1:
			continue
		if use_spr:
			var stex: Texture2D = _ow_site_texture(_ow_site_key(site))
			if stex != null:
				draw_texture_rect(stex, Rect2(sp.x * _cell, sp.y * _cell, _cell, _cell), false, Color.WHITE)
				continue
		var glyph: String = str(_SITE_GLYPHS.get(site.site_type, "*"))
		var scol: Color = _SITE_COLORS.get(site.site_type, Color.MAGENTA) as Color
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
