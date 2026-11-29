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
const LEVEL_SCENES := ["res://scenes/graybox_level.tscn", "res://scenes/test_room.tscn", "res://scenes/zone1.tscn"]
const MENU_SCENES := ["res://scenes/main_menu.tscn", "res://scenes/intro.tscn"]
const HuskScript := preload("res://scripts/enemies/husk.gd")
const SpitterScript := preload("res://scripts/enemies/spitter.gd")
const ChargerScript := preload("res://scripts/enemies/charger.gd")
const WispScript := preload("res://scripts/enemies/wisp.gd")
const ZONE_SCENE := "res://scenes/zone1.tscn"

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
	# Never touch the real save or settings, and ignore the player's own settings.
	Progress.persist = false
	Progress.new_game()
	Settings.persist = false
	_default_settings()
	_run.call_deferred()


func _default_settings() -> void:
	Settings.assist_extra_dash = 0
	Settings.assist_game_speed = 1.0
	Settings.assist_telegraph = 1.0
	Settings.assist_invincible = false
	Settings.screenshake = 1.0
	Settings.keybinds = {}
	InputSetup.bind_defaults()
	Settings.apply()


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
	_begin("wall jump from a grab costs stamina"); await _setup(); await _test_grab_jump_cost(); await _end()
	_begin("mantle onto ledge"); await _setup(); await _test_mantle(); await _end()
	_begin("three hits kill a dummy"); await _setup(); await _test_attack_kills_dummy(); await _end()
	_begin("kill refills dash in the air"); await _setup(); await _test_kill_refills_dash(); await _end()
	_begin("down strike pogo"); await _setup(); await _test_pogo(); await _end()
	_begin("dash cancels attack"); await _setup(); await _test_dash_cancels_attack(); await _end()
	_begin("attack does not cancel dash"); await _setup(); await _test_attack_does_not_cancel_dash(); await _end()
	_begin("spikes kill and respawn"); await _setup(); await _test_spikes(); await _end()
	_begin("falling out kills"); await _setup(); await _test_fall_death(); await _end()
	_begin("all scripts compile"); _test_scripts_compile(); await _end(false)
	_begin("strike marks an enemy"); await _setup(); await _test_strike_marks(); await _end()
	_begin("at most two marks"); await _setup(); await _test_mark_limit(); await _end()
	_begin("lunge reaches a target and hits"); await _setup(); await _test_lunge_hits(); await _end()
	_begin("lunge resets on a marked hit"); await _setup(); await _test_lunge_reset(); await _end()
	_begin("lunge whiff goes on cooldown"); await _setup(); await _test_lunge_whiff(); await _end()
	_begin("frenzy: speed, free lunge, cooldown"); await _setup(); await _test_frenzy(); await _end()
	_begin("frenzy: one air whiff per jump"); await _setup(); await _test_frenzy_air_whiff(); await _end()
	_begin("frenzy decays without hits"); await _setup(); await _test_frenzy_decay(); await _end()
	_begin("marked kill fills frenzy more"); await _setup(); await _test_marked_kill_fill(); await _end()
	_begin("feast needs the unlock"); await _setup(); await _test_feast_locked(); await _end()
	_begin("feast eats a fresh body"); await _setup(); await _test_feast(); await _end()
	_begin("i-frames ignore enemy hits only"); await _setup(); await _test_iframes(); await _end()
	_begin("husk telegraphs, then kills"); await _setup(); await _test_husk_attack(); await _end()
	_begin("spitter bolt kills"); await _setup(); await _test_spitter(); await _end()
	_begin("bolts can be struck away"); await _setup(); await _test_strike_bolt(); await _end()
	_begin("charger stuns itself on a wall"); await _setup(); await _test_charger(); await _end()
	_begin("wisp dives at the player"); await _setup(); await _test_wisp(); await _end()
	_begin("blood dash cuts marked enemies"); await _setup(); await _test_blood_dash(); await _end()
	_begin("assist: extra dash and invincibility"); await _setup(); await _test_assist(); await _end()
	_begin("modifiers stack and cap at 3"); _test_modifiers(); await _end(false)
	_begin("rebinding a key"); _test_rebind(); await _end(false)
	_begin("zone has the full roster"); await _test_zone_contents(); await _end(false)
	_begin("checkpoint keeps kills, respawn resets the rest"); await _test_zone_respawn(); await _end(false)
	_begin("save and continue at the checkpoint"); await _test_save_continue(); await _end(false)
	_begin("elite arena locks and opens"); await _test_elite_arena(); await _end(false)
	_begin("boss phases, phase checkpoint, zone complete"); await _test_boss(); await _end(false)
	for path in LEVEL_SCENES:
		_begin("scene loads: " + path); await _test_scene_loads(path); await _end(false)
	for path in MENU_SCENES:
		_begin("menu loads: " + path); await _test_menu_loads(path); await _end(false)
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


