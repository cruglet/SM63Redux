class_name LDLayerCarousel
extends Control

signal picked(index: int)

const CARD_HEIGHT: float = 46.0
const SPACING: float = 38.0
const SIDE_INSET: float = 6.0
const SHRINK: float = 0.1
const FADE: float = 0.3
const MAX_FALLOFF: float = 2.5
const SETTLE_SPEED: float = 12.0
const CLICK_SLOP: float = 4.0

var _cards: Array[Control] = []
var _offset: float = 0.0
var _target: float = 0.0
var _dragging: bool = false
var _drag_from: float = 0.0
var _drag_offset: float = 0.0
var _drag_moved: float = 0.0


func _init() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP


func _process(delta: float) -> void:
	if _dragging or is_equal_approx(_offset, _target):
		return
	
	var weight: float = 1.0 if not Settings.ui.animations.current_value else delta * SETTLE_SPEED
	_offset = lerpf(_offset, _target, minf(weight, 1.0))
	if absf(_offset - _target) < 0.002:
		_offset = _target
	
	_layout()


func set_cards(cards: Array[Control], active: int) -> void:
	for card: Control in _cards:
		if is_instance_valid(card) and card.get_parent() == self:
			remove_child(card)
			card.queue_free()
	
	_cards = cards
	for card: Control in cards:
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(card)
	
	_target = float(active)
	_offset = clampf(_offset, 0.0, maxf(cards.size() - 1.0, 0.0))
	_layout()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_layout()


func _gui_input(event: InputEvent) -> void:
	var button: InputEventMouseButton = event as InputEventMouseButton
	var wheel: bool = (
			button != null
			and button.pressed
			and button.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]
	)
	if wheel:
		var step: int = -1 if button.button_index == MOUSE_BUTTON_WHEEL_UP else 1
		_pick(clampi(roundi(_target) + step, 0, _cards.size() - 1))
		accept_event()
		return
	
	if button and button.button_index == MOUSE_BUTTON_LEFT:
		if button.pressed:
			_dragging = true
			_drag_from = button.position.y
			_drag_offset = _offset
			_drag_moved = 0.0
		elif _dragging:
			_dragging = false
			if _drag_moved < CLICK_SLOP:
				var hit: int = _hit(button.position)
				_pick(hit if hit >= 0 else roundi(_target))
			else:
				_pick(clampi(roundi(_offset), 0, _cards.size() - 1))
		accept_event()
		return
	
	var motion: InputEventMouseMotion = event as InputEventMouseMotion
	if motion and _dragging:
		_drag_moved = maxf(_drag_moved, absf(motion.position.y - _drag_from))
		_offset = clampf(
				_drag_offset - (motion.position.y - _drag_from) / SPACING,
				-0.4,
				_cards.size() - 0.6,
		)
		_layout()
		accept_event()


func _pick(index: int) -> void:
	if index < 0 or index >= _cards.size():
		return
	
	_target = float(index)
	picked.emit(index)


func _layout() -> void:
	var center: float = size.y / 2.0
	var width: float = size.x - SIDE_INSET * 2.0
	for i: int in _cards.size():
		var card: Control = _cards.get(i)
		var distance: float = float(i) - _offset
		var falloff: float = minf(absf(distance), MAX_FALLOFF)
		var card_scale: float = 1.0 - falloff * SHRINK
		card.size = Vector2(width, CARD_HEIGHT)
		card.pivot_offset = card.size / 2.0
		card.scale = Vector2.ONE * card_scale
		card.position = Vector2(SIDE_INSET, center + distance * SPACING - CARD_HEIGHT / 2.0)
		card.modulate.a = clampf(1.0 - falloff * FADE, 0.0, 1.0)
		card.z_index = 30 - roundi(falloff * 10.0)
		card.visible = falloff < MAX_FALLOFF


func _hit(point: Vector2) -> int:
	var best: int = -1
	var best_distance: float = INF
	for i: int in _cards.size():
		var card: Control = _cards.get(i)
		if not card.visible or not card.get_rect().has_point(point):
			continue
		
		var distance: float = absf(float(i) - _offset)
		if distance < best_distance:
			best_distance = distance
			best = i
	
	return best
