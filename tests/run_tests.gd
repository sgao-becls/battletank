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
	test_star_rules()
	test_shield_weights()
	test_shield_roll_sampling()
	test_maps()
	test_spawns()
	test_game_state_args()
	test_all_resources_load()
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
	check(StarRules.MAX_STARS == 7, "T1 MAX_STARS == 7")
	var expected := [
		[360.0, 1, false, 1],
		[600.0, 1, false, 1],
		[600.0, 2, false, 1],
		[600.0, 2, true, 1],
		[600.0, 2, true, 2],
		[600.0, 2, true, 3],
		[600.0, 2, true, 4],
		[600.0, 2, true, 5],
	]
	for s in range(expected.size()):
		var row: Array = expected[s]
		check(is_equal_approx(StarRules.bullet_speed(s), row[0]), "T1 speed s=%d" % s)
		check(StarRules.max_groups(s) == row[1], "T1 groups s=%d" % s)
		check(StarRules.can_break_steel(s) == row[2], "T1 steel s=%d" % s)
		check(StarRules.parallel_count(s) == row[3], "T1 parallel s=%d" % s)
	check(StarRules.parallel_count(8) == 5, "T1 parallel s=8 capped at 5")
	check(StarRules.parallel_count(10) == 5, "T1 parallel s=10 capped at 5")

func test_shield_weights() -> void:
	var prev_high := -1.0
	for s in range(1, 11):
		var w := ShieldRules.weights(s)
		check(w.size() == 11, "T2 size s=%d" % s)
		var total := 0
		for n in range(11):
			check(w[n] > 0, "T2 positive s=%d n=%d" % [s, n])
			total += w[n]
		check(total == 900, "T2 sum=900 s=%d" % s)
		if s == 1:
			var low_ratio := float(w[0] + w[1] + w[2]) / float(total)
			check(low_ratio >= 0.85, "T2 stage1 low>=0.85")
		var high_sum := 0
		for n in range(6, 11):
			high_sum += w[n]
		var high_ratio := float(high_sum) / float(total)
		check(high_ratio > prev_high, "T2 high ratio strictly increasing s=%d" % s)
		prev_high = high_ratio

func test_shield_roll_sampling() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 12345
	for s in range(1, 11):
		var seen: Dictionary = {}
		for _i in range(20000):
			var layer := ShieldRules.roll(s, rng)
			seen[layer] = true
		for n in range(11):
			check(seen.has(n), "T16 roll s=%d has layer %d" % [s, n])

func _bfs_reach(grid: Array[String], start: Vector2i) -> Dictionary:
	var visited: Dictionary = {start: true}
	var queue: Array[Vector2i] = [start]
	var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	while not queue.is_empty():
		var cur: Vector2i = queue.pop_front()
		for d in dirs:
			var nxt := cur + d
			if nxt.x < 0 or nxt.x > 24 or nxt.y < 0 or nxt.y > 24:
				continue
			if visited.has(nxt):
				continue
			var ok := true
			for dy in range(2):
				for dx in range(2):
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
	for s in range(1, 11):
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
		check(data["enemy_spawns"] == expected_spawns, "T8 enemy_spawns s=%d" % s)
		check(data["player_spawn"] == Vector2i(8, 24), "T8 player_spawn s=%d" % s)
		check(data["base_pos"] == Vector2i(12, 24), "T8 base_pos s=%d" % s)
		for pos: Vector2i in [Vector2i(0, 0), Vector2i(12, 0), Vector2i(24, 0), Vector2i(8, 24), Vector2i(12, 24)]:
			check(grid[pos.y].substr(pos.x + 1, 1) == ".", "T8 2x2 clear tr s=%d" % s)
			check(grid[pos.y + 1].substr(pos.x, 1) == ".", "T8 2x2 clear bl s=%d" % s)
			check(grid[pos.y + 1].substr(pos.x + 1, 1) == ".", "T8 2x2 clear br s=%d" % s)
		for by in range(23, 26):
			for bx in range(11, 15):
				if bx >= 12 and bx <= 13 and by >= 24 and by <= 25:
					continue
				check(grid[by].substr(bx, 1) == "#", "T8 base brick s=%d (%d,%d)" % [s, bx, by])
		for sp in expected_spawns:
			var reach := _bfs_reach(grid, sp)
			check(reach.has(Vector2i(12, 24)), "T8 reach base s=%d from %s" % [s, str(sp)])
			check(reach.has(Vector2i(8, 24)), "T8 reach player s=%d from %s" % [s, str(sp)])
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
		1: [[16, 4, 0, 0], ["star", "helmet", "grenade", "star"]],
		2: [[14, 4, 2, 0], ["shovel", "clock", "life", "star"]],
		3: [[12, 4, 2, 2], ["star", "grenade", "helmet", "star"]],
		4: [[10, 5, 3, 2], ["star", "clock", "shovel", "grenade"]],
		5: [[8, 5, 4, 3], ["star", "life", "helmet", "clock"]],
		6: [[7, 5, 4, 4], ["star", "grenade", "shovel", "star"]],
		7: [[5, 6, 4, 5], ["helmet", "star", "clock", "grenade"]],
		8: [[4, 5, 5, 6], ["star", "life", "shovel", "star"]],
		9: [[3, 5, 5, 7], ["helmet", "grenade", "star", "clock"]],
		10: [[2, 4, 6, 8], ["star", "shovel", "grenade", "life"]],
	}
	var drop_pos := [2, 7, 12, 17]
	for s in range(1, 11):
		var q: Array = LevelData.load_stage(s)["queue"]
		check(q.size() == 20, "T9 queue size=20 s=%d" % s)
		var counts := {"basic": 0, "fast": 0, "power": 0, "armor": 0}
		var drops: Array[String] = []
		for i in range(q.size()):
			var entry: Dictionary = q[i]
			var t: String = entry.get("type", "")
			if counts.has(t):
				counts[t] += 1
			if entry.has("drop"):
				check(i in drop_pos, "T9 drop at expected index s=%d i=%d" % [s, i])
				drops.append(entry["drop"])
			else:
				check(not (i in drop_pos), "T9 missing drop s=%d i=%d" % [s, i])
		var exp_counts: Array = expected[s][0]
		check(counts["basic"] == exp_counts[0], "T9 basic s=%d" % s)
		check(counts["fast"] == exp_counts[1], "T9 fast s=%d" % s)
		check(counts["power"] == exp_counts[2], "T9 power s=%d" % s)
		check(counts["armor"] == exp_counts[3], "T9 armor s=%d" % s)
		check(drops == expected[s][1], "T9 drops s=%d" % s)

