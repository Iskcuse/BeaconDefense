class_name MapBuilder
extends Node2D



const CELL: int = MapLayout.CELL_SIZE
const TERRAIN_PATH: = "res://assets/sprites/terrain/terrain.png"
const ROW_ROAD: int = 0
const ROW_SEA: int = 1
const ROW_GROUND: int = 2
const ROW_LEDGE: int = 3


const PROPS: Dictionary = {
	"T": ["res://assets/sprites/props/tree_big.png", 1, 0.0], 
	"t": ["res://assets/sprites/props/tree_small.png", 1, 0.0], 
	"u": ["res://assets/sprites/props/bush.png", 1, 0.0], 
	"r": ["res://assets/sprites/props/rock.png", 1, 0.0], 
	"R": ["res://assets/sprites/props/rock_big.png", 1, 0.0], 
	"b": ["res://assets/sprites/props/barrels.png", 1, 0.0], 
	"h": ["res://assets/sprites/props/hut.png", 1, 0.0], 
	"L": ["res://assets/sprites/props/lamp.png", 1, 0.0], 
	"o": ["res://assets/sprites/props/boat.png", 1, 0.0], 
	"B": ["res://assets/sprites/props/lighthouse.png", 2, 1.5], 
}
const FOG_BANK: = ["res://assets/sprites/props/fog_bank.png", 4, 5.0]

const BUILDABLE: String = ".,^"

const ELEVATION_RANGE_BONUS: float = 0.2

const LIGHTHOUSE_LIGHT_RADIUS: float = 88.0
const LAMP_LIGHT_RADIUS: float = 48.0

@export var layout: MapLayout

var paths: Array[EnemyPath] = []


var theme: StringName = &"grass"
@export var props_root: Node2D

@export var overlay_root: Node2D

var width: int = 0
var height: int = 0
var _rows: PackedStringArray
var _road: Dictionary = {}



func build(map_layout: MapLayout, enemy_paths: Array[EnemyPath]) -> void :
	layout = map_layout
	paths = enemy_paths
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_rows = layout.get_rows()
	height = _rows.size()
	width = _rows[0].length() if height > 0 else 0
	for row in _rows:
		assert (row.length() == width, "MapLayout: строки разной длины")
	_compute_road()
	_bake_ground()
	_spawn_props()


func get_size_px() -> Vector2:
	return Vector2(width * CELL, height * CELL)


func cell_of(point: Vector2) -> Vector2i:
	return Vector2i(floori(point.x / CELL), floori(point.y / CELL))


func char_at(cell: Vector2i) -> String:
	if cell.x < 0 or cell.y < 0 or cell.x >= width or cell.y >= height:
		return "~"
	return _rows[cell.y][cell.x]


func is_road(cell: Vector2i) -> bool:
	return _road.has(cell)


func is_ledge(cell: Vector2i) -> bool:
	return char_at(cell) == "^"



func range_bonus_at(point: Vector2) -> float:
	return ELEVATION_RANGE_BONUS if is_ledge(cell_of(point)) else 0.0



func beacon_position() -> Vector2:
	for cy in range(height):
		var cx: int = _rows[cy].find("B")
		if cx >= 0:
			return Vector2((cx + 0.5) * CELL, (cy + 0.5) * CELL)
	return Vector2.ZERO



func light_sources() -> Array:
	var result: Array = []
	for cy in range(height):
		for cx in range(width):
			var c: String = _rows[cy][cx]
			if c == "B" or c == "L":
				result.append([Vector2((cx + 0.5) * CELL, (cy + 0.5) * CELL), 
					LIGHTHOUSE_LIGHT_RADIUS if c == "B" else LAMP_LIGHT_RADIUS])
	return result


func is_sea(cell: Vector2i) -> bool:
	var c: String = char_at(cell)
	return c == "~" or c == "o"



func is_cell_buildable(cell: Vector2i) -> bool:
	return BUILDABLE.contains(char_at(cell))



func is_area_buildable(center: Vector2, radius: float) -> bool:
	var min_cell: Vector2i = cell_of(center - Vector2(radius, radius))
	var max_cell: Vector2i = cell_of(center + Vector2(radius, radius))
	for cy in range(min_cell.y, max_cell.y + 1):
		for cx in range(min_cell.x, max_cell.x + 1):
			var cell: = Vector2i(cx, cy)
			if is_cell_buildable(cell):
				continue
			var rect: = Rect2(cx * CELL, cy * CELL, CELL, CELL)
			var closest: = Vector2(clampf(center.x, rect.position.x, rect.end.x), clampf(center.y, rect.position.y, rect.end.y))
			if center.distance_squared_to(closest) < radius * radius:
				return false
	return true




func _compute_road() -> void :
	_road.clear()
	if paths.is_empty():
		return
	var half_width: float = paths[0].path_width * 0.5

	for cy in range(-1, height + 1):
		for cx in range(-1, width + 1):
			var center: = Vector2((cx + 0.5) * CELL, (cy + 0.5) * CELL)
			if EnemyPath.min_distance(paths, center) < half_width:
				_road[Vector2i(cx, cy)] = true



