extends PlayerState
## IDLE and RUN: on the floor, running and starting jumps.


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
	if p.wants_grab():
		return Player.State.WALL_GRAB
	if p.wants_ground_jump():
		p.start_jump()
	p.run(delta)
	p.apply_gravity(delta)
	p.move()
	return p.resolve_free_state()