func _test_grab_jump_cost() -> void:
	await _place(Vector2(WALL_X - Player.BODY_SIZE.x * 0.5 - 1.0, FLOOR_Y - 120.0))
	p.input.press(&"grab")
	await _frames(3)
	_check(p.state == Player.State.WALL_GRAB, "state WALL_GRAB, got %s" % p.state_name())
	var before := p.stamina
	p.input.press(&"move_left")
	p.input.press(&"jump")
	await _frames(2)
	p.input.release(&"jump")
	_check(p.state != Player.State.WALL_GRAB, "jumped off the wall, state %s" % p.state_name())
	_check(before - p.stamina >= Tuning.climb_jump_cost - 0.01,
		"stamina %.1f -> %.1f, cost %.1f" % [before, p.stamina, Tuning.climb_jump_cost])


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


# --- duelist and enemies ---------------------------------------------------------------

func _test_scripts_compile() -> void:
	var paths := _scripts_in("res://scripts")
	_check(paths.size() > 30, "found %d scripts" % paths.size())
	for path in paths:
		var script := load(path) as GDScript
		_check(script != null and script.can_instantiate(), "compiles: " + path)


func _scripts_in(dir_path: String) -> PackedStringArray:
	var found := PackedStringArray()
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return found
	for file in dir.get_files():
		if file.ends_with(".gd"):
			found.append(dir_path + "/" + file)
	for sub in dir.get_directories():
		found.append_array(_scripts_in(dir_path + "/" + sub))
	return found


func _test_strike_marks() -> void:
	var husk := _add_enemy(HuskScript, "husk", Vector2(24.0, FLOOR_Y))
	await _frames(2)
	p.input.press(&"attack")
	var marked := await _until(func() -> bool: return husk.marked, 20)
	_check(marked and p.kit.is_marked(husk), "husk is marked")
	_check(husk.hp == husk.max_hp - 1, "took one hit, hp %d" % husk.hp)


func _test_mark_limit() -> void:
	var a := _add_enemy(HuskScript, "husk", Vector2(60.0, FLOOR_Y))
	var b := _add_enemy(HuskScript, "husk", Vector2(90.0, FLOOR_Y))
	var c := _add_enemy(HuskScript, "husk", Vector2(120.0, FLOOR_Y))
	await _frames(2)
	p.kit.mark(a)
	p.kit.mark(b)
	p.kit.mark(c)
	_check(p.kit.marks.size() == int(Tuning.duelist_mark_max), "marks %d" % p.kit.marks.size())
	_check(not a.marked and b.marked and c.marked, "the oldest mark dropped")


