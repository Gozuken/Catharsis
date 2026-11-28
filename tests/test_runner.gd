extends Node
## Headless movement and combat tests. Each test builds a small world, drives
## the player with scripted input, and checks the result. Run from a terminal:
##
##   Godot --headless --fixed-fps 60 --path <project folder> res://tests/test_runner.tscn
##
## The exit code is 0 when every test passes. A summary is printed and also
## written to res://tests/last_results.txt.

const PlayerScene := preload("res://scenes/player.tscn")
const BlockScript := preload("res://scripts/block.gd")
const LEVEL_SCENES := ["res://scenes/graybox_level.tscn", "res://scenes/test_room.tscn"]

const FLOOR_Y := 300.0
const FLOOR_RIGHT_EDGE := 1000.0
## A wall right of the start; its left face is at x = WALL_X.
const WALL_X := 300.0
## A block left of the start for mantling; its right face is at x = LEDGE_RIGHT.
const LEDGE_RIGHT := -136.0

var p: Player
var _world: Node2D
var _test_name := ""
var _test_failures := 0
var _passed := 0
var _failed: PackedStringArray = []
var _report: PackedStringArray = []


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	_begin("idle on floor"); await _setup(); await _test_idle(); await _end()
	_begin("run reaches max speed"); await _setup(); await _test_run(); await _end()
	_begin("full jump height"); await _setup(); await _test_full_jump(); await _end()
	_begin("short hop is lower"); await _setup(); await _test_short_hop(); await _end()
	_begin("coyote time"); await _setup(); await _test_coyote(); await _end()
	_begin("coyote time expires"); await _setup(); await _test_coyote_expires(); await _end()
	_begin("jump buffer"); await _setup(); await _test_jump_buffer(); await _end()
	_begin("dash distance and refill"); await _setup(); await _test_dash(); await _end()
	_begin("wall slide and wall jump"); await _setup(); await _test_wall_slide_and_jump(); await _end()
	_begin("no second wall jump off the same wall"); await _setup(); await _test_same_wall_jump_refused(); await _end()
	_begin("jump then W+D dash goes straight"); await _setup(); await _test_jump_side_dash_is_flat(); await _end()
	_begin("down strike while jump is held"); await _setup(); await _test_down_strike_with_jump_held(); await _end()
	_begin("debug fly ignores gravity and walls"); await _setup(); await _test_debug_fly(); await _end()
	_begin("climb drains stamina"); await _setup(); await _test_climb(); await _end()
	_begin("mantle onto ledge"); await _setup(); await _test_mantle(); await _end()
	_begin("three hits kill a dummy"); await _setup(); await _test_attack_kills_dummy(); await _end()
	_begin("kill refills dash in the air"); await _setup(); await _test_kill_refills_dash(); await _end()
	_begin("down strike pogo"); await _setup(); await _test_pogo(); await _end()
	_begin("dash cancels attack"); await _setup(); await _test_dash_cancels_attack(); await _end()
	_begin("attack does not cancel dash"); await _setup(); await _test_attack_does_not_cancel_dash(); await _end()
	_begin("spikes kill and respawn"); await _setup(); await _test_spikes(); await _end()
	_begin("falling out kills"); await _setup(); await _test_fall_death(); await _end()
	for path in LEVEL_SCENES:
		_begin("scene loads: " + path); await _test_scene_loads(path); await _end(false)
	_finish()


# --- tests -------------------------------------------------------------------

func _test_idle() -> void:
	await _frames(10)
	_check(p.is_on_floor(), "on floor")
	_check(p.state == Player.State.IDLE, "state IDLE, got %s" % p.state_name())


func _test_run() -> void:
	p.input.press(&"move_right")
	await _frames(30)
	_check(is_equal_approx(p.velocity.x, Tuning.run_max_speed), "speed %.1f" % p.velocity.x)
	_check(p.state == Player.State.RUN, "state RUN, got %s" % p.state_name())


