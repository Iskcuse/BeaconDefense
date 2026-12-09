class_name Fx



const EXPLOSION: = "res://assets/sprites/fx/explosion.png"
const PUFF: = "res://assets/sprites/fx/puff.png"
const HIT: = "res://assets/sprites/fx/hit.png"
const DUST: = "res://assets/sprites/fx/dust.png"
const FROST: = "res://assets/sprites/fx/frost.png"
const TRAP_SNAP: = "res://assets/sprites/fx/trap_snap.png"
const SHADOW: = "res://assets/sprites/fx/shadow.png"

static var _exists_cache: Dictionary = {}


static var _textures: Dictionary = {}


static func has(texture_path: String) -> bool:
	if not _exists_cache.has(texture_path):
		_exists_cache[texture_path] = ResourceLoader.exists(texture_path)
	return _exists_cache[texture_path]


static func texture(texture_path: String) -> Texture2D:
	if not has(texture_path):
		return null
	if not _textures.has(texture_path):
		_textures[texture_path] = load(texture_path) as Texture2D
	return _textures[texture_path]



static func explosion(parent: Node, at: Vector2, splash_radius: float, color: Color) -> void :
	parent.add_child(FadeEffect.ring(at, splash_radius, color, 0.25))
	if has(EXPLOSION):
		parent.add_child(FrameSprite.effect(EXPLOSION, 6, 18.0, at))



static func puff(parent: Node, at: Vector2, color: Color, size: float) -> void :
	if has(PUFF):
		parent.add_child(FrameSprite.effect(PUFF, 5, 14.0, at))
	else:
		parent.add_child(FadeEffect.ring(at, size, color, 0.25))



static func hit(parent: Node, at: Vector2, color: Color) -> void :
	if has(HIT):
		parent.add_child(FrameSprite.effect(HIT, 3, 20.0, at))
	else:
		parent.add_child(FadeEffect.ring(at, 4.0, color, 0.12))



static func dust(parent: Node, foot: Vector2, ring_radius: float) -> void :
	parent.add_child(FadeEffect.ring(foot, ring_radius, Palette.CREAM, 0.3))
	if has(DUST):
		parent.add_child(FrameSprite.effect(DUST, 4, 12.0, foot + Vector2(0, -6)))



static func frost(parent: Node, at: Vector2) -> void :
	if has(FROST):
		parent.add_child(FrameSprite.effect(FROST, 3, 16.0, at))
	else:
		parent.add_child(FadeEffect.ring(at, 3.0, Palette.FOAM, 0.15))



static func trap_snap(parent: Node, at: Vector2) -> void :
	if has(TRAP_SNAP):
		parent.add_child(FrameSprite.effect(TRAP_SNAP, 4, 16.0, at + Vector2(0, -4)))
	else:
		parent.add_child(FadeEffect.ring(at, 10.0, Palette.SAND, 0.2))
