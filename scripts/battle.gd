extends Node2D

enum Outcome { NONE, CLEAR, BASE_DESTROYED, NO_LIVES }

const MAX_ON_SCREEN := 6
const CLEAR_DELAY := 3.0
const PLAYFIELD := 832.0
const PLAYER2_SPAWN := Vector2i(16, 24)
const SHIELD_BREAK_INVINCIBLE := 1.0
const BOSS_MAX_BOTTOM := 768.0
const BOSS_BARREL_OFFSET := 28.0
const BOSS_FIRE_HOLD := 0.4
const BOSS_LEG_CELLS := 2
const SPIKE_REACH := 6.0
const SPIKE_INTERVAL := 0.5

signal finished(outcome: Outcome)

var outcome := Outcome.NONE
var rng := RandomNumberGenerator.new()

var tanks: Array[Tank] = []
var bullets: Array[Bullet] = []
var items: Array[Item] = []

var players: Array[Tank] = []
var inputs: Array[PlayerInput] = []
var bosses: Array[Tank] = []
var boss: Tank:
	get: return null if bosses.is_empty() else bosses[0]
var boss_max_hp := 0
var terrain: Terrain = null
var hud: Hud = null
var spawn_queue: Array = []
var enemy_spawns: Array[Vector2i] = []
var player_spawns: Array[Vector2i] = []
var spawn_index := 0
var spawn_timer := 0.0
var spawn_interval := 2.4
var shovel_timer := 0.0
var clock_timer := 0.0
var clear_delay_timer := -1.0

var _world: Node2D
var _items_layer: Node2D
var _tanks_layer: Node2D
var _bullets_layer: Node2D
var _bush_layer: Node2D
var _effects_layer: Node2D
var _pause_overlay: Control
var _next_group_id := 0
var released_groups: Dictionary = {}
var _explosions: Array[Dictionary] = []
var _exp_textures: Array[Texture2D] = []

var hitstop_timer := 0.0
var shake_amp := 0.0
var shake_time := 0.0
var shake_total := 0.0
var particles: Array[Dictionary] = []
var _fx_rng := RandomNumberGenerator.new()
var _feel_clock := 0.0
var _stop_started := -1000.0
var _stop_len := 0.0
var _queued_fire: Array[bool] = [false, false]
var _queued_bomb: Array[bool] = [false, false]
var _flash_overlay: ColorRect

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	rng.randomize()
	_fx_rng.randomize()
	for i in range(1, 6):
		_exp_textures.append(load("res://assets/effects/explosion%d.png" % i))

	_world = Node2D.new()
	_world.name = "World"
	_world.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_world)

	terrain = Terrain.new()
	terrain.name = "Terrain"
	_world.add_child(terrain)

	_items_layer = Node2D.new()
	_items_layer.name = "ItemsLayer"
	_world.add_child(_items_layer)

	_tanks_layer = Node2D.new()
	_tanks_layer.name = "TanksLayer"
	_world.add_child(_tanks_layer)

	_bullets_layer = Node2D.new()
	_bullets_layer.name = "BulletsLayer"
	_world.add_child(_bullets_layer)

	_bush_layer = Node2D.new()
	_bush_layer.name = "BushLayer"
	_bush_layer.draw.connect(_on_draw_bushes)
	_world.add_child(_bush_layer)

	_effects_layer = Node2D.new()
	_effects_layer.name = "EffectsLayer"
	_effects_layer.draw.connect(_on_draw_effects)
	_effects_layer.draw.connect(_on_draw_particles)
	_world.add_child(_effects_layer)

	_flash_overlay = ColorRect.new()
	_flash_overlay.name = "FlashOverlay"
	_flash_overlay.color = Color(1.0, 1.0, 1.0, 0.0)
	_flash_overlay.size = Vector2(PLAYFIELD, PLAYFIELD)
	_flash_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_flash_overlay)

	hud = Hud.new()
	hud.name = "Hud"
	hud.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(hud)

	_build_pause_overlay()
	finished.connect(_on_finished)
	load_stage(GameState.stage)

func _exit_tree() -> void:
	if get_tree() != null:
		get_tree().paused = false

func _build_pause_overlay() -> void:
	_pause_overlay = Control.new()
	_pause_overlay.name = "PauseOverlay"
	_pause_overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	_pause_overlay.position = Vector2.ZERO
	_pause_overlay.size = Vector2(PLAYFIELD, PLAYFIELD)
	_pause_overlay.visible = false
	add_child(_pause_overlay)

	var bg := ColorRect.new()
	bg.color = Color(0.0, 0.0, 0.0, 0.55)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause_overlay.add_child(bg)

	var font := GameState.ui_font()
	var lbl := Label.new()
	lbl.text = "已暂停, 按P、Esc或手柄Options / Start继续"
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	lbl.add_theme_font_override("font", font)
	lbl.add_theme_font_size_override("font_size", 32)
	lbl.add_theme_color_override("font_color", Color(0.98, 0.9, 0.3))
	_pause_overlay.add_child(lbl)

