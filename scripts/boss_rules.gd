class_name BossRules

const MAX_MINIONS := 3
const GRENADE_DAMAGE := 50
const CRIT_COUNT := 3
const AIM_TIME := 2.0
const SPAWNS := {
	1: [Vector2i(11, 0)],
	2: [Vector2i(6, 0), Vector2i(16, 0)],
	3: [Vector2i(3, 0), Vector2i(11, 0), Vector2i(19, 0)],
	4: [Vector2i(2, 0), Vector2i(7, 0), Vector2i(12, 0), Vector2i(17, 0)],
}

static func is_boss_stage(stage: int) -> bool:
	return stage % 5 == 0

static func count(stage: int) -> int:
	return 1 + int(stage >= 20) + int(stage >= 30) + int(stage >= 40)

static func armor(stage: int, percent: int) -> int:
	return stage * percent

static func roll_barrel_count(rng: RandomNumberGenerator) -> int:
	var r := rng.randf()
	if r < 0.87:
		return 2
	if r < 0.97:
		return 3
	return 4
