extends Node

var _passed := 0
var _failed := 0

func _ready() -> void:
	await _run_all()
	print("Tests finished: %d passed, %d failed" % [_passed, _failed])
	if _failed == 0:
		print("ALL TESTS PASSED")
		get_tree().quit(0)
	else:
		get_tree().quit(1)

func _run_all() -> void:
	GameState.settings_path = "user://test_settings_%d.cfg" % OS.get_process_id()
	GameState.settings = GameState.default_settings()
	test_star_rules()
	test_enemy_hp_rules()
	test_maps()
	test_spawns()
	test_game_state_args()
	test_all_resources_load()
	test_roll_rules()
	test_new_args_and_pads()
	test_speed_settings()
	test_settings_table()
	test_hit_feel_rules()
	await test_player_shield()
	await test_enemy_drops()
	await test_coop_rules()
	await test_coop_input()
	await test_boss_battle()
	await test_boss_movement()
	await test_boss_reaches_still_player()
	await test_bosses_hunt_still_player()
	await test_boss_count()
	await test_boss_group_clear()
	await test_bosses_independent()
	await test_coop_boss_combinations()
	await test_boss_step_and_respawn()
	await test_pierce()
	await test_base_hp()
	await test_enemy_hp_by_stage()
	await test_boss_rhythm()
	await test_hedgehog()
	await test_boat()
	await test_player_two_rules()
	await test_settings_effects()
	await test_settings_menu()
	await test_super_bullets()
	await test_pierce_timer()
	await test_bullet_rows()
	await test_helmet()
	await test_bombs()
	await test_bomb_keys()
	test_white_silhouette()
	await test_feel_minion_hit()
	await test_feel_minion_kill()
	await test_feel_knock_blocked()
	await test_feel_boss()
	await test_feel_bomb()
	await test_feel_super()
	await test_feel_off()
	await test_feel_levels()
	await test_feel_coop()
	await test_feel_cleanup()
	await test_feel_no_pileup()
	await test_feel_keeps_rules()
	await test_start_args()
	await test_player_hud()
	await test_page_guard()
	await test_title_menu()
	await test_battle_star_pickup_and_shield_hits()
	await test_battle_grenade_and_groups()
	await test_battle_terrain_and_ice()
	await test_battle_turn_alignment_no_overlap()
	await test_battle_full_stage_and_outcomes()
	await test_battle_items_and_pause()
	await test_battle_spawn_shields()
	test_sfx_and_mute()
	test_ui_font()
	await test_battle_real_paths()
	await test_ui_scenes()
	await test_gamepad_battle()
	await test_scene_flow()
	await test_gamepad_flow()

