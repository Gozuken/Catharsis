extends Node
## Scene flow: main menu, opening + heart choice, levels, continue.

const MAIN_MENU := "res://scenes/main_menu.tscn"
const INTRO := "res://scenes/intro.tscn"

## Levels in play order (GDD 3.6: linear, shown by name in level select).
const LEVELS := [
	{"id": "zone1", "name": "The Ashen Ward", "scene": "res://scenes/zone1.tscn"},
]
## Movement test rooms from milestone 1, kept for practice. They never save.
const PRACTICE := [
	{"name": "Gray box (movement test)", "scene": "res://scenes/graybox_level.tscn"},
	{"name": "Test room (free play)", "scene": "res://scenes/test_room.tscn"},
]

var _continue_level := ""


func goto_main_menu() -> void:
	_leave_scene()
	get_tree().change_scene_to_file(MAIN_MENU)


func new_game() -> void:
	Progress.new_game()
	_leave_scene()
	get_tree().change_scene_to_file(INTRO)


## Starts a level from its beginning (a new run).
func start_level(level_id: String) -> void:
	var info := level_info(level_id)
	if info.is_empty():
		return
	_continue_level = ""
	_leave_scene()
	get_tree().change_scene_to_file(info.scene)


## Restores the saved run at its last checkpoint.
func continue_run() -> void:
	if not Progress.run_active():
		return
	var info := level_info(str(Progress.run.get("level", "")))
	if info.is_empty():
		Progress.abandon_run()
		return
	_continue_level = info.id
	_leave_scene()
	get_tree().change_scene_to_file(info.scene)


func play_practice(scene: String) -> void:
	_continue_level = ""
	_leave_scene()
	get_tree().change_scene_to_file(scene)


## Called by a level when it loads: true if it should restore the saved run.
func consume_continue(level_id: String) -> bool:
	var yes := _continue_level == level_id
	_continue_level = ""
	return yes


func level_info(level_id: String) -> Dictionary:
	for info in LEVELS:
		if info.id == level_id:
			return info
	return {}


func _leave_scene() -> void:
	get_tree().paused = false
	Hitstop.cancel()
