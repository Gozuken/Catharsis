class_name PauseMenu
extends CanvasLayer
## Pause menu (GDD 6.1): resume, settings, modifiers, restart from checkpoint,
## main menu. Leaving to the main menu warns that the level's progress resets.

signal restart_requested
signal quit_requested

var level_has_save := false
var _root: Control
var _open := false


func _ready() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)


func is_open() -> bool:
	return _open


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		if _open:
			close()
		else:
			open()
	elif _open and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func open() -> void:
	if _open or get_tree().paused:
		return
	_open = true
	Hitstop.cancel()
	get_tree().paused = true
	_show_main()


func close() -> void:
	_open = false
	UIKit.clear(_root)
	get_tree().paused = false
	Hitstop.cancel()


func _show_main() -> void:
	UIKit.clear(_root)
	_root.theme = UIKit.make_theme()
	var box := UIKit.centered_panel(_root)
	box.add_child(UIKit.label("Paused", 1.4, UIKit.ACCENT))
	box.add_child(UIKit.button("Resume", close))
	box.add_child(UIKit.button("Settings", _show_settings))
	var mods := UIKit.button("Modifiers", _show_modifiers)
	mods.disabled = Progress.owned_mods.is_empty()
	box.add_child(mods)
	box.add_child(UIKit.button("Restart from checkpoint", func() -> void:
		close()
		restart_requested.emit()))
	box.add_child(UIKit.button("Main menu", _confirm_quit))
	UIKit.focus_first(box)


func _show_settings() -> void:
	UIKit.clear(_root)
	var menu := SettingsMenu.new()
	menu.closed.connect(_show_main)
	_root.add_child(menu)


func _show_modifiers() -> void:
	UIKit.clear(_root)
	var box := UIKit.centered_panel(_root)
	box.add_child(UIKit.label("Modifiers", 1.4, UIKit.ACCENT))
	box.add_child(UIKit.label(tr("Equip up to %d.") % Progress.MAX_EQUIPPED, 0.8, UIKit.DIM))
	for id in Progress.owned_mods:
		var b := UIKit.button("", func() -> void: pass)
		b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		b.custom_minimum_size = Vector2(300, 0)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var refresh := func() -> void:
			var on := Progress.is_equipped(id)
			b.text = "%s %s  -  %s" % ["[x]" if on else "[ ]", tr(Progress.mod_name(id)), tr(Progress.mod_desc(id))]
		refresh.call()
		b.pressed.connect(func() -> void:
			if not Progress.toggle_equip(id):
				Sfx.play("ui_back")
			refresh.call())
		box.add_child(b)
	box.add_child(UIKit.button("Back", _show_main))
	UIKit.focus_first(box)


func _confirm_quit() -> void:
	if not level_has_save:
		close()
		quit_requested.emit()
		return
	UIKit.clear(_root)
	var box := UIKit.centered_panel(_root)
	box.add_child(UIKit.label("Leave to the main menu?", 1.2, UIKit.ACCENT))
	var note := UIKit.label("This level restarts from the beginning next time.\nAbilities, modifiers and best times are kept.", 0.85, UIKit.DIM)
	box.add_child(note)
	box.add_child(UIKit.button("Stay", _show_main))
	box.add_child(UIKit.button("Leave", func() -> void:
		close()
		quit_requested.emit()))
	UIKit.focus_first(box)
