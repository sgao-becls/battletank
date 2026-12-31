extends Node2D

enum Outcome { NONE, CLEAR, BASE_DESTROYED, NO_LIVES }

const MAX_ON_SCREEN := 6
const CLEAR_DELAY := 3.0
const PLAYFIELD := 832.0
const STICK_DEADZONE := 0.5
const STICK_RELEASE := 0.4
const STICK_AXIS_BIAS := 0.2

signal finished(outcome: Outcome)

var outcome := Outcome.NONE
var rng := RandomNumberGenerator.new()

var tanks: Array[Tank] = []
var bullets: Array[Bullet] = []
var items: Array[Item] = []

var player: Tank = null
var terrain: Terrain = null
var hud: Hud = null
var spawn_queue: Array = []
var enemy_spawns: Array[Vector2i] = []
var player_spawn := Vector2i(8, 24)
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
var _dir_stack: Array[Vector2i] = []
var _stick_dir := Vector2i.ZERO
var _explosions: Array[Dictionary] = []
var _exp_textures: Array[Texture2D] = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	rng.randomize()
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
	_world.add_child(_effects_layer)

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
	for it in items:
		if is_instance_valid(it):
			it.queue_free()
	items.clear()
	_explosions.clear()
	_dir_stack.clear()

	outcome = Outcome.NONE
	shovel_timer = 0.0
	clock_timer = 0.0
	clear_delay_timer = -1.0
	spawn_index = 0
	spawn_timer = 0.0

	var data := LevelData.load_stage(stage_num)
	terrain.load_grid(data["grid"], data["base_pos"])
	enemy_spawns = data["enemy_spawns"]
	player_spawn = data["player_spawn"]
	spawn_queue = data["queue"].duplicate(true)
	spawn_interval = lerpf(2.4, 1.5, float(clampi(stage_num, 1, 10) - 1) / 9.0)

	_spawn_player()
	_bush_layer.queue_redraw()
	_update_hud()

func _spawn_player() -> void:
	player = Tank.new()
	player.setup_player(Vector2(player_spawn.x * Terrain.CELL_SIZE, player_spawn.y * Terrain.CELL_SIZE))
	_tanks_layer.add_child(player)
	tanks.append(player)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and not event.is_echo() and outcome == Outcome.NONE:
		var paused := not get_tree().paused
		get_tree().paused = paused
		_pause_overlay.visible = paused
		get_viewport().set_input_as_handled()
		return
	var map := {
		"move_up": Vector2i.UP,
		"move_down": Vector2i.DOWN,
		"move_left": Vector2i.LEFT,
		"move_right": Vector2i.RIGHT,
	}
	for act: String in map:
		var d: Vector2i = map[act]
		if event.is_action_pressed(act) and not event.is_echo():
			_dir_stack.erase(d)
			_dir_stack.append(d)

func _physics_process(delta: float) -> void:
	if get_tree().paused:
		_update_hud()
		return
	if outcome != Outcome.NONE:
		_update_hud()
		return

	_step_timers(delta)
	_step_player(delta)
	_step_enemies(delta)
	_step_spawn()
	_step_bullets(delta)
	_step_items()
	_step_outcome(delta)
	_update_hud()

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

	for t in tanks:
		t.flash_time += delta
		if t.invincible_timer > 0.0:
			t.invincible_timer = maxf(0.0, t.invincible_timer - delta)
		if t.shield_flash_timer > 0.0:
			t.shield_flash_timer = maxf(0.0, t.shield_flash_timer - delta)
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

func _update_stick_dir() -> void:
	var v := Input.get_vector("stick_left", "stick_right", "stick_up", "stick_down", 0.0)
	var d := Vector2i.ZERO
	if v.length() >= (STICK_DEADZONE if _stick_dir == Vector2i.ZERO else STICK_RELEASE):
		var bias := STICK_AXIS_BIAS * float(absi(_stick_dir.x) - absi(_stick_dir.y))
		if absf(v.x) + bias >= absf(v.y):
			d = Vector2i(int(signf(v.x)), 0)
		else:
			d = Vector2i(0, int(signf(v.y)))
	if d != _stick_dir and d != Vector2i.ZERO:
		_dir_stack.erase(d)
		_dir_stack.append(d)
	_stick_dir = d

func _is_dir_held(d: Vector2i, action: String) -> bool:
	return d == _stick_dir or Input.is_action_pressed(action)

