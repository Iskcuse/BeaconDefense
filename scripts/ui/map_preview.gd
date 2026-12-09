class_name MapPreview



const COLORS: Dictionary = {
	"~": Palette.SEA_1, "o": Palette.SEA_1, 
	".": Palette.GREEN_3, ",": Palette.GREEN_4, 
	"T": Palette.GREEN_1, "t": Palette.GREEN_1, "u": Palette.GREEN_2, 
	"r": Palette.SLATE_3, "R": Palette.SLATE_3, "b": Palette.WOOD_2, "L": Palette.WOOD_2, 
	"h": Palette.RED, "x": Palette.GREEN_3, "B": Palette.CREAM, "^": Palette.GREEN_5, 
}


static func build(level: LevelData, cell: int = 3) -> ImageTexture:
	var rows: PackedStringArray = level.layout.get_rows()
	var height: int = rows.size()
	var width: int = rows[0].length()
	var image: = Image.create_empty(width * cell + 2, height * cell + 2, false, Image.FORMAT_RGBA8)
	image.fill(Palette.INK)
	var half_width: float = level.path_width * 0.5
	for y in range(height):
		for x in range(width):
			var c: String = rows[y][x]
			var color: Color = MapTheme.color(COLORS.get(c, Palette.GREEN_3), level.theme)
			var center: = Vector2((x + 0.5) * MapLayout.CELL_SIZE, (y + 0.5) * MapLayout.CELL_SIZE)
			if c != "B" and _distance_to_paths(level.paths, center) < half_width:
				color = Palette.SAND
			image.fill_rect(Rect2i(1 + x * cell, 1 + y * cell, cell, cell), color)

	for path in level.paths:
		var start: Vector2 = path[1] if path.size() > 1 else path[0]
		var sy: int = clampi(floori(start.y / MapLayout.CELL_SIZE), 0, height - 1)
		image.fill_rect(Rect2i(1, 1 + sy * cell - cell, cell * 2, cell * 2), Palette.FOG_2)
	return ImageTexture.create_from_image(image)


static func _distance_to_paths(paths: Array[PackedVector2Array], point: Vector2) -> float:
	var best: float = INF
	for path in paths:
		for i in range(path.size() - 1):
			best = minf(best, point.distance_to(Geometry2D.get_closest_point_to_segment(point, path[i], path[i + 1])))
	return best
