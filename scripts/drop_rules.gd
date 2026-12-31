class_name DropRules

const CHANCE := 0.4
const KINDS: Array[String] = ["star", "helmet", "shovel", "grenade", "clock", "life"]

static func roll(rng: RandomNumberGenerator, boss_stage: bool) -> String:
	if rng.randf() >= CHANCE:
		return ""
	var kinds := KINDS.duplicate()
	if boss_stage:
		kinds.erase("shovel")
	return kinds[rng.randi_range(0, kinds.size() - 1)]
