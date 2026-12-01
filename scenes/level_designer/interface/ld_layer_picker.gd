class_name LDLayerPicker
extends LDComponent

const ROW_CLASS: String = "ListRow"
const EDGE_CLASS: String = "Mute"
const GAP: float = 6.0
const MARGIN: float = 8.0
const ROW_WIDTH: float = 132.0

@export var panel: Control
@export var rows: VBoxContainer
@export var decoration_icon: Texture2D

var _on_pick: Callable
var _anchor: Control


func _input(event: InputEvent) -> void:
	if not panel.visible:
		return
	
	if event.is_action_pressed(&"ui_cancel"):
		close()
		get_viewport().set_input_as_handled()
		return
	
	var press: bool = (
			(event is InputEventMouseButton and (event as InputEventMouseButton).pressed)
			or (event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed)
	)
	if not press:
		return
	
	var point: Vector2 = (
			(event as InputEventMouseButton).position
			if event is InputEventMouseButton
			else (event as InputEventScreenTouch).position
	)
	var inside: bool = (
			panel.get_global_rect().has_point(point)
			or (_anchor != null and _anchor.get_global_rect().has_point(point))
	)
	if not inside:
		close()


func _setup() -> void:
	panel.visible = false
	editor.level_handler.structure_changed.connect(close)
	editor.level_handler.area_changed.connect(close.unbind(1))


func is_open() -> bool:
	return panel.visible


func open(anchor: Control, on_pick: Callable, can_pick: Callable, current: LevelLayer) -> void:
	if panel.visible and _anchor == anchor:
		close()
		return
	
	_anchor = anchor
	_on_pick = on_pick
	for child: Node in rows.get_children():
		rows.remove_child(child)
		child.queue_free()
	
	var level: LDLevelHandler = editor.level_handler
	var layers: Array[LevelLayer] = level.active_area.get_layers()
	layers.reverse()
	rows.add_child(_edge("Front"))
	for layer: LevelLayer in layers:
		rows.add_child(_row(layer, layer == current, can_pick.call(layer)))
	
	rows.add_child(_edge("Back"))
	panel.visible = true
	panel.reset_size()
	_place.call_deferred()


func close() -> void:
	panel.visible = false
	_anchor = null


func _row(layer: LevelLayer, current: bool, pickable: bool) -> Button:
	var row: Button = Button.new()
	row.text = editor.level_handler.get_layer_label(layer)
	row.toggle_mode = true
	row.set_pressed_no_signal(current)
	row.disabled = not pickable and not current
	row.focus_mode = Control.FOCUS_NONE
	row.alignment = HORIZONTAL_ALIGNMENT_LEFT
	row.clip_text = true
	row.custom_minimum_size.x = ROW_WIDTH
	row.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if layer.is_effective_decoration():
		row.icon = decoration_icon
		row.expand_icon = true
		row.add_theme_constant_override(&"icon_max_width", 12)
	
	GDSS.add_class(row, ROW_CLASS)
	row.pressed.connect(_pick.bind(layer, pickable))
	return row


func _edge(text: String) -> Label:
	var label: Label = Label.new()
	label.text = text.to_upper()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.modulate.a = 0.55
	GDSS.add_class(label, EDGE_CLASS)
	return label


func _pick(layer: LevelLayer, pickable: bool) -> void:
	var on_pick: Callable = _on_pick
	close()
	if pickable:
		on_pick.call(layer)


func _place() -> void:
	if not panel.visible or _anchor == null:
		return
	
	var hud: Control = panel.get_parent() as Control
	var to_hud: Transform2D = hud.get_global_transform().affine_inverse()
	var anchor: Rect2 = to_hud * _anchor.get_global_rect()
	var size: Vector2 = panel.size
	var below: float = anchor.end.y + GAP
	var y: float = below if below + size.y <= hud.size.y - MARGIN else anchor.position.y - GAP - size.y
	panel.position = Vector2(
			clampf(anchor.get_center().x - size.x / 2.0, MARGIN, hud.size.x - size.x - MARGIN),
			clampf(y, MARGIN, hud.size.y - size.y - MARGIN),
	).round()