func _test_full_jump() -> void:
	var height := await _measure_jump(60)
	_check(absf(height - Tuning.jump_height) <= 4.0, "height %.1f, expected %.1f" % [height, Tuning.jump_height])
	_check(p.is_on_floor(), "landed again")


func _test_short_hop() -> void:
	var height := await _measure_jump(1)
	_check(height < Tuning.jump_height * 0.5, "height %.1f" % height)


func _test_coyote() -> void:
	await _place(Vector2(FLOOR_RIGHT_EDGE - 30.0, FLOOR_Y))
	p.input.press(&"move_right")
	var ok_1 := await _until(func() -> bool: return not p.is_on_floor(), 60)
	_check(ok_1, "walked off the edge")
	await _frames(int(Tuning.forgiveness_coyote_time * 60.0 * 0.5))
	p.input.press(&"jump")
	await _frames(1)
	_check(p.state == Player.State.JUMP and p.velocity.y < 0.0, "late jump still works, state %s" % p.state_name())


func _test_coyote_expires() -> void:
	await _place(Vector2(FLOOR_RIGHT_EDGE - 30.0, FLOOR_Y))
	p.input.press(&"move_right")
	var ok_2 := await _until(func() -> bool: return not p.is_on_floor(), 60)
	_check(ok_2, "walked off the edge")
	await _frames(int(Tuning.forgiveness_coyote_time * 60.0) + 3)
	p.input.press(&"jump")
	await _frames(1)
	_check(p.velocity.y > 0.0, "no jump after coyote time, vel.y %.1f" % p.velocity.y)


func _test_jump_buffer() -> void:
	await _place(Vector2(0.0, FLOOR_Y - 80.0))
	var near_floor := await _until(func() -> bool: return p.velocity.y > 0.0 and p.global_position.y > FLOOR_Y - 12.0, 90)
	_check(near_floor and not p.is_on_floor(), "pressed while still in the air")
	p.input.press(&"jump")
	var jumped := await _until(func() -> bool: return p.state == Player.State.JUMP and p.velocity.y < 0.0, 12)
	_check(jumped, "jumped on landing")


func _test_dash() -> void:
	p.input.press(&"jump")
	await _frames(10)
	p.input.press(&"move_right")
	p.input.press(&"dash")
	await _frames(1)
	_check(p.state == Player.State.DASH, "state DASH, got %s" % p.state_name())
	_check(p.dash_charges == Tuning.max_dash_charges() - 1, "a charge was used")
	var ok_3 := await _until(func() -> bool: return p.state != Player.State.DASH, 30)
	_check(ok_3, "dash ended")
	var expected := Tuning.dash_speed * Tuning.dash_duration
	var tolerance := Tuning.dash_speed / 60.0 + 1.0
	_check(absf(p.last_dash_distance - expected) <= tolerance,
		"distance %.1f, expected %.1f" % [p.last_dash_distance, expected])
	var ok_4 := await _until(func() -> bool: return p.is_on_floor(), 90)
	_check(ok_4, "landed")
	await _frames(1)
	_check(p.dash_charges == Tuning.max_dash_charges(), "refilled on the ground")


func _test_wall_slide_and_jump() -> void:
	await _place(Vector2(WALL_X - Player.BODY_SIZE.x * 0.5 - 1.0, 150.0))
	p.input.press(&"move_right")
	var ok_5 := await _until(func() -> bool: return p.state == Player.State.WALL_SLIDE, 60)
	_check(ok_5, "started sliding")
	await _frames(20)
	_check(p.velocity.y <= Tuning.wall_slide_max_speed + 0.01, "slide speed %.1f" % p.velocity.y)
	p.input.press(&"jump")
	await _frames(1)
	_check(p.state == Player.State.JUMP, "state JUMP, got %s" % p.state_name())
	_check(p.velocity.x < 0.0 and p.velocity.y < 0.0, "jumped up and away")
	var vx := p.velocity.x
	await _frames(2)
	_check(is_equal_approx(p.velocity.x, vx), "control lockout holds the push-off")


