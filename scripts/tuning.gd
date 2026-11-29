extends Node
## All movement, combat and feel constants live in res://tuning.cfg (GDD 7.2).
## The file is polled while the game runs and reloaded when it changes.
## A key in the file maps to the variable "<section>_<key>". The values below are
## only fallbacks for keys missing from the file.

signal reloaded

const PATH := "res://tuning.cfg"
const POLL_INTERVAL := 0.5

var run_max_speed := 150.0
var run_ground_accel := 1800.0
var run_ground_decel := 2400.0
var run_air_accel := 1400.0
var run_air_decel := 900.0
var run_turn_mult := 1.5

var jump_height := 56.0
var jump_time_to_apex := 0.32
var jump_cut := 0.45
var jump_fall_gravity_mult := 1.6
var jump_max_fall_speed := 330.0

var dash_charges := 1.0
var dash_speed := 450.0
var dash_duration := 0.14
var dash_end_speed_mult := 0.5
var dash_end_up_mult := 0.5
var dash_cooldown := 0.1
var dash_buffer := 0.08
var dash_jump_cancel := 1.0

var wall_probe := 2.0
var wall_slide_max_speed := 70.0
var wall_jump_speed_x := 170.0
var wall_jump_height_mult := 0.95
var wall_jump_lockout := 0.12

var climb_stamina_max := 110.0
var climb_grab_drain := 10.0
var climb_up_drain := 45.0
## Stamina spent by a wall jump made while grabbing (Celeste: a quarter of the bar).
var climb_jump_cost := 27.5
var climb_up_speed := 80.0
var climb_down_speed := 120.0

var ledge_max_rise := 20.0
var ledge_forward := 8.0
var ledge_mantle_time := 0.12
var ledge_trigger_up_speed := 80.0

var attack_damage := 1.0
var attack_startup := 0.04
var attack_active := 0.08
var attack_recovery := 0.14
var attack_cooldown := 0.06
var attack_buffer := 0.1
var attack_reach := 24.0
var attack_down_reach := 32.0
var attack_down_width := 28.0
var attack_ground_control := 0.25
var attack_air_control := 0.6
var attack_pogo_speed := 330.0

var duelist_mark_max := 2.0
var duelist_mark_duration := 5.0
var duelist_mark_range := 220.0
var duelist_mark_speed_mult := 1.2
var duelist_mark_dash_mult := 1.3

var lunge_range := 120.0
var lunge_speed := 560.0
var lunge_damage := 2.0
var lunge_cooldown := 1.2
var lunge_buffer := 0.1
var lunge_iframes := 0.12
var lunge_bounce_x := 90.0
var lunge_bounce_y := 210.0
var lunge_whiff_mult := 0.6
var lunge_hit_radius := 14.0

var frenzy_max := 100.0
var frenzy_fill_marked_hit := 8.0
var frenzy_fill_marked_kill := 35.0
var frenzy_fill_kill := 15.0
var frenzy_fill_feast := 20.0
var frenzy_decay_delay := 1.5
var frenzy_decay_rate := 20.0
var frenzy_duration := 6.0
var frenzy_cooldown := 3.0
var frenzy_speed_mult := 1.25
var frenzy_dash_mult := 1.2
var frenzy_haze := 0.14
var frenzy_hitstop := 0.12

var feast_range := 72.0
var feast_window := 1.6
var feast_speed := 520.0
var feast_iframes := 0.8
var feast_sated_time := 3.0
var feast_sated_speed_mult := 1.15
var feast_buffer := 0.1

var blood_dash_damage := 1.0

var forgiveness_coyote_time := 0.10
var forgiveness_jump_buffer := 0.12

var feel_hitstop_hit := 0.05
var feel_hitstop_kill := 0.09
var feel_hitstop_time_scale := 0.05
var feel_shake_hit := 2.0
var feel_shake_kill := 3.0
var feel_shake_death := 4.0
var feel_respawn_delay := 0.25
var feel_camera_lookahead := 32.0
var feel_camera_lookahead_speed := 50.0
var feel_camera_lookahead_delay := 0.35

var debug_fly_speed := 300.0
var debug_fly_max_mult := 3.0
var debug_fly_ramp_time := 2.0

var _mtime := -1
var _poll := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_tuning()


func _process(delta: float) -> void:
	_poll += delta
	if _poll < POLL_INTERVAL:
		return
	_poll = 0.0
	if FileAccess.get_modified_time(PATH) != _mtime:
		load_tuning()


func load_tuning() -> void:
	_mtime = FileAccess.get_modified_time(PATH)
	var cfg := ConfigFile.new()
	var err := cfg.load(PATH)
	if err != OK:
		push_warning("Tuning: could not load %s (error %d), keeping current values" % [PATH, err])
		return
	for section in cfg.get_sections():
		for key in cfg.get_section_keys(section):
			var prop := "%s_%s" % [section, key]
			var value: Variant = cfg.get_value(section, key)
			if not (prop in self):
				push_warning("Tuning: unknown key [%s] %s" % [section, key])
			elif typeof(value) != TYPE_FLOAT and typeof(value) != TYPE_INT:
				push_warning("Tuning: [%s] %s must be a number" % [section, key])
			else:
				set(prop, float(value))
	_validate()
	print("Tuning loaded from ", PATH)
	reloaded.emit()


## Guards against values that would break the math (division by zero, negative times).
func _validate() -> void:
	jump_time_to_apex = maxf(jump_time_to_apex, 0.05)
	jump_height = maxf(jump_height, 1.0)
	dash_duration = maxf(dash_duration, 1.0 / 60.0)
	ledge_mantle_time = maxf(ledge_mantle_time, 1.0 / 60.0)
	climb_stamina_max = maxf(climb_stamina_max, 1.0)
	dash_charges = maxf(dash_charges, 0.0)


func max_dash_charges() -> int:
	return int(dash_charges)


## Upward launch speed derived from jump height and time to apex (negative = up).
func jump_velocity() -> float:
	return -2.0 * jump_height / jump_time_to_apex


## Rising gravity derived from jump height and time to apex.
func gravity() -> float:
	return 2.0 * jump_height / (jump_time_to_apex * jump_time_to_apex)