func check(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		printerr("FAIL: " + label)

func test_star_rules() -> void:
	check(StarRules.MAX_STARS == 4 and StarRules.BULLET_SPEED == 600.0, "T1 constants")
	for s in range(5):
		check(StarRules.parallel_count(s) == s + 1, "T1 parallel s=%d" % s)

func test_enemy_hp_rules() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 12345
	for bounds: Array in [[0, 10], [3, 20], [0, 1], [7, 7]]:
		var prev := -1.0
		for s in range(1, 41):
			var total := 0
			var seen: Dictionary = {}
			for _i in range(40000):
				var v := EnemyHpRules.roll(s, bounds[0], bounds[1], rng)
				total += v
				seen[v] = true
			check(seen.keys().min() >= bounds[0] and seen.keys().max() == bounds[1] and (s > 20 or seen.size() == bounds[1] - bounds[0] + 1), "E1 range %s s=%d" % [bounds, s])
			var mean := total / 40000.0
			if bounds[0] != bounds[1]:
				check(mean > prev, "E1 mean rises %s s=%d" % [bounds, s])
			prev = mean
			if bounds == [0, 10] and s in [1, 10, 20, 30, 40]:
				print("enemy bonus hp stage %d mean %.2f" % [s, mean])
				var old_mean: float = {1: 1.57, 10: 3.74, 20: 6.31}.get(s, mean)
				check(absf(mean - old_mean) < 0.1, "E1 stage %d mean unchanged, got %.2f" % [s, mean])

func _bfs_reach(grid: Array[String], start: Vector2i, size: int = 2, max_y: int = 24) -> Dictionary:
	var visited: Dictionary = {start: true}
	var queue: Array[Vector2i] = [start]
	var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	while not queue.is_empty():
		var cur: Vector2i = queue.pop_front()
		for d in dirs:
			var nxt := cur + d
			if nxt.x < 0 or nxt.x > 26 - size or nxt.y < 0 or nxt.y > max_y:
				continue
			if visited.has(nxt):
				continue
			var ok := true
			for dy in range(size):
				for dx in range(size):
					var ch := grid[nxt.y + dy].substr(nxt.x + dx, 1)
					if ch == "@" or ch == "~":
						ok = false
			if ok:
				visited[nxt] = true
				queue.append(nxt)
	return visited

func test_maps() -> void:
	var seen_maps: Dictionary = {}
	var seen_terrain: Dictionary = {}
	var expected_spawns: Array[Vector2i] = [Vector2i(0, 0), Vector2i(12, 0), Vector2i(24, 0)]
	var boss_cells := {5: [11], 10: [11], 15: [11], 20: [6, 16], 25: [6, 16], 30: [3, 11, 19], 35: [3, 11, 19], 40: [2, 7, 12, 17]}
	for s in range(1, 41):
		var boss_stage := s % 5 == 0
		var data := LevelData.load_stage(s)
		var grid: Array[String] = data["grid"]
		check(grid.size() == 26, "T8 rows=26 s=%d" % s)
		var key := "\n".join(grid)
		check(not seen_maps.has(key), "T8 unique map s=%d" % s)
		seen_maps[key] = true
		for y in range(grid.size()):
			check(grid[y].length() == 26, "T8 cols=26 s=%d y=%d" % [s, y])
			for x in range(grid[y].length()):
				var ch := grid[y].substr(x, 1)
				check(LevelData.VALID_CHARS.contains(ch), "T8 valid char s=%d (%d,%d)" % [s, x, y])
				if "#@~%-".contains(ch):
					seen_terrain[ch] = true
		check(data["enemy_spawns"] == ([Vector2i(0, 0), Vector2i(24, 0)] if boss_stage else expected_spawns), "T8 enemy_spawns s=%d" % s)
		check(data["player_spawn"] == Vector2i(8, 24), "T8 player_spawn s=%d" % s)
		check(data["base_pos"] == (Vector2i(-1, -1) if boss_stage else Vector2i(12, 24)), "T8 base_pos s=%d" % s)
		for pos: Vector2i in [Vector2i(0, 0), Vector2i(12, 0), Vector2i(24, 0), Vector2i(8, 24), Vector2i(12, 24), Vector2i(16, 24)]:
			if boss_stage and pos.x == 12:
				continue
			check(grid[pos.y].substr(pos.x + 1, 1) == ".", "T8 2x2 clear tr s=%d" % s)
			check(grid[pos.y + 1].substr(pos.x, 1) == ".", "T8 2x2 clear bl s=%d" % s)
			check(grid[pos.y + 1].substr(pos.x + 1, 1) == ".", "T8 2x2 clear br s=%d" % s)
		check(grid[24].substr(16, 1) == ".", "T8 2P spawn clear s=%d" % s)
		if boss_stage:
			for sp in [Vector2i(0, 0), Vector2i(24, 0)]:
				var minion_reach := _bfs_reach(grid, sp)
				check(minion_reach.has(Vector2i(8, 24)) and minion_reach.has(Vector2i(16, 24)), "B1 minions reach players s=%d" % s)
			for x: int in boss_cells[s]:
				var boss_reach := _bfs_reach(grid, Vector2i(x, 0), 4, 20)
				check(boss_reach.size() >= 290, "M1 boss space s=%d x=%d: %d" % [s, x, boss_reach.size()])
				for target: Vector2i in [Vector2i(0, 20), Vector2i(22, 20), Vector2i(8, 20), Vector2i(0, 0), Vector2i(22, 0)]:
					check(boss_reach.has(target), "B1 boss reaches %s s=%d x=%d" % [target, s, x])
			check(key.count("@") + key.count("~") <= 52, "M1 few blockers s=%d" % s)
			check(grid[0] == "E.......................E." and grid.slice(1, 4).all(func(row: String) -> bool: return row == ".".repeat(26)), "M1 top rows open s=%d" % s)
			continue
		for by in range(23, 26):
			for bx in range(11, 15):
				if bx >= 12 and bx <= 13 and by >= 24 and by <= 25:
					continue
				check(grid[by].substr(bx, 1) == "#", "T8 base brick s=%d (%d,%d)" % [s, bx, by])
		for sp in expected_spawns:
			var reach := _bfs_reach(grid, sp)
			check(reach.has(Vector2i(12, 24)), "T8 reach base s=%d from %s" % [s, str(sp)])
			check(reach.has(Vector2i(8, 24)), "T8 reach player s=%d from %s" % [s, str(sp)])
			check(reach.has(Vector2i(16, 24)), "T8 reach 2P s=%d from %s" % [s, str(sp)])
		for cx in [12, 13]:
			var has_cover := false
			for cy in range(2, 23):
				var ch := grid[cy].substr(cx, 1)
				if ch == "#" or ch == "@":
					has_cover = true
					break
			check(has_cover, "T8 center lane cover s=%d col=%d" % [s, cx])
	for t in ["#", "@", "~", "%", "-"]:
		check(seen_terrain.has(t), "T8 terrain appears: " + t)

func test_spawns() -> void:
	var expected := {
		1: [16, 4, 0, 0], 2: [14, 4, 2, 0], 3: [12, 4, 2, 2], 4: [10, 5, 3, 2], 5: [4, 3, 2, 1],
		6: [7, 5, 4, 4], 7: [5, 6, 4, 5], 8: [4, 5, 5, 6], 9: [3, 5, 5, 7], 10: [2, 3, 3, 2],
		11: [2, 4, 6, 8], 12: [2, 4, 5, 9], 13: [2, 3, 6, 9], 14: [1, 4, 6, 9], 15: [1, 3, 3, 3],
		16: [1, 4, 5, 10], 17: [1, 3, 6, 10], 18: [0, 4, 6, 10], 19: [0, 3, 6, 11], 20: [1, 2, 3, 4],
	}
	for s in range(21, 41):
		expected[s] = [0, 2, 3, 5] if s % 5 == 0 else ([0, 2, 6, 12] if s < 30 else [0, 2, 4, 14])
	for s: int in expected:
		var counts := {"basic": 0, "fast": 0, "power": 0, "armor": 0}
		var q: Array = LevelData.load_stage(s)["queue"]
		for entry: Dictionary in q:
			counts[entry["type"]] += 1
			check(not entry.has("drop"), "T9 no fixed drop s=%d" % s)
		check(q.size() == (10 if s % 5 == 0 else 20), "T9 queue size s=%d" % s)
		check(counts.values() == expected[s], "T9 types s=%d" % s)

func test_game_state_args() -> void:
	check(GameState.apply_args(PackedStringArray(["--stage=10", "--stars=4", "--enemy-hp=10"])), "T12 valid args return true")
	check(GameState.stage == 10 and GameState.stars[0] == 4 and GameState.forced_enemy_hp == 10, "T12 valid args values")
	check(GameState.apply_args(PackedStringArray(["--stage=99", "--stars=20", "--enemy-hp=50"])), "T12 clamp high")
	check(GameState.stage == 40 and GameState.stars[0] == 4 and GameState.forced_enemy_hp == 20, "T12 clamp high values")
	for row: Array in [[21, 21], [40, 40], [41, 40]]:
		check(GameState.apply_args(PackedStringArray(["--stage=%d" % row[0]])) and GameState.stage == row[1], "N7 --stage=%d" % row[0])
	check(GameState.apply_args(PackedStringArray(["--stage=0", "--stars=-3", "--enemy-hp=-2"])), "T12 clamp low")
	check(GameState.stage == 1 and GameState.stars[0] == 0 and GameState.forced_enemy_hp == 0, "T12 clamp low values")
	check(not GameState.apply_args(PackedStringArray(["--stage=abc", "--stars=1.5", "--enemy-hp=xyz"])), "T12 invalid args return false")
	check(GameState.stage == 1 and GameState.stars[0] == 0 and GameState.forced_enemy_hp == -1, "T12 invalid args keep defaults")
	GameState.apply_args(PackedStringArray(["--stage=5", "--stars=4", "--enemy-hp=8"]))
	GameState.new_game()
	check(GameState.stage == 1 and GameState.stars[0] == 0 and GameState.lives == [5, 5] and GameState.score == 0 and GameState.forced_enemy_hp == -1, "T12 new_game resets")

func test_all_resources_load() -> void:
	for dir: String in ["res://scripts", "res://scenes"]:
		var loaded_count := 0
		for file in DirAccess.get_files_at(dir):
			if file.get_extension() not in ["gd", "tscn"]:
				continue
			var res := load(dir.path_join(file))
			check(res != null and (not res is GDScript or res.can_instantiate()), "T15 load " + file)
			loaded_count += 1
		check(loaded_count >= 1, "T15 dir non-empty " + dir)

func _make_battle(stage_num: int, seed_val: int) -> Node2D:
	GameState.new_game()
	GameState.settings["hit_feel"] = 0
	GameState.stage = stage_num
	var packed: PackedScene = load("res://scenes/battle.tscn")
	var b: Node2D = packed.instantiate()
	add_child(b)
	b.rng.seed = seed_val
	return b

func _free_battle(b: Node2D) -> void:
	get_tree().paused = false
	b.queue_free()
	await get_tree().process_frame

func _clear_enemies(b: Node2D) -> void:
	b.spawn_queue.clear()
	var copy: Array = b.tanks.duplicate()
	for t in copy:
		if not t.is_player:
			b.tanks.erase(t)
			t.queue_free()

func _blast(b: Node2D) -> void:
	GameState.bombs[0] = 1
	check(b.try_bomb(0), "K1 bomb goes off")

func _add_enemy(b: Node2D, p_type: String, pos: Vector2, p_shield: int) -> Tank:
	var e := Tank.new()
	e.setup_enemy(p_type, pos, p_shield, b.rng)
	b.get_node("World/TanksLayer").add_child(e)
	b.tanks.append(e)
	return e

func test_battle_star_pickup_and_shield_hits() -> void:
	var b := _make_battle(1, 101)
	await get_tree().physics_frame
	_clear_enemies(b)

	for i in range(4):
		b.apply_item("star", 0)
		check(GameState.stars[0] == i + 1, "T1 star +1")
	check(GameState.stars[0] == 4 and StarRules.parallel_count(GameState.stars[0]) == 5, "T1 pickup 4 stars -> 5 bullets")
	b.apply_item("star", 0)
	check(GameState.stars[0] == 4 and StarRules.parallel_count(GameState.stars[0]) == 5, "T1 pickup 5th star capped at 4")

	var armor1 := _add_enemy(b, "armor", Vector2(256, 256), 1)
	b.hit_enemy(armor1)
	check(armor1.shield == 0 and armor1.hp == 4 and armor1.max_hp == 5, "T3 hit costs 1 hp")

	_clear_enemies(b)
	for y in range(26):
		for x in range(26):
			b.terrain.set_cell(x, y, ".")
	var armor5 := _add_enemy(b, "armor", Vector2(256, 128), 3)
	b.players[0].position = Vector2(256, 256)
	b.players[0].dir = Vector2i.UP
	b.clock_timer = 10.0
	GameState.stars[0] = 4
	check(b.try_fire_player(0), "T4 fire 5 parallel bullets")
	check(b.bullets.size() == 5, "T4 5 bullets spawned")
	for _f in range(15):
		await get_tree().physics_frame
	check(armor5.hp == 2, "T4 5 bullets cost 5 hp")
	await _free_battle(b)

func test_battle_grenade_and_groups() -> void:
	var b := _make_battle(1, 102)
	await get_tree().physics_frame
	_clear_enemies(b)

	var armor10 := _add_enemy(b, "armor", Vector2(256, 256), 10)
	_blast(b)
	check(not b.tanks.has(armor10), "T5 grenade destroys 10-shield armor")
	check(int(GameState.kills.get("armor", 0)) == 1, "T5 grenade counts armor kill")

	for y in range(26):
		for x in range(26):
			b.terrain.set_cell(x, y, ".")
	GameState.stars[0] = 4
	b.players[0].position = Vector2(320, 700)
	b.players[0].dir = Vector2i.UP
	check(b.try_fire_player(0), "T6 fire group 1")
	var g1_bullets: Array = b.bullets.duplicate()
	for i in range(1, g1_bullets.size()):
		var rem: Bullet = g1_bullets[i]
		b.bullets.erase(rem)
		rem.queue_free()
	check(b.player_group_count(0) == 1, "T6 1 bullet left still occupies 1 group")
	check(not b.try_fire_player(0), "T6 cannot fire while 1 bullet is left")
	b._kill_player(b.players[0])
	check(not b.try_fire_player(0), "T6 cannot fire after respawn while old bullet remains")
	var last_g1: Bullet = g1_bullets[0]
	b.bullets.erase(last_g1)
	last_g1.queue_free()
	check(b.player_group_count(0) == 0, "T6 removing last bullet frees group")
	check(b.try_fire_player(0), "T6 can fire after remnant disappears")
	await _free_battle(b)

func test_battle_terrain_and_ice() -> void:
	var b := _make_battle(1, 103)
	await get_tree().physics_frame
	_clear_enemies(b)
	for y in range(26):
		for x in range(26):
			b.terrain.set_cell(x, y, ".")

	b.terrain.set_cell(8, 8, "#")
	b.terrain.set_cell(9, 8, "#")
	b.players[0].position = Vector2(256, 320)
	b.players[0].dir = Vector2i.UP
	GameState.stars[0] = 0
	b.try_fire_player(0)
	for _f in range(15):
		await get_tree().physics_frame
	check(b.terrain.get_cell(8, 8) == "." and b.terrain.get_cell(9, 8) == ".", "T7 both brick cells destroyed by bullet")

	b.terrain.set_cell(8, 8, "@")
	b.terrain.set_cell(9, 8, "@")
	for stars in range(5):
		GameState.stars[0] = stars
		b.try_fire_player(0)
		for _f in range(15):
			await get_tree().physics_frame
		check(b.terrain.get_cell(8, 8) == "@" and b.terrain.get_cell(9, 8) == "@" and b.bullets.is_empty(), "T7 steel never breaks stars=%d" % stars)

	b.terrain.set_cell(8, 8, "~")
	b.terrain.set_cell(9, 8, "~")
	b.players[0].position = Vector2(256, 288)
	b.players[0].dir = Vector2i.UP
	GameState.stars[0] = 0
	check(not b.move_tank(b.players[0], Vector2i.UP, 1.0 / 60.0), "T7 river blocks tank")
	b.bullets.clear()
	b.try_fire_player(0)
	for _f in range(10):
		await get_tree().physics_frame
	check(b.bullets.size() == 1 and b.bullets[0].position.y < 256.0, "T7 bullet passes river")
	b.bullets[0].queue_free()
	b.bullets.clear()

	for gx in range(4, 12):
		for gy in range(4, 6):
			b.terrain.set_cell(gx, gy, "-")
	b.players[0].position = Vector2(128, 128)
	b.players[0].dir = Vector2i.RIGHT
	Input.action_press("move_right")
	for _f in range(4):
		await get_tree().physics_frame
	Input.action_release("move_right")
	var x_release: float = b.players[0].position.x
	for _f in range(10):
		await get_tree().physics_frame
	check(b.players[0].position.x > x_release, "T7 ice slides when key released")
	for _f in range(30):
		await get_tree().physics_frame
	var x_stopped: float = b.players[0].position.x
	await get_tree().physics_frame
	check(is_equal_approx(b.players[0].position.x, x_stopped), "T7 ice slide stops after 0.4s")

	b.players[0].position = Vector2(320, 480)
	b.players[0].dir = Vector2i.RIGHT
	Input.action_press("move_right")
	for _f in range(4):
		await get_tree().physics_frame
	Input.action_release("move_right")
	var x_sand: float = b.players[0].position.x
	for _f in range(10):
		await get_tree().physics_frame
	check(is_equal_approx(b.players[0].position.x, x_sand), "T7 normal ground does not slide")
	await _free_battle(b)

func test_battle_turn_alignment_no_overlap() -> void:
	var b := _make_battle(1, 104)
	await get_tree().physics_frame
	_clear_enemies(b)
	for y in range(26):
		for x in range(26):
			b.terrain.set_cell(x, y, ".")

	b.players[0].position = Vector2(128.0, 200.0)
	b.players[0].dir = Vector2i.DOWN
	var blocker := _add_enemy(b, "basic", Vector2(128.0, 132.0), 0)
	b.clock_timer = 10.0
	b.move_tank(b.players[0], Vector2i.RIGHT, 1.0 / 60.0)
	check(not b.players[0].get_rect().intersects(blocker.get_rect()), "Turn alignment does not overlap adjacent tank")
	check(is_equal_approx(b.players[0].position.y, 200.0), "Turn alignment skipped when it would hit tank")

	b.clock_timer = 0.0
	blocker.position = Vector2(320.0, 200.0)
	blocker.dir = Vector2i.DOWN
	blocker.ai_turn_timer = 0.01
	var aligned_seen := false
	for _f in range(60):
		var prev_d := blocker.dir
		await get_tree().physics_frame
		if (prev_d.x != 0) != (blocker.dir.x != 0):
			if blocker.dir.x != 0:
				aligned_seen = is_equal_approx(fposmod(blocker.position.y, 32.0), 0.0)
			else:
				aligned_seen = is_equal_approx(fposmod(blocker.position.x, 32.0), 0.0)
			break
	check(aligned_seen, "Enemy AI turn aligns to 32px grid")
	await _free_battle(b)

func test_battle_full_stage_and_outcomes() -> void:
	var b := _make_battle(1, 105)
	await get_tree().physics_frame
	GameState.stars[0] = 4
	GameState.lives[0] = 3
	var max_seen := 0
	var total_spawned := 0
	var prev_queue: int = b.spawn_queue.size()
	var full_wait := 0
	var cap_verified := false
	for _f in range(4200):
		await get_tree().physics_frame
		var cur_q: int = b.spawn_queue.size()
		if cur_q < prev_queue:
			total_spawned += prev_queue - cur_q
			prev_queue = cur_q
		var on_screen := 0
		for t in b.tanks:
			if not t.is_player:
				on_screen += 1
		max_seen = maxi(max_seen, on_screen)
		if on_screen >= 6 and cur_q > 0 and not cap_verified:
			full_wait += 1
			if full_wait >= 180:
				cap_verified = true
				check(on_screen == 6, "T10 cap holds at 6 across spawn interval")
				_blast(b)
		elif on_screen >= 6 or (cur_q == 0 and on_screen > 0):
			_blast(b)
		if b.outcome != b.Outcome.NONE:
			break
	check(cap_verified, "T10 reached 6 on-screen cap")
	check(max_seen <= 6, "T10 on-screen enemies <= 6")
	check(total_spawned == 20, "T10 total spawned == 20")
	check(b.outcome == b.Outcome.CLEAR, "T10 outcome == CLEAR")
	check(GameState.stars[0] == 4 and GameState.lives[0] == 3, "T11 clear preserves stars and lives")
	await _free_battle(b)

	var b2 := _make_battle(1, 106)
	await get_tree().physics_frame
	_clear_enemies(b2)
	GameState.stars[0] = 4
	GameState.lives[0] = 3
	b2.players[0].invincible_timer = 0.0
	b2.players[0].shield = 0
	b2._kill_player(b2.players[0])
	check(GameState.stars[0] == 4 and GameState.lives[0] == 2, "T11 death keeps 4 stars and decrements lives")
	b2.clear_delay_timer = 0.001
	b2.terrain.base_alive = false
	await get_tree().physics_frame
	check(b2.outcome == b2.Outcome.BASE_DESTROYED, "T11 same-frame clear and base-destroyed -> BASE_DESTROYED")
	await _free_battle(b2)

func test_battle_items_and_pause() -> void:
	var b := _make_battle(1, 107)
	await get_tree().physics_frame
	_clear_enemies(b)

	var flasher := _add_enemy(b, "armor", Vector2(256, 256), 2)

	var lives_before := GameState.lives[0]
	b.apply_item("life", 0)
	check(GameState.lives[0] == lives_before + 1, "T13 life +1")

	b.players[0].invincible_timer = 0.0
	b.players[0].shield = 0
	b.apply_item("helmet", 0)
	check(b.players[0].shield == 1 and b.players[0].invincible_timer == 0.0, "T13 helmet gives shield only")
	var eb := Bullet.new()
	eb.setup(false, flasher, 0, b.players[0].get_center() - Vector2(4, 4), Vector2i.DOWN, 300.0)
	b.get_node("World/BulletsLayer").add_child(eb)
	b.bullets.append(eb)
	var lives_inv := GameState.lives[0]
	await get_tree().physics_frame
	check(GameState.lives[0] == lives_inv, "T13 helmet blocks enemy bullet damage")

	b.apply_item("clock", 0)
	check(b.clock_timer >= 9.9, "T13 clock sets 10s freeze")
	var f_pos := flasher.position
	flasher.ai_fire_timer = 0.01
	for _f in range(10):
		await get_tree().physics_frame
	check(flasher.position == f_pos and b.bullets.is_empty(), "T13 clock freezes enemy move and fire")

	b.apply_item("shovel", 0)
	check(b.shovel_timer >= 14.9, "T13 shovel sets 15s timer")
	for pos in b.terrain.get_base_ring_cells():
		check(b.terrain.get_cell(pos.x, pos.y) == "@", "T13 shovel turns ring to steel")

	get_tree().paused = true
	var t_shovel: float = b.shovel_timer
	var t_clock: float = b.clock_timer
	for _f in range(10):
		await get_tree().physics_frame
	check(is_equal_approx(b.shovel_timer, t_shovel) and is_equal_approx(b.clock_timer, t_clock), "T13 timers freeze when paused")
	get_tree().paused = false

	b.shovel_timer = 0.05
	for _f in range(10):
		await get_tree().physics_frame
	for pos in b.terrain.get_base_ring_cells():
		check(b.terrain.get_cell(pos.x, pos.y) == "#", "T13 shovel expiry restores brick")
	await _free_battle(b)

func test_battle_spawn_shields() -> void:
	var b1 := _make_battle(11, 108)
	var expected_queue: Array = b1.spawn_queue.duplicate(true)
	GameState.forced_enemy_hp = 10
	await get_tree().physics_frame
	var all_ten := true
	var spawned1 := 0
	var types_ok := true
	for _f in range(2400):
		await get_tree().physics_frame
		for t in b1.tanks:
			if not t.is_player:
				if t.hp != Tank.ENEMY_STATS[t.enemy_type]["hp"] + 10:
					all_ten = false
				if spawned1 < expected_queue.size():
					if t.enemy_type != expected_queue[spawned1].get("type", ""):
						types_ok = false
				spawned1 += 1
				b1.tanks.erase(t)
				t.queue_free()
				break
		if b1.spawn_queue.is_empty():
			break
	check(spawned1 == 20 and all_ten, "T16 forced_enemy_hp=10 adds exactly 10 hp")
	check(spawned1 == 20 and types_ok, "Stage 11 spawned enemies match queue type in order")
	await _free_battle(b1)

	var b2 := _make_battle(11, 109)
	GameState.forced_enemy_hp = -1
	await get_tree().physics_frame
	var seen_bonus: Dictionary = {}
	for _f in range(2400):
		await get_tree().physics_frame
		var copy: Array = b2.tanks.duplicate()
		for t in copy:
			if not t.is_player:
				seen_bonus[t.hp - Tank.ENEMY_STATS[t.enemy_type]["hp"]] = true
				b2.tanks.erase(t)
				t.queue_free()
		if b2.spawn_queue.is_empty():
			break
	check(seen_bonus.size() > 1, "T16 forced_enemy_hp=-1 stage 10 spawns varied hp")
	await _free_battle(b2)

func test_sfx_and_mute() -> void:
	var events: Array[StringName] = [
		&"fire", &"shield_break", &"armor_hit", &"explode", &"wall_hit",
		&"pickup", &"base_destroyed", &"stage_start", &"stage_clear", &"game_over", &"victory",
		&"hit_light", &"kill_light", &"hit_boss", &"hit_super", &"kill_heavy", &"blast"
	]
	var hashes: Dictionary = {}
	for ev in events:
		check(Sfx.has_event(ev), "Sfx has event " + String(ev))
		var stream: AudioStreamWAV = Sfx.get_stream(ev)
		check(stream != null and stream.format == AudioStreamWAV.FORMAT_16_BITS and stream.mix_rate == 22050 and stream.data.size() > 0, "Sfx stream valid " + String(ev))
		if stream != null:
			hashes[hash(stream.data)] = true
		var played: int = Sfx.play_counts.get(ev, 0)
		Sfx.play(ev)
		check(Sfx.play_counts[ev] == played + 1, "Sfx counts " + String(ev))
	check(hashes.size() == events.size(), "All 17 Sfx streams are distinct")

	var was_muted := AudioServer.is_bus_mute(0)
	var ev_mute := InputEventAction.new()
	ev_mute.action = "mute"
	ev_mute.pressed = true
	Sfx._input(ev_mute)
	check(AudioServer.is_bus_mute(0) != was_muted, "M toggles Master bus mute")
	Sfx._input(ev_mute)
	check(AudioServer.is_bus_mute(0) == was_muted, "M toggles Master bus mute back")

func test_ui_scenes() -> void:
	var boot_script := load("res://scripts/boot.gd")
	check(boot_script.target_scene(false) == "res://scenes/title.tscn", "Boot without args goes to Title")
	check(boot_script.target_scene(true) == "res://scenes/stage_intro.tscn", "Boot with args goes to StageIntro")

	var b := _make_battle(1, 110)
	await get_tree().physics_frame
	check(b.next_scene_for_outcome(b.Outcome.CLEAR) == "res://scenes/stage_clear.tscn", "Battle CLEAR goes to StageClear")
	check(b.next_scene_for_outcome(b.Outcome.BASE_DESTROYED) == "res://scenes/game_over.tscn" and GameState.game_over_reason == "base_destroyed", "Battle BASE_DESTROYED goes to GameOver")
	check(b.next_scene_for_outcome(b.Outcome.NO_LIVES) == "res://scenes/game_over.tscn" and GameState.game_over_reason == "no_lives", "Battle NO_LIVES goes to GameOver")
	await _free_battle(b)

	GameState.new_game()
	GameState.stage = 1
	GameState.stars[0] = 5
	GameState.lives[0] = 4
	GameState.kills = {"basic": 3, "fast": 1}
	GameState.score = 1200
	var sc := (load("res://scenes/stage_clear.tscn") as PackedScene).instantiate()
	add_child(sc)
	await get_tree().process_frame
	check(_has_label_text(sc, "3 × 100 = 300"), "StageClear shows basic subtotal")
	check(_has_label_text(sc, "1 × 200 = 200"), "StageClear shows fast subtotal")
	check(_has_label_text(sc, "本关合计：500"), "StageClear shows stage total")
	check(_has_label_text(sc, "总分：1200"), "StageClear shows total score")
	check(sc.advance_stage_target() == "res://scenes/stage_intro.tscn", "StageClear stage 1 advances to StageIntro")
	check(GameState.stage == 2 and GameState.stars[0] == 5 and GameState.lives[0] == 4 and GameState.score == 1200, "StageClear preserves stars, lives, score")
	GameState.stage = 10
	check(sc.advance_stage_target() == "res://scenes/stage_intro.tscn" and GameState.stage == 11, "StageClear stage 10 advances to stage 11")
	GameState.stage = 20
	check(sc.advance_stage_target() == "res://scenes/stage_intro.tscn" and GameState.stage == 21, "StageClear stage 20 advances to stage 21")
	GameState.stage = 40
	check(sc.advance_stage_target() == "res://scenes/victory.tscn", "StageClear stage 40 advances to Victory")
	sc.queue_free()
	await get_tree().process_frame

	var paths := [
		"res://scenes/title.tscn",
		"res://scenes/stage_intro.tscn",
		"res://scenes/victory.tscn",
	]
	for path in paths:
		var packed: PackedScene = load(path)
		var inst := packed.instantiate()
		add_child(inst)
		await get_tree().process_frame
		if path == "res://scenes/stage_intro.tscn":
			check(GameState.kills.is_empty(), "StageIntro clears kills")
		inst.queue_free()
		await get_tree().process_frame

	GameState.game_over_reason = "base_destroyed"
	var go1 := (load("res://scenes/game_over.tscn") as PackedScene).instantiate()
	add_child(go1)
	await get_tree().process_frame
	check(_has_label_text(go1, "基地被毁"), "GameOver shows base_destroyed reason")
	go1.queue_free()
	await get_tree().process_frame

	GameState.game_over_reason = "no_lives"
	var go2 := (load("res://scenes/game_over.tscn") as PackedScene).instantiate()
	add_child(go2)
	await get_tree().process_frame
	check(_has_label_text(go2, "生命耗尽"), "GameOver shows no_lives reason")
	check(go2.restart_button.has_focus(), "GameOver initial focus on restart_button")
	_send_key(KEY_RIGHT, true, true)
	await get_tree().process_frame
	check(go2.restart_button.has_focus(), "GameOver ignores echo KEY_RIGHT")
	_send_key(KEY_RIGHT, true, false)
	await get_tree().process_frame
	_send_key(KEY_RIGHT, false, false)
	await get_tree().process_frame
	check(go2.title_button.has_focus(), "GameOver moves focus on non-echo KEY_RIGHT")
	go2.queue_free()
	await get_tree().process_frame

func _has_label_text(node: Node, needle: String) -> bool:
	if node is Label and (node as Label).text.find(needle) != -1:
		return true
	for c in node.get_children():
		if _has_label_text(c, needle):
			return true
	return false

func _send_key(keycode: Key, pressed: bool, echo: bool = false) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = keycode
	ev.keycode = keycode
	ev.pressed = pressed
	ev.echo = echo
	Input.parse_input_event(ev)

func test_ui_font() -> void:
	var f1 := GameState.ui_font()
	var f2 := GameState.ui_font()
	check(f1 != null and f1 == f2, "UI font is cached singleton")
	check(f1.get_string_size("开始游戏", HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x > 0.0, "UI font renders Chinese text")
	check(f1.get_string_size("STAGE 10", HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x > 0.0, "UI font renders Latin/digit text")

func test_battle_real_paths() -> void:
	var b := _make_battle(1, 201)
	await get_tree().physics_frame
	_clear_enemies(b)
	for y in range(26):
		for x in range(26):
			if not (x >= 11 and x <= 14 and y >= 23 and y <= 25):
				b.terrain.set_cell(x, y, ".")

	var shooter := _add_enemy(b, "basic", Vector2(256, 64), 0)
	b.players[0].position = Vector2(256, 192)
	b.players[0].invincible_timer = 0.0
	b.players[0].shield = 0
	GameState.lives[0] = 3
	GameState.stars[0] = 4
	var eb1 := Bullet.new()
	eb1.setup(false, shooter, 0, Vector2(284, 176), Vector2i.DOWN, 300.0)
	b.get_node("World/BulletsLayer").add_child(eb1)
	b.bullets.append(eb1)
	for _f in range(10):
		await get_tree().physics_frame
		if GameState.lives[0] == 2:
			break
	check(GameState.lives[0] == 2 and GameState.stars[0] == 4 and b.players[0].invincible_timer > 0.0, "Real enemy bullet kills player, keeps stars, respawns with invincibility")

	GameState.lives[0] = 1
	b.players[0].position = Vector2(256, 192)
	b.players[0].invincible_timer = 0.0
	b.players[0].shield = 0
	var eb2 := Bullet.new()
	eb2.setup(false, shooter, 0, Vector2(284, 176), Vector2i.DOWN, 300.0)
	b.get_node("World/BulletsLayer").add_child(eb2)
	b.bullets.append(eb2)
	for _f in range(15):
		await get_tree().physics_frame
		if b.outcome != b.Outcome.NONE:
			break
	check(b.outcome == b.Outcome.NO_LIVES, "Real enemy bullet on last life -> NO_LIVES")
	await _free_battle(b)

	var b_base := _make_battle(1, 202)
	await get_tree().physics_frame
	_clear_enemies(b_base)
	GameState.base_hp = 1
	b_base.terrain.set_cell(12, 23, ".")
	b_base.terrain.set_cell(13, 23, ".")
	var eb3 := Bullet.new()
	eb3.setup(false, null, 0, Vector2(12 * 32 + 28, 22 * 32), Vector2i.DOWN, 300.0)
	b_base.get_node("World/BulletsLayer").add_child(eb3)
	b_base.bullets.append(eb3)
	for _f in range(30):
		await get_tree().physics_frame
		if b_base.outcome != b_base.Outcome.NONE:
			break
	check(b_base.outcome == b_base.Outcome.BASE_DESTROYED, "Real bullet hits base -> BASE_DESTROYED")
	await _free_battle(b_base)

	var b_act := _make_battle(1, 203)
	await get_tree().physics_frame
	_clear_enemies(b_act)
	for y in range(26):
		for x in range(26):
			b_act.terrain.set_cell(x, y, ".")

	GameState.stars[0] = 0
	b_act.players[0].position = Vector2(256, 256)
	var it := Item.new()
	it.setup("star", Vector2(320, 256))
	b_act.get_node("World/ItemsLayer").add_child(it)
	b_act.items.append(it)
	_send_key(KEY_D, true)
	for _f in range(20):
		await get_tree().physics_frame
		if b_act.items.is_empty():
			break
	_send_key(KEY_D, false)
	await get_tree().physics_frame
	check(b_act.items.is_empty() and GameState.stars[0] == 1, "Player moving onto item picks it up and applies effect")

	var pb := Bullet.new()
	pb.setup(true, b_act.players[0], 1, Vector2(128, 256), Vector2i.RIGHT, 300.0)
	b_act.get_node("World/BulletsLayer").add_child(pb)
	b_act.bullets.append(pb)
	var eb4 := Bullet.new()
	eb4.setup(false, null, 0, Vector2(160, 256), Vector2i.LEFT, 300.0)
	b_act.get_node("World/BulletsLayer").add_child(eb4)
	b_act.bullets.append(eb4)
	for _f in range(15):
		await get_tree().physics_frame
		if b_act.bullets.is_empty():
			break
	check(b_act.bullets.is_empty(), "Player bullet and enemy bullet cancel each other")

	var e_fire := _add_enemy(b_act, "basic", Vector2(512, 128), 0)
	e_fire.dir = Vector2i.DOWN
	e_fire.ai_fire_timer = 0.01
	b_act.clock_timer = 0.0
	var enemy_fired := false
	for _f in range(15):
		await get_tree().physics_frame
		for blt in b_act.bullets:
			if not blt.is_player:
				enemy_fired = true
				break
		if enemy_fired:
			break
	check(enemy_fired, "Enemy fires when clock is inactive")
	_clear_enemies(b_act)
	for blt in b_act.bullets:
		if is_instance_valid(blt):
			blt.queue_free()
	b_act.bullets.clear()

	b_act.terrain.set_cell(10, 8, "#")
	b_act.terrain.set_cell(10, 9, "#")
	b_act.players[0].position = Vector2(8 * 32, 8 * 32)
	_send_key(KEY_D, true)
	for _f in range(10):
		await get_tree().physics_frame
	_send_key(KEY_D, false)
	await get_tree().physics_frame
	check(is_equal_approx(b_act.players[0].position.x, 8 * 32), "Brick wall blocks tank")

	b_act.terrain.set_cell(10, 8, "@")
	b_act.terrain.set_cell(10, 9, "@")
	b_act.players[0].position = Vector2(8 * 32, 8 * 32)
	_send_key(KEY_D, true)
	for _f in range(10):
		await get_tree().physics_frame
	_send_key(KEY_D, false)
	await get_tree().physics_frame
	check(is_equal_approx(b_act.players[0].position.x, 8 * 32), "Steel wall blocks tank")

	b_act.terrain.set_cell(10, 8, ".")
	b_act.terrain.set_cell(10, 9, ".")
	_send_key(KEY_D, true)
	for _f in range(10):
		await get_tree().physics_frame
	_send_key(KEY_D, false)
	await get_tree().physics_frame
	check(b_act.players[0].position.x > 8 * 32, "Clear path allows tank movement")

	var key_dirs := [
		[KEY_W, Vector2i.UP, "W"],
		[KEY_S, Vector2i.DOWN, "S"],
		[KEY_A, Vector2i.LEFT, "A"],
		[KEY_D, Vector2i.RIGHT, "D"],
		[KEY_UP, Vector2i.UP, "UP"],
		[KEY_DOWN, Vector2i.DOWN, "DOWN"],
		[KEY_LEFT, Vector2i.LEFT, "LEFT"],
		[KEY_RIGHT, Vector2i.RIGHT, "RIGHT"],
	]
	for row in key_dirs:
		b_act.players[0].position = Vector2(320, 320)
		var start_p: Vector2 = b_act.players[0].position
		_send_key(row[0], true)
		for _f in range(5):
			await get_tree().physics_frame
		_send_key(row[0], false)
		await get_tree().physics_frame
		var delta_p: Vector2 = b_act.players[0].position - start_p
		var d: Vector2i = row[1]
		check(delta_p.x * d.x + delta_p.y * d.y > 0.0, "Real key %s moves player" % row[2])

	b_act.players[0].position = Vector2(320, 320)
	_send_key(KEY_K, true)
	await get_tree().physics_frame
	_send_key(KEY_K, false)
	await get_tree().physics_frame
	var player_fired := false
	for blt in b_act.bullets:
		if blt.is_player:
			player_fired = true
			break
	check(player_fired, "Real key K fires player bullet")

	for pk in [KEY_P, KEY_ESCAPE]:
		_send_key(pk, true)
		await get_tree().process_frame
		_send_key(pk, false)
		await get_tree().process_frame
		check(get_tree().paused and b_act.get_node("PauseOverlay").visible, "Real key %d pauses game" % pk)
		_send_key(pk, true)
		await get_tree().process_frame
		_send_key(pk, false)
		await get_tree().process_frame
		check(not get_tree().paused and not b_act.get_node("PauseOverlay").visible, "Real key %d resumes game" % pk)

	check(b_act.get_node("World/ItemsLayer").get_index() < b_act.get_node("World/TanksLayer").get_index(), "ItemsLayer is before TanksLayer")
	b_act.items.clear()
	for c in b_act.get_node("World/ItemsLayer").get_children():
		c.queue_free()
	var e_open := _add_enemy(b_act, "basic", Vector2(128, 128), 0)
	_force_drop(b_act, e_open)
	check(b_act.items.size() == 1 and b_act.items[0].z_index == 0, "Item dropped on open ground has z_index 0")
	b_act.terrain.set_cell(10, 10, "%")
	var e_bush := _add_enemy(b_act, "basic", Vector2(10 * 32, 10 * 32), 0)
	_force_drop(b_act, e_bush)
	check(b_act.items.size() == 2 and b_act.items[1].z_index == 0, "Item dropped on bush has z_index 0")
	b_act.terrain.set_cell(10, 10, ".")
	for c in b_act.items:
		if is_instance_valid(c):
			c.queue_free()
	b_act.items.clear()

	b_act.players[0].position = Vector2(320, 320)
	_send_key(KEY_W, true)
	for _f in range(2):
		await get_tree().physics_frame
	_send_key(KEY_D, true)
	for _f in range(2):
		await get_tree().physics_frame
	check(b_act.players[0].dir == Vector2i.RIGHT, "Last pressed direction overrides held direction")
	_send_key(KEY_D, false)
	_send_key(KEY_W, false)
	for _f in range(2):
		await get_tree().physics_frame

	b_act.players[0].position = Vector2(320, 320)
	_send_key(KEY_D, true)
	for _f in range(2):
		await get_tree().physics_frame
	_send_key(KEY_W, true)
	_send_key(KEY_UP, true)
	for _f in range(2):
		await get_tree().physics_frame
	_send_key(KEY_W, false)
	for _f in range(2):
		await get_tree().physics_frame
	check(b_act.players[0].dir == Vector2i.UP, "Releasing one of two same-direction keys keeps direction")
	_send_key(KEY_UP, false)
	for _f in range(2):
		await get_tree().physics_frame
	check(b_act.players[0].dir == Vector2i.RIGHT, "Releasing both same-direction keys falls back to held direction")
	_send_key(KEY_D, false)
	for _f in range(2):
		await get_tree().physics_frame

	b_act.players[0].position = Vector2(0, 320)
	_send_key(KEY_A, true)
	for _f in range(10):
		await get_tree().physics_frame
	_send_key(KEY_A, false)
	await get_tree().physics_frame
	check(b_act.players[0].position.x >= 0.0, "Tank cannot move past left boundary")

	for blt in b_act.bullets:
		if is_instance_valid(blt):
			blt.queue_free()
	b_act.bullets.clear()
	var ob := Bullet.new()
	ob.setup(true, b_act.players[0], 99, Vector2(16, 320), Vector2i.LEFT, 360.0)
	b_act.get_node("World/BulletsLayer").add_child(ob)
	b_act.bullets.append(ob)
	for _f in range(15):
		await get_tree().physics_frame
		if b_act.bullets.is_empty():
			break
	check(b_act.bullets.is_empty(), "Bullet leaving playfield is removed")

	GameState.stars[0] = 2
	b_act.players[0].position = Vector2(320, 320)
	_send_key(KEY_K, true)
	for _f in range(6):
		await get_tree().physics_frame
	_send_key(KEY_K, false)
	await get_tree().physics_frame
	check(b_act.player_group_count(0) == 1, "Holding K fires only one group")
	for blt in b_act.bullets:
		if is_instance_valid(blt):
			blt.queue_free()
	b_act.bullets.clear()

	GameState.score = 0
	var e_score := _add_enemy(b_act, "fast", Vector2(448, 128), 0)
	b_act.hit_enemy(e_score)
	check(GameState.score == 200, "Destroying enemy adds its score value")

	for c in b_act.items:
		c.queue_free()
	b_act.items.clear()

	GameState.lives[0] = 3
	b_act.players[0].position = Vector2(320, 320)
	b_act.players[0].invincible_timer = 0.05
	b_act.players[0].shield = 0
	for _f in range(10):
		await get_tree().physics_frame
	check(b_act.players[0].invincible_timer <= 0.0, "Player invincibility expires over physics frames")
	var eb_kill := Bullet.new()
	eb_kill.setup(false, null, 0, b_act.players[0].get_center(), Vector2i.DOWN, 360.0)
	b_act.get_node("World/BulletsLayer").add_child(eb_kill)
	b_act.bullets.append(eb_kill)
	for _f in range(3):
		await get_tree().physics_frame
	check(GameState.lives[0] == 2, "Player dies to enemy bullet after invincibility expires")

	_clear_enemies(b_act)
	b_act.clock_timer = 0.05
	var e_clk := _add_enemy(b_act, "basic", Vector2(320, 192), 0)
	e_clk.dir = Vector2i.RIGHT
	e_clk.ai_turn_timer = 10.0
	e_clk.ai_fire_timer = 10.0
	var clk_start := e_clk.position
	for _f in range(15):
		await get_tree().physics_frame
	check(b_act.clock_timer <= 0.0 and e_clk.position != clk_start, "Enemy resumes moving after clock expires")

	_clear_enemies(b_act)
	for blt in b_act.bullets:
		if is_instance_valid(blt):
			blt.queue_free()
	b_act.bullets.clear()
	var e_lim := _add_enemy(b_act, "basic", Vector2(320, 192), 0)
	e_lim.dir = Vector2i.DOWN
	e_lim.ai_turn_timer = 10.0
	e_lim.ai_fire_timer = 0.0
	var eb_exist := Bullet.new()
	eb_exist.setup(false, e_lim, 0, Vector2(320, 320), Vector2i.DOWN, 1.0)
	b_act.get_node("World/BulletsLayer").add_child(eb_exist)
	b_act.bullets.append(eb_exist)
	for _f in range(3):
		await get_tree().physics_frame
	check(b_act.bullets.size() == 1, "Enemy does not fire second bullet while one is active")
	_clear_enemies(b_act)
	for blt in b_act.bullets:
		if is_instance_valid(blt):
			blt.queue_free()
	b_act.bullets.clear()

	b_act.terrain.set_cell(12, 23, ".")
	b_act.terrain.set_cell(13, 23, ".")
	b_act.players[0].position = Vector2(12 * 32, 22 * 32)
	_send_key(KEY_S, true)
	for _f in range(10):
		await get_tree().physics_frame
	_send_key(KEY_S, false)
	await get_tree().physics_frame
	check(b_act.players[0].position.y <= 22 * 32 + 0.1, "Tank cannot pass through base")

	b_act.terrain.set_cell(10, 10, "@")
	b_act.terrain.set_cell(10, 9, "@")
	var pb_steel := Bullet.new()
	pb_steel.setup(true, b_act.players[0], 77, Vector2(10 * 32 + 16, 11 * 32 + 8), Vector2i.UP, 360.0)
	b_act.get_node("World/BulletsLayer").add_child(pb_steel)
	b_act.bullets.append(pb_steel)
	for _f in range(15):
		await get_tree().physics_frame
	check(b_act.terrain.get_cell(10, 10) == "@" and b_act.bullets.is_empty(), "Bullet stops at steel wall")
	b_act.terrain.set_cell(10, 9, ".")
	b_act.terrain.set_cell(10, 10, ".")

	_clear_enemies(b_act)
	b_act.spawn_queue = [{"type": "basic", "item": ""}, {"type": "fast", "item": ""}, {"type": "power", "item": ""}]
	_add_enemy(b_act, "basic", Vector2(128, 128), 0)
	_add_enemy(b_act, "basic", Vector2(256, 128), 0)
	await get_tree().physics_frame
	check(b_act.hud._enemies_val.text == "5", "HUD remaining enemies equals queued plus active")

	_clear_enemies(b_act)
	b_act.spawn_queue.clear()
	b_act.clock_timer = 99999.0
	for ch in ["#", "@", "~"]:
		for d in [Vector2i.RIGHT, Vector2i.DOWN]:
			for off in [0.0005, 0.0105]:
				for gy in range(26):
					for gx in range(26):
						b_act.terrain.set_cell(gx, gy, ".")
				for i in range(4, 22):
					for w in range(2):
						if d.x != 0:
							b_act.terrain.set_cell(12 + w, i, ch)
						else:
							b_act.terrain.set_cell(i, 12 + w, ch)
				var edge: float = 320.0 + (off - 160.0 / 60.0)
				b_act.players[0].position = Vector2(edge, 320) if d.x != 0 else Vector2(320, edge)
				b_act.players[0].dir = d
				for _f in range(60):
					b_act.move_tank(b_act.players[0], d, 1.0 / 60.0)
				var coord: float = b_act.players[0].position.x if d.x != 0 else b_act.players[0].position.y
				check(coord <= 320.02, "Tank stopped before %s moving %s offset=%.4f" % [ch, str(d), off])

	for gy in range(26):
		for gx in range(26):
			b_act.terrain.set_cell(gx, gy, ".")
	for gy in range(26):
		if gy < 6 or gy > 7:
			b_act.terrain.set_cell(14, gy, "@")
	b_act.players[0].position = Vector2(320, 204)
	b_act.players[0].dir = Vector2i.UP
	var e_blk := _add_enemy(b_act, "basic", Vector2(320, 136), 0)
	_send_key(KEY_D, true)
	await get_tree().physics_frame
	await get_tree().physics_frame
	e_blk.position = Vector2(0, 0)
	for _f in range(120):
		await get_tree().physics_frame
	_send_key(KEY_D, false)
	await get_tree().physics_frame
	check(is_equal_approx(b_act.players[0].position.y, 192.0) and b_act.players[0].position.x > 14 * 32, "Blocked turn alignment retries and enters corridor")

	b_act.apply_item("shovel", 0)
	b_act.shovel_timer = 4.0
	var flash_above_3 := false
	for _f in range(30):
		await get_tree().physics_frame
		if b_act.terrain.shovel_flash_brick:
			flash_above_3 = true
	check(not flash_above_3, "Shovel does not flash brick while timer > 3s")
	b_act.shovel_timer = 2.9
	var saw_true := false
	var saw_false := false
	for _f in range(60):
		await get_tree().physics_frame
		if b_act.terrain.shovel_flash_brick:
			saw_true = true
		else:
			saw_false = true
	check(saw_true and saw_false, "Shovel flashes brick true and false while timer <= 3s")

	await _free_battle(b_act)

func _wait_scene(scene_name: String) -> Node:
	for _f in range(600):
		await get_tree().process_frame
		var c := get_tree().current_scene
		if c != null and c.scene_file_path == "res://scenes/%s.tscn" % scene_name:
			await get_tree().process_frame
			check(true, "flow reaches " + scene_name)
			return c
	check(false, "flow reaches " + scene_name)
	return null

func _press_enter() -> void:
	_send_key(KEY_ENTER, true)
	await get_tree().process_frame
	_send_key(KEY_ENTER, false)

func test_scene_flow() -> void:
	get_tree().current_scene = null
	get_tree().change_scene_to_file("res://scenes/boot.tscn")
	if await _wait_scene("title") == null:
		return
	await _press_enter()
	if await _wait_scene("stage_intro") == null:
		return
	var b := await _wait_scene("battle")
	if b == null:
		return
	b.spawn_queue.clear()
	_clear_enemies(b)
	if await _wait_scene("stage_clear") == null:
		return
	await _frames(35)
	await _press_enter()
	if await _wait_scene("stage_intro") == null:
		return
	b = await _wait_scene("battle")
	if b == null:
		return
	GameState.lives[0] = 0
	if await _wait_scene("game_over") == null:
		return
	await _frames(35)
	await _press_enter()
	if await _wait_scene("stage_intro") == null:
		return
	check(GameState.stage == 1 and GameState.lives[0] == 5, "restart resets state")
	b = await _wait_scene("battle")
	if b == null:
		return
	GameState.stage = 40
	b.spawn_queue.clear()
	_clear_enemies(b)
	if await _wait_scene("stage_clear") == null:
		return
	await _frames(35)
	await _press_enter()
	if await _wait_scene("victory") == null:
		return
	await _frames(35)
	await _press_enter()
	await _wait_scene("stage_intro")

func _send_joy_button(button: JoyButton, pressed: bool) -> void:
	var ev := InputEventJoypadButton.new()
	ev.button_index = button
	ev.pressed = pressed
	Input.parse_input_event(ev)

func _send_stick(x: float, y: float) -> void:
	for pair: Array in [[JOY_AXIS_LEFT_X, x], [JOY_AXIS_LEFT_Y, y]]:
		var ev := InputEventJoypadMotion.new()
		ev.axis = pair[0]
		ev.axis_value = pair[1]
		Input.parse_input_event(ev)

func _tap_joy(button: JoyButton) -> void:
	_send_joy_button(button, true)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_send_joy_button(button, false)
	await get_tree().physics_frame
	await get_tree().physics_frame

func _frames(n: int) -> void:
	for _f in range(n):
		await get_tree().physics_frame

func test_gamepad_battle() -> void:
	var b := _make_battle(1, 301)
	await _frames(1)
	_clear_enemies(b)
	b.spawn_queue = [{"type": "basic"}]
	b.spawn_timer = 99999.0
	for y in range(26):
		for x in range(26):
			b.terrain.set_cell(x, y, ".")
	var home := Vector2(320, 320)

	var rows := [
		[JOY_BUTTON_DPAD_UP, Vector2i.UP], [JOY_BUTTON_DPAD_DOWN, Vector2i.DOWN],
		[JOY_BUTTON_DPAD_LEFT, Vector2i.LEFT], [JOY_BUTTON_DPAD_RIGHT, Vector2i.RIGHT],
	]
	for row: Array in rows:
		var d: Vector2i = row[1]
		for use_stick: bool in [false, true]:
			b.players[0].position = home
			if use_stick:
				_send_stick(d.x, d.y)
			else:
				_send_joy_button(row[0], true)
			await _frames(5)
			var moved: Vector2 = b.players[0].position - home
			check(b.players[0].dir == d and moved.dot(Vector2(d)) > 0.0 and is_zero_approx(moved.dot(Vector2(d.y, d.x))), "G1 move %s stick=%s" % [d, use_stick])
			if use_stick:
				_send_stick(0.0, 0.0)
			else:
				_send_joy_button(row[0], false)
			await _frames(2)
			var stop: Vector2 = b.players[0].position
			await _frames(5)
			check(b.players[0].position == stop, "G1 stops %s stick=%s" % [d, use_stick])

	b.players[0].position = home
	for v: Vector2 in [Vector2(0.3, 0.0), Vector2(0.0, -0.45), Vector2(0.3, 0.3), Vector2(-0.45, 0.1)]:
		_send_stick(v.x, v.y)
		await _frames(3)
	check(b.players[0].position == home, "G2 stick inside deadzone does not move")

	_send_stick(0.55, 0.0)
	await _frames(5)
	check(b.players[0].position.x > home.x, "G2 stick at 0.55 moves")
	_send_stick(0.3, 0.0)
	await _frames(2)
	var released: Vector2 = b.players[0].position
	await _frames(5)
	check(b.players[0].position == released, "G2 stick back inside deadzone stops")
	_send_stick(0.0, 0.0)
	await _frames(2)

	_send_stick(0.75, 0.6)
	await _frames(3)
	var turned := false
	for i in range(30):
		var s := 0.05 if i % 2 == 0 else -0.05
		_send_stick(0.7 - s, 0.7 + s)
		await _frames(1)
		turned = turned or b.players[0].dir != Vector2i.RIGHT
	check(not turned, "G3 diagonal jitter keeps direction")
	_send_stick(0.2, 0.9)
	await _frames(3)
	check(b.players[0].dir == Vector2i.DOWN, "G3 clear axis change turns")

	_send_key(KEY_A, true)
	await _frames(3)
	_send_stick(0.21, 0.91)
	await _frames(3)
	check(b.players[0].dir == Vector2i.LEFT, "G4 key pressed after stick wins despite stick jitter")
	_send_key(KEY_A, false)
	await _frames(3)
	check(b.players[0].dir == Vector2i.DOWN, "G4 releasing key falls back to stick")
	_send_joy_button(JOY_BUTTON_DPAD_UP, true)
	await _frames(3)
	check(b.players[0].dir == Vector2i.UP, "G4 dpad pressed after stick wins")
	_send_joy_button(JOY_BUTTON_DPAD_UP, false)
	await _frames(3)
	check(b.players[0].dir == Vector2i.DOWN, "G4 releasing dpad falls back to stick")
	_send_stick(0.0, 0.0)
	await _frames(3)

	_send_key(KEY_A, true)
	await _frames(3)
	_send_stick(0.0, 0.9)
	await _frames(3)
	check(b.players[0].dir == Vector2i.DOWN, "G4 stick pushed after key wins")
	_send_key(KEY_A, false)
	_send_stick(0.0, 0.0)
	await _frames(3)

	_send_stick(0.0, 0.52)
	await _frames(3)
	_send_key(KEY_A, true)
	await _frames(3)
	_send_stick(0.0, 0.49)
	await _frames(3)
	_send_stick(0.0, 0.52)
	await _frames(3)
	check(b.players[0].dir == Vector2i.LEFT, "G4 stick deadzone boundary jitter does not steal from key")
	_send_key(KEY_A, false)
	_send_stick(0.0, 0.0)
	await _frames(3)

	GameState.stars[0] = 4
	b.players[0].position = home
	b.players[0].dir = Vector2i.UP
	await _tap_joy(JOY_BUTTON_A)
	check(b.bullets.size() == 5 and b.player_group_count(0) == 1, "G5 A fires one 5-bullet group")
	await _tap_joy(JOY_BUTTON_A)
	check(b.bullets.size() == 5, "G5 A cannot fire a second group")

	await _tap_joy(JOY_BUTTON_START)
	check(get_tree().paused and b.get_node("PauseOverlay").visible, "G6 Start pauses")
	var muted := AudioServer.is_bus_mute(0)
	await _tap_joy(JOY_BUTTON_BACK)
	check(AudioServer.is_bus_mute(0) != muted, "G7 Back toggles mute while paused")
	await _tap_joy(JOY_BUTTON_BACK)
	check(AudioServer.is_bus_mute(0) == muted, "G7 Back toggles mute back")
	_send_key(KEY_M, true)
	await _frames(2)
	_send_key(KEY_M, false)
	await _frames(2)
	check(AudioServer.is_bus_mute(0) != muted, "G7 KEY_M toggles mute")
	_send_key(KEY_M, true)
	await _frames(2)
	_send_key(KEY_M, false)
	await _frames(2)
	check(AudioServer.is_bus_mute(0) == muted, "G7 KEY_M toggles mute back")
	await _tap_joy(JOY_BUTTON_START)
	check(not get_tree().paused and not b.get_node("PauseOverlay").visible, "G6 Start resumes")
	await _free_battle(b)

func _check_guard_mute(page: String) -> void:
	var muted := AudioServer.is_bus_mute(0)
	await _tap_joy(JOY_BUTTON_BACK)
	check(AudioServer.is_bus_mute(0) != muted, "G9 %s guard lets Back toggle mute" % page)
	AudioServer.set_bus_mute(0, muted)

func test_gamepad_flow() -> void:
	for key: Key in [KEY_SPACE, KEY_KP_ENTER]:
		get_tree().change_scene_to_file("res://scenes/title.tscn")
		if await _wait_scene("title") == null:
			return
		_send_key(key, true)
		await _frames(2)
		_send_key(key, false)
		await _frames(2)
		if await _wait_scene("stage_intro") == null:
			return
	for button: JoyButton in [JOY_BUTTON_A, JOY_BUTTON_START]:
		get_tree().change_scene_to_file("res://scenes/title.tscn")
		if await _wait_scene("title") == null:
			return
		await _tap_joy(button)
		if await _wait_scene("stage_intro") == null:
			return
		var b := await _wait_scene("battle")
		if b == null:
			return
		check(not get_tree().paused and b.bullets.is_empty(), "G8 confirm does not leak into battle")
		GameState.score = 500
		GameState.lives[0] = 0
		var over := await _wait_scene("game_over")
		if over == null:
			return
		await _check_guard_mute("GameOver")
		_send_stick(1.0, 0.0)
		await _frames(2)
		_send_stick(0.0, 0.0)
		await _frames(1)
		check(over.restart_button.has_focus(), "G9 GameOver stick right during guard keeps focus")
		await _tap_joy(JOY_BUTTON_DPAD_RIGHT)
		check(over.restart_button.has_focus(), "G9 GameOver dpad right during guard keeps focus")
		await _tap_joy(button)
		await _frames(3)
		check(get_tree().current_scene == over, "G9 GameOver ignores gamepad confirm right after battle")
		await _frames(6)
		await _tap_joy(button)
		await _frames(3)
		check(get_tree().current_scene == over, "G9 GameOver ignores gamepad confirm at 0.4s")
		await _frames(20)
		await _tap_joy(JOY_BUTTON_DPAD_RIGHT)
		check(over.title_button.has_focus(), "G9 GameOver dpad right after guard moves focus to title")
		await _tap_joy(JOY_BUTTON_DPAD_LEFT)
		await _tap_joy(button)
		if await _wait_scene("stage_intro") == null:
			return
		check(GameState.stage == 1 and GameState.lives[0] == 5 and GameState.score == 0, "G8 restart resets state")
		b = await _wait_scene("battle")
		if b == null:
			return
		check(not get_tree().paused and b.bullets.is_empty(), "G8 restart battle has no pause or bullets")
		GameState.stage = 40
		b.spawn_queue.clear()
		_clear_enemies(b)
		var clear := await _wait_scene("stage_clear")
		if clear == null:
			return
		await _check_guard_mute("StageClear")
		await _tap_joy(button)
		await _frames(3)
		check(get_tree().current_scene == clear, "G9 StageClear ignores gamepad confirm right after battle")
		await _frames(13)
		await _tap_joy(button)
		await _frames(3)
		check(get_tree().current_scene == clear, "G9 StageClear ignores gamepad confirm at 0.4s")
		await _frames(20)
		GameState.score = 1234
		await _tap_joy(button)
		var victory := await _wait_scene("victory")
		if victory == null:
			return
		await _check_guard_mute("Victory")
		await _tap_joy(button)
		await _frames(3)
		check(get_tree().current_scene == victory and GameState.score == 1234, "G9 Victory ignores gamepad confirm right after stage_clear")
		await _frames(13)
		await _tap_joy(button)
		await _frames(3)
		check(get_tree().current_scene == victory, "G9 Victory ignores gamepad confirm at 0.4s")
		await _frames(40)
		await _tap_joy(button)
		if await _wait_scene("stage_intro") == null:
			return
		check(GameState.stage == 1 and GameState.score == 0, "G8 victory restart resets state")

func _force_drop(b: Node2D, enemy: Tank) -> void:
	var before: int = b.items.size()
	while b.items.size() == before:
		b._maybe_drop_item(enemy)
	b._destroy_enemy(enemy)
	while b.items.size() > before + 1:
		b.items.pop_back().queue_free()

func _make_coop(stage_num: int, seed_val: int) -> Node2D:
	GameState.players = 2
	var b := _make_battle(stage_num, seed_val)
	return b

func _free_coop(b: Node2D) -> void:
	await _free_battle(b)
	GameState.players = 1

func _open_field(b: Node2D) -> void:
	_clear_enemies(b)
	for y in range(26):
		for x in range(26):
			b.terrain.set_cell(x, y, ".")

func _enemy_bullet(b: Node2D, pos: Vector2) -> void:
	var eb := Bullet.new()
	eb.setup(false, null, 0, pos, Vector2i.DOWN, 1.0)
	b.get_node("World/BulletsLayer").add_child(eb)
	b.bullets.append(eb)

func test_roll_rules() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for boss_stage: bool in [false, true]:
		var counts: Dictionary = {}
		for _i in range(60000):
			var kind := DropRules.roll(rng, boss_stage, 40)
			counts[kind] = int(counts.get(kind, 0)) + 1
		var expected := ["star", "helmet", "grenade", "clock", "life", "pierce", "hedgehog", "boat", "super"]
		if not boss_stage:
			expected.append_array(["shovel", "repair"])
		var kinds := expected.size()
		check(counts.size() == kinds + 1 and counts.has_all(expected), "D1 drop kinds boss=%s" % boss_stage)
		check(absf(counts[""] / 60000.0 - 0.6) < 0.01, "D1 40%% drop chance boss=%s" % boss_stage)
		for kind: String in counts:
			if kind != "":
				check(absf(counts[kind] / 60000.0 - 0.4 / kinds) < 0.01, "D1 equal chance %s boss=%s" % [kind, boss_stage])
	var volleys := [0, 0, 0, 0, 0]
	for _i in range(60000):
		volleys[BossRules.roll_barrel_count(rng)] += 1
	for row: Array in [[1, 0.0], [2, 0.87], [3, 0.1], [4, 0.03]]:
		check(absf(volleys[row[0]] / 60000.0 - row[1]) < 0.01, "B2 volley chance %d" % row[0])

func test_new_args_and_pads() -> void:
	check(GameState.apply_args(PackedStringArray(["--stage=5", "--players=2", "--boss-hp=20"])), "A1 args accepted")
	check(GameState.stage == 5 and GameState.players == 2 and GameState.forced_boss_hp == 20, "A1 args values")
	GameState.new_game()
	check(GameState.players == 2 and GameState.forced_boss_hp == -1, "A1 restart keeps mode, clears boss hp")
	check(GameState.apply_args(PackedStringArray(["--players=9", "--boss-hp=0"])) and GameState.players == 2 and GameState.forced_boss_hp == 1, "A1 clamp")
	check(not GameState.apply_args(PackedStringArray(["--players=x", "--boss-hp=y"])) and GameState.players == 1 and GameState.forced_boss_hp == -1, "A1 invalid ignored")
	var steps := [
		[[0], [-1, 0]], [[0, 1], [1, 0]], [[1], [-1, 1]], [[1, 0], [0, 1]], [[0, 1, 2], [0, 1]], [[], [-1, -1]], [[0, 1], [0, 1]], [[0], [-1, 0]], [[], [-1, -1]],
	]
	for i in range(steps.size()):
		var connected: Array[int] = []
		connected.assign(steps[i][0])
		GameState.assign_pads(connected)
		check(GameState.pads == steps[i][1], "P1 pads step %d %s" % [i, GameState.pads])
	var fake_pads: Array[int] = [7, 8]
	GameState.assign_pads(fake_pads)
	Input.joy_connection_changed.emit(7, false)
	check(not GameState.pads.has(7) and not GameState.pads.has(8), "P1 joy_connection_changed reassigns pads")
	var empty_pads: Array[int] = []
	GameState.assign_pads(empty_pads)

func test_speed_settings() -> void:
	var speeds := [96.0, 128.0, 160.0, 192.0, 224.0, 256.0, 288.0]
	for level in range(1, 8):
		GameState.set_setting("speed_level", level)
		GameState.settings["speed_level"] = 0
		GameState.load_settings()
		check(GameState.settings["speed_level"] == level and is_equal_approx(GameState.player_speed(), speeds[level - 1]), "S1 speed level %d persists" % level)
	for bad: Variant in ["abc", 0, 8, 2.5]:
		var cfg := ConfigFile.new()
		cfg.set_value("game", "speed_level", bad)
		cfg.save(GameState.settings_path)
		GameState.load_settings()
		check(GameState.settings["speed_level"] == 3, "S1 bad setting %s falls back" % bad)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GameState.settings_path))
	GameState.settings["speed_level"] = 7
	GameState.load_settings()
	check(GameState.settings["speed_level"] == 3, "S1 missing settings use level 3")

func test_settings_table() -> void:
	var expected := {
		"enemy_hp_min": [0, 0, 20, 1], "enemy_hp_max": [10, 0, 20, 1],
		"super_time": [10, 5, 60, 5], "pierce_time": [20, 5, 60, 5], "clock_time": [10, 5, 60, 5], "shovel_time": [15, 5, 60, 5], "hedgehog_time": [15, 5, 60, 5],
		"drop_chance": [40, 0, 100, 5], "start_lives": [5, 1, 10, 1], "base_hp": [5, 1, 10, 1], "boss_hp_percent": [100, 10, 200, 10], "speed_level": [3, 1, 7, 1],
		"hit_feel": [2, 0, 3, 1],
	}
	check(GameState.SETTINGS.keys() == expected.keys(), "N6 settings keys")
	for key: String in expected:
		var spec: Dictionary = GameState.SETTINGS[key]
		check([spec["default"], spec["min"], spec["max"], spec["step"]] == expected[key], "N6 default and range of %s" % key)
	check(GameState.SETTINGS["hit_feel"]["label"] == "打击感", "F1 hit feel label")
	check(GameState.SETTINGS["hit_feel"]["names"] == ["关", "弱", "中", "强"], "F1 hit feel level names")

func test_hit_feel_rules() -> void:
	var kinds := [
		[false, false, false, false, &"minion_hit"],
		[false, true, false, false, &"minion_kill"],
		[false, false, false, true, &"super_hit"],
		[false, true, false, true, &"blast"],
		[true, false, false, false, &"boss_hit"],
		[true, false, true, false, &"boss_heavy"],
		[true, true, false, false, &"boss_heavy"],
		[true, true, true, false, &"boss_heavy"],
		[true, false, false, true, &"super_hit"],
		[true, false, true, true, &"boss_heavy"],
		[true, true, false, true, &"blast"],
		[true, true, true, true, &"blast"],
	]
	for k: Array in kinds:
		check(HitFeel.kind_of(k[0], k[1], k[2], k[3]) == k[4], "F11 kind of boss=%s killed=%s crit=%s super=%s" % k.slice(0, 4))
	var expected := {
		&"minion_hit": [[0.0, 0.0, 0.0, 3, 0], [0.0, 0.0, 0.0, 6, 0], [0.0, 0.0, 0.0, 9, 0], false, false, &"hit_light"],
		&"minion_kill": [[0.025, 1.5, 0.15, 0, 7], [0.05, 3.0, 0.15, 0, 14], [0.075, 4.5, 0.15, 0, 21], false, false, &"kill_light"],
		&"boss_hit": [[0.0, 0.0, 0.0, 5, 0], [0.0, 0.0, 0.0, 10, 0], [0.0, 0.0, 0.0, 15, 0], false, false, &"hit_boss"],
		&"super_hit": [[0.03, 2.5, 0.2, 7, 0], [0.06, 5.0, 0.2, 14, 0], [0.09, 7.5, 0.2, 21, 0], false, true, &"hit_super"],
		&"boss_heavy": [[0.06, 4.0, 0.3, 4, 15], [0.12, 8.0, 0.3, 8, 30], [0.18, 12.0, 0.3, 12, 45], false, false, &"kill_heavy"],
		&"blast": [[0.075, 6.0, 0.4, 0, 12], [0.15, 12.0, 0.4, 0, 24], [0.225, 18.0, 0.4, 0, 36], true, false, &"blast"],
	}
	for kind: StringName in expected:
		var want: Array = expected[kind]
		check(HitFeel.scaled(kind, 0).is_empty(), "F11 %s is off at level 0" % kind)
		for level in [1, 2, 3]:
			var fx := HitFeel.scaled(kind, level)
			var nums: Array = want[level - 1]
			check(is_equal_approx(fx["stop"], nums[0]) and is_equal_approx(fx["shake"], nums[1]) and is_equal_approx(fx["shake_time"], nums[2]), "F11 %s stop and shake at level %d, got %s" % [kind, level, fx])
			check(fx["sparks"] == nums[3] and fx["debris"] == nums[4], "F11 %s particles at level %d, got %s" % [kind, level, fx])
			check([fx["ring"], fx["big"], fx["sfx"]] == want.slice(3), "F11 %s ring, big sparks and sound at level %d, got %s" % [kind, level, fx])
	check(HitFeel.SCREEN_FLASH == [0.0, 0.3, 0.6, 0.9], "F11 screen flash grows with level")

func test_player_shield() -> void:
	var b := _make_battle(1, 401)
	await _frames(1)
	_open_field(b)
	b.spawn_queue = [{"type": "basic"}]
	b.spawn_timer = 99999.0
	var p: Tank = b.players[0]
	check(p.shield == 1 and p.invincible_timer > 2.9, "H1 spawn has shield and 3s invincibility")
	_enemy_bullet(b, p.get_center())
	await _frames(2)
	check(p.shield == 1 and GameState.lives[0] == 5 and b.bullets.is_empty(), "H1 invincible hit keeps shield")
	p.invincible_timer = 0.0
	for i in range(8):
		_enemy_bullet(b, p.get_center() + Vector2(i, 0))
	await _frames(2)
	check(p.shield == 0 and GameState.lives[0] == 5 and p.invincible_timer > 0.9 and p.invincible_timer <= 1.0, "H1 8 bullets in one frame only break shield")
	await _frames(50)
	_enemy_bullet(b, p.get_center())
	await _frames(2)
	check(GameState.lives[0] == 5, "H1 still invincible before 1s")
	await _frames(12)
	_enemy_bullet(b, p.get_center())
	await _frames(2)
	check(GameState.lives[0] == 4 and b.players[0].shield == 1, "H1 next hit kills, respawn restores shield")
	await _free_battle(b)

func test_enemy_drops() -> void:
	var b := _make_battle(1, 402)
	await _frames(1)
	_open_field(b)
	var armor := _add_enemy(b, "armor", Vector2(256, 256), 3)
	for _i in range(6):
		b.hit_enemy(armor)
	check(b.items.is_empty() and armor.hp == 1, "D2 hits without kill never drop")
	for grenade: bool in [false, true]:
		for it in b.items:
			it.queue_free()
		b.items.clear()
		for _i in range(1000):
			var e := _add_enemy(b, "basic", Vector2(256, 256), 0)
			if grenade:
				_blast(b)
			else:
				b.hit_enemy(e)
		check(absf(b.items.size() / 1000.0 - 0.4) < 0.06, "D2 drop rate on kill grenade=%s got %d" % [grenade, b.items.size()])
	await _free_battle(b)

func test_coop_rules() -> void:
	var b := _make_coop(1, 403)
	await _frames(1)
	_open_field(b)
	b.spawn_queue = [{"type": "basic"}]
	b.spawn_timer = 99999.0
	var p1: Tank = b.players[0]
	var p2: Tank = b.players[1]
	check(p1.position == Vector2(256, 768) and p2.position == Vector2(512, 768) and p1._tex != p2._tex, "C1 two distinct tanks")
	check(GameState.lives == [5, 5] and b.hud._lives_vals.size() == 2, "C1 lives and HUD")
	p1.position = Vector2(256, 320)
	p2.position = Vector2(256, 256)
	p2.invincible_timer = 0.0
	b.try_fire_player(0)
	check(b.player_group_count(0) == 1 and b.player_group_count(1) == 0 and b.try_fire_player(1), "C2 groups counted per player")
	await _frames(20)
	check(p2.shield == 1 and GameState.lives == [5, 5], "C2 friendly bullets do not hurt")
	b.apply_item("star", 1)
	b.apply_item("star", 0)
	b.apply_item("star", 0)
	check(GameState.stars == [2, 1], "C3 stars are separate")
	b._kill_player(b.players[0])
	check(GameState.stars == [2, 1] and GameState.lives == [4, 5], "C3 2 stars survive death")
	b.apply_item("life", 1)
	check(GameState.lives == [4, 6], "C4 life goes to picker when nobody is out")
	GameState.lives[0] = 1
	GameState.stars[0] = 4
	b._kill_player(b.players[0])
	check(GameState.stars == [4, 1], "C4 out player keeps 5 bullets")
	await _frames(2)
	check(b.players[0] == null and b.outcome == b.Outcome.NONE, "C4 one player out, game continues")
	for blt in b.bullets:
		blt.queue_free()
	b.bullets.clear()
	_send_key(KEY_K, true)
	_send_key(KEY_D, true)
	await _frames(3)
	_send_key(KEY_K, false)
	_send_key(KEY_D, false)
	await _frames(2)
	check(b.player_group_count(0) == 0, "C4 out player input ignored")
	b.load_stage(2)
	check(b.players[0] == null and b.players[1] != null and b.players[1].shield == 1, "C4 out player stays out next stage")
	b.apply_item("life", 1)
	check(GameState.lives == [1, 6] and b.players[0] != null and b.players[0].shield == 1, "C4 life revives teammate")
	check(GameState.stars == [4, 1], "C4 revived player keeps 5 bullets")
	GameState.lives = [1, 1]
	b._kill_player(b.players[0])
	b._kill_player(b.players[1])
	await _frames(2)
	check(b.outcome == b.Outcome.NO_LIVES, "C5 both out ends game")
	await _free_coop(b)

func _key_loc(keycode: Key, location: KeyLocation, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = keycode
	ev.keycode = keycode
	ev.location = location
	ev.pressed = pressed
	Input.parse_input_event(ev)

func _pad_button(device: int, button: JoyButton, pressed: bool) -> void:
	var ev := InputEventJoypadButton.new()
	ev.device = device
	ev.button_index = button
	ev.pressed = pressed
	Input.parse_input_event(ev)

func _pad_axis(device: int, axis: JoyAxis, value: float) -> void:
	var ev := InputEventJoypadMotion.new()
	ev.device = device
	ev.axis = axis
	ev.axis_value = value
	Input.parse_input_event(ev)

func test_coop_input() -> void:
	var b := _make_coop(1, 404)
	await _frames(1)
	_open_field(b)
	b.spawn_queue = [{"type": "basic"}]
	b.spawn_timer = 99999.0
	var homes := [Vector2(192, 320), Vector2(512, 320)]
	var keys := [[KEY_W, KEY_S, KEY_A, KEY_D], [KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT]]
	var dirs := [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]
	for who in range(2):
		for k in range(4):
			for i in range(2):
				b.players[i].position = homes[i]
			_send_key(keys[who][k], true)
			await _frames(4)
			_send_key(keys[who][k], false)
			await _frames(2)
			check(b.players[who].dir == dirs[k] and b.players[who].position != homes[who] and b.players[1 - who].position == homes[1 - who], "I1 key %d moves only player %d" % [k, who + 1])
	_send_key(KEY_W, true)
	_send_key(KEY_DOWN, true)
	await _frames(4)
	check(b.players[0].dir == Vector2i.UP and b.players[1].dir == Vector2i.DOWN, "I1 both move together")
	_send_key(KEY_W, false)
	_send_key(KEY_DOWN, false)
	await _frames(2)
	for row: Array in [[KEY_K, KEY_LOCATION_UNSPECIFIED, 1, 0], [KEY_KP_0, KEY_LOCATION_UNSPECIFIED, 0, 1], [KEY_SHIFT, KEY_LOCATION_RIGHT, 0, 1], [KEY_SHIFT, KEY_LOCATION_LEFT, 0, 0]]:
		for blt in b.bullets:
			blt.queue_free()
		b.bullets.clear()
		_key_loc(row[0], row[1], true)
		await _frames(2)
		check(b.player_group_count(0) == row[2] and b.player_group_count(1) == row[3], "I2 fire key %d loc %d" % [row[0], row[1]])
		_key_loc(row[0], row[1], false)
		await _frames(2)

	for connected: Array in [[0], [0, 1]]:
		var ids: Array[int] = []
		ids.assign(connected)
		GameState.assign_pads(ids)
		for device: int in connected:
			var who: int = GameState.pads.find(device)
			for use_stick: bool in [false, true]:
				for i in range(2):
					b.players[i].position = homes[i]
				for blt in b.bullets:
					blt.queue_free()
				b.bullets.clear()
				if use_stick:
					_pad_axis(device, JOY_AXIS_LEFT_X, 1.0)
				else:
					_pad_button(device, JOY_BUTTON_DPAD_RIGHT, true)
				_pad_button(device, JOY_BUTTON_A, true)
				await _frames(4)
				check(b.players[who].position.x > homes[who].x and b.players[1 - who].position == homes[1 - who], "I3 pad %d of %d moves player %d" % [device, ids.size(), who + 1])
				check(b.player_group_count(who) == 1 and b.player_group_count(1 - who) == 0, "I3 pad %d fires player %d" % [device, who + 1])
				_pad_axis(device, JOY_AXIS_LEFT_X, 0.0)
				_pad_button(device, JOY_BUTTON_DPAD_RIGHT, false)
				_pad_button(device, JOY_BUTTON_A, false)
				await _frames(2)

	check(GameState.pads == [1, 0], "I4 first pad keeps 2P")
	_pad_axis(1, JOY_AXIS_LEFT_X, 1.0)
	_pad_button(1, JOY_BUTTON_DPAD_RIGHT, true)
	await _frames(3)
	var only: Array[int] = [0]
	GameState.assign_pads(only)
	await _frames(2)
	var stopped: Vector2 = b.players[0].position
	await _frames(3)
	check(b.players[0].position == stopped, "I4 unplugged pad leaves no stuck direction")
	_pad_axis(1, JOY_AXIS_LEFT_X, 0.0)
	_pad_button(1, JOY_BUTTON_DPAD_RIGHT, false)
	_send_key(KEY_D, true)
	await _frames(3)
	_send_key(KEY_D, false)
	check(b.players[0].position.x > stopped.x, "I4 keyboard works after unplug")
	for device in [0, 1]:
		_pad_button(device, JOY_BUTTON_START, true)
		await _frames(2)
		check(get_tree().paused, "I5 pad %d pauses" % device)
		_pad_button(device, JOY_BUTTON_START, false)
		await _frames(2)
		_pad_button(1 - device, JOY_BUTTON_START, true)
		await _frames(2)
		check(not get_tree().paused, "I5 other pad resumes")
		_pad_button(1 - device, JOY_BUTTON_START, false)
		await _frames(2)
	var none: Array[int] = []
	GameState.assign_pads(none)
	await _free_coop(b)

func test_boss_battle() -> void:
	var b := _make_battle(5, 501)
	await _frames(1)
	check(b.hud._boss_vals[0].text == "500" and b.hud._boss_bars[0].value == 500.0, "B3 HUD armor")
	_open_field_keep_boss(b)
	var boss: Tank = b.boss
	b.clock_timer = 99999.0
	boss.position = Vector2(320, 64)
	b.players[0].position = Vector2(352, 320)
	b.players[0].dir = Vector2i.UP
	GameState.stars[0] = 4
	b.try_fire_player(0)
	await _frames(20)
	check(boss.hp == 495, "B4 each bullet costs 1 armor, hp=%d" % boss.hp)
	var frozen := boss.position
	boss.ai_fire_timer = 0.0
	await _frames(30)
	check(boss.position == frozen and b.bullets.is_empty(), "B8 clock freezes boss")
	_blast(b)
	check(boss.hp == 445 and b.tanks.has(boss), "B8 grenade costs 50 armor")
	for _i in range(300):
		b._maybe_drop_item(boss)
	check(b.items.size() > 60 and b.items.all(func(it: Item) -> bool: return it.kind != "shovel"), "D3 boss stage never drops shovel")
	for it in b.items:
		it.queue_free()
	b.items.clear()

	for n in range(1, 5):
		for d: Vector2i in [Vector2i.DOWN, Vector2i.RIGHT]:
			boss.dir = d
			b._fire_boss(boss, n)
			check(b.bullets.size() == n * 2, "B5 volley %d count" % n)
			var lanes: Dictionary = {}
			var left := 0
			for blt: Bullet in b.bullets:
				var lane := (blt.get_rect().get_center() - boss.get_center()).dot(Vector2(d.y, d.x))
				lanes[lane] = true
				left += 1 if lane < 0.0 else 0
				check(blt.dir == d and absf(lane) <= 60.0, "B5 parallel inside boss width")
				blt.queue_free()
			check(lanes.size() == n * 2 and left == n, "B5 separate lanes, equal barrels")
			b.bullets.clear()

	b.players[0].position = Vector2(320, 192)
	check(not b.move_tank(boss, Vector2i.DOWN, 1.0 / 60.0) and not b.move_tank(b.players[0], Vector2i.UP, 1.0 / 60.0), "B6 boss and player block each other")
	check(GameState.lives[0] == 5 and b.players[0].shield == 1, "B6 contact does not hurt")
	b.players[0].position = Vector2(0, 768)
	for ch: String in ["#", "@", "~"]:
		boss.position = Vector2(320, 64)
		for x in range(8, 16):
			b.terrain.set_cell(x, 6, ch)
		for _f in range(180):
			b.move_tank(boss, Vector2i.DOWN, 1.0 / 60.0)
			b._crush_bricks(boss.get_rect())
		if ch == "#":
			check(boss.position.y > 160.0 and b.terrain.get_cell(12, 6) == "." and b.terrain.get_cell(8, 6) == "#", "B6 boss crushes only touched bricks")
		else:
			check(boss.position.y <= 64.0 + 0.1 and b.terrain.get_cell(12, 6) == ch, "B6 %s blocks boss" % ch)
	boss.position = Vector2(320, 640)
	check(not b.move_tank(boss, Vector2i.DOWN, 1.0 / 60.0), "B6 boss stays above player spawn rows")

	b.clock_timer = 0.0
	boss.position = Vector2(320, 64)
	b.players[0].position = Vector2(320, 640)
	boss.dir = Vector2i.LEFT
	boss.volley = 2
	boss.ai_fire_timer = 0.0
	await _frames(1)
	check(b.bullets.size() == 4 and b.bullets.all(func(x: Bullet) -> bool: return x.dir == Vector2i.LEFT), "B7 fires along current direction")
	var held := boss.position
	await _frames(15)
	check(boss.dir == Vector2i.LEFT and boss.position == held, "B7 boss holds facing after firing")
	b.apply_item("clock", 0)
	boss.hp = 50
	_add_enemy(b, "basic", Vector2(0, 320), 0)
	_blast(b)
	await _frames(1)
	check(b.outcome == b.Outcome.CLEAR and b.hud._boss_vals[0].text == "0" and GameState.kills.get("boss", 0) == 1, "B9 grenade finishes boss, clears at once")
	await _free_battle(b)

	var b2 := _make_battle(5, 502)
	await _frames(1)
	b2.boss.hp = 1
	GameState.lives[0] = 1
	b2.hit_enemy(b2.boss)
	b2._kill_player(b2.players[0])
	await _frames(1)
	check(b2.outcome == b2.Outcome.NO_LIVES, "B9 simultaneous death is a loss")
	await _free_battle(b2)

	var b3 := _make_battle(5, 503)
	await _frames(1)
	var most := 0
	var spawned := 0
	for _f in range(4800):
		await get_tree().physics_frame
		b3.players[0].invincible_timer = 5.0
		b3.boss.hp = 500
		most = maxi(most, b3._enemy_count())
		if b3._enemy_count() == 3 and _f % 200 == 0:
			for t: Tank in b3.tanks.duplicate():
				if not t.is_player and not t.is_boss():
					b3._destroy_enemy(t)
					spawned += 1
	check(most == 3 and spawned > 12 and b3.outcome == b3.Outcome.NONE, "B10 minions capped at 3 and keep coming, killed=%d" % spawned)
	await _free_battle(b3)

func _open_field_keep_boss(b: Node2D) -> void:
	b.spawn_timer = 99999.0
	for t: Tank in b.tanks.duplicate():
		if not t.is_player and not t.is_boss():
			b.tanks.erase(t)
			t.queue_free()
	for y in range(26):
		for x in range(26):
			b.terrain.set_cell(x, y, ".")

func _track_bosses(b: Node2D, bosses: Array, state: Dictionary) -> void:
	for i in range(bosses.size()):
		var t: Tank = bosses[i]
		var shooting: bool = t.dir == Vector2i.DOWN and t.position.y > 639.0 and b._dir_to_target(t) == Vector2i.DOWN
		state["still"][i] = state["still"][i] + 1 if t.position == state["last"][i] and not shooting else 0
		state["longest"][i] = maxi(state["longest"][i], state["still"][i])
		state["last"][i] = t.position
		state["cells"][i][Vector2i(t.position / 64.0)] = true
		if t.volley > 0 and state["volley"][i] == 0 and not is_inf(t.travel):
			state["leg"] = maxf(state["leg"], t.travel)
		if t.volley == 0 and state["volley"][i] > 0 and state["fired"][i] < 0.0:
			state["fired"][i] = state["frame"] / 60.0
		state["volley"][i] = t.volley
		for other: Tank in b.tanks:
			if other != t and other.get_rect().grow(-0.1).intersects(t.get_rect()):
				state["overlap"] = true
	state["frame"] += 1

func _track_state(bosses: Array) -> Dictionary:
	var zeros := bosses.map(func(_t: Tank) -> int: return 0)
	return {"frame": 0, "leg": 0.0, "overlap": false, "still": zeros.duplicate(), "longest": zeros.duplicate(), "volley": zeros.duplicate(),
		"fired": bosses.map(func(_t: Tank) -> float: return -1.0), "hit": bosses.map(func(_t: Tank) -> float: return -1.0),
		"last": bosses.map(func(t: Tank) -> Vector2: return t.position), "cells": bosses.map(func(_t: Tank) -> Dictionary: return {})}

func test_boss_movement() -> void:
	for s: int in [5, 10, 15, 20, 25, 30, 35, 40]:
		var b := _make_battle(s, 600 + s)
		await _frames(1)
		var state := _track_state(b.bosses)
		for _f in range(7200):
			await get_tree().physics_frame
			b.players[0].invincible_timer = 5.0
			if _f % 300 == 0:
				b.players[0].position = Vector2([0, 768, 256][(_f / 300) % 3], [768, 0, 768][(_f / 300) % 3])
			_track_bosses(b, b.bosses, state)
		var areas: Array = state["cells"].map(func(c: Dictionary) -> int: return c.size())
		print("boss stage %d: areas=%s longest_still=%s longest_leg=%.1f" % [s, areas, state["longest"], state["leg"]])
		check(areas.min() >= 8 and state["longest"].max() < 300 and not state["overlap"], "B11 bosses keep moving stage %d" % s)
		check(state["leg"] <= 80.0, "N3 leg fits aiming time stage %d, got %.1f" % [s, state["leg"]])
		await _free_battle(b)

func test_bosses_hunt_still_player() -> void:
	var runs := []
	for s: int in [20, 25, 30, 35, 40]:
		for x: int in [0, 384, 768]:
			runs.append([s, [Vector2(x, 768)], 0])
		runs.append([s, [Vector2(384, 768)], 1])
		runs.append([s, [Vector2(384, 768)], 2])
	runs.append_array([[25, [Vector2(46, 192)], 0], [30, [Vector2(474, 416)], 0], [40, [Vector2(597, 640)], 0], [40, [Vector2(480, 722), Vector2(105, 640)], 0]])
	var seeded := {}
	for run: Array in runs:
		var s: int = run[0]
		var spots: Array = run[1]
		var b := _make_coop(s, 700 + run[2]) if spots.size() == 2 else _make_battle(s, 700 + run[2])
		b.spawn_timer = 99999.0
		for f in range(1800 if run[2] > 0 else 0):
			if f % 300 == 0:
				b.players[0].position = Vector2(b.rng.randi_range(0, 24) * 32, 768)
			b.players[0].invincible_timer = 5.0
			await get_tree().physics_frame
		for i in range(spots.size()):
			b.players[i].position = spots[i]
			b.players[i].shield = 1
			b.players[i].invincible_timer = 0.0
		var bosses: Array = b.bosses.duplicate()
		var state := _track_state(bosses)
		var first := -1.0
		for f in range(7200):
			var shots: Array = b.bullets.map(func(x: Bullet) -> Array: return [x.owner_tank, Rect2(x.position + Vector2(x.dir) * x.speed / 60.0, Vector2(Bullet.SIZE, Bullet.SIZE))])
			await get_tree().physics_frame
			for i in range(bosses.size()):
				var t: Tank = bosses[i]
				if state["hit"][i] < 0.0 and state["volley"][i] > 0 and t.volley == 0 and b.players.any(func(p: Tank) -> bool: return Rect2(t.position + Vector2(t.dir) * 4.0, Vector2(128, 128)).intersects(p.get_rect())):
					state["hit"][i] = f / 60.0
			_track_bosses(b, bosses, state)
			for shot: Array in shots:
				var who := bosses.find(shot[0])
				if state["hit"][who] < 0.0 and b.players.any(func(p: Tank) -> bool: return p.get_rect().intersects(shot[1])):
					state["hit"][who] = f / 60.0
			if first < 0.0 and b.players.any(func(p: Tank) -> bool: return p.shield == 0):
				first = f / 60.0
			if first >= 0.0:
				for p: Tank in b.players:
					p.invincible_timer = 5.0
		print("bosses stage %d player %s seed %d: first hit %.1fs, first fire %s, hits %s, longest_still=%s" % [s, spots, run[2], first, state["fired"], state["hit"], state["longest"]])
		check(first >= 0.0 and first <= 60.0, "B11b a boss hits still player stage %d %s seed %d" % [s, spots, run[2]])
		check(state["longest"].max() < 300 and not state["overlap"], "B11b bosses neither stuck nor overlapping stage %d %s seed %d" % [s, spots, run[2]])
		check(state["fired"].min() >= 0.0 and state["leg"] <= 80.0, "B11b every boss fires stage %d %s seed %d" % [s, spots, run[2]])
		check(range(spots.size()).all(func(i: int) -> bool: return b.players[i].position == spots[i]), "B11b player stayed stage %d" % s)
		if run[2] > 0:
			seeded.get_or_add(s, []).append(str(state["hit"]) + str(state["longest"]))
		if spots.size() == 2:
			await _free_coop(b)
		else:
			await _free_battle(b)
	check(seeded.values().all(func(pair: Array) -> bool: return pair[0] != pair[1]), "B11b seeds give different runs")

func test_boss_count() -> void:
	var b := _make_battle(1, 510)
	var wanted := {5: 1, 10: 1, 15: 1, 20: 2, 25: 2, 30: 3, 35: 3, 40: 4}
	var columns := {1: [352.0], 2: [192.0, 512.0], 3: [96.0, 352.0, 608.0], 4: [64.0, 224.0, 384.0, 544.0]}
	for s: int in wanted:
		for row: Array in [[-1, 100, s * 100], [-1, 50, s * 50], [37, 100, 37]]:
			GameState.forced_boss_hp = row[0]
			GameState.settings["boss_hp_percent"] = row[1]
			b.load_stage(s)
			check(b.bosses.size() == wanted[s] and b.tanks.filter(func(t: Tank) -> bool: return t.is_boss()).size() == wanted[s], "B3 boss count stage %d" % s)
			check(b.bosses.all(func(t: Tank) -> bool: return t.hp == row[2]) and b.boss_max_hp == row[2], "B3 each boss has %d armor stage %d" % [row[2], s])
		check(b.bosses.map(func(t: Tank) -> Rect2: return t.get_rect()) == columns[wanted[s]].map(func(x: float) -> Rect2: return Rect2(x, 0, 128, 128)), "B3 boss spawn cells stage %d" % s)
		var rects: Array = [Rect2(0, 0, 64, 64), Rect2(768, 0, 64, 64)] + b.bosses.map(func(t: Tank) -> Rect2: return t.get_rect())
		for i in range(rects.size()):
			for j in range(i):
				check(not rects[i].intersects(rects[j]), "B3 spawn rects apart stage %d: %s %s" % [s, rects[i], rects[j]])
		check(not b.terrain.has_base() and rects.all(func(rect: Rect2) -> bool: return rect.size.x == 64.0 or not b._touches(rect, "#@~%-")), "B3 bosses start on open ground stage %d" % s)
	GameState.reset_settings()
	b.load_stage(1)
	check(b.bosses.is_empty() and b.boss_max_hp == 0, "B3 normal stage has no boss")
	await _free_battle(b)

func test_boss_group_clear() -> void:
	for first: int in [0, 1]:
		var b: Node2D = await _quiet_battle(20, 511)
		b.clock_timer = 99999.0
		b.bosses[first].hp = 50
		b.bosses[1 - first].hp = 120
		_blast(b)
		await _frames(2)
		check(b.outcome == b.Outcome.NONE and b.bosses.size() == 1 and b.bosses[0].hp == 70, "B9 bomb costs each boss 50, one left")
		check(b.hud._boss_vals[first].text == "0" and b.hud._boss_bars[first].value == 0.0 and b.hud._boss_vals[1 - first].text == "70" and b.hud._boss_bars[1 - first].value == 70.0, "B3 HUD keeps each boss row")
		check(b.items.is_empty() and GameState.kills == {"boss": 1}, "B9 boss of a group drops nothing")
		_blast(b)
		await _frames(2)
		check(b.outcome == b.Outcome.NONE and b.bosses[0].hp == 20, "B9 still one boss left")
		b.hit_enemy(b.bosses[0], 20)
		await _frames(1)
		check(b.outcome == b.Outcome.CLEAR and GameState.kills == {"boss": 2} and GameState.score == 4000, "B9 clears when all bosses are gone")
		await _free_battle(b)

	var b4: Node2D = await _quiet_battle(40, 512)
	_blast(b4)
	check(b4.bosses.map(func(t: Tank) -> int: return t.hp) == [3950, 3950, 3950, 3950], "B9 bomb reaches all four bosses")
	await _frames(100)
	b4.apply_item("clock", 0)
	b4.bullets.map(func(x: Bullet) -> void: x.queue_free())
	b4.bullets.clear()
	var before: Array = b4.bosses.map(func(t: Tank) -> Array: return [t.position, t.dir, t.volley, t.ai_fire_timer, t.hold_timer])
	await _frames(300)
	check(b4.bullets.is_empty() and before == b4.bosses.map(func(t: Tank) -> Array: return [t.position, t.dir, t.volley, t.ai_fire_timer, t.hold_timer]), "B8 clock freezes all bosses")
	b4.clock_timer = 0.0
	await _frames(150)
	check(b4.bosses.all(func(t: Tank) -> bool: return t.position != before[t.boss_index][0]), "B8 all bosses move again")
	await _free_battle(b4)

func test_bosses_independent() -> void:
	var b := _make_battle(40, 513)
	b.spawn_timer = 99999.0
	var turned: Array[int] = [-1, -1, -1, -1]
	for f in range(1, 120):
		await get_tree().physics_frame
		for t: Tank in b.bosses:
			if t.volley > 0 and turned[t.boss_index] < 0:
				turned[t.boss_index] = f
	check(range(4).all(func(i: int) -> bool: return absi(turned[i] - turned[0] - 30 * i) <= 1) and turned[0] >= 0 and turned[0] <= 2, "B7 first turns 0.5s apart, got %s" % [turned])
	await _free_battle(b)

	var b2: Node2D = await _quiet_battle(20, 514)
	var left: Tank = b2.bosses[0]
	var right: Tank = b2.bosses[1]
	b2.players[0].position = Vector2(384, 352)
	left.position = Vector2(0, 320)
	right.position = Vector2(704, 320)
	for t: Tank in b2.bosses:
		t.volley = 0
		t.hold_timer = 0.0
	right.hold_timer = 1.0
	await _frames(2)
	check(left.dir == Vector2i.RIGHT and left.volley > 0 and right.volley == 0, "B7 each boss turns on its own timer")
	await _frames(60)
	check(left.dir == Vector2i.RIGHT and right.dir == Vector2i.LEFT and left.position.x > 30.0 and right.volley > 0, "B7 each boss aims for itself")
	b2.bullets.clear()
	while b2.bullets.is_empty():
		await get_tree().physics_frame
	check(b2.bullets.all(func(x: Bullet) -> bool: return x.owner_tank == left and x.dir == Vector2i.RIGHT) and right.volley > 0, "B7 bosses fire separately")

	b2.players[0].position = Vector2(300, 500)
	left.position = Vector2(0, 0)
	right.position = Vector2(704, 320)
	for t: Tank in b2.bosses:
		t.volley = 0
		t.hold_timer = 0.0
		t.aim_position = Vector2.INF
	await _frames(2)
	check(left.dir == Vector2i.DOWN and right.dir == Vector2i.LEFT, "B7 each boss heads for the player from its own place")

	b2.clock_timer = 99999.0
	b2.players[0].position = Vector2(0, 768)
	left.position = Vector2(320, 320)
	right.position = Vector2(480, 320)
	check(b2._boss_fits(left, Vector2i(10, 10)) and not b2._boss_fits(left, Vector2i(12, 10)) and b2._boss_fits(right, Vector2i(15, 10)), "B7 route avoids the other boss, not itself")
	await _free_battle(b2)

	var bottom: Node2D = await _quiet_battle(20, 516)
	bottom.players[0].position = Vector2(384, 768)
	bottom.players[0].invincible_timer = 99999.0
	var shooter: Tank = bottom.bosses[0]
	shooter.position = Vector2(352, 640)
	bottom.bosses[1].hold_timer = 99999.0
	shooter.volley = 0
	shooter.hold_timer = 0.0
	await _frames(600)
	check(shooter.position == Vector2(352, 640) and shooter.dir == Vector2i.DOWN, "B7 boss at the bottom keeps firing at player")
	await _free_battle(bottom)

	for stage_num: int in [5, 20]:
		var b3: Node2D = await _quiet_battle(stage_num, 515)
		b3.players[0].position = Vector2(352, 192)
		b3.players[0].invincible_timer = 99999.0
		var waiting: Tank = b3.bosses[0]
		waiting.position = Vector2(320, 64)
		if stage_num == 20:
			b3.bosses[1].position = Vector2(0, 640)
			b3.bosses[1].volley = 2
			b3.bosses[1].travel = 0.0
			b3.bosses[1].ai_fire_timer = 99999.0
		waiting.volley = 0
		waiting.hold_timer = 0.0
		await _frames(140)
		check(waiting.position == Vector2(320, 64), "B7 blocked boss fires once from its place, stage %d" % stage_num)
		await _frames(100)
		check((waiting.position == Vector2(320, 64)) == (stage_num == 5), "B7 blocked boss makes room only when there are several, stage %d" % stage_num)
		await _free_battle(b3)

func test_boss_reaches_still_player() -> void:
	for s: int in [5, 10, 15, 20]:
		for x: int in [0, 384, 768]:
			var b := _make_battle(s, 650 + s)
			b.spawn_timer = 99999.0
			var p: Tank = b.players[0]
			p.position = Vector2(x, 768)
			p.invincible_timer = 0.0
			var f := 0
			while p.shield > 0 and f < 3600:
				await get_tree().physics_frame
				f += 1
			print("boss stage %d player x=%d: first hit %.1fs" % [s, x, f / 60.0])
			check(p.shield == 0 and p.position == Vector2(x, 768), "B11 boss hits still player stage %d x=%d" % [s, x])
			await _free_battle(b)
	for c: Array in [[5, Vector2(46, 192)], [10, Vector2(474, 416)], [20, Vector2(597, 640)]]:
		var s: int = c[0]
		var pos: Vector2 = c[1]
		var b := _make_battle(s, 680 + s)
		b.spawn_timer = 99999.0
		var p: Tank = b.players[0]
		p.position = pos
		p.invincible_timer = 0.0
		var f := 0
		while p.shield > 0 and f < 3600:
			await get_tree().physics_frame
			f += 1
		print("boss stage %d off-grid %s: first hit %.1fs" % [s, str(pos), f / 60.0])
		check(p.shield == 0 and p.position == pos, "B11 boss hits off-grid player stage %d %s" % [s, str(pos)])
		await _free_battle(b)
	var b2: Node2D = await _quiet_battle(5, 690, true)
	b2.players[0].position = Vector2(480, 722)
	b2.players[1].position = Vector2(105, 640)
	b2.players[0].invincible_timer = 0.0
	b2.players[1].invincible_timer = 0.0
	var f2 := 0
	while b2.players[0].shield > 0 and b2.players[1].shield > 0 and f2 < 3600:
		await get_tree().physics_frame
		f2 += 1
	print("boss stage 5 coop off-grid: first hit %.1fs" % [f2 / 60.0])
	check(b2.players[0].shield == 0 or b2.players[1].shield == 0, "B11 boss hits coop off-grid players stage 5")
	await _free_battle(b2)
	GameState.players = 1

func test_title_menu() -> void:
	get_tree().current_scene = null
	get_tree().change_scene_to_file("res://scenes/title.tscn")
	var title: Node = await _wait_scene("title")
	check(title.start_button.has_focus(), "M1 single player is default")
	await _tap_joy(JOY_BUTTON_DPAD_DOWN)
	await _tap_joy(JOY_BUTTON_DPAD_DOWN)
	check(title.settings_button.has_focus(), "M1 gamepad reaches settings")
	await _tap_key(KEY_UP)
	check(title.two_player_button.has_focus(), "M1 keyboard moves back")
	GameState.set_setting("speed_level", 2)
	GameState.forced_boss_hp = 9
	await _press_enter()
	await _wait_scene("stage_intro")
	check(GameState.players == 2 and GameState.forced_boss_hp == -1, "M1 two player start")
	var b := await _wait_scene("battle")
	check(b.players.size() == 2 and is_equal_approx(b.players[1].speed, 128.0), "M1 battle uses mode and speed")
	GameState.players = 1
	GameState.set_setting("speed_level", 3)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GameState.settings_path))
	get_tree().change_scene_to_file("res://scenes/title.tscn")
	await _wait_scene("title")
	get_tree().current_scene.queue_free()
	get_tree().current_scene = null
	await _frames(2)

