class_name LDLayerPanel
extends LDPanel

enum View { INLINE, STRIP, DEPTH, CARDS, CAROUSEL, TABLE, RULER, ISO, RAIL }

const ROW_CLASS: String = "ListRow"
const MUTE_CLASS: String = "Mute"
const BUTTON_CLASS: String = "Flat"
const INDENT: int = 14
const DROP_EDGE: float = 0.3
const MARKER_COLOR: Color = Color("#6496ed")
const SOLO_COLOR: Color = Color("#3da4ff")
const DISABLED_ROW_ALPHA: float = 0.45
const DIMMED_ICON_ALPHA: float = 0.35
const ICON_SIZE: float = 12.0
const ICON_SLOT: float = 16.0
const COUNT_WIDTH: float = 22.0
const SOLO_HOLD_MSEC: int = 450
const LIST_CHROME: float = 140.0
const FIELD_LABEL_OVERRIDE: String = "font_size: 16"
const NOTE_WIDTH: float = 160.0
const CARD_CLASS: String = "Expand"
const CARD_ACTIVE_CLASS: String = "CardSelected"
const VIEW_NAMES: PackedStringArray = [
	"Inline",
	"Strip",
	"Depth",
	"Cards",
	"Carousel",
	"Table",
	"Ruler",
	"Isometric",
	"Rail",
]
const TABLE_HEADERS: PackedStringArray = [
	"",
	"Layer",
	"Decoration",
	"Distance",
	"Modulate",
	"Tag",
	"Enabled",
]
const SPLIT_VIEWS: Array[View] = [
	View.STRIP,
	View.CARDS,
	View.CAROUSEL,
	View.TABLE,
	View.RULER,
	View.RAIL,
]
const SIDE_VIEWS: Array[View] = [View.DEPTH, View.ISO]
const GRID_VIEWS: Array[View] = [View.STRIP, View.CARDS, View.CAROUSEL, View.RULER, View.RAIL]
const TOGGLE_VIEWS: Array[View] = [View.DEPTH, View.ISO, View.RULER]
const CARD_COLUMNS: int = 4
const CARD_WIDTH: float = 80.0
const MINIMAP_SIZE: Vector2 = Vector2(66, 28)
const DEPTH_SIZE: Vector2 = Vector2(200, 250)
const SPLIT_LIST_SHARE: float = 0.45
const STRIPE_WIDTH: float = 3.0
const CAROUSEL_HEIGHT: float = 150.0
const WIDE_MINIMAP_SIZE: Vector2 = Vector2(72, 30)
const DEPTH_INFO: Dictionary = {
	"type": TYPE_FLOAT,
	"hint": PROPERTY_HINT_RANGE,
	"hint_string": "-0.8,9.0,0.1",
	"format": "%.1f",
}

@export var row_container: VBoxContainer
@export var count_label: Label
@export var add_button: BaseButton
@export var group_button: BaseButton
@export var move_up_button: BaseButton
@export var move_down_button: BaseButton
@export var remove_button: BaseButton
@export var detail_container: VBoxContainer
@export var lock_icon: Texture2D
@export var unlock_icon: Texture2D
@export var decoration_icon: Texture2D
@export var folder_icon: Texture2D
@export var folder_open_icon: Texture2D
@export var visible_icon: Texture2D
@export var hidden_icon: Texture2D
@export var view_icon: Texture2D
@export var select_icon: Texture2D
@export var duplicate_icon: Texture2D
@export var merge_icon: Texture2D

var _rows: Array[Button] = []
var _row_group: ButtonGroup = ButtonGroup.new()
var _bindings: Array[PropertyBinding] = []
var _widgets: Dictionary[StringName, PropertyWidget] = {}
var _group_bindings: Array[PropertyBinding] = []
var _group_widgets: Dictionary[StringName, PropertyWidget] = {}
var _selected_group: StringName = &""
var _marker: ColorRect
var _open_groups: Array[StringName] = []
var _revealed: Array = []
var _anchor_note: Label
var _leave_group_button: Button
var _ungroup_button: Button
var _detail_slot: MarginContainer
var _detail_home: Control
var _list_column: Control
var _view_button: Button
var _field_grid: GridContainer
var _fields: Array[Control] = []
var _actions: HBoxContainer
var _merge_button: Button
var _visible_button: Button
var _lock_button: Button
var _layer_actions: HBoxContainer
var _forward_button: Button
var _backward_button: Button
var _new_group_button: Button
var _delete_button: Button
var _depth: LDLayerDepth
var _carousel: LDLayerCarousel
var _carousel_layers: Array[LevelLayer] = []
var _ruler: LDLayerRuler
var _hosted: bool = false


func _process(_delta: float) -> void:
	if _marker.visible and not view.get_viewport().gui_is_dragging():
		_marker.visible = false


