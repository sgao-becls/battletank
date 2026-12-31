extends Control

var start_button: Button
var two_player_button: Button
var speed_slider: HSlider
var _speed_lbl: Label

func _ready() -> void:
	var font := GameState.ui_font()

	var bg := ColorRect.new()
	bg.color = Color(0.12, 0.19, 0.12)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 18)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(vbox)

	var title_lbl := Label.new()
	title_lbl.text = "BATTLE TANK"
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.add_theme_font_override("font", font)
	title_lbl.add_theme_font_size_override("font_size", 64)
	title_lbl.add_theme_color_override("font_color", Color(0.96, 0.84, 0.22))
	vbox.add_child(title_lbl)

	var tank_box := CenterContainer.new()
	tank_box.custom_minimum_size = Vector2(128, 96)
	vbox.add_child(tank_box)

	var tank_icon := TextureRect.new()
	tank_icon.texture = load("res://assets/tanks/tank_blue.png")
	tank_icon.custom_minimum_size = Vector2(72, 72)
	tank_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tank_icon.flip_v = true
	tank_box.add_child(tank_icon)

	start_button = _make_button("单人游戏", font, 1)
	vbox.add_child(start_button)
	two_player_button = _make_button("双人游戏", font, 2)
	vbox.add_child(two_player_button)

	_speed_lbl = Label.new()
	_speed_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_speed_lbl.add_theme_font_override("font", font)
	_speed_lbl.add_theme_font_size_override("font_size", 22)
	vbox.add_child(_speed_lbl)

	speed_slider = HSlider.new()
	speed_slider.min_value = 1
	speed_slider.max_value = GameState.MAX_SPEED_LEVEL
	speed_slider.tick_count = GameState.MAX_SPEED_LEVEL
	speed_slider.ticks_on_borders = true
	speed_slider.custom_minimum_size = Vector2(280, 28)
	speed_slider.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	speed_slider.value = GameState.speed_level
	speed_slider.value_changed.connect(_on_speed_changed)
	speed_slider.focus_entered.connect(_update_speed_label)
	speed_slider.focus_exited.connect(_update_speed_label)
	vbox.add_child(speed_slider)
	_update_speed_label()

	var help_lbl := Label.new()
	help_lbl.text = "\n".join([
		"单人　WASD / 方向键：移动    K：射击",
		"双人 1P　WASD：移动    K：射击",
		"双人 2P　方向键：移动    小键盘 0 / 右 Shift：射击",
		"P / Esc：暂停    M：静音",
		"",
		"手柄　十字键 / 左摇杆：移动    ✕ / A：射击、确认",
		"Options / Start：暂停、确认    Share / Create / Back / Select：静音",
		"双人时 1 个手柄控制 2P，2 个手柄各控制一辆",
	])
	help_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	help_lbl.add_theme_font_override("font", font)
	help_lbl.add_theme_font_size_override("font_size", 20)
	help_lbl.add_theme_color_override("font_color", Color(0.86, 0.9, 0.82))
	vbox.add_child(help_lbl)

	start_button.grab_focus()

func _make_button(txt: String, font: Font, player_count: int) -> Button:
	var btn := Button.new()
	btn.text = txt
	btn.custom_minimum_size = Vector2(240, 52)
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn.add_theme_font_override("font", font)
	btn.add_theme_font_size_override("font_size", 26)
	btn.pressed.connect(_on_start_pressed.bind(player_count))
	return btn

func _on_speed_changed(value: float) -> void:
	GameState.set_speed_level(int(value))
	_update_speed_label()

func _update_speed_label() -> void:
	_speed_lbl.text = "◀  坦克速度：%d 档 (%d%%)  ▶" % [GameState.speed_level, 40 + 20 * GameState.speed_level]
	_speed_lbl.add_theme_color_override("font_color", Color(0.96, 0.84, 0.22) if speed_slider.has_focus() else Color(0.86, 0.9, 0.82))

func _on_start_pressed(player_count: int) -> void:
	GameState.players = player_count
	GameState.new_game()
	get_tree().change_scene_to_file("res://scenes/stage_intro.tscn")
