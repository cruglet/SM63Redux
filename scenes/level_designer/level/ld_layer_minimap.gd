class_name LDLayerMinimap
extends Control

const FILL: Color = Color(1.0, 1.0, 1.0, 0.55)
const FRAME: Color = Color(0.0, 0.0, 0.0, 0.25)
const MIN_DOT: float = 1.5

var layer: LevelLayer
var bounds: Rect2


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), FRAME)
	if layer == null or bounds.size.x <= 0.0 or bounds.size.y <= 0.0:
		return
	
	var tag: Color = LDLevelHandler.tag_color(layer.color_tag)
	var color: Color = Color(tag, 0.8) if tag.a > 0.0 else FILL
	var fit: float = minf(size.x / bounds.size.x, size.y / bounds.size.y)
	var offset: Vector2 = (size - bounds.size * fit) / 2.0
	for object: GameObject in layer.get_objects():
		var local: Rect2 = object.get_global_bounds()
		var rect: Rect2 = Rect2(
				offset + (local.position - bounds.position) * fit,
				(local.size * fit).max(Vector2.ONE * MIN_DOT),
		)
		draw_rect(rect, color)
