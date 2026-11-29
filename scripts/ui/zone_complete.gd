class_name ZoneComplete
extends CanvasLayer
## Zone complete screen (GDD 6.1): time, deaths and unlocked abilities, with the
## personal best.

const ABILITY_NAMES := {"feast": "Feast", "blood_dash": "Blood Dash"}

var level_name := ""
var time := 0.0
var deaths := 0
var best_time := 0.0
var new_best := false
var abilities: Array = []
var assist := false


func _ready() -> void:
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.theme = UIKit.make_theme()
	add_child(root)
	var box := UIKit.centered_panel(root)
	box.add_child(UIKit.label("Zone complete", 1.5, UIKit.ACCENT))
	box.add_child(UIKit.label(tr(level_name), 1.1))
	box.add_child(UIKit.label("%s   %s" % [tr("Time"), LevelHud.format_time(time)]))
	if new_best:
		box.add_child(UIKit.label("New personal best!", 1.0, Color(1.0, 0.85, 0.35)))
	else:
		box.add_child(UIKit.label("%s   %s" % [tr("Best"), LevelHud.format_time(best_time)], 0.9, UIKit.DIM))
	box.add_child(UIKit.label("%s   %d" % [tr("Deaths"), deaths]))
	if not abilities.is_empty():
		var names := abilities.map(func(a: String) -> String: return tr(ABILITY_NAMES.get(a, a)))
		box.add_child(UIKit.label("%s: %s" % [tr("Abilities unlocked"), ", ".join(names)], 0.9))
	if assist:
		box.add_child(UIKit.label("Assist mode was on", 0.8, UIKit.DIM))
	box.add_child(UIKit.label("To be continued in the full game.", 0.8, UIKit.DIM))
	box.add_child(UIKit.button("Main menu", Game.goto_main_menu))
	box.add_child(UIKit.button("Play again", func() -> void: Game.start_level("zone1")))
	UIKit.focus_first(box)
	get_tree().paused = true