func _tap_key(key: Key) -> void:
	_send_key(key, true)
	await _frames(2)
	_send_key(key, false)
	await _frames(2)

func _place_item(b: Node2D, kind: String, pos: Vector2) -> void:
	var it := Item.new()
	it.setup(kind, pos)
	b.get_node("World/ItemsLayer").add_child(it)
	b.items.append(it)

func test_coop_boss_combinations() -> void:
	var b := _make_coop(5, 700)
	await _frames(1)
	GameState.forced_boss_hp = 20
	b.load_stage(5)
	check(b.boss.hp == 20 and b.boss_max_hp == 20, "A1 boss uses forced armor")
	_open_field_keep_boss(b)
	b.clock_timer = 100.0
	b.boss.position = Vector2(320, 64)
	b.players[0].position = Vector2(0, 768)
	b.players[1].position = Vector2(704, 64)
	check(b._dir_to_target(b.boss) == Vector2i.RIGHT, "B7 boss targets nearer 2P")
	b.players[0].position = Vector2(704, 64)
	b.players[1].position = Vector2(0, 768)
	check(b._dir_to_target(b.boss) == Vector2i.RIGHT, "B7 boss targets nearer 1P")

	b.players[0].shield = 0
	b.players[1].shield = 0
	_place_item(b, "star", b.players[1].position)
	_place_item(b, "helmet", b.players[1].position)
	await _frames(1)
	check(GameState.stars == [0, 1], "C3 2P pickup credits 2P")
	check(b.players[1].shield == 1 and b.players[0].shield == 0 and b.players[1].invincible_timer <= 3.0, "C3 helmet only protects picker")
	b.players[0].position = b.players[1].position
	_place_item(b, "star", b.players[0].position)
	await _frames(1)
	check(GameState.stars == [1, 1], "C3 simultaneous pickup goes to 1P")
	b.players[0].position = Vector2(384, 640)
	GameState.lives = [4, 6]
	GameState.stars = [0, 3]
	await _frames(1)
	check(b.hud._lives_vals[0].text == "4" and b.hud._lives_vals[1].text == "6" and b.hud._level_vals[0].text == "1×1" and b.hud._level_vals[1].text == "4×1", "C1 HUD shows each player")

	b.boss.hp = 100
	_add_enemy(b, "basic", Vector2(0, 320), 0)
	_blast(b)
	check(b._enemy_count() == 0 and b.boss.hp == 50, "B8 grenade destroys minions and costs boss 50")

	for it in b.items:
		it.queue_free()
	b.items.clear()
	_add_enemy(b, "basic", Vector2(0, 320), 0)
	b.boss.hp = 1
	b.players[0].position = Vector2(352, 320)
	b.players[0].dir = Vector2i.UP
	_seed_drop(b)
	b.try_fire_player(0)
	await _frames(40)
	check(b.outcome == b.Outcome.CLEAR and b._enemy_count() == 1, "B9 boss kill clears with minion alive")
	check(b.items.is_empty(), "B9 boss drops nothing")
	await _free_coop(b)

	GameState.stage = 20
	GameState.kills = {"boss": 1}
	var page: Node = load("res://scenes/stage_clear.tscn").instantiate()
	add_child(page)
	check(_has_label_text(page, "1 × 2000 = 2000"), "B9 stage clear shows boss row")
	page.queue_free()
	GameState.new_game()