func _setup() -> void:
	super()
	var level: LDLevelHandler = editor.level_handler
	level.layer_changed.connect(_on_layer_changed.unbind(1))
	level.structure_changed.connect(_refresh)
	editor.object_handler.objects_changed.connect(_refresh)
	add_button.pressed.connect(func() -> void: level.add_layer_in_front(level.active_layer))
	group_button.pressed.connect(_on_group_pressed)
	move_up_button.pressed.connect(func() -> void: level.move_layer(level.active_layer, 1))
	move_down_button.pressed.connect(func() -> void: level.move_layer(level.active_layer, -1))
	remove_button.pressed.connect(_on_remove)
	Tooltip.set_text(add_button, "New Layer")
	Tooltip.set_text(group_button, "New Group from Layer")
	Tooltip.set_text(move_up_button, "Move Forward")
	Tooltip.set_text(move_down_button, "Move Backward")
	Tooltip.set_text(remove_button, "Delete Layer")
	_detail_slot = MarginContainer.new()
	_detail_slot.add_theme_constant_override(&"margin_right", 2)
	_detail_slot.add_theme_constant_override(&"margin_bottom", 4)
	_detail_home = detail_container.get_parent().get_parent() as Control
	detail_container.get_parent().reparent(_detail_slot, false)
	_detail_home.add_child(_detail_slot)
	_list_column = stacked_list.get_parent().get_parent() as Control
	_field_grid = GridContainer.new()
	_field_grid.columns = 2
	_field_grid.add_theme_constant_override(&"h_separation", 14)
	_field_grid.add_theme_constant_override(&"v_separation", 4)
	detail_container.add_child(_field_grid)
	_view_button = Button.new()
	_view_button.icon = view_icon
	_view_button.expand_icon = true
	_view_button.focus_mode = Control.FOCUS_NONE
	_view_button.custom_minimum_size = Vector2(22, 22)
	_view_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_view_button.pressed.connect(_cycle_view)
	GDSS.add_class(_view_button, "MiniIcon")
	remove_button.get_parent().add_child(_view_button)
	remove_button.get_parent().move_child(_view_button, remove_button.get_index())
	_depth = LDLayerDepth.new()
	_depth.custom_minimum_size = DEPTH_SIZE
	_depth.picked.connect(_select_layer)
	_depth.depth_dragged.connect(
			func(layer: LevelLayer, distance: float) -> void:
				level.set_layer_property(layer, &"distance", distance)
	)
	_detail_home.add_child(_depth)
	_depth.visible = false
	_carousel = LDLayerCarousel.new()
	_carousel.custom_minimum_size = Vector2(0, CAROUSEL_HEIGHT)
	_carousel.picked.connect(
			func(index: int) -> void: _select_layer(_carousel_layers.get(index))
	)
	_detail_home.add_child(_carousel)
	_carousel.visible = false
	_ruler = LDLayerRuler.new()
	_ruler.picked.connect(_select_layer)
	_ruler.depth_dragged.connect(
			func(layer: LevelLayer, distance: float) -> void:
				level.set_layer_property(layer, &"distance", distance)
	)
	_detail_home.add_child(_ruler)
	_ruler.visible = false
	_marker = ColorRect.new()
	_marker.top_level = true
	_marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marker.visible = false
	view.add_child(_marker)


func _on_open() -> void:
	release_detail()
	_refresh()


func host_detail(container: Control) -> void:
	_hosted = true
	_detail_slot.add_theme_constant_override(&"margin_left", 0)
	_detail_slot.reparent(container, false)
	_refresh()


func release_detail() -> void:
	_hosted = false
	if _detail_slot.get_parent() != _detail_home:
		_detail_slot.reparent(_detail_home, false)


func _on_layer_changed() -> void:
	_selected_group = &""
	_refresh()


func _reveal(layer: LevelLayer) -> void:
	var revealed: Array = [layer, layer.group]
	if revealed == _revealed:
		return
	
	_revealed = revealed
	if not layer.group.is_empty() and not _open_groups.has(layer.group):
		_open_groups.append(layer.group)


func _refresh() -> void:
	var level: LDLevelHandler = editor.level_handler
	if level.active_layer == null or not (is_open() or _hosted):
		return
	
	if not _selected_group.is_empty() and level.get_layer_group(_selected_group).is_empty():
		_selected_group = &""
	
	if is_open():
		_reveal(level.active_layer)
		_rebuild_rows()
	
	if _widgets.is_empty():
		_build_fields()
	
	var layers: Array[LevelLayer] = level.active_area.get_layers()
	var layer: LevelLayer = level.active_layer
	var anchored: bool = layer == level.get_anchor_layer()
	var grouped: bool = not _selected_group.is_empty()
	var group_anchored: bool = grouped and level.group_contains_anchor(_selected_group)
	var group_decoration: bool = grouped and level.get_layer_group(_selected_group).get(
			"is_decoration",
			false,
	)
	count_label.text = (
			"Showing only %s" % level.get_layer_label(level.solo_layer)
			if level.solo_layer
			else ""
	)
	count_label.visible = level.solo_layer != null
	LD.set_disabled(group_button, grouped or not layer.group.is_empty())
	LD.set_disabled(move_up_button, grouped or layer == layers.back())
	LD.set_disabled(move_down_button, grouped or layer == layers.front())
	LD.set_disabled(remove_button, grouped or anchored or layers.size() <= 1)
	for widget: PropertyWidget in _widgets.values():
		widget.visible = not grouped
	for widget: PropertyWidget in _group_widgets.values():
		widget.visible = grouped
	
	_widgets.get(&"layer_name").call(&"set_placeholder", level.get_layer_label(layer, false))
	_widgets.get(&"layer_name").set_editable(not anchored)
	_widgets.get(&"is_decoration").set_editable(not anchored)
	_widgets.get(&"enabled").set_editable(not anchored)
	_widgets.get(&"distance").visible = not grouped and layer.is_decoration
	_widgets.get(&"silhouette").visible = not grouped and layer.is_effective_decoration()
	_group_widgets.get(&"is_decoration").set_editable(not group_anchored)
	_group_widgets.get(&"enabled").set_editable(not group_anchored)
	_group_widgets.get(&"distance").visible = group_decoration
	_anchor_note.visible = not grouped and anchored
	_leave_group_button.visible = not grouped and not layer.group.is_empty()
	_ungroup_button.visible = grouped
	_actions.visible = not grouped
	LD.set_disabled(_merge_button, not level.can_merge_down(layer))
	_layer_actions.visible = _hosted and not grouped
	LD.set_disabled(_forward_button, layer == layers.back())
	LD.set_disabled(_backward_button, layer == layers.front())
	LD.set_disabled(_new_group_button, not layer.group.is_empty())
	LD.set_disabled(_delete_button, anchored or layers.size() <= 1)
	_visible_button.visible = _hosted or _view() in TOGGLE_VIEWS
	_lock_button.visible = _hosted or _view() in TOGGLE_VIEWS
	_visible_button.text = "Hide" if layer.editor_visible else "Show"
	_visible_button.icon = hidden_icon if layer.editor_visible else visible_icon
	_lock_button.text = "Unlock" if layer.locked else "Lock"
	_lock_button.icon = unlock_icon if layer.locked else lock_icon
	Tooltip.set_text(_view_button, "View: %s (click to switch)" % VIEW_NAMES.get(_view()))
	for binding: PropertyBinding in _bindings + _group_bindings:
		binding.refresh()
	
	if _view() == View.TABLE and not grouped and not _hosted:
		for field: Control in _fields:
			field.visible = field == _widgets.get(&"layer_name")
	
	_arrange_fields(not _hosted and _view() in GRID_VIEWS)
	if is_open():
		_fit_list.call_deferred()


