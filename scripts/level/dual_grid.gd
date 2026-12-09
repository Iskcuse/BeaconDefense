class_name DualGrid




const CELL: int = 16




static func apply(img: Image, atlas: Image, row: int, width: int, height: int, has_layer: Callable, fallback: Color) -> void :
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
			blit(img, atlas, row, index, at, true)


static func blit(img: Image, atlas: Image, row: int, column: int, at: Vector2i, blend: bool) -> void :
	var src: = Rect2i(column * CELL, row * CELL, CELL, CELL)
	if blend:
		img.blend_rect(atlas, src, at)
	else:
		img.blit_rect(atlas, src, at)



static func load_atlas(path: String) -> Image:
	if not ResourceLoader.exists(path):
		return null
	var image: Image = (load(path) as Texture2D).get_image()
	image.convert(Image.FORMAT_RGBA8)
	return image
