class_name CameraRig
extends Camera2D
## Side-scroller camera (GDD 3.6), using the rules from Itay Keren's
## "Scroll Back: The Theory and Practice of Cameras in Side-Scrollers":
## - Forward focus with a direction lock: the look-ahead only flips after the
##   player has moved the other way for a while, and it stays put when they stop.
##   Walking back and forth no longer swings the view.
## - Platform snapping: vertically the camera follows the height the player stands
##   on, not every jump. It only follows mid-air when the player leaves a window
##   around that height (big drops, tall climbs).
## Plus screenshake (GDD 4.2). The camera is top level and places itself.

## Vertical window around the standing height, in pixels above / below it.
const WINDOW_ABOVE := 72.0
const WINDOW_BELOW := 24.0
## Speed (px/s) under which movement does not count toward flipping the look-ahead.
const MIN_FOCUS_SPEED := 60.0

var _player: CharacterBody2D
var _focus_dir := 0
var _candidate_dir := 0
var _candidate_time := 0.0
var _look_ahead := 0.0
var _anchor_y := 0.0
var _height_offset := 0.0
var _shake_strength := 0.0
var _shake_duration := 0.0
var _shake_left := 0.0


func _ready() -> void:
	_player = get_parent() as CharacterBody2D
	_height_offset = position.y  # Keeps the vertical framing set in the scene.
	top_level = true
	_anchor_y = _player.global_position.y
	global_position = _target()


func _physics_process(delta: float) -> void:
	# Real time, so shake and look-ahead keep moving during hitstop.
	var real_delta := delta / maxf(Engine.time_scale, 0.0001)
	_update_focus(real_delta)
	_update_anchor()
	global_position = _target()
	_update_shake(real_delta)


func _update_focus(delta: float) -> void:
	var vx := _player.velocity.x
	var moving_dir := int(signf(vx)) if absf(vx) >= MIN_FOCUS_SPEED else 0
	if moving_dir != 0 and moving_dir == _candidate_dir:
		_candidate_time += delta
	else:
		_candidate_dir = moving_dir
		_candidate_time = 0.0
	if _candidate_dir != 0 and _candidate_time >= Tuning.feel_camera_lookahead_delay:
		_focus_dir = _candidate_dir
	_look_ahead = move_toward(_look_ahead, _focus_dir * Tuning.feel_camera_lookahead,
		Tuning.feel_camera_lookahead_speed * delta)


func _update_anchor() -> void:
	var y := _player.global_position.y
	if _player.is_on_floor() or _player.is_on_wall():
		_anchor_y = y
	elif y < _anchor_y - WINDOW_ABOVE:
		_anchor_y = y + WINDOW_ABOVE
	elif y > _anchor_y + WINDOW_BELOW:
		_anchor_y = y - WINDOW_BELOW


func _target() -> Vector2:
	return Vector2(_player.global_position.x + _look_ahead, _anchor_y + _height_offset)


func _update_shake(delta: float) -> void:
	var shake_offset := Vector2.ZERO
	if _shake_left > 0.0:
		_shake_left = maxf(_shake_left - delta, 0.0)
		var strength := _shake_strength * (_shake_left / _shake_duration)
		shake_offset = Vector2(randf_range(-strength, strength), randf_range(-strength, strength)).round()
	offset = shake_offset


## Starts a shake unless a stronger one is already running.
func shake(strength: float, duration: float) -> void:
	strength *= Settings.screenshake  # GDD 6.4: reduced screenshake option.
	if strength <= 0.0 or duration <= 0.0:
		return
	var current := _shake_strength * (_shake_left / _shake_duration) if _shake_left > 0.0 else 0.0
	if strength < current:
		return
	_shake_strength = strength
	_shake_duration = duration
	_shake_left = duration


## Jumps straight to the player (after respawn or level start).
func snap() -> void:
	_focus_dir = 0
	_candidate_dir = 0
	_candidate_time = 0.0
	_look_ahead = 0.0
	_shake_left = 0.0
	offset = Vector2.ZERO
	_anchor_y = _player.global_position.y
	global_position = _target()
	reset_smoothing()


func set_limits(bounds: Rect2) -> void:
	limit_left = int(bounds.position.x)
	limit_top = int(bounds.position.y)
	limit_right = int(bounds.end.x)
	limit_bottom = int(bounds.end.y)