static func _hash(cx: int, cy: int, salt: int) -> int:
	var h: int = (cx * 73856093) ^ (cy * 19349663) ^ (salt * 83492791)
	return absi(h)


func _bake_ground() -> void :

	var img: = Image.create_empty((width + 1) * CELL, (height + 1) * CELL, false, Image.FORMAT_RGBA8)
	var atlas: Image = null
	if ResourceLoader.exists(TERRAIN_PATH):
		atlas = (load(TERRAIN_PATH) as Texture2D).get_image()
		atlas.convert(Image.FORMAT_RGBA8)
	var o: = Vector2i(CELL / 2, CELL / 2)
	for cy in range(height):
		for cx in range(width):
			var at: = Vector2i(cx * CELL, cy * CELL) + o
			if atlas == null:
				img.fill_rect(Rect2i(at, Vector2i(CELL, CELL)), Palette.GREEN_3)
				continue
			_blit_tile(img, atlas, ROW_GROUND, _hash(cx, cy, 1) % 4, at, false)
			if is_road(Vector2i(cx, cy)) or not is_cell_buildable(Vector2i(cx, cy)):
				continue
			if char_at(Vector2i(cx, cy)) == ",":
				_blit_tile(img, atlas, ROW_GROUND, 8 + _hash(cx, cy, 2) % 4, at, true)
			elif _hash(cx, cy, 3) % 6 == 0:
				_blit_tile(img, atlas, ROW_GROUND, 4 + _hash(cx, cy, 4) % 4, at, true)
			elif _hash(cx, cy, 5) % 19 == 0:
				_blit_tile(img, atlas, ROW_GROUND, 12 + _hash(cx, cy, 6) % 4, at, true)
	_dual_grid_pass(img, atlas, ROW_SEA, is_sea, Palette.SEA_1)
	if atlas == null or atlas.get_height() > ROW_LEDGE * CELL:
		_dual_grid_pass(img, atlas, ROW_LEDGE, is_ledge, Palette.GREEN_4)
	_dual_grid_pass(img, atlas, ROW_ROAD, is_road, Palette.SAND)
	var sprite: = Sprite2D.new()
	sprite.name = "GroundTexture"
	sprite.centered = false
	sprite.position = - Vector2(o)
	MapTheme.recolor(img, theme)
	sprite.texture = ImageTexture.create_from_image(img)
	add_child(sprite)



func _dual_grid_pass(img: Image, atlas: Image, row: int, has_layer: Callable, fallback: Color) -> void :
	for y in range(height + 1):
		for x in range(width + 1):
			var index: int = 0
			if has_layer.call(Vector2i(x - 1, y - 1)): index |= 1
			if has_layer.call(Vector2i(x, y - 1)): index |= 2
			if has_layer.call(Vector2i(x - 1, y)): index |= 4
			if has_layer.call(Vector2i(x, y)): index |= 8
			if index == 0:
				continue
			var at: = Vector2i(x * CELL, y * CELL)
			if atlas == null:
				if index == 15:
					img.fill_rect(Rect2i(at, Vector2i(CELL, CELL)), fallback)
				continue
			_blit_tile(img, atlas, row, index, at, true)


func _blit_tile(img: Image, atlas: Image, row: int, column: int, at: Vector2i, blend: bool) -> void :
	var src: = Rect2i(column * CELL, row * CELL, CELL, CELL)
	if blend:
		img.blend_rect(atlas, src, at)
	else:
		img.blit_rect(atlas, src, at)


func _spawn_props() -> void :
	for cy in range(height):
		for cx in range(width):
			var c: String = _rows[cy][cx]
			if not PROPS.has(c):
				continue
			if is_road(Vector2i(cx, cy)):
				push_warning("MapLayout: проп '%s' в (%d, %d) стоит на дороге" % [c, cx, cy])
			var foot: = Vector2((cx + 0.5) * CELL, (cy + 1) * CELL)
			var prop: Node2D = _make_sprite(PROPS[c], foot)
			if prop != null:
				props_root.add_child(prop)
	if overlay_root != null:

		var starts: Array[Vector2] = []
		for path in paths:
			var start: Vector2 = path.sample(0.0)
			if starts.any( func(p: Vector2) -> bool: return p.distance_to(start) < 8.0):
				continue
			starts.append(start)
			var fog: Node2D = _make_sprite(FOG_BANK, start + Vector2(16, 18))
			if fog != null:
				overlay_root.add_child(fog)


func _make_sprite(spec: Array, foot: Vector2) -> Node2D:
	var texture_path: String = spec[0]
	if not ResourceLoader.exists(texture_path):
		return null
	var sprite: = FrameSprite.new()
	sprite.texture = MapTheme.texture(texture_path, theme)
	sprite.hframes = spec[1]
	sprite.fps = spec[2]
	sprite.centered = true
	var frame_size: Vector2 = sprite.texture.get_size() / Vector2(spec[1], 1)

	sprite.offset = Vector2(0, - floorf(frame_size.y / 2.0))
	sprite.position = foot.round()
	return sprite
