class_name LDLayerDepth
extends Control

signal picked(layer: LevelLayer)
signal depth_dragged(layer: LevelLayer, distance: float)

const EDGE: float = 18.0
const HINT_SPACE: float = 16.0
const INSET: float = 4.0
const MIN_PANE: float = 36.0
const MAX_PANE: float = 64.0
const PANE_SHARE: float = 0.3
const FAR_WIDTH: float = 0.55
const FAN: float = 16.0
const MIN_TIER_GAP: float = 20.0
const TIER_STEP: float = 0.55
const TIER_EPSILON: float = 0.05
const DRAG_RATE: float = 0.02
const GHOST_ALPHA: float = 0.6
const DASH: float = 4.0
const LABEL_PAD: Vector2 = Vector2(6.0, 15.0)
const FONT: Font = preload("res://assets/font/pixel_redux_border.fnt")
const FONT_SIZE: int = 16
const LINE_COLOR: Color = Color(1.0, 1.0, 1.0, 0.55)
const ACTIVE_COLOR: Color = Color("#3da4ff")
const MUTE_COLOR: Color = Color(1.0, 1.0, 1.0, 0.4)
const MAIN_COLOR: Color = Color(1.0, 1.0, 1.0, 0.9)
const BACKING: Color = Color(0.07, 0.09, 0.13, 1.0)
const ACTIVE_FILL: float = 0.18
const HOVER_LIFT: float = 0.25
const ISO_SKEW: float = 0.35
const ISO_DRIFT: float = 18.0
const ISO_PLANE: float = 0.55
const MAP_PAD: Vector2 = Vector2(6.0, 20.0)
const MAP_ALPHA: float = 0.45
const MIN_DOT: float = 1.5

var layers: Array[LevelLayer] = []
var labels: Dictionary[LevelLayer, String] = {}
var active: LevelLayer
var anchor: LevelLayer
var isometric: bool = false

var _rects: Dictionary[LevelLayer, Rect2] = {}
var _bounds: Rect2 = Rect2()
var _planes: Dictionary[LevelLayer, PackedVector2Array] = {}
var _hovered: LevelLayer
var _dragging: LevelLayer
var _drag_from: float = 0.0
var _drag_depth: float = 0.0


func show_layers(shown: Array[LevelLayer], names: Dictionary[LevelLayer, String]) -> void:
	layers = shown
	labels = names
	queue_redraw()


func _draw() -> void:
	_layout()
	_text(Vector2(INSET, EDGE - 6.0), "FAR", MUTE_COLOR)
	_text(Vector2(INSET, size.y - HINT_SPACE - 2.0), "NEAR", MUTE_COLOR)
	if active and active.is_decoration:
		_text(
				Vector2(INSET, size.y - 2.0),
				"Drag up or down to change distance",
				MUTE_COLOR,
				size.x - INSET * 2.0,
				HORIZONTAL_ALIGNMENT_CENTER,
		)
	
	var ahead: Array[LevelLayer] = _ahead_of_active()
	var back_to_front: Array[LevelLayer] = layers.duplicate()
	back_to_front.reverse()
	if isometric:
		for layer: LevelLayer in back_to_front:
			_draw_plane(layer)
		return
	
	for layer: LevelLayer in back_to_front:
		if ahead.has(layer):
			_draw_ghost(layer)
	
	for layer: LevelLayer in back_to_front:
		if not ahead.has(layer):
			_draw_pane(layer)


func _draw_pane(layer: LevelLayer) -> void:
	var rect: Rect2 = _rects.get(layer)
	var color: Color = _color_of(layer)
	draw_rect(rect, BACKING)
	if layer == active:
		draw_rect(rect, Color(color, ACTIVE_FILL))
	elif layer == _hovered:
		draw_rect(rect, Color(color, ACTIVE_FILL * 0.5))
	
	_draw_map(layer, rect, color)
	draw_rect(rect, color, false, 2.0 if layer == active or layer == anchor else 1.0)
	_draw_labels(layer, rect.position.y + LABEL_PAD.y, rect, color)