func _test_lunge_hits() -> void:
	var husk := _add_enemy(HuskScript, "husk", Vector2(90.0, FLOOR_Y))
	await _frames(2)
	_check(p.kit.find_lunge_target() == husk, "husk is the lunge target")
	p.input.press(&"lunge")
	await _frames(1)
	_check(p.state == Player.State.LUNGE, "lunging, got %s" % p.state_name())
	var done := await _until(func() -> bool: return p.state != Player.State.LUNGE, 30)
	_check(done, "lunge ended")
	_check(husk.hp == husk.max_hp - int(Tuning.lunge_damage), "lunge damage, hp %d" % husk.hp)
	_check(husk.marked, "lunge marks")
	_check(p.kit.lunge_cooldown > 0.0, "unmarked hit keeps the cooldown")
	_check(absf(p.global_position.x - husk.global_position.x) < 30.0, "ended next to the target, at %.0f" % p.global_position.x)


func _test_lunge_reset() -> void:
	var husk := _add_enemy(HuskScript, "husk", Vector2(90.0, FLOOR_Y))
	husk.max_hp = 9
	husk.hp = 9
	await _frames(2)
	p.kit.mark(husk)
	p.input.press(&"lunge")
	var done := await _until(func() -> bool: return p.state != Player.State.LUNGE and husk.hp < 9, 40)
	_check(done, "lunge landed")
	_check(p.kit.lunge_ready(), "marked hit reset the lunge, cooldown %.2f" % p.kit.lunge_cooldown)


func _test_lunge_whiff() -> void:
	p.input.press(&"lunge")
	await _frames(1)
	p.input.release(&"lunge")
	_check(p.state == Player.State.LUNGE, "whiff lunge started")
	await _until(func() -> bool: return p.state != Player.State.LUNGE, 30)
	_check(not p.kit.lunge_ready(), "on cooldown after a whiff")
	await _frames(2)
	p.input.press(&"lunge")
	await _frames(1)
	_check(p.state != Player.State.LUNGE, "no second lunge during cooldown")
	await _frames(int(Tuning.lunge_cooldown * 60.0) + 2)
	_check(p.kit.lunge_ready(), "ready after the cooldown")


func _test_frenzy() -> void:
	p.kit.frenzy.fill(Tuning.frenzy_max)
	_check(p.kit.frenzy.is_active(), "full bar triggers frenzy")
	await _frames(2)
	p.input.press(&"move_right")
	await _frames(40)
	_check(p.velocity.x > Tuning.run_max_speed * 1.1, "faster in frenzy, %.0f" % p.velocity.x)
	p.input.release(&"move_right")
	p.kit.lunge_cooldown = 5.0
	_check(p.kit.lunge_ready(), "no lunge cooldown in frenzy")
	await _frames(int(p.kit.frenzy.duration * 60.0) + 10)
	_check(p.kit.frenzy.phase == BuildupBar.Phase.COOLDOWN, "frenzy ended into cooldown")
	p.kit.frenzy.fill(50.0)
	_check(p.kit.frenzy.value == 0.0, "no filling during cooldown")


func _test_frenzy_air_whiff() -> void:
	await _place(Vector2(-200.0, FLOOR_Y - 150.0))
	p.kit.frenzy.fill(Tuning.frenzy_max)
	p.input.press(&"move_up")
	p.input.press(&"lunge")
	await _frames(1)
	p.input.release(&"lunge")
	_check(p.state == Player.State.LUNGE, "first air whiff started")
	await _until(func() -> bool: return p.state != Player.State.LUNGE, 30)
	p.input.press(&"lunge")
	await _frames(1)
	p.input.release(&"lunge")
	_check(p.state != Player.State.LUNGE, "no second air whiff, got %s" % p.state_name())
	p.input.release_all()
	var landed := await _until(func() -> bool: return p.is_on_floor(), 120)
	_check(landed, "landed")
	p.input.press(&"lunge")
	await _frames(1)
	_check(p.state == Player.State.LUNGE, "lunge again after landing")


func _test_frenzy_decay() -> void:
	p.kit.frenzy.fill(50.0)
	await _frames(int(Tuning.frenzy_decay_delay * 60.0) + 30)
	_check(p.kit.frenzy.value < 50.0, "decayed to %.1f" % p.kit.frenzy.value)


