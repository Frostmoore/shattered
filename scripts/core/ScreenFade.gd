extends CanvasLayer

const DURATION: float = 0.35

# [loading] Schermata di transizione: nero pieno + barra sottile in basso a sx.
const _LOAD_MIN_TIME: float = 0.45
const _BAR_W: float = 160.0
const _BAR_H: float = 4.0
const _BAR_MARGIN: float = 16.0

var _rect: ColorRect
var _bar_bg: ColorRect
var _bar_fill: ColorRect
var _loading: bool = false
var _load_left: float = 0.0
var _load_t: float = 0.0


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rect = ColorRect.new()
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.color = Color(0.0, 0.0, 0.0, 0.0)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_rect)
	# Barra di caricamento (nascosta finché non c'è una transizione).
	_bar_bg = ColorRect.new()
	_bar_bg.color = Color(0.16, 0.15, 0.18, 1.0)
	_bar_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar_bg.visible = false
	add_child(_bar_bg)
	_bar_fill = ColorRect.new()
	_bar_fill.color = Color(0.78, 0.66, 0.24, 1.0)   # oro tenue, coerente coi pannelli UI
	_bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar_fill.visible = false
	add_child(_bar_fill)
	_layout_bar()
	get_viewport().size_changed.connect(_layout_bar)


func _layout_bar() -> void:
	if _bar_bg == null:
		return
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var y: float = vp.y - _BAR_MARGIN - _BAR_H
	_bar_bg.position = Vector2(_BAR_MARGIN, y)
	_bar_bg.size = Vector2(_BAR_W, _BAR_H)
	_bar_fill.position = Vector2(_BAR_MARGIN, y)
	_bar_fill.size = Vector2(_BAR_W * 0.34, _BAR_H)


# [loading] Mostra schermo nero + barra animata per segnalare una transizione di mappa.
# Si auto-nasconde dopo `min_time` (il caricamento vero ormai è veloce: serve come segnale).
func begin_loading(min_time: float = _LOAD_MIN_TIME) -> void:
	if _rect == null:
		return
	_loading = true
	_load_left = maxf(0.05, min_time)
	_load_t = 0.0
	_rect.color = Color(0.0, 0.0, 0.0, 1.0)
	_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	_layout_bar()
	_bar_bg.visible = true
	_bar_fill.visible = true


func _end_loading() -> void:
	_loading = false
	if _bar_bg != null:
		_bar_bg.visible = false
		_bar_fill.visible = false
	if _rect != null:
		_rect.color = Color(0.0, 0.0, 0.0, 0.0)
		_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	if not _loading:
		return
	_load_t += delta
	# Barra indeterminata: un segmento che scorre avanti-indietro (ping-pong).
	var seg: float = _BAR_W * 0.34
	var travel: float = _BAR_W - seg
	var p: float = fmod(_load_t * 0.9, 1.0)
	var pp: float = (p * 2.0) if p < 0.5 else (2.0 - p * 2.0)
	_bar_fill.position.x = _BAR_MARGIN + travel * pp
	_load_left -= delta
	if _load_left <= 0.0:
		_end_loading()


# Fades to black, calls on_peak (save/respawn/heal), then fades back in.
# Calls on_complete when the fade-in finishes.
func fade(on_peak: Callable = Callable(), on_complete: Callable = Callable()) -> void:
	var tween: Tween = create_tween()
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(_rect, "color:a", 1.0, DURATION)
	tween.tween_callback(func() -> void:
		if on_peak.is_valid():
			on_peak.call()
	)
	tween.tween_property(_rect, "color:a", 0.0, DURATION)
	tween.tween_callback(func() -> void:
		if on_complete.is_valid():
			on_complete.call()
	)
