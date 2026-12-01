class_name LDWindow
extends Panel

signal closed

enum Presentation { MODAL, SHEET }

const ANIM_DURATION: float = 0.18
const START_RATIO: float = 0.7
const START_ROTATION: float = -0.06
const SWITCH_DURATION: float = 0.16
const SHEET_DURATION: float = 0.22
const SHEET_SLIDE: float = 28.0

@export var fade: Control
@export var frame: PanelContainer
@export var content: Container
@export var scroll: ScrollContainer
@export var title_plate: Control
@export var title_margin: MarginContainer
@export var title_space: int = 18
@export var title_label: Label
@export var close_button: BaseButton
@export var backdrop: BlurRect
@export var backdrop_tint: Color = Color(0.0, 0.0, 0.0, 0.4)
@export var screen_margin: float = 16.0
@export var side_area: Control
@export var bottom_area: Control

var _view_scale: Vector2 = Vector2.ONE
var _fit: float = 1.0
var _backdrop_weight: float = 0.0
var _dim: float = 1.0
var _open: bool = false
var _presentation: Presentation = Presentation.MODAL
var ui_scale: float = 1.0
var _tween: Tween


func _enter_tree() -> void:
	get_viewport().size_changed.connect(_on_viewport_resized)
	if is_node_ready():
		_on_viewport_resized()


func _ready() -> void:
	visible = false
	close_button.pressed.connect(close)
	backdrop.gui_input.connect(_on_backdrop_input)
	set_process(false)


func _process(_delta: float) -> void:
	_set_backdrop(_backdrop_weight * _dim)
	if is_sheet() and (_tween == null or not _tween.is_running()):
		frame.position = _sheet_position()


func _exit_tree() -> void:
	get_viewport().size_changed.disconnect(_on_viewport_resized)


func is_open() -> bool:
	return _open


func set_title(title: String) -> void:
	title_label.text = title
	title_plate.visible = not title.is_empty()
	title_margin.add_theme_constant_override(
			&"margin_top",
			title_space if title_plate.visible else 0,
	)


func show_view(
		view: Control,
		title: String,
		view_scale: Vector2,
		dim: bool = true,
		presentation: Presentation = Presentation.MODAL,
) -> void:
	var dim_weight: float = 1.0 if dim and presentation == Presentation.MODAL else 0.0
	if _open and presentation == _presentation:
		create_tween().tween_property(
				self,
				^"_dim",
				dim_weight,
				(SWITCH_DURATION if Settings.ui.animations.current_value else 0.0),
		)
		_switch(view, title, view_scale)
		return
	
	if not _open:
		SFX.play(SFX.LD_OPEN)
	
	_presentation = presentation
	backdrop.mouse_filter = (
			Control.MOUSE_FILTER_STOP
			if presentation == Presentation.MODAL
			else Control.MOUSE_FILTER_IGNORE
	)
	_dim = dim_weight
	_open = true
	_apply(view, title, view_scale)
	visible = true
	set_process(true)
	if presentation == Presentation.SHEET:
		frame.scale = Vector2.ONE * ui_scale
		frame.rotation = 0.0
		frame.position = _sheet_position() + _sheet_slide()
		fade.modulate = Color.TRANSPARENT
		_animate_sheet(_sheet_position(), Color.WHITE)
		return
	
	frame.scale = _target_scale() * START_RATIO
	frame.rotation = START_ROTATION
	fade.modulate = Color.TRANSPARENT
	_animate(_target_scale(), 0.0, Color.WHITE, 1.0)


func close() -> void:
	if not _open:
		return
	
	_open = false
	SFX.play(SFX.LD_CLOSE)
	if _presentation == Presentation.SHEET:
		_animate_sheet(
				_sheet_position() + _sheet_slide(),
				Color.TRANSPARENT,
		).finished.connect(_on_closed)
		return
	
	_animate(
			_target_scale() * START_RATIO,
			-START_ROTATION,
			Color.TRANSPARENT,
			0.0,
	).finished.connect(_on_closed)


func is_sheet() -> bool:
	return _open and _presentation == Presentation.SHEET


func is_bottom_sheet() -> bool:
	var screen: Vector2 = get_viewport_rect().size
	return screen.y > screen.x


func get_sheet_rect() -> Rect2:
	return (bottom_area if is_bottom_sheet() else side_area).get_global_rect()


func get_sheet_content_size() -> Vector2:
	var chrome: Vector2 = frame.get_theme_stylebox(&"panel").get_minimum_size()
	return get_sheet_rect().size / ui_scale - chrome - Vector2(0.0, title_space)


