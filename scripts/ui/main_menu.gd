extends Control
## Main menu (GDD 6.1): New game, Continue, Level select, Settings, Credits,
## Exit. While a level is in progress only Continue starts play (New game and
## Level select are locked until that run is finished or abandoned).

var _page: Control
var _embers: Array = []


func _ready() -> void:
	theme = UIKit.make_theme()
	Sfx.stop_music()
	for i in 40:
		_embers.append({"pos": Vector2(randf() * 640.0, randf() * 360.0), "speed": randf_range(8.0, 25.0), "size": randf_range(1.0, 2.5)})
	Settings.changed.connect(func() -> void: theme = UIKit.make_theme())
	_show_main()


func _process(delta: float) -> void:
	for e in _embers:
		e.pos.y -= e.speed * delta
		e.pos.x += sin(e.pos.y * 0.05) * 6.0 * delta
		if e.pos.y < -4.0:
			e.pos = Vector2(randf() * size.x, size.y + 4.0)
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.06, 0.05, 0.07))
	for e in _embers:
		draw_rect(Rect2(e.pos, Vector2(e.size, e.size)), Color(0.9, 0.3, 0.2, 0.5))


func _new_page() -> VBoxContainer:
	if _page != null:
		_page.queue_free()
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	_page = center
	var box := UIKit.vbox(5)
	center.add_child(box)
	return box


func _show_main() -> void:
	var box := _new_page()
	var title := UIKit.label("CATHARSIS", 3.0, UIKit.ACCENT)
	title.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	box.add_child(title)
	box.add_child(UIKit.label("vertical slice  -  placeholder art", 0.8, UIKit.DIM))
	box.add_child(Control.new())
	var in_run := Progress.run_active()
	var cont := UIKit.button("Continue", Game.continue_run)
	cont.disabled = not in_run
	box.add_child(cont)
	var new_game := UIKit.button("New game", _confirm_new_game)
	new_game.disabled = in_run
	box.add_child(new_game)
	var select := UIKit.button("Level select", _show_level_select)
	select.disabled = in_run or Progress.reached.is_empty() and not Progress.has_save()
	box.add_child(select)
	box.add_child(UIKit.button("Settings", _show_settings))
	box.add_child(UIKit.button("Credits", _show_credits))
	box.add_child(UIKit.button("Exit", func() -> void: get_tree().quit()))
	if in_run:
		var info := Game.level_info(str(Progress.run.get("level", "")))
		var note := tr("Level in progress: %s. Finish it, or leave it from the pause menu, to start another.") % tr(info.get("name", "?"))
		var l := UIKit.label(note, 0.75, UIKit.DIM)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(320, 0)
		box.add_child(l)
	UIKit.focus_first(box)


func _confirm_new_game() -> void:
	if not Progress.has_save():
		Game.new_game()
		return
	var box := _new_page()
	box.add_child(UIKit.label("Start a new game?", 1.3, UIKit.ACCENT))
	box.add_child(UIKit.label("This erases the current save: heart, abilities, modifiers and best times.", 0.85, UIKit.DIM))
	box.add_child(UIKit.button("Back", _show_main))
	box.add_child(UIKit.button("Erase and start", Game.new_game))
	UIKit.focus_first(box)


## GDD 6.1: every level reached, by name, with Play on the latest. Finished
## levels can be replayed. Practice rooms from the movement prototype below.
func _show_level_select() -> void:
	var box := _new_page()
	box.add_child(UIKit.label("Level select", 1.4, UIKit.ACCENT))
	var latest: Button
	for info in Game.LEVELS:
		if not (info.id in Progress.reached) and info != Game.LEVELS[0]:
			continue
		var text := tr(info.name)
		if info.id in Progress.completed:
			text += "   (%s %s)" % [tr("best"), LevelHud.format_time(float(Progress.best_times.get(info.id, 0.0)))]
		var b := UIKit.button(text, func() -> void: _play(info.id))
		b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		box.add_child(b)
		latest = b
	box.add_child(UIKit.label("Practice", 0.9, UIKit.DIM))
	for info in Game.PRACTICE:
		box.add_child(UIKit.button(info.name, func() -> void: Game.play_practice(info.scene)))
	box.add_child(UIKit.button("Back", _show_main))
	if latest != null:
		latest.grab_focus.call_deferred()
	else:
		UIKit.focus_first(box)


func _play(level_id: String) -> void:
	if not Progress.has_save():
		Game.new_game()
		return
	Game.start_level(level_id)


func _show_settings() -> void:
	if _page != null:
		_page.queue_free()
	var menu := SettingsMenu.new()
	menu.closed.connect(_show_main)
	add_child(menu)
	_page = null


func _show_credits() -> void:
	var box := _new_page()
	box.add_child(UIKit.label("Credits", 1.4, UIKit.ACCENT))
	box.add_child(UIKit.label("Design: Selamn", 1.0))
	box.add_child(UIKit.label("Built in Godot 4 with GDScript", 0.9, UIKit.DIM))
	box.add_child(UIKit.label("Code drafted with AI help (GDD 8.3)", 0.9, UIKit.DIM))
	box.add_child(UIKit.label("Placeholder art and synthesized placeholder audio", 0.9, UIKit.DIM))
	box.add_child(UIKit.button("Back", _show_main))
	UIKit.focus_first(box)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and _page != null:
		get_viewport().set_input_as_handled()
		_show_main()
