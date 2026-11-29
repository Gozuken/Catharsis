extends Node
## Registers input actions at startup so the prototype runs without editing the
## Input Map. Layout follows GDD 6.3, with jump moved to W at the user's request.
## Keyboard keys can be rebound in Settings > Controls (saved by Settings).

const DEADZONE := 0.3

## Actions shown on the Controls page, in display order.
const REBINDABLE: Array[StringName] = [
	&"move_left", &"move_right", &"move_up", &"move_down", &"jump", &"dash",
	&"attack", &"lunge", &"feast", &"grab", &"reset", &"pause",
]


func _enter_tree() -> void:
	bind_defaults()


## (Re)binds every action to its default events.
func bind_defaults() -> void:
	_bind(&"move_left", [_key(KEY_A), _key(KEY_LEFT), _pad(JOY_BUTTON_DPAD_LEFT), _axis(JOY_AXIS_LEFT_X, -1.0)])
	_bind(&"move_right", [_key(KEY_D), _key(KEY_RIGHT), _pad(JOY_BUTTON_DPAD_RIGHT), _axis(JOY_AXIS_LEFT_X, 1.0)])
	_bind(&"move_up", [_key(KEY_W), _key(KEY_UP), _pad(JOY_BUTTON_DPAD_UP), _axis(JOY_AXIS_LEFT_Y, -1.0)])
	_bind(&"move_down", [_key(KEY_S), _key(KEY_DOWN), _pad(JOY_BUTTON_DPAD_DOWN), _axis(JOY_AXIS_LEFT_Y, 1.0)])
	_bind(&"jump", [_key(KEY_W), _key(KEY_UP), _pad(JOY_BUTTON_A)])
	_bind(&"dash", [_key(KEY_SHIFT), _key(KEY_K), _pad(JOY_BUTTON_X)])
	_bind(&"attack", [_key(KEY_J), _mouse(MOUSE_BUTTON_LEFT), _pad(JOY_BUTTON_B), _axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)])
	# Duelist class ability (GDD 6.3: right mouse / left trigger).
	_bind(&"lunge", [_key(KEY_L), _mouse(MOUSE_BUTTON_RIGHT), _axis(JOY_AXIS_TRIGGER_LEFT, 1.0)])
	# Feast had no key in the GDD: F (or I) / north button.
	_bind(&"feast", [_key(KEY_F), _key(KEY_I), _pad(JOY_BUTTON_Y)])
	_bind(&"grab", [_key(KEY_SPACE), _pad(JOY_BUTTON_RIGHT_SHOULDER)])
	_bind(&"reset", [_key(KEY_R), _pad(JOY_BUTTON_BACK)])
	_bind(&"pause", [_key(KEY_ESCAPE), _key(KEY_P), _pad(JOY_BUTTON_START)])
	_bind(&"restart_level", [_key(KEY_F2)])
	_bind(&"toggle_debug", [_key(KEY_F1)])
	_bind(&"debug_fly", [_key(KEY_F3)])


## Replaces the keyboard keys of `action` with one key, keeping mouse and pad events.
func rebind_key(action: StringName, physical_keycode: int) -> void:
	if not InputMap.has_action(action):
		return
	for event in InputMap.action_get_events(action):
		if event is InputEventKey:
			InputMap.action_erase_event(action, event)
	InputMap.action_add_event(action, _key(physical_keycode as Key))


## Readable name of the first keyboard key (or mouse button) bound to `action`.
func key_label(action: StringName) -> String:
	if not InputMap.has_action(action):
		return "?"
	var mouse := ""
	for event in InputMap.action_get_events(action):
		if event is InputEventKey:
			var code: Key = (event as InputEventKey).physical_keycode
			return OS.get_keycode_string(code)
		if event is InputEventMouseButton and mouse == "":
			mouse = "LMB" if (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT else "RMB"
	return mouse if mouse != "" else "?"


func _bind(action: StringName, events: Array) -> void:
	if InputMap.has_action(action):
		InputMap.action_erase_events(action)
	else:
		InputMap.add_action(action, DEADZONE)
	for event in events:
		InputMap.action_add_event(action, event)


func _key(code: Key) -> InputEvent:
	var e := InputEventKey.new()
	e.physical_keycode = code
	return e


func _pad(button: JoyButton) -> InputEvent:
	var e := InputEventJoypadButton.new()
	e.button_index = button
	return e


func _axis(axis: JoyAxis, direction: float) -> InputEvent:
	var e := InputEventJoypadMotion.new()
	e.axis = axis
	e.axis_value = direction
	return e


func _mouse(button: MouseButton) -> InputEvent:
	var e := InputEventMouseButton.new()
	e.button_index = button
	return e
