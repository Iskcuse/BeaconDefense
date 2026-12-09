class_name LobbyBuilder
extends Node2D










const CELL: int = MapLayout.CELL_SIZE
const DIR: = "res://assets/sprites/lobby/"
const ROW_PLAZA: int = 0
const ROW_ICE: int = 1
const ROW_GROUND: int = 2


const PROPS: Dictionary = {
	"P": ["pine_snow.png", 1, 0.0], "Q": ["pine_big_snow.png", 1, 0.0], 
	"X": ["xmas_tree.png", 2, 2.0], "S": ["snowman.png", 1, 0.0], 
	"L": ["lamp_winter.png", 2, 3.0], "C": ["cabin.png", 1, 0.0], 
	"H": ["lighthouse_winter.png", 2, 1.5], "b": ["bench_snow.png", 1, 0.0], 
	"g": ["gifts.png", 1, 0.0], "f": ["fence_snow.png", 1, 0.0], 
	"s": ["sled.png", 1, 0.0], "r": ["ice_rock.png", 1, 0.0], 
}
## "~" — ледяное озеро: по нему можно ходить (и скользить). Край карты закрыт стенами.
const WALKABLE: String = "*=,1234@~"
const PLAZA: String = "=1234@Xg"
const PAD_MODES: Dictionary = {"1": &"story", "2": &"duel", "3": &"multiplayer", "4": &"challenge"}

@export var props_root: Node2D

var width: int = 0
var height: int = 0

var pad_positions: Dictionary = {}
var spawn_position: Vector2 = Vector2.ZERO
var _rows: PackedStringArray


func build(layout: MapLayout) -> void :
	_rows = layout.get_rows()
	height = _rows.size()
	width = _rows[0].length()
	for y in range(height):
		for x in range(width):
			var c: String = _rows[y][x]
			var center: = Vector2((x + 0.5) * CELL, (y + 0.5) * CELL)
			if PAD_MODES.has(c):
				pad_positions[PAD_MODES[c]] = center
			elif c == "@":
				spawn_position = center
	_bake_ground()
	_spawn_props()
	_build_collisions()


func get_size_px() -> Vector2:
	return Vector2(width * CELL, height * CELL)


func char_at(cell: Vector2i) -> String:
	if cell.x < 0 or cell.y < 0 or cell.x >= width or cell.y >= height:
		return "~"
	return _rows[cell.y][cell.x]


func is_walkable(cell: Vector2i) -> bool:
	return WALKABLE.contains(char_at(cell))


func is_ice_at(point: Vector2) -> bool:
	return char_at(Vector2i(floori(point.x / CELL), floori(point.y / CELL))) == "~"


func _is_ice(cell: Vector2i) -> bool:
	var c: String = char_at(cell)
	return c == "~" or c == "r"



func _is_plaza(cell: Vector2i) -> bool:
	var c: String = char_at(cell)
	if PLAZA.contains(c):
		return true
	if c == "x" or c == "L":
		var around: int = 0
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			if PLAZA.contains(char_at(cell + d)):
				around += 1
		return around >= 2
	return false


static func _hash(cx: int, cy: int, salt: int) -> int:
	return absi((cx * 73856093) ^ (cy * 19349663) ^ (salt * 83492791))


func _bake_ground() -> void :
	var img: = Image.create_empty((width + 1) * CELL, (height + 1) * CELL, false, Image.FORMAT_RGBA8)
	var atlas: Image = DualGrid.load_atlas(DIR + "winter_terrain.png")
	var o: = Vector2i(CELL / 2, CELL / 2)
	for cy in range(height):
		for cx in range(width):
			var at: = Vector2i(cx * CELL, cy * CELL) + o
			if atlas == null:
				img.fill_rect(Rect2i(at, Vector2i(CELL, CELL)), Palette.WHITE)
				continue
			DualGrid.blit(img, atlas, ROW_GROUND, _hash(cx, cy, 1) % 4, at, false)
			var c: String = char_at(Vector2i(cx, cy))
			if c == ",":
				DualGrid.blit(img, atlas, ROW_GROUND, 8 + _hash(cx, cy, 2) % 4, at, true)
			elif c == "*" and _hash(cx, cy, 3) % 5 == 0:
				DualGrid.blit(img, atlas, ROW_GROUND, 4 + _hash(cx, cy, 4) % 4, at, true)
			elif c == "*" and _hash(cx, cy, 5) % 17 == 0:
				DualGrid.blit(img, atlas, ROW_GROUND, 12 + _hash(cx, cy, 6) % 4, at, true)
	DualGrid.apply(img, atlas, ROW_ICE, width, height, _is_ice, Palette.FOAM)
	DualGrid.apply(img, atlas, ROW_PLAZA, width, height, _is_plaza, Palette.SLATE_4)
	var sprite: = Sprite2D.new()
	sprite.centered = false
	sprite.position = - Vector2(o)
	sprite.texture = ImageTexture.create_from_image(img)
	add_child(sprite)


func _spawn_props() -> void :
	for cy in range(height):
		for cx in range(width):
			var c: String = _rows[cy][cx]
			if not PROPS.has(c):
				continue
			var spec: Array = PROPS[c]
			var path: String = DIR + String(spec[0])
			if not ResourceLoader.exists(path):
				continue
			var sprite: = FrameSprite.new()
			sprite.texture = load(path)
			sprite.hframes = spec[1]
			sprite.fps = spec[2]
			var frame_h: float = sprite.texture.get_height()
			sprite.offset = Vector2(0, - floorf(frame_h / 2.0))
			sprite.position = Vector2((cx + 0.5) * CELL, (cy + 1) * CELL).round()
			props_root.add_child(sprite)



func _build_collisions() -> void :
	var body: = StaticBody2D.new()
	body.name = "Walls"
	add_child(body)
	for cy in range(height):
		var run_start: int = -1
		for cx in range(width + 1):
			var blocked: bool = cx < width and not is_walkable(Vector2i(cx, cy))
			if blocked and run_start < 0:
				run_start = cx
			elif not blocked and run_start >= 0:
				_add_rect(body, Rect2(run_start * CELL, cy * CELL, (cx - run_start) * CELL, CELL))
				run_start = -1
	var size: Vector2 = get_size_px()
	_add_rect(body, Rect2( - CELL, - CELL, size.x + 2 * CELL, CELL))
	_add_rect(body, Rect2( - CELL, size.y, size.x + 2 * CELL, CELL))
	_add_rect(body, Rect2( - CELL, 0, CELL, size.y))
	_add_rect(body, Rect2(size.x, 0, CELL, size.y))


static func _add_rect(body: StaticBody2D, rect: Rect2) -> void :
	var shape: = CollisionShape2D.new()
	var box: = RectangleShape2D.new()
	box.size = rect.size
	shape.shape = box
	shape.position = rect.get_center()
	body.add_child(shape)
