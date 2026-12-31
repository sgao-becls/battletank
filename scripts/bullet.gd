class_name Bullet
extends Node2D

const SIZE := 8.0

var is_player := false
var player_index := -1
var owner_tank: Tank = null
var group_id := 0
var dir := Vector2i.UP
var speed := 360.0
var can_break_steel := false

var _tex: Texture2D

func setup(p_is_player: bool, p_owner: Tank, p_group_id: int, pos: Vector2, p_dir: Vector2i, p_speed: float, p_break_steel: bool) -> void:
	is_player = p_is_player
	owner_tank = p_owner
	group_id = p_group_id
	position = pos
	dir = p_dir
	speed = p_speed
	can_break_steel = p_break_steel
	_tex = load("res://assets/tanks/bullet_blue.png" if is_player else "res://assets/tanks/bullet_red.png")
	queue_redraw()

func get_rect() -> Rect2:
	return Rect2(position, Vector2(SIZE, SIZE))

func _dir_angle() -> float:
	if dir == Vector2i.DOWN:
		return PI
	if dir == Vector2i.RIGHT:
		return PI * 0.5
	if dir == Vector2i.LEFT:
		return -PI * 0.5
	return 0.0

func _draw() -> void:
	if _tex == null:
		return
	var center := Vector2(SIZE * 0.5, SIZE * 0.5)
	draw_set_transform(center, _dir_angle(), Vector2.ONE)
	draw_texture(_tex, -_tex.get_size() * 0.5)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
