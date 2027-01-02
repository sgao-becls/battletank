class_name Hud
extends Control

var _stage_val: Label
var _enemies_val: Label
var _boss_vals: Array[Label] = []
var _boss_bars: Array[ProgressBar] = []
var _lives_vals: Array[Label] = []
var _level_vals: Array[Label] = []
var _bomb_vals: Array[Label] = []
var _gear_vals: Array[Label] = []
var _base_val: Label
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
	vbox.add_theme_constant_override("separation", 8)
	add_child(vbox)

	_stage_val = _add_stat(vbox, font, "关卡")
	if BossRules.is_boss_stage(GameState.stage):
		_boss_vals.append(_add_stat(vbox, font, "Boss 护甲"))
		var box := _boss_vals[0].get_parent()
		var count := BossRules.count(GameState.stage)
		for i in range(count):
			if i > 0:
				_boss_vals.append(_add_value(box, font))
			if count > 1:
				_boss_vals[i].add_theme_font_size_override("font_size", 16)
			_boss_bars.append(_make_boss_bar())
			box.add_child(_boss_bars[i])
	else:
		_enemies_val = _add_stat(vbox, font, "剩余敌军")
	_base_val = _add_stat(vbox, font, "基地血量")
	for i in range(GameState.players):
		var who := "" if GameState.players == 1 else "%dP " % (i + 1)
		_lives_vals.append(_add_stat(vbox, font, who + "生命"))
		_level_vals.append(_add_stat(vbox, font, who + "子弹"))
		_bomb_vals.append(_add_stat(vbox, font, who + "炸弹"))
		_gear_vals.append(_add_stat(vbox, font, who + "装备"))
		_gear_vals[i].add_theme_font_size_override("font_size", 16)
		_gear_vals[i].autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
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
	return _add_value(box, font)

func _add_value(box: Node, font: Font) -> Label:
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
	bar.custom_minimum_size = Vector2(132, 10)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.9, 0.2, 0.15)
	bar.add_theme_stylebox_override("fill", fill)
	return bar

func update_hud(remaining_enemies: int, boss_hps: Array, boss_max_hp: int, tank_times: Array) -> void:
	if _stage_val == null:
		return
	_stage_val.text = "STAGE %d" % GameState.stage
	for i in range(_boss_bars.size()):
		_boss_vals[i].text = str(boss_hps[i])
		_boss_bars[i].max_value = boss_max_hp
		_boss_bars[i].value = boss_hps[i]
	if _enemies_val != null:
		_enemies_val.text = str(remaining_enemies)
	_base_val.text = str(GameState.base_hp)
	for i in range(_lives_vals.size()):
		_lives_vals[i].text = str(GameState.lives[i])
		_level_vals[i].text = "%d×%d" % [StarRules.parallel_count(GameState.stars[i]), GameState.rows[i]]
		_bomb_vals[i].text = str(GameState.bombs[i])
		var gear := PackedStringArray()
		for row: Array in [["超级", tank_times[i]["super"]], ["击穿", GameState.pierce_left[i]], ["刺猬", tank_times[i]["hedgehog"]]]:
			if row[1] > 0.0:
				gear.append("%s %d" % [row[0], ceili(row[1])])
		if GameState.boat[i]:
			gear.append("船")
		_gear_vals[i].text = "-" if gear.is_empty() else " ".join(gear)
	_mute_val.text = "开" if AudioServer.is_bus_mute(0) else "关"
