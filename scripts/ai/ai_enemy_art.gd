class_name AiEnemyArt




const FRAMES: int = 4
const FRAME_SIZE: Dictionary = {"small": 16, "medium": 20, "large": 24}


static func palette_colors(name: String) -> Array[Color]:
	match name:
		"abyss":
			return [Palette.SEA_0, Palette.SEA_1, Palette.SEA_2, Palette.SEA_3]
		"frost":
			return [Palette.SLATE_2, Palette.SLATE_4, Palette.FOAM, Palette.WHITE]
		"ash":
			return [Palette.SLATE_1, Palette.SLATE_2, Palette.SLATE_3, Palette.SLATE_4]
	return [Palette.FOG_0, Palette.FOG_1, Palette.FOG_2, Palette.FOG_3]


static func eye_color(palette: String) -> Color:
	return Palette.FOG_4 if palette == "frost" else Palette.FOAM


static func build(spec: AiEnemySpec) -> ImageTexture:
	var size: int = FRAME_SIZE.get(spec.size, 20)
	var sheet: = Image.create_empty(size * FRAMES, size, false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0, 0, 0, 0))
	for frame in range(FRAMES):
		var img: = build_frame(spec, size, frame)
		sheet.blit_rect(img, Rect2i(0, 0, size, size), Vector2i(frame * size, 0))
	return ImageTexture.create_from_image(sheet)


static func build_frame(spec: AiEnemySpec, size: int, frame: int) -> Image:
	var img: = Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var colors: Array[Color] = palette_colors(spec.palette)
	var s: float = size / 20.0
	var bob: float = [0.0, -1.0, 0.0, 1.0][frame] * (0.0 if spec.flying else 1.0)
	var flap: float = [0.0, 1.0, 2.0, 1.0][frame]
	var cx: float = size * 0.5
	var ground: float = size - 2.0
	match spec.body:
		"crab":
			_crab(img, cx, ground + bob, s, frame, colors)
		"serpent":
			_serpent(img, cx, ground, s, frame, colors)
		"beetle":
			_beetle(img, cx, ground + bob, s, frame, colors)
		_:
			_blob(img, cx, ground + bob, s, frame, colors)
	var head_at: Vector2 = _head_anchor(spec.body, cx, ground + bob, s, frame)
	_armor(img, spec.armor_look, spec.body, cx, ground + bob, s, colors)
	_head(img, spec.head, head_at, s, frame, colors, eye_color(spec.palette))
	if spec.flying:
		_wings(img, Vector2(cx - 2.0 * s, ground + bob - 9.0 * s), s, flap, colors)
	_outline(img)
	return img




static func _blob(img: Image, cx: float, ground: float, s: float, frame: int, c: Array[Color]) -> void :
	var squash: float = [0.0, 0.6, 0.0, -0.6][frame]
	var rx: float = 7.0 * s + squash
	var ry: float = 6.0 * s - squash
	_shaded_ellipse(img, Vector2(cx, ground - ry), rx, ry, c)


static func _crab(img: Image, cx: float, ground: float, s: float, frame: int, c: Array[Color]) -> void :
	var body: = Vector2(cx, ground - 5.0 * s)
	for side in [-1.0, 1.0]:
		for leg in range(3):
			var lift: float = 1.0 if (leg + frame) % 2 == 0 else 0.0
			var root: = body + Vector2(side * (2.0 + leg * 2.0) * s, 1.0 * s)
			_line(img, root, root + Vector2(side * 3.0 * s, (3.5 - lift) * s), c[0])
		_shaded_ellipse(img, body + Vector2(side * 7.5 * s, -3.0 * s), 2.2 * s, 1.8 * s, c)
	_shaded_ellipse(img, body, 7.0 * s, 4.0 * s, c)


static func _serpent(img: Image, cx: float, ground: float, s: float, frame: int, c: Array[Color]) -> void :
	for i in range(5):
		var x: float = cx - 7.0 * s + i * 3.2 * s
		var wave: float = sin((i + frame) * 1.4) * 1.6 * s
		var r: float = (2.2 + i * 0.35) * s
		_shaded_ellipse(img, Vector2(x, ground - r - 1.0 + wave), r, r, c)


static func _beetle(img: Image, cx: float, ground: float, s: float, frame: int, c: Array[Color]) -> void :
	var body: = Vector2(cx - 1.0 * s, ground - 5.0 * s)
	for leg in range(3):
		var lift: float = 1.0 if (leg + frame) % 2 == 0 else 0.0
		var root: = body + Vector2((-3.0 + leg * 3.0) * s, 2.0 * s)
		_line(img, root, root + Vector2(-1.0 * s, (3.0 - lift) * s), c[0])
	_shaded_ellipse(img, body, 7.0 * s, 4.5 * s, c)
	_line(img, body + Vector2(-6.0 * s, -1.0 * s), body + Vector2(5.0 * s, -1.0 * s), c[0])