func _test_marked_kill_fill() -> void:
	var a := _add_enemy(HuskScript, "husk", Vector2(60.0, FLOOR_Y))
	var b := _add_enemy(HuskScript, "husk", Vector2(90.0, FLOOR_Y))
	await _frames(2)
	a.hp = 1
	b.hp = 1
	p.kit.mark(a)
	a.receive_hit(1, Vector2.RIGHT)
	p.kit.on_hit(a, true)
	var marked_fill := p.kit.frenzy.value
	p.kit.frenzy.reset()
	b.receive_hit(1, Vector2.RIGHT)
	p.kit.on_hit(b, true)
	_check(marked_fill > p.kit.frenzy.value and p.kit.frenzy.value > 0.0,
		"marked kill %.0f > unmarked kill %.0f" % [marked_fill, p.kit.frenzy.value])


func _test_feast_locked() -> void:
	Progress.unlocks.erase("feast")
	var husk := _add_enemy(HuskScript, "husk", Vector2(30.0, FLOOR_Y))
	await _frames(2)
	husk.hp = 1
	husk.receive_hit(1, Vector2.RIGHT)
	await _frames(2)
	p.input.press(&"feast")
	await _frames(2)
	_check(p.state != Player.State.FEAST, "no feast before the shrine")


func _test_feast() -> void:
	Progress.unlocks["feast"] = true
	var husk := _add_enemy(HuskScript, "husk", Vector2(50.0, FLOOR_Y))
	await _frames(2)
	husk.hp = 1
	p.input.press(&"attack")
	await _frames(1)
	p.input.release(&"attack")
	await _place(Vector2(0.0, FLOOR_Y))
	husk.receive_hit(1, Vector2.RIGHT)
	_check(husk.can_be_feasted(), "fresh body")
	p.dash_charges = 0
	p.kit.lunge_cooldown = 3.0
	await _frames(int(Tuning.attack_recovery * 60.0) + 10)
	p.input.press(&"feast")
	var fed := await _until(func() -> bool: return husk.eaten, 30)
	_check(fed, "body eaten")
	_check(p.kit.iframes > 0.0, "i-frames")
	_check(p.dash_charges > 0 and p.kit.lunge_ready(), "dash and lunge back")
	_check(p.kit.frenzy.value > 0.0, "frenzy gained")
	Progress.unlocks.erase("feast")


func _test_iframes() -> void:
	p.kit.iframes = 0.5
	p.die(&"enemy")
	await _frames(2)
	_check(p.state != Player.State.DEAD, "enemy hit ignored during i-frames")
	p.die(&"hazard")
	await _frames(2)
	_check(p.state == Player.State.DEAD, "hazards still kill")


func _test_husk_attack() -> void:
	var husk := _add_enemy(HuskScript, "husk", Vector2(60.0, FLOOR_Y), true)
	var telegraphed := await _until(func() -> bool: return husk.ai == Enemy.AI.TELEGRAPH, 120)
	_check(telegraphed, "wound up")
	_check(p.state != Player.State.DEAD, "alive during the telegraph")
	var killed := await _until(func() -> bool: return p.state == Player.State.DEAD, 90)
	_check(killed, "the swing killed")


func _test_spitter() -> void:
	_add_enemy(SpitterScript, "spitter", Vector2(200.0, FLOOR_Y), true)
	var killed := await _until(func() -> bool: return p.state == Player.State.DEAD, 240)
	_check(killed, "bolt killed the player")


func _test_strike_bolt() -> void:
	var bolt := EnemyProjectile.new()
	bolt.position = Vector2(40.0, FLOOR_Y - 15.0)
	bolt.velocity = Vector2(-60.0, 0.0)
	_world.add_child(bolt)
	await _frames(2)
	p.input.press(&"attack")
	var ref: WeakRef = weakref(bolt)
	var gone := await _until(func() -> bool: return ref.get_ref() == null, 20)
	_check(gone, "bolt destroyed")
	await _frames(20)
	_check(p.state != Player.State.DEAD, "player alive")


