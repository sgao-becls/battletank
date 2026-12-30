extends Control

const DURATION := 1.5

var _timer := DURATION
var _switched := false

func _ready() -> void:
	GameState.reset_kills()
	Sfx.play(&"stage_start")

	var bg := ColorRect.new()
	bg.color = Color(0.08, 0.11, 0.08)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var font := GameState.ui_font()

	var lbl := Label.new()
	lbl.text = "STAGE %d" % GameState.stage
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	lbl.add_theme_font_override("font", font)
	lbl.add_theme_font_size_override("font_size", 56)
	lbl.add_theme_color_override("font_color", Color(0.96, 0.84, 0.22))
	add_child(lbl)

func _process(delta: float) -> void:
	if _switched:
		return
	_timer -= delta
	if _timer <= 0.0:
		_switched = true
		if get_tree().current_scene == self:
			get_tree().change_scene_to_file("res://scenes/battle.tscn")