static func _head_anchor(body: String, cx: float, ground: float, s: float, frame: int) -> Vector2:
	match body:
		"crab":
			return Vector2(cx + 3.0 * s, ground - 8.0 * s)
		"serpent":
			return Vector2(cx + 7.0 * s, ground - 5.5 * s + sin((4 + frame) * 1.4) * 1.6 * s)
		"beetle":
			return Vector2(cx + 6.5 * s, ground - 6.0 * s)
	return Vector2(cx + 3.5 * s, ground - 9.0 * s)




static func _head(img: Image, kind: String, at: Vector2, s: float, frame: int, c: Array[Color], eye: Color) -> void :
	match kind:
		"horns":
			_line(img, at + Vector2(-2.0 * s, -1.0 * s), at + Vector2(-3.0 * s, -4.0 * s), c[3])
			_line(img, at + Vector2(1.0 * s, -1.0 * s), at + Vector2(2.0 * s, -4.0 * s), c[3])
		"beak":
			for i in range(int(3.0 * s) + 1):
				_px(img, at.x + 2.0 * s + i, at.y + 1.0, c[3])
				_px(img, at.x + 2.0 * s + i, at.y + 2.0, c[0])
		"tendrils":
			for i in range(3):
				var sway: float = 1.0 if (i + frame) % 2 == 0 else -1.0
				_line(img, at + Vector2((i - 1) * 1.5 * s, 2.0 * s), at + Vector2((i - 1) * 1.5 * s + sway, 5.0 * s), c[1])
	_px(img, at.x, at.y, eye)
	_px(img, at.x + 2.0, at.y, eye)




static func _armor(img: Image, look: String, body: String, cx: float, ground: float, s: float, c: Array[Color]) -> void :
	var top: float = ground - (10.0 if body == "blob" else 8.0) * s
	match look:
		"plates":
			for row in range(2):
				var y: float = top + (2.0 + row * 3.0) * s
				_line(img, Vector2(cx - 5.0 * s, y), Vector2(cx + 4.0 * s, y), Palette.SLATE_4)
		"shell":
			_shaded_ellipse(img, Vector2(cx - 1.0 * s, top + 3.5 * s), 5.0 * s, 3.0 * s, 
				[Palette.SLATE_1, Palette.SLATE_3, Palette.SLATE_4, Palette.SLATE_5])
		"spikes":
			for i in range(4):
				var x: float = cx - 5.0 * s + i * 3.0 * s
				_line(img, Vector2(x, top + 1.0 * s), Vector2(x, top - 1.5 * s), Palette.SLATE_5)


static func _wings(img: Image, at: Vector2, s: float, flap: float, c: Array[Color]) -> void :
	for i in range(int(6.0 * s)):
		var h: float = (3.0 - flap) * s * (1.0 - i / (6.0 * s))
		_line(img, at + Vector2( - i, 0), at + Vector2( - i, - h - 1.0), c[3] if i < 2 else c[2])




static func _shaded_ellipse(img: Image, center: Vector2, rx: float, ry: float, c: Array) -> void :
	for y in range(int(center.y - ry) - 1, int(center.y + ry) + 2):
		for x in range(int(center.x - rx) - 1, int(center.x + rx) + 2):
			var dx: float = (x + 0.5 - center.x) / maxf(rx, 0.5)
			var dy: float = (y + 0.5 - center.y) / maxf(ry, 0.5)
			var d: float = dx * dx + dy * dy
			if d > 1.0:
				continue

			var light: float = - dx * 0.4 - dy * 0.8
			var color: Color = c[1]
			if light > 0.75 and d < 0.45:
				color = c[3]
			elif light > 0.2:
				color = c[2]
			elif light < -0.55:
				color = c[0]
			_px(img, x, y, color)


static func _line(img: Image, a: Vector2, b: Vector2, color: Color) -> void :
	var steps: int = maxi(int(maxf(absf(b.x - a.x), absf(b.y - a.y))), 1)
	for i in range(steps + 1):
		var p: Vector2 = a.lerp(b, i / float(steps))
		_px(img, roundi(p.x), roundi(p.y), color)


static func _px(img: Image, x: float, y: float, color: Color) -> void :
	var ix: int = int(floorf(x))
	var iy: int = int(floorf(y))
	if ix >= 0 and iy >= 0 and ix < img.get_width() and iy < img.get_height():
		img.set_pixel(ix, iy, color)



static func _outline(img: Image) -> void :
	var src: = img.duplicate() as Image
	for y in range(img.get_height()):
		for x in range(img.get_width()):
			if src.get_pixel(x, y).a > 0.0:
				continue
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nx: int = x + d.x
				var ny: int = y + d.y
				if nx >= 0 and ny >= 0 and nx < img.get_width() and ny < img.get_height() and src.get_pixel(nx, ny).a > 0.0:
					img.set_pixel(x, y, Palette.INK)
					break