func _fit_list() -> void:
	var interface: LDInterfaceHandler = editor.interface_handler
	var limit: float = view.get_viewport_rect().size.y / interface.get_ui_scale() - LIST_CHROME
	if _view() == View.STRIP or _view() == View.CARDS:
		limit *= SPLIT_LIST_SHARE
	elif _view() == View.CAROUSEL:
		limit = CAROUSEL_HEIGHT
	elif _view() in SIDE_VIEWS:
		_depth.custom_minimum_size.y = limit
	
	stacked_list.custom_minimum_size.y = minf(row_container.get_combined_minimum_size().y, limit)
	refit()


func _view() -> View:
	return Settings.level_designer.layer_view.current_value as View


func _cycle_view() -> void:
	var setting: SettingsTypeList = Settings.level_designer.layer_view
	setting.current_value = (setting.current_value + 1) % VIEW_NAMES.size()
	Settings.level_designer.layer_view_changed.emit()
	_refresh()


func _arrange_fields(grid: bool) -> void:
	var target: Container = _field_grid if grid else detail_container
	for i: int in _fields.size():
		var field: Control = _fields.get(i)
		if field.get_parent() != target:
			field.reparent(target, false)
		target.move_child(field, i if grid else i + 1)


func _place_split_detail() -> void:
	match _view():
		View.STRIP, View.CARDS, View.CAROUSEL, View.TABLE, View.RULER, View.RAIL:
			_detail_slot.add_theme_constant_override(&"margin_left", 0)
			_detail_slot.reparent(_list_column, false)
			_list_column.move_child(_detail_slot, stacked_list.get_parent().get_index() + 1)
		View.DEPTH, View.ISO:
			_detail_slot.add_theme_constant_override(&"margin_left", 0)
			_detail_slot.reparent(_detail_home, false)
	
	_detail_home.visible = _view() in SIDE_VIEWS


func _rebuild_rows() -> void:
	var level: LDLevelHandler = editor.level_handler
	for row: Button in _rows:
		row.button_group = null
	
	_rows.clear()
	if _detail_slot.get_parent() != _detail_home:
		_detail_slot.reparent(_detail_home, false)
	
	if _depth.get_parent() == row_container:
		_depth.reparent(_detail_home, false)
		_depth.visible = false
	
	if _carousel.get_parent() == row_container:
		_carousel.reparent(_detail_home, false)
		_carousel.visible = false
	
	if _ruler.get_parent() == row_container:
		_ruler.reparent(_detail_home, false)
		_ruler.visible = false
	
	for child: Node in row_container.get_children():
		row_container.remove_child(child)
		child.queue_free()
	
	var layers: Array[LevelLayer] = level.active_area.get_layers()
	layers.reverse()
	match _view():
		View.DEPTH, View.ISO:
			_depth.isometric = _view() == View.ISO
			_show_depth(layers)
			_place_split_detail()
			return
		View.RULER:
			_show_ruler(layers)
			_place_split_detail()
			return
		View.TABLE:
			_build_table(layers)
			_place_split_detail()
			return
		View.CARDS:
			_build_cards(layers)
			_place_split_detail()
			return
		View.CAROUSEL:
			_show_carousel(layers)
			_place_split_detail()
			return
	
	_detail_home.visible = false
	row_container.add_child(_edge("Front"))
	var listed: Array[StringName] = []
	for layer: LevelLayer in layers:
		var group: Dictionary = level.get_layer_group(layer.group)
		if group.is_empty():
			_add_layer_row(layer, 0)
			continue
		
		if listed.has(layer.group):
			continue
		
		listed.append(layer.group)
		_add_group_row(layer.group, group)
		if not _open_groups.has(layer.group):
			continue
		
		for member: LevelLayer in layers:
			if member.group == layer.group:
				_add_layer_row(member, 1)
	
	row_container.add_child(_edge("Back"))
	if _view() in SPLIT_VIEWS:
		_place_split_detail()


func _show_depth(layers: Array[LevelLayer]) -> void:
	var level: LDLevelHandler = editor.level_handler
	var names: Dictionary[LevelLayer, String] = {}
	for layer: LevelLayer in layers:
		names.set(layer, level.get_layer_label(layer))
	
	_depth.active = level.active_layer
	_depth.anchor = level.get_anchor_layer()
	_depth.reparent(row_container, false)
	_depth.visible = true
	_depth.show_layers(layers, names)


