class_name LDLayerRuler
extends Control

signal picked(layer: LevelLayer)
signal depth_dragged(layer: LevelLayer, distance: float)

const SIDE: float = 14.0
const AXIS_Y: float = 22.0
const CHIP_TOP: float = 34.0
const CHIP_HEIGHT: float = 20.0
const CHIP_GAP: float = 4.0
const CHIP_PAD: float = 8.0
const MIN_RANGE: float = 3.0
const RANGE_PAD: float = 0.5
const FONT: Font = preload("res://assets/font/pixel_redux_border.fnt")
const FONT_SIZE: int = 16
const AXIS_COLOR: Color = Color(1.0, 1.0, 1.0, 0.35)
const LINE_COLOR: Color = Color(1.0, 1.0, 1.0, 0.55)
const ACTIVE_COLOR: Color = Color("#3da4ff")
const MAIN_COLOR: Color = Color(1.0, 1.0, 1.0, 0.9)
const BACKING: Color = Color(0.07, 0.09, 0.13, 1.0)

var layers: Array[LevelLayer] = []
var labels: Dictionary[LevelLayer, String] = {}
var active: LevelLayer
var anchor: LevelLayer

var _rects: Dictionary[LevelLayer, Rect2] = {}
var _low: float = 0.0
var _high: float = MIN_RANGE
var _dragging: LevelLayer
var _hovered: LevelLayer
var _rows: int = 1


func show_layers(shown: Array[LevelLayer], names: Dictionary[LevelLayer, String]) -> void:
	layers = shown
	labels = names
	if _dragging == null:
		_fit_range()
	
	_layout()
	queue_redraw()


func _draw() -> void:
	_layout()
	draw_line(Vector2(SIDE, AXIS_Y), Vector2(size.x - SIDE, AXIS_Y), AXIS_COLOR, 1.0)
	_text(Vector2(0.0, AXIS_Y - 6.0), "NEAR", AXIS_COLOR, -1.0, HORIZONTAL_ALIGNMENT_LEFT)
	_text(Vector2(size.x - 40.0, AXIS_Y - 6.0), "FAR", AXIS_COLOR, 40.0, HORIZONTAL_ALIGNMENT_RIGHT)
	for mark: int in range(ceili(_low), floori(_high) + 1):
		var x: float = _x_of(float(mark))
		draw_line(Vector2(x, AXIS_Y - 3.0), Vector2(x, AXIS_Y + 3.0), AXIS_COLOR, 1.0)
		_text(Vector2(x - 20.0, AXIS_Y + 14.0), str(mark), AXIS_COLOR, 40.0, HORIZONTAL_ALIGNMENT_CENTER)
	
	for layer: LevelLayer in layers:
		var rect: Rect2 = _rects.get(layer)
		var color: Color = _color_of(layer)
		var x: float = _x_of(layer.get_effective_distance())
		draw_line(Vector2(x, AXIS_Y), Vector2(x, rect.position.y), Color(color, 0.35), 1.0)
		draw_rect(rect, BACKING)
		if layer == active or layer == _hovered:
			draw_rect(rect, Color(color, 0.2 if layer == active else 0.1))
		
		draw_rect(rect, color, false, 2.0 if layer == active or layer == anchor else 1.0)
		_text(
				Vector2(rect.position.x, rect.position.y + 15.0),
				labels.get(layer, ""),
				color,
				rect.size.x,
				HORIZONTAL_ALIGNMENT_CENTER,
		)


func _gui_input(event: InputEvent) -> void:
	var button: InputEventMouseButton = event as InputEventMouseButton
	if button and button.button_index == MOUSE_BUTTON_LEFT:
		if button.pressed:
			var hit: LevelLayer = _hit(button.position)
			if hit:
				picked.emit(hit)
				_dragging = hit if hit.is_decoration else null
		else:
			_dragging = null
			_fit_range()
			queue_redraw()
		
		accept_event()
		return
	
	var motion: InputEventMouseMotion = event as InputEventMouseMotion
	if motion == null:
		return
	
	if _dragging:
		depth_dragged.emit(_dragging, snappedf(_depth_at(motion.position.x), 0.1))
		accept_event()
		return
	
	var hovered: LevelLayer = _hit(motion.position)
	if hovered != _hovered:
		_hovered = hovered
		mouse_default_cursor_shape = (
				Control.CURSOR_ARROW
				if hovered == null
				else (Control.CURSOR_HSIZE if hovered.is_decoration else Control.CURSOR_POINTING_HAND)
		)
		queue_redraw()


func _get_minimum_size() -> Vector2:
	return Vector2(0.0, CHIP_TOP + _rows * (CHIP_HEIGHT + CHIP_GAP) + CHIP_GAP)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_layout()


func _fit_range() -> void:
	_low = 0.0
	_high = MIN_RANGE
	for layer: LevelLayer in layers:
		_low = minf(_low, layer.get_effective_distance())
		_high = maxf(_high, layer.get_effective_distance() + RANGE_PAD)


func _layout() -> void:
	if size.x <= SIDE * 2.0:
		return
	
	_rects.clear()
	var placed: Array[Rect2] = []
	for layer: LevelLayer in layers:
		var text: String = String(labels.get(layer, "")).to_upper()
		var width: float = FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
		width += CHIP_PAD * 2.0
		var x: float = clampf(_x_of(layer.get_effective_distance()) - width / 2.0, 0.0, size.x - width)
		var rect: Rect2 = Rect2(x, CHIP_TOP, width, CHIP_HEIGHT)
		while placed.any(func(other: Rect2) -> bool: return other.grow(CHIP_GAP / 2.0).intersects(rect)):
			rect.position.y += CHIP_HEIGHT + CHIP_GAP
		
		placed.append(rect)
		_rects.set(layer, rect)
	
	var rows: int = 1
	for rect: Rect2 in _rects.values():
		rows = maxi(rows, roundi((rect.position.y - CHIP_TOP) / (CHIP_HEIGHT + CHIP_GAP)) + 1)
	
	if rows != _rows:
		_rows = rows
		update_minimum_size()


func _x_of(depth: float) -> float:
	return lerpf(SIDE, size.x - SIDE, inverse_lerp(_low, _high, depth))


func _depth_at(x: float) -> float:
	return clampf(
			lerpf(_low, _high, inverse_lerp(SIDE, size.x - SIDE, x)),
			LevelLayer.DISTANCE_MIN,
			LevelLayer.DISTANCE_MAX,
	)


func _color_of(layer: LevelLayer) -> Color:
	var tag: Color = LDLevelHandler.tag_color(layer.color_tag)
	var color: Color = (
			ACTIVE_COLOR
			if layer == active
			else (tag if tag.a > 0.0 else (MAIN_COLOR if layer == anchor else LINE_COLOR))
	)
	if not layer.is_effective_visible():
		color.a *= 0.4
	
	return color


func _hit(point: Vector2) -> LevelLayer:
	for layer: LevelLayer in layers:
		if (_rects.get(layer, Rect2()) as Rect2).has_point(point):
			return layer
	
	return null


func _text(
		at: Vector2,
		text: String,
		color: Color,
		width: float,
		alignment: HorizontalAlignment,
) -> void:
	draw_string(FONT, at, text.to_upper(), alignment, width, FONT_SIZE, color)