func _test_same_wall_jump_refused() -> void:
	await _place(Vector2(WALL_X - Player.BODY_SIZE.x * 0.5 - 1.0, 150.0))
	p.input.press(&"move_right")
	var sliding := await _until(func() -> bool: return p.state == Player.State.WALL_SLIDE, 60)
	_check(sliding, "started sliding")
	p.input.press(&"jump")
	await _frames(1)
	p.input.release(&"jump")
	_check(p.velocity.x < 0.0, "first wall jump pushed away")
	var back := await _until(func() -> bool: return p.wall_dir() == 1, 60)
	_check(back, "drifted back to the same wall")
	_check(not p.is_on_floor(), "still in the air")
	p.input.press(&"jump")
	await _frames(1)
	_check(p.velocity.x >= 0.0, "second wall jump off the same wall was refused, vel.x %.1f" % p.velocity.x)


func _test_jump_side_dash_is_flat() -> void:
	# W is jump and up: holding it from the jump plus D must dash right, not up-right.
	p.input.press(&"jump")
	p.input.press(&"move_up")
	await _frames(8)
	p.input.press(&"move_right")
	p.input.press(&"dash")
	await _frames(2)
	_check(p.state == Player.State.DASH, "dashing")
	_check(absf(p.velocity.y) < 0.01 and p.velocity.x > 0.0, "flat dash, vel %s" % p.velocity)


func _test_down_strike_with_jump_held() -> void:
	_add_dummy(Vector2(0.0, 200.0), 3)
	await _place(Vector2(0.0, 160.0))
	p.input.press(&"jump")
	p.input.press(&"move_up")
	p.input.press(&"move_down")
	p.input.press(&"attack")
	var bounced := await _until(func() -> bool: return p.velocity.y < -Tuning.attack_pogo_speed * 0.8, 20)
	_check(bounced, "down strike bounced while W was held, vel.y %.1f" % p.velocity.y)


func _test_debug_fly() -> void:
	p.input.press(&"debug_fly")
	await _frames(1)
	p.input.release(&"debug_fly")
	_check(p.state == Player.State.FLY, "flying, got %s" % p.state_name())
	var y := p.global_position.y
	await _frames(20)
	_check(is_equal_approx(p.global_position.y, y), "no gravity while flying")
	p.input.press(&"move_right")
	var through := await _until(func() -> bool: return p.global_position.x > WALL_X + 40.0, 120)
	_check(through, "flew through the wall")
	await _frames(int(Tuning.debug_fly_ramp_time * 60.0) + 5)
	var top_speed := Tuning.debug_fly_speed * Tuning.debug_fly_max_mult
	_check(p.velocity.length() > top_speed * 0.95, "sped up while holding, %.0f" % p.velocity.length())
	p.input.release(&"move_right")
	p.input.press(&"debug_fly")
	await _frames(1)
	_check(p.state != Player.State.FLY and p.collision_mask == PhysicsLayers.WORLD, "back to normal")


func _test_climb() -> void:
	await _place(Vector2(WALL_X - Player.BODY_SIZE.x * 0.5 - 1.0, FLOOR_Y))
	p.input.press(&"grab")
	p.input.press(&"move_up")
	await _frames(1)
	_check(p.state == Player.State.WALL_GRAB, "state WALL_GRAB, got %s" % p.state_name())
	var start_y := p.global_position.y
	await _frames(20)
	_check(p.global_position.y < start_y - 10.0, "climbed up")
	_check(p.stamina < Tuning.climb_stamina_max, "stamina drained")
	var max_frames := int(Tuning.climb_stamina_max / (Tuning.climb_grab_drain + Tuning.climb_up_drain) * 60.0) + 10
	var let_go := await _until(func() -> bool: return p.state != Player.State.WALL_GRAB, max_frames)
	_check(let_go and p.stamina <= 0.0, "let go when stamina ran out")


