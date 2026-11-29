extends PlayerState
## DASH: a fixed-speed, fixed-length burst in one of 8 directions (GDD 3.1).
## No gravity and no steering. Jumps and wall jumps can cancel it; attacks
## cannot (they are buffered until it ends).

var _dir := Vector2.RIGHT
var _time_left := 0.0
var _start := Vector2.ZERO


func enter(_previous: int) -> void:
	var p := player
	var aim := Vector2(p.aim())
	if aim == Vector2.ZERO:
		aim = Vector2(p.facing, 0.0)
	# On the floor a down-diagonal would only grind into the ground.
	if p.is_on_floor() and aim.y > 0.0 and aim.x != 0.0:
		aim.y = 0.0
	_dir = aim.normalized()
	if _dir.x != 0.0:
		p.facing = int(signf(_dir.x))
	p.dash_charges -= 1
	p.dash_buffer = 0.0
	p.wall_jump_lock = 0.0
	p.jump_cut_armed = false
	# Dashing toward a marked enemy (and in frenzy) goes further: same speed, longer.
	_time_left = Tuning.dash_duration * p.kit.dash_mult(_dir)
	_start = p.global_position
	p.on_dash_started()
	p.velocity = _dir * Tuning.dash_speed


func physics_update(delta: float) -> int:
	var p := player
	if p.jump_buffer > 0.0:
		# Dash into wall jump is a core chain (GDD 1.3), so it is always allowed.
		var can_ground_jump := Tuning.dash_jump_cancel > 0.5 and p.wants_ground_jump()
		var can_wall_jump := not p.is_on_floor() and p.wall_dir() != 0
		if can_ground_jump or can_wall_jump:
			_finish()
			if can_ground_jump:
				p.start_jump()
			else:
				p.try_wall_jump()
			p.move()
			return p.resolve_free_state()
	if p.wants_grab():
		_finish()
		return Player.State.WALL_GRAB

	p.velocity = _dir * Tuning.dash_speed
	p.move()
	_time_left -= delta
	if _time_left > 0.0:
		return Player.State.DASH
	_finish()
	return p.resolve_free_state()


## Ends the dash with a fixed fraction of its speed, so the exit is predictable.
func _finish() -> void:
	var p := player
	p.last_dash_distance = _start.distance_to(p.global_position)
	p.dash_cooldown = Tuning.dash_cooldown
	p.velocity = _dir * Tuning.dash_speed * Tuning.dash_end_speed_mult
	if p.velocity.y < 0.0:
		p.velocity.y *= Tuning.dash_end_up_mult