func load_stage(stage_num: int) -> void:
	for t in tanks:
		if is_instance_valid(t):
			t.queue_free()
	tanks.clear()
	for b in bullets:
		if is_instance_valid(b):
			b.queue_free()
	bullets.clear()
	released_groups.clear()
	for it in items:
		if is_instance_valid(it):
			it.queue_free()
	items.clear()
	_explosions.clear()
	_clear_feel()

	outcome = Outcome.NONE
	shovel_timer = 0.0
	clock_timer = 0.0
	clear_delay_timer = -1.0
	spawn_index = 0
	spawn_timer = 0.0

	var data := LevelData.load_stage(stage_num)
	terrain.load_grid(data["grid"], data["base_pos"])
	enemy_spawns = data["enemy_spawns"]
	player_spawns = [data["player_spawn"], PLAYER2_SPAWN]
	spawn_queue = data["queue"].duplicate(true)
	spawn_interval = lerpf(2.4, 1.5, float(clampi(stage_num, 1, 10) - 1) / 9.0)

	players.clear()
	inputs.clear()
	for i in range(GameState.players):
		players.append(null)
		inputs.append(PlayerInput.new(PlayerInput.prefix_for(i, GameState.players)))
		if GameState.lives[i] > 0:
			_spawn_player(i)
			if GameState.start_hedgehog:
				apply_item("hedgehog", i)
			if GameState.start_super:
				apply_item("super", i)
	GameState.start_hedgehog = false
	GameState.start_super = false
	bosses.clear()
	boss_max_hp = 0
	if BossRules.is_boss_stage(stage_num):
		_spawn_boss(stage_num)
	_bush_layer.queue_redraw()
	_update_hud()

func _spawn_player(index: int) -> void:
	var t := Tank.new()
	t.setup_player(Vector2(player_spawns[index] * Terrain.CELL_SIZE), index, GameState.player_speed())
	_tanks_layer.add_child(t)
	tanks.append(t)
	players[index] = t

func _spawn_boss(stage_num: int) -> void:
	boss_max_hp = GameState.forced_boss_hp if GameState.forced_boss_hp > 0 else BossRules.armor(stage_num, GameState.settings["boss_hp_percent"])
	for cell: Vector2i in BossRules.SPAWNS[BossRules.count(stage_num)]:
		var b := Tank.new()
		b.setup_boss(Vector2(cell * Terrain.CELL_SIZE), boss_max_hp, rng)
		b.boss_index = bosses.size()
		b.hold_timer = 0.5 * b.boss_index
		_tanks_layer.add_child(b)
		tanks.append(b)
		bosses.append(b)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and not event.is_echo() and outcome == Outcome.NONE:
		var paused := not get_tree().paused
		get_tree().paused = paused
		_pause_overlay.visible = paused
		if paused:
			_clear_feel()
		get_viewport().set_input_as_handled()
		return
	for input in inputs:
		input.handle_event(event)

func _physics_process(delta: float) -> void:
	if get_tree().paused:
		_update_hud()
		return
	if outcome != Outcome.NONE:
		_update_hud()
		return

	_feel_clock += delta
	_step_feel(delta)
	if hitstop_timer > 0.0 or (boss_max_hp > 0 and bosses.is_empty()):
		hitstop_timer = maxf(0.0, hitstop_timer - delta)
		_queue_presses()
		_step_outcome(0.0)
		_update_hud()
		return

	_step_timers(delta)
	for t in players:
		if t != null:
			_step_player(t, delta)
	_step_enemies(delta)
	_step_spikes()
	_step_spawn()
	_step_bullets(delta)
	_step_items()
	_step_outcome(delta)
	_update_hud()

func _step_feel(delta: float) -> void:
	if shake_time > 0.0:
		shake_time = maxf(0.0, shake_time - delta)
		_world.position = Vector2(_fx_rng.randf_range(-1.0, 1.0), _fx_rng.randf_range(-1.0, 1.0)) * shake_amp * shake_time / shake_total
		if shake_time <= 0.0:
			shake_amp = 0.0
			_world.position = Vector2.ZERO
	_flash_overlay.color.a = maxf(0.0, _flash_overlay.color.a - 2.0 * delta)
	var i := particles.size() - 1
	while i >= 0:
		var p := particles[i]
		p["life"] -= delta
		p["pos"] += p["vel"] * delta
		p["vel"] = p["vel"].move_toward(Vector2.ZERO, 600.0 * delta)
		if p["life"] <= 0.0:
			particles.remove_at(i)
		i -= 1
	_effects_layer.queue_redraw()

func _queue_presses() -> void:
	for i in range(players.size()):
		if players[i] != null:
			_queued_fire[i] = _queued_fire[i] or inputs[i].is_fire_just_pressed()
			_queued_bomb[i] = _queued_bomb[i] or inputs[i].is_bomb_just_pressed()

func _request_stop(duration: float) -> void:
	if duration <= 0.0 or (_feel_clock - _stop_started < HitFeel.HITSTOP_GAP and duration <= _stop_len):
		return
	_stop_started = _feel_clock
	_stop_len = duration
	hitstop_timer = minf(maxf(hitstop_timer, duration), HitFeel.HITSTOP_MAX)

func _request_shake(amp: float, duration: float) -> void:
	if amp > 0.0 and (shake_time <= 0.0 or amp >= shake_amp * shake_time / shake_total):
		shake_amp = amp
		shake_time = duration
		shake_total = duration

func _clear_feel() -> void:
	hitstop_timer = 0.0
	shake_amp = 0.0
	shake_time = 0.0
	_world.position = Vector2.ZERO
	_flash_overlay.color.a = 0.0
	particles.clear()
	_queued_fire = [false, false]
	_queued_bomb = [false, false]
	_stop_started = -1000.0

