class_name EnemyHpRules

static func roll(stage: int, low: int, high: int, rng: RandomNumberGenerator) -> int:
	var mean := lerpf(0.17, 0.62, float(stage - 1) / float(LevelData.STAGE_COUNT - 1))
	return mini(high, low + int(float(high - low + 1) * pow(rng.randf(), 1.0 / mean - 1.0)))