func _seed_drop(b: Node2D) -> void:
	for s in range(1000):
		b.rng.seed = s
		if DropRules.roll(b.rng, true, 40) != "":
			b.rng.seed = s
			return

func test_boss_step_and_respawn() -> void:
	var b := _make_coop(5, 800)
	await _frames(1)
	_open_field_keep_boss(b)
	var boss: Tank = b.boss
	b.players[0].position = Vector2(0, 768)
	b.players[1].position = Vector2(768, 768)
	boss.position = Vector2(320, 64)
	boss.dir = Vector2i.DOWN
	boss.volley = 2
	boss.ai_fire_timer = 100.0
	for x in range(8, 16):
		b.terrain.set_cell(x, 6, "#")
	await _frames(10)
	check(boss.position.y > 64.0 and b.terrain.get_cell(10, 6) == "." and b.terrain.get_cell(13, 6) == "." and b.terrain.get_cell(8, 6) == "#", "B6 boss crushes bricks while moving")
	boss.volley = 0
	boss.hold_timer = 1.0
	b.terrain.set_cell(11, 4, "#")
	await _frames(1)
	check(b.terrain.get_cell(11, 4) == ".", "B6 boss crushes bricks while holding")

	b.clock_timer = 100.0
	boss.position = Vector2(320, 64)
	for x in range(8, 16):
		b.terrain.set_cell(x, 8, "@")
	b._fire_boss(boss, 4)
	await _frames(50)
	check(b.bullets.is_empty() and range(8, 16).all(func(x: int) -> bool: return b.terrain.get_cell(x, 8) == "@"), "B5 boss bullets do not break steel")

	GameState.stars = [0, 4]
	boss.hp = 200
	await _frames(1)
	check(b.hud._boss_bars[0].value == 200.0 and b.hud._boss_bars[0].max_value == 500.0, "B3 armor bar follows armor")
	check(b.hud._level_vals[0].text == "1×1" and b.hud._level_vals[1].text == "5×1", "C1 HUD shows bullets per player")

	GameState.settings["speed_level"] = 7
	b._kill_player(b.players[1])
	check(b.players[1].position == Vector2(512, 768) and is_equal_approx(b.players[1].speed, 288.0), "C4 2P respawns at own spawn with chosen speed")
	GameState.settings["speed_level"] = 3

	var score := GameState.score
	boss.hp = 1
	b.hit_enemy(boss)
	check(GameState.score == score + 2000, "B9 boss kill scores 2000")
	await _free_coop(b)

	GameState.new_game()
	var page: Node = load("res://scenes/stage_clear.tscn").instantiate()
	add_child(page)
	check(not _has_label_text(page, "Boss"), "B9 normal stage clear hides boss row")
	page.queue_free()

	var none: Array[int] = []
	var three: Array[int] = [0, 1, 2]
	GameState.assign_pads(none)
	GameState.assign_pads(three)
	check(GameState.pads == [0, 1], "P1 third pad at startup stays unassigned")
	GameState.assign_pads(none)