func _step_timers(delta: float) -> void:
	if shovel_timer > 0.0:
		shovel_timer = maxf(0.0, shovel_timer - delta)
		if shovel_timer <= 0.0:
			terrain.shovel_flash_brick = false
			terrain.set_base_ring("#")
		elif shovel_timer <= 3.0:
			var flash := int(shovel_timer * 6.0) % 2 == 0
			if terrain.shovel_flash_brick != flash:
				terrain.shovel_flash_brick = flash
				terrain.queue_redraw()
		elif terrain.shovel_flash_brick:
			terrain.shovel_flash_brick = false
			terrain.queue_redraw()

	if clock_timer > 0.0:
		clock_timer = maxf(0.0, clock_timer - delta)

	if spawn_timer > 0.0:
		spawn_timer = maxf(0.0, spawn_timer - delta)

	for index in range(GameState.players):
		GameState.pierce_left[index] = maxf(0.0, GameState.pierce_left[index] - delta)

	for t in tanks:
		t.flash_time += delta
		if t.invincible_timer > 0.0:
			t.invincible_timer = maxf(0.0, t.invincible_timer - delta)
		t.hedgehog_timer = maxf(0.0, t.hedgehog_timer - delta)
		t.super_timer = maxf(0.0, t.super_timer - delta)
		t.hit_flash = maxf(0.0, t.hit_flash - delta)
		for i in range(t.spike_timers.size()):
			t.spike_timers[i] = maxf(0.0, t.spike_timers[i] - delta)
		t.queue_redraw()

	for it in items:
		it.blink_time += delta
		it.queue_redraw()

	var i := _explosions.size() - 1
	while i >= 0:
		_explosions[i]["timer"] += delta
		if _explosions[i]["timer"] >= _explosions[i]["duration"]:
			_explosions.remove_at(i)
		i -= 1
	_bush_layer.queue_redraw()
	_effects_layer.queue_redraw()

func _is_center_on_ice(tank: Tank) -> bool:
	var c := tank.get_center()
	var gx := int(floor(c.x / float(Terrain.CELL_SIZE)))
	var gy := int(floor(c.y / float(Terrain.CELL_SIZE)))
	return terrain.get_cell(gx, gy) == "-"

func _step_player(player: Tank, delta: float) -> void:
	var input := inputs[player.player_index]
	var move_dir := input.get_dir()
	var on_ice := _is_center_on_ice(player)
	if move_dir != Vector2i.ZERO:
		var moved := move_tank(player, move_dir, delta)
		if on_ice and moved:
			player.slide_dir = move_dir
			player.slide_timer = 0.4
		else:
			player.slide_timer = 0.0
	elif player.slide_timer > 0.0:
		player.slide_timer = maxf(0.0, player.slide_timer - delta)
		if not move_tank(player, player.slide_dir, delta):
			player.slide_timer = 0.0

	if input.is_fire_just_pressed() or _queued_fire[player.player_index]:
		_queued_fire[player.player_index] = false
		try_fire_player(player.player_index)
	if input.is_bomb_just_pressed() or _queued_bomb[player.player_index]:
		_queued_bomb[player.player_index] = false
		try_bomb(player.player_index)

func _step_enemies(delta: float) -> void:
	if clock_timer > 0.0:
		return
	for t in tanks:
		if t.is_player:
			continue
		if t.is_boss():
			_step_boss(t, delta)
			continue
		var desired_dir := t.dir
		t.ai_turn_timer -= delta
		if t.ai_turn_timer <= 0.0:
			desired_dir = _pick_enemy_dir(t)
			t.ai_turn_timer = rng.randf_range(0.6, 1.8)
		if not move_tank(t, desired_dir, delta):
			var retry_dir := _pick_enemy_dir(t)
			t.ai_turn_timer = rng.randf_range(0.6, 1.8)
			move_tank(t, retry_dir, 0.0)
		t.ai_fire_timer -= delta
		if t.ai_fire_timer <= 0.0:
			if not _enemy_has_bullet(t):
				_fire_enemy(t)
			t.ai_fire_timer = rng.randf_range(0.8, 2.0)

func _step_boss(b: Tank, delta: float) -> void:
	if b.volley == 0:
		b.hold_timer -= delta
		if b.hold_timer <= 0.0:
			_aim_boss(b)
			b.volley = BossRules.roll_barrel_count(rng)
			b.ai_fire_timer = BossRules.AIM_TIME
	else:
		if b.travel > 0.0:
			move_tank(b, b.dir, delta)
			b.travel -= b.speed * delta
		b.ai_fire_timer -= delta
		if b.ai_fire_timer <= 0.0:
			_fire_boss(b, b.volley)
			b.volley = 0
			b.hold_timer = BOSS_FIRE_HOLD
	_crush_bricks(b.get_rect())

func _aim_boss(b: Tank) -> void:
	var start := Vector2i((b.position / Terrain.CELL_SIZE).round())
	var waited := b.position.distance_to(b.aim_position) < Terrain.CELL_SIZE * 0.5
	b.aim_position = b.position
	var in_place := b.position.y > BOSS_MAX_BOTTOM - b.size - 1.0 and _boss_can_hit(b, start, Vector2i.DOWN)
	if waited and bosses.size() > 1 and not in_place and _sidestep_boss(b):
		return
	var dirs: Array[Vector2i] = [_dir_to_target(b)]
	for d: Vector2i in [Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP]:
		if d != dirs[0]:
			dirs.append(d)
	var target := _target_center(b)
	if b.detour_target.distance_to(target) > Tank.SIZE:
		var stuck := b.dir == dirs[0] and _is_blocked(b, b.position, b.position + Vector2(dirs[0]) * 2.0)
		b.detour_target = target if stuck else Vector2.INF
	var first_stop := {start: start}
	var queue: Array[Vector2i] = [start]
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_front()
		for d in dirs:
			if _boss_can_hit(b, cell, d):
				var step: Vector2i = first_stop[cell] - start
				if step == Vector2i.ZERO:
					b.detour_target = Vector2.INF
				var turn := d if step == Vector2i.ZERO else step.sign()
				b.travel = INF if step == Vector2i.ZERO else (Vector2(first_stop[cell] * Terrain.CELL_SIZE) - b.position).dot(Vector2(turn))
				move_tank(b, turn, 0.0)
				return
		if b.detour_target == Vector2.INF:
			break
		for d in dirs:
			for n in range(1, BOSS_LEG_CELLS + 1):
				var next := cell + d * n
				if not _boss_fits(b, next):
					break
				if not first_stop.has(next):
					first_stop[next] = next if cell == start else first_stop[cell]
					queue.append(next)
	b.travel = INF
	move_tank(b, dirs[0], 0.0)

