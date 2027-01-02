extends Control

var restart_button: Button
var title_button: Button
var _accept_guard: SceneTreeTimer

func _ready() -> void:
	Sfx.play(&"victory")
	_accept_guard = get_tree().create_timer(0.5)
	var font := GameState.ui_font()

	var bg := ColorRect.new()
	bg.color = Color(0.11, 0.19, 0.13)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 28)
	center.add_child(vbox)

	var title_lbl := Label.new()
	title_lbl.text = "通关胜利"
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.add_theme_font_override("font", font)
	title_lbl.add_theme_font_size_override("font_size", 58)
	title_lbl.add_theme_color_override("font_color", Color(0.96, 0.84, 0.22))
	vbox.add_child(title_lbl)

	var score_lbl := Label.new()
	score_lbl.text = "最终总分：%d" % GameState.score
	score_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	score_lbl.add_theme_font_override("font", font)
	score_lbl.add_theme_font_size_override("font_size", 30)
	score_lbl.add_theme_color_override("font_color", Color(0.94, 0.94, 0.86))
	vbox.add_child(score_lbl)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 24)
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(hbox)

	restart_button = Button.new()
	restart_button.text = "重新开始"
	restart_button.custom_minimum_size = Vector2(220, 54)
	restart_button.add_theme_font_override("font", font)
	restart_button.add_theme_font_size_override("font_size", 24)
	restart_button.pressed.connect(_on_restart_pressed)
	hbox.add_child(restart_button)

	title_button = Button.new()
	title_button.text = "返回标题"
	title_button.custom_minimum_size = Vector2(220, 54)
	title_button.add_theme_font_override("font", font)
	title_button.add_theme_font_size_override("font_size", 24)
	title_button.pressed.connect(_on_title_pressed)
	hbox.add_child(title_button)

	restart_button.grab_focus()

func _input(event: InputEvent) -> void:
	if (event is InputEventJoypadButton or event is InputEventKey) and event.is_action("ui_accept") and _accept_guard.time_left > 0.0:
		get_viewport().set_input_as_handled()

func _on_restart_pressed() -> void:
	GameState.new_game()
	get_tree().change_scene_to_file("res://scenes/stage_intro.tscn")

func _on_title_pressed() -> void:
	GameState.new_game()
	get_tree().change_scene_to_file("res://scenes/title.tscn")