func _quiet_battle(stage_num: int, seed_val: int, coop: bool = false) -> Node2D:
	var b := _make_coop(stage_num, seed_val) if coop else _make_battle(stage_num, seed_val)
	await _frames(1)
	if b.boss != null:
		_open_field_keep_boss(b)
	else:
		_open_field(b)
		b.spawn_queue = [{"type": "basic"}]
		b.spawn_timer = 99999.0
	for p: Tank in b.players:
		p.invincible_timer = 0.0
	return b

func test_pierce() -> void:
	var b: Node2D = await _quiet_battle(1, 901)
	b.clock_timer = 99999.0
	var p: Tank = b.players[0]
	p.position = Vector2(256, 640)
	p.dir = Vector2i.UP
	var near := _add_enemy(b, "basic", Vector2(256, 480), 20)
	var far := _add_enemy(b, "basic", Vector2(256, 320), 20)
	b.try_fire_player(0)
	await _frames(60)
	check(near.hp == 20 and far.hp == 21 and b.bullets.is_empty(), "N1 normal bullet stops at first enemy")
	b.apply_item("pierce", 0)
	b.try_fire_player(0)
	await _frames(80)
	check(near.hp == 19 and far.hp == 20, "N1 pierce hits each enemy once, got %d %d" % [near.hp, far.hp])
	near.hp = 1
	b.try_fire_player(0)
	await _frames(80)
	check(not is_instance_valid(near) and far.hp == 19, "N1 pierce continues after a kill")
	_enemy_bullet(b, p.get_center() + Vector2(-4, -140))
	b.try_fire_player(0)
	await _frames(80)
	check(far.hp == 19 and b.bullets.is_empty(), "N1 pierce stops at enemy bullet")
	for ch: String in ["#", "@"]:
		for x in [8, 9]:
			b.terrain.set_cell(x, 16, ch)
		b.try_fire_player(0)
		await _frames(80)
		check(far.hp == 19 and b.terrain.get_cell(8, 16) == ("." if ch == "#" else "@"), "N1 pierce stops at %s" % ch)
	b.players[0].position = Vector2(384, 672)
	b.players[0].dir = Vector2i.DOWN
	b.try_fire_player(0)
	await _frames(40)
	check(GameState.base_hp == 4 and b.bullets.is_empty(), "N1 pierce stops at base")
	b.load_stage(2)
	check(GameState.pierce_left[0] > 0.0, "N1 pierce kept next stage")
	b._kill_player(b.players[0])
	check(GameState.pierce_left[0] == 0.0, "N1 pierce lost on death")
	await _free_battle(b)

	var b2: Node2D = await _quiet_battle(5, 902)
	b2.clock_timer = 99999.0
	GameState.pierce_left[0] = 20.0
	b2.boss.position = Vector2(320, 256)
	var behind := _add_enemy(b2, "basic", Vector2(352, 64), 5)
	b2.players[0].position = Vector2(352, 640)
	b2.players[0].dir = Vector2i.UP
	b2.try_fire_player(0)
	await _frames(80)
	check(b2.boss.hp == 499 and behind.hp == 6, "N1 pierce stops at boss")
	await _free_battle(b2)

	var b3: Node2D = await _quiet_battle(1, 911, true)
	b3.apply_item("pierce", 0)
	await _frames(1)
	check(GameState.pierce_left[0] > 19.9 and GameState.pierce_left[1] == 0.0 and b3.hud._gear_vals[0].text == "击穿 20" and b3.hud._gear_vals[1].text == "-", "N1 pierce only for picker and HUD")
	b3.apply_item("pierce", 1)
	b3._kill_player(b3.players[0])
	check(GameState.pierce_left == [0.0, 20.0], "N1 teammate death keeps pierce")
	await _free_coop(b3)

func test_base_hp() -> void:
	var b: Node2D = await _quiet_battle(1, 903)
	check(GameState.base_hp == 5 and b.hud._base_val.text == "5", "N2 default base hp and HUD")
	var spot: Vector2 = b.terrain.get_base_rect().get_center()
	_enemy_bullet(b, spot)
	_enemy_bullet(b, spot)
	await _frames(2)
	check(GameState.base_hp == 3 and b.terrain.base_alive and b.hud._base_val.text == "3", "N2 each bullet costs 1")
	b.players[0].position = Vector2(384, 640)
	b.players[0].dir = Vector2i.DOWN
	b.try_fire_player(0)
	await _frames(30)
	check(GameState.base_hp == 2 and b.bullets.is_empty(), "N2 player bullet costs 1")
	b.load_stage(2)
	check(GameState.base_hp == 2 and b.terrain.base_alive, "N2 kept next stage")
	for expected in [3, 4, 5, 5]:
		b.apply_item("repair", 0)
		check(GameState.base_hp == expected, "N2 repair to %d" % expected)
	GameState.settings["base_hp"] = 9
	b.apply_item("repair", 0)
	check(GameState.base_hp == 6, "N2 repair follows configured limit")
	GameState.settings["base_hp"] = 5
	GameState.base_hp = 8
	b.apply_item("repair", 0)
	check(GameState.base_hp == 8, "N2 repair never lowers forced hp")
	GameState.base_hp = 2
	_enemy_bullet(b, spot)
	await _frames(2)
	check(GameState.base_hp == 1 and b.terrain.base_alive and b.outcome == b.Outcome.NONE, "N2 1 hp left keeps playing")
	_enemy_bullet(b, spot)
	await _frames(2)
	check(GameState.base_hp == 0 and b.outcome == b.Outcome.BASE_DESTROYED, "N2 zero ends game")
	GameState.new_game()
	check(GameState.base_hp == 5, "N2 new game restores")
	await _free_battle(b)

func test_enemy_hp_by_stage() -> void:
	var b: Node2D = await _quiet_battle(1, 922)
	var totals: Array[int] = []
	for stage_num in [1, 20, 40]:
		GameState.stage = stage_num
		var total := 0
		for _i in range(300):
			_clear_enemies(b)
			b.spawn_queue = [{"type": "basic"}]
			b.spawn_timer = 0.0
			await _frames(1)
			total += b.tanks.back().max_hp - 1
		totals.append(total)
	check(totals[0] < 300 * 2.5 and totals[1] > 300 * 5 and totals[2] > 300 * 8, "E1 spawned hp follows stage, got %s" % [totals])
	await _free_battle(b)