func _sidestep_boss(b: Tank) -> bool:
	var dirs: Array[Vector2i] = [Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP]
	dirs = dirs.filter(func(d: Vector2i) -> bool: return not _is_blocked(b, b.position, b.position + Vector2(d) * Terrain.CELL_SIZE * 0.5))
	if dirs.is_empty():
		return false
	b.travel = float(BOSS_LEG_CELLS * Terrain.CELL_SIZE)
	move_tank(b, dirs[rng.randi_range(0, dirs.size() - 1)], 0.0)
	return true

func _boss_fits(b: Tank, cell: Vector2i) -> bool:
	var rect := Rect2(cell * Terrain.CELL_SIZE, Vector2(b.size, b.size))
	return Rect2(0.0, 0.0, PLAYFIELD, BOSS_MAX_BOTTOM).encloses(rect) and not _touches(rect, "@~") and not players.any(func(p: Tank) -> bool: return p != null and rect.intersects(p.get_rect())) and not bosses.any(func(other: Tank) -> bool: return other != b and rect.intersects(other.get_rect()))

func _boss_can_hit(b: Tank, cell: Vector2i, dir: Vector2i) -> bool:
	var center := Vector2(cell * Terrain.CELL_SIZE) + Vector2(b.size, b.size) * 0.5
	var diff := _target_center(b) - center
	if diff.dot(Vector2(dir)) <= 0.0:
		return false
	var side := Vector2(absi(dir.y), absi(dir.x))
	for barrel: float in [-BOSS_BARREL_OFFSET, BOSS_BARREL_OFFSET]:
		var from := center + side * barrel
		var lane := Rect2(from, Vector2(dir) * diff.dot(Vector2(dir))).abs().grow_individual(side.x * 10.0, side.y * 10.0, side.x * 10.0, side.y * 10.0)
		if absf(diff.dot(side) - barrel) < 10.0 + Tank.SIZE * 0.5 and not _touches(lane, "@"):
			return true
	return false

func _step_spikes() -> void:
	for p in players:
		if p == null or p.hedgehog_timer <= 0.0:
			continue
		var reach := p.get_rect().grow(SPIKE_REACH)
		for t: Tank in tanks.duplicate():
			if not t.is_player and is_zero_approx(t.spike_timers[p.player_index]) and reach.intersects(t.get_rect()):
				t.spike_timers[p.player_index] = SPIKE_INTERVAL
				hit_enemy(t)

func _fire_boss(boss_tank: Tank, per_barrel: int) -> void:
	var perp := Vector2(absi(boss_tank.dir.y), absi(boss_tank.dir.x))
	var front := boss_tank.get_center() + Vector2(boss_tank.dir) * (boss_tank.size * 0.5 - Bullet.SIZE) - Vector2(Bullet.SIZE * 0.5, Bullet.SIZE * 0.5)
	for barrel: float in [-BOSS_BARREL_OFFSET, BOSS_BARREL_OFFSET]:
		for i in range(per_barrel):
			var offset := barrel + (float(i) - float(per_barrel - 1) / 2.0) * 12.0
			var b := Bullet.new()
			b.setup(false, boss_tank, 0, front + perp * offset, boss_tank.dir, boss_tank.bullet_speed)
			_bullets_layer.add_child(b)
			bullets.append(b)
	Sfx.play(&"fire")

func _crush_bricks(rect: Rect2) -> void:
	rect = rect.grow(-0.01)
	var crushed := false
	for gy in range(int(rect.position.y / Terrain.CELL_SIZE), int(rect.end.y / Terrain.CELL_SIZE) + 1):
		for gx in range(int(rect.position.x / Terrain.CELL_SIZE), int(rect.end.x / Terrain.CELL_SIZE) + 1):
			if terrain.get_cell(gx, gy) == "#":
				terrain.set_cell(gx, gy, ".")
				crushed = true
	if crushed:
		Sfx.play(&"wall_hit")

func _target_center(enemy: Tank) -> Vector2:
	var target := terrain.get_base_rect().get_center()
	if not terrain.has_base():
		var best := INF
		for p in players:
			if p != null and p.get_center().distance_to(enemy.get_center()) < best:
				best = p.get_center().distance_to(enemy.get_center())
				target = p.get_center()
	return target

func _dir_to_target(enemy: Tank) -> Vector2i:
	var diff := _target_center(enemy) - enemy.get_center()
	if absf(diff.x) > absf(diff.y):
		return Vector2i.RIGHT if diff.x > 0.0 else Vector2i.LEFT
	return Vector2i.DOWN if diff.y > 0.0 else Vector2i.UP

func _pick_enemy_dir(enemy: Tank) -> Vector2i:
	var dirs: Array[Vector2i] = [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]
	if rng.randf() < 0.5:
		return _dir_to_target(enemy)
	return dirs[rng.randi_range(0, dirs.size() - 1)]

func _enemy_has_bullet(enemy: Tank) -> bool:
	for b in bullets:
		if not b.is_player and b.owner_tank == enemy:
			return true
	return false

