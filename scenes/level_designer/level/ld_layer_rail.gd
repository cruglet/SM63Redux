class_name LDLayerRail
extends LDComponent

const ROW_CLASS: String = "ListRow"
const ADD_CLASS: String = "MiniIcon"
const HOLD_MSEC: int = 450
const CHIP_WIDTH: float = 74.0
const GAP: float = 8.0
const MARGIN: float = 8.0

@export var rail: Control
@export var chips: VBoxContainer
@export var popover: Control
@export var popover_body: Control
@export var panel: LDLayerPanel
@export var add_icon: Texture2D

var _anchor: Control
var _group: ButtonGroup = ButtonGroup.new()


func _input(event: InputEvent) -> void:
	if not popover.visible:
		return
	
	if event.is_action_pressed(&"ui_cancel"):
		close()
		get_viewport().set_input_as_handled()
		return
	
	var press: InputEventMouseButton = event as InputEventMouseButton
	if press == null or not press.pressed:
		return
	
	var inside: bool = (
			popover.get_global_rect().has_point(press.position)
			or rail.get_global_rect().has_point(press.position)
	)
	if not inside and not _is_popup_open():
		close()


func _setup() -> void:
	var level: LDLevelHandler = editor.level_handler
	level.layer_changed.connect(_rebuild.unbind(1))
	level.structure_changed.connect(_rebuild)
	Settings.level_designer.layer_view_changed.connect(_refresh_visibility)
	editor.interface_handler.panel_changed.connect(close.unbind(1))
	popover.visible = false
	_refresh_visibility()


func is_active() -> bool:
	return Settings.level_designer.layer_view.current_value == LDLayerPanel.View.RAIL


func open(anchor: Control) -> void:
	_anchor = anchor
	popover.visible = true
	panel.host_detail(popover_body)
	popover.reset_size()
	_place.call_deferred()


func close() -> void:
	if not popover.visible:
		return
	
	popover.visible = false
	panel.release_detail()


func _refresh_visibility() -> void:
	rail.visible = is_active()
	if not rail.visible:
		close()
	
	_rebuild()


func _rebuild() -> void:
	if not rail.visible:
		return
	
	var level: LDLevelHandler = editor.level_handler
	for child: Node in chips.get_children():
		chips.remove_child(child)
		child.queue_free()
	
	var layers: Array[LevelLayer] = level.active_area.get_layers()
	layers.reverse()
	for layer: LevelLayer in layers:
		chips.add_child(_chip(layer, layer == level.active_layer))
	
	var add: Button = Button.new()
	add.icon = add_icon
	add.expand_icon = true
	add.custom_minimum_size = Vector2(CHIP_WIDTH, 20.0)
	add.focus_mode = Control.FOCUS_NONE
	add.pressed.connect(func() -> void: level.add_layer_in_front(level.active_layer))
	GDSS.add_class(add, ADD_CLASS)
	Tooltip.set_text(add, "New Layer", Tooltip.Placement.LEFT)
	chips.add_child(add)
	if popover.visible:
		_place.call_deferred()


func _chip(layer: LevelLayer, active: bool) -> Button:
	var level: LDLevelHandler = editor.level_handler
	var chip: Button = Button.new()
	chip.text = level.get_layer_label(layer)
	chip.toggle_mode = true
	chip.button_group = _group
	chip.set_pressed_no_signal(active)
	chip.clip_text = true
	chip.custom_minimum_size.x = CHIP_WIDTH
	chip.focus_mode = Control.FOCUS_NONE
	chip.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	chip.modulate.a = 1.0 if layer.is_effective_visible() else 0.45
	GDSS.add_class(chip, ROW_CLASS)
	Tooltip.set_text(chip, "Hold or right-click for layer settings", Tooltip.Placement.LEFT)
	var tag: Color = LDLevelHandler.tag_color(layer.color_tag)
	if tag.a > 0.0:
		var stripe: ColorRect = ColorRect.new()
		stripe.color = tag
		stripe.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stripe.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
		stripe.offset_right = 3.0
		chip.add_child(stripe)
	
	chip.button_down.connect(func() -> void: chip.set_meta(&"down_at", Time.get_ticks_msec()))
	chip.button_up.connect(
			func() -> void:
				var held: int = Time.get_ticks_msec() - int(chip.get_meta(&"down_at", 0))
				level.set_active_layer(layer)
				if held >= HOLD_MSEC:
					open(chip)
	)
	chip.gui_input.connect(
			func(event: InputEvent) -> void:
				var click: InputEventMouseButton = event as InputEventMouseButton
				if click and click.pressed and click.button_index == MOUSE_BUTTON_RIGHT:
					level.set_active_layer(layer)
					open(rail)
	)
	return chip


func _place() -> void:
	if not popover.visible:
		return
	
	var hud: Control = popover.get_parent() as Control
	var to_hud: Transform2D = hud.get_global_transform().affine_inverse()
	var anchor: Rect2 = to_hud * rail.get_global_rect()
	var active: Control = null
	for chip: Node in chips.get_children():
		if chip is Button and (chip as Button).button_pressed:
			active = chip
	
	var row: Rect2 = to_hud * active.get_global_rect() if active else anchor
	popover.reset_size()
	var size: Vector2 = popover.size
	popover.position = Vector2(
			clampf(anchor.position.x - GAP - size.x, MARGIN, hud.size.x - size.x - MARGIN),
			clampf(row.get_center().y - size.y / 2.0, MARGIN, hud.size.y - size.y - MARGIN),
	).round()


func _is_popup_open() -> bool:
	for popup: Node in get_tree().root.find_children("*", "Window", true, false):
		if (popup as Window).visible:
			return true
	
	return false
