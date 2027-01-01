class_name BossRules

const MAX_MINIONS := 3
const GRENADE_DAMAGE := 50
const CRIT_COUNT := 3
const AIM_TIME := 3.0

static func is_boss_stage(stage: int) -> bool:
	return stage % 5 == 0

static func armor(stage: int, percent: int) -> int:
	return stage * percent

static func roll_barrel_count(rng: RandomNumberGenerator) -> int:
	var r := rng.randf()
	if r < 0.87:
		return 2
	if r < 0.97:
		return 3
	return 4
