class_name BossRules

const MAX_MINIONS := 3
const GRENADE_DAMAGE := 50

static func is_boss_stage(stage: int) -> bool:
	return stage % 5 == 0

static func armor(stage: int) -> int:
	return stage * 100

static func roll_barrel_count(rng: RandomNumberGenerator) -> int:
	var r := rng.randf()
	if r < 0.5:
		return 1
	if r < 0.8:
		return 2
	if r < 0.95:
		return 3
	return 4