func _draw_map(layer: LevelLayer, rect: Rect2, color: Color) -> void:
	var area: Rect2 = Rect2(
			rect.position + MAP_PAD,
			rect.size - Vector2(MAP_PAD.x * 2.0, MAP_PAD.y + MAP_PAD.x),
	)
	if area.size.x <= 0.0 or area.size.y <= 0.0 or _bounds.size.x <= 0.0 or _bounds.size.y <= 0.0:
		return
	
	var fit: float = minf(area.size.x / _bounds.size.x, area.size.y / _bounds.size.y)
	var offset: Vector2 = area.position + (area.size - _bounds.size * fit) / 2.0
	var dot: Color = Color(color, color.a * MAP_ALPHA)
	for object: GameObject in layer.get_objects():
		var bounds: Rect2 = object.get_global_bounds()
		draw_rect(
				Rect2(
						offset + (bounds.position - _bounds.position) * fit,
						(bounds.size * fit).max(Vector2.ONE * MIN_DOT),
				),
				dot,
		)


func _draw_plane(layer: LevelLayer) -> void:
	var plane: PackedVector2Array = _planes.get(layer)
	var color: Color = _color_of(layer)
	draw_colored_polygon(plane, BACKING)
	if layer == active or layer == _hovered:
		var fill: float = ACTIVE_FILL if layer == active else ACTIVE_FILL * 0.5
		draw_colored_polygon(plane, Color(color, fill))
	
	var outline: PackedVector2Array = plane.duplicate()
	outline.append(plane.get(0))
	draw_polyline(outline, color, 2.0 if layer == active or layer == anchor else 1.0)
	var top_left: Vector2 = plane.get(3)
	var top_right: Vector2 = plane.get(2)
	var width: float = top_right.x - top_left.x - LABEL_PAD.x * 2.0
	var label_box: Rect2 = Rect2(top_left, Vector2(width + LABEL_PAD.x * 2.0, 0.0))
	_draw_labels(layer, top_left.y + LABEL_PAD.y, label_box, color)


func _draw_ghost(layer: LevelLayer) -> void:
	var rect: Rect2 = _rects.get(layer)
	var color: Color = Color(_color_of(layer), GHOST_ALPHA if layer != _hovered else 1.0)
	var corners: PackedVector2Array = [
		rect.position,
		Vector2(rect.end.x, rect.position.y),
		rect.end,
		Vector2(rect.position.x, rect.end.y),
	]
	for i: int in corners.size():
		draw_dashed_line(corners.get(i), corners.get((i + 1) % corners.size()), color, 1.0, DASH)
	
	_draw_labels(layer, rect.end.y - 5.0, rect, color)


func _draw_labels(layer: LevelLayer, baseline: float, rect: Rect2, color: Color) -> void:
	var width: float = rect.size.x - LABEL_PAD.x * 2.0
	var left: float = rect.position.x + LABEL_PAD.x
	var value: String = (
			"%.1f" % layer.get_effective_distance() if layer.is_effective_decoration() else ""
	)
	_text(Vector2(left, baseline), labels.get(layer, ""), color, width)
	if not value.is_empty():
		_text(Vector2(left, baseline), value, color, width, HORIZONTAL_ALIGNMENT_RIGHT)


func _color_of(layer: LevelLayer) -> Color:
	var tag: Color = LDLevelHandler.tag_color(layer.color_tag)
	var color: Color = (
			ACTIVE_COLOR
			if layer == active
			else (tag if tag.a > 0.0 else (MAIN_COLOR if layer == anchor else LINE_COLOR))
	)
	if layer == _hovered and layer != active:
		color = color.lightened(HOVER_LIFT)
	
	if not layer.is_effective_visible():
		color.a *= 0.4
	
	return color


func _ahead_of_active() -> Array[LevelLayer]:
	var at: int = layers.find(active)
	return layers.slice(0, at) if at > 0 else []


func _text(
		at: Vector2,
		text: String,
		color: Color,
		width: float = -1.0,
		alignment: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT,
) -> void:
	draw_string(FONT, at, text.to_upper(), alignment, width, FONT_SIZE, color)


