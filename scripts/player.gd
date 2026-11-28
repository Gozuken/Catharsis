class_name Player
extends CharacterBody2D
## Player controller (GDD 3.1, 7.1).
##
## Player owns shared data (timers, resources), sensors (wall, ledge) and small
## motor helpers. Each behavior lives in its own state under
## res://scripts/player/states/ and decides what happens next. TRANSITIONS is the
## single list of allowed state changes.
##
## Every physics frame: sample input, tick timers, run the active state (which
## moves the body at most once), then refill resources if grounded.
## Origin is at the feet. All constants come from the Tuning autoload.

signal died
signal respawned
signal state_changed(from_state: int, to_state: int)
signal attack_landed(killed: bool)

enum State { IDLE, RUN, JUMP, FALL, DASH, WALL_SLIDE, WALL_GRAB, MANTLE, ATTACK, DEAD, FLY }

const TRANSITIONS := {
	State.IDLE: [State.RUN, State.JUMP, State.FALL, State.DASH, State.WALL_GRAB, State.ATTACK, State.DEAD],
	State.RUN: [State.IDLE, State.JUMP, State.FALL, State.DASH, State.WALL_GRAB, State.ATTACK, State.DEAD],
	State.JUMP: [State.IDLE, State.RUN, State.FALL, State.DASH, State.WALL_SLIDE, State.WALL_GRAB, State.MANTLE, State.ATTACK, State.DEAD],
	State.FALL: [State.IDLE, State.RUN, State.JUMP, State.DASH, State.WALL_SLIDE, State.WALL_GRAB, State.MANTLE, State.ATTACK, State.DEAD],
	State.DASH: [State.IDLE, State.RUN, State.JUMP, State.FALL, State.WALL_GRAB, State.DEAD],
	State.WALL_SLIDE: [State.IDLE, State.RUN, State.JUMP, State.FALL, State.DASH, State.WALL_GRAB, State.MANTLE, State.ATTACK, State.DEAD],
	State.WALL_GRAB: [State.IDLE, State.RUN, State.JUMP, State.FALL, State.DASH, State.MANTLE, State.DEAD],
	State.MANTLE: [State.IDLE, State.DEAD],
	State.ATTACK: [State.IDLE, State.RUN, State.JUMP, State.FALL, State.DASH, State.DEAD],
	State.DEAD: [State.IDLE],
	State.FLY: [State.FALL],
}
# Two changes skip the table on purpose: respawn (any state -> IDLE) and the
# debug fly toggle (any state <-> FLY).

const BODY_SIZE := Vector2(12, 30)

const PlayerInput := preload("res://scripts/player/player_input.gd")
## State scripts are loaded in _ready (not preloaded) so they can refer back to
## Player without a compile-time cycle.
const STATE_DIR := "res://scripts/player/states/"

## Falling below this y kills the player. The level sets it from its bounds.
@export var kill_y := 100000.0

var state: int = State.IDLE
var input := PlayerInput.new()
var facing := 1
var spawn_point := Vector2.ZERO

# Resources (GDD 3.1).
var dash_charges := 0
var stamina := 0.0

# Timers, in seconds. Buffers remember a press; cooldowns block an action.
var coyote_timer := 0.0
var jump_buffer := 0.0
var dash_buffer := 0.0
var attack_buffer := 0.0
var dash_cooldown := 0.0
var attack_cooldown := 0.0
var wall_jump_lock := 0.0

## True after a jump until the jump button is released or the rise ends.
var jump_cut_armed := false
## Where the current mantle ends (set by find_ledge).
var mantle_target := Vector2.ZERO
## True while the attack hitbox can hit (read by the visual).
var attack_active := false

# Stats and debug readouts.
var deaths := 0
var last_jump_height := 0.0
var last_dash_distance := 0.0
var illegal_transitions := 0

