class_name MapTheme




const MAPS: Dictionary = {
	&"frost": {
		Palette.GREEN_0: Palette.SLATE_2, Palette.GREEN_1: Palette.SLATE_3, Palette.GREEN_2: Palette.SLATE_4, 
		Palette.GREEN_3: Palette.SLATE_5, Palette.GREEN_4: Palette.WHITE, Palette.GREEN_5: Palette.WHITE, 
	}, 
	&"stone": {
		Palette.GREEN_0: Palette.WOOD_0, Palette.GREEN_1: Palette.WOOD_1, Palette.GREEN_2: Palette.SLATE_3, 
		Palette.GREEN_3: Palette.SLATE_4, Palette.GREEN_4: Palette.SLATE_5, Palette.GREEN_5: Palette.SAND, 
	}, 
	&"ash": {
		Palette.GREEN_0: Palette.WOOD_0, Palette.GREEN_1: Palette.SLATE_1, Palette.GREEN_2: Palette.SLATE_2, 
		Palette.GREEN_3: Palette.SLATE_3, Palette.GREEN_4: Palette.SLATE_4, Palette.GREEN_5: Palette.WOOD_3, 
		Palette.SEA_3: Palette.SEA_2, Palette.SEA_2: Palette.SEA_1, Palette.FOAM: Palette.SEA_3, 
	}, 
}

static var _texture_cache: Dictionary = {}


static func has_theme(theme: StringName) -> bool:
	return MAPS.has(theme)



static func recolor(image: Image, theme: StringName) -> void :
	if not MAPS.has(theme):
		return
	var table: Dictionary = {}
	for key: Color in MAPS[theme]:
		table[key.to_rgba32()] = MAPS[theme][key]
	for y in range(image.get_height()):
		for x in range(image.get_width()):
			var c: Color = image.get_pixel(x, y)
			if c.a <= 0.0:
				continue
			var key: int = Color(c.r, c.g, c.b, 1.0).to_rgba32()
			if table.has(key):
				var mapped: Color = table[key]
				image.set_pixel(x, y, Color(mapped.r, mapped.g, mapped.b, c.a))



static func texture(path: String, theme: StringName) -> Texture2D:
	var base: Texture2D = load(path)
	if not MAPS.has(theme) or base == null:
		return base
	var key: String = String(theme) + "|" + path
	if not _texture_cache.has(key):
		var image: Image = base.get_image()
		image.convert(Image.FORMAT_RGBA8)
		recolor(image, theme)
		_texture_cache[key] = ImageTexture.create_from_image(image)
	return _texture_cache[key]



static func color(c: Color, theme: StringName) -> Color:
	if not MAPS.has(theme):
		return c
	for key: Color in MAPS[theme]:
		if key.is_equal_approx(c):
			return MAPS[theme][key]
	return c