func _fire_enemy(enemy: Tank) -> void:
	var center := enemy.get_center()
	var pos := center + Vector2(enemy.dir) * 24.0 - Vector2(Bullet.SIZE * 0.5, Bullet.SIZE * 0.5)
	var b := Bullet.new()
	b.setup(false, enemy, 0, pos, enemy.dir, enemy.bullet_speed)
	_bullets_layer.add_child(b)
	bullets.append(b)

func _step_spawn() -> void:
	if spawn_queue.is_empty() or spawn_timer > 0.0:
		return
	if _enemy_count() >= (BossRules.MAX_MINIONS if boss_max_hp > 0 else MAX_ON_SCREEN):
		return
	if enemy_spawns.is_empty():
		return
	for attempt in range(enemy_spawns.size()):
		var idx := (spawn_index + attempt) % enemy_spawns.size()
		var sp := enemy_spawns[idx]
		var pos := Vector2(sp.x * Terrain.CELL_SIZE, sp.y * Terrain.CELL_SIZE)
		var rect := Rect2(pos, Vector2(Tank.SIZE, Tank.SIZE))
		if not _rect_hits_any_tank(rect):
			var entry: Dictionary = spawn_queue.pop_front()
			if boss_max_hp > 0:
				spawn_queue.append(entry)
			var bonus_hp := GameState.forced_enemy_hp if GameState.forced_enemy_hp >= 0 else EnemyHpRules.roll(GameState.stage, GameState.settings["enemy_hp_min"], GameState.settings["enemy_hp_max"], rng)
			var enemy := Tank.new()
			enemy.setup_enemy(entry.get("type", "basic"), pos, bonus_hp, rng)
			_tanks_layer.add_child(enemy)
			tanks.append(enemy)
			spawn_index = (idx + 1) % enemy_spawns.size()
			spawn_timer = spawn_interval
			return

func _enemy_count() -> int:
	var count := 0
	for t in tanks:
		if not t.is_player and not t.is_boss():
			count += 1
	return count

func move_tank(tank: Tank, move_dir: Vector2i, delta: float) -> bool:
	tank.dir = move_dir
	var new_horizontal := move_dir.x != 0
	var aligned := tank.position
	if new_horizontal:
		aligned.y = roundf(aligned.y / float(Terrain.CELL_SIZE)) * float(Terrain.CELL_SIZE)
	else:
		aligned.x = roundf(aligned.x / float(Terrain.CELL_SIZE)) * float(Terrain.CELL_SIZE)
	if aligned != tank.position and not _is_blocked(tank, tank.position, aligned):
		tank.position = aligned

	var next_pos := tank.position + Vector2(move_dir) * tank.speed * delta
	if _is_blocked(tank, tank.position, next_pos):
		return false
	tank.position = next_pos
	return true

func _is_blocked(tank: Tank, old_pos: Vector2, new_pos: Vector2) -> bool:
	var new_rect := Rect2(new_pos, Vector2(tank.size, tank.size))
	if new_rect.position.x < 0.0 or new_rect.position.y < 0.0 or new_rect.end.x > PLAYFIELD or new_rect.end.y > PLAYFIELD:
		return true
	if tank.is_boss() and new_rect.end.y > BOSS_MAX_BOTTOM:
		return true
	new_rect = new_rect.grow(-0.01)
	var old_rect := Rect2(old_pos, Vector2(tank.size, tank.size)).grow(-0.01)

	var min_x := clampi(int(floor(new_rect.position.x / float(Terrain.CELL_SIZE))), 0, Terrain.GRID_SIZE - 1)
	var max_x := clampi(int(floor(new_rect.end.x / float(Terrain.CELL_SIZE))), 0, Terrain.GRID_SIZE - 1)
	var min_y := clampi(int(floor(new_rect.position.y / float(Terrain.CELL_SIZE))), 0, Terrain.GRID_SIZE - 1)
	var max_y := clampi(int(floor(new_rect.end.y / float(Terrain.CELL_SIZE))), 0, Terrain.GRID_SIZE - 1)
	var can_swim := tank.is_player and (GameState.boat[tank.player_index] or _touches(old_rect, "~"))
	for gy in range(min_y, max_y + 1):
		for gx in range(min_x, max_x + 1):
			var ch := terrain.get_cell(gx, gy)
			if (ch == "#" and not tank.is_boss()) or ch == "@" or (ch == "~" and not can_swim):
				var cell_rect := Rect2(Vector2(gx * Terrain.CELL_SIZE, gy * Terrain.CELL_SIZE), Vector2(Terrain.CELL_SIZE, Terrain.CELL_SIZE))
				if new_rect.intersects(cell_rect) and not old_rect.intersects(cell_rect):
					return true

	var base_rect := terrain.get_base_rect()
	if new_rect.intersects(base_rect) and not old_rect.intersects(base_rect):
		return true

	for other in tanks:
		if other == tank:
			continue
		var other_rect := other.get_rect()
		if new_rect.intersects(other_rect) and not old_rect.intersects(other_rect):
			return true

	return false

func _touches(rect: Rect2, chars: String) -> bool:
	rect = rect.grow(-0.01)
	for gy in range(int(rect.position.y / Terrain.CELL_SIZE), int(rect.end.y / Terrain.CELL_SIZE) + 1):
		for gx in range(int(rect.position.x / Terrain.CELL_SIZE), int(rect.end.x / Terrain.CELL_SIZE) + 1):
			if terrain.get_cell(gx, gy) != "" and chars.contains(terrain.get_cell(gx, gy)):
				return true
	return false

func _rect_hits_any_tank(rect: Rect2) -> bool:
	for t in tanks:
		if rect.intersects(t.get_rect()):
			return true
	return false

func player_group_count(index: int) -> int:
	var groups: Dictionary = {}
	for b in bullets:
		if b.player_index == index and not released_groups.has(b.group_id):
			groups[b.group_id] = true
	return groups.size()

