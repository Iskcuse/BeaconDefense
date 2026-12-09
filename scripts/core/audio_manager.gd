class_name AudioManager
extends Node






const SFX_DIR: = "res://assets/audio/sfx/"
const MUSIC_PATH: = "res://assets/audio/music/theme.wav"
const BUS_MUSIC: = &"Music"
const BUS_SFX: = &"SFX"

const VOICES: int = 24


const RULES: Dictionary = {
	&"hit": {"max": 3, "gap": 0.04, "pitch": 0.15, "db": -3.0}, 
	&"harpoon_fire": {"max": 3, "gap": 0.05, "pitch": 0.1, "db": -2.0}, 
	&"coin": {"max": 2, "gap": 0.06, "pitch": 0.08, "db": -6.0}, 
	&"enemy_death": {"max": 3, "gap": 0.05, "pitch": 0.15, "db": -2.0}, 
	&"manta_death": {"max": 2, "gap": 0.08, "pitch": 0.1, "db": -2.0}, 
	&"brute_death": {"max": 2, "gap": 0.1, "pitch": 0.08, "db": 0.0}, 
	&"explosion": {"max": 3, "gap": 0.06, "pitch": 0.1, "db": -1.0}, 
	&"rocket_fire": {"max": 2, "gap": 0.08, "pitch": 0.1, "db": -3.0}, 
	&"rocket_hit": {"max": 3, "gap": 0.06, "pitch": 0.1, "db": -2.0}, 
	&"mortar_fire": {"max": 2, "gap": 0.1, "pitch": 0.08, "db": -1.0}, 
	&"bell_pulse": {"max": 2, "gap": 0.15, "pitch": 0.04, "db": -4.0}, 
	&"trap_snap": {"max": 2, "gap": 0.06, "pitch": 0.1, "db": -1.0}, 
	&"chain_zap": {"max": 2, "gap": 0.06, "pitch": 0.08, "db": -3.0}, 
	&"flame_fire": {"max": 2, "gap": 0.12, "pitch": 0.1, "db": -4.0}, 
	&"beam_fire": {"max": 2, "gap": 0.1, "pitch": 0.05, "db": -6.0}, 
	&"shell_clink": {"max": 2, "gap": 0.12, "pitch": 0.1, "db": -6.0}, 
	&"shell_crack": {"max": 2, "gap": 0.1, "pitch": 0.08, "db": -1.0}, 
	&"lighthouse_beam": {"max": 2, "gap": 0.3, "pitch": 0.0, "db": -2.0}, 
	&"thunder": {"max": 1, "gap": 2.0, "pitch": 0.1, "db": -5.0}, 
	&"bosun_whistle": {"max": 1, "gap": 0.5, "pitch": 0.03, "db": -6.0}, 
	&"whaler_fire": {"max": 2, "gap": 0.2, "pitch": 0.06, "db": -2.0}, 
	&"whaler_hit": {"max": 2, "gap": 0.15, "pitch": 0.08, "db": -2.0}, 
	&"water_jet": {"max": 2, "gap": 0.1, "pitch": 0.1, "db": -5.0}, 
	&"net_throw": {"max": 2, "gap": 0.1, "pitch": 0.1, "db": -4.0}, 
	&"barrel_splash": {"max": 2, "gap": 0.15, "pitch": 0.1, "db": -3.0}, 
	&"oil_ignite": {"max": 2, "gap": 0.25, "pitch": 0.08, "db": -3.0}, 
	&"zap_bolt": {"max": 2, "gap": 0.08, "pitch": 0.1, "db": -4.0}, 
	&"anchor_drop": {"max": 1, "gap": 0.3, "pitch": 0.06, "db": -2.0}, 
	&"whirlpool": {"max": 1, "gap": 0.5, "pitch": 0.05, "db": -4.0}, 
	&"bubble_pop": {"max": 2, "gap": 0.08, "pitch": 0.15, "db": -5.0}, 
	&"rime_freeze": {"max": 1, "gap": 0.3, "pitch": 0.05, "db": -3.0}, 
	&"phoenix_rebirth": {"max": 1, "gap": 0.4, "pitch": 0.05, "db": -2.0}, 
	&"ember_hiss": {"max": 1, "gap": 0.25, "pitch": 0.1, "db": -6.0}, 
	&"ui_click": {"max": 2, "gap": 0.03, "pitch": 0.05, "db": -4.0}, 
}
const DEFAULT_RULE: Dictionary = {"max": 2, "gap": 0.0, "pitch": 0.0, "db": 0.0}

var muted: bool = false

var _players: Array[AudioStreamPlayer] = []
var _streams: Dictionary = {}
var _last_played: Dictionary = {}
var _music: AudioStreamPlayer


func _ready() -> void :
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in range(VOICES):
		var player: = AudioStreamPlayer.new()
		player.bus = BUS_SFX
		add_child(player)
		_players.append(player)
	_music = AudioStreamPlayer.new()
	_music.bus = BUS_MUSIC
	add_child(_music)


func _exit_tree() -> void :
	stop_all()
	_streams.clear()




func stop_all() -> void :
	for player in _players:
		player.stop()
		player.stream = null
	_music.stop()
	_music.stream = null




func play(sound: StringName, volume_db: float = 0.0, pitch: float = 1.0) -> bool:
	var stream: AudioStream = _get_stream(sound)
	if stream == null:
		return false
	var rule: Dictionary = RULES.get(sound, DEFAULT_RULE)
	var now: float = Time.get_ticks_msec() / 1000.0
	if now - float(_last_played.get(sound, -1000.0)) < float(rule.gap):
		return false
	if _count_playing(stream) >= int(rule.max):
		return false
	var player: AudioStreamPlayer = _free_player()
	if player == null:
		return false
	_last_played[sound] = now
	var spread: float = float(rule.pitch)
	player.stream = stream
	player.volume_db = float(rule.db) + volume_db
	player.pitch_scale = pitch * (1.0 + randf_range( - spread, spread))
	player.play()
	return true


func play_music() -> void :
	if _music.playing:
		return
	var stream: AudioStream = load(MUSIC_PATH) as AudioStream if ResourceLoader.exists(MUSIC_PATH) else null
	if stream == null:
		return
	_music.stream = stream
	_music.volume_db = 0.0
	_music.play()



func stop_music(fade: float = 0.6) -> void :
	if not _music.playing:
		return
	var tween: = create_tween()
	tween.tween_property(_music, "volume_db", -40.0, fade)
	tween.tween_callback(_music.stop)


func toggle_mute() -> bool:
	muted = not muted
	AudioServer.set_bus_mute(AudioServer.get_bus_index(&"Master"), muted)
	return muted



func set_bus_volume(bus: StringName, linear: float) -> void :
	var index: int = AudioServer.get_bus_index(bus)
	if index >= 0:
		AudioServer.set_bus_volume_db(index, linear_to_db(clampf(linear, 0.0001, 1.0)))


func has_sound(sound: StringName) -> bool:
	return _get_stream(sound) != null


func _get_stream(sound: StringName) -> AudioStream:
	if not _streams.has(sound):
		var path: String = SFX_DIR + String(sound) + ".wav"
		_streams[sound] = load(path) as AudioStream if ResourceLoader.exists(path) else null
	return _streams[sound]


func _count_playing(stream: AudioStream) -> int:
	var count: int = 0
	for player in _players:
		if player.playing and player.stream == stream:
			count += 1
	return count


func _free_player() -> AudioStreamPlayer:
	for player in _players:
		if not player.playing:
			return player
	return null
