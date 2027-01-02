class_name DropRules

const KINDS: Array[String] = ["star", "helmet", "shovel", "grenade", "clock", "life", "pierce", "repair", "hedgehog", "boat", "super"]

static func roll(rng: RandomNumberGenerator, boss_stage: bool, chance: int) -> String:
	if rng.randi_range(1, 100) > chance:
		return ""
	var kinds := KINDS.duplicate()
	if boss_stage:
		kinds.erase("shovel")
		kinds.erase("repair")
	return kinds[rng.randi_range(0, kinds.size() - 1)]
