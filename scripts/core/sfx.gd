class_name Sfx





static func play(sound: StringName, volume_db: float = 0.0, pitch: float = 1.0) -> void :
	if sound.is_empty():
		return
	var audio: AudioManager = _audio()
	if audio != null:
		audio.play(sound, volume_db, pitch)




static func play_from(source: Node, sound: StringName, volume_db: float = 0.0, pitch: float = 1.0) -> void :
	if is_quiet(source):
		return
	play(sound, volume_db, pitch)


static func is_quiet(source: Node) -> bool:
	if source == null or not source.is_inside_tree():
		return false
	var viewport: Viewport = source.get_viewport()
	return viewport != null and viewport.has_meta(&"quiet")


static func play_music() -> void :
	var audio: AudioManager = _audio()
	if audio != null:
		audio.play_music()


static func stop_music(fade: float = 0.6) -> void :
	var audio: AudioManager = _audio()
	if audio != null:
		audio.stop_music(fade)


static func toggle_mute() -> bool:
	var audio: AudioManager = _audio()
	return audio.toggle_mute() if audio != null else false


static func _audio() -> AudioManager:
	var tree: = Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return null
	return tree.root.get_node_or_null(^"Audio") as AudioManager
