class_name Tank
extends Node2D

const SIZE := 64.0
const ENEMY_STATS := {
	"basic": {"tex": "res://assets/tanks/tank_dark.png", "speed": 100.0, "bullet_speed": 300.0, "hp": 1, "score": 100},
	"fast": {"tex": "res://assets/tanks/tank_green.png", "speed": 180.0, "bullet_speed": 300.0, "hp": 1, "score": 200},
	"power": {"tex": "res://assets/tanks/tank_red.png", "speed": 110.0, "bullet_speed": 480.0, "hp": 1, "score": 300},
	"armor": {"tex": "res://assets/tanks/tank_darkLarge.png", "speed": 100.0, "bullet_speed": 300.0, "hp": 4, "score": 400},
}

var is_player := false
var enemy_type := "basic"
var dir := Vector2i.UP
var speed := 160.0
var bullet_speed := 360.0
var hp := 1
var score_value := 0
var shield := 0
var shield_flash_timer := 0.0
var invincible_timer := 0.0
var drop_item := ""
var dropped := false
var flash_time := 0.0
var slide_timer := 0.0
var slide_dir := Vector2i.ZERO
var ai_turn_timer := 0.0
var ai_fire_timer := 0.0

var _tex: Texture2D

func setup_player(pos: Vector2) -> void:
	is_player = true
	enemy_type = ""
	position = pos
	dir = Vector2i.UP
	speed = 160.0
	hp = 1
	score_value = 0
	shield = 0
	invincible_timer = 3.0
	slide_timer = 0.0
	slide_dir = Vector2i.ZERO
	_tex = load("res://assets/tanks/tank_blue.png")
	queue_redraw()

func setup_enemy(p_type: String, pos: Vector2, p_shield: int, p_drop: String, rng: RandomNumberGenerator) -> void:
	is_player = false
	enemy_type = p_type
	position = pos
	dir = Vector2i.DOWN
	var cfg: Dictionary = ENEMY_STATS.get(p_type, ENEMY_STATS["basic"])
	speed = cfg["speed"]
	bullet_speed = cfg["bullet_speed"]
	hp = cfg["hp"]
	score_value = cfg["score"]
	shield = p_shield
	drop_item = p_drop
	dropped = false
	ai_turn_timer = rng.randf_range(0.6, 1.8)
	ai_fire_timer = rng.randf_range(0.8, 2.0)
	_tex = load(cfg["tex"])
	queue_redraw()

func get_rect() -> Rect2:
	return Rect2(position, Vector2(SIZE, SIZE))

func get_center() -> Vector2:
	return position + Vector2(SIZE * 0.5, SIZE * 0.5)

func _dir_angle() -> float:
	if dir == Vector2i.UP:
		return PI
	if dir == Vector2i.LEFT:
		return PI * 0.5
	if dir == Vector2i.RIGHT:
		return -PI * 0.5
	return 0.0

func _body_modulate() -> Color:
	if not is_player and drop_item != "" and not dropped:
		if int(flash_time * 8.0) % 2 == 0:
			return Color(1.0, 1.0, 1.0, 0.35)
	if not is_player and enemy_type == "armor":
		if hp == 3:
			return Color(1.0, 0.95, 0.55)
		if hp == 2:
			return Color(1.0, 0.72, 0.4)
		if hp <= 1:
			return Color(1.0, 0.45, 0.45)
	return Color.WHITE

func _draw() -> void:
	var center := Vector2(SIZE * 0.5, SIZE * 0.5)
	if _tex != null:
		draw_set_transform(center, _dir_angle(), Vector2.ONE)
		draw_texture(_tex, -_tex.get_size() * 0.5, _body_modulate())
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if is_player and invincible_timer > 0.0:
		var col := Color(0.4, 0.9, 1.0, 0.9) if int(flash_time * 12.0) % 2 == 0 else Color(1.0, 1.0, 1.0, 0.9)
		draw_arc(center, 31.0, 0.0, TAU, 32, col, 3.0)
	if not is_player and (shield > 0 or shield_flash_timer > 0.0):
		var seg_count := 10
		var gap := 0.12
		var seg_arc := TAU / float(seg_count) - gap
		var lit_col := Color.WHITE if shield_flash_timer > 0.0 else Color(0.25, 0.85, 1.0, 0.95)
		var dim_col := Color(0.2, 0.25, 0.3, 0.45)
		var lit_count := maxi(shield, 1) if shield_flash_timer > 0.0 else shield
		for i in range(seg_count):
			var start_a := -PI * 0.5 + float(i) * (TAU / float(seg_count)) + gap * 0.5
			var col := lit_col if i < lit_count else dim_col
			draw_arc(center, 30.0, start_a, start_a + seg_arc, 8, col, 3.0)
		if shield > 0:
			var font := GameState.ui_font()
			var txt := str(shield)
			var txt_pos := Vector2(46.0, 14.0)
			draw_string_outline(font, txt_pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 3, Color(0.0, 0.0, 0.0, 0.9))
			draw_string(font, txt_pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1.0, 0.95, 0.3))
