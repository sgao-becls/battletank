class_name StarRules

const MAX_STARS := 4
const BULLET_SPEED := 600.0

static func parallel_count(stars: int) -> int:
	return stars + 1

static func after_death(stars: int) -> int:
	return mini(stars, 2)