func test_game_state_args() -> void:
	check(GameState.apply_args(PackedStringArray(["--stage=10", "--stars=7", "--shield=10"])), "T12 valid args return true")
	check(GameState.stage == 10 and GameState.stars == 7 and GameState.forced_shield == 10, "T12 valid args values")
	check(GameState.apply_args(PackedStringArray(["--stage=99", "--stars=20", "--shield=50"])), "T12 clamp high")
	check(GameState.stage == 10 and GameState.stars == 7 and GameState.forced_shield == 10, "T12 clamp high values")
	check(GameState.apply_args(PackedStringArray(["--stage=0", "--stars=-3", "--shield=-2"])), "T12 clamp low")
	check(GameState.stage == 1 and GameState.stars == 0 and GameState.forced_shield == 0, "T12 clamp low values")
	check(not GameState.apply_args(PackedStringArray(["--stage=abc", "--stars=1.5", "--shield=xyz"])), "T12 invalid args return false")
	check(GameState.stage == 1 and GameState.stars == 0 and GameState.forced_shield == -1, "T12 invalid args keep defaults")
	GameState.apply_args(PackedStringArray(["--stage=5", "--stars=4", "--shield=8"]))
	GameState.new_game()
	check(GameState.stage == 1 and GameState.stars == 0 and GameState.lives == 3 and GameState.score == 0 and GameState.forced_shield == -1, "T12 new_game resets")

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

func _add_enemy(b: Node2D, p_type: String, pos: Vector2, p_shield: int, p_drop: String = "") -> Tank:
	var e := Tank.new()
	e.setup_enemy(p_type, pos, p_shield, p_drop, b.rng)
	b.get_node("World/TanksLayer").add_child(e)
	b.tanks.append(e)
	return e

func test_battle_star_pickup_and_shield_hits() -> void:
	var b := _make_battle(1, 101)
	await get_tree().physics_frame
	_clear_enemies(b)

	for _i in range(7):
		b.apply_item("star")
	check(GameState.stars == 7 and StarRules.parallel_count(GameState.stars) == 5, "T1 pickup 7 stars -> 5 bullets")
	b.apply_item("star")
	check(GameState.stars == 7 and StarRules.parallel_count(GameState.stars) == 5, "T1 pickup 8th star capped at 7")

	var armor1 := _add_enemy(b, "armor", Vector2(256, 256), 1)
	b.hit_enemy(armor1)
	check(armor1.shield == 0 and armor1.hp == 4, "T3 1st hit: shield 0 hp 4")
	b.hit_enemy(armor1)
	check(armor1.shield == 0 and armor1.hp == 3, "T3 2nd hit: hp 3")

	_clear_enemies(b)
	for y in range(26):
		for x in range(26):
			b.terrain.set_cell(x, y, ".")
	var armor5 := _add_enemy(b, "armor", Vector2(256, 128), 3)
	b.player.position = Vector2(256, 256)
	b.player.dir = Vector2i.UP
	b.clock_timer = 10.0
	GameState.stars = 7
	check(b.try_fire_player(), "T4 fire 5 parallel bullets")
	check(b.bullets.size() == 5, "T4 5 bullets spawned")
	for _f in range(15):
		await get_tree().physics_frame
	check(armor5.shield == 0 and armor5.hp == 2, "T4 5 bullets hit 3-shield armor -> shield 0 hp 2")
	await _free_battle(b)