func test_boss_rhythm() -> void:
	var b: Node2D = await _quiet_battle(5, 904)
	var boss: Tank = b.boss
	var crits := 0
	var shots := 0
	var since_turn := 0
	var glow := 0
	var last_dir := boss.dir
	var hunting := 0
	var volley := 0
	for f in range(36000):
		if f % 400 == 0:
			b.players[0].position = Vector2(b.rng.randi_range(0, 24) * 32, 768)
			if b.players[0].get_rect().intersects(boss.get_rect()):
				b.players[0].position = Vector2(0, 768)
		b.players[0].invincible_timer = 5.0
		for blt: Bullet in b.bullets:
			blt.queue_free()
		b.bullets.clear()
		await get_tree().physics_frame
		since_turn += 1
		if boss.dir != last_dir:
			check(boss.volley > 0 and b.bullets.is_empty(), "N3 no fire on turn")
			since_turn = 0
			last_dir = boss.dir
		if volley == 0 and boss.volley > 0 and boss.dir == b._dir_to_target(boss):
			hunting += 1
		if volley > 0 and boss.volley == 0:
			shots += 1
			check(since_turn >= 120, "N3 at least 2s after turn, got %d" % since_turn)
			check(b.bullets.all(func(x: Bullet) -> bool: return x.dir == boss.dir), "N3 fires along last turn")
			crits += 1 if volley >= 3 else 0
			check(absi(glow - 120) <= 1 if volley >= 3 else glow == 0, "N3 glow before volley %d, got %d" % [volley, glow])
			check(not boss.is_charging(), "N3 glow ends on fire")
		volley = boss.volley
		glow = glow + 1 if boss.is_charging() else 0
	print("boss rhythm: shots=%d crits=%d toward_player=%d" % [shots, crits, hunting])
	check(shots > 150 and crits > 5 and hunting > shots * 9 / 10, "N3 enough samples")

	for n in [2, 3, 4]:
		boss.position = Vector2(320, 320)
		boss.volley = n
		boss.ai_fire_timer = 0.01
		b.bullets.clear()
		await _frames(1)
		check(b.bullets.filter(func(x: Bullet) -> bool: return x.owner_tank == boss).size() == n * 2, "N3 fires the rolled volley %d" % n)

	boss.volley = 4
	boss.ai_fire_timer = 1.0
	b.apply_item("clock", 0)
	await _frames(120)
	check(is_equal_approx(boss.ai_fire_timer, 1.0) and boss.is_charging(), "N3 clock pauses aiming")
	await _free_battle(b)

	var b2: Node2D = await _quiet_battle(5, 905)
	b2.boss.position = Vector2(320, 320)
	b2.boss.dir = Vector2i.DOWN
	b2.players[0].position = Vector2(430, 700)
	for x in range(0, 16):
		b2.terrain.set_cell(x, 14, "@")
	b2.boss.dir = Vector2i.LEFT
	b2._aim_boss(b2.boss)
	check(b2.boss.dir == Vector2i.DOWN, "N3 faces player first")
	b2._aim_boss(b2.boss)
	check(b2.boss.dir == Vector2i.RIGHT and b2.boss.travel > 0.0 and b2.boss.travel <= 64.0, "N3 blocked boss detours")
	b2.boss.position.x = 305.0
	b2._aim_boss(b2.boss)
	check(b2.boss.dir == Vector2i.RIGHT and b2.boss.travel > 64.0 and b2.boss.travel <= 80.0, "N3 off-grid leg still fits 2s, got %.1f" % b2.boss.travel)
	b2.boss.position.x = 320.0
	b2.players[0].position = Vector2(380, 700)
	b2._aim_boss(b2.boss)
	check(b2.boss.dir == Vector2i.RIGHT, "N3 keeps detour when player moves 50px")
	b2.players[0].position = Vector2(350, 700)
	b2._aim_boss(b2.boss)
	check(b2.boss.dir == Vector2i.DOWN, "N3 player moved, faces player again")
	await _free_battle(b2)

	var b3: Node2D = await _quiet_battle(5, 906)
	b3.boss.position = Vector2(320, 320)
	b3.boss.dir = Vector2i.DOWN
	b3.players[0].position = Vector2(412, 480)
	b3.terrain.set_cell(10, 14, "@")
	b3.terrain.set_cell(11, 14, "@")
	b3._aim_boss(b3.boss)
	check(b3.boss.dir == Vector2i.DOWN and is_inf(b3.boss.travel), "N3 single barrel aims directly")
	await _free_battle(b3)

func test_hedgehog() -> void:
	var b: Node2D = await _quiet_battle(1, 906, true)
	b.clock_timer = 99999.0
	var p: Tank = b.players[0]
	p.position = Vector2(256, 320)
	b.players[1].position = Vector2(256, 500)
	var e := _add_enemy(b, "basic", Vector2(320, 320), 9)
	await _frames(40)
	check(e.hp == 10, "N4 no damage without hedgehog")
	b.apply_item("hedgehog", 0)
	check(is_equal_approx(p.hedgehog_timer, 15.0) and b.players[1].hedgehog_timer == 0.0, "N4 picker only, 15s")
	await _frames(1)
	check(e.hp == 9 and b.hud._gear_vals[0].text == "刺猬 15" and b.hud._gear_vals[1].text == "-", "N4 touch costs 1, HUD time")
	await _frames(28)
	check(e.hp == 9, "N4 not before 0.5s")
	await _frames(3)
	check(e.hp == 8, "N4 again after 0.5s")
	await _frames(60)
	check(e.hp == 6 and GameState.lives == [5, 5] and p.shield == 1, "N4 keeps hurting, player unharmed")
	e.position = Vector2(328, 320)
	await _frames(40)
	check(e.hp == 6, "N4 no damage 8px apart")
	for x in [320, 328, 320]:
		e.position.x = x
		await _frames(2)
	check(e.hp == 5, "N4 touching again within 0.5s costs nothing")
	e.position.x = 328
	await _frames(31)
	var e_gap := _add_enemy(b, "basic", Vector2(256, 251), 3)
	await _frames(1)
	check(e_gap.hp == 3, "N4 damage 5px apart")
	b.tanks.erase(e_gap)
	e_gap.queue_free()
	p.hedgehog_timer = 2.0
	b.apply_item("hedgehog", 0)
	check(is_equal_approx(p.hedgehog_timer, 15.0), "N4 pickup restarts timer")
	e.hp = 1
	var score := GameState.score
	_send_key(KEY_D, true)
	await _frames(12)
	_send_key(KEY_D, false)
	await _frames(1)
	check(not is_instance_valid(e) and GameState.score == score + 100 and GameState.kills.get("basic", 0) == 1, "N4 driving into enemy destroys and scores")
	p.hedgehog_timer = 0.05
	await _frames(5)
	var e2 := _add_enemy(b, "basic", p.position + Vector2(64, 0), 3)
	await _frames(5)
	check(e2.hp == 4, "N4 expires")
	b.apply_item("hedgehog", 0)
	b.load_stage(2)
	check(b.players[0].hedgehog_timer == 0.0, "N4 not kept next stage")
	await _free_coop(b)

	var b3: Node2D = await _quiet_battle(1, 912, true)
	b3.clock_timer = 99999.0
	b3.players[0].position = Vector2(256, 320)
	b3.players[1].position = Vector2(384, 320)
	var shared := _add_enemy(b3, "basic", Vector2(320, 320), 9)
	b3.apply_item("hedgehog", 0)
	b3.apply_item("hedgehog", 1)
	await _frames(1)
	check(shared.hp == 8, "N4 two hedgehogs cost 2, got %d" % shared.hp)
	await _frames(31)
	check(shared.hp == 6, "N4 two hedgehogs cost 2 again, got %d" % shared.hp)
	await _free_coop(b3)

	var b2: Node2D = await _quiet_battle(5, 907)
	b2.clock_timer = 99999.0
	b2.boss.position = Vector2(320, 64)
	b2.players[0].position = Vector2(352, 192)
	b2.apply_item("hedgehog", 0)
	await _frames(62)
	check(b2.boss.hp == 497, "N4 boss takes 1 per 0.5s, got %d" % b2.boss.hp)
	await _free_battle(b2)

func test_boat() -> void:
	var b: Node2D = await _quiet_battle(1, 908, true)
	b.clock_timer = 99999.0
	var p: Tank = b.players[0]
	for y in range(6, 12):
		for x in range(26):
			b.terrain.set_cell(x, y, "~")
	p.position = Vector2(256, 384)
	b.players[1].position = Vector2(512, 384)
	b.apply_item("boat", 0)
	b.apply_item("boat", 0)
	_send_key(KEY_W, true)
	_send_key(KEY_UP, true)
	await _frames(40)
	_send_key(KEY_W, false)
	_send_key(KEY_UP, false)
	await _frames(1)
	check(p.position.y < 300.0 and is_equal_approx(b.players[1].position.y, 384.0), "N5 only the boat owner enters river")
	check(b.hud._gear_vals[0].text == "船" and b.hud._gear_vals[1].text == "-", "N5 HUD")
	_enemy_bullet(b, p.get_center())
	_enemy_bullet(b, p.get_center())
	await _frames(2)
	check(p.shield == 0 and GameState.boat[0] and p.invincible_timer > 0.9, "N5 shield goes first")
	p.invincible_timer = 0.0
	_enemy_bullet(b, p.get_center())
	_enemy_bullet(b, p.get_center())
	await _frames(2)
	check(not GameState.boat[0] and GameState.lives[0] == 5 and p.invincible_timer > 0.9 and p.invincible_timer <= 1.0, "N5 boat absorbs one hit, 1s invincible, no stacking")
	p.invincible_timer = 99.0
	var y0 := p.position.y
	_send_key(KEY_W, true)
	await _frames(10)
	check(p.position.y < y0 - 10.0, "N5 still moves inside river")
	await _frames(60)
	_send_key(KEY_W, false)
	await _frames(1)
	check(p.get_rect().end.y <= 192.0, "N5 reaches land, y=%f" % p.position.y)
	_send_key(KEY_S, true)
	await _frames(60)
	_send_key(KEY_S, false)
	await _frames(1)
	check(p.get_rect().end.y <= 192.1, "N5 cannot re-enter river")
	b.apply_item("boat", 0)
	b.load_stage(2)
	check(GameState.boat[0], "N5 kept next stage")
	b._kill_player(b.players[0])
	check(not GameState.boat[0], "N5 lost on death")
	var e := _add_enemy(b, "basic", Vector2(256, 384), 0)
	b.terrain.set_cell(8, 11, "~")
	check(not b.move_tank(e, Vector2i.UP, 1.0 / 60.0), "N5 enemies never enter river")
	GameState.boat = [true, true]
	b.players[0].shield = 0
	b.players[0].invincible_timer = 0.0
	_enemy_bullet(b, b.players[0].get_center())
	await _frames(2)
	check(GameState.boat == [false, true], "N5 hit only costs own boat")
	GameState.boat = [true, true]
	b._kill_player(b.players[0])
	check(GameState.boat == [false, true], "N5 teammate death keeps boat")
	await _free_coop(b)

func test_player_two_rules() -> void:
	var b: Node2D = await _quiet_battle(1, 920, true)
	b.clock_timer = 99999.0
	var far: Array[Tank] = []
	for i in range(2):
		b.players[i].position = Vector2(256 + 256 * i, 640)
		b.players[i].dir = Vector2i.UP
		_add_enemy(b, "basic", Vector2(256 + 256 * i, 480), 20)
		far.append(_add_enemy(b, "basic", Vector2(256 + 256 * i, 320), 20))
	b.apply_item("pierce", 1)
	check(GameState.pierce_left == [0.0, 20.0], "N1 2P picks up pierce")
	b.try_fire_player(0)
	b.try_fire_player(1)
	await _frames(80)
	check(far[0].hp == 21 and far[1].hp == 20, "N1 only 2P bullets pierce, got %d %d" % [far[0].hp, far[1].hp])
	GameState.stars = [0, 3]
	b.try_fire_player(0)
	b.try_fire_player(1)
	check(b.bullets.filter(func(x: Bullet) -> bool: return x.player_index == 1).size() == 4 and b.bullets.size() == 5, "T1 2P fires by own level")
	await _frames(80)
	b.apply_item("boat", 1)
	check(GameState.boat == [false, true], "N5 2P picks up boat")
	GameState.boat = [true, true]
	b.players[1].shield = 0
	b.players[1].invincible_timer = 0.0
	_enemy_bullet(b, b.players[1].get_center())
	await _frames(2)
	check(GameState.boat == [true, false], "N5 hit on 2P only costs 2P boat")
	GameState.boat[0] = false
	GameState.boat[1] = true
	b.players[0].shield = 0
	b.players[0].invincible_timer = 0.0
	_enemy_bullet(b, b.players[0].get_center())
	await _frames(2)
	check(GameState.lives == [4, 5] and GameState.boat == [false, true], "N5 1P without boat is destroyed")
	b.players[0].hedgehog_timer = 15.0
	b.players[1].hedgehog_timer = 5.0
	GameState.pierce_left[1] = 12.0
	await _frames(1)
	check(b.hud._gear_vals[0].text == "刺猬 15" and b.hud._gear_vals[1].text == "击穿 12 刺猬 5 船", "N4 HUD shows own gear and time")
	GameState.pierce_left = [15.0, 15.0]
	GameState.boat = [true, true]
	GameState.stars = [4, 4]
	b._kill_player(b.players[1])
	check(GameState.pierce_left == [15.0, 0.0] and GameState.boat == [true, false] and GameState.stars == [4, 4], "C3 2P death only resets 2P")
	check(b.players[1].hedgehog_timer == 0.0 and b.players[0].hedgehog_timer > 14.0, "N4 hedgehog lost on death")
	await _free_coop(b)

func test_settings_effects() -> void:
	var values := {"enemy_hp_min": 7, "enemy_hp_max": 7, "super_time": 20, "pierce_time": 40, "clock_time": 25, "shovel_time": 30, "hedgehog_time": 35, "drop_chance": 100, "start_lives": 2, "base_hp": 9, "boss_hp_percent": 50, "speed_level": 6, "hit_feel": 3}
	GameState.set_setting("enemy_hp_max", values["enemy_hp_max"])
	for key: String in values:
		GameState.set_setting(key, values[key])
	GameState.settings = {}
	GameState.load_settings()
	check(GameState.settings == values, "N6 all settings persist")
	var fresh: Node = load("res://scripts/game_state.gd").new()
	fresh.settings_path = GameState.settings_path
	add_child(fresh)
	check(fresh.settings == values, "N6 settings load at startup")
	fresh.queue_free()
	var b := _make_battle(1, 909)
	await _frames(2)
	check(GameState.lives == [2, 2] and GameState.base_hp == 9 and is_equal_approx(b.players[0].speed, 256.0), "N6 lives, base, speed")
	var spawned: Array = b.tanks.filter(func(t: Tank) -> bool: return not t.is_player)
	check(spawned.size() == 1 and spawned[0].hp == 8, "N6 enemy hp range")
	for row: Array in [["clock", "clock_timer", 25.0], ["shovel", "shovel_timer", 30.0]]:
		b.apply_item(row[0], 0)
		check(is_equal_approx(b.get(row[1]), row[2]), "N6 %s time" % row[0])
	b.apply_item("super", 0)
	b.apply_item("pierce", 0)
	b.apply_item("hedgehog", 0)
	check(b.players[0].super_timer == 20.0 and GameState.pierce_left[0] == 40.0 and is_equal_approx(b.players[0].hedgehog_timer, 35.0), "N6 super, pierce and hedgehog time")
	_open_field(b)
	for _i in range(20):
		b.hit_enemy(_add_enemy(b, "basic", Vector2(256, 256), 0))
	check(b.items.size() == 20, "N6 100% drop")
	GameState.set_setting("drop_chance", 0)
	for _i in range(50):
		b.hit_enemy(_add_enemy(b, "basic", Vector2(256, 256), 0))
	check(b.items.size() == 20, "N6 0% drop")
	await _free_battle(b)
	var b2 := _make_battle(10, 910)
	check(b2.boss.hp == 500, "N6 boss percent")
	GameState.forced_boss_hp = 20
	b2.load_stage(10)
	check(b2.boss.hp == 20, "N6 --boss-hp ignores percent")
	GameState.apply_args(PackedStringArray(["--boss-hp=99999"]))
	check(GameState.forced_boss_hp == 4000, "N7 boss hp clamp ignores percent")
	await _free_battle(b2)
	GameState.settings["enemy_hp_min"] = 0
	GameState.settings["enemy_hp_max"] = 0
	var b4 := _make_battle(19, 921)
	await _frames(2)
	for t: Tank in b4.tanks:
		check(t.is_player or t.max_hp == Tank.ENEMY_STATS[t.enemy_type]["hp"], "N6 enemy hp limit")
	await _free_battle(b4)
	GameState.settings["enemy_hp_max"] = 7
	GameState.settings["enemy_hp_min"] = 7

	check(GameState.apply_args(PackedStringArray(["--items=pierce,boat,hedgehog", "--base-hp=1", "--enemy-hp=2", "--stars=4", "--players=2", "--stage=3"])), "N7 args accepted")
	check(GameState.pierce_left == [40.0, 40.0] and GameState.boat == [true, true] and GameState.base_hp == 1 and GameState.stars == [4, 4], "N7 args beat settings")
	check(GameState.settings["base_hp"] == 9, "N7 args keep settings")
	var b3: Node2D = (load("res://scenes/battle.tscn") as PackedScene).instantiate()
	add_child(b3)
	await _frames(2)
	check(b3.players.all(func(p: Tank) -> bool: return p.hedgehog_timer > 34.0), "N7 hedgehog at start for both")
	check(b3.tanks.filter(func(t: Tank) -> bool: return not t.is_player)[0].hp == 3, "N7 --enemy-hp beats range")
	b3.load_stage(4)
	check(b3.players[0].hedgehog_timer == 0.0, "N7 hedgehog only first stage")
	await _free_battle(b3)
	GameState.new_game()
	check(GameState.pierce_left == [0.0, 0.0] and GameState.boat == [false, false] and GameState.base_hp == 9 and GameState.forced_enemy_hp == -1, "N7 restart clears args")
	check(GameState.apply_args(PackedStringArray(["--items=boat,tank"])) and GameState.boat == [true, true] and GameState.pierce_left == [0.0, 0.0], "N7 unknown item ignored")
	check(not GameState.apply_args(PackedStringArray(["--items=", "--base-hp=x", "--shield=3"])), "N7 invalid only")
	check(GameState.apply_args(PackedStringArray(["--base-hp=99"])) and GameState.base_hp == 10, "N7 base hp clamp")
	check(GameState.apply_args(PackedStringArray(["--base-hp=0"])) and GameState.base_hp == 1, "N7 base hp clamp low")

	var cfg := ConfigFile.new()
	for pair: Array in [["enemy_hp_min", 15], ["enemy_hp_max", 3], ["super_time", 12], ["pierce_time", 65], ["drop_chance", "x"], ["start_lives", 0], ["base_hp", 11], ["speed_level", 5]]:
		cfg.set_value("game", pair[0], pair[1])
	cfg.save(GameState.settings_path)
	GameState.load_settings()
	var expected := GameState.default_settings()
	expected["speed_level"] = 5
	check(GameState.settings == expected, "N6 bad values use defaults, good value kept")
	GameState.reset_settings()
	GameState.new_game()

func test_settings_menu() -> void:
	get_tree().current_scene = null
	get_tree().change_scene_to_file("res://scenes/title.tscn")
	var title: Node = await _wait_scene("title")
	await _tap_joy(JOY_BUTTON_DPAD_DOWN)
	await _tap_joy(JOY_BUTTON_DPAD_DOWN)
	await _tap_joy(JOY_BUTTON_A)
	var page: SettingsMenu = title.get_child(title.get_child_count() - 1)
	var keys: Array = GameState.SETTINGS.keys()
	check(page.sliders.keys() == keys and keys.size() == 13, "N8 all settings shown")
	check(page.get_child(0).get_combined_minimum_size().y <= 832.0, "N8 menu fits, got %s" % page.get_child(0).get_combined_minimum_size())
	check(page._value_lbls["hit_feel"].text == "中", "F1 hit feel shows the default level")
	for i in range(keys.size()):
		check(page.sliders[keys[i]].has_focus(), "N8 gamepad reaches %s" % keys[i])
		var spec: Dictionary = GameState.SETTINGS[keys[i]]
		await _tap_joy(JOY_BUTTON_DPAD_RIGHT)
		check(GameState.settings[keys[i]] == spec["default"] + spec["step"], "N8 gamepad raises %s" % keys[i])
		var shown: String = "强" if keys[i] == "hit_feel" else "%d%s" % [GameState.settings[keys[i]], spec["unit"]]
		check(page._value_lbls[keys[i]].text == shown, "N8 value shown for %s" % keys[i])
		await _tap_key(KEY_LEFT)
		await _tap_key(KEY_LEFT)
		check(GameState.settings[keys[i]] == maxi(spec["min"], spec["default"] - spec["step"]), "N8 keyboard lowers %s" % keys[i])
		await _tap_key(KEY_DOWN)
	GameState.load_settings()
	check(GameState.settings["boss_hp_percent"] == 90 and _has_label_text(page, "90%"), "N8 changes saved and shown")
	check(GameState.settings["hit_feel"] == 1 and page._value_lbls["hit_feel"].text == "弱", "F1 hit feel saved and shown")
	page.sliders["hit_feel"].value = 0
	check(GameState.settings["hit_feel"] == 0 and page._value_lbls["hit_feel"].text == "关", "F1 hit feel turns off")
	check(page.reset_button.has_focus(), "N8 reaches reset")
	await _tap_key(KEY_ENTER)
	check(GameState.settings == GameState.default_settings() and page.sliders["speed_level"].value == 3.0, "N8 reset restores all")
	GameState.load_settings()
	check(GameState.settings == GameState.default_settings(), "N8 reset is saved")
	page.sliders["enemy_hp_min"].value = 20
	check(GameState.settings["enemy_hp_min"] == 10 and page.sliders["enemy_hp_min"].value == 10.0, "N8 min stops at max")
	page.sliders["enemy_hp_max"].value = 4
	check(GameState.settings["enemy_hp_max"] == 10, "N8 max stops at min")
	GameState.reset_settings()
	await _tap_joy(JOY_BUTTON_DPAD_DOWN)
	check(page.back_button.has_focus(), "N8 reaches back")
	await _tap_joy(JOY_BUTTON_A)
	check(title.settings_button.has_focus() and title.settings_button.is_visible_in_tree() and not is_instance_valid(page), "N8 back returns to settings button")
	get_tree().current_scene.queue_free()
	get_tree().current_scene = null
	await _frames(2)

func _shot(b: Node2D, frames: int = 60) -> void:
	check(b.try_fire_player(0), "fires")
	await _frames(frames)

func _clear_bullets(b: Node2D) -> void:
	for blt: Bullet in b.bullets:
		blt.queue_free()
	b.bullets.clear()

func test_super_bullets() -> void:
	var b: Node2D = await _quiet_battle(1, 930)
	b.clock_timer = 99999.0
	var p: Tank = b.players[0]
	p.position = Vector2(256, 640)
	_place_item(b, "super", p.position)
	await _frames(1)
	check(p.super_timer == 10.0 and b.hud._gear_vals[0].text == "超级 10", "S1 pickup lasts 10s, HUD")
	var basic := _add_enemy(b, "basic", Vector2(256, 480), 5)
	await _shot(b)
	check(not is_instance_valid(basic), "S1 one bullet destroys 6 hp")
	var armor := _add_enemy(b, "armor", Vector2(256, 480), 9)
	await _shot(b)
	check(armor.hp == 3, "S1 armor tank loses 10, got %d" % armor.hp)
	b.tanks.erase(armor)
	armor.queue_free()
	for x in [8, 9]:
		b.terrain.set_cell(x, 16, "@")
	await _shot(b)
	check(b.terrain.get_cell(8, 16) == "@" and b.bullets.is_empty(), "S1 steel holds")
	for x in [8, 9]:
		b.terrain.set_cell(x, 16, ".")

	p.super_timer = 3.0
	b.apply_item("super", 0)
	check(p.super_timer == 10.0, "S1 pickup restarts timer")
	get_tree().paused = true
	await _frames(5)
	check(p.super_timer == 10.0, "S1 pause stops timer")
	get_tree().paused = false
	await _frames(60)
	check(absf(p.super_timer - 9.0) < 0.05, "S1 timer runs while clock freezes enemies, got %f" % p.super_timer)

	var near := _add_enemy(b, "basic", Vector2(256, 480), 20)
	var far := _add_enemy(b, "basic", Vector2(256, 320), 20)
	b.apply_item("pierce", 0)
	await _shot(b, 80)
	check(near.hp == 11 and far.hp == 11, "S2 piercing super costs each 10 once, got %d %d" % [near.hp, far.hp])
	GameState.pierce_left[0] = 0.0
	check(b.try_fire_player(0), "S1 fires before expiry")
	p.super_timer = 0.01
	await _frames(60)
	check(p.super_timer == 0.0 and near.hp == 1, "S1 bullet in flight keeps its damage, got %d" % near.hp)
	near.hp = 21
	await _shot(b)
	check(near.hp == 20, "S1 back to 1 after expiry")

	b.apply_item("super", 0)
	p.position = Vector2(384, 640)
	p.dir = Vector2i.DOWN
	await _shot(b)
	check(GameState.base_hp == 4, "S1 base loses 1")
	GameState.settings["super_time"] = 30
	b.apply_item("super", 0)
	check(p.super_timer == 30.0, "S1 follows setting")
	GameState.settings["super_time"] = 10
	b._kill_player(p)
	check(b.players[0].super_timer == 0.0, "S1 lost on death")
	b.apply_item("super", 0)
	b.load_stage(2)
	check(b.players[0].super_timer == 0.0, "S1 not kept next stage")
	await _free_battle(b)

	var b2: Node2D = await _quiet_battle(5, 931)
	b2.clock_timer = 99999.0
	b2.boss.position = Vector2(320, 256)
	b2.players[0].position = Vector2(352, 640)
	b2.apply_item("super", 0)
	await _shot(b2)
	check(b2.boss.hp == 490, "S1 boss loses 10 armor, got %d" % b2.boss.hp)
	await _free_battle(b2)

	var b3: Node2D = await _quiet_battle(1, 932, true)
	b3.apply_item("super", 1)
	check(b3.players[0].super_timer == 0.0 and b3.players[1].super_timer == 10.0, "S1 only picker")
	await _free_coop(b3)

