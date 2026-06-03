class_name BasePainter
## [dungeon-redesign A.1] Painter base: scava gli interni delle stanze e i
## corridoi (dalle connessioni del grafo) in un `wall_set` (Dictionary
## Vector2i→true). Ritorna il wall_set — tutto ciò che NON è scavato resta muro.
##
## In Fase A non produce ancora il tile-grid a livelli / decori: quelli arrivano
## in Macro-C (theme painters). Lo scavo è deterministico (niente rng).


static func paint(rooms: Array[DungeonRoom], connections: Array[DungeonConnection], width: int, height: int) -> Dictionary:
	# Tutto muro all'inizio.
	var wall_set: Dictionary = {}
	for y: int in range(height):
		for x: int in range(width):
			wall_set[Vector2i(x, y)] = true

	# Interni delle stanze.
	var rects: Array[Rect2i] = []
	for r: DungeonRoom in rooms:
		rects.append(r.rect)
		for ry: int in range(r.rect.position.y, r.rect.position.y + r.rect.size.y):
			for rx: int in range(r.rect.position.x, r.rect.position.x + r.rect.size.x):
				wall_set.erase(Vector2i(rx, ry))

	# Corridoi: scava ogni connessione e registra le celle scavate in
	# `corridor_cells` (servono al DoorPlacer per trovare la "bocca" del corridoio).
	var by_id: Dictionary = {}
	for r: DungeonRoom in rooms:
		by_id[r.id] = r
	for c: DungeonConnection in connections:
		var ra: DungeonRoom = by_id.get(c.from_room_id, null)
		var rb: DungeonRoom = by_id.get(c.to_room_id, null)
		if ra == null or rb == null:
			continue
		c.corridor_cells = CorridorBuilder.carve_one(wall_set, ra.center(), rb.center())

	return wall_set