func fit() -> void:
	if _presentation == Presentation.SHEET:
		var rect: Rect2 = get_sheet_rect()
		_fit = 1.0
		scroll.custom_minimum_size = Vector2(0.0, get_sheet_content_size().y)
		frame.pivot_offset = Vector2.ZERO
		frame.scale = Vector2.ONE * ui_scale
		frame.size = rect.size / ui_scale
		if _tween == null or not _tween.is_running():
			frame.position = _sheet_position()
		return
	
	scroll.custom_minimum_size.y = content.get_combined_minimum_size().y
	frame.reset_size()
	var screen: Vector2 = get_viewport_rect().size
	var available: Vector2 = screen - Vector2.ONE * screen_margin * 2.0
	_fit = minf(ui_scale, minf(available.x / frame.size.x, available.y / frame.size.y))
	frame.pivot_offset = frame.size / 2.0
	frame.position = ((screen - frame.size) / 2.0).round()
	if _tween == null or not _tween.is_running():
		frame.scale = _target_scale()


func _apply(view: Control, title: String, view_scale: Vector2) -> void:
	if view.get_parent() != content:
		view.reparent(content, false)
		_release_scrollbars(view)
	
	_release_scrollbars(scroll)
	
	for child: Node in content.get_children():
		(child as Control).visible = child == view
	
	set_title(title)
	_view_scale = view_scale
	fit()
	fit.call_deferred()


func _switch(view: Control, title: String, view_scale: Vector2) -> void:
	if view.get_parent() == content and view.visible:
		return
	
	if not Settings.ui.animations.current_value:
		_apply(view, title, view_scale)
		return
	
	if _tween and _tween.is_valid():
		_tween.kill()
	
	_tween = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	_tween.tween_property(fade, ^"modulate", Color.TRANSPARENT, SWITCH_DURATION / 2.0)
	_tween.tween_callback(_apply.bind(view, title, view_scale))
	_tween.tween_property(fade, ^"modulate", Color.WHITE, SWITCH_DURATION / 2.0)


func _animate(
		target_scale: Vector2,
		target_rotation: float,
		target_modulate: Color,
		backdrop_weight: float,
) -> Tween:
	if _tween and _tween.is_valid():
		_tween.kill()
	
	var duration: float = ANIM_DURATION if Settings.ui.animations.current_value else 0.0
	_tween = create_tween().set_parallel().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	_tween.tween_property(frame, ^"scale", target_scale, duration)
	_tween.tween_property(frame, ^"rotation", target_rotation, duration)
	_tween.tween_property(fade, ^"modulate", target_modulate, duration).set_trans(Tween.TRANS_CUBIC)
	_tween.tween_property(
			self,
			^"_backdrop_weight",
			backdrop_weight,
			duration * 1.5,
	).set_trans(Tween.TRANS_CUBIC)
	return _tween


func _animate_sheet(target_position: Vector2, target_modulate: Color) -> Tween:
	if _tween and _tween.is_valid():
		_tween.kill()
	
	var duration: float = SHEET_DURATION if Settings.ui.animations.current_value else 0.0
	_tween = create_tween().set_parallel().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	_tween.tween_property(frame, ^"position", target_position, duration)
	_tween.tween_property(fade, ^"modulate", target_modulate, duration)
	_tween.tween_property(self, ^"_backdrop_weight", 0.0, duration)
	return _tween


func _sheet_position() -> Vector2:
	var rect: Rect2 = get_sheet_rect()
	return Vector2(rect.end.x - frame.size.x * ui_scale, rect.position.y)


func _sheet_slide() -> Vector2:
	return Vector2(0.0, SHEET_SLIDE) if is_bottom_sheet() else Vector2(SHEET_SLIDE, 0.0)


func _set_backdrop(weight: float) -> void:
	backdrop.blur_strength = 5.0 * Settings.ui.blur_strength.current_value / 100.0 * weight
	backdrop.tint = Color(backdrop_tint, backdrop_tint.a * weight)


func _release_scrollbars(view: Control) -> void:
	for scroll: Node in view.find_children("*", "ScrollContainer", true, false):
		GDSS.disable_gdss((scroll as ScrollContainer).get_v_scroll_bar())
		GDSS.disable_gdss((scroll as ScrollContainer).get_h_scroll_bar())


func _target_scale() -> Vector2:
	return _view_scale * _fit


func _on_viewport_resized() -> void:
	if _open:
		fit.call_deferred()


func _on_closed() -> void:
	visible = false
	set_process(false)
	closed.emit()


func _on_backdrop_input(event: InputEvent) -> void:
	var button: InputEventMouseButton = event as InputEventMouseButton
	if button and button.pressed:
		close()