func _test_mantle() -> void:
	await _place(Vector2(LEDGE_RIGHT + Player.BODY_SIZE.x * 0.5, FLOOR_Y))
	p.input.press(&"move_left")
	p.input.press(&"jump")
	var ok_6 := await _until(func() -> bool: return p.state == Player.State.MANTLE, 60)
	_check(ok_6, "started a mantle")
	var ok_7 := await _until(func() -> bool: return p.state != Player.State.MANTLE, 30)
	_check(ok_7, "mantle ended")
	await _frames(3)
	var top := FLOOR_Y - _ledge_height()
	_check(p.is_on_floor(), "standing")
	_check(absf(p.global_position.y - top) < 1.5 and p.global_position.x < LEDGE_RIGHT,
		"on top of the ledge, at %s" % p.global_position)


func _test_attack_kills_dummy() -> void:
	var dummy := _add_dummy(Vector2(24.0, FLOOR_Y), 3)
	var kills := [0]
	p.attack_landed.connect(func(killed: bool) -> void: kills[0] += int(killed))
	for i in 3:
		p.input.press(&"attack")
		await _frames(1)
		p.input.release(&"attack")
		var ok_8 := await _until(func() -> bool: return p.state != Player.State.ATTACK, 60)
		_check(ok_8, "attack %d ended" % i)
		await _frames(int(Tuning.attack_cooldown * 60.0) + 2)
	_check(dummy.hp == 0, "dummy hp %d" % dummy.hp)
	_check(kills[0] == 1, "one kill reported, got %d" % kills[0])


func _test_kill_refills_dash() -> void:
	_add_dummy(Vector2(24.0, 215.0), 1)
	await _place(Vector2(0.0, 200.0))
	p.dash_charges = 0
	p.input.press(&"attack")
	var killed := await _until(func() -> bool: return p.dash_charges == Tuning.max_dash_charges(), 20)
	_check(killed and not p.is_on_floor(), "dash refilled in the air")


func _test_pogo() -> void:
	_add_dummy(Vector2(0.0, 200.0), 3)
	await _place(Vector2(0.0, 160.0))
	p.input.press(&"move_down")
	p.input.press(&"attack")
	var bounced := await _until(func() -> bool: return p.velocity.y < -Tuning.attack_pogo_speed * 0.8, 20)
	_check(bounced, "bounced up, vel.y %.1f" % p.velocity.y)


func _test_dash_cancels_attack() -> void:
	p.input.press(&"attack")
	await _frames(2)
	_check(p.state == Player.State.ATTACK, "attacking")
	p.input.press(&"dash")
	await _frames(1)
	_check(p.state == Player.State.DASH, "state DASH, got %s" % p.state_name())


func _test_attack_does_not_cancel_dash() -> void:
	p.input.press(&"dash")
	await _frames(1)
	p.input.press(&"attack")
	await _frames(1)
	_check(p.state == Player.State.DASH, "still dashing, got %s" % p.state_name())


func _test_spikes() -> void:
	var spikes := Spikes.new()
	spikes.position = Vector2(100.0, FLOOR_Y - 8.0)
	spikes.size = Vector2(32.0, 8.0)
	_world.add_child(spikes)
	await _place(Vector2(116.0, FLOOR_Y - 40.0))
	p.spawn_point = Vector2(0.0, FLOOR_Y)
	var ok_9 := await _until(func() -> bool: return p.state == Player.State.DEAD, 60)
	_check(ok_9, "died")
	var frames := int(Tuning.feel_respawn_delay * 60.0) + 10
	var ok_10 := await _until(func() -> bool: return p.state == Player.State.IDLE, frames)
	_check(ok_10, "respawned")
	_check(p.global_position.distance_to(p.spawn_point) < 1.0, "at the spawn point")
	_check(p.deaths == 1, "one death counted")


func _test_fall_death() -> void:
	p.kill_y = FLOOR_Y + 100.0
	await _place(Vector2(FLOOR_RIGHT_EDGE + 50.0, FLOOR_Y))
	var ok_11 := await _until(func() -> bool: return p.state == Player.State.DEAD, 90)
	_check(ok_11, "died below the kill height")


