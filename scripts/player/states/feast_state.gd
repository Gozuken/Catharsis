extends PlayerState
## FEAST (GDD 3.4, unlockable): near a fresh body, lunge onto it and eat it.
## Grants i-frames, a dash and lunge refill, frenzy and a short speed boost
## (DuelistKit.on_feast). Short range and a short window after the kill, so it
## keeps the flow going without skipping rooms.

const MAX_APPROACH := 0.25
const EAT_TIME := 0.08

var _target: Enemy
var _time := 0.0
var _eating := false
var _eat_left := 0.0


func enter(_previous: int) -> void:
	var p := player
	p.kit.feast_buffer = 0.0
	_target = p.kit.find_feast_target()
	_time = 0.0
	_eating = false
	p.kit.iframes = maxf(p.kit.iframes, Tuning.feast_iframes * Progress.mod_mult("feast_iframes_mult"))
	p.jump_cut_armed = false
	Sfx.play("lunge", -6.0)


func physics_update(delta: float) -> int:
	var p := player
	_time += delta
	if _target == null or not is_instance_valid(_target):
		return p.resolve_free_state()
	if _eating:
		p.velocity = Vector2.ZERO
		p.mark_moved()
		_eat_left -= delta
		if _eat_left > 0.0:
			return Player.State.FEAST
		p.velocity = Vector2(p.input.move.x * Tuning.run_max_speed, -140.0)
		return p.resolve_free_state()

	var to_body := _target.center() - p.center()
	if to_body.length() <= 10.0 or _time >= MAX_APPROACH:
		_eat()
		p.velocity = Vector2.ZERO
		p.mark_moved()
		return Player.State.FEAST
	p.velocity = to_body.normalized() * Tuning.feast_speed
	if p.velocity.length() * delta > to_body.length():
		p.velocity = to_body / delta
	p.move()
	return Player.State.FEAST


func _eat() -> void:
	var p := player
	_eating = true
	_eat_left = EAT_TIME
	if _target.can_be_feasted():
		_target.consume()
		p.kit.on_feast()
		Hitstop.freeze(Tuning.feel_hitstop_hit)
		p.camera.shake(Tuning.feel_shake_hit, 0.1)
		Sfx.play("feast")