var _states := {}
var _pending_death := false
var _moved_this_frame := false
var _tracking_jump := false
var _jump_start_y := 0.0
var _jump_peak_y := 0.0
## The wall side of the last wall jump. A second wall jump off the same side is
## refused until the player lands, grabs or mantles, so a single wall cannot be
## climbed by repeated wall jumps (GDD 3.1).
var _last_wall_jump_side := 0
## True while "up" is still held from the press that started the current jump.
## W is both jump and up, so that hold must not tilt a dash or attack upward.
var _up_held_from_jump := false

@onready var camera: CameraRig = $Camera
@onready var attack_hitbox: Area2D = $AttackHitbox
@onready var attack_shape: CollisionShape2D = $AttackHitbox/Shape


func _ready() -> void:
	collision_layer = PhysicsLayers.PLAYER
	collision_mask = PhysicsLayers.WORLD
	attack_hitbox.collision_layer = PhysicsLayers.PLAYER_ATTACK
	attack_hitbox.collision_mask = PhysicsLayers.ENEMY_HURTBOX
	attack_hitbox.monitorable = false

	var ground := _make_state("ground_state.gd")
	var air := _make_state("air_state.gd")
	_states = {
		State.IDLE: ground,
		State.RUN: ground,
		State.JUMP: air,
		State.FALL: air,
		State.DASH: _make_state("dash_state.gd"),
		State.WALL_SLIDE: _make_state("wall_slide_state.gd"),
		State.WALL_GRAB: _make_state("wall_grab_state.gd"),
		State.MANTLE: _make_state("mantle_state.gd"),
		State.ATTACK: _make_state("attack_state.gd"),
		State.DEAD: _make_state("dead_state.gd"),
		State.FLY: _make_state("fly_state.gd"),
	}
	spawn_point = global_position
	refill_all()


func _physics_process(delta: float) -> void:
	input.sample()
	_tick_timers(delta)

	if input.reset_pressed:
		respawn()
		return
	if input.fly_toggle_pressed:
		_switch_to(State.FALL if state == State.FLY else State.FLY)

	if state != State.DEAD and state != State.FLY and (_pending_death or global_position.y > kill_y):
		change_state(State.DEAD)
	_pending_death = false

	_moved_this_frame = false
	var state_before := state
	change_state(_states[state].physics_update(delta))
	# A state that hands over before moving lets the new state move this frame,
	# so a transition never costs a frame of motion. Only one hand-over per frame.
	if state != state_before and not _moved_this_frame:
		change_state(_states[state].physics_update(delta))

	if state != State.DASH and state != State.DEAD and state != State.FLY and is_on_floor():
		refill_all()
	_track_jump_height()


# --- state machine ---------------------------------------------------------

func _make_state(file_name: String) -> PlayerState:
	var script := load(STATE_DIR + file_name) as GDScript
	assert(script != null, "Missing player state script " + file_name)
	return script.new(self) as PlayerState


func change_state(next: int) -> void:
	if next == state:
		return
	if not (next in TRANSITIONS[state]):
		illegal_transitions += 1
		push_error("Player: illegal transition %s -> %s" % [state_name(state), state_name(next)])
		return
	_switch_to(next)


func state_name(value: int = -1) -> String:
	return State.keys()[state if value < 0 else value]


func _switch_to(next: int) -> void:
	var previous := state
	_states[previous].exit(next)
	state = next
	_states[next].enter(previous)
	state_changed.emit(previous, next)


# --- life and death --------------------------------------------------------

## Kills the player at the start of the next physics frame (safe to call from
## area signals). Ignored while already dead.
func die() -> void:
	if state != State.DEAD and state != State.FLY:
		_pending_death = true


## Instant respawn at the last checkpoint: no fade, no loading (GDD 3.2).
func respawn() -> void:
	global_position = spawn_point
	velocity = Vector2.ZERO
	coyote_timer = 0.0
	jump_buffer = 0.0
	dash_buffer = 0.0
	attack_buffer = 0.0
	dash_cooldown = 0.0
	attack_cooldown = 0.0
	wall_jump_lock = 0.0
	jump_cut_armed = false
	attack_active = false
	_up_held_from_jump = false
	_pending_death = false
	_tracking_jump = false
	refill_all()
	if state != State.IDLE:
		_switch_to(State.IDLE)
	camera.snap()
	respawned.emit()


