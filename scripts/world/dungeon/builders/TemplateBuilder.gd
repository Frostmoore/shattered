class_name TemplateBuilder
## [dungeon-redesign D.4] Builder per dungeon HANDCRAFTED / quest: legge un layout
## FISSO da `data/dungeon/templates/<id>.json` (editabile) e produce la STESSA
## struttura dei builder procedurali ({rooms, connections, role_to_room_id}), così
## il resto della pipeline (Paint → Content → Enemy → Door → Props → Theme) è
## invariato. Opt-in: `enemy_balance["template"] = "<id>"` → `FloorGenerator` lo usa.
##
## Formato template (JSON):
##   {
##     "width": int (opz.),  "height": int (opz.),   # bounds; altrimenti calcolati dai rect
##     "rooms": [ {"rect":[x,y,w,h], "role":"entrance|boss|exit|standard|treasure|guard|shrine",
##                 "archetype_hint":str (opz.), "content_tags":[str] (opz.)} , ... ],
##     "connections": [ [i, j], ... ]   # indici nell'array rooms
##   }

const _DIR := "res://data/dungeon/templates/"


## Carica un template per id; {} se mancante/malformato.
static func load_template(template_id: String) -> Dictionary:
	if template_id == "":
		return {}
	var path: String = _DIR + template_id + ".json"
	if not FileAccess.file_exists(path):
		push_error("TemplateBuilder: template non trovato: " + path)
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if parsed is Dictionary:
		return parsed as Dictionary
	push_error("TemplateBuilder: JSON malformato: " + path)
	return {}


## Dimensione mappa: esplicita (width/height) o derivata dai rect (+1 bordo).
static func bounds(template: Dictionary) -> Vector2i:
	if template.has("width") and template.has("height"):
		return Vector2i(int(template["width"]), int(template["height"]))
	var mx: int = 8
	var my: int = 8
	for r_v: Variant in (template.get("rooms", []) as Array):
		var rc: Array = (r_v as Dictionary).get("rect", [0, 0, 4, 4]) as Array
		mx = maxi(mx, int(rc[0]) + int(rc[2]) + 1)
		my = maxi(my, int(rc[1]) + int(rc[3]) + 1)
	return Vector2i(mx, my)


## Costruisce rooms+connections+role_map dal template. Firma compatibile coi builder
## procedurali (rng/bounds inutilizzati ma presenti per uniformità).
static func build(_rng: RandomNumberGenerator, _bounds: Vector2i, template: Dictionary) -> Dictionary:
	var rooms: Array[DungeonRoom] = []
	var role_map: Dictionary = {}
	var room_defs: Array = template.get("rooms", []) as Array

	for i: int in range(room_defs.size()):
		var rd: Dictionary = room_defs[i] as Dictionary
		var rc: Array = rd.get("rect", [1, 1, 4, 4]) as Array
		var room := DungeonRoom.new(i, Rect2i(int(rc[0]), int(rc[1]), int(rc[2]), int(rc[3])))
		var role: String = str(rd.get("role", "standard"))
		room.role = role
		room.type = _type_for_role(role)
		room.archetype_hint = str(rd.get("archetype_hint", ""))
		var tags: Array[String] = []
		for t_v: Variant in (rd.get("content_tags", []) as Array):
			tags.append(str(t_v))
		room.content_tags = tags
		if role == "entrance" or role == "boss" or role == "exit":
			role_map[role] = i
		rooms.append(room)

	var connections: Array[DungeonConnection] = []
	for c_v: Variant in (template.get("connections", []) as Array):
		var pair: Array = c_v as Array
		if pair.size() < 2:
			continue
		var a: int = int(pair[0])
		var b: int = int(pair[1])
		if a < 0 or b < 0 or a >= rooms.size() or b >= rooms.size() or a == b:
			continue
		var conn := DungeonConnection.new(a, b)
		conn.door_type = DungeonConnection.DoorType.NORMAL
		connections.append(conn)
		if not rooms[a].neighbour_ids.has(b):
			rooms[a].neighbour_ids.append(b)
		if not rooms[b].neighbour_ids.has(a):
			rooms[b].neighbour_ids.append(a)

	# Fallback ruoli mancanti (robustezza: il template dovrebbe definirli).
	if not role_map.has("entrance"):
		role_map["entrance"] = 0
	if not role_map.has("exit"):
		role_map["exit"] = maxi(0, rooms.size() - 1)
	if not role_map.has("boss"):
		role_map["boss"] = role_map["exit"]

	return {"rooms": rooms, "connections": connections, "role_to_room_id": role_map, "builder": "template"}


static func _type_for_role(role: String) -> int:
	match role:
		"entrance": return DungeonRoom.Type.ENTRANCE
		"exit":     return DungeonRoom.Type.EXIT
		"boss":     return DungeonRoom.Type.BOSS
		"treasure": return DungeonRoom.Type.TREASURE
		"guard":    return DungeonRoom.Type.GUARD
		"shrine":   return DungeonRoom.Type.SHRINE
		"vault":    return DungeonRoom.Type.VAULT
		_:          return DungeonRoom.Type.STANDARD
