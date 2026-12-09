class_name WeatherLayer
extends Node2D



const STORM_SHADE: float = 0.2
const FOG_SHADE: float = 0.24
const FLASH_ALPHA: float = 0.28

const CALM_FLASH_ALPHA: float = 0.08
const FLASH_TIME: float = 0.3

var area: Vector2 = Vector2.ZERO
var _weather: WaveData.Weather = WaveData.Weather.CLEAR
var _flash_left: float = 0.0


func set_weather(weather: WaveData.Weather) -> void :
	_weather = weather
	queue_redraw()


func flash() -> void :
	_flash_left = FLASH_TIME
	queue_redraw()


func _process(delta: float) -> void :
	if _flash_left > 0.0:
		_flash_left = maxf(_flash_left - delta, 0.0)
		queue_redraw()


func _draw() -> void :
	var rect: = Rect2(Vector2.ZERO, area)
	if _weather == WaveData.Weather.STORM:
		draw_rect(rect, Color(Palette.INK, STORM_SHADE))
	elif _weather == WaveData.Weather.FOG:
		draw_rect(rect, Color(Palette.INK, FOG_SHADE))
	if _flash_left > 0.0:
		var peak: float = FLASH_ALPHA if ShakeCamera.shake_enabled else CALM_FLASH_ALPHA
		draw_rect(rect, Color(Palette.WHITE, peak * _flash_left / FLASH_TIME))