func test_pierce_timer() -> void:
	var b: Node2D = await _quiet_battle(1, 940)
	b.clock_timer = 99999.0
	var p: Tank = b.players[0]
	p.position = Vector2(256, 736)
	_place_item(b, "pierce", p.position)
	await _frames(1)
	check(GameState.pierce_left[0] == 20.0, "P1 lasts 20s")
	var near := _add_enemy(b, "basic", Vector2(256, 560), 20)
	var far := _add_enemy(b, "basic", Vector2(256, 64), 20)
	check(b.try_fire_player(0) and not b.try_fire_player(0), "P1 no second row before a hit")
	var first: Bullet = b.bullets[0]
	while near.hp == 21 and b.bullets.has(first):
		check(b.player_group_count(0) == 1, "P1 row occupied until hit")
		await _frames(1)
	check(near.hp == 20 and b.bullets.has(first) and b.try_fire_player(0), "P1 can fire at first hit while bullet flies on")
	check(not b.try_fire_player(0), "P1 second row occupies again")
	await _frames(80)
	check(near.hp == 19 and far.hp == 19 and b.bullets.is_empty(), "P1 both rows pierce, got %d %d" % [near.hp, far.hp])

	GameState.rows[0] = 2
	check(b.try_fire_player(0), "P1 row A")
	await _frames(4)
	check(b.try_fire_player(0) and not b.try_fire_player(0), "P1 row B, limit 2")
	while near.hp == 19 and not b.bullets.is_empty():
		await _frames(1)
	check(b.player_group_count(0) == 1 and b.try_fire_player(0) and not b.try_fire_player(0), "P1 hit releases only its own row")
	await _frames(80)

	GameState.rows[0] = 1
	GameState.stars[0] = 4
	p.position = Vector2(212, 736)
	near.hp = 50
	check(b.try_fire_player(0), "P1 five bullets")
	while near.hp == 50 and not b.bullets.is_empty():
		await _frames(1)
	check(near.hp > 45 and b.bullets.size() == 5 and b.try_fire_player(0), "P1 any bullet of a row releases the row, hp=%d" % near.hp)
	await _frames(80)
	GameState.pierce_left[0] = 0.01
	await _frames(2)
	near.hp = 50
	check(GameState.pierce_left[0] == 0.0 and b.hud._gear_vals[0].text == "-", "P1 expires, HUD")
	check(b.try_fire_player(0) and not b.bullets[0].pierce, "P1 new bullets do not pierce after expiry")
	while near.hp == 50 and not b.bullets.is_empty():
		await _frames(1)
	check(not b.bullets.is_empty() and not b.try_fire_player(0), "P1 normal row stays occupied by remaining bullets")
	await _frames(80)
	GameState.stars[0] = 0

	GameState.pierce_left[0] = 7.0
	b.apply_item("pierce", 0)
	check(GameState.pierce_left[0] == 20.0, "P1 pickup restarts timer")
	GameState.settings["pierce_time"] = 30
	b.apply_item("pierce", 0)
	check(GameState.pierce_left[0] == 30.0, "P1 follows setting")
	GameState.settings["pierce_time"] = 20
	GameState.pierce_left[0] = 12.5
	b.load_stage(2)
	check(GameState.pierce_left[0] == 12.5, "P1 next stage keeps remaining time")
	await _frames(60)
	check(absf(GameState.pierce_left[0] - 11.5) < 0.05, "P1 keeps counting next stage, got %f" % GameState.pierce_left[0])
	b._kill_player(b.players[0])
	check(GameState.pierce_left[0] == 0.0, "P1 lost on death")
	await _free_battle(b)

	var b2: Node2D = await _quiet_battle(5, 941)
	b2.clock_timer = 99999.0
	b2.boss.position = Vector2(320, 256)
	b2.players[0].position = Vector2(290, 640)
	GameState.stars[0] = 4
	b2.apply_item("pierce", 0)
	check(b2.try_fire_player(0), "P1 fires at boss")
	while b2.boss.hp == 500 and not b2.bullets.is_empty():
		await _frames(1)
	check(b2.boss.hp > 495 and b2.bullets.size() == 5 - (500 - b2.boss.hp) and b2.try_fire_player(0), "P1 boss hit stops bullets, releases row, boss=%d" % b2.boss.hp)
	await _free_battle(b2)

	var b3: Node2D = await _quiet_battle(1, 942, true)
	GameState.pierce_left = [5.0, 9.0]
	await _frames(60)
	check(absf(GameState.pierce_left[0] - 4.0) < 0.05 and absf(GameState.pierce_left[1] - 8.0) < 0.05, "P1 each player counts down")
	await _free_coop(b3)

func test_bullet_rows() -> void:
	var b: Node2D = await _quiet_battle(1, 950, true)
	b.clock_timer = 99999.0
	for expected: Array in [[1, 1], [2, 1], [3, 1], [4, 1], [4, 2], [4, 3], [4, 4], [4, 5], [4, 6], [4, 7], [4, 8], [4, 9], [4, 10], [4, 10], [4, 10]]:
		b.apply_item("star", 0)
		check([GameState.stars[0], GameState.rows[0]] == expected, "R1 star pickup %s" % [expected])
	check(GameState.stars[1] == 0 and GameState.rows[1] == 1, "R1 stars only for picker")
	var p: Tank = b.players[0]
	var p2: Tank = b.players[1]
	p.position = Vector2(64, 736)
	p2.position = Vector2(64, 400)
	p2.dir = Vector2i.DOWN
	for x in range(0, 8):
		b.terrain.set_cell(x, 2, "@")
	for n in [1, 3, 10]:
		GameState.rows[0] = n
		for i in range(n):
			var before: int = b.bullets.size()
			check(b.try_fire_player(0), "R1 row %d of %d" % [i + 1, n])
			var row: Array = b.bullets.slice(before)
			check(row.size() == 5 and row.all(func(x: Bullet) -> bool: return x.group_id == row[0].group_id), "R1 one row of 5")
			await _frames(3)
		check(not b.try_fire_player(0) and b.player_group_count(0) == n, "R1 row %d blocked" % (n + 1))
		while b.player_group_count(0) == n:
			await _frames(1)
		check(b.try_fire_player(0) and not b.try_fire_player(0), "R1 one row gone, one more allowed, rows=%d" % n)
		await _frames(100)
		check(b.bullets.is_empty(), "R1 bullets end at steel")
	check(range(0, 8).all(func(x: int) -> bool: return b.terrain.get_cell(x, 2) == "@"), "R1 steel never breaks")
	check(p2.shield == 1 and GameState.lives == [5, 5], "R1 rows do not hurt teammate")

	GameState.rows = [3, 1]
	for _i in range(3):
		b.try_fire_player(0)
	check(not b.try_fire_player(0) and b.try_fire_player(1) and not b.try_fire_player(1), "R1 rows counted per player")
	check(b.bullets.size() == 16, "R1 2P still fires one bullet")
	await _frames(20)
	check(b.player_group_count(0) == 3 and b.player_group_count(1) == 1, "R1 teammates' bullets pass each other")
	_clear_bullets(b)

	GameState.rows[0] = 2
	for i in range(4):
		await _tap_key(KEY_K)
		check(b.player_group_count(0) == mini(i + 1, 2), "R1 K key stops at 2 rows")
	p.shield = 0
	p.invincible_timer = 0.0
	GameState.rows[1] = 4
	_enemy_bullet(b, p.get_center())
	await _frames(1)
	check(GameState.lives == [4, 5] and GameState.stars[0] == 4 and GameState.rows == [1, 4], "R1 death keeps bullets, resets own rows")
	check(not b.try_fire_player(0), "R1 old rows still count after respawn")
	_clear_bullets(b)
	b.apply_item("star", 0)
	check(GameState.rows == [2, 4], "R1 rows build up again")
	b.load_stage(2)
	check(GameState.stars == [4, 0] and GameState.rows == [2, 4], "R1 kept next stage")
	await _frames(1)
	check(b.hud._level_vals[0].text == "5×2" and b.hud._level_vals[1].text == "1×4", "R1 HUD")
	GameState.new_game()
	check(GameState.stars == [0, 0] and GameState.rows == [1, 1], "R1 new game starts from 1×1")
	await _free_coop(b)

func test_helmet() -> void:
	var b: Node2D = await _quiet_battle(1, 960)
	var p: Tank = b.players[0]
	check(p.shield == 1, "H2 stage start has shield")
	p.invincible_timer = 0.5
	b.apply_item("helmet", 0)
	check(p.shield == 1 and p.invincible_timer == 0.5, "H2 no stacking, no invincibility")
	p.shield = 0
	_place_item(b, "helmet", p.position)
	await _frames(1)
	check(p.shield == 1 and p.invincible_timer <= 0.5, "H2 pickup restores shield")
	await _frames(700)
	check(p.shield == 1 and p.invincible_timer == 0.0, "H2 shield has no time limit")
	_enemy_bullet(b, p.get_center())
	await _frames(1)
	check(p.shield == 0 and p.invincible_timer == 1.0 and GameState.lives[0] == 5, "H2 blocks one hit, then 1s invincible")
	p.invincible_timer = 0.0
	_enemy_bullet(b, p.get_center())
	await _frames(1)
	check(GameState.lives[0] == 4 and b.players[0].shield == 1, "H2 respawn has shield")
	b.players[0].shield = 0
	b.load_stage(2)
	check(b.players[0].shield == 1, "H2 next stage has shield")
	await _free_battle(b)

	var cfg := ConfigFile.new()
	cfg.set_value("game", "helmet_time", 30)
	cfg.set_value("game", "clock_time", 25)
	cfg.save(GameState.settings_path)
	GameState.load_settings()
	check(not GameState.settings.has("helmet_time") and GameState.settings["clock_time"] == 25, "N6 old helmet setting ignored")
	GameState.save_settings()
	cfg.clear()
	cfg.load(GameState.settings_path)
	check(not cfg.has_section_key("game", "helmet_time") and cfg.get_value("game", "clock_time") == 25, "N6 old helmet setting dropped on save")
	GameState.reset_settings()

func test_bombs() -> void:
	var b: Node2D = await _quiet_battle(1, 970, true)
	b.clock_timer = 99999.0
	_add_enemy(b, "basic", Vector2(256, 256), 9)
	_add_enemy(b, "armor", Vector2(512, 256), 9)
	check(not b.try_bomb(0) and GameState.bombs == [0, 0] and b._enemy_count() == 2, "K1 nothing without bombs")
	_place_item(b, "grenade", b.players[0].position)
	await _frames(1)
	b.apply_item("grenade", 0)
	b.apply_item("grenade", 1)
	await _frames(1)
	check(GameState.bombs == [2, 1] and b._enemy_count() == 2, "K1 pickup only counts")
	check(b.hud._bomb_vals[0].text == "2" and b.hud._bomb_vals[1].text == "1", "K1 HUD")
	check(b.try_bomb(0) and GameState.bombs == [1, 1] and b._enemy_count() == 0, "K1 costs one, destroys minions")
	check(GameState.score == 500 and GameState.kills == {"basic": 1, "armor": 1}, "K1 scores")
	check(b.players[0] != null and b.players[1] != null and GameState.lives == [5, 5], "K1 players unharmed")
	b.load_stage(2)
	check(GameState.bombs == [1, 1], "K1 kept next stage")
	b._kill_player(b.players[0])
	check(GameState.bombs == [0, 1], "K1 death clears own bombs")
	GameState.bombs[0] = 98
	for expected in [99, 99]:
		b.apply_item("grenade", 0)
		check(GameState.bombs[0] == expected, "K1 limit 99")
	GameState.lives[1] = 1
	b._kill_player(b.players[1])
	GameState.bombs[1] = 1
	check(not b.try_bomb(1) and GameState.bombs[1] == 1, "K1 out player cannot bomb")
	GameState.new_game()
	check(GameState.bombs == [0, 0], "K1 new game has none")
	await _free_coop(b)

	var b2: Node2D = await _quiet_battle(1, 971)
	_add_enemy(b2, "basic", Vector2(256, 256), 0)
	b2.spawn_queue.clear()
	GameState.bombs[0] = 1
	b2.try_bomb(0)
	await _frames(200)
	check(b2.outcome == b2.Outcome.CLEAR, "K1 bombing the last enemy clears")
	await _free_battle(b2)

func _check_bomb_press(b: Node2D, who: int, send: Callable, label: String) -> void:
	GameState.bombs = [5, 5]
	_add_enemy(b, "basic", Vector2(256, 64), 0)
	send.call(true)
	await _frames(4)
	send.call(false)
	await _frames(2)
	check(GameState.bombs[who] == 4 and GameState.bombs[1 - who] == 5 and b._enemy_count() == 0, "K2 %s, bombs=%s" % [label, GameState.bombs])

func test_bomb_keys() -> void:
	var b: Node2D = await _quiet_battle(1, 972)
	b.clock_timer = 99999.0
	await _check_bomb_press(b, 0, func(on: bool) -> void: _send_key(KEY_L, on), "single L")
	await _check_bomb_press(b, 0, func(on: bool) -> void: _send_joy_button(JOY_BUTTON_B, on), "single pad B")
	check(b.bullets.is_empty(), "K2 bomb keys do not fire")
	await _tap_joy(JOY_BUTTON_A)
	check(GameState.bombs[0] == 4 and b.player_group_count(0) == 1, "K2 pad A only fires")
	GameState.bombs[0] = 0
	_add_enemy(b, "basic", Vector2(256, 64), 0)
	await _tap_key(KEY_L)
	check(GameState.bombs[0] == 0 and b._enemy_count() == 1, "K2 key does nothing at 0")
	await _free_battle(b)

	var b2: Node2D = await _quiet_battle(1, 973, true)
	b2.clock_timer = 99999.0
	await _check_bomb_press(b2, 0, func(on: bool) -> void: _send_key(KEY_L, on), "1P L")
	await _check_bomb_press(b2, 1, func(on: bool) -> void: _send_key(KEY_KP_ENTER, on), "2P keypad Enter")
	var ids: Array[int] = [0, 1]
	GameState.assign_pads(ids)
	for device in ids:
		await _check_bomb_press(b2, GameState.pads.find(device), func(on: bool) -> void: _pad_button(device, JOY_BUTTON_B, on), "pad %d B" % device)
	check(b2.bullets.is_empty(), "K2 coop bomb keys do not fire")
	ids = []
	GameState.assign_pads(ids)
	await _free_coop(b2)

func _feel_battle(stage_num: int, seed_val: int, level: int, coop: bool = false) -> Node2D:
	var b: Node2D = await _quiet_battle(stage_num, seed_val, coop)
	b.clock_timer = 99999.0
	GameState.settings["hit_feel"] = level
	Sfx.play_counts.clear()
	return b

func _feel_sounds() -> Dictionary:
	var out := {}
	for event: StringName in [&"hit_light", &"kill_light", &"hit_boss", &"hit_super", &"kill_heavy", &"blast"]:
		if Sfx.play_counts.has(event):
			out[event] = Sfx.play_counts[event]
	return out

func _shoot_at(b: Node2D, target: Tank, dir: Vector2i, label: String) -> void:
	var p: Tank = b.players[0]
	p.position = target.get_center() - Vector2(32, 32) - Vector2(dir) * (target.size * 0.5 + 128.0)
	p.dir = dir
	var hp := target.hp
	Sfx.play_counts.clear()
	check(b.try_fire_player(0), label + " fires")
	for _i in range(40):
		await _frames(1)
		if not is_instance_valid(target) or target.hp < hp:
			return
	check(false, label + " bullet hits")

func _remove_tank(b: Node2D, t: Tank) -> void:
	b.tanks.erase(t)
	t.queue_free()

func _check_feel(b: Node2D, stop: float, amp: float, time: float, count: int, sounds: Dictionary, label: String) -> void:
	check(is_equal_approx(b.hitstop_timer, stop), "%s hitstop %f, got %f" % [label, stop, b.hitstop_timer])
	check(is_equal_approx(b.shake_amp, amp) and is_equal_approx(b.shake_time, time), "%s shake %f for %f, got %f %f" % [label, amp, time, b.shake_amp, b.shake_time])
	check(b.particles.size() == count, "%s particles %d, got %d" % [label, count, b.particles.size()])
	check(_feel_sounds() == sounds, "%s sounds %s, got %s" % [label, sounds, _feel_sounds()])

func _check_still(b: Node2D, label: String) -> void:
	check(b.hitstop_timer == 0.0 and b.shake_amp == 0.0 and b.shake_time == 0.0 and b.get_node("World").position == Vector2.ZERO and b._flash_overlay.color.a == 0.0 and b.particles.is_empty(), label + " leaves no effect behind")

func _feel_bomb(b: Node2D, index: int = 0) -> void:
	GameState.bombs[index] = 1
	check(b.try_bomb(index), "F bomb goes off")

func test_white_silhouette() -> void:
	var img := Image.create_empty(3, 1, false, Image.FORMAT_RGBA8)
	img.set_pixel(0, 0, Color8(200, 10, 10, 255))
	img.set_pixel(1, 0, Color8(0, 50, 0, 102))
	var out := Tank.white_silhouette(img)
	check(out.get_size() == Vector2i(3, 1) and [0, 1, 2].map(func(x: int) -> Color: return out.get_pixel(x, 0)) == [Color8(255, 255, 255, 255), Color8(255, 255, 255, 102), Color8(255, 255, 255, 0)], "F2 silhouette is white with the same alpha")
	check(img.get_pixel(0, 0) == Color8(200, 10, 10, 255), "F2 silhouette keeps the source image")

func test_feel_minion_hit() -> void:
	var b: Node2D = await _feel_battle(1, 1001, 2)
	for row: Array in [
		[Vector2i.UP, Vector2i.UP, 0, 16], [Vector2i.LEFT, Vector2i.LEFT, 0, 16], [Vector2i.DOWN, Vector2i.DOWN, 0, 16],
		[Vector2i.UP, Vector2i.DOWN, 5, 16],
		[Vector2i.UP, Vector2i.LEFT, 0, 32], [Vector2i.LEFT, Vector2i.DOWN, 0, 32], [Vector2i.DOWN, Vector2i.RIGHT, 0, 32],
		[Vector2i.UP, Vector2i.LEFT, 8, 8], [Vector2i.LEFT, Vector2i.DOWN, 8, 8], [Vector2i.DOWN, Vector2i.RIGHT, 8, 24],
	]:
		var dir: Vector2i = row[0]
		var label := "F2 shot %s at tank facing %s offset %d" % row.slice(0, 3)
		var start: Vector2 = Vector2(384, 384) + Vector2(dir.abs()) * row[2]
		var e := _add_enemy(b, "armor", start, 9)
		e.dir = row[1]
		b.particles.clear()
		await _shoot_at(b, e, dir, label)
		_check_feel(b, 0.0, 0.0, 0.0, 6, {&"hit_light": 1}, label)
		check(e.hp == 12 and is_equal_approx(e.hit_flash, 0.12), label + " costs 1 hp and flashes")
		for s: Dictionary in b.particles:
			check(s["pos"].is_equal_approx(start + Vector2(32, 32) - Vector2(dir) * 32.0) and s["vel"].normalized().dot(Vector2(-dir)) > 0.49 and s["size"] == 3.0, label + " small sparks fly back from the hit side")
		var want: Vector2 = start + Vector2(dir) * row[3]
		check(e.position.is_equal_approx(want), "%s ends at %s, got %s" % [label, want, e.position])
		var across := (row[1] as Vector2i).abs() != dir.abs()
		for _i in range(10):
			if across:
				b.move_tank(e, row[1], 1.0 / 60.0)
			await _frames(1)
		if across:
			check(e.position.distance_to(want) > 10.0, label + " keeps driving")
		check(is_equal_approx((e.position - want).dot(Vector2(dir)), 0.0), "%s stays knocked back, got %s" % [label, e.position])
		check(e.hit_flash == 0.0, label + " flash ends")
		_remove_tank(b, e)
		await _frames(20)
	check(b.particles.is_empty(), "F2 sparks expire")

	GameState.stars[0] = 4
	for row: Array in [[Vector2i.UP, 16], [Vector2i.LEFT, 32]]:
		var e := _add_enemy(b, "armor", Vector2(384, 384), 9)
		e.dir = row[0]
		await _shoot_at(b, e, Vector2i.UP, "F2 volley")
		await _frames(30)
		check(e.hp == 8 and e.position.is_equal_approx(Vector2(384, 384 - row[1])), "F2 five bullets push once facing %s, hp %d at %s" % [row[0], e.hp, e.position])
		_remove_tank(b, e)
	GameState.stars[0] = 0

	var spiked := _add_enemy(b, "armor", Vector2(384, 384), 9)
	b.players[0].position = Vector2(384, 450)
	b.players[0].hedgehog_timer = 0.1
	Sfx.play_counts.clear()
	await _frames(2)
	_check_feel(b, 0.0, 0.0, 0.0, 6, {&"hit_light": 1}, "F2 hedgehog")
	check(spiked.hp == 12 and spiked.hit_flash > 0.0 and spiked.position == Vector2(384, 384), "F2 hedgehog hit does not push")
	await _frames(40)

	GameState.settings["hit_feel"] = 0
	await _shoot_at(b, spiked, Vector2i.UP, "F1 switched off")
	_check_feel(b, 0.0, 0.0, 0.0, 0, {}, "F1 switched off")
	check(spiked.hit_flash == 0.0 and spiked.position == Vector2(384, 384), "F1 setting works on the next hit")
	await _free_battle(b)

func test_feel_minion_kill() -> void:
	var b: Node2D = await _feel_battle(1, 1002, 2)
	var e := _add_enemy(b, "basic", Vector2(384, 384), 0)
	await _shoot_at(b, e, Vector2i.UP, "F3 kill")
	_check_feel(b, 0.05, 3.0, 0.15, 14, {&"kill_light": 1}, "F3 kill")
	check(b.particles.all(func(d: Dictionary) -> bool: return d["pos"] == Vector2(416, 416) and not d["ring"]), "F3 debris starts at the tank")
	check(b._flash_overlay.color.a == 0.0, "F3 no screen flash")
	var draws := [0]
	b._effects_layer.draw.connect(func() -> void: draws[0] += 1)
	var clock: float = b.clock_timer
	await _frames(1)
	check(b.hitstop_timer > 0.0 and draws[0] > 0 and b.particles.size() == 14 and b._explosions.size() == 1, "F3b explosion and debris drawn in the first frozen frame, draws=%d" % draws[0])
	var frozen := 1
	while b.hitstop_timer > 0.0 and frozen < 20:
		check(b.clock_timer == clock, "F3 timers stand still in hitstop")
		await _frames(1)
		frozen += 1
	check(frozen in [3, 4] and b.clock_timer == clock, "F3 hitstop lasts about 0.05s, got %d frames" % frozen)
	await _frames(40)
	check(b.clock_timer < clock - 0.5, "F13 game goes on while the clock item is active")
	_check_still(b, "F13 kill during the clock item")
	await _free_battle(b)

