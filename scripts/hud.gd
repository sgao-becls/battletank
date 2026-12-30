class_name Hud
extends Control

var _stage_val: Label
var _enemies_val: Label
var _lives_val: Label
var _stars_val: Label
var _bullets_val: Label
var _mute_val: Label

func _ready() -> void:
	position = Vector2(832, 0)
	size = Vector2(160, 832)
	var bg := ColorRect.new()
	bg.color = Color(0.14, 0.22, 0.14)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var font := GameState.ui_font()

	var vbox := VBoxContainer.new()
	vbox.position = Vector2(14, 24)
	vbox.size = Vector2(132, 780)
	vbox.add_theme_constant_override("separation", 18)
	add_child(vbox)

	_stage_val = _add_stat(vbox, font, "关卡")
	_enemies_val = _add_stat(vbox, font, "剩余敌军")
	_lives_val = _add_stat(vbox, font, "生命")
	_stars_val = _add_stat(vbox, font, "星星")
	_bullets_val = _add_stat(vbox, font, "每次炮弹")
	_mute_val = _add_stat(vbox, font, "静音")

func _add_stat(parent: VBoxContainer, font: Font, title: String) -> Label:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	parent.add_child(box)

	var title_lbl := Label.new()
	title_lbl.text = title
	title_lbl.add_theme_font_override("font", font)
	title_lbl.add_theme_font_size_override("font_size", 16)
	title_lbl.add_theme_color_override("font_color", Color(0.82, 0.88, 0.8))
	box.add_child(title_lbl)

	var val_lbl := Label.new()
	val_lbl.text = "-"
	val_lbl.add_theme_font_override("font", font)
	val_lbl.add_theme_font_size_override("font_size", 24)
	val_lbl.add_theme_color_override("font_color", Color(0.96, 0.84, 0.22))
	box.add_child(val_lbl)
	return val_lbl

func update_hud(stage: int, remaining_enemies: int, lives: int, stars: int) -> void:
	if _stage_val == null:
		return
	_stage_val.text = "STAGE %d" % stage
	_enemies_val.text = str(remaining_enemies)
	_lives_val.text = str(lives)
	_stars_val.text = str(stars)
	_bullets_val.text = str(StarRules.parallel_count(stars))
	var muted := AudioServer.is_bus_mute(0)
	_mute_val.text = "开" if muted else "关"
