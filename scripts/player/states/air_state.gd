extends PlayerState
## JUMP and FALL: airborne movement, coyote jumps, wall jumps, and the hand-offs
## to wall slide, wall grab and mantle.


func physics_update(delta: float) -> int:
	var p := player
	if p.wants_dash():
		return Player.State.DASH
	if p.wants_feast():
		return Player.State.FEAST
	if p.wants_lunge():
		return Player.State.LUNGE
	if p.wants_attack():
		return Player.State.ATTACK

	# Ground jump (coyote time) wins over a wall jump when both are possible.
	if p.wants_ground_jump():
		p.start_jump()
	else:
		p.try_wall_jump()

	var wall := p.wall_dir()
	if wall != 0 and p.input.move.x == wall and p.velocity.y > -Tuning.ledge_trigger_up_speed and p.find_ledge(wall):
		return Player.State.MANTLE
	if p.wants_grab():
		return Player.State.WALL_GRAB

	p.apply_jump_cut()
	p.run(delta)
	p.apply_gravity(delta)
	p.move()

	if p.is_on_floor():
		return p.resolve_free_state()
	if p.velocity.y > 0.0:
		wall = p.wall_dir()
		if wall != 0 and p.input.move.x == wall:
			return Player.State.WALL_SLIDE
	return p.resolve_free_state()