func _test_charger() -> void:
	Settings.assist_invincible = true
	await _place(Vector2(WALL_X - 40.0, FLOOR_Y))
	var charger := _add_enemy(ChargerScript, "charger", Vector2(WALL_X - 200.0, FLOOR_Y), true)
	charger.start_facing = 1
	charger.reset_enemy()
	var charged := await _until(func() -> bool: return charger.ai == Enemy.AI.ATTACK, 120)
	_check(charged, "charged")
	var stunned := await _until(func() -> bool: return charger.ai == Enemy.AI.STUNNED, 120)
	_check(stunned, "stunned on the wall, ai %d" % charger.ai)
	Settings.assist_invincible = false


func _test_wisp() -> void:
	var wisp := _add_enemy(WispScript, "wisp", Vector2(80.0, FLOOR_Y - 90.0), true)
	var dove := await _until(func() -> bool: return wisp.ai == Enemy.AI.ATTACK, 120)
	_check(dove and wisp.lethal_body, "diving and lethal")
	var killed := await _until(func() -> bool: return p.state == Player.State.DEAD, 60)
	_check(killed, "dive killed the player")


func _test_blood_dash() -> void:
	Progress.unlocks["blood_dash"] = true
	var husk := _add_enemy(HuskScript, "husk", Vector2(40.0, FLOOR_Y))
	await _frames(2)
	p.kit.mark(husk)
	p.input.press(&"move_right")
	p.input.press(&"dash")
	var cut := await _until(func() -> bool: return husk.hp < husk.max_hp, 20)
	_check(cut, "dash cut the marked husk")
	Progress.unlocks.erase("blood_dash")


func _test_assist() -> void:
	Settings.assist_extra_dash = 1
	p.refill_dash()
	_check(p.dash_charges == Tuning.max_dash_charges() + 1, "extra dash charge")
	Settings.assist_invincible = true
	p.die(&"hazard")
	await _frames(2)
	_check(p.state != Player.State.DEAD, "invincible")
	_default_settings()


func _test_modifiers() -> void:
	Progress.new_game()
	Progress.add_modifier("keen_edge")
	_check(is_equal_approx(Progress.mod_mult("attack_reach_mult"), 1.3), "keen edge equipped")
	Progress.add_modifier("bloodthirst")
	Progress.add_modifier("long_fang")
	var equipped := Progress.add_modifier("red_tide")
	_check(not equipped and Progress.equipped_mods.size() == 3, "fourth one is not equipped")
	_check(Progress.toggle_equip("keen_edge") and Progress.toggle_equip("red_tide"), "swap")
	_check(Progress.is_equipped("red_tide") and not Progress.is_equipped("keen_edge"), "swapped")
	for id in Progress.modifiers:
		_check(Progress.mod_name(id) != id, "modifier %s has a name" % id)
	Progress.new_game()


func _test_rebind() -> void:
	InputSetup.rebind_key(&"lunge", KEY_O)
	_check(InputSetup.key_label(&"lunge") == "O", "lunge on O, got %s" % InputSetup.key_label(&"lunge"))
	var has_mouse := InputMap.action_get_events(&"lunge").any(func(e: InputEvent) -> bool: return e is InputEventMouseButton)
	_check(has_mouse, "mouse binding kept")
	InputSetup.bind_defaults()
	_check(InputSetup.key_label(&"lunge") == "L", "defaults back")


# --- zone ------------------------------------------------------------------------------

func _load_zone() -> Level:
	var level := (load(ZONE_SCENE) as PackedScene).instantiate() as Level
	add_child(level)
	await _frames(3)
	level.player.input.scripted = true
	return level


