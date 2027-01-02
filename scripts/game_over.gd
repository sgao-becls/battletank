extends Control

var restart_button: Button
var title_button: Button
var _accept_guard: SceneTreeTimer

func _ready() -> void:
	Sfx.play(&"game_over")
	_accept_guard = get_tree().create_timer(0.5)
	var font := GameState.ui_font()

	var bg := ColorRect.new()
	bg.color = Color(0.14, 0.08, 0.08)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 24)
	center.add_child(vbox)

	var title_lbl := Label.new()
	title_lbl.text = "GAME OVER"
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.add_theme_font_override("font", font)
	title_lbl.add_theme_font_size_override("font_size", 56)
	title_lbl.add_theme_color_override("font_color", Color(0.95, 0.3, 0.25))
	vbox.add_child(title_lbl)

	var reason_text := "基地被毁" if GameState.game_over_reason == "base_destroyed" else "生命耗尽"
	var info_lbl := Label.new()
	info_lbl.text = "失败原因：%s\n到达关卡：STAGE %d\n总分：%d" % [reason_text, GameState.stage, GameState.score]
	info_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info_lbl.add_theme_font_override("font", font)
	info_lbl.add_theme_font_size_override("font_size", 26)
	info_lbl.add_theme_color_override("font_color", Color(0.94, 0.9, 0.84))
	vbox.add_child(info_lbl)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 24)
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(hbox)

	restart_button = Button.new()
	restart_button.text = "重新开始"
	restart_button.custom_minimum_size = Vector2(200, 52)
	restart_button.add_theme_font_override("font", font)
	restart_button.add_theme_font_size_override("font_size", 24)
	restart_button.pressed.connect(_on_restart_pressed)
	hbox.add_child(restart_button)

	title_button = Button.new()
	title_button.text = "返回标题"
	title_button.custom_minimum_size = Vector2(200, 52)
	title_button.add_theme_font_override("font", font)
	title_button.add_theme_font_size_override("font_size", 24)
	title_button.pressed.connect(_on_title_pressed)
	hbox.add_child(title_button)

	restart_button.grab_focus()

func _input(event: InputEvent) -> void:
	var guarded := (event is InputEventKey and event.is_action("ui_accept")) or ((event is InputEventJoypadButton or event is InputEventJoypadMotion) and not event.is_action("mute"))
	if event.is_echo() or (guarded and _accept_guard.time_left > 0.0):
		get_viewport().set_input_as_handled()

func _on_restart_pressed() -> void:
	GameState.new_game()
	get_tree().change_scene_to_file("res://scenes/stage_intro.tscn")

func _on_title_pressed() -> void:
	GameState.new_game()
	get_tree().change_scene_to_file("res://scenes/title.tscn")
