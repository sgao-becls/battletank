class_name Item
extends Node2D

const SIZE := 64.0

var kind := "star"
var blink_time := 0.0
var _tex: Texture2D

func setup(p_kind: String, pos: Vector2) -> void:
	kind = p_kind
	position = pos
	_tex = load("res://assets/items/%s.png" % kind)
	queue_redraw()

func get_rect() -> Rect2:
	return Rect2(position, Vector2(SIZE, SIZE))

func _draw() -> void:
	if _tex == null:
		return
	draw_texture_rect(_tex, Rect2(Vector2.ZERO, Vector2(SIZE, SIZE)), false, _blink_color())

func draw_part(canvas: CanvasItem, part: Rect2) -> void:
	if _tex == null:
		return
	canvas.draw_texture_rect_region(_tex, part, Rect2(part.position - position, part.size), _blink_color())

func _blink_color() -> Color:
	return Color(1.0, 1.0, 1.0, 1.0 if int(blink_time * 6.0) % 2 == 0 else 0.78)
