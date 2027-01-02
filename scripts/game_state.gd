extends Node

const SETTINGS := {
	"enemy_hp_min": {"label": "敌军随机血量下限", "default": 0, "min": 0, "max": 20, "step": 1, "unit": ""},
	"enemy_hp_max": {"label": "敌军随机血量上限", "default": 10, "min": 0, "max": 20, "step": 1, "unit": ""},
	"super_time": {"label": "超级子弹持续时间", "default": 10, "min": 5, "max": 60, "step": 5, "unit": " 秒"},
	"pierce_time": {"label": "击穿持续时间", "default": 20, "min": 5, "max": 60, "step": 5, "unit": " 秒"},
	"clock_time": {"label": "时钟持续时间", "default": 10, "min": 5, "max": 60, "step": 5, "unit": " 秒"},
	"shovel_time": {"label": "铲子持续时间", "default": 15, "min": 5, "max": 60, "step": 5, "unit": " 秒"},
	"hedgehog_time": {"label": "刺猬持续时间", "default": 15, "min": 5, "max": 60, "step": 5, "unit": " 秒"},
	"drop_chance": {"label": "道具掉落概率", "default": 40, "min": 0, "max": 100, "step": 5, "unit": "%"},
	"start_lives": {"label": "玩家初始生命", "default": 5, "min": 1, "max": 10, "step": 1, "unit": ""},
	"base_hp": {"label": "基地血量上限", "default": 5, "min": 1, "max": 10, "step": 1, "unit": ""},
	"boss_hp_percent": {"label": "Boss 血量倍率", "default": 100, "min": 10, "max": 200, "step": 10, "unit": "%"},
	"speed_level": {"label": "坦克速度", "default": 3, "min": 1, "max": 7, "step": 1, "unit": " 档"},
	"hit_feel": {"label": "打击感", "default": 2, "min": 0, "max": 3, "step": 1, "unit": "", "names": ["关", "弱", "中", "强"]},
}

const MAX_BOMBS := 99

var stage := 1
var players := 1
var stars: Array[int] = [0, 0]
var rows: Array[int] = [1, 1]
var bombs: Array[int] = [0, 0]
var lives: Array[int] = [0, 0]
var pierce_left: Array[float] = [0.0, 0.0]
var boat: Array[bool] = [false, false]
var start_hedgehog := false
var start_super := false
var base_hp := 0
var score := 0
var forced_enemy_hp := -1
var forced_boss_hp := -1
var settings := default_settings()
var settings_path := "user://settings.cfg"
var pads: Array[int] = [-1, -1]
var kills: Dictionary = {}
var game_over_reason := ""
var _ui_font: Font = null

func _ready() -> void:
	load_settings()
	new_game()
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
	settings = default_settings()
	var cfg := ConfigFile.new()
	if cfg.load(settings_path) != OK:
		return
	for key: String in SETTINGS:
		var spec: Dictionary = SETTINGS[key]
		var v: Variant = cfg.get_value("game", key, spec["default"])
		if v is int and v >= spec["min"] and v <= spec["max"] and (v - spec["min"]) % spec["step"] == 0:
			settings[key] = v
	if settings["enemy_hp_min"] > settings["enemy_hp_max"]:
		settings["enemy_hp_min"] = SETTINGS["enemy_hp_min"]["default"]
		settings["enemy_hp_max"] = SETTINGS["enemy_hp_max"]["default"]

func default_settings() -> Dictionary:
	var out := {}
	for key: String in SETTINGS:
		out[key] = SETTINGS[key]["default"]
	return out

func set_setting(key: String, value: int) -> void:
	if key == "enemy_hp_min":
		value = mini(value, settings["enemy_hp_max"])
	elif key == "enemy_hp_max":
		value = maxi(value, settings["enemy_hp_min"])
	settings[key] = value
	save_settings()

func reset_settings() -> void:
	settings = default_settings()
	save_settings()

func save_settings() -> void:
	var cfg := ConfigFile.new()
	for key: String in settings:
		cfg.set_value("game", key, settings[key])
	if cfg.save(settings_path) != OK:
		push_warning("Cannot save settings: " + settings_path)

func player_speed() -> float:
	return 32.0 * float(settings["speed_level"] + 2)

func all_players_out() -> bool:
	return lives.slice(0, players).max() <= 0

func new_game() -> void:
	stage = 1
	stars = [0, 0]
	rows = [1, 1]
	bombs = [0, 0]
	lives.fill(settings["start_lives"])
	pierce_left = [0.0, 0.0]
	boat = [false, false]
	start_hedgehog = false
	start_super = false
	base_hp = settings["base_hp"]
	score = 0
	forced_enemy_hp = -1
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
				var start := StarRules.from_pickups(clampi(raw.to_int(), 0, StarRules.MAX_STARS + StarRules.MAX_ROWS - 1))
				stars.fill(start.x)
				rows.fill(start.y)
				matched = true
			else:
				push_warning("Invalid --stars value: " + raw)
		elif arg.begins_with("--bombs="):
			var raw := arg.substr(8)
			if raw.is_valid_int():
				bombs.fill(clampi(raw.to_int(), 0, MAX_BOMBS))
				matched = true
			else:
				push_warning("Invalid --bombs value: " + raw)
		elif arg.begins_with("--enemy-hp="):
			var raw := arg.substr(11)
			if raw.is_valid_int():
				forced_enemy_hp = clampi(raw.to_int(), 0, 20)
				matched = true
			else:
				push_warning("Invalid --enemy-hp value: " + raw)
		elif arg.begins_with("--base-hp="):
			var raw := arg.substr(10)
			if raw.is_valid_int():
				base_hp = clampi(raw.to_int(), 1, 10)
				matched = true
			else:
				push_warning("Invalid --base-hp value: " + raw)
		elif arg.begins_with("--items="):
			for item in arg.substr(8).split(","):
				match item:
					"pierce":
						pierce_left.fill(float(settings["pierce_time"]))
					"boat":
						boat.fill(true)
					"hedgehog":
						start_hedgehog = true
					"super":
						start_super = true
					_:
						push_warning("Invalid --items value: " + item)
						continue
				matched = true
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
				forced_boss_hp = clampi(raw.to_int(), 1, BossRules.armor(LevelData.STAGE_COUNT, 100))
				matched = true
			else:
				push_warning("Invalid --boss-hp value: " + raw)
	return matched