func try_fire_player(index: int) -> bool:
	var player := players[index]
	if player == null:
		return false
	if player_group_count(index) >= GameState.rows[index]:
		return false
	_next_group_id += 1
	var count := StarRules.parallel_count(GameState.stars[index])
	var center := player.get_center()
	var perp := Vector2(1.0, 0.0) if player.dir.y != 0 else Vector2(0.0, 1.0)
	for i in range(count):
		var offset := (float(i) - float(count - 1) / 2.0) * 12.0
		var pos := center + Vector2(player.dir) * 24.0 + perp * offset - Vector2(Bullet.SIZE * 0.5, Bullet.SIZE * 0.5)
		var b := Bullet.new()
		b.setup(true, player, _next_group_id, pos, player.dir, StarRules.BULLET_SPEED)
		b.player_index = index
		b.pierce = GameState.pierce_left[index] > 0.0
		if player.super_timer > 0.0:
			b.damage = StarRules.SUPER_DAMAGE
		_bullets_layer.add_child(b)
		bullets.append(b)
	Sfx.play(&"fire")
	return true

func try_bomb(index: int) -> bool:
	if players[index] == null or GameState.bombs[index] <= 0:
		return false
	GameState.bombs[index] -= 1
	for t: Tank in tanks.duplicate():
		if t.is_boss():
			_damage_enemy(t, BossRules.GRENADE_DAMAGE)
		elif not t.is_player:
			_destroy_enemy(t)
	Sfx.play(&"explode")
	var level: int = GameState.settings["hit_feel"]
	if level > 0:
		_apply_blast(players[index].get_center(), true, level)
		_knock_survivors(players[index].get_center())
	return true

func _remove_bullet(b: Bullet) -> void:
	bullets.erase(b)
	if is_instance_valid(b):
		b.queue_free()

func _step_bullets(delta: float) -> void:
	var snapshot := bullets.duplicate()
	for b: Bullet in snapshot:
		if not bullets.has(b):
			continue
		b.position += Vector2(b.dir) * b.speed * delta
		var rect := b.get_rect()

		if rect.position.x < 0.0 or rect.position.y < 0.0 or rect.end.x > PLAYFIELD or rect.end.y > PLAYFIELD:
			_remove_bullet(b)
			Sfx.play(&"wall_hit")
			continue

		if _check_bullet_walls(b, rect):
			_remove_bullet(b)
			Sfx.play(&"wall_hit")
			continue

		if terrain.base_alive and rect.intersects(terrain.get_base_rect()):
			GameState.base_hp -= 1
			if GameState.base_hp <= 0:
				terrain.base_alive = false
				terrain.queue_redraw()
				_add_explosion(terrain.get_base_rect().get_center())
				Sfx.play(&"base_destroyed")
			else:
				Sfx.play(&"armor_hit")
			_remove_bullet(b)
			continue

		if _check_bullet_tanks(b, rect):
			_remove_bullet(b)
			continue

		var hit_other: Bullet = null
		for other in bullets:
			if other == b or other.is_player == b.is_player:
				continue
			if rect.intersects(other.get_rect()):
				hit_other = other
				break
		if hit_other != null:
			_remove_bullet(b)
			_remove_bullet(hit_other)

func _check_bullet_walls(b: Bullet, rect: Rect2) -> bool:
	var min_x := clampi(int(floor(rect.position.x / float(Terrain.CELL_SIZE))), 0, Terrain.GRID_SIZE - 1)
	var max_x := clampi(int(floor((rect.end.x - 0.001) / float(Terrain.CELL_SIZE))), 0, Terrain.GRID_SIZE - 1)
	var min_y := clampi(int(floor(rect.position.y / float(Terrain.CELL_SIZE))), 0, Terrain.GRID_SIZE - 1)
	var max_y := clampi(int(floor((rect.end.y - 0.001) / float(Terrain.CELL_SIZE))), 0, Terrain.GRID_SIZE - 1)
	var hit := false
	for gy in range(min_y, max_y + 1):
		for gx in range(min_x, max_x + 1):
			var ch := terrain.get_cell(gx, gy)
			if ch == "#":
				terrain.set_cell(gx, gy, ".")
				hit = true
			elif ch == "@":
				hit = true
	return hit

func _check_bullet_tanks(b: Bullet, rect: Rect2) -> bool:
	if b.is_player:
		for t: Tank in tanks.duplicate():
			if t.is_player or t.get_instance_id() in b.hit_ids:
				continue
			if rect.intersects(t.get_rect()):
				var stops := not b.pierce or t.is_boss()
				b.hit_ids.append(t.get_instance_id())
				if b.pierce:
					released_groups[b.group_id] = true
				hit_enemy(t, b.damage, b.dir, b.damage > 1)
				if stops:
					return true
	else:
		for p in players:
			if p != null and rect.intersects(p.get_rect()):
				_hit_player(p)
				return true
	return false

func _maybe_drop_item(enemy: Tank) -> void:
	var kind := DropRules.roll(rng, boss_max_hp > 0, GameState.settings["drop_chance"])
	if kind == "":
		return
	var it := Item.new()
	it.setup(kind, enemy.position)
	_items_layer.add_child(it)
	items.append(it)

func _hit_player(player: Tank) -> void:
	if player.invincible_timer > 0.0:
		return
	if player.shield > 0:
		player.shield = 0
		player.invincible_timer = SHIELD_BREAK_INVINCIBLE
		Sfx.play(&"shield_break")
		return
	if GameState.boat[player.player_index]:
		GameState.boat[player.player_index] = false
		player.invincible_timer = SHIELD_BREAK_INVINCIBLE
		Sfx.play(&"shield_break")
		return
	_kill_player(player)