func _show_ruler(layers: Array[LevelLayer]) -> void:
	var level: LDLevelHandler = editor.level_handler
	var names: Dictionary[LevelLayer, String] = {}
	for layer: LevelLayer in layers:
		names.set(layer, level.get_layer_label(layer))
	
	_ruler.active = level.active_layer
	_ruler.anchor = level.get_anchor_layer()
	_ruler.reparent(row_container, false)
	_ruler.visible = true
	_ruler.show_layers(layers, names)


func _build_table(layers: Array[LevelLayer]) -> void:
	var grid: GridContainer = GridContainer.new()
	grid.columns = TABLE_HEADERS.size()
	grid.add_theme_constant_override(&"h_separation", 8)
	grid.add_theme_constant_override(&"v_separation", 3)
	row_container.add_child(grid)
	for header: String in TABLE_HEADERS:
		var label: Label = _edge(header)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		grid.add_child(label)
	
	for layer: LevelLayer in layers:
		_table_row(grid, layer)


func _table_row(grid: GridContainer, layer: LevelLayer) -> void:
	var level: LDLevelHandler = editor.level_handler
	var anchored: bool = layer == level.get_anchor_layer()
	var icons: HBoxContainer = HBoxContainer.new()
	icons.add_theme_constant_override(&"separation", 2)
	_tag_stripe(icons, layer.color_tag)
	icons.add_child(_icon_slot(_eye(
			layer.editor_visible,
			func() -> void: level.set_layer_property(
					layer,
					&"editor_visible",
					not layer.editor_visible,
			),
			level.toggle_solo.bind(layer),
	)))
	icons.add_child(_icon_slot(_lock(layer)))
	grid.add_child(icons)
	var name_cell: HBoxContainer = HBoxContainer.new()
	name_cell.custom_minimum_size.x = 84.0
	grid.add_child(name_cell)
	var row: Button = _add_row(
			name_cell,
			level.get_layer_label(layer),
			_selected_group.is_empty() and layer == level.active_layer,
	)
	row.pressed.connect(_select_layer.bind(layer))
	_forward_drag(row, layer, &"")
	grid.add_child(_inline(
			func() -> Variant: return layer.is_decoration,
			func(value: Variant) -> void: level.set_layer_property(layer, &"is_decoration", value),
			{ "type": TYPE_BOOL },
			not anchored,
	))
	if layer.is_decoration:
		var depth_info: Dictionary = DEPTH_INFO.duplicate()
		depth_info.set("update_on_release", true)
		var depth: PropertyWidget = _inline(
				func() -> Variant: return layer.distance,
				func(value: Variant) -> void: level.set_layer_property(layer, &"distance", value),
				depth_info,
				true,
		)
		depth.custom_minimum_size.x = 120.0
		grid.add_child(depth)
	else:
		grid.add_child(_edge("-"))
	
	grid.add_child(_inline(
			func() -> Variant: return layer.modulation,
			func(value: Variant) -> void: level.set_layer_property(layer, &"modulation", value),
			{ "type": TYPE_COLOR },
			true,
	))
	var swatches: PackedStringArray = []
	for color: Color in LDLevelHandler.TAG_COLORS:
		swatches.append("#" + color.to_html())
	
	grid.add_child(_inline(
			func() -> Variant: return layer.color_tag,
			func(value: Variant) -> void: level.set_layer_property(layer, &"color_tag", value),
			{ "type": TYPE_INT, "widget": &"swatches", "hint_string": ",".join(swatches) },
			true,
	))
	grid.add_child(_inline(
			func() -> Variant: return layer.enabled,
			func(value: Variant) -> void: level.set_layer_property(layer, &"enabled", value),
			{ "type": TYPE_BOOL },
			not anchored,
	))


func _inline(
		getter: Callable,
		setter: Callable,
		info: Dictionary,
		editable: bool,
) -> PropertyWidget:
	var widget: PropertyWidget = PropertyWidget.create(PropertyBinding.new(getter, setter, "", info))
	var label: Label = widget.get(&"label") as Label
	if label:
		label.visible = false
	
	for child: Node in widget.get_children():
		if child.get_class() == "Control":
			(child as Control).visible = false
	
	widget.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	widget.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	widget.set_editable(editable)
	return widget


func _area_bounds(layers: Array[LevelLayer]) -> Rect2:
	var bounds: Rect2 = Rect2()
	var first: bool = true
	for layer: LevelLayer in layers:
		for object: GameObject in layer.get_objects():
			bounds = object.get_global_bounds() if first else bounds.merge(object.get_global_bounds())
			first = false
	
	return bounds


func _show_carousel(layers: Array[LevelLayer]) -> void:
	var level: LDLevelHandler = editor.level_handler
	var bounds: Rect2 = _area_bounds(layers)
	var cards: Array[Control] = []
	for layer: LevelLayer in layers:
		cards.append(_wide_card(layer, bounds))
	
	_carousel_layers = layers
	_carousel.reparent(row_container, false)
	_carousel.visible = true
	_carousel.set_cards(cards, layers.find(level.active_layer))


