class_name StarRules

const MAX_STARS := 4
const MAX_ROWS := 10
const SUPER_DAMAGE := 10
const BULLET_SPEED := 600.0

static func parallel_count(stars: int) -> int:
	return stars + 1

static func from_pickups(n: int) -> Vector2i:
	return Vector2i(mini(n, MAX_STARS), 1 + maxi(0, n - MAX_STARS))
