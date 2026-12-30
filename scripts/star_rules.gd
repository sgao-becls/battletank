class_name StarRules

const MAX_STARS := 7

static func bullet_speed(stars: int) -> float:
	return 600.0 if stars >= 1 else 360.0

static func max_groups(stars: int) -> int:
	return 2 if stars >= 2 else 1

static func can_break_steel(stars: int) -> bool:
	return stars >= 3

static func parallel_count(stars: int) -> int:
	return 1 if stars < 4 else mini(5, stars - 2)