func _wide_card(layer: LevelLayer, bounds: Rect2) -> Control:
	var level: LDLevelHandler = editor.level_handler
	var card: PanelContainer = PanelContainer.new()
	GDSS.add_class(card, CARD_ACTIVE_CLASS if layer == level.active_layer else CARD_CLASS)
	var line: HBoxContainer = HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_constant_override(&"separation", 8)
	card.add_child(line)
	var stripe: ColorRect = ColorRect.new()
	stripe.custom_minimum_size.x = STRIPE_WIDTH
	stripe.color = LDLevelHandler.tag_color(layer.color_tag)
	stripe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(stripe)
	var minimap: LDLayerMinimap = LDLayerMinimap.new()
	minimap.custom_minimum_size = WIDE_MINIMAP_SIZE
	minimap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	minimap.layer = layer
	minimap.bounds = bounds
	line.add_child(minimap)
	var text: VBoxContainer = VBoxContainer.new()
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	text.add_theme_constant_override(&"separation", 0)
	line.add_child(text)
	var name_label: Label = Label.new()
	name_label.text = level.get_layer_label(layer)
	name_label.clip_text = true
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	GDSS.set_override_text(name_label, FIELD_LABEL_OVERRIDE)
	text.add_child(name_label)
	var detail: Label = Label.new()
	var group: Dictionary = level.get_layer_group(layer.group)
	detail.text = "%s%s" % [
		"Decoration %.1f" % layer.get_effective_distance()
		if layer.is_effective_decoration()
		else ("Mario's layer" if layer == level.get_anchor_layer() else "Layer"),
		(" - %s" % group.get("name", "")) if not group.is_empty() else "",
	]
	detail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	detail.modulate.a = 0.55
	GDSS.add_class(detail, MUTE_CLASS)
	text.add_child(detail)
	line.add_child(_icon_slot(_eye(
			layer.editor_visible,
			func() -> void: level.set_layer_property(
					layer,
					&"editor_visible",
					not layer.editor_visible,
			),
			level.toggle_solo.bind(layer),
	)))
	line.add_child(_count(layer.get_objects().size(), "Objects on this layer"))
	line.add_child(_icon_slot(_lock(layer)))
	if not layer.is_effective_enabled():
		card.self_modulate.a = DISABLED_ROW_ALPHA
	
	return card


func _build_cards(layers: Array[LevelLayer]) -> void:
	var bounds: Rect2 = _area_bounds(layers)
	row_container.add_child(_edge("Front"))
	var grid: GridContainer = GridContainer.new()
	grid.columns = CARD_COLUMNS
	grid.add_theme_constant_override(&"h_separation", 6)
	grid.add_theme_constant_override(&"v_separation", 6)
	row_container.add_child(grid)
	for layer: LevelLayer in layers:
		grid.add_child(_card(layer, bounds))
	
	row_container.add_child(_edge("Back"))


func _card(layer: LevelLayer, bounds: Rect2) -> Control:
	var level: LDLevelHandler = editor.level_handler
	var card: PanelContainer = PanelContainer.new()
	card.custom_minimum_size.x = CARD_WIDTH
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	GDSS.add_class(card, CARD_ACTIVE_CLASS if layer == level.active_layer else CARD_CLASS)
	card.gui_input.connect(
			func(event: InputEvent) -> void:
				var click: InputEventMouseButton = event as InputEventMouseButton
				if click and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
					_select_layer(layer)
	)
	var column: VBoxContainer = VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override(&"separation", 3)
	card.add_child(column)
	var minimap: LDLayerMinimap = LDLayerMinimap.new()
	minimap.custom_minimum_size = MINIMAP_SIZE
	minimap.layer = layer
	minimap.bounds = bounds
	column.add_child(minimap)
	var name_label: Label = Label.new()
	name_label.text = level.get_layer_label(layer)
	name_label.clip_text = true
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	GDSS.set_override_text(name_label, FIELD_LABEL_OVERRIDE)
	column.add_child(name_label)
	var footer: HBoxContainer = HBoxContainer.new()
	footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(footer)
	footer.add_child(_icon_slot(_eye(
			layer.editor_visible,
			func() -> void: level.set_layer_property(
					layer,
					&"editor_visible",
					not layer.editor_visible,
			),
			level.toggle_solo.bind(layer),
	)))
	var count: Label = _count(layer.get_objects().size(), "Objects on this layer")
	count.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(count)
	footer.add_child(_icon_slot(_lock(layer)))
	if not layer.is_effective_enabled():
		card.modulate.a = DISABLED_ROW_ALPHA
	
	return card


func _add_group_row(group: StringName, entry: Dictionary) -> void:
	var level: LDLevelHandler = editor.level_handler
	var shown: bool = entry.get("visible", true)
	var line: HBoxContainer = _add_line(0)
	var eye: TextureButton = _eye(
			shown,
			func() -> void: level.set_layer_group_property(group, &"visible", not shown),
			Callable(),
	)
	if level.solo_layer:
		eye.modulate.a = DIMMED_ICON_ALPHA
	
	line.add_child(_icon_slot(eye))
	var row: Button = _add_row(line, entry.get("name", ""), _selected_group == group)
	row.icon = folder_open_icon if _open_groups.has(group) else folder_icon
	row.pressed.connect(_select_group.bind(group))
	_forward_drag(row, null, group)
	var members: int = level.get_group_members(group).size()
	line.add_child(_count(members, "%d layer%s" % [members, "" if members == 1 else "s"]))
	line.add_child(_icon_slot(Control.new()))
	if not entry.get("enabled", true):
		line.modulate.a = DISABLED_ROW_ALPHA
	
	_tag_stripe(line, 0)
	if _selected_group == group and _view() == View.INLINE:
		_place_detail(0)


func _add_layer_row(layer: LevelLayer, depth: int) -> void:
	var level: LDLevelHandler = editor.level_handler
	var line: HBoxContainer = _add_line(depth)
	var soloed: bool = level.solo_layer == layer
	var eye: TextureButton = _eye(
			layer.editor_visible,
			func() -> void: level.set_layer_property(
					layer,
					&"editor_visible",
					not layer.editor_visible,
			),
			level.toggle_solo.bind(layer),
	)
	if soloed:
		eye.modulate = SOLO_COLOR
	elif level.solo_layer:
		eye.modulate.a = DIMMED_ICON_ALPHA
	
	line.add_child(_icon_slot(eye))
	var row: Button = _add_row(
			line,
			level.get_layer_label(layer),
			_selected_group.is_empty() and layer == level.active_layer,
	)
	if layer.is_effective_decoration():
		row.icon = decoration_icon
	
	if layer == level.get_anchor_layer():
		Tooltip.set_text(row, "Mario's layer", Tooltip.Placement.RIGHT)
	
	row.pressed.connect(_select_layer.bind(layer))
	_forward_drag(row, layer, &"")
	var objects: int = layer.get_objects().size()
	line.add_child(_count(objects, "%d object%s" % [objects, "" if objects == 1 else "s"]))
	line.add_child(_icon_slot(_lock(layer)))
	if not layer.is_effective_enabled():
		line.modulate.a = DISABLED_ROW_ALPHA
	
	if _selected_group.is_empty() and layer == level.active_layer and _view() == View.INLINE:
		_place_detail(depth)
	
	_tag_stripe(line, layer.color_tag)


