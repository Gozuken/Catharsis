class_name Boss
extends Enemy
## The zone 1 boss: an intelligent corrupted human with three phases (GDD 3.2:
## a checkpoint per phase). Every move is telegraphed and readable:
## - Rush: crouches, the lane is shown, then charges to the wall. From phase 2 it
##   turns and rushes back once.
## - Slam: leaps toward the player, the landing spot is marked, and the landing
##   sends a low shockwave both ways (jump it).
## - Volley (phase 2+): a fan of slow bolts at the player. Two fans in phase 3.
## Phase 3 also calls one wisp. Breaking a phase gives a short pause (roar,
## invulnerable) and saves the phase as the new checkpoint.

signal phase_changed(phase: int)
signal defeated

enum Move { RUSH, SLAM, VOLLEY }

const PHASES := 3

@export var boss_name := "Iskar, the Ash Warden"

## Current phase, 0-based.
var phase := 0
## Phase to restart from after the player dies (the phase checkpoint).
var start_phase := 0
## Set by the arena when the fight starts.
var active := false
## The arena in world space; moves stay inside it.
var arena_rect := Rect2()

var _move := Move.RUSH
var _last_move := -1
var _rushes_left := 0
var _volleys_left := 0
var _slam_x := 0.0
var _landed := false
var _summons: Array = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	is_boss = true
	_rng.seed = 7
	super._ready()


func phase_hp(index: int) -> int:
	return int(stat("hp_phase%d" % (index + 1), 10))


func _on_reset() -> void:
	phase = start_phase
	max_hp = phase_hp(phase)
	hp = max_hp
	active = false
	_last_move = -1
	_rng.seed = 7
	for summon in _summons:
		if is_instance_valid(summon):
			summon.queue_free()
	_summons.clear()


## Starts the fight (or the phase, after a respawn) with a roar.
func activate() -> void:
	if active or not is_alive():
		return
	active = true
	set_ai(AI.SPECIAL)
	Sfx.play("boss_roar")
	if phase == 2:
		_summon()


func _invulnerable() -> bool:
	return not active or ai == AI.SPECIAL


func is_targetable() -> bool:
	return super.is_targetable() and active


func receive_hit(damage: int, direction: Vector2) -> Hurtbox.Result:
	if not is_alive() or _invulnerable():
		return Hurtbox.Result.IGNORED
	hp = maxi(hp - maxi(damage, 1), 0)
	_flash = FLASH_TIME
	_knock = direction * 2.0
	damaged.emit(self)
	if hp > 0:
		return Hurtbox.Result.HIT
	if phase + 1 < PHASES:
		_next_phase()
		return Hurtbox.Result.KILLED  # A phase break pays out like a kill.
	_die()
	defeated.emit()
	return Hurtbox.Result.KILLED


func _next_phase() -> void:
	phase += 1
	max_hp = phase_hp(phase)
	hp = max_hp
	marked = false
	lethal_body = false
	set_ai(AI.SPECIAL)
	Sfx.play("boss_roar")
	var p := player()
	if p != null:
		p.camera.shake(Tuning.feel_shake_death, 0.4)
	for bolt in get_tree().get_nodes_in_group(&"enemy_projectiles"):
		bolt.queue_free()
	if phase == 2:
		_summon()
	phase_changed.emit(phase)


func _on_enter(state: AI) -> void:
	lethal_body = state == AI.ATTACK and _move == Move.RUSH
	if state == AI.TELEGRAPH:
		Sfx.play("telegraph", -4.0)


func _ai(delta: float) -> void:
	if not active:
		velocity.x = 0.0
		return
	match ai:
		AI.SPECIAL:
			velocity.x = 0.0
			if ai_time >= float(stat("phase_pause", 1.4)):
				_choose_move()
		AI.CHASE:
			# Short reposition toward the player between moves.
			face_player()
			velocity.x = facing * float(stat("walk_speed", 60.0))
			if ai_time >= float(stat("idle_time", 0.6)) / (1.0 + phase * 0.25):
				_choose_move()
		AI.TELEGRAPH:
			velocity.x = move_toward(velocity.x, 0.0, 900.0 * delta)
			_telegraph()
		AI.ATTACK:
			match _move:
				Move.RUSH:
					_rush()
				Move.SLAM:
					_slam()
				Move.VOLLEY:
					set_ai(AI.RECOVER)
		AI.RECOVER:
			velocity.x = move_toward(velocity.x, 0.0, 900.0 * delta)
			if ai_time >= float(stat("recover", 0.9)) / (1.0 + phase * 0.15):
				set_ai(AI.CHASE)


func _choose_move() -> void:
	var options: Array = [Move.RUSH, Move.SLAM]
	if phase >= 1:
		options.append(Move.VOLLEY)
	options.erase(_last_move)
	_move = options[_rng.randi() % options.size()]
	_last_move = _move
	face_player()
	_rushes_left = 1 if phase >= 1 else 0
	_volleys_left = 2 if phase >= 2 else 1
	set_ai(AI.TELEGRAPH)