func test_battle_grenade_and_groups() -> void:
	var b := _make_battle(1, 102)
	await get_tree().physics_frame
	_clear_enemies(b)

	var armor10 := _add_enemy(b, "armor", Vector2(256, 256), 10)
	b.apply_item("grenade")
	check(not b.tanks.has(armor10), "T5 grenade destroys 10-shield armor")
	check(int(GameState.kills.get("armor", 0)) == 1, "T5 grenade counts armor kill")

	for y in range(26):
		for x in range(26):
			b.terrain.set_cell(x, y, ".")
	GameState.stars = 7
	b.player.position = Vector2(320, 700)
	b.player.dir = Vector2i.UP
	check(b.try_fire_player(), "T6 fire group 1")
	var g1_bullets: Array = b.bullets.duplicate()
	for i in range(1, g1_bullets.size()):
		var rem: Bullet = g1_bullets[i]
		b.bullets.erase(rem)
		rem.queue_free()
	check(b.player_group_count() == 1, "T6 1 bullet left still occupies 1 group")
	check(b.try_fire_player(), "T6 fire group 2")
	check(b.player_group_count() == 2, "T6 2 groups active")
	check(not b.try_fire_player(), "T6 cannot fire 3rd group when 1+5 bullets active")
	var last_g1: Bullet = g1_bullets[0]
	b.bullets.erase(last_g1)
	last_g1.queue_free()
	check(b.player_group_count() == 1, "T6 removing last bullet frees group")
	check(b.try_fire_player(), "T6 can fire after remnant disappears")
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
	b.player.position = Vector2(256, 320)
	b.player.dir = Vector2i.UP
	GameState.stars = 0
	b.try_fire_player()
	for _f in range(15):
		await get_tree().physics_frame
	check(b.terrain.get_cell(8, 8) == "." and b.terrain.get_cell(9, 8) == ".", "T7 both brick cells destroyed by bullet")

	b.terrain.set_cell(8, 8, "@")
	b.terrain.set_cell(9, 8, "@")
	GameState.stars = 2
	b.try_fire_player()
	for _f in range(15):
		await get_tree().physics_frame
	check(b.terrain.get_cell(8, 8) == "@" and b.terrain.get_cell(9, 8) == "@", "T7 2-star cannot break steel")

	GameState.stars = 3
	b.try_fire_player()
	for _f in range(15):
		await get_tree().physics_frame
	check(b.terrain.get_cell(8, 8) == "." and b.terrain.get_cell(9, 8) == ".", "T7 3-star breaks both steel cells")

	b.terrain.set_cell(8, 8, "~")
	b.terrain.set_cell(9, 8, "~")
	b.player.position = Vector2(256, 288)
	b.player.dir = Vector2i.UP
	check(not b.move_tank(b.player, Vector2i.UP, 1.0 / 60.0), "T7 river blocks tank")
	b.bullets.clear()
	b.try_fire_player()
	for _f in range(10):
		await get_tree().physics_frame
	check(b.bullets.size() == 1 and b.bullets[0].position.y < 256.0, "T7 bullet passes river")
	b.bullets[0].queue_free()
	b.bullets.clear()

	for gx in range(4, 12):
		for gy in range(4, 6):
			b.terrain.set_cell(gx, gy, "-")
	b.player.position = Vector2(128, 128)
	b.player.dir = Vector2i.RIGHT
	Input.action_press("move_right")
	for _f in range(4):
		await get_tree().physics_frame
	Input.action_release("move_right")
	var x_release: float = b.player.position.x
	for _f in range(10):
		await get_tree().physics_frame
	check(b.player.position.x > x_release, "T7 ice slides when key released")
	for _f in range(30):
		await get_tree().physics_frame
	var x_stopped: float = b.player.position.x
	await get_tree().physics_frame
	check(is_equal_approx(b.player.position.x, x_stopped), "T7 ice slide stops after 0.4s")

	b.player.position = Vector2(320, 480)
	b.player.dir = Vector2i.RIGHT
	Input.action_press("move_right")
	for _f in range(4):
		await get_tree().physics_frame
	Input.action_release("move_right")
	var x_sand: float = b.player.position.x
	for _f in range(10):
		await get_tree().physics_frame
	check(is_equal_approx(b.player.position.x, x_sand), "T7 normal ground does not slide")
	await _free_battle(b)

