extends PlayerState
## FLY (debug only): free flight with no gravity and no collisions, so any spot
## in a level can be reached quickly. Holding one direction speeds up, reaching
## the max multiplier after debug.fly_ramp_time seconds. Hazards and the kill
## height are ignored; checkpoints still register.

var _held_dir := Vector2i.ZERO
var _held_time := 0.0


func enter(_previous: int) -> void:
	player.velocity = Vector2.ZERO
	player.collision_mask = 0
	_held_dir = Vector2i.ZERO
	_held_time = 0.0


func exit(_next: int) -> void:
	player.collision_mask = PhysicsLayers.WORLD
	player.velocity = Vector2.ZERO


func physics_update(delta: float) -> int:
	var p := player
	var dir := p.input.move
	if dir != _held_dir:
		_held_dir = dir
		_held_time = 0.0
	elif dir != Vector2i.ZERO:
		_held_time += delta
	var ramp := clampf(_held_time / maxf(Tuning.debug_fly_ramp_time, 0.01), 0.0, 1.0)
	var speed := Tuning.debug_fly_speed * lerpf(1.0, Tuning.debug_fly_max_mult, ramp)
	p.velocity = Vector2(dir).normalized() * speed
	p.global_position += p.velocity * delta
	p.mark_moved()
	return Player.State.FLY