func _test_scene_loads(path: String) -> void:
	var packed := load(path) as PackedScene
	_check(packed != null, "scene file loads")
	if packed == null:
		return
	var level := packed.instantiate()
	add_child(level)
	await _frames(20)
	var player := level.get_node_or_null("Player") as Player
	_check(player != null, "has a Player")
	if player != null:
		_check(player.is_on_floor() and player.state == Player.State.IDLE, "player stands at the start")
		_check(player.illegal_transitions == 0, "no illegal state transitions")
	remove_child(level)
	level.queue_free()
	await get_tree().process_frame


# --- world building ------------------------------------------------------------

func _setup() -> void:
	Hitstop.cancel()
	_world = Node2D.new()
	add_child(_world)
	_add_block(Vector2(-400.0, FLOOR_Y), Vector2(FLOOR_RIGHT_EDGE + 400.0, 60.0))
	_add_block(Vector2(WALL_X, -200.0), Vector2(32.0, FLOOR_Y + 200.0))
	var ledge_h := _ledge_height()
	_add_block(Vector2(LEDGE_RIGHT - 64.0, FLOOR_Y - ledge_h), Vector2(64.0, ledge_h))
	p = PlayerScene.instantiate() as Player
	p.position = Vector2(0.0, FLOOR_Y)
	_world.add_child(p)
	p.input.scripted = true
	await _frames(2)


## Taller than a jump, but within mantle reach of the jump's peak.
func _ledge_height() -> float:
	return Tuning.jump_height + Tuning.ledge_max_rise * 0.5


func _add_block(pos: Vector2, size: Vector2) -> void:
	var block = BlockScript.new()
	block.position = pos
	block.size = size
	_world.add_child(block)


func _add_dummy(feet: Vector2, hp: int) -> TrainingDummy:
	var dummy := TrainingDummy.new()
	dummy.max_hp = hp
	dummy.position = feet
	_world.add_child(dummy)
	return dummy


func _place(feet: Vector2) -> void:
	p.global_position = feet
	p.spawn_point = feet
	p.velocity = Vector2.ZERO
	await _frames(2)


## Presses jump, holds it for `hold_frames`, and returns the height reached.
func _measure_jump(hold_frames: int) -> float:
	var start_y := p.global_position.y
	var peak := start_y
	p.input.press(&"jump")
	for i in 60:
		if i == hold_frames:
			p.input.release(&"jump")
		await _frames(1)
		peak = minf(peak, p.global_position.y)
	return start_y - peak


# --- harness -------------------------------------------------------------------

func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


## Waits until `condition` is true, for at most `max_frames`. Returns the result.
func _until(condition: Callable, max_frames: int) -> bool:
	for i in max_frames:
		if condition.call():
			return true
		await get_tree().physics_frame
	return condition.call()


func _check(ok: bool, what: String) -> void:
	if ok:
		return
	_test_failures += 1
	_report.append("    - " + what)


func _begin(test_name: String) -> void:
	_test_name = test_name
	_test_failures = 0


func _end(uses_world: bool = true) -> void:
	if uses_world:
		_check(p.illegal_transitions == 0, "no illegal state transitions")
		p.input.release_all()
		remove_child(_world)
		_world.queue_free()
		_world = null
		p = null
	if _test_failures == 0:
		_passed += 1
		_report.append("PASS  " + _test_name)
	else:
		_failed.append(_test_name)
		# Put the test name above its failure lines.
		var details := PackedStringArray()
		while _report.size() > 0 and _report[_report.size() - 1].begins_with("    - "):
			details.insert(0, _report[_report.size() - 1])
			_report.remove_at(_report.size() - 1)
		_report.append("FAIL  " + _test_name)
		_report.append_array(details)
	Hitstop.cancel()
	await get_tree().process_frame


func _finish() -> void:
	_report.append("")
	_report.append("%d passed, %d failed" % [_passed, _failed.size()])
	var text := "\n".join(_report)
	print(text)
	var file := FileAccess.open("res://tests/last_results.txt", FileAccess.WRITE)
	if file != null:
		file.store_string(text + "\n")
		file.close()
	get_tree().quit(0 if _failed.is_empty() else 1)