func _lock(layer: LevelLayer) -> TextureButton:
	var level: LDLevelHandler = editor.level_handler
	var lock: TextureButton = TextureButton.new()
	lock.texture_normal = lock_icon if layer.locked else unlock_icon
	lock.modulate.a = 1.0 if layer.locked else DIMMED_ICON_ALPHA
	lock.focus_mode = Control.FOCUS_NONE
	lock.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	lock.pressed.connect(
			func() -> void: level.set_layer_property(layer, &"locked", not layer.locked)
	)
	Tooltip.set_text(
			lock,
			"Unlock" if layer.locked else "Lock (stops selecting and editing)",
			Tooltip.Placement.RIGHT,
	)
	return lock


func _tag_stripe(line: HBoxContainer, tag: int) -> void:
	var stripe: ColorRect = ColorRect.new()
	stripe.custom_minimum_size.x = STRIPE_WIDTH
	stripe.color = LDLevelHandler.tag_color(tag)
	stripe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(stripe)
	line.move_child(stripe, 0)


func _place_detail(depth: int) -> void:
	_detail_slot.add_theme_constant_override(&"margin_left", INDENT * depth + ICON_SLOT + 4)
	_detail_slot.reparent(row_container, false)


func _add_line(depth: int) -> HBoxContainer:
	var line: HBoxContainer = HBoxContainer.new()
	var indent: MarginContainer = MarginContainer.new()
	indent.add_theme_constant_override(&"margin_left", INDENT * depth)
	indent.add_child(line)
	row_container.add_child(indent)
	return line


func _add_row(line: HBoxContainer, text: String, pressed: bool) -> Button:
	var row: Button = Button.new()
	row.text = text
	row.toggle_mode = true
	row.button_group = _row_group
	row.focus_mode = Control.FOCUS_NONE
	row.alignment = HORIZONTAL_ALIGNMENT_LEFT
	row.clip_text = true
	row.expand_icon = true
	row.add_theme_constant_override(&"icon_max_width", 12)
	row.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.set_pressed_no_signal(pressed)
	GDSS.add_class(row, ROW_CLASS)
	line.add_child(row)
	_rows.append(row)
	return row


func _eye(is_visible: bool, on_toggle: Callable, on_solo: Callable) -> TextureButton:
	var eye: TextureButton = TextureButton.new()
	eye.focus_mode = Control.FOCUS_NONE
	eye.texture_normal = visible_icon if is_visible else hidden_icon
	eye.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	eye.button_down.connect(func() -> void: eye.set_meta(&"down_at", Time.get_ticks_msec()))
	eye.button_up.connect(
			func() -> void:
				var held: int = Time.get_ticks_msec() - int(eye.get_meta(&"down_at", 0))
				var solo: bool = Input.is_key_pressed(KEY_ALT) or held >= SOLO_HOLD_MSEC
				if solo and on_solo.is_valid():
					on_solo.call()
				else:
					on_toggle.call()
	)
	Tooltip.set_text(
			eye,
			(
					("Hide in Editor" if is_visible else "Show in Editor")
					+ ("\nHold or Alt-click to show only this layer" if on_solo.is_valid() else "")
			),
			Tooltip.Placement.RIGHT,
	)
	return eye


func _count(amount: int, tooltip: String) -> Label:
	var label: Label = Label.new()
	label.text = str(amount)
	label.custom_minimum_size.x = COUNT_WIDTH
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_PASS
	label.modulate.a = 0.55
	GDSS.add_class(label, MUTE_CLASS)
	Tooltip.set_text(label, tooltip, Tooltip.Placement.RIGHT)
	return label


func _edge(text: String) -> Label:
	var label: Label = Label.new()
	label.text = text.to_upper()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.modulate.a = 0.45
	GDSS.add_class(label, MUTE_CLASS)
	return label


func _icon_slot(icon: Control) -> Control:
	var slot: CenterContainer = CenterContainer.new()
	slot.custom_minimum_size = Vector2(ICON_SLOT, ICON_SLOT)
	slot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.custom_minimum_size = Vector2(ICON_SIZE, ICON_SIZE)
	if icon is TextureButton:
		(icon as TextureButton).ignore_texture_size = true
		(icon as TextureButton).stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	
	slot.add_child(icon)
	return slot


func _select_layer(layer: LevelLayer) -> void:
	_selected_group = &""
	if layer == editor.level_handler.active_layer:
		_refresh()
	else:
		editor.level_handler.set_active_layer(layer)


func _select_group(group: StringName) -> void:
	_selected_group = group
	if _open_groups.has(group):
		_open_groups.erase(group)
	else:
		_open_groups.append(group)
	
	_refresh()


