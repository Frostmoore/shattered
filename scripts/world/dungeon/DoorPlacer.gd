class_name DoorPlacer
## [dungeon-redesign B.3] Proprietario UNICO delle porte.
##
## Builder decide le connessioni → Painter scava i corridoi (`corridor_cells`) →
## DoorPlacer mette UNA porta per connessione alla "bocca" del corridoio (la
## prima cella del corridoio che sta FUORI da entrambe le stanze collegate).
## Le porte NON stanno più in `ContentPlacer` (che resta chest/falò/scale).
##
## Va eseguito DOPO Content/Enemy così evita le celle già occupate (scale/chest/
## falò/nemici). In Macro-B tutte le porte sono NORMAL; LOCKED/SECRET in D/E.


static func place(data: MapData, rooms: Array[DungeonRoom], connections: Array[DungeonConnection]) -> void:
	var occupied: Dictionary = {}
	for t: Dictionary in data.transitions:
		var tp: Variant = t.get("position")
		if tp is Vector2i:
			occupied[tp as Vector2i] = true
	for ent: Dictionary in data.entity_defs:
		var ep: Dictionary = ent.get("pos", {}) as Dictionary
		occupied[Vector2i(int(ep.get("x", -1)), int(ep.get("y", -1)))] = true

	var by_id: Dictionary = {}
	for r: DungeonRoom in rooms:
		by_id[r.id] = r

	var uid: int = 0
	for c: DungeonConnection in connections:
		if c.corridor_cells.is_empty():
			continue
		var ra: DungeonRoom = by_id.get(c.from_room_id, null)
		var rb: DungeonRoom = by_id.get(c.to_room_id, null)
		if ra == null or rb == null:
			continue
		var door_pos: Vector2i = _mouth(c.corridor_cells, ra.rect, rb.rect)
		if door_pos == Vector2i(-1, -1) or occupied.has(door_pos):
			continue
		c.door_pos = door_pos
		# [E.3/E.4] door_type pre-impostato da FloorGenerator per secret/vault.
		match c.door_type:
			DungeonConnection.DoorType.SECRET:
				data.add_entity("secret_door", "secret_%d" % uid, door_pos, {})
			DungeonConnection.DoorType.LOCKED:
				data.add_entity("door", "vaultdoor_%d" % uid, door_pos, {"locked": true, "key_id": "chiave_vault"})
			_:
				c.door_type = DungeonConnection.DoorType.NORMAL
				data.add_entity("door", "door_%d" % uid, door_pos, {})
		occupied[door_pos] = true
		uid += 1


## Prima cella del corridoio che è fuori da ENTRAMBE le stanze (il corridoio
## "vero" fra le due). Vector2i(-1,-1) se le stanze sono attaccate (nessun
## corridoio intermedio → niente porta).
static func _mouth(cells: Array[Vector2i], rect_a: Rect2i, rect_b: Rect2i) -> Vector2i:
	for p: Vector2i in cells:
		if not rect_a.has_point(p) and not rect_b.has_point(p):
			return p
	return Vector2i(-1, -1)
