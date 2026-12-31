class_name LevelData

const STAGE_COUNT := 20
const VALID_CHARS := ".#@~%-EPB"

static func load_stage(stage: int) -> Dictionary:
	var s := clampi(stage, 1, STAGE_COUNT)
	var map_path := "res://levels/stage_%02d.txt" % s
	var text := FileAccess.get_file_as_string(map_path)
	var raw_lines := text.split("\n", false)
	var grid: Array[String] = []
	var enemy_spawns: Array[Vector2i] = []
	var player_spawn := Vector2i(-1, -1)
	var base_pos := Vector2i(-1, -1)
	for y in range(raw_lines.size()):
		var line := raw_lines[y].strip_edges(false, true)
		grid.append(line)
		for x in range(line.length()):
			var ch := line.substr(x, 1)
			if ch == "E":
				enemy_spawns.append(Vector2i(x, y))
			elif ch == "P":
				player_spawn = Vector2i(x, y)
			elif ch == "B":
				base_pos = Vector2i(x, y)
	var spawns_text := FileAccess.get_file_as_string("res://levels/spawns.json")
	var parsed: Variant = JSON.parse_string(spawns_text)
	var queue: Array = []
	if parsed is Dictionary and parsed.has(str(s)):
		queue = parsed[str(s)]
	return {
		"grid": grid,
		"enemy_spawns": enemy_spawns,
		"player_spawn": player_spawn,
		"base_pos": base_pos,
		"queue": queue,
	}