func _telegraph() -> void:
	var speed_up := 1.0 + phase * 0.1
	match _move:
		Move.RUSH:
			var lane_end := arena_rect.end.x if facing > 0 else arena_rect.position.x
			var x0 := minf(global_position.x, lane_end)
			telegraph_rect = Rect2(Vector2(x0, global_position.y - size.y), Vector2(absf(lane_end - global_position.x), size.y))
			if ai_time >= telegraph_time(float(stat("rush_telegraph", 0.7))) / speed_up:
				set_ai(AI.ATTACK)
				Sfx.play("charge")
		Move.SLAM:
			var p := player()
			if p != null:
				_slam_x = clampf(p.global_position.x, arena_rect.position.x + 24.0, arena_rect.end.x - 24.0)
			telegraph_rect = Rect2(Vector2(_slam_x - 18.0, global_position.y - 6.0), Vector2(36.0, 6.0))
			if ai_time >= telegraph_time(float(stat("slam_telegraph", 0.5))) / speed_up:
				_start_slam()
		Move.VOLLEY:
			var p := player()
			if p != null:
				face_player()
				telegraph_line = PackedVector2Array([center(), center() + (p.center() - center()).normalized() * 60.0])
			if ai_time >= telegraph_time(float(stat("volley_telegraph", 0.6))) / speed_up:
				_fire_volley()
				_volleys_left -= 1
				if _volleys_left > 0:
					set_ai(AI.TELEGRAPH)
					ai_time = telegraph_time(float(stat("volley_telegraph", 0.6))) * 0.4
				else:
					set_ai(AI.RECOVER)


func _rush() -> void:
	velocity.x = facing * float(stat("rush_speed", 330.0)) * (1.0 + phase * 0.08)
	if is_on_wall() or wall_ahead(facing) or ai_time > 2.5:
		velocity.x = 0.0
		var p := player()
		if p != null:
			p.camera.shake(Tuning.feel_shake_kill, 0.15)
		Sfx.play("slam", -6.0)
		if _rushes_left > 0:
			_rushes_left -= 1
			facing = -facing
			set_ai(AI.TELEGRAPH)
			ai_time = telegraph_time(float(stat("rush_telegraph", 0.7))) * 0.5
		else:
			set_ai(AI.RECOVER)


func _start_slam() -> void:
	set_ai(AI.ATTACK)
	_landed = false
	var jump := float(stat("slam_jump", 420.0))
	var airtime := 2.0 * jump / GRAVITY
	velocity = Vector2((_slam_x - global_position.x) / airtime, -jump)
	Sfx.play("jump")


func _slam() -> void:
	telegraph_rect = Rect2(Vector2(_slam_x - 18.0, home.y - 6.0), Vector2(36.0, 6.0))
	lethal_body = velocity.y > 0.0
	if ai_time > 0.1 and is_on_floor() and not _landed:
		_landed = true
		velocity.x = 0.0
		lethal_body = false
		telegraph_rect = Rect2()
		var p := player()
		if p != null:
			p.camera.shake(Tuning.feel_shake_death, 0.2)
		Sfx.play("slam")
		for dir in [-1, 1]:
			var wave := Shockwave.new()
			wave.position = global_position + Vector2(dir * size.x * 0.5, 0.0)
			wave.direction = dir
			wave.speed = float(stat("shock_speed", 170.0)) * (1.0 + phase * 0.12)
			get_parent().add_child(wave)
		set_ai(AI.RECOVER)


func _fire_volley() -> void:
	var p := player()
	if p == null:
		return
	var count := int(stat("volley_count_p%d" % (phase + 1), 3))
	var base := (p.center() - center()).angle()
	var spread := deg_to_rad(float(stat("volley_spread", 22.0)))
	for i in count:
		var t := 0.0 if count == 1 else float(i) / (count - 1) - 0.5
		var bolt := EnemyProjectile.new()
		bolt.position = center()
		bolt.velocity = Vector2.RIGHT.rotated(base + t * spread * 2.0) * float(stat("shot_speed", 130.0))
		bolt.color = Color(1.0, 0.25, 0.3)
		get_parent().add_child(bolt)
	Sfx.play("shoot")


func _summon() -> void:
	var wisp := Wisp.new()
	wisp.kind = "wisp"
	wisp.position = Vector2(arena_rect.get_center().x, arena_rect.position.y + 64.0) if arena_rect.size != Vector2.ZERO else global_position + Vector2(0, -80)
	get_parent().add_child.call_deferred(wisp)
	_summons.append(wisp)


func _draw_body(rect: Rect2, color: Color) -> void:
	var phase_tint := color.lerp(Color(0.9, 0.1, 0.15), phase * 0.25)
	# Cloak (wider at the bottom), head, glowing eyes.
	draw_colored_polygon(PackedVector2Array([
		rect.position + Vector2(4, 10), rect.position + Vector2(rect.size.x - 4, 10),
		rect.end + Vector2(4, 0), Vector2(rect.position.x - 4, rect.end.y)]), phase_tint)
	draw_rect(Rect2(rect.position + Vector2(rect.size.x * 0.5 - 6.0, 0), Vector2(12, 12)), phase_tint.darkened(0.2))
	var eye := Vector2(rect.get_center().x + facing * 3.0, rect.position.y + 5.0)
	draw_rect(Rect2(eye - Vector2(3, 1), Vector2(6, 2)), Color(1.0, 0.85, 0.3))
	if ai == AI.SPECIAL and active:
		var r := 20.0 + ai_time * 30.0
		draw_arc(rect.get_center(), r, 0.0, TAU, 24, Color(1.0, 0.3, 0.3, maxf(0.6 - ai_time * 0.4, 0.0)), 2.0)


func _draw_hp(_rect: Rect2) -> void:
	pass  # The HUD shows the boss bar.
