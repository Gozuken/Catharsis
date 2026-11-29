extends PlayerState
## LUNGE: the duelist's attack-dash (GDD 3.4). Flies at the best target in a
## fixed range and hits on arrival; ends on contact, on a wall, or at max range.
## With no target it is a short whiff in the aimed direction. The player cannot
## be hit by enemies while lunging. Cooldown resets only on a hit on an already
## marked enemy or on a kill (see DuelistKit).

var _dir := Vector2.RIGHT
var _target: Enemy
var _time := 0.0
var _max_time := 0.0


func enter(_previous: int) -> void:
	var p := player
	var kit := p.kit
	kit.lunge_buffer = 0.0
	_target = kit.find_lunge_target()
	var reach := kit.lunge_range()
	if _target != null:
		_dir = (_target.center() - p.center()).normalized()
	else:
		var aim := Vector2(p.aim())
		if aim == Vector2.ZERO:
			aim = Vector2(p.facing, 0.0)
		if p.is_on_floor() and aim.y > 0.0:
			aim.y = 0.0
		_dir = aim.normalized()
		reach *= Tuning.lunge_whiff_mult
		if not p.is_on_floor():
			kit.air_whiff_used = true
	if absf(_dir.x) > 0.1:
		p.facing = int(signf(_dir.x))
	_time = 0.0
	_max_time = reach / maxf(Tuning.lunge_speed, 1.0)
	if not kit.frenzy.is_active():
		kit.lunge_cooldown = Tuning.lunge_cooldown
	kit.iframes = maxf(kit.iframes, Tuning.lunge_iframes)
	p.jump_cut_armed = false
	p.attack_active = true
	p.velocity = _dir * Tuning.lunge_speed
	Sfx.play("lunge")


func exit(_next: int) -> void:
	player.attack_active = false
	player.kit.iframes = maxf(player.kit.iframes, Tuning.lunge_iframes)


func physics_update(delta: float) -> int:
	var p := player
	# Light homing so a moving target is still reached.
	if _target != null and is_instance_valid(_target) and _target.is_alive():
		var want := (_target.center() - p.center()).normalized()
		_dir = _dir.slerp(want, clampf(10.0 * delta, 0.0, 1.0)).normalized()
	p.velocity = _dir * Tuning.lunge_speed
	p.move()
	_time += delta

	var hit := _find_contact()
	if hit != null:
		var hurtbox := hit as Hurtbox
		var victim := hurtbox.get_parent() as Node2D
		var result := hurtbox.take_hit(int(Tuning.lunge_damage), _dir)
		if result != Hurtbox.Result.IGNORED:
			var killed := result == Hurtbox.Result.KILLED
			var was_marked := p.on_attack_landed(killed, victim, &"lunge")
			if was_marked or killed:
				p.kit.lunge_cooldown = 0.0
			p.velocity = Vector2(-_dir.x * Tuning.lunge_bounce_x, -Tuning.lunge_bounce_y)
			p.facing = int(signf(_dir.x)) if absf(_dir.x) > 0.1 else p.facing
			return p.resolve_free_state()

	var blocked := p.is_on_wall() or p.is_on_ceiling() or (p.is_on_floor() and _dir.y > 0.5)
	if _time >= _max_time or blocked:
		p.velocity = _dir * Tuning.lunge_speed * 0.3
		if p.velocity.y < 0.0:
			p.velocity.y *= 0.5
		return p.resolve_free_state()
	return Player.State.LUNGE


## The first enemy hurtbox touching the body (or the target, when close enough).
func _find_contact() -> Area2D:
	var p := player
	if _target != null and is_instance_valid(_target) and _target.is_alive():
		if p.center().distance_to(_target.center()) <= Tuning.lunge_hit_radius + 8.0:
			var own: Area2D = _target.get_hurtbox()
			if own != null:
				return own
	for hurtbox in p.hurtboxes_in(p.body_rect().grow(4.0)):
		var owner := (hurtbox as Hurtbox).get_parent()
		if owner != null and owner.is_in_group(&"enemies") and owner.is_alive():
			return hurtbox
	return null