func _build_fields() -> void:
	var level: LDLevelHandler = editor.level_handler
	_add_field(&"layer_name", "Name", { "type": TYPE_STRING })
	_add_field(&"is_decoration", "Decoration", { "type": TYPE_BOOL })
	_add_field(&"distance", "Distance", DEPTH_INFO)
	_add_field(&"modulation", "Modulate", { "type": TYPE_COLOR })
	var swatches: PackedStringArray = []
	for color: Color in LDLevelHandler.TAG_COLORS:
		swatches.append("#" + color.to_html())
	
	_add_field(
			&"color_tag",
			"Tag",
			{ "type": TYPE_INT, "widget": &"swatches", "hint_string": ",".join(swatches) },
	)
	_add_field(&"enabled", "Enabled", { "type": TYPE_BOOL })
	_add_field(&"silhouette", "Show Silhouette", { "type": TYPE_BOOL })
	_add_group_field(&"name", "Group Name", "", { "type": TYPE_STRING })
	_add_group_field(&"is_decoration", "Decoration", false, { "type": TYPE_BOOL })
	_add_group_field(&"distance", "Distance Offset", 0.0, DEPTH_INFO)
	_add_group_field(&"modulation", "Modulate", Color.WHITE, { "type": TYPE_COLOR })
	_add_group_field(&"enabled", "Enabled", true, { "type": TYPE_BOOL })
	_anchor_note = Label.new()
	_anchor_note.text = "Mario's layer is always enabled and can't be a decoration layer."
	_anchor_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_anchor_note.custom_minimum_size.x = NOTE_WIDTH
	_anchor_note.modulate.a = 0.55
	GDSS.add_class(_anchor_note, MUTE_CLASS)
	detail_container.add_child(_anchor_note)
	_actions = HBoxContainer.new()
	_actions.add_theme_constant_override(&"separation", 2)
	_actions.alignment = BoxContainer.ALIGNMENT_END
	detail_container.add_child(_actions)
	_action_button("Select", select_icon, "Select every object on this layer", _select_objects)
	_action_button(
			"Duplicate",
			duplicate_icon,
			"Duplicate this layer and its objects",
			func() -> void: level.duplicate_layer(level.active_layer),
	)
	_visible_button = _action_button(
			"Hide",
			hidden_icon,
			"Hide this layer in the editor",
			func() -> void: level.set_layer_property(
					level.active_layer,
					&"editor_visible",
					not level.active_layer.editor_visible,
			),
	)
	_lock_button = _action_button(
			"Lock",
			lock_icon,
			"Stop this layer's objects from being selected or edited",
			func() -> void: level.set_layer_property(
					level.active_layer,
					&"locked",
					not level.active_layer.locked,
			),
	)
	_merge_button = _action_button(
			"Merge Down",
			merge_icon,
			"Move every object into the layer behind, then delete this layer",
			func() -> void: level.merge_down(level.active_layer),
	)
	_layer_actions = HBoxContainer.new()
	_layer_actions.add_theme_constant_override(&"separation", 2)
	_layer_actions.alignment = BoxContainer.ALIGNMENT_END
	detail_container.add_child(_layer_actions)
	_forward_button = _action_button(
			"Forward",
			(move_up_button as Button).icon,
			"Move this layer in front of the next one",
			func() -> void: level.move_layer(level.active_layer, 1),
			_layer_actions,
	)
	_backward_button = _action_button(
			"Backward",
			(move_down_button as Button).icon,
			"Move this layer behind the previous one",
			func() -> void: level.move_layer(level.active_layer, -1),
			_layer_actions,
	)
	_new_group_button = _action_button(
			"Group",
			(group_button as Button).icon,
			"Put this layer in a new group",
			_on_group_pressed,
			_layer_actions,
	)
	_delete_button = _action_button(
			"Delete",
			(remove_button as Button).icon,
			"Delete this layer and its objects",
			_on_remove,
			_layer_actions,
	)
	_leave_group_button = _detail_button("Remove from Group", _leave_group)
	_ungroup_button = _detail_button(
			"Ungroup",
			func() -> void: level.ungroup_layers(_selected_group),
	)


func _action_button(
		text: String,
		icon: Texture2D,
		tip: String,
		on_press: Callable,
		row: HBoxContainer = null,
) -> Button:
	var button: Button = Button.new()
	button.text = text
	button.icon = icon
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.pressed.connect(on_press)
	GDSS.add_class(button, BUTTON_CLASS)
	Tooltip.set_text(button, tip)
	(row if row else _actions).add_child(button)
	return button


func _select_objects() -> void:
	var level: LDLevelHandler = editor.level_handler
	var selectable: Array[GameObject] = level.get_selectable_objects()
	editor.object_handler.selection.set_objects(
			level.active_layer.get_objects().filter(
					func(object: GameObject) -> bool: return selectable.has(object)
			)
	)


func _compact(widget: PropertyWidget) -> void:
	var label: Label = widget.get(&"label") as Label
	if label:
		GDSS.set_override_text(label, FIELD_LABEL_OVERRIDE)
		GDSS.refresh(label)


func _detail_button(text: String, on_press: Callable) -> Button:
	var button: Button = Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.size_flags_horizontal = Control.SIZE_SHRINK_END
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.pressed.connect(on_press)
	GDSS.add_class(button, BUTTON_CLASS)
	detail_container.add_child(button)
	return button


func _add_group_field(
		property: StringName,
		label: String,
		default: Variant,
		info: Dictionary,
) -> void:
	var level: LDLevelHandler = editor.level_handler
	_add_group_bound(
			property,
			label,
			func() -> Variant: return (
					level.get_layer_group(_selected_group).get(property, default)
			),
			func(value: Variant) -> void:
				if property != &"name" or not String(value).is_empty():
					level.set_layer_group_property(_selected_group, property, value),
			info,
	)


