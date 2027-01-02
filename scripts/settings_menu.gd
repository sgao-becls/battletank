class_name SettingsMenu
extends CenterContainer

signal closed

var sliders: Dictionary = {}
var reset_button: Button
var back_button: Button
var _value_lbls: Dictionary = {}

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	add_child(vbox)
	var title := _make_label("设置", 40, 0.0)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)

	for key: String in GameState.SETTINGS:
		var spec: Dictionary = GameState.SETTINGS[key]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 20)
		vbox.add_child(row)
		var name_lbl := _make_label(spec["label"], 22, 220.0)
		row.add_child(name_lbl)
		var slider := HSlider.new()
		slider.min_value = spec["min"]
		slider.max_value = spec["max"]
		slider.step = spec["step"]
		slider.custom_minimum_size = Vector2(300, 32)
		slider.value_changed.connect(_on_value_changed.bind(key))
		slider.focus_entered.connect(name_lbl.add_theme_color_override.bind("font_color", Color(0.96, 0.84, 0.22)))
		slider.focus_exited.connect(name_lbl.add_theme_color_override.bind("font_color", Color(0.86, 0.9, 0.82)))
		row.add_child(slider)
		sliders[key] = slider
		_value_lbls[key] = _make_label("", 22, 80.0)
		row.add_child(_value_lbls[key])

	reset_button = _make_button("恢复默认")
	reset_button.pressed.connect(_on_reset_pressed)
	vbox.add_child(reset_button)
	back_button = _make_button("返回")
	back_button.pressed.connect(closed.emit)
	vbox.add_child(back_button)
	_refresh()
	sliders.values()[0].grab_focus()

func _make_label(txt: String, font_size: int, width: float) -> Label:
	var lbl := Label.new()
	lbl.text = txt
	lbl.custom_minimum_size.x = width
	lbl.add_theme_font_override("font", GameState.ui_font())
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", Color(0.86, 0.9, 0.82))
	return lbl

func _make_button(txt: String) -> Button:
	var btn := Button.new()
	btn.text = txt
	btn.custom_minimum_size = Vector2(240, 46)
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn.add_theme_font_override("font", GameState.ui_font())
	btn.add_theme_font_size_override("font_size", 24)
	return btn

func _on_value_changed(value: float, key: String) -> void:
	GameState.set_setting(key, int(value))
	_refresh()

func _on_reset_pressed() -> void:
	GameState.reset_settings()
	_refresh()

func _refresh() -> void:
	for key: String in sliders:
		var spec: Dictionary = GameState.SETTINGS[key]
		var value: int = GameState.settings[key]
		sliders[key].set_value_no_signal(value)
		_value_lbls[key].text = spec["names"][value] if spec.has("names") else "%d%s" % [value, spec["unit"]]
