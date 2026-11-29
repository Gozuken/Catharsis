extends PlayerState
## ATTACK: a committed strike (GDD 3.1). Startup, active and recovery phases;
## reduced movement control; only a dash can cancel it.
## Aim: up when holding up, down when holding down in the air, otherwise forward.
## A landed down strike bounces the player up (pogo).

enum Aim { FORWARD, UP, DOWN }

const THICKNESS := 18.0

var _aim := Aim.FORWARD
var _time := 0.0
var _already_hit := {}


func enter(_previous: int) -> void:
	var p := player
	p.attack_buffer = 0.0
	_time = 0.0
	_already_hit.clear()
	var aim := p.aim()
	if aim.y > 0 and not p.is_on_floor():
		_aim = Aim.DOWN
	elif aim.y < 0:
		_aim = Aim.UP
	else:
		_aim = Aim.FORWARD
	_place_hitbox()
	Sfx.play("swing", -6.0)


func exit(_next: int) -> void:
	player.attack_active = false
	player.attack_cooldown = Tuning.attack_cooldown


func physics_update(delta: float) -> int:
	var p := player
	if p.wants_dash():
		return Player.State.DASH
	# The swing must come out before a lunge can take over, so a strike is never lost.
	if _time >= Tuning.attack_startup + Tuning.attack_active:
		if p.wants_feast():
			return Player.State.FEAST
		if p.wants_lunge():
			return Player.State.LUNGE

	_time += delta
	var active_from := Tuning.attack_startup
	var active_until := active_from + Tuning.attack_active
	p.attack_active = _time >= active_from and _time < active_until
	if p.attack_active:
		_apply_hits()

	var control := Tuning.attack_ground_control if p.is_on_floor() else Tuning.attack_air_control
	p.apply_jump_cut()
	p.run(delta, control, false)
	p.apply_gravity(delta)
	p.move()

	if _time >= active_until + Tuning.attack_recovery:
		return p.resolve_free_state()
	return Player.State.ATTACK


func _place_hitbox() -> void:
	var p := player
	var reach := Tuning.attack_reach * Progress.mod_mult("attack_reach_mult")
	var half_w := Player.BODY_SIZE.x * 0.5
	var body_h := Player.BODY_SIZE.y
	var rect_shape := p.attack_shape.shape as RectangleShape2D
	match _aim:
		Aim.UP:
			rect_shape.size = Vector2(THICKNESS, reach)
			p.attack_shape.position = Vector2(0.0, -body_h - reach * 0.5 + 4.0)
		Aim.DOWN:
			# Bigger than the others: hitting downward while falling is the hard one.
			var down_reach := Tuning.attack_down_reach * Progress.mod_mult("attack_reach_mult")
			rect_shape.size = Vector2(Tuning.attack_down_width, down_reach)
			p.attack_shape.position = Vector2(0.0, down_reach * 0.5 - 4.0)
		_:
			# Starts at the body's center, so a target the player is overlapping
			# (common right after a dash) is still hit.
			rect_shape.size = Vector2(half_w + reach, THICKNESS)
			p.attack_shape.position = Vector2(p.facing * (half_w + reach) * 0.5, -body_h * 0.5)


func _aim_vector() -> Vector2:
	match _aim:
		Aim.UP:
			return Vector2.UP
		Aim.DOWN:
			return Vector2.DOWN
		_:
			return Vector2(player.facing, 0.0)


func _apply_hits() -> void:
	var p := player
	for area in p.attack_hitbox.get_overlapping_areas():
		var hurtbox := area as Hurtbox
		if hurtbox == null or _already_hit.has(hurtbox.get_instance_id()):
			continue
		_already_hit[hurtbox.get_instance_id()] = true
		var result := hurtbox.take_hit(int(Tuning.attack_damage), _aim_vector())
		if result == Hurtbox.Result.IGNORED:
			continue
		if _aim == Aim.DOWN:
			p.pogo()
		p.on_attack_landed(result == Hurtbox.Result.KILLED, hurtbox.get_parent() as Node2D, &"attack")