# --- resources -------------------------------------------------------------

func refill_all() -> void:
	refill_dash()
	stamina = Tuning.climb_stamina_max
	allow_any_wall_jump()


## Lets the next wall jump use either wall again (after landing, grabbing or mantling).
func allow_any_wall_jump() -> void:
	_last_wall_jump_side = 0


func refill_dash() -> void:
	dash_charges = Tuning.max_dash_charges()


# --- motor helpers (used by states) ---------------------------------------

## Moves the body with the current velocity. Call at most once per frame.
func move() -> void:
	move_and_slide()
	if is_on_ceiling() and velocity.y < 0.0:
		velocity.y = 0.0
	_moved_this_frame = true


## For states that place the body directly instead of calling move().
func mark_moved() -> void:
	_moved_this_frame = true


## Horizontal control. `control` scales acceleration (attacks use less).
func run(delta: float, control: float = 1.0, can_turn: bool = true) -> void:
	if wall_jump_lock > 0.0:
		return
	var dir := input.move.x
	var on_floor := is_on_floor()
	var rate: float
	if dir != 0:
		if can_turn:
			facing = dir
		rate = Tuning.run_ground_accel if on_floor else Tuning.run_air_accel
		if velocity.x != 0.0 and signf(velocity.x) != dir:
			rate *= Tuning.run_turn_mult
	else:
		rate = Tuning.run_ground_decel if on_floor else Tuning.run_air_decel
	velocity.x = move_toward(velocity.x, dir * Tuning.run_max_speed, rate * control * delta)


func apply_gravity(delta: float, max_fall: float = -1.0) -> void:
	if max_fall < 0.0:
		max_fall = Tuning.jump_max_fall_speed
	var mult: float = Tuning.jump_fall_gravity_mult if velocity.y > 0.0 else 1.0
	velocity.y = minf(velocity.y + Tuning.gravity() * mult * delta, max_fall)


## Variable jump height: releasing the button while rising cuts the rise once.
func apply_jump_cut() -> void:
	if not jump_cut_armed:
		return
	if velocity.y >= 0.0:
		jump_cut_armed = false
	elif not input.jump_held:
		velocity.y *= Tuning.jump_cut
		jump_cut_armed = false


func start_jump() -> void:
	velocity.y = Tuning.jump_velocity()
	jump_buffer = 0.0
	coyote_timer = 0.0
	jump_cut_armed = true
	_up_held_from_jump = input.up_held
	_tracking_jump = true
	_jump_start_y = global_position.y
	_jump_peak_y = global_position.y


## Jumps away from an adjacent wall if a jump is buffered. Returns true if it did.
func try_wall_jump() -> bool:
	if jump_buffer <= 0.0 or is_on_floor():
		return false
	var side := wall_dir()
	if side == 0 or side == _last_wall_jump_side:
		return false
	_last_wall_jump_side = side
	_up_held_from_jump = input.up_held
	velocity.x = -side * Tuning.wall_jump_speed_x
	velocity.y = Tuning.jump_velocity() * Tuning.wall_jump_height_mult
	facing = -side
	wall_jump_lock = Tuning.wall_jump_lockout
	jump_buffer = 0.0
	coyote_timer = 0.0
	jump_cut_armed = true
	return true


func pogo() -> void:
	velocity.y = -Tuning.attack_pogo_speed
	jump_cut_armed = false


## Feedback and rewards for a landed hit (called by the attack state).
func on_attack_landed(killed: bool) -> void:
	if killed:
		refill_dash()  # GDD 3.1: a kill refills the dash.
	Hitstop.freeze(Tuning.feel_hitstop_kill if killed else Tuning.feel_hitstop_hit)
	camera.shake(Tuning.feel_shake_kill if killed else Tuning.feel_shake_hit, 0.12)
	attack_landed.emit(killed)