func _free_level(level: Level) -> void:
	get_tree().paused = false
	remove_child(level)
	level.queue_free()
	await get_tree().process_frame


func _test_zone_contents() -> void:
	Progress.new_game()
	var level := await _load_zone()
	var kinds := {}
	for enemy in level.enemies:
		kinds[enemy.kind] = true
	for kind in ["husk", "warden", "spitter", "charger", "wisp", "boss"]:
		_check(kinds.has(kind), "has a " + kind)
	_check(level.checkpoints.size() >= 8, "checkpoints %d" % level.checkpoints.size())
	_check(level.arenas.size() == 2, "two arenas")
	_check(level.boss != null, "has the boss")
	var pickups := level.find_children("*", "Area2D", true, false).filter(func(n: Node) -> bool: return n is Pickup)
	_check(pickups.size() >= 7, "pickups %d" % pickups.size())
	_check(level.player.is_on_floor(), "player stands at the start")
	await _free_level(level)


func _test_zone_respawn() -> void:
	Progress.new_game()
	var level := await _load_zone()
	var first: Enemy = level.enemies[0]
	var second: Enemy = level.enemies[1]
	first.receive_hit(99, Vector2.RIGHT)
	var cp: Checkpoint = level.checkpoints.values()[1]
	level.player.global_position = cp.global_position + Vector2(8.0, 31.0)
	var reached := await _until(func() -> bool: return cp.active, 10)
	_check(reached, "checkpoint reached")
	second.receive_hit(99, Vector2.RIGHT)
	level.player.die()
	await _until(func() -> bool: return level.player.state == Player.State.IDLE and level.player.deaths == 1, 60)
	_check(not first.is_alive(), "killed before the checkpoint: stays dead")
	_check(second.is_alive(), "killed after: back")
	_check(level.player.global_position.distance_to(cp.spawn_position()) < 2.0, "respawned at the checkpoint")
	await _free_level(level)


func _test_save_continue() -> void:
	Progress.persist = true
	Progress.save_path = "user://test_save.cfg"
	Progress.new_game()
	Progress.choose_heart("red")
	var level := await _load_zone()
	var cp: Checkpoint = level.checkpoints.values()[2]
	level.enemies[0].receive_hit(99, Vector2.RIGHT)
	level.player.global_position = cp.global_position + Vector2(8.0, 31.0)
	await _until(func() -> bool: return cp.active, 10)
	var saved_time := level.time
	var cp_name := String(cp.name)
	await _free_level(level)
	Progress.run = {}
	Progress.load_game()
	_check(Progress.run_active() and Progress.run.checkpoint == cp_name, "run saved at %s" % str(Progress.run.get("checkpoint")))
	Game._continue_level = "zone1"
	level = await _load_zone()
	var restored: Checkpoint = level.checkpoints.get(cp_name)
	_check(restored != null and restored.active, "checkpoint active again")
	if restored != null:
		_check(level.player.global_position.distance_to(restored.spawn_position()) < 2.0, "continued at the checkpoint")
	_check(level.time >= saved_time, "time restored")
	_check(not level.enemies[0].is_alive(), "earlier kill kept")
	await _free_level(level)
	Progress.abandon_run()
	_check(not Progress.run_active(), "leaving ends the run")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_save.cfg"))
	Progress.persist = false
	Progress.save_path = Progress.PATH
	Progress.new_game()


func _test_elite_arena() -> void:
	Progress.new_game()
	var level := await _load_zone()
	var arena: Arena
	for a in level.arenas:
		if a.boss == null:
			arena = a
	_check(arena != null and arena.enemies.size() == 1, "elite arena with one enemy")
	if arena == null:
		await _free_level(level)
		return
	Settings.assist_invincible = true
	level.player.global_position = Vector2(arena.rect.position.x + 60.0, arena.rect.end.y)
	var locked := await _until(func() -> bool: return arena.is_locked, 10)
	_check(locked and arena.doors.size() == 2 and arena.doors[0].solid, "gates closed")
	arena.enemies[0].receive_hit(99, Vector2.RIGHT)
	var opened := await _until(func() -> bool: return arena.is_completed, 10)
	_check(opened and not arena.doors[0].solid, "gates open after the kill")
	_default_settings()
	await _free_level(level)


