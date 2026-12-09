class_name GameSession
extends Node


signal lives_changed(lives: int, max_lives: int)
signal state_changed(state: State)

enum State{PLAYING, WON, LOST}

var lives: int = 0
var max_lives: int = 0
var state: State = State.PLAYING


func setup(base_lives: int) -> void :
	max_lives = base_lives
	lives = base_lives
	state = State.PLAYING
	lives_changed.emit(lives, max_lives)


func is_playing() -> bool:
	return state == State.PLAYING


func damage_base(amount: int) -> void :
	if not is_playing() or amount <= 0:
		return
	lives = maxi(lives - amount, 0)
	lives_changed.emit(lives, max_lives)
	if lives == 0:
		_set_state(State.LOST)



func set_lives(value: int) -> void :
	if value == lives:
		return
	lives = clampi(value, 0, max_lives)
	lives_changed.emit(lives, max_lives)


func declare_defeat() -> void :
	if is_playing():
		_set_state(State.LOST)


func declare_victory() -> void :
	if is_playing():
		_set_state(State.WON)


func _set_state(new_state: State) -> void :
	state = new_state
	state_changed.emit(state)