func hit_enemy(enemy: Tank, amount := 1, hit_dir := Vector2i.ZERO, super_hit := false) -> void:
	if not tanks.has(enemy):
		return
	_damage_enemy(enemy, amount, hit_dir, super_hit)

func _damage_enemy(enemy: Tank, amount: int, hit_dir := Vector2i.ZERO, super_hit := false) -> void:
	enemy.hp = maxi(0, enemy.hp - amount)
	var level: int = GameState.settings["hit_feel"]
	if level > 0:
		_apply_hit_feel(enemy, hit_dir, super_hit, level)
	if enemy.hp > 0:
		enemy.queue_redraw()
		Sfx.play(&"armor_hit")
	else:
		_destroy_enemy(enemy)

func _apply_hit_feel(enemy: Tank, dir: Vector2i, super_hit: bool, level: int) -> void:
	var killed := enemy.hp <= 0
	var kind := HitFeel.kind_of(enemy.is_boss(), killed, enemy.is_boss() and enemy.is_charging(), super_hit)
	if kind == &"blast":
		_apply_blast(enemy.get_center(), false, level)
		return
	var fx := HitFeel.scaled(kind, level)
	_spawn_sparks(enemy.get_center() - Vector2(dir) * enemy.size * 0.5, dir, fx["sparks"], fx["big"])
	_spawn_debris(enemy.get_center(), fx["debris"])
	_request_stop(fx["stop"])
	_request_shake(fx["shake"], fx["shake_time"])
	Sfx.play(fx["sfx"])
	if killed:
		return
	if enemy.hit_flash <= 0.0 and not enemy.is_boss() and dir != Vector2i.ZERO:
		_knock(enemy, dir)
	enemy.hit_flash = HitFeel.FLASH_TIME

func _apply_blast(pos: Vector2, screen_flash: bool, level: int) -> void:
	var fx := HitFeel.scaled(&"blast", level)
	_add_particle(pos, Vector2.ZERO, 0.35, 0.0, Color.WHITE, true)
	_spawn_debris(pos, fx["debris"])
	_request_stop(fx["stop"])
	_request_shake(fx["shake"], fx["shake_time"])
	Sfx.play(fx["sfx"])
	if screen_flash:
		_flash_overlay.color.a = HitFeel.SCREEN_FLASH[level]

func _knock_survivors(src: Vector2) -> void:
	for t in tanks:
		if t.is_player or t.is_boss():
			continue
		var diff := t.get_center() - src
		_knock(t, Vector2i(int(signf(diff.x)), 0) if absf(diff.x) >= absf(diff.y) else Vector2i(0, int(signf(diff.y))))

func _knock(tank: Tank, dir: Vector2i) -> void:
	var left := _knock_px(tank, dir)
	while left > 0.0:
		var step := minf(2.0, left)
		var next := tank.position + Vector2(dir) * step
		if _is_blocked(tank, tank.position, next):
			return
		tank.position = next
		left -= step

func _knock_px(tank: Tank, dir: Vector2i) -> float:
	if (tank.dir.x != 0) == (dir.x != 0):
		return HitFeel.KNOCK_PX
	var past_line := fposmod(tank.position.x if dir.x != 0 else tank.position.y, Terrain.CELL_SIZE)
	if dir.x + dir.y > 0 or is_zero_approx(past_line):
		return Terrain.CELL_SIZE - past_line
	return past_line

func _spawn_sparks(origin: Vector2, dir: Vector2i, count: int, big: bool) -> void:
	for _i in range(count):
		var angle := _fx_rng.randf_range(-PI, PI) if dir == Vector2i.ZERO else Vector2(-dir).angle() + _fx_rng.randf_range(-PI / 3.0, PI / 3.0)
		_add_particle(origin, Vector2.from_angle(angle) * _fx_rng.randf_range(160.0, 320.0), _fx_rng.randf_range(0.25, 0.4), 6.0 if big else 3.0, Color(1.0, 0.75, 0.2))

func _spawn_debris(origin: Vector2, count: int) -> void:
	for i in range(count):
		_add_particle(origin, Vector2.from_angle(_fx_rng.randf_range(-PI, PI)) * _fx_rng.randf_range(80.0, 240.0), _fx_rng.randf_range(0.4, 0.6), 4.0, Color(0.45, 0.45, 0.45) if i % 2 == 0 else Color(1.0, 0.55, 0.15))

func _add_particle(pos: Vector2, vel: Vector2, life: float, size: float, color: Color, ring := false) -> void:
	if ring and particles.size() >= HitFeel.MAX_PARTICLES:
		particles.pop_front()
	if particles.size() < HitFeel.MAX_PARTICLES:
		particles.append({"pos": pos, "vel": vel, "life": life, "total": life, "size": size, "color": color, "ring": ring})

func _destroy_enemy(enemy: Tank) -> void:
	if not tanks.has(enemy):
		return
	GameState.kills[enemy.enemy_type] = int(GameState.kills.get(enemy.enemy_type, 0)) + 1
	GameState.score += enemy.score_value
	_add_explosion(enemy.get_center())
	Sfx.play(&"explode")
	tanks.erase(enemy)
	if enemy.is_boss():
		bosses.erase(enemy)
	else:
		_maybe_drop_item(enemy)
	enemy.queue_free()

func _kill_player(player: Tank) -> void:
	var index := player.player_index
	_add_explosion(player.get_center())
	Sfx.play(&"explode")
	GameState.lives[index] -= 1
	GameState.rows[index] = 1
	GameState.bombs[index] = 0
	GameState.pierce_left[index] = 0.0
	GameState.boat[index] = false
	tanks.erase(player)
	player.queue_free()
	players[index] = null
	if GameState.lives[index] > 0:
		_spawn_player(index)

