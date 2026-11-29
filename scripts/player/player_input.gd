extends RefCounted
## One snapshot of the player's input per physics frame.
## States read this instead of calling Input directly, so all input handling
## lives in one place and tests can drive the player without a keyboard.

## Digital direction: x is -1/0/1 (left/right), y is -1/0/1 (up/down).
var move := Vector2i.ZERO
## Raw up/down, kept separately because W is both "up" and "jump": while the
## jump is held, move.y can cancel to 0 when down is pressed too.
var up_held := false
var down_held := false
var jump_pressed := false
var jump_held := false
var dash_pressed := false
var attack_pressed := false
var lunge_pressed := false
var feast_pressed := false
var grab_held := false
var reset_pressed := false
var fly_toggle_pressed := false

## When true, sample() reads `_scripted_held` instead of real devices (tests).
var scripted := false
var _scripted_held := {}
var _previous_held := {}


func sample() -> void:
	if scripted:
		_sample_scripted()
	else:
		_sample_devices()


## Test helper: hold an action until release() is called.
func press(action: StringName) -> void:
	_scripted_held[action] = true


func release(action: StringName) -> void:
	_scripted_held.erase(action)


func release_all() -> void:
	_scripted_held.clear()


func _sample_devices() -> void:
	move = Vector2i(
		int(signf(Input.get_axis("move_left", "move_right"))),
		int(signf(Input.get_axis("move_up", "move_down"))))
	up_held = Input.is_action_pressed("move_up")
	down_held = Input.is_action_pressed("move_down")
	jump_pressed = Input.is_action_just_pressed("jump")
	jump_held = Input.is_action_pressed("jump")
	dash_pressed = Input.is_action_just_pressed("dash")
	attack_pressed = Input.is_action_just_pressed("attack")
	lunge_pressed = Input.is_action_just_pressed("lunge")
	feast_pressed = Input.is_action_just_pressed("feast")
	grab_held = Input.is_action_pressed("grab")
	reset_pressed = Input.is_action_just_pressed("reset")
	fly_toggle_pressed = Input.is_action_just_pressed("debug_fly")


func _sample_scripted() -> void:
	move = Vector2i(
		_held(&"move_right") - _held(&"move_left"),
		_held(&"move_down") - _held(&"move_up"))
	up_held = _held(&"move_up") == 1
	down_held = _held(&"move_down") == 1
	jump_pressed = _just_pressed(&"jump")
	jump_held = _held(&"jump") == 1
	dash_pressed = _just_pressed(&"dash")
	attack_pressed = _just_pressed(&"attack")
	lunge_pressed = _just_pressed(&"lunge")
	feast_pressed = _just_pressed(&"feast")
	grab_held = _held(&"grab") == 1
	reset_pressed = _just_pressed(&"reset")
	fly_toggle_pressed = _just_pressed(&"debug_fly")
	_previous_held = _scripted_held.duplicate()


func _held(action: StringName) -> int:
	return 1 if _scripted_held.has(action) else 0


func _just_pressed(action: StringName) -> bool:
	return _scripted_held.has(action) and not _previous_held.has(action)
