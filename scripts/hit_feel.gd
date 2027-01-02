class_name HitFeel

const STOP_MULT: Array[float] = [0.0, 0.5, 1.0, 1.5]
const SHAKE_MULT: Array[float] = [0.0, 0.5, 1.0, 1.5]
const PARTS_MULT: Array[float] = [0.0, 0.5, 1.0, 1.5]
const SCREEN_FLASH: Array[float] = [0.0, 0.3, 0.6, 0.9]
const KNOCK_PX := 16.0
const FLASH_TIME := 0.12
const HITSTOP_MAX := 0.25
const HITSTOP_GAP := 0.25
const MAX_PARTICLES := 160
const TABLE := {
	&"minion_hit": {"stop": 0.0, "shake": 0.0, "shake_time": 0.0, "sparks": 6, "debris": 0, "ring": false, "big": false, "sfx": &"hit_light"},
	&"minion_kill": {"stop": 0.05, "shake": 3.0, "shake_time": 0.15, "sparks": 0, "debris": 14, "ring": false, "big": false, "sfx": &"kill_light"},
	&"boss_hit": {"stop": 0.0, "shake": 0.0, "shake_time": 0.0, "sparks": 10, "debris": 0, "ring": false, "big": false, "sfx": &"hit_boss"},
	&"super_hit": {"stop": 0.06, "shake": 5.0, "shake_time": 0.2, "sparks": 14, "debris": 0, "ring": false, "big": true, "sfx": &"hit_super"},
	&"boss_heavy": {"stop": 0.12, "shake": 8.0, "shake_time": 0.3, "sparks": 8, "debris": 30, "ring": false, "big": false, "sfx": &"kill_heavy"},
	&"blast": {"stop": 0.15, "shake": 12.0, "shake_time": 0.4, "sparks": 0, "debris": 24, "ring": true, "big": false, "sfx": &"blast"},
}

static func kind_of(boss: bool, killed: bool, crit: bool, super_hit: bool) -> StringName:
	if killed and super_hit:
		return &"blast"
	if boss and (killed or crit):
		return &"boss_heavy"
	if super_hit:
		return &"super_hit"
	if boss:
		return &"boss_hit"
	return &"minion_kill" if killed else &"minion_hit"

static func scaled(kind: StringName, level: int) -> Dictionary:
	if level == 0:
		return {}
	var fx: Dictionary = TABLE[kind].duplicate()
	fx["stop"] *= STOP_MULT[level]
	fx["shake"] *= SHAKE_MULT[level]
	for key: String in ["sparks", "debris"]:
		if fx[key] > 0:
			fx[key] = maxi(1, roundi(fx[key] * PARTS_MULT[level]))
	return fx
