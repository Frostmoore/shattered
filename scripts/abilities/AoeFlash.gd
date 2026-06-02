extends Node2D

# AoeFlash: visivo one-shot per gli effetti ad area. Disegna tile pieni
# (world-space) sull'area colpita e svanisce in ~0.45s, poi si libera.
# Aggiunto come figlio della mappa (come Line2D dei colpi singoli).

var _tiles: Array      = []      # Array[Vector2i]
var _ts:    int        = 16
var _color: Color      = Color(1.0, 0.45, 0.1, 0.5)


func setup(tiles: Array, tile_size: int, color: Color) -> void:
	_tiles = tiles
	_ts    = tile_size
	_color = color
	z_index = 90
	queue_redraw()
	var tw: Tween = create_tween()
	tw.tween_interval(0.08)                                # breve flash pieno
	tw.tween_property(self, "modulate:a", 0.0, 0.40)       # dissolvenza
	tw.tween_callback(queue_free)


func _draw() -> void:
	for t: Variant in _tiles:
		if not t is Vector2i:
			continue
		var tile: Vector2i = t as Vector2i
		var pos := Vector2(tile.x * _ts, tile.y * _ts)
		# Riempimento + bordo per leggibilità.
		draw_rect(Rect2(pos, Vector2(_ts, _ts)), _color)
		draw_rect(Rect2(pos, Vector2(_ts, _ts)),
			Color(_color.r, _color.g, _color.b, minf(1.0, _color.a + 0.35)), false, 1.0)