func _test_boss() -> void:
	Progress.new_game()
	var level := await _load_zone()
	var boss := level.boss
	var player := level.player
	Settings.assist_invincible = true
	player.global_position = Vector2(boss.arena_rect.position.x + 60.0, boss.arena_rect.end.y)
	var started := await _until(func() -> bool: return boss.active, 10)
	_check(started, "boss started")
	_check(boss.receive_hit(1, Vector2.RIGHT) == Hurtbox.Result.IGNORED, "invulnerable while roaring")
	var fighting := await _until(func() -> bool: return boss.ai != Enemy.AI.SPECIAL, 120)
	_check(fighting, "boss attacks")
	await _hit_until(boss, func() -> bool: return boss.phase > 0)
	_check(boss.phase == 1 and boss.hp == boss.phase_hp(1), "phase 2 at full phase health")
	_check(player.spawn_point.x > boss.arena_rect.position.x, "phase checkpoint inside the arena")
	Settings.assist_invincible = false
	player.die()
	await _until(func() -> bool: return player.state == Player.State.IDLE and player.deaths == 1, 60)
	_check(boss.phase == 1 and boss.hp == boss.phase_hp(1), "respawn restarts phase 2, not the fight")
	Settings.assist_invincible = true
	var again := await _until(func() -> bool: return boss.active and boss.ai != Enemy.AI.SPECIAL, 150)
	_check(again, "fight resumed after respawn")
	await _hit_until(boss, func() -> bool: return not boss.is_alive(), 600)
	var done := await _until(func() -> bool: return Progress.completed.has("zone1"), 120)
	_check(done, "zone complete recorded")
	_check(level.find_children("*", "CanvasLayer", true, false).any(func(n: Node) -> bool: return n is ZoneComplete), "zone complete screen")
	_check(not Progress.run_active(), "run closed")
	_default_settings()
	await _free_level(level)
	Progress.new_game()


## Hits `enemy` once per frame (waiting out invulnerable moments) until `done`.
func _hit_until(enemy: Enemy, done: Callable, max_frames: int = 300) -> void:
	for i in max_frames:
		if done.call():
			return
		enemy.receive_hit(1, Vector2.RIGHT)
		await _frames(1)


func _test_menu_loads(path: String) -> void:
	var packed := load(path) as PackedScene
	_check(packed != null, "scene file loads")
	if packed == null:
		return
	var node := packed.instantiate()
	add_child(node)
	await _frames(10)
	_check(node.get_child_count() > 0, "built its UI")
	remove_child(node)
	node.queue_free()
	await get_tree().process_frame


func _add_enemy(script: GDScript, kind: String, feet: Vector2, active: bool = false) -> Enemy:
	var enemy := script.new() as Enemy
	enemy.kind = kind
	enemy.position = feet
	_world.add_child(enemy)
	if not active:
		enemy.set_physics_process(false)
	return enemy


func _test_scene_loads(path: String) -> void:
	var packed := load(path) as PackedScene
	_check(packed != null, "scene file loads")
	if packed == null:
		return
	Progress.new_game()
	var level := packed.instantiate()
	add_child(level)
	await _frames(20)
	var player := level.get_node_or_null("Player") as Player
	_check(player != null, "has a Player")
	if player != null:
		_check(player.is_on_floor() and player.state == Player.State.IDLE, "player stands at the start")
		_check(player.illegal_transitions == 0, "no illegal state transitions")
	get_tree().paused = false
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
	print("... ", test_name)
	_test_name = test_name
	_test_failures = 0


func _end(uses_world: bool = true) -> void:
	get_tree().paused = false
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