func _gui_input(event: InputEvent) -> void:
	var button: InputEventMouseButton = event as InputEventMouseButton
	if button and button.button_index == MOUSE_BUTTON_LEFT:
		if button.pressed:
			var hit: LevelLayer = _hit(button.position)
			if hit:
				picked.emit(hit)
				_dragging = hit if hit.is_decoration else null
				_drag_from = button.position.y
				_drag_depth = hit.distance
		else:
			_dragging = null
		
		accept_event()
		return
	
	var motion: InputEventMouseMotion = event as InputEventMouseMotion
	if motion == null:
		return
	
	if _dragging:
		var depth: float = snappedf(_drag_depth + (_drag_from - motion.position.y) * DRAG_RATE, 0.1)
		depth_dragged.emit(_dragging, depth)
		accept_event()
		return
	
	var hovered: LevelLayer = _hit(motion.position)
	if hovered != _hovered:
		_hovered = hovered
		mouse_default_cursor_shape = (
				Control.CURSOR_ARROW
				if hovered == null
				else (Control.CURSOR_VSIZE if hovered.is_decoration else Control.CURSOR_POINTING_HAND)
		)
		queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT and _hovered:
		_hovered = null
		queue_redraw()


func _layout() -> void:
	_rects.clear()
	_planes.clear()
	_bounds = Rect2()
	var first: bool = true
	for layer: LevelLayer in layers:
		for object: GameObject in layer.get_objects():
			_bounds = object.get_global_bounds() if first else _bounds.merge(object.get_global_bounds())
			first = false
	
	var tiers: Array[Array] = _tiers()
	var height: float = size.y - EDGE * 2.0 - HINT_SPACE
	var pane: float = clampf(height * PANE_SHARE, MIN_PANE, MAX_PANE)
	var fans: float = 0.0
	for tier: Array in tiers:
		fans += (tier.size() - 1) * FAN
	
	var gaps: int = maxi(tiers.size() - 1, 1)
	var gap: float = clampf((height - pane - fans) / gaps, MIN_TIER_GAP, pane * TIER_STEP)
	var used: float = pane + fans + gap * (tiers.size() - 1)
	var y: float = EDGE + (height + used) / 2.0 - pane
	var span: float = size.x - INSET * 2.0
	for t: int in tiers.size():
		var shrink: float = float(t) / float(gaps) if tiers.size() > 1 else 0.0
		var width: float = span * lerpf(1.0, FAR_WIDTH, shrink)
		var tier: Array = tiers.get(t)
		for i: int in tier.size():
			var layer: LevelLayer = tier.get(i)
			_rects.set(layer, Rect2(INSET + (span - width) / 2.0, y, width, pane))
			if isometric:
				_planes.set(layer, _plane_for(t, i, tiers.size(), span, pane, y))
			
			if i < tier.size() - 1:
				y -= FAN
		
		y -= gap


func _plane_for(
		tier: int,
		fan: int,
		tiers: int,
		span: float,
		pane: float,
		y: float,
) -> PackedVector2Array:
	var width: float = span * ISO_PLANE
	var skew: float = width * ISO_SKEW
	var drift: float = (span - width - skew) / maxf(tiers - 1, 1)
	var left: float = INSET + minf(drift, ISO_DRIFT * 3.0) * tier + fan * ISO_DRIFT * 0.5
	var bottom: float = y + pane
	var top: float = y + pane * 0.35
	return PackedVector2Array([
		Vector2(left, bottom),
		Vector2(left + width, bottom),
		Vector2(left + width + skew, top),
		Vector2(left + skew, top),
	])


func _tiers() -> Array[Array]:
	var tiers: Array[Array] = []
	var depths: Array[float] = []
	var sorted: Array[LevelLayer] = layers.duplicate()
	sorted.sort_custom(
			func(a: LevelLayer, b: LevelLayer) -> bool:
				var gap: float = a.get_effective_distance() - b.get_effective_distance()
				if absf(gap) > TIER_EPSILON:
					return gap < 0.0
				
				return layers.find(a) < layers.find(b)
	)
	for layer: LevelLayer in sorted:
		var depth: float = layer.get_effective_distance()
		if depths.is_empty() or absf(depths.back() - depth) > TIER_EPSILON:
			depths.append(depth)
			tiers.append([])
		
		tiers.back().append(layer)
	
	return tiers


func _hit(point: Vector2) -> LevelLayer:
	if isometric:
		for layer: LevelLayer in layers:
			if Geometry2D.is_point_in_polygon(point, _planes.get(layer, PackedVector2Array())):
				return layer
		
		return null
	
	var ahead: Array[LevelLayer] = _ahead_of_active()
	var order: Array[LevelLayer] = layers.filter(
			func(layer: LevelLayer) -> bool: return not ahead.has(layer)
	)
	order.append_array(ahead)
	for layer: LevelLayer in order:
		var rect: Rect2 = _rects.get(layer, Rect2())
		if rect.has_point(point):
			return layer
	
	return null
