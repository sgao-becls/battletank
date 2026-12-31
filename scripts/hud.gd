class_name Hud
extends Control

var _stage_val: Label
var _enemies_val: Label
var _boss_bar: ProgressBar
var _lives_vals: Array[Label] = []
var _stars_vals: Array[Label] = []
var _bullets_vals: Array[Label] = []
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
	if BossRules.is_boss_stage(GameState.stage):
		_enemies_val = _add_stat(vbox, font, "Boss 护甲")
		_boss_bar = _make_boss_bar()
		_enemies_val.get_parent().add_child(_boss_bar)
	else:
		_enemies_val = _add_stat(vbox, font, "剩余敌军")
	for i in range(GameState.players):
		var who := "" if GameState.players == 1 else "%dP " % (i + 1)
		_lives_vals.append(_add_stat(vbox, font, who + "生命"))
		_stars_vals.append(_add_stat(vbox, font, who + "星星"))
		_bullets_vals.append(_add_stat(vbox, font, who + "每次炮弹"))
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

func _make_boss_bar() -> ProgressBar:
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(132, 14)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.9, 0.2, 0.15)
	bar.add_theme_stylebox_override("fill", fill)
	return bar

func update_hud(remaining_enemies: int, boss_hp: int, boss_max_hp: int) -> void:
	if _stage_val == null:
		return
	_stage_val.text = "STAGE %d" % GameState.stage
	if _boss_bar != null:
		_enemies_val.text = str(boss_hp)
		_boss_bar.max_value = boss_max_hp
		_boss_bar.value = boss_hp
	else:
		_enemies_val.text = str(remaining_enemies)
	for i in range(_lives_vals.size()):
		_lives_vals[i].text = str(GameState.lives[i])
		_stars_vals[i].text = str(GameState.stars[i])
		_bullets_vals[i].text = str(StarRules.parallel_count(GameState.stars[i]))
	_mute_val.text = "开" if AudioServer.is_bus_mute(0) else "关"