func _get_input_dir() -> Vector2i:
	_update_stick_dir()
	var action_for := {
		Vector2i.UP: "move_up",
		Vector2i.DOWN: "move_down",
		Vector2i.LEFT: "move_left",
		Vector2i.RIGHT: "move_right",
	}
	var i := _dir_stack.size() - 1
	while i >= 0:
		var d := _dir_stack[i]
		if _is_dir_held(d, action_for[d]):
			return d
		_dir_stack.remove_at(i)
		i -= 1
	for d: Vector2i in action_for:
		if _is_dir_held(d, action_for[d]):
			return d
	return Vector2i.ZERO

func _is_center_on_ice(tank: Tank) -> bool:
	var c := tank.get_center()
	var gx := int(floor(c.x / float(Terrain.CELL_SIZE)))
	var gy := int(floor(c.y / float(Terrain.CELL_SIZE)))
	return terrain.get_cell(gx, gy) == "-"

func _step_player(delta: float) -> void:
	if player == null:
		return
	var move_dir := _get_input_dir()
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

	if Input.is_action_just_pressed("fire"):
		try_fire_player()

func _step_enemies(delta: float) -> void:
	if clock_timer > 0.0:
		return
	for t in tanks:
		if t.is_player:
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

func _pick_enemy_dir(enemy: Tank) -> Vector2i:
	var dirs: Array[Vector2i] = [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]
	if rng.randf() < 0.5:
		var base_center := terrain.get_base_rect().get_center()
		var diff := base_center - enemy.get_center()
		if absf(diff.x) > absf(diff.y):
			return Vector2i.RIGHT if diff.x > 0.0 else Vector2i.LEFT
		return Vector2i.DOWN if diff.y > 0.0 else Vector2i.UP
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
	b.setup(false, enemy, 0, pos, enemy.dir, enemy.bullet_speed, false)
	_bullets_layer.add_child(b)
	bullets.append(b)

func _step_spawn() -> void:
	if spawn_queue.is_empty() or spawn_timer > 0.0:
		return
	if _enemy_count() >= MAX_ON_SCREEN:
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
			var shield := GameState.forced_shield if GameState.forced_shield >= 0 else ShieldRules.roll(GameState.stage, rng)
			var enemy := Tank.new()
			enemy.setup_enemy(entry.get("type", "basic"), pos, shield, entry.get("drop", ""), rng)
			_tanks_layer.add_child(enemy)
			tanks.append(enemy)
			spawn_index = (idx + 1) % enemy_spawns.size()
			spawn_timer = spawn_interval
			return

func _enemy_count() -> int:
	var count := 0
	for t in tanks:
		if not t.is_player:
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
	var new_rect := Rect2(new_pos, Vector2(Tank.SIZE, Tank.SIZE))
	if new_rect.position.x < 0.0 or new_rect.position.y < 0.0 or new_rect.end.x > PLAYFIELD or new_rect.end.y > PLAYFIELD:
		return true
	new_rect = new_rect.grow(-0.01)
	var old_rect := Rect2(old_pos, Vector2(Tank.SIZE, Tank.SIZE)).grow(-0.01)

	var min_x := clampi(int(floor(new_rect.position.x / float(Terrain.CELL_SIZE))), 0, Terrain.GRID_SIZE - 1)
	var max_x := clampi(int(floor(new_rect.end.x / float(Terrain.CELL_SIZE))), 0, Terrain.GRID_SIZE - 1)
	var min_y := clampi(int(floor(new_rect.position.y / float(Terrain.CELL_SIZE))), 0, Terrain.GRID_SIZE - 1)
	var max_y := clampi(int(floor(new_rect.end.y / float(Terrain.CELL_SIZE))), 0, Terrain.GRID_SIZE - 1)
	for gy in range(min_y, max_y + 1):
		for gx in range(min_x, max_x + 1):
			var ch := terrain.get_cell(gx, gy)
			if ch == "#" or ch == "@" or ch == "~":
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

func _rect_hits_any_tank(rect: Rect2) -> bool:
	for t in tanks:
		if rect.intersects(t.get_rect()):
			return true
	return false

func player_group_count() -> int:
	var groups: Dictionary = {}
	for b in bullets:
		if b.is_player:
			groups[b.group_id] = true
	return groups.size()

