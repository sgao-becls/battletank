class_name ShieldRules

const FIRST: Array[int] = [40, 30, 19, 3, 2, 1, 1, 1, 1, 1, 1]
const LAST: Array[int] = [5, 6, 7, 8, 9, 10, 11, 11, 11, 11, 11]

static func weights(stage: int) -> Array[int]:
	var s := clampi(stage, 1, 10)
	var out: Array[int] = []
	out.resize(FIRST.size())
	for i in range(FIRST.size()):
		out[i] = FIRST[i] * (10 - s) + LAST[i] * (s - 1)
	return out

static func roll(stage: int, rng: RandomNumberGenerator) -> int:
	var w := weights(stage)
	var total := 0
	for v in w:
		total += v
	var pick := rng.randi_range(1, total)
	for i in range(w.size()):
		pick -= w[i]
		if pick <= 0:
			return i
	return w.size() - 1
