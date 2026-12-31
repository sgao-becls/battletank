extends Node

const START_LIVES := 5
const DEFAULT_SPEED_LEVEL := 3
const MAX_SPEED_LEVEL := 7

var stage := 1
var players := 1
var stars: Array[int] = [0, 0]
var lives: Array[int] = [START_LIVES, START_LIVES]
var score := 0
var forced_shield := -1
var forced_boss_hp := -1
var speed_level := DEFAULT_SPEED_LEVEL
var settings_path := "user://settings.cfg"
var pads: Array[int] = [-1, -1]
var kills: Dictionary = {}
var game_over_reason := ""
var _ui_font: Font = null

func _ready() -> void:
	load_settings()
	for i in range(pads.size()):
		PlayerInput.bind_actions(i, pads[i])
	assign_pads(Input.get_connected_joypads())
	Input.joy_connection_changed.connect(func(_device: int, _connected: bool) -> void: assign_pads(Input.get_connected_joypads()))

func assign_pads(connected: Array[int]) -> void:
	var second: int = pads[1]
	if second not in connected:
		var others := connected.filter(func(id: int) -> bool: return id != pads[0])
		second = -1 if connected.is_empty() else (connected[0] if others.is_empty() else others[mini(1, others.size() - 1)])
	var rest := connected.filter(func(id: int) -> bool: return id != second)
	var first: int = pads[0] if pads[0] in rest else (-1 if rest.is_empty() else rest[0])
	var next: Array[int] = [first, second]
	for i in range(next.size()):
		if next[i] != pads[i]:
			pads[i] = next[i]
			PlayerInput.bind_actions(i, pads[i])

func load_settings() -> void:
	speed_level = DEFAULT_SPEED_LEVEL
	var cfg := ConfigFile.new()
	if cfg.load(settings_path) != OK:
		return
	var v: Variant = cfg.get_value("game", "speed_level", DEFAULT_SPEED_LEVEL)
	if v is int and v >= 1 and v <= MAX_SPEED_LEVEL:
		speed_level = v

func set_speed_level(level: int) -> void:
	speed_level = level
	var cfg := ConfigFile.new()
	cfg.set_value("game", "speed_level", level)
	if cfg.save(settings_path) != OK:
		push_warning("Cannot save settings: " + settings_path)

func player_speed() -> float:
	return 32.0 * float(speed_level + 2)

func all_players_out() -> bool:
	return lives.slice(0, players).max() <= 0

func new_game() -> void:
	stage = 1
	stars = [0, 0]
	lives = [START_LIVES, START_LIVES]
	score = 0
	forced_shield = -1
	forced_boss_hp = -1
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
	players = 1
	new_game()
	var matched := false
	for arg in args:
		if arg.begins_with("--stage="):
			var raw := arg.substr(8)
			if raw.is_valid_int():
				stage = clampi(raw.to_int(), 1, LevelData.STAGE_COUNT)
				matched = true
			else:
				push_warning("Invalid --stage value: " + raw)
		elif arg.begins_with("--stars="):
			var raw := arg.substr(8)
			if raw.is_valid_int():
				stars.fill(clampi(raw.to_int(), 0, StarRules.MAX_STARS))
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
		elif arg.begins_with("--players="):
			var raw := arg.substr(10)
			if raw.is_valid_int():
				players = clampi(raw.to_int(), 1, 2)
				matched = true
			else:
				push_warning("Invalid --players value: " + raw)
		elif arg.begins_with("--boss-hp="):
			var raw := arg.substr(10)
			if raw.is_valid_int():
				forced_boss_hp = clampi(raw.to_int(), 1, BossRules.armor(LevelData.STAGE_COUNT))
				matched = true
			else:
				push_warning("Invalid --boss-hp value: " + raw)
	return matched