func try_fire_player() -> bool:
	if player == null:
		return false
	if player_group_count() >= StarRules.max_groups(GameState.stars):
		return false
	_next_group_id += 1
	var count := StarRules.parallel_count(GameState.stars)
	var spd := StarRules.bullet_speed(GameState.stars)
	var break_steel := StarRules.can_break_steel(GameState.stars)
	var center := player.get_center()
	var perp := Vector2(1.0, 0.0) if player.dir.y != 0 else Vector2(0.0, 1.0)
	for i in range(count):
		var offset := (float(i) - float(count - 1) / 2.0) * 12.0
		var pos := center + Vector2(player.dir) * 24.0 + perp * offset - Vector2(Bullet.SIZE * 0.5, Bullet.SIZE * 0.5)
		var b := Bullet.new()
		b.setup(true, player, _next_group_id, pos, player.dir, spd, break_steel)
		_bullets_layer.add_child(b)
		bullets.append(b)
	Sfx.play(&"fire")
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
			terrain.base_alive = false
			terrain.queue_redraw()
			_add_explosion(terrain.get_base_rect().get_center())
			Sfx.play(&"base_destroyed")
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
				if b.can_break_steel:
					terrain.set_cell(gx, gy, ".")
				hit = true
	return hit

func _check_bullet_tanks(b: Bullet, rect: Rect2) -> bool:
	if b.is_player:
		for t in tanks:
			if t.is_player:
				continue
			if rect.intersects(t.get_rect()):
				hit_enemy(t)
				return true
	else:
		if player != null and rect.intersects(player.get_rect()):
			if player.invincible_timer <= 0.0:
				_kill_player()
			return true
	return false

func _maybe_drop_item(enemy: Tank) -> void:
	if enemy.drop_item != "" and not enemy.dropped:
		enemy.dropped = true
		var it := Item.new()
		it.setup(enemy.drop_item, enemy.position)
		_items_layer.add_child(it)
		items.append(it)

func hit_enemy(enemy: Tank) -> void:
	if not tanks.has(enemy):
		return
	_maybe_drop_item(enemy)
	if enemy.shield > 0:
		enemy.shield -= 1
		enemy.shield_flash_timer = 0.15
		enemy.queue_redraw()
		Sfx.play(&"shield_break")
		return
	enemy.hp -= 1
	if enemy.hp > 0:
		enemy.queue_redraw()
		Sfx.play(&"armor_hit")
	else:
		_destroy_enemy(enemy)

func _destroy_enemy(enemy: Tank) -> void:
	if not tanks.has(enemy):
		return
	GameState.kills[enemy.enemy_type] = int(GameState.kills.get(enemy.enemy_type, 0)) + 1
	GameState.score += enemy.score_value
	_add_explosion(enemy.get_center())
	Sfx.play(&"explode")
	tanks.erase(enemy)
	enemy.queue_free()

func _kill_player() -> void:
	if player == null:
		return
	_add_explosion(player.get_center())
	Sfx.play(&"explode")
	GameState.lives -= 1
	GameState.stars = 0
	tanks.erase(player)
	player.queue_free()
	player = null
	if GameState.lives > 0:
		_spawn_player()

func _step_items() -> void:
	if player == null:
		return
	var p_rect := player.get_rect()
	var picked: Array[Item] = []
	for it in items:
		if p_rect.intersects(it.get_rect()):
			picked.append(it)
	for it in picked:
		items.erase(it)
		var kind := it.kind
		it.queue_free()
		Sfx.play(&"pickup")
		apply_item(kind)

func apply_item(kind: String) -> void:
	match kind:
		"star":
			GameState.stars = mini(StarRules.MAX_STARS, GameState.stars + 1)
		"helmet":
			if player != null:
				player.invincible_timer = 10.0
		"shovel":
			shovel_timer = 15.0
			terrain.shovel_flash_brick = false
			terrain.set_base_ring("@")
		"grenade":
			var enemies: Array[Tank] = []
			for t in tanks:
				if not t.is_player:
					enemies.append(t)
			for e in enemies:
				_maybe_drop_item(e)
				_destroy_enemy(e)
		"clock":
			clock_timer = 10.0
		"life":
			GameState.lives += 1

func _step_outcome(delta: float) -> void:
	if not terrain.base_alive:
		_finish(Outcome.BASE_DESTROYED)
		return
	if GameState.lives <= 0:
		_finish(Outcome.NO_LIVES)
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

func _update_hud() -> void:
	if hud != null:
		hud.update_hud(GameState.stage, spawn_queue.size() + _enemy_count(), GameState.lives, GameState.stars)
