class_name MapData

var id: String = ""
var type: String = ""        # "overworld" | "village" | "dungeon" | "building"
var width: int = 0
var height: int = 0
var walls: Array[Vector2i] = []
var transitions: Array[Dictionary] = []   # {position, target_id, target_type, target_position}
var entity_defs: Array[Dictionary] = []   # {kind, uid, pos, params}
var metadata: Dictionary = {}
var player_start: Vector2i = Vector2i(1, 1)  # default spawn when entering this map

# [dungeon-redesign C.1] Tile-grid a livelli (z-index). Ogni layer è una griglia
# width*height (indice = y*width+x) di valori `categoria*16+variante` (vocabolario
# City Builder). Layer 0 = terreno base; layer >0 = overlay (0 = trasparente).
# OPZIONALE: vuoto → il renderer usa il tema binario (mappe esistenti invariate).
# La COLLISIONE resta da `walls` (cosmetico): vedi MapRenderer/TileVocabulary.
var tile_layers: Array[PackedByteArray] = []
# [local map / City Builder] griglia tile INT (value=cat*16+var, w*h, -1=nessuno). Usata
# dalle local map handcrafted (cat 16=256-271 sfora il byte di tile_layers). Derivata dal
# template (CityGenerator) → non serializzata. Vuota per dungeon/overworld.
var tiles_int: PackedInt32Array = PackedInt32Array()
# [local map] layer OVERLAY decorazioni (cat 10-16) sopra il base; -1 = nessuna. Disegnato
# dal renderer SOPRA tiles_int (la trasparenza rivela il terreno). Derivato dal template.
var tiles_overlay_int: PackedInt32Array = PackedInt32Array()


func add_border_walls() -> void:
	for x: int in range(width):
		walls.append(Vector2i(x, 0))
		walls.append(Vector2i(x, height - 1))
	for y: int in range(height):
		walls.append(Vector2i(0, y))
		walls.append(Vector2i(width - 1, y))


func add_blocked_rect(top_left: Vector2i, size: Vector2i) -> void:
	for y: int in range(top_left.y, top_left.y + size.y):
		for x: int in range(top_left.x, top_left.x + size.x):
			walls.append(Vector2i(x, y))


func add_transition(pos: Vector2i, target_id: String, target_type: String, target_pos: Vector2i) -> void:
	transitions.append({
		"position":        pos,
		"target_id":       target_id,
		"target_type":     target_type,
		"target_position": target_pos
	})


func add_entity(kind: String, uid: String, pos: Vector2i, params: Dictionary) -> void:
	entity_defs.append({
		"kind":   kind,
		"uid":    uid,
		"pos":    {"x": pos.x, "y": pos.y},
		"params": params.duplicate(true)
	})


func serialize() -> Dictionary:
	var wall_arr: Array = []
	for w: Vector2i in walls:
		wall_arr.append([w.x, w.y])

	var trans_arr: Array = []
	for t: Dictionary in transitions:
		var ts: Dictionary = t.duplicate(true)
		var p: Variant = ts.get("position")
		if p is Vector2i:
			ts["position"] = {"x": (p as Vector2i).x, "y": (p as Vector2i).y}
		var tp: Variant = ts.get("target_position")
		if tp is Vector2i:
			ts["target_position"] = {"x": (tp as Vector2i).x, "y": (tp as Vector2i).y}
		trans_arr.append(ts)

	return {
		"id":          id,
		"type":        type,
		"width":       width,
		"height":      height,
		"walls":       wall_arr,
		"transitions": trans_arr,
		"entity_defs": entity_defs.duplicate(true),
		"metadata":    metadata.duplicate(true),
		# [redesign-v2 Fase 10 hotfix2] player_start serializzato per preservare lo
		# spawn point dopo save/load (importante per dungeon prebuilt).
		"player_start": {"x": player_start.x, "y": player_start.y},
		# [C.1] tile-grid a livelli, RLE-encoded (vuoto → assente alla riapertura)
		"tile_layers": _serialize_tile_layers(),
	}


static func from_dict(d: Dictionary) -> MapData:
	var data := MapData.new()
	data.id     = str(d.get("id",     ""))
	data.type   = str(d.get("type",   "dungeon"))
	data.width  = int(d.get("width",  0))
	data.height = int(d.get("height", 0))
	data.metadata = (d.get("metadata", {}) as Dictionary).duplicate(true)

	var raw_walls: Variant = d.get("walls", [])
	if raw_walls is Array:
		for w: Variant in (raw_walls as Array):
			if w is Array and (w as Array).size() >= 2:
				data.walls.append(Vector2i(int((w as Array)[0]), int((w as Array)[1])))

	var raw_trans: Variant = d.get("transitions", [])
	if raw_trans is Array:
		for t: Variant in (raw_trans as Array):
			if not t is Dictionary:
				continue
			var td: Dictionary = (t as Dictionary).duplicate(true)
			var p: Variant = td.get("position")
			if p is Dictionary:
				td["position"] = Vector2i(int((p as Dictionary).get("x", 0)), int((p as Dictionary).get("y", 0)))
			var tp: Variant = td.get("target_position")
			if tp is Dictionary:
				td["target_position"] = Vector2i(int((tp as Dictionary).get("x", 0)), int((tp as Dictionary).get("y", 0)))
			data.transitions.append(td)

	var raw_ent: Variant = d.get("entity_defs", [])
	if raw_ent is Array:
		for e: Variant in (raw_ent as Array):
			if e is Dictionary:
				data.entity_defs.append((e as Dictionary).duplicate(true))

	# [redesign-v2 Fase 10 hotfix2] player_start
	var raw_ps: Variant = d.get("player_start", null)
	if raw_ps is Dictionary:
		data.player_start = Vector2i(
				int((raw_ps as Dictionary).get("x", 1)),
				int((raw_ps as Dictionary).get("y", 1)))

	# [C.1] tile-grid a livelli (RLE)
	var raw_tl: Variant = d.get("tile_layers", [])
	if raw_tl is Array:
		var n: int = data.width * data.height
		for layer_v: Variant in (raw_tl as Array):
			if layer_v is Array:
				data.tile_layers.append(_rle_decode(layer_v as Array, n))

	return data


# ── Tile-grid serialization (RLE flat: [val, count, val, count, ...]) ──────────

func _serialize_tile_layers() -> Array:
	var out: Array = []
	for layer: PackedByteArray in tile_layers:
		out.append(_rle_encode(layer))
	return out


static func _rle_encode(layer: PackedByteArray) -> Array:
	var out: Array = []
	var i: int = 0
	var n: int = layer.size()
	while i < n:
		var v: int = layer[i]
		var c: int = 1
		while i + c < n and layer[i + c] == v:
			c += 1
		out.append(v)
		out.append(c)
		i += c
	return out


static func _rle_decode(rle: Array, expected: int) -> PackedByteArray:
	var out: PackedByteArray = PackedByteArray()
	var i: int = 0
	while i + 1 < rle.size():
		var v: int = int(rle[i])
		var c: int = int(rle[i + 1])
		for _k: int in range(c):
			out.append(v)
		i += 2
	if expected > 0 and out.size() != expected:
		out.resize(expected)
	return out