func _add_group_bound(
		key: StringName,
		label: String,
		getter: Callable,
		setter: Callable,
		info: Dictionary,
) -> void:
	var binding: PropertyBinding = PropertyBinding.new(getter, setter, label, info)
	var widget: PropertyWidget = PropertyWidget.create(binding)
	detail_container.add_child(widget)
	_compact(widget)
	_fields.append(widget)
	_group_bindings.append(binding)
	_group_widgets.set(key, widget)


func _add_field(property: StringName, label: String, info: Dictionary) -> void:
	var level: LDLevelHandler = editor.level_handler
	_add_bound(
			property,
			label,
			func() -> Variant: return level.active_layer.get(property),
			func(value: Variant) -> void: level.set_layer_property(
					level.active_layer,
					property,
					value,
			),
			info,
	)


func _add_bound(
		key: StringName,
		label: String,
		getter: Callable,
		setter: Callable,
		info: Dictionary,
) -> void:
	var binding: PropertyBinding = PropertyBinding.new(getter, setter, label, info)
	var widget: PropertyWidget = PropertyWidget.create(binding)
	detail_container.add_child(widget)
	_compact(widget)
	_fields.append(widget)
	_bindings.append(binding)
	_widgets.set(key, widget)


func _on_group_pressed() -> void:
	var level: LDLevelHandler = editor.level_handler
	if _selected_group.is_empty() and level.active_layer.group.is_empty():
		_selected_group = level.group_layer(level.active_layer)
		_refresh()


func _leave_group() -> void:
	var level: LDLevelHandler = editor.level_handler
	var others: Array[LevelLayer] = level.get_group_members(level.active_layer.group)
	others.erase(level.active_layer)
	if others.is_empty():
		level.ungroup_layers(level.active_layer.group)
	else:
		level.move_layers([level.active_layer], others.back(), true, &"")


func _forward_drag(row: Button, layer: LevelLayer, group: StringName) -> void:
	row.set_drag_forwarding(
			_get_drag_data.bind(row, layer, group),
			_can_drop_data.bind(row, layer, group),
			_drop_data.bind(row, layer, group),
	)


func _get_drag_data(_at: Vector2, row: Button, layer: LevelLayer, group: StringName) -> Variant:
	var preview: Label = Label.new()
	preview.text = row.text
	row.set_drag_preview(preview)
	return { "layer": layer, "group": group }


func _can_drop_data(
		at: Vector2,
		data: Variant,
		row: Button,
		layer: LevelLayer,
		group: StringName,
) -> bool:
	var drop: Dictionary = _resolve_drop(at, data, row, layer, group)
	if drop.is_empty():
		_marker.visible = false
		return false
	
	var rect: Rect2 = row.get_global_rect()
	_marker.visible = true
	if drop["into"]:
		_marker.global_position = rect.position
		_marker.size = rect.size
		_marker.color = Color(MARKER_COLOR, 0.35)
	else:
		_marker.global_position = Vector2(
				rect.position.x,
				rect.position.y - 1.0 if drop["above"] else rect.end.y - 1.0,
		)
		_marker.size = Vector2(rect.size.x, 2.0)
		_marker.color = MARKER_COLOR
	
	return true


func _drop_data(
		at: Vector2,
		data: Variant,
		row: Button,
		layer: LevelLayer,
		group: StringName,
) -> void:
	_marker.visible = false
	var drop: Dictionary = _resolve_drop(at, data, row, layer, group)
	if not drop.is_empty():
		editor.level_handler.move_layers(
				drop["moved"],
				drop["target"],
				drop["in_front"],
				drop["group"],
		)


func _resolve_drop(
		at: Vector2,
		data: Variant,
		row: Button,
		layer: LevelLayer,
		group: StringName,
) -> Dictionary:
	if not data is Dictionary or not (data as Dictionary).has("group"):
		return {}
	
	var level: LDLevelHandler = editor.level_handler
	var dragged_group: StringName = (data as Dictionary)["group"]
	var moved: Array[LevelLayer] = []
	if dragged_group.is_empty():
		moved.append((data as Dictionary).get("layer"))
	else:
		moved = level.get_group_members(dragged_group)
	
	var ratio: float = at.y / maxf(row.size.y, 1.0)
	var above: bool = ratio < 0.5
	var members: Array[LevelLayer] = []
	if not group.is_empty():
		members = level.get_group_members(group)
	
	var target_group: StringName = layer.group if layer else &""
	var into: bool = not group.is_empty() and dragged_group.is_empty() and ratio >= DROP_EDGE
	if not dragged_group.is_empty() and not target_group.is_empty():
		members = level.get_group_members(target_group)
		group = target_group
		layer = null
	
	var drop: Dictionary = { "moved": moved, "above": above, "into": into }
	if not group.is_empty():
		drop["target"] = members.back() if above or into else members.front()
		drop["in_front"] = above or into
		drop["group"] = group if into else dragged_group
	else:
		drop["target"] = layer
		drop["in_front"] = above
		drop["group"] = dragged_group if not dragged_group.is_empty() else target_group
	
	if moved.has(drop["target"]) or drop["target"] == null:
		return {}
	
	return drop


func _on_remove() -> void:
	var level: LDLevelHandler = editor.level_handler
	var layer: LevelLayer = level.active_layer
	var count: int = layer.get_objects().size()
	if count == 0:
		level.remove_layer(layer)
		return
	
	var dialog: ConfirmationDialog = ConfirmationDialog.new()
	dialog.title = "Delete Layer"
	dialog.dialog_text = "Delete \"%s\" and its %d object(s)?" % [
		level.get_layer_label(layer),
		count,
	]
	dialog.confirmed.connect(level.remove_layer.bind(layer))
	dialog.visibility_changed.connect(func() -> void:
			if not dialog.visible:
				dialog.queue_free())
	view.add_child(dialog)
	dialog.popup_centered()
