extends Control

const ROWS: Array[Dictionary] = [
	{"type": "basic", "name": "普通坦克", "score": 100, "tex": "res://assets/tanks/tank_dark.png"},
	{"type": "fast", "name": "快速坦克", "score": 200, "tex": "res://assets/tanks/tank_green.png"},
	{"type": "power", "name": "强力坦克", "score": 300, "tex": "res://assets/tanks/tank_red.png"},
	{"type": "armor", "name": "装甲坦克", "score": 400, "tex": "res://assets/tanks/tank_darkLarge.png"},
	{"type": "boss", "name": "Boss", "score": 2000, "tex": "res://assets/tanks/tank_boss.png"},
]

var continue_button: Button
var _accept_guard: SceneTreeTimer

func _ready() -> void:
	Sfx.play(&"stage_clear")
	_accept_guard = get_tree().create_timer(0.5)
	var font := GameState.ui_font()

	var bg := ColorRect.new()
	bg.color = Color(0.11, 0.17, 0.11)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 20)
	center.add_child(vbox)

	var title_lbl := Label.new()
	title_lbl.text = "STAGE %d 过关" % GameState.stage
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.add_theme_font_override("font", font)
	title_lbl.add_theme_font_size_override("font_size", 44)
	title_lbl.add_theme_color_override("font_color", Color(0.96, 0.84, 0.22))
	vbox.add_child(title_lbl)

	var stage_total := 0
	for row in ROWS:
		var t_type: String = row["type"]
		if t_type == "boss" and not BossRules.is_boss_stage(GameState.stage):
			continue
		var count: int = int(GameState.kills.get(t_type, 0))
		var unit: int = int(row["score"])
		var sub := count * unit
		stage_total += sub

		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 18)
		hbox.alignment = BoxContainer.ALIGNMENT_CENTER
		vbox.add_child(hbox)

		var icon := TextureRect.new()
		icon.texture = load(row["tex"])
		icon.custom_minimum_size = Vector2(64, 64)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.flip_v = true
		hbox.add_child(icon)

		var name_lbl := _make_label(row["name"], font, 22, Color(0.9, 0.92, 0.86), 120)
		hbox.add_child(name_lbl)

		var detail_lbl := _make_label("%d × %d = %d" % [count, unit, sub], font, 22, Color(0.96, 0.84, 0.22), 220)
		detail_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		hbox.add_child(detail_lbl)

	var summary := Label.new()
	summary.text = "本关合计：%d    总分：%d" % [stage_total, GameState.score]
	summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	summary.add_theme_font_override("font", font)
	summary.add_theme_font_size_override("font_size", 26)
	summary.add_theme_color_override("font_color", Color(0.95, 0.95, 0.88))
	vbox.add_child(summary)

	continue_button = Button.new()
	continue_button.text = "继续"
	continue_button.custom_minimum_size = Vector2(220, 52)
	continue_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	continue_button.add_theme_font_override("font", font)
	continue_button.add_theme_font_size_override("font_size", 24)
	continue_button.pressed.connect(_on_continue_pressed)
	vbox.add_child(continue_button)

	continue_button.grab_focus()

func _input(event: InputEvent) -> void:
	if (event is InputEventJoypadButton or event is InputEventKey) and event.is_action("ui_accept") and _accept_guard.time_left > 0.0:
		get_viewport().set_input_as_handled()

func _on_continue_pressed() -> void:
	get_tree().change_scene_to_file(advance_stage_target())

func advance_stage_target() -> String:
	if GameState.stage >= LevelData.STAGE_COUNT:
		return "res://scenes/victory.tscn"
	GameState.stage += 1
	return "res://scenes/stage_intro.tscn"

func _make_label(txt: String, font: Font, sz: int, col: Color, min_w: float) -> Label:
	var lbl := Label.new()
	lbl.text = txt
	lbl.custom_minimum_size = Vector2(min_w, 0)
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_override("font", font)
	lbl.add_theme_font_size_override("font_size", sz)
	lbl.add_theme_color_override("font_color", col)
	return lbl