func test_feel_knock_blocked() -> void:
	for facing: Vector2i in [Vector2i.LEFT, Vector2i.UP]:
		for kind: String in ["#", "@", "~", "edge", "base", "tank", "player", "gap"]:
			var label := "F4 %s facing %s" % [kind, facing]
			if kind == "gap" and facing == Vector2i.UP:
				continue
			var b: Node2D = await _feel_battle(1, 1003, 2, kind == "player")
			var start := Vector2(384, 384)
			var want := start
			var dir := Vector2i.RIGHT
			var face := facing
			match kind:
				"edge":
					start.x = 768.0
					want = start
				"base":
					start = Vector2(384, 704)
					want = start
					dir = Vector2i.DOWN
					face = Vector2i(facing.y, facing.x)
				"tank":
					_add_enemy(b, "basic", Vector2(448, 384), 5)
				"player":
					b.players[1].position = Vector2(448, 384)
				"gap":
					start.x = 378.0
			if kind in ["#", "@", "~", "gap"]:
				for y in [12, 13]:
					b.terrain.set_cell(14, y, "#" if kind == "gap" else kind)
			var e := _add_enemy(b, "armor", start, 9)
			e.dir = face
			await _shoot_at(b, e, dir, label)
			check(e.position.is_equal_approx(want), "%s stops at %s, got %s" % [label, want, e.position])
			check(e.hp == 12 and e.hit_flash > 0.0, label + " still flashes")
			_check_feel(b, 0.0, 0.0, 0.0, 6, {&"hit_light": 1}, label)
			if kind == "player":
				await _free_coop(b)
			else:
				await _free_battle(b)

func test_feel_boss() -> void:
	var b: Node2D = await _feel_battle(5, 1004, 2)
	var boss: Tank = b.boss
	boss.position = Vector2(320, 256)
	await _shoot_at(b, boss, Vector2i.UP, "F5 boss hit")
	_check_feel(b, 0.0, 0.0, 0.0, 10, {&"hit_boss": 1}, "F5 boss hit")
	check(boss.hp == 499 and boss.hit_flash > 0.0 and boss.position == Vector2(320, 256), "F5 boss flashes and stays")
	await _frames(40)

	boss.volley = 3
	await _shoot_at(b, boss, Vector2i.UP, "F6 crit")
	_check_feel(b, 0.12, 8.0, 0.3, 38, {&"kill_heavy": 1}, "F6 crit")
	check(boss.hp == 498 and boss.hit_flash > 0.0 and boss.position == Vector2(320, 256), "F6 crit does not push the boss")
	await _frames(60)

	await _free_battle(b)
	for pause: bool in [false, true]:
		b = await _feel_battle(5, 1004, 2)
		var label := "F6 last boss pause=%s" % pause
		b.boss.position = Vector2(320, 256)
		b.boss.hp = 1
		await _shoot_at(b, b.boss, Vector2i.UP, label)
		_check_feel(b, 0.12, 8.0, 0.3, 38, {&"kill_heavy": 1}, label)
		check(b.outcome == b.Outcome.NONE, label + " stage waits for the hitstop")
		GameState.lives[0] = 1
		b.players[0].shield = 0
		_enemy_bullet(b, b.players[0].position)
		var frozen := 0
		var shook := false
		var spread := 0.0
		if pause:
			await _tap_key(KEY_P)
			check(get_tree().paused and b.outcome == b.Outcome.NONE, label + " pauses")
			_send_key(KEY_P, true)
		while b.outcome == b.Outcome.NONE and frozen < 30:
			await _frames(1)
			frozen += 1
			shook = shook or b.get_node("World").position != Vector2.ZERO
			for d: Dictionary in b.particles:
				spread = maxf(spread, d["pos"].distance_to(Vector2(384, 320)))
		_send_key(KEY_P, false)
		if not pause:
			check(frozen in [7, 8] and shook and spread > 75.0, "F6 last boss hitstop shows shake and flying debris for about 0.12s, got %d frames, spread %f" % [frozen, spread])
		check(b.outcome == b.Outcome.CLEAR and GameState.lives[0] == 1, label + " does not change the outcome")
		_check_still(b, label)
		await _free_battle(b)

func test_feel_bomb() -> void:
	var b: Node2D = await _feel_battle(5, 1005, 2)
	var boss: Tank = b.boss
	boss.position = Vector2(320, 256)
	for volley in [0, 3]:
		for x in [0, 128, 640]:
			_add_enemy(b, "armor", Vector2(x, 384), 3)
		boss.hp = 200
		boss.volley = volley
		Sfx.play_counts.clear()
		_feel_bomb(b)
		_check_feel(b, 0.15, 12.0, 0.4, 35 if volley == 0 else 63, {&"hit_boss" if volley == 0 else &"kill_heavy": 1, &"blast": 1}, "F7 bomb volley=%d" % volley)
		check(is_equal_approx(b._flash_overlay.color.a, 0.6), "F7 screen flash")
		check(b.particles.filter(func(d: Dictionary) -> bool: return d["ring"]).size() == 1, "F7 one shock wave")
		check(boss.hp == 150 and boss.hit_flash > 0.0 and boss.position == Vector2(320, 256) and b._enemy_count() == 0, "F8 bomb costs the boss 50 and does not push it")
		await _frames(3)
		check(b.hitstop_timer > 0.0 and b._flash_overlay.color.a < 0.6 and b._flash_overlay.color.a > 0.0, "F7 flash fades in hitstop")
		await _frames(60)
		_check_still(b, "F7 bomb")

	boss.position = Vector2(0, 0)
	b.players[0].position = Vector2(384, 384)
	var moves := {}
	for row: Array in [[Vector2(192, 384), Vector2i.LEFT], [Vector2(576, 384), Vector2i.RIGHT], [Vector2(384, 192), Vector2i.UP], [Vector2(384, 576), Vector2i.DOWN], [Vector2(480, 640), Vector2i.DOWN], [Vector2(640, 640), Vector2i.RIGHT]]:
		var e := _add_enemy(b, "armor", row[0], 3)
		e.dir = row[1]
		moves[e] = row[0] + Vector2(row[1]) * 16.0
	b._knock_survivors(b.players[0].get_center())
	for e: Tank in moves:
		check(e.position.is_equal_approx(moves[e]), "F8 survivor pushed to %s, got %s" % [moves[e], e.position])
	check(boss.position == Vector2(0, 0) and b.players[0].position == Vector2(384, 384), "F8 boss and player are not pushed")
	await _free_battle(b)

func test_feel_super() -> void:
	for stage in [1, 5]:
		var b: Node2D = await _feel_battle(stage, 1006, 2)
		var e: Tank = b.boss if stage == 5 else _add_enemy(b, "armor", Vector2(384, 384), 20)
		var start := Vector2(384, 384)
		e.position = start
		e.hp = 30
		b.players[0].super_timer = 99.0
		var label := "F9 super at stage %d" % stage
		await _shoot_at(b, e, Vector2i.UP, label)
		_check_feel(b, 0.06, 5.0, 0.2, 14, {&"hit_super": 1}, label)
		check(b.particles.all(func(d: Dictionary) -> bool: return d["size"] == 6.0), label + " big sparks")
		check(e.hp == 20 and e.position == (start if stage == 5 else start + Vector2(0, -16)), "%s pushes only minions, got %s" % [label, e.position])
		await _frames(2)
		check(b.hitstop_timer > 0.0 and is_equal_approx(e.hit_flash, 0.12), label + " stays white in hitstop")
		await _frames(60)
		e.hp = 10
		await _shoot_at(b, e, Vector2i.UP, label + " kill")
		_check_feel(b, 0.15, 12.0, 0.4, 25, {&"blast": 1}, label + " kill")
		check(b.particles.filter(func(d: Dictionary) -> bool: return d["ring"]).size() == 1 and b._flash_overlay.color.a == 0.0, label + " kill has a shock wave, no screen flash")
		await _free_battle(b)

func test_feel_off() -> void:
	var b: Node2D = await _feel_battle(5, 1007, 0)
	var boss: Tank = b.boss
	boss.position = Vector2(576, 256)
	for is_super: bool in [false, true]:
		b.players[0].super_timer = 99.0 if is_super else 0.0
		for row: Array in [["armor", 20], ["basic", 0], ["boss", 0], ["crit", 0]]:
			var label := "F10 off %s super=%s" % [row[0], is_super]
			var e: Tank = boss if row[0] in ["boss", "crit"] else _add_enemy(b, row[0], Vector2(256, 384), row[1])
			boss.volley = 3 if row[0] == "crit" else 0
			var start := e.position
			await _shoot_at(b, e, Vector2i.UP, label)
			_check_feel(b, 0.0, 0.0, 0.0, 0, {}, label)
			_check_still(b, label)
			if is_instance_valid(e):
				check(e.hit_flash == 0.0 and e.position == start, label + " no flash, no push")
				if e != boss:
					_remove_tank(b, e)
	_add_enemy(b, "basic", Vector2(256, 384), 0)
	Sfx.play_counts.clear()
	_feel_bomb(b)
	_check_feel(b, 0.0, 0.0, 0.0, 0, {}, "F10 off bomb")
	_check_still(b, "F10 off bomb")
	check(boss.hit_flash == 0.0, "F10 off bomb no flash")
	b.players[0].super_timer = 0.0
	boss.hp = 1
	await _shoot_at(b, boss, Vector2i.UP, "F10 off boss kill")
	check(b.outcome == b.Outcome.CLEAR, "F10 off clears in the same frame as before")
	await _free_battle(b)

func test_feel_levels() -> void:
	var b: Node2D = await _feel_battle(1, 1008, 1)
	for row: Array in [[1, 0.075, 6.0, 13, 0.3], [2, 0.15, 12.0, 25, 0.6], [3, 0.225, 18.0, 37, 0.9]]:
		GameState.settings["hit_feel"] = row[0]
		Sfx.play_counts.clear()
		_feel_bomb(b)
		_check_feel(b, row[1], row[2], 0.4, row[3], {&"blast": 1}, "F11 bomb at level %d" % row[0])
		check(is_equal_approx(b._flash_overlay.color.a, row[4]), "F11 screen flash at level %d" % row[0])
		await _frames(60)
	await _free_battle(b)

func test_feel_coop() -> void:
	var b: Node2D = await _feel_battle(1, 1009, 2, true)
	var p1: Tank = b.players[0]
	var p2: Tank = b.players[1]
	p1.super_timer = 99.0
	for row: Array in [[KEY_K, KEY_KP_0], [KEY_L, KEY_KP_ENTER]]:
		var bombs: bool = row[0] == KEY_L
		p2.position = Vector2(640, 640)
		await _shoot_at(b, _add_enemy(b, "basic", Vector2(256, 256), 0), Vector2i.UP, "F12 kill")
		check(is_equal_approx(b.hitstop_timer, 0.15), "F12 1P kill starts hitstop")
		GameState.bombs = [2, 2]
		var at := [p1.position, p2.position]
		var keys: Array = [KEY_D, KEY_RIGHT] + row
		for key: Key in keys:
			_send_key(key, true)
		await _frames(3)
		for key: Key in row:
			_send_key(key, false)
		await _frames(3)
		check(b.hitstop_timer > 0.0 and [p1.position, p2.position] == at and b.bullets.is_empty() and GameState.bombs == [2, 2], "F12 both players freeze, bombs=%s" % bombs)
		while b.hitstop_timer > 0.0:
			await _frames(1)
		await _frames(1)
		if bombs:
			check(GameState.bombs == [1, 1], "F12 both bomb presses kept, got %s" % [GameState.bombs])
		else:
			check(b.bullets.map(func(s: Bullet) -> int: return s.player_index) == [0, 1], "F12 both fire presses kept")
		await _frames(30)
		check(p1.position.x > at[0].x + 20.0 and p2.position.x > at[1].x + 20.0 and b.hitstop_timer == 0.0, "F12 both players drive on")
		check(GameState.bombs == ([1, 1] if bombs else [2, 2]) and b._next_group_id == (4 if bombs else 3), "F12 each press counts once, groups=%d" % b._next_group_id)
		_send_key(KEY_D, false)
		_send_key(KEY_RIGHT, false)
		_clear_bullets(b)
		await _frames(40)
	await _free_coop(b)

func test_feel_cleanup() -> void:
	var b: Node2D = await _feel_battle(1, 1010, 2)
	_feel_bomb(b)
	await _tap_key(KEY_K)
	check(b.hitstop_timer > 0.0 and b.bullets.is_empty(), "F13 fire pressed in hitstop")
	_send_key(KEY_P, true)
	await _frames(2)
	check(get_tree().paused and b.get_node("PauseOverlay").visible, "F13 pause works in hitstop")
	_check_still(b, "F13 pause")
	_send_key(KEY_P, false)
	await _frames(3)
	_check_still(b, "F13 while paused")
	await _tap_key(KEY_P)
	var clock: float = b.clock_timer
	await _frames(5)
	check(not get_tree().paused and b.clock_timer < clock and b.bullets.is_empty(), "F13 resumes without hitstop or old presses")

	_feel_bomb(b)
	var shaken := 0
	for _i in range(30):
		await _frames(1)
		var offset: Vector2 = b.get_node("World").position
		shaken += int(offset != Vector2.ZERO)
		check(absf(offset.x) <= 12.0 and absf(offset.y) <= 12.0 and b.hud.position == Vector2(832, 0) and b.get_node("PauseOverlay").position == Vector2.ZERO, "F13 only the field shakes, got %s" % offset)
	check(shaken >= 20 and b.shake_time == 0.0 and b.get_node("World").position == Vector2.ZERO, "F13 field returns after the shake, shaken=%d" % shaken)
	await _frames(20)

	_feel_bomb(b)
	_add_enemy(b, "basic", Vector2(64, 64), 0)
	await _frames(2)
	check(b.particles.size() == 25 and b.get_node("World").position != Vector2.ZERO, "F13 effects run before loading a stage")
	b.load_stage(2)
	_check_still(b, "F13 load_stage")
	_open_field(b)
	b.spawn_timer = 99999.0
	GameState.base_hp = 1
	_feel_bomb(b)
	_enemy_bullet(b, b.terrain.get_base_rect().position)
	for _i in range(20):
		await _frames(1)
		if b.outcome != b.Outcome.NONE:
			break
	check(b.outcome == b.Outcome.BASE_DESTROYED, "F13 base lost while effects run")
	_check_still(b, "F13 game over")
	await _frames(5)
	_check_still(b, "F13 after game over")
	await _free_battle(b)

func test_feel_no_pileup() -> void:
	var b: Node2D = await _feel_battle(5, 1011, 2)
	for i in range(6):
		_add_enemy(b, "basic", Vector2(i * 64, 384), 0)
	var clock: float = b.clock_timer
	_feel_bomb(b)
	check(is_equal_approx(b.hitstop_timer, 0.15), "F14 one bomb, one hitstop")
	await _frames(21)
	check(b.hitstop_timer == 0.0 and b.clock_timer < clock - 0.1, "F14 game goes on after 20 frames")
	await _frames(40)

	_feel_bomb(b)
	await _frames(12)
	check(b.hitstop_timer == 0.0 and b.shake_time > 0.0, "F14 bomb hitstop is over")
	b._damage_enemy(_add_enemy(b, "basic", Vector2(384, 384), 0), 1)
	check(b.hitstop_timer == 0.0 and b.shake_amp == 12.0, "F14 weaker kill right after the bomb adds nothing")
	await _frames(60)
	b._damage_enemy(_add_enemy(b, "basic", Vector2(384, 384), 0), 1)
	_feel_bomb(b)
	check(is_equal_approx(b.hitstop_timer, 0.15) and b.shake_amp == 12.0, "F14 stronger bomb replaces the kill hitstop")
	await _frames(60)

	for level in [2, 3]:
		GameState.settings["hit_feel"] = level
		var frozen := 0
		var most := 0
		for i in range(60):
			if i % 2 == 0:
				b._damage_enemy(_add_enemy(b, "basic", Vector2(384, 384), 0), 1)
			frozen += int(b.hitstop_timer > 0.0)
			most = maxi(most, b.particles.size())
			await _frames(1)
		check(frozen > 0 and frozen <= 21, "F14 fast kills freeze at most 0.35s per second at level %d, got %d frames" % [level, frozen])
		check(most == 160, "F14 particles stop at 160 at level %d, got %d" % [level, most])
		await _frames(60)
	await _free_battle(b)

	var b2: Node2D = await _feel_battle(40, 1013, 3)
	for boss: Tank in b2.bosses:
		boss.volley = 3
	_feel_bomb(b2)
	check(b2.particles.size() == 160 and b2.particles.filter(func(d: Dictionary) -> bool: return d["ring"]).size() == 1, "F14 shock wave is kept when particles are full")
	await _free_battle(b2)

func _feel_script(stage_num: int, level: int) -> Array:
	var b: Node2D = await _feel_battle(stage_num, 1012, level)
	var out := []
	var targets: Array[Tank] = [_add_enemy(b, "armor", Vector2(256, 320), 2), _add_enemy(b, "basic", Vector2(256, 128), 3)]
	var aside := _add_enemy(b, "power", Vector2(640, 64), 4)
	if b.boss != null:
		b.boss.position = Vector2(448, 64)
	for x in [256, 480]:
		b.players[0].position = Vector2(x, 704)
		b.players[0].dir = Vector2i.UP
		for i in range(12):
			b.players[0].super_timer = 0.5 if i == 9 else 0.0
			await _shot(b, 80)
			out.append(targets.map(func(t: Variant) -> int: return t.hp if is_instance_valid(t) else 0))
	out.append([aside.hp, b.boss.hp if b.boss != null else 0])
	_feel_bomb(b)
	await _frames(60)
	_enemy_bullet(b, b.players[0].position)
	_enemy_bullet(b, Vector2(400, 780))
	await _frames(30)
	out.append([GameState.score, GameState.kills.duplicate(), GameState.base_hp, GameState.lives.duplicate(), b.outcome, b._enemy_count(), b.boss.hp if b.boss != null else 0])
	out.append([b.rng.state, b.items.map(func(it: Item) -> String: return it.kind)])
	await _free_battle(b)
	return out

func test_feel_keeps_rules() -> void:
	for stage in [1, 5]:
		var off: Array = await _feel_script(stage, 0)
		for level in [2, 3]:
			var on: Array = await _feel_script(stage, level)
			check(on == off, "F15 stage %d level %d same result as off:\n%s\n%s" % [stage, level, off, on])
		check(off[0] == [5, 4] and off[11] == [0, 0], "F15 script hits and kills both targets, got %s" % [off])

func test_start_args() -> void:
	for row: Array in [[-1, 0, 1], [0, 0, 1], [1, 1, 1], [2, 2, 1], [3, 3, 1], [4, 4, 1], [5, 4, 2], [6, 4, 3], [7, 4, 4], [8, 4, 5], [9, 4, 6], [10, 4, 7], [11, 4, 8], [12, 4, 9], [13, 4, 10], [14, 4, 10]]:
		check(GameState.apply_args(PackedStringArray(["--stars=%d" % row[0]])) and GameState.stars == [row[1], row[1]] and GameState.rows == [row[2], row[2]], "N7 --stars=%d" % row[0])
	for row: Array in [[-1, 0], [0, 0], [3, 3], [99, 99], [100, 99]]:
		check(GameState.apply_args(PackedStringArray(["--bombs=%d" % row[0]])) and GameState.bombs == [row[1], row[1]], "N7 --bombs=%d" % row[0])
	check(not GameState.apply_args(PackedStringArray(["--bombs=x"])) and GameState.bombs == [0, 0], "N7 bad --bombs ignored")

	GameState.settings["super_time"] = 25
	GameState.settings["pierce_time"] = 45
	var before := GameState.settings.duplicate()
	check(GameState.apply_args(PackedStringArray(["--stage=20", "--players=2", "--items=super,pierce", "--stars=9", "--bombs=3", "--boss-hp=200"])), "N7 example accepted")
	var b: Node2D = (load("res://scenes/battle.tscn") as PackedScene).instantiate()
	add_child(b)
	check(b.players.all(func(p: Tank) -> bool: return p.super_timer == 25.0) and GameState.pierce_left == [45.0, 45.0], "N7 super and pierce for both, by settings")
	check(GameState.stage == 20 and b.bosses.map(func(t: Tank) -> int: return t.hp) == [200, 200] and GameState.stars == [4, 4] and GameState.rows == [6, 6] and GameState.bombs == [3, 3], "N7 example values")
	check(GameState.settings == before, "N7 args keep settings")
	b.load_stage(1)
	check(b.players.all(func(p: Tank) -> bool: return p.super_timer == 0.0) and GameState.pierce_left == [45.0, 45.0], "N7 super only first stage, pierce continues")
	await _free_battle(b)
	GameState.apply_args(PackedStringArray(["--items=super,pierce", "--stars=9", "--bombs=3"]))
	GameState.new_game()
	check(GameState.stars == [0, 0] and GameState.rows == [1, 1] and GameState.bombs == [0, 0] and GameState.pierce_left == [0.0, 0.0], "N7 restart clears args")
	var b2 := _make_battle(1, 980)
	check(b2.players[0].super_timer == 0.0, "N7 restart clears super")
	await _free_battle(b2)
	GameState.reset_settings()

func test_player_hud() -> void:
	for stage_num in [1, 5, 40]:
		for coop: bool in [false, true]:
			var b: Node2D = await _quiet_battle(stage_num, 990, coop)
			for i in range(GameState.players):
				b.players[i].super_timer = 60.0
				b.players[i].hedgehog_timer = 59.5
				GameState.pierce_left[i] = 59.5
				GameState.boat[i] = true
				GameState.stars[i] = 4
				GameState.rows[i] = 10
				GameState.bombs[i] = 99
			for t: Tank in b.bosses:
				t.hp = 4000 - t.boss_index
			await _frames(3)
			if stage_num == 40:
				check(b.hud._boss_vals.map(func(x: Label) -> String: return x.text) == ["4000", "3999", "3998", "3997"] and b.hud._boss_bars.map(func(x: ProgressBar) -> float: return x.value) == [4000.0, 3999.0, 3998.0, 3997.0], "H1 a row for each boss")
				check((b.hud._boss_vals + b.hud._boss_bars).all(func(x: Control) -> bool: return x.size.y >= x.get_minimum_size().y and x.size.y >= 10.0), "H1 boss rows not cut off")
			var box: VBoxContainer = b.hud.get_child(1)
			var need := box.get_combined_minimum_size()
			print("hud stage %d players %d: %s" % [stage_num, GameState.players, need])
			check(box.position.y + need.y <= 832.0 and need.x <= 132.0, "H3 HUD fits stage %d coop=%s, got %s" % [stage_num, coop, need])
			for i in range(GameState.players):
				check(b.hud._level_vals[i].text == "5×10" and b.hud._bomb_vals[i].text == "99", "H3 bullets and bombs")
				check(b.hud._gear_vals[i].text == "超级 60 击穿 60 刺猬 60 船", "H3 gear, got %s" % b.hud._gear_vals[i].text)
				check(b.hud._gear_vals[i].get_visible_line_count() == b.hud._gear_vals[i].get_line_count(), "H3 gear not cut off")
			await _free_battle(b)
			GameState.players = 1

func test_page_guard() -> void:
	for row: Array in [["stage_clear", "stage_intro"], ["game_over", "stage_intro"], ["victory", "stage_intro"]]:
		for key: Key in [KEY_KP_ENTER, KEY_ENTER]:
			GameState.new_game()
			get_tree().current_scene = null
			get_tree().change_scene_to_file("res://scenes/%s.tscn" % row[0])
			var page := await _wait_scene(row[0])
			if page == null:
				return
			await _tap_key(key)
			await _frames(3)
			check(get_tree().current_scene == page, "G10 %s ignores key %d at once" % [row[0], key])
			await _frames(15)
			await _tap_key(key)
			await _frames(2)
			check(get_tree().current_scene == page, "G10 %s ignores key %d at 0.4s" % [row[0], key])
			await _frames(12)
			await _tap_key(key)
			await _wait_scene(row[1])
			get_tree().current_scene.queue_free()
			get_tree().current_scene = null
			await _frames(2)
	GameState.new_game()
