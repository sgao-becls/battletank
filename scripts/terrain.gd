class_name Terrain
extends Node2D

const CELL_SIZE := 32
const GRID_SIZE := 26

var cells: Array[String] = []
var base_pos := Vector2i(12, 24)
var base_alive := true
var shovel_flash_brick := false

var _tex_sand: Texture2D
var _tex_brick: Texture2D
var _tex_steel: Texture2D
var _tex_river: Texture2D
var _tex_ice: Texture2D
var _tex_bush: Texture2D
var _tex_base: Texture2D

func _ready() -> void:
	_load_textures()

func _load_textures() -> void:
	if _tex_sand != null:
		return
	_tex_sand = load("res://assets/terrain/sand.png")
	_tex_brick = load("res://assets/terrain/brick.png")
	_tex_steel = load("res://assets/terrain/steel.png")
	_tex_river = load("res://assets/terrain/river.png")
	_tex_ice = load("res://assets/terrain/ice.png")
	_tex_bush = load("res://assets/terrain/bush.png")
	_tex_base = load("res://assets/terrain/base_eagle.png")

func load_grid(grid: Array[String], p_base_pos: Vector2i) -> void:
	_load_textures()
	cells = []
	for y in range(GRID_SIZE):
		var row := ""
		for x in range(GRID_SIZE):
			var ch := grid[y].substr(x, 1)
			if ch == "E" or ch == "P" or ch == "B":
				ch = "."
			row += ch
		cells.append(row)
	base_pos = p_base_pos
	base_alive = true
	shovel_flash_brick = false
	queue_redraw()

func get_cell(x: int, y: int) -> String:
	if x < 0 or x >= GRID_SIZE or y < 0 or y >= GRID_SIZE:
		return ""
	return cells[y].substr(x, 1)

func set_cell(x: int, y: int, ch: String) -> void:
	if x < 0 or x >= GRID_SIZE or y < 0 or y >= GRID_SIZE:
		return
	var row := cells[y]
	cells[y] = row.substr(0, x) + ch + row.substr(x + 1)
	queue_redraw()

func has_base() -> bool:
	return base_pos.x >= 0

func get_base_rect() -> Rect2:
	if not has_base():
		return Rect2()
	return Rect2(Vector2(base_pos.x * CELL_SIZE, base_pos.y * CELL_SIZE), Vector2(CELL_SIZE * 2, CELL_SIZE * 2))

func get_base_ring_cells() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y in range(base_pos.y - 1, base_pos.y + 2):
		for x in range(base_pos.x - 1, base_pos.x + 3):
			if x >= base_pos.x and x <= base_pos.x + 1 and y >= base_pos.y and y <= base_pos.y + 1:
				continue
			if x >= 0 and x < GRID_SIZE and y >= 0 and y < GRID_SIZE:
				out.append(Vector2i(x, y))
	return out

func set_base_ring(ch: String) -> void:
	for pos in get_base_ring_cells():
		set_cell(pos.x, pos.y, ch)

func is_base_ring_cell(x: int, y: int) -> bool:
	if x >= base_pos.x and x <= base_pos.x + 1 and y >= base_pos.y and y <= base_pos.y + 1:
		return false
	return x >= base_pos.x - 1 and x <= base_pos.x + 2 and y >= base_pos.y - 1 and y <= base_pos.y + 1

func _draw() -> void:
	if cells.is_empty():
		return
	_load_textures()
	for y in range(GRID_SIZE):
		for x in range(GRID_SIZE):
			var dst := Rect2(x * CELL_SIZE, y * CELL_SIZE, CELL_SIZE, CELL_SIZE)
			var src := Rect2((x % 2) * CELL_SIZE, (y % 2) * CELL_SIZE, CELL_SIZE, CELL_SIZE)
			draw_texture_rect_region(_tex_sand, dst, src)
			var ch := get_cell(x, y)
			if ch == "#":
				draw_texture_rect_region(_tex_brick, dst, src)
			elif ch == "@":
				var tex := _tex_brick if (shovel_flash_brick and is_base_ring_cell(x, y)) else _tex_steel
				draw_texture_rect_region(tex, dst, src)
			elif ch == "~":
				draw_texture_rect_region(_tex_river, dst, src)
			elif ch == "-":
				draw_texture_rect_region(_tex_ice, dst, src)
	if not has_base():
		return
	var base_rect := get_base_rect()
	if base_alive:
		draw_texture_rect(_tex_base, base_rect, false)
	else:
		draw_texture_rect(_tex_base, base_rect, false, Color(0.25, 0.25, 0.25, 0.85))
		draw_line(base_rect.position + Vector2(8, 8), base_rect.end - Vector2(8, 8), Color(0.9, 0.2, 0.2), 4.0)
		draw_line(Vector2(base_rect.end.x - 8, base_rect.position.y + 8), Vector2(base_rect.position.x + 8, base_rect.end.y - 8), Color(0.9, 0.2, 0.2), 4.0)

func draw_bushes(canvas: CanvasItem) -> void:
	if cells.is_empty():
		return
	_load_textures()
	for y in range(GRID_SIZE):
		for x in range(GRID_SIZE):
			if get_cell(x, y) == "%":
				var dst := Rect2(x * CELL_SIZE, y * CELL_SIZE, CELL_SIZE, CELL_SIZE)
				var src := Rect2((x % 2) * CELL_SIZE, (y % 2) * CELL_SIZE, CELL_SIZE, CELL_SIZE)
				canvas.draw_texture_rect_region(_tex_bush, dst, src)
