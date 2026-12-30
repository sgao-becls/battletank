extends Node

var stage := 1
var stars := 0
var lives := 3
var score := 0
var forced_shield := -1
var kills: Dictionary = {}
var game_over_reason := ""
var _ui_font: Font = null

func new_game() -> void:
	stage = 1
	stars = 0
	lives = 3
	score = 0
	forced_shield = -1
	kills = {}
	game_over_reason = ""

func reset_kills() -> void:
	kills = {}

func ui_font() -> Font:
	if _ui_font == null:
		var sf := SystemFont.new()
		sf.font_names = PackedStringArray(["Hiragino Sans GB", "Heiti SC"])
		_ui_font = sf
	return _ui_font

func apply_args(args: PackedStringArray) -> bool:
	new_game()
	var matched := false
	for arg in args:
		if arg.begins_with("--stage="):
			var raw := arg.substr(8)
			if raw.is_valid_int():
				stage = clampi(raw.to_int(), 1, 10)
				matched = true
			else:
				push_warning("Invalid --stage value: " + raw)
		elif arg.begins_with("--stars="):
			var raw := arg.substr(8)
			if raw.is_valid_int():
				stars = clampi(raw.to_int(), 0, StarRules.MAX_STARS)
				matched = true
			else:
				push_warning("Invalid --stars value: " + raw)
		elif arg.begins_with("--shield="):
			var raw := arg.substr(9)
			if raw.is_valid_int():
				forced_shield = clampi(raw.to_int(), 0, 10)
				matched = true
			else:
				push_warning("Invalid --shield value: " + raw)
	return matched