## The state to be in when no special behavior applies.
func resolve_free_state() -> int:
	if is_on_floor():
		return State.RUN if input.move.x != 0 or absf(velocity.x) > 1.0 else State.IDLE
	return State.JUMP if velocity.y < 0.0 else State.FALL


# --- intent queries (used by states) ---------------------------------------

## Direction for dashes and attacks. Down wins over up, so S works while W is
## still held from a jump. Up held over from the jump press is ignored when a
## side is also pressed: jump + W+D + dash goes straight right, while W alone
## still aims up (for the up-dash off the ground).
func aim() -> Vector2i:
	var y := 0
	if input.down_held:
		y = 1
	elif input.up_held and not (_up_held_from_jump and input.move.x != 0):
		y = -1
	return Vector2i(input.move.x, y)


func wants_ground_jump() -> bool:
	return jump_buffer > 0.0 and (is_on_floor() or coyote_timer > 0.0)


func wants_dash() -> bool:
	return dash_buffer > 0.0 and dash_charges > 0 and dash_cooldown <= 0.0


func wants_attack() -> bool:
	return attack_buffer > 0.0 and attack_cooldown <= 0.0


func wants_grab() -> bool:
	return input.grab_held and stamina > 0.0 and wall_jump_lock <= 0.0 and wall_dir() != 0


# --- sensors ---------------------------------------------------------------

## -1 or 1 if a wall touches that side of the body, 0 if none. With walls on both
## sides, the side being pushed toward (or faced) wins.
func wall_dir() -> int:
	var right := _touching_wall(1)
	var left := _touching_wall(-1)
	if right and left:
		return input.move.x if input.move.x != 0 else facing
	if right:
		return 1
	if left:
		return -1
	return 0


## Looks for a ledge on `side` that the player can mantle onto. On success,
## stores the standing spot in mantle_target and returns true.
func find_ledge(side: int) -> bool:
	if side == 0 or not _touching_wall(side):
		return false
	var max_rise := int(Tuning.ledge_max_rise)
	var forward := Vector2(side * Tuning.ledge_forward, 0.0)
	# Cheap early out: if the wall still blocks at the highest reachable point,
	# there is no ledge in reach.
	if test_move(global_transform.translated(Vector2(0.0, -max_rise)), forward):
		return false
	for rise in range(1, max_rise + 1):
		if test_move(global_transform, Vector2(0.0, -rise)):
			return false  # Something above the head blocks the climb.
		if not test_move(global_transform.translated(Vector2(0.0, -rise)), forward):
			mantle_target = global_position + Vector2(forward.x, -rise)
			return true
	return false


func _touching_wall(side: int) -> bool:
	return test_move(global_transform, Vector2(side * Tuning.wall_probe, 0.0))


# --- internals -------------------------------------------------------------

func _tick_timers(delta: float) -> void:
	if is_on_floor():
		coyote_timer = Tuning.forgiveness_coyote_time
	else:
		coyote_timer = maxf(coyote_timer - delta, 0.0)
	jump_buffer = Tuning.forgiveness_jump_buffer if input.jump_pressed else maxf(jump_buffer - delta, 0.0)
	dash_buffer = Tuning.dash_buffer if input.dash_pressed else maxf(dash_buffer - delta, 0.0)
	attack_buffer = Tuning.attack_buffer if input.attack_pressed else maxf(attack_buffer - delta, 0.0)
	dash_cooldown = maxf(dash_cooldown - delta, 0.0)
	attack_cooldown = maxf(attack_cooldown - delta, 0.0)
	wall_jump_lock = maxf(wall_jump_lock - delta, 0.0)
	if not input.up_held:
		_up_held_from_jump = false


func _track_jump_height() -> void:
	if not _tracking_jump:
		return
	_jump_peak_y = minf(_jump_peak_y, global_position.y)
	last_jump_height = _jump_start_y - _jump_peak_y
	if is_on_floor() and velocity.y >= 0.0:
		_tracking_jump = false
