extends PlayerState
## MANTLE: automatic, fast climb over a ledge edge (GDD 3.1: never stalls the
## player, and refreshes the dash). The path was checked by Player.find_ledge,
## so the body is placed directly: rise first, then slide over the edge.

var _from := Vector2.ZERO
var _to := Vector2.ZERO
var _time := 0.0


func enter(_previous: int) -> void:
	var p := player
	_from = p.global_position
	_to = p.mantle_target
	_time = 0.0
	p.velocity = Vector2.ZERO
	p.jump_cut_armed = false
	p.refill_dash()
	p.allow_any_wall_jump()


func physics_update(delta: float) -> int:
	var p := player
	_time += delta
	var t := clampf(_time / Tuning.ledge_mantle_time, 0.0, 1.0)
	var rise := 1.0 - pow(1.0 - minf(t * 1.6, 1.0), 2.0)
	var slide := smoothstep(0.55, 1.0, t)
	p.global_position = Vector2(lerpf(_from.x, _to.x, slide), lerpf(_from.y, _to.y, rise))
	p.mark_moved()
	if t < 1.0:
		return Player.State.MANTLE
	# Leave with running speed so the flow continues.
	p.velocity = Vector2(p.input.move.x * Tuning.run_max_speed, 0.0)
	return Player.State.IDLE