func test_battle_turn_alignment_no_overlap() -> void:
	var b := _make_battle(1, 104)
	await get_tree().physics_frame
	_clear_enemies(b)
	for y in range(26):
		for x in range(26):
			b.terrain.set_cell(x, y, ".")

	b.player.position = Vector2(128.0, 200.0)
	b.player.dir = Vector2i.DOWN
	var blocker := _add_enemy(b, "basic", Vector2(128.0, 132.0), 0)
	b.clock_timer = 10.0
	b.move_tank(b.player, Vector2i.RIGHT, 1.0 / 60.0)
	check(not b.player.get_rect().intersects(blocker.get_rect()), "Turn alignment does not overlap adjacent tank")
	check(is_equal_approx(b.player.position.y, 200.0), "Turn alignment skipped when it would hit tank")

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
	GameState.stars = 4
	GameState.lives = 3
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
				b.apply_item("grenade")
		elif on_screen >= 6 or (cur_q == 0 and on_screen > 0):
			b.apply_item("grenade")
		if b.outcome != b.Outcome.NONE:
			break
	check(cap_verified, "T10 reached 6 on-screen cap")
	check(max_seen <= 6, "T10 on-screen enemies <= 6")
	check(total_spawned == 20, "T10 total spawned == 20")
	check(b.outcome == b.Outcome.CLEAR, "T10 outcome == CLEAR")
	check(GameState.stars == 4 and GameState.lives == 3, "T11 clear preserves stars and lives")
	await _free_battle(b)

	var b2 := _make_battle(1, 106)
	await get_tree().physics_frame
	_clear_enemies(b2)
	GameState.stars = 5
	GameState.lives = 3
	b2.player.invincible_timer = 0.0
	b2._kill_player()
	check(GameState.stars == 0 and GameState.lives == 2, "T11 death resets stars to 0 and decrements lives")
	b2.clear_delay_timer = 0.001
	b2.terrain.base_alive = false
	await get_tree().physics_frame
	check(b2.outcome == b2.Outcome.BASE_DESTROYED, "T11 same-frame clear and base-destroyed -> BASE_DESTROYED")
	await _free_battle(b2)

func test_battle_items_and_pause() -> void:
	var b := _make_battle(1, 107)
	await get_tree().physics_frame
	_clear_enemies(b)

	var flasher := _add_enemy(b, "armor", Vector2(256, 256), 2, "star")
	b.hit_enemy(flasher)
	check(b.items.size() == 1 and b.items[0].kind == "star", "T13 flashing enemy drops on first hit")
	b.hit_enemy(flasher)
	check(b.items.size() == 1, "T13 flashing enemy drops only once")

	var lives_before := GameState.lives
	b.apply_item("life")
	check(GameState.lives == lives_before + 1, "T13 life +1")

	b.apply_item("helmet")
	check(b.player.invincible_timer >= 9.9, "T13 helmet sets 10s invincibility")
	var eb := Bullet.new()
	eb.setup(false, flasher, 0, b.player.get_center() - Vector2(4, 4), Vector2i.DOWN, 300.0, false)
	b.get_node("World/BulletsLayer").add_child(eb)
	b.bullets.append(eb)
	var lives_inv := GameState.lives
	await get_tree().physics_frame
	check(GameState.lives == lives_inv, "T13 helmet blocks enemy bullet damage")

	b.apply_item("clock")
	check(b.clock_timer >= 9.9, "T13 clock sets 10s freeze")
	var f_pos := flasher.position
	flasher.ai_fire_timer = 0.01
	for _f in range(10):
		await get_tree().physics_frame
	check(flasher.position == f_pos and b.bullets.is_empty(), "T13 clock freezes enemy move and fire")

	b.apply_item("shovel")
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
	var b1 := _make_battle(10, 108)
	var expected_queue: Array = b1.spawn_queue.duplicate(true)
	GameState.forced_shield = 10
	await get_tree().physics_frame
	var all_ten := true
	var spawned1 := 0
	var types_ok := true
	var drops_ok := true
	for _f in range(2400):
		await get_tree().physics_frame
		for t in b1.tanks:
			if not t.is_player:
				if t.shield != 10:
					all_ten = false
				if spawned1 < expected_queue.size():
					if t.enemy_type != expected_queue[spawned1].get("type", ""):
						types_ok = false
					if t.drop_item != expected_queue[spawned1].get("drop", ""):
						drops_ok = false
				spawned1 += 1
				b1.tanks.erase(t)
				t.queue_free()
				break
		if b1.spawn_queue.is_empty():
			break
	check(spawned1 == 20 and all_ten, "T16 forced_shield=10 spawns only 10-shield enemies")
	check(spawned1 == 20 and types_ok and drops_ok, "Stage 10 spawned enemies match queue type and drop in order")
	await _free_battle(b1)

	var b2 := _make_battle(10, 109)
	GameState.forced_shield = -1
	await get_tree().physics_frame
	var seen_shields: Dictionary = {}
	for _f in range(2400):
		await get_tree().physics_frame
		var copy: Array = b2.tanks.duplicate()
		for t in copy:
			if not t.is_player:
				seen_shields[t.shield] = true
				b2.tanks.erase(t)
				t.queue_free()
		if b2.spawn_queue.is_empty():
			break
	check(seen_shields.size() > 1, "T16 forced_shield=-1 stage 10 spawns varied shields")
	await _free_battle(b2)

