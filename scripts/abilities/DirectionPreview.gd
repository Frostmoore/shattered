extends Node2D

# DirectionPreview: indicatore visivo per le ability a target "direction".
# Mostra i raggi nelle 4 direzioni cardinali dall'origine fino a `range`
# tile, così il player vede la portata e capisce di dover premere una
# freccia. Puramente visivo (nessun input): il Player gestisce la freccia.

const COL_RAY:    Color = Color(0.20, 0.85, 1.0, 0.30)   # ciano semitrasparente
const COL_FIRST:  Color = Color(0.30, 0.95, 1.0, 0.55)   # primo tile più marcato

var _origin: Vector2i = Vector2i.ZERO
var _range:  int      = 1
var _ts:     int      = 16


func show_preview(origin: Vector2i, rng: int, tile_size: int) -> void:
	_origin = origin
	_range  = maxi(1, rng)
	_ts     = tile_size
	z_index = 80
	visible = true
	queue_redraw()


func _draw() -> void:
	for dir: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
		for step: int in range(1, _range + 1):
			var t: Vector2i = _origin + dir * step
			var pos := Vector2(t.x * _ts, t.y * _ts)
			var col: Color = COL_FIRST if step == 1 else COL_RAY
			draw_rect(Rect2(pos, Vector2(_ts, _ts)), col)
			draw_rect(Rect2(pos, Vector2(_ts, _ts)),
				Color(col.r, col.g, col.b, minf(1.0, col.a + 0.3)), false, 1.0)
