extends PlayerState
## WALL_GRAB: holding grab sticks to the wall. Up/down climbs and drains stamina
## (Celeste model, GDD 3.1). W both climbs and jumps, so jumping off only
## happens while pushing away from the wall.

## Small push into the wall so the body keeps contact while climbing.
const GRIP_PUSH := 10.0

var _wall := 0


func enter(_previous: int) -> void:
	var p := player
	_wall = p.wall_dir()
	if _wall != 0:
		p.facing = _wall
	p.velocity = Vector2.ZERO
	p.jump_cut_armed = false
	p.on_wall_grabbed(_wall)  # GDD 3.1: a wall grab refills the dash (once per wall).


func physics_update(delta: float) -> int:
	var p := player
	if p.wants_dash():
		return Player.State.DASH
	if p.wants_lunge():
		return Player.State.LUNGE

	if p.jump_buffer > 0.0:
		if p.input.move.x == -_wall and p.try_wall_jump():
			# Costs stamina, or jumping off and re-grabbing the same wall would
			# climb any height almost for free.
			p.stamina = maxf(p.stamina - Tuning.climb_jump_cost, 0.0)
			p.move()
			return p.resolve_free_state()
		p.jump_buffer = 0.0  # W while climbing means "up", not a delayed jump.

	_wall = p.wall_dir()
	if _wall == 0 or not p.input.grab_held or p.stamina <= 0.0:
		return Player.State.FALL
	if p.input.move.y < 0 and p.find_ledge(_wall):
		return Player.State.MANTLE

	var climb := p.input.move.y
	p.velocity.x = _wall * GRIP_PUSH
	p.velocity.y = climb * (Tuning.climb_up_speed if climb < 0 else Tuning.climb_down_speed)
	var drain := Tuning.climb_grab_drain + (Tuning.climb_up_drain if climb < 0 else 0.0)
	p.stamina = maxf(p.stamina - drain * delta, 0.0)
	p.move()

	if p.is_on_floor() and climb > 0:
		return Player.State.IDLE
	return Player.State.WALL_GRAB