func test_sfx_and_mute() -> void:
	var events: Array[StringName] = [
		&"fire", &"shield_break", &"armor_hit", &"explode", &"wall_hit",
		&"pickup", &"base_destroyed", &"stage_start", &"stage_clear", &"game_over", &"victory"
	]
	var hashes: Dictionary = {}
	for ev in events:
		check(Sfx.has_event(ev), "Sfx has event " + String(ev))
		var stream: AudioStreamWAV = Sfx.get_stream(ev)
		check(stream != null and stream.format == AudioStreamWAV.FORMAT_16_BITS and stream.mix_rate == 22050 and stream.data.size() > 0, "Sfx stream valid " + String(ev))
		if stream != null:
			hashes[hash(stream.data)] = true
		Sfx.play(ev)
	check(hashes.size() == events.size(), "All 11 Sfx streams are distinct")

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
	GameState.stars = 5
	GameState.lives = 4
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
	check(GameState.stage == 2 and GameState.stars == 5 and GameState.lives == 4 and GameState.score == 1200, "StageClear preserves stars, lives, score")
	GameState.stage = 10
	check(sc.advance_stage_target() == "res://scenes/victory.tscn", "StageClear stage 10 advances to Victory")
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

	var shooter := _add_enemy(b, "basic", Vector2(256, 64), 0, "")
	b.player.position = Vector2(256, 192)
	b.player.invincible_timer = 0.0
	GameState.lives = 3
	GameState.stars = 4
	var eb1 := Bullet.new()
	eb1.setup(false, shooter, 0, Vector2(284, 176), Vector2i.DOWN, 300.0, false)
	b.get_node("World/BulletsLayer").add_child(eb1)
	b.bullets.append(eb1)
	for _f in range(10):
		await get_tree().physics_frame
		if GameState.lives == 2:
			break
	check(GameState.lives == 2 and GameState.stars == 0 and b.player.invincible_timer > 0.0, "Real enemy bullet kills player, resets stars, respawns with invincibility")

	GameState.lives = 1
	b.player.position = Vector2(256, 192)
	b.player.invincible_timer = 0.0
	var eb2 := Bullet.new()
	eb2.setup(false, shooter, 0, Vector2(284, 176), Vector2i.DOWN, 300.0, false)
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
	b_base.terrain.set_cell(12, 23, ".")
	b_base.terrain.set_cell(13, 23, ".")
	var eb3 := Bullet.new()
	eb3.setup(false, null, 0, Vector2(12 * 32 + 28, 22 * 32), Vector2i.DOWN, 300.0, false)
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

	GameState.stars = 0
	b_act.player.position = Vector2(256, 256)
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
	check(b_act.items.is_empty() and GameState.stars == 1, "Player moving onto item picks it up and applies effect")

	var pb := Bullet.new()
	pb.setup(true, b_act.player, 1, Vector2(128, 256), Vector2i.RIGHT, 300.0, false)
	b_act.get_node("World/BulletsLayer").add_child(pb)
	b_act.bullets.append(pb)
	var eb4 := Bullet.new()
	eb4.setup(false, null, 0, Vector2(160, 256), Vector2i.LEFT, 300.0, false)
	b_act.get_node("World/BulletsLayer").add_child(eb4)
	b_act.bullets.append(eb4)
	for _f in range(15):
		await get_tree().physics_frame
		if b_act.bullets.is_empty():
			break
	check(b_act.bullets.is_empty(), "Player bullet and enemy bullet cancel each other")

	var e_fire := _add_enemy(b_act, "basic", Vector2(512, 128), 0, "")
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
	b_act.player.position = Vector2(8 * 32, 8 * 32)
	_send_key(KEY_D, true)
	for _f in range(10):
		await get_tree().physics_frame
	_send_key(KEY_D, false)
	await get_tree().physics_frame
	check(is_equal_approx(b_act.player.position.x, 8 * 32), "Brick wall blocks tank")

	b_act.terrain.set_cell(10, 8, "@")
	b_act.terrain.set_cell(10, 9, "@")
	b_act.player.position = Vector2(8 * 32, 8 * 32)
	_send_key(KEY_D, true)
	for _f in range(10):
		await get_tree().physics_frame
	_send_key(KEY_D, false)
	await get_tree().physics_frame
	check(is_equal_approx(b_act.player.position.x, 8 * 32), "Steel wall blocks tank")

	b_act.terrain.set_cell(10, 8, ".")
	b_act.terrain.set_cell(10, 9, ".")
	_send_key(KEY_D, true)
	for _f in range(10):
		await get_tree().physics_frame
	_send_key(KEY_D, false)
	await get_tree().physics_frame
	check(b_act.player.position.x > 8 * 32, "Clear path allows tank movement")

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
		b_act.player.position = Vector2(320, 320)
		var start_p: Vector2 = b_act.player.position
		_send_key(row[0], true)
		for _f in range(5):
			await get_tree().physics_frame
		_send_key(row[0], false)
		await get_tree().physics_frame
		var delta_p: Vector2 = b_act.player.position - start_p
		var d: Vector2i = row[1]
		check(delta_p.x * d.x + delta_p.y * d.y > 0.0, "Real key %s moves player" % row[2])

	b_act.player.position = Vector2(320, 320)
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
	var e_open := _add_enemy(b_act, "basic", Vector2(128, 128), 0, "star")
	b_act.hit_enemy(e_open)
	check(b_act.items.size() == 1 and b_act.items[0].z_index == 0, "Item dropped on open ground has z_index 0")
	b_act.terrain.set_cell(10, 10, "%")
	var e_bush := _add_enemy(b_act, "basic", Vector2(10 * 32, 10 * 32), 0, "star")
	b_act.hit_enemy(e_bush)
	check(b_act.items.size() == 2 and b_act.items[1].z_index == 0, "Item dropped on bush has z_index 0")
	b_act.terrain.set_cell(10, 10, ".")
	for c in b_act.items:
		if is_instance_valid(c):
			c.queue_free()
	b_act.items.clear()

	b_act.player.position = Vector2(320, 320)
	_send_key(KEY_W, true)
	for _f in range(2):
		await get_tree().physics_frame
	_send_key(KEY_D, true)
	for _f in range(2):
		await get_tree().physics_frame
	check(b_act.player.dir == Vector2i.RIGHT, "Last pressed direction overrides held direction")
	_send_key(KEY_D, false)
	_send_key(KEY_W, false)
	for _f in range(2):
		await get_tree().physics_frame

	b_act.player.position = Vector2(320, 320)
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
	check(b_act.player.dir == Vector2i.UP, "Releasing one of two same-direction keys keeps direction")
	_send_key(KEY_UP, false)
	for _f in range(2):
		await get_tree().physics_frame
	check(b_act.player.dir == Vector2i.RIGHT, "Releasing both same-direction keys falls back to held direction")
	_send_key(KEY_D, false)
	for _f in range(2):
		await get_tree().physics_frame

	b_act.player.position = Vector2(0, 320)
	_send_key(KEY_A, true)
	for _f in range(10):
		await get_tree().physics_frame
	_send_key(KEY_A, false)
	await get_tree().physics_frame
	check(b_act.player.position.x >= 0.0, "Tank cannot move past left boundary")

	for blt in b_act.bullets:
		if is_instance_valid(blt):
			blt.queue_free()
	b_act.bullets.clear()
	var ob := Bullet.new()
	ob.setup(true, b_act.player, 99, Vector2(16, 320), Vector2i.LEFT, 360.0, false)
	b_act.get_node("World/BulletsLayer").add_child(ob)
	b_act.bullets.append(ob)
	for _f in range(15):
		await get_tree().physics_frame
		if b_act.bullets.is_empty():
			break
	check(b_act.bullets.is_empty(), "Bullet leaving playfield is removed")

	GameState.stars = 2
	b_act.player.position = Vector2(320, 320)
	_send_key(KEY_K, true)
	for _f in range(6):
		await get_tree().physics_frame
	_send_key(KEY_K, false)
	await get_tree().physics_frame
	check(b_act.player_group_count() == 1, "Holding K fires only one group")
	for blt in b_act.bullets:
		if is_instance_valid(blt):
			blt.queue_free()
	b_act.bullets.clear()

	GameState.score = 0
	var e_score := _add_enemy(b_act, "fast", Vector2(448, 128), 0, "")
	b_act.hit_enemy(e_score)
	check(GameState.score == 200, "Destroying enemy adds its score value")

	var e_gren := _add_enemy(b_act, "basic", Vector2(448, 192), 0, "helmet")
	b_act.apply_item("grenade")
	check(b_act.items.size() == 1 and b_act.items[0].kind == "helmet", "Grenade destroying flashing enemy drops item")
	for c in b_act.items:
		if is_instance_valid(c):
			c.queue_free()
	b_act.items.clear()

	GameState.lives = 3
	b_act.player.position = Vector2(320, 320)
	b_act.player.invincible_timer = 0.05
	for _f in range(10):
		await get_tree().physics_frame
	check(b_act.player.invincible_timer <= 0.0, "Player invincibility expires over physics frames")
	var eb_kill := Bullet.new()
	eb_kill.setup(false, null, 0, b_act.player.get_center(), Vector2i.DOWN, 360.0, false)
	b_act.get_node("World/BulletsLayer").add_child(eb_kill)
	b_act.bullets.append(eb_kill)
	for _f in range(3):
		await get_tree().physics_frame
	check(GameState.lives == 2, "Player dies to enemy bullet after invincibility expires")

	_clear_enemies(b_act)
	b_act.clock_timer = 0.05
	var e_clk := _add_enemy(b_act, "basic", Vector2(320, 192), 0, "")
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
	var e_lim := _add_enemy(b_act, "basic", Vector2(320, 192), 0, "")
	e_lim.dir = Vector2i.DOWN
	e_lim.ai_turn_timer = 10.0
	e_lim.ai_fire_timer = 0.0
	var eb_exist := Bullet.new()
	eb_exist.setup(false, e_lim, 0, Vector2(320, 320), Vector2i.DOWN, 1.0, false)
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
	b_act.player.position = Vector2(12 * 32, 22 * 32)
	_send_key(KEY_S, true)
	for _f in range(10):
		await get_tree().physics_frame
	_send_key(KEY_S, false)
	await get_tree().physics_frame
	check(b_act.player.position.y <= 22 * 32 + 0.1, "Tank cannot pass through base")

	b_act.terrain.set_cell(10, 10, "@")
	b_act.terrain.set_cell(10, 9, "@")
	var pb_steel := Bullet.new()
	pb_steel.setup(true, b_act.player, 77, Vector2(10 * 32 + 16, 11 * 32 + 8), Vector2i.UP, 360.0, true)
	b_act.get_node("World/BulletsLayer").add_child(pb_steel)
	b_act.bullets.append(pb_steel)
	for _f in range(15):
		await get_tree().physics_frame
	check(b_act.terrain.get_cell(10, 10) == "." and b_act.terrain.get_cell(10, 9) == "@" and b_act.bullets.is_empty(), "3-star bullet disappears after destroying steel wall")
	b_act.terrain.set_cell(10, 9, ".")

	_clear_enemies(b_act)
	b_act.spawn_queue = [{"type": "basic", "item": ""}, {"type": "fast", "item": ""}, {"type": "power", "item": ""}]
	_add_enemy(b_act, "basic", Vector2(128, 128), 0, "")
	_add_enemy(b_act, "basic", Vector2(256, 128), 0, "")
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
				b_act.player.position = Vector2(edge, 320) if d.x != 0 else Vector2(320, edge)
				b_act.player.dir = d
				for _f in range(60):
					b_act.move_tank(b_act.player, d, 1.0 / 60.0)
				var coord: float = b_act.player.position.x if d.x != 0 else b_act.player.position.y
				check(coord <= 320.02, "Tank stopped before %s moving %s offset=%.4f" % [ch, str(d), off])

	for gy in range(26):
		for gx in range(26):
			b_act.terrain.set_cell(gx, gy, ".")
	for gy in range(26):
		if gy < 6 or gy > 7:
			b_act.terrain.set_cell(14, gy, "@")
	b_act.player.position = Vector2(320, 204)
	b_act.player.dir = Vector2i.UP
	var e_blk := _add_enemy(b_act, "basic", Vector2(320, 136), 0, "")
	_send_key(KEY_D, true)
	await get_tree().physics_frame
	await get_tree().physics_frame
	e_blk.position = Vector2(0, 0)
	for _f in range(120):
		await get_tree().physics_frame
	_send_key(KEY_D, false)
	await get_tree().physics_frame
	check(is_equal_approx(b_act.player.position.y, 192.0) and b_act.player.position.x > 14 * 32, "Blocked turn alignment retries and enters corridor")

	b_act.apply_item("shovel")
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
	await _press_enter()
	if await _wait_scene("stage_intro") == null:
		return
	b = await _wait_scene("battle")
	if b == null:
		return
	GameState.lives = 0
	if await _wait_scene("game_over") == null:
		return
	await _press_enter()
	if await _wait_scene("stage_intro") == null:
		return
	check(GameState.stage == 1 and GameState.lives == 3, "restart resets state")
	b = await _wait_scene("battle")
	if b == null:
		return
	GameState.stage = 10
	b.spawn_queue.clear()
	_clear_enemies(b)
	if await _wait_scene("stage_clear") == null:
		return
	await _press_enter()
	if await _wait_scene("victory") == null:
		return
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
			b.player.position = home
			if use_stick:
				_send_stick(d.x, d.y)
			else:
				_send_joy_button(row[0], true)
			await _frames(5)
			var moved: Vector2 = b.player.position - home
			check(b.player.dir == d and moved.dot(Vector2(d)) > 0.0 and is_zero_approx(moved.dot(Vector2(d.y, d.x))), "G1 move %s stick=%s" % [d, use_stick])
			if use_stick:
				_send_stick(0.0, 0.0)
			else:
				_send_joy_button(row[0], false)
			await _frames(2)
			var stop: Vector2 = b.player.position
			await _frames(5)
			check(b.player.position == stop, "G1 stops %s stick=%s" % [d, use_stick])

	b.player.position = home
	for v: Vector2 in [Vector2(0.3, 0.0), Vector2(0.0, -0.45), Vector2(0.3, 0.3), Vector2(-0.45, 0.1)]:
		_send_stick(v.x, v.y)
		await _frames(3)
	check(b.player.position == home, "G2 stick inside deadzone does not move")

	_send_stick(0.55, 0.0)
	await _frames(5)
	check(b.player.position.x > home.x, "G2 stick at 0.55 moves")
	_send_stick(0.3, 0.0)
	await _frames(2)
	var released: Vector2 = b.player.position
	await _frames(5)
	check(b.player.position == released, "G2 stick back inside deadzone stops")
	_send_stick(0.0, 0.0)
	await _frames(2)

	_send_stick(0.75, 0.6)
	await _frames(3)
	var turned := false
	for i in range(30):
		var s := 0.05 if i % 2 == 0 else -0.05
		_send_stick(0.7 - s, 0.7 + s)
		await _frames(1)
		turned = turned or b.player.dir != Vector2i.RIGHT
	check(not turned, "G3 diagonal jitter keeps direction")
	_send_stick(0.2, 0.9)
	await _frames(3)
	check(b.player.dir == Vector2i.DOWN, "G3 clear axis change turns")

	_send_key(KEY_A, true)
	await _frames(3)
	_send_stick(0.21, 0.91)
	await _frames(3)
	check(b.player.dir == Vector2i.LEFT, "G4 key pressed after stick wins despite stick jitter")
	_send_key(KEY_A, false)
	await _frames(3)
	check(b.player.dir == Vector2i.DOWN, "G4 releasing key falls back to stick")
	_send_joy_button(JOY_BUTTON_DPAD_UP, true)
	await _frames(3)
	check(b.player.dir == Vector2i.UP, "G4 dpad pressed after stick wins")
	_send_joy_button(JOY_BUTTON_DPAD_UP, false)
	await _frames(3)
	check(b.player.dir == Vector2i.DOWN, "G4 releasing dpad falls back to stick")
	_send_stick(0.0, 0.0)
	await _frames(3)

	_send_key(KEY_A, true)
	await _frames(3)
	_send_stick(0.0, 0.9)
	await _frames(3)
	check(b.player.dir == Vector2i.DOWN, "G4 stick pushed after key wins")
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
	check(b.player.dir == Vector2i.LEFT, "G4 stick deadzone boundary jitter does not steal from key")
	_send_key(KEY_A, false)
	_send_stick(0.0, 0.0)
	await _frames(3)

	GameState.stars = 7
	b.player.position = home
	b.player.dir = Vector2i.UP
	await _tap_joy(JOY_BUTTON_A)
	check(b.bullets.size() == 5 and b.player_group_count() == 1 and b.bullets[0].can_break_steel, "G5 A fires one 5-bullet group")
	await _tap_joy(JOY_BUTTON_A)
	check(b.player_group_count() == 2, "G5 A fires second group")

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
		GameState.lives = 0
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
		check(GameState.stage == 1 and GameState.lives == 3 and GameState.score == 0, "G8 restart resets state")
		b = await _wait_scene("battle")
		if b == null:
			return
		check(not get_tree().paused and b.bullets.is_empty(), "G8 restart battle has no pause or bullets")
		GameState.stage = 10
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