func _step_items() -> void:
	for it: Item in items.duplicate():
		for p in players:
			if p != null and p.get_rect().intersects(it.get_rect()):
				items.erase(it)
				it.queue_free()
				Sfx.play(&"pickup")
				apply_item(it.kind, p.player_index)
				break

func apply_item(kind: String, index: int) -> void:
	match kind:
		"star":
			if GameState.stars[index] < StarRules.MAX_STARS:
				GameState.stars[index] += 1
			else:
				GameState.rows[index] = mini(StarRules.MAX_ROWS, GameState.rows[index] + 1)
		"helmet":
			if players[index] != null:
				players[index].shield = 1
		"shovel":
			shovel_timer = GameState.settings["shovel_time"]
			terrain.shovel_flash_brick = false
			terrain.set_base_ring("@")
		"grenade":
			GameState.bombs[index] = mini(GameState.MAX_BOMBS, GameState.bombs[index] + 1)
		"clock":
			clock_timer = GameState.settings["clock_time"]
		"life":
			for i in range(GameState.players):
				if GameState.lives[i] <= 0:
					GameState.lives[i] = 1
					_spawn_player(i)
					return
			GameState.lives[index] += 1
		"pierce":
			GameState.pierce_left[index] = float(GameState.settings["pierce_time"])
		"super":
			if players[index] != null:
				players[index].super_timer = GameState.settings["super_time"]
		"repair":
			if GameState.base_hp < GameState.settings["base_hp"]:
				GameState.base_hp += 1
		"hedgehog":
			if players[index] != null:
				players[index].hedgehog_timer = GameState.settings["hedgehog_time"]
		"boat":
			GameState.boat[index] = true

func _step_outcome(delta: float) -> void:
	if not terrain.base_alive:
		_finish(Outcome.BASE_DESTROYED)
		return
	if GameState.all_players_out():
		_finish(Outcome.NO_LIVES)
		return
	if boss_max_hp > 0:
		if bosses.is_empty() and hitstop_timer <= 0.0:
			_finish(Outcome.CLEAR)
		return
	if spawn_queue.is_empty() and _enemy_count() == 0:
		if clear_delay_timer < 0.0:
			clear_delay_timer = CLEAR_DELAY
		else:
			clear_delay_timer -= delta
			if clear_delay_timer <= 0.0:
				_finish(Outcome.CLEAR)

func _finish(result: Outcome) -> void:
	outcome = result
	get_tree().paused = false
	_pause_overlay.visible = false
	_clear_feel()
	finished.emit(outcome)

func _on_finished(result: Outcome) -> void:
	if get_tree().current_scene != self:
		return
	get_tree().paused = false
	var target := next_scene_for_outcome(result)
	if not target.is_empty():
		get_tree().change_scene_to_file.call_deferred(target)

func next_scene_for_outcome(result: Outcome) -> String:
	if result == Outcome.CLEAR:
		return "res://scenes/stage_clear.tscn"
	if result == Outcome.BASE_DESTROYED:
		GameState.game_over_reason = "base_destroyed"
		return "res://scenes/game_over.tscn"
	if result == Outcome.NO_LIVES:
		GameState.game_over_reason = "no_lives"
		return "res://scenes/game_over.tscn"
	return ""

func _add_explosion(center: Vector2) -> void:
	_explosions.append({"pos": center, "timer": 0.0, "duration": 0.35})

func _on_draw_bushes() -> void:
	if terrain == null:
		return
	terrain.draw_bushes(_bush_layer)
	for it in items:
		var rect := it.get_rect()
		for gy in range(int(rect.position.y / Terrain.CELL_SIZE), ceili(rect.end.y / Terrain.CELL_SIZE)):
			for gx in range(int(rect.position.x / Terrain.CELL_SIZE), ceili(rect.end.x / Terrain.CELL_SIZE)):
				if terrain.get_cell(gx, gy) == "%":
					it.draw_part(_bush_layer, rect.intersection(Rect2(gx * Terrain.CELL_SIZE, gy * Terrain.CELL_SIZE, Terrain.CELL_SIZE, Terrain.CELL_SIZE)))

func _on_draw_effects() -> void:
	if _exp_textures.is_empty():
		return
	for exp in _explosions:
		var ratio := clampf(float(exp["timer"]) / float(exp["duration"]), 0.0, 0.999)
		var idx := int(ratio * float(_exp_textures.size()))
		var tex := _exp_textures[idx]
		var pos: Vector2 = exp["pos"] - tex.get_size() * 0.5
		_effects_layer.draw_texture(tex, pos)

func _on_draw_particles() -> void:
	for p in particles:
		var ratio: float = p["life"] / p["total"]
		var color := Color(p["color"], ratio)
		if p["ring"]:
			_effects_layer.draw_arc(p["pos"], lerpf(160.0, 10.0, ratio), 0.0, TAU, 48, color, 6.0)
		else:
			_effects_layer.draw_rect(Rect2(p["pos"], Vector2.ZERO).grow(p["size"] * 0.5), color)

func _update_hud() -> void:
	if hud != null:
		var boss_hps := [0, 0, 0, 0]
		for b in bosses:
			boss_hps[b.boss_index] = b.hp
		hud.update_hud(spawn_queue.size() + _enemy_count(), boss_hps, boss_max_hp, players.map(func(p: Tank) -> Dictionary: return {"hedgehog": p.hedgehog_timer, "super": p.super_timer} if p != null else {"hedgehog": 0.0, "super": 0.0}))
