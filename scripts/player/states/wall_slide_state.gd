extends PlayerState
## WALL_SLIDE: falling while pushing into a wall slides down at a capped speed.


func physics_update(delta: float) -> int:
	var p := player
	if p.wants_dash():
		return Player.State.DASH
	if p.wants_feast():
		return Player.State.FEAST
	if p.wants_lunge():
		return Player.State.LUNGE
	if p.wants_attack():
		p.facing = -p.wall_dir() if p.wall_dir() != 0 else p.facing  # Strike away from the wall.
		return Player.State.ATTACK
	if p.wants_grab():
		return Player.State.WALL_GRAB
	var jumped := p.try_wall_jump()

	if not jumped:
		var wall := p.wall_dir()
		if wall != 0 and p.input.move.x == wall and p.find_ledge(wall):
			return Player.State.MANTLE

	p.run(delta)
	p.apply_gravity(delta, Tuning.wall_slide_max_speed)
	p.move()

	if p.is_on_floor() or p.velocity.y < 0.0:
		return p.resolve_free_state()
	var side := p.wall_dir()
	if side == 0 or p.input.move.x != side:
		return Player.State.FALL
	return Player.State.WALL_SLIDE
