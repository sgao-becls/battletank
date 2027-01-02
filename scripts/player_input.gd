class_name PlayerInput
extends RefCounted

const STICK_DEADZONE := 0.5
const STICK_RELEASE := 0.4
const STICK_AXIS_BIAS := 0.2
const DIRS := {
	"move_up": Vector2i.UP,
	"move_down": Vector2i.DOWN,
	"move_left": Vector2i.LEFT,
	"move_right": Vector2i.RIGHT,
}
const KEYS: Array[Dictionary] = [
	{"move_up": [KEY_W], "move_down": [KEY_S], "move_left": [KEY_A], "move_right": [KEY_D], "fire": [KEY_K], "bomb": [KEY_L]},
	{"move_up": [KEY_UP], "move_down": [KEY_DOWN], "move_left": [KEY_LEFT], "move_right": [KEY_RIGHT], "fire": [KEY_KP_0, KEY_SHIFT], "bomb": [KEY_KP_ENTER]},
]
const PAD_BUTTONS := {
	"move_up": JOY_BUTTON_DPAD_UP,
	"move_down": JOY_BUTTON_DPAD_DOWN,
	"move_left": JOY_BUTTON_DPAD_LEFT,
	"move_right": JOY_BUTTON_DPAD_RIGHT,
	"fire": JOY_BUTTON_A,
	"bomb": JOY_BUTTON_B,
}
const PAD_STICK := {
	"stick_up": [JOY_AXIS_LEFT_Y, -1.0],
	"stick_down": [JOY_AXIS_LEFT_Y, 1.0],
	"stick_left": [JOY_AXIS_LEFT_X, -1.0],
	"stick_right": [JOY_AXIS_LEFT_X, 1.0],
}

var _prefix := ""
var _dir_stack: Array[Vector2i] = []
var _stick_dir := Vector2i.ZERO

func _init(prefix: String) -> void:
	_prefix = prefix

static func prefix_for(player: int, player_count: int) -> String:
	return "" if player_count == 1 else "p%d_" % (player + 1)

static func bind_actions(player: int, pad: int) -> void:
	var prefix := prefix_for(player, 2)
	for act: String in PAD_BUTTONS:
		_reset_action(prefix + act)
		for key: Key in KEYS[player][act]:
			var ev := InputEventKey.new()
			ev.device = -1
			ev.physical_keycode = key
			if key == KEY_SHIFT:
				ev.location = KEY_LOCATION_RIGHT
			InputMap.action_add_event(prefix + act, ev)
		if pad >= 0:
			var ev := InputEventJoypadButton.new()
			ev.device = pad
			ev.button_index = PAD_BUTTONS[act]
			InputMap.action_add_event(prefix + act, ev)
	for act: String in PAD_STICK:
		_reset_action(prefix + act)
		if pad >= 0:
			var ev := InputEventJoypadMotion.new()
			ev.device = pad
			ev.axis = PAD_STICK[act][0]
			ev.axis_value = PAD_STICK[act][1]
			InputMap.action_add_event(prefix + act, ev)

static func _reset_action(action: String) -> void:
	if InputMap.has_action(action):
		InputMap.action_erase_events(action)
	else:
		InputMap.add_action(action, 0.5)

func handle_event(event: InputEvent) -> void:
	for act: String in DIRS:
		if event.is_action_pressed(_prefix + act) and not event.is_echo():
			_push_dir(DIRS[act])

func is_fire_just_pressed() -> bool:
	return Input.is_action_just_pressed(_prefix + "fire")

func is_bomb_just_pressed() -> bool:
	return Input.is_action_just_pressed(_prefix + "bomb")

func get_dir() -> Vector2i:
	_update_stick_dir()
	while not _dir_stack.is_empty():
		var d: Vector2i = _dir_stack.back()
		if _is_dir_held(d):
			return d
		_dir_stack.pop_back()
	for d: Vector2i in DIRS.values():
		if _is_dir_held(d):
			return d
	return Vector2i.ZERO

func _push_dir(d: Vector2i) -> void:
	_dir_stack.erase(d)
	_dir_stack.append(d)

func _is_dir_held(d: Vector2i) -> bool:
	return d == _stick_dir or Input.is_action_pressed(_prefix + DIRS.find_key(d))

func _update_stick_dir() -> void:
	var v := Input.get_vector(_prefix + "stick_left", _prefix + "stick_right", _prefix + "stick_up", _prefix + "stick_down", 0.0)
	var d := Vector2i.ZERO
	if v.length() >= (STICK_DEADZONE if _stick_dir == Vector2i.ZERO else STICK_RELEASE):
		var bias := STICK_AXIS_BIAS * float(absi(_stick_dir.x) - absi(_stick_dir.y))
		if absf(v.x) + bias >= absf(v.y):
			d = Vector2i(int(signf(v.x)), 0)
		else:
			d = Vector2i(0, int(signf(v.y)))
	if d != _stick_dir and d != Vector2i.ZERO:
		_push_dir(d)
	_stick_dir = d
