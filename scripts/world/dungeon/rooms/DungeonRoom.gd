class_name DungeonRoom
## [dungeon-redesign A.1] Stanza astratta del dungeon.
##
## Espone `rect: Rect2i` (shim col vecchio Array[Rect2i]): la pipeline continua
## a emettere Array[Rect2i] + indici entrance/boss/exit, così EnemyPlacer e
## ContentPlacer NON cambiano. `type`/`role`/`neighbour_ids` sono gli arricchimenti
## usati dalle fasi successive (room types, builder di topologia, painter).
##
## `id` è stabile e in Fase A coincide con l'indice nell'array delle stanze.

enum Type {
	STANDARD,
	ENTRANCE,
	EXIT,
	BOSS,
	CONNECTION,
	TREASURE,
	GUARD,
	SHRINE,
	SECRET,
	VAULT,
	SHOP,
}

const SIZE_NORMAL := 0
const SIZE_LARGE  := 1
const SIZE_GIANT  := 2

var id: int = -1
var rect: Rect2i = Rect2i()
var type: int = Type.STANDARD
var role: String = "standard"           # entrance|exit|boss|standard|treasure|guard|...
var size_cat: int = SIZE_NORMAL
var neighbour_ids: Array[int] = []       # grafo logico (id stanze adiacenti)
var archetype_hint: String = ""          # opz. bias per EnemyPlacer (es. "bastion")
var content_tags: Array[String] = []     # opz. es. ["guaranteed_chest", "locked"]
var paint_style: String = ""             # opz. override painter


func _init(p_id: int = -1, p_rect: Rect2i = Rect2i()) -> void:
	id = p_id
	rect = p_rect


func center() -> Vector2i:
	return rect.position + Vector2i(rect.size.x / 2, rect.size.y / 2)
