class_name DungeonConnection
## [dungeon-redesign A.1] Connessione fisica fra due stanze (arco del grafo).
##
## In Fase A trasporta solo gli id delle stanze collegate; `door_pos`,
## `corridor_cells` e `door_type` vengono popolati dalle fasi successive
## (BasePainter registra le celle scavate, DoorPlacer piazza le porte).

enum DoorType { NONE, NORMAL, LOCKED, SECRET }

var from_room_id: int = -1
var to_room_id: int = -1
var door_pos: Vector2i = Vector2i(-1, -1)       # cella della porta (o -1,-1 se nessuna)
var corridor_cells: Array[Vector2i] = []         # celle scavate del corridoio
var door_type: int = DoorType.NONE


func _init(p_from: int = -1, p_to: int = -1) -> void:
	from_room_id = p_from
	to_room_id = p_to
