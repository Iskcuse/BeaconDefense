class_name PartnerGhost
extends Node2D




const RING_DASHES: int = 12
const FONT_SIZE: int = 10

var shown: bool = false
var tower_data: TowerData
var ghost_position: Vector2 = Vector2.ZERO
var owner_peer: int = 0

var owner_name: String = ""



func apply(peer: int, tower_id: StringName, at: Vector2) -> void :
	var data: TowerData = GameProgress.find_tower(tower_id)
	if data == null or not at.is_finite():
		hide_ghost()
		return
	shown = true
	tower_data = data
	owner_peer = peer
	ghost_position = at.round()
	queue_redraw()


func hide_ghost() -> void :
	if not shown:
		return
	shown = false
	queue_redraw()


func _draw() -> void :
	if not shown:
		return
	var color: Color = NetSession.color_of(owner_peer)
	var radius: float = tower_data.footprint_radius + 5.0

	var step: float = TAU / RING_DASHES
	draw_set_transform(ghost_position, 0.0, Vector2(1.0, 0.5))
	for i in range(RING_DASHES):

		draw_arc(Vector2.ZERO, radius, step * i, step * (i + 0.6), 4, Palette.INK, 4.0, false)
		draw_arc(Vector2.ZERO, radius, step * i, step * (i + 0.6), 4, color, 2.0, false)
	draw_set_transform(Vector2.ZERO)
	var tint: = Color(1.0, 1.0, 1.0, 0.55)
	if tower_data.base_texture != null:
		var frames: int = tower_data.levels.size() * (2 if tower_data.is_trap() else 1)
		var frame: = Vector2(tower_data.base_texture.get_width() / float(frames), tower_data.base_texture.get_height())
		var top_left: Vector2 = ghost_position + Vector2( - floorf(frame.x / 2.0), - frame.y)
		if tower_data.is_trap():
			top_left = ghost_position - (frame * 0.5).floor()
		draw_texture_rect_region(tower_data.base_texture, Rect2(top_left, frame), Rect2(Vector2.ZERO, frame), tint)
	if tower_data.head_texture != null:
		var head: Vector2 = tower_data.head_frame_size()
		draw_texture_rect_region(tower_data.head_texture, 
			Rect2(ghost_position + tower_data.head_offset - (head * 0.5).floor(), head), 
			Rect2(Vector2(head.x * 2.0, 0.0), head), tint)
	var theme: Theme = ThemeDB.get_project_theme()
	var font: Font = theme.default_font if theme != null and theme.default_font != null else ThemeDB.fallback_font
	var width: float = font.get_string_size(owner_name, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
	var at: Vector2 = ghost_position + Vector2( - roundf(width * 0.5), 18.0)

	draw_rect(Rect2(at + Vector2(-3.0, -9.0), Vector2(width + 6.0, 12.0)), Color(Palette.INK, 0.8))
	draw_string(font, at, owner_name, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, color)
