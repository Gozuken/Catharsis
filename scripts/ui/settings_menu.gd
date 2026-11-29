class_name SettingsMenu
extends Control
## Settings (GDD 6.1, 6.4): language, audio, display, accessibility, assist
## mode and keyboard controls. Used by the main menu and the pause menu.

signal closed

var _list: VBoxContainer
var _waiting_action := StringName()
var _waiting_button: Button


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	theme = UIKit.make_theme()
	var box := UIKit.centered_panel(self)
	box.add_child(UIKit.label("Settings", 1.4, UIKit.ACCENT))
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(300, 250)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	box.add_child(scroll)
	_list = UIKit.vbox(3)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)
	_build()


func _build() -> void:
	UIKit.clear(_list)
	_section("Language")
	_cycle("Language", "language", ["en", "tr"], ["English", "Türkçe"])
	_section("Audio")
	var volumes := [0.0, 0.1, 0.2, 0.3, 0.4, 0.5, 0.6, 0.7, 0.8, 0.9, 1.0]
	var volume_names := volumes.map(func(v: float) -> String: return "%d%%" % int(round(v * 100.0)))
	_cycle("Master volume", "master_volume", volumes, volume_names)
	_cycle("Music volume", "music_volume", volumes, volume_names)
	_cycle("Effects volume", "sfx_volume", volumes, volume_names)
	_section("Display")
	_cycle("Fullscreen", "fullscreen", [false, true], ["Off", "On"])
	_cycle("Screenshake", "screenshake", [1.0, 0.5, 0.0], ["Full", "Reduced", "Off"])
	_cycle("Reduce flashes", "reduce_flashes", [false, true], ["Off", "On"])
	_cycle("Text size", "text_scale", [1.0, 1.25, 1.5], ["100%", "125%", "150%"])
	_section("Assist mode")
	_cycle("Extra dash charges", "assist_extra_dash", [0, 1, 2], ["0", "+1", "+2"])
	_cycle("Game speed", "assist_game_speed", Settings.GAME_SPEEDS, ["100%", "90%", "80%", "70%", "50%"])
	_cycle("Enemy telegraphs", "assist_telegraph", [1.0, 1.5], ["Normal", "Forgiving"])
	_cycle("Invincibility", "assist_invincible", [false, true], ["Off", "On"])
	_section("Controls (keyboard)")
	for action in InputSetup.REBINDABLE:
		var b := UIKit.button("", func() -> void: pass)
		b.custom_minimum_size = Vector2(240, 0)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		b.set_meta(&"action", action)
		b.pressed.connect(_start_rebind.bind(action, b))
		_list.add_child(b)
	_list.add_child(UIKit.button("Reset controls", func() -> void:
		Settings.reset_bindings()
		_refresh_bindings()))
	_list.add_child(UIKit.label("Gamepad: A jump, X dash, B / RT strike, LT lunge, Y feast, RB grab, Start pause.", 0.75, UIKit.DIM))
	_list.add_child(UIKit.button("Back", _close))
	_refresh_bindings()
	UIKit.focus_first(_list)


func _section(title: String) -> void:
	var l := UIKit.label(title, 0.9, UIKit.ACCENT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_list.add_child(l)


func _cycle(caption: String, key: String, values: Array, names: Array) -> void:
	var button := CycleButton.new().setup(caption, values, names, Settings.get(key))
	button.value_changed.connect(func(value: Variant) -> void:
		Settings.set_value(key, value)
		if key == "text_scale" or key == "language":
			_rebuild_later())
	_list.add_child(button)


func _rebuild_later() -> void:
	theme = UIKit.make_theme()
	_build.call_deferred()


const ACTION_NAMES := {
	&"move_left": "Move left", &"move_right": "Move right", &"move_up": "Up / aim up / climb",
	&"move_down": "Down / aim down", &"jump": "Jump", &"dash": "Dash", &"attack": "Strike",
	&"lunge": "Lunge", &"feast": "Feast", &"grab": "Wall grab", &"reset": "Back to checkpoint",
	&"pause": "Pause",
}


func _refresh_bindings() -> void:
	for child in _list.get_children():
		if child.has_meta(&"action"):
			var action: StringName = child.get_meta(&"action")
			(child as Button).text = "%s:  %s" % [tr(ACTION_NAMES.get(action, String(action))), InputSetup.key_label(action)]


func _start_rebind(action: StringName, button: Button) -> void:
	_waiting_action = action
	_waiting_button = button
	button.text = "%s:  %s" % [tr(ACTION_NAMES.get(action, String(action))), tr("press a key (Esc cancels)")]


func _input(event: InputEvent) -> void:
	if _waiting_action != StringName():
		var key := event as InputEventKey
		if key != null and key.pressed and not key.echo:
			if key.physical_keycode != KEY_ESCAPE:
				Settings.rebind(_waiting_action, key.physical_keycode)
			_waiting_action = StringName()
			_refresh_bindings()
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close()


func _close() -> void:
	Sfx.play("ui_back", -4.0)
	closed.emit()
	queue_free()
