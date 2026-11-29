extends Control
## The opening (GDD 2.3, 6.1): three short story lines, then the heart choice.
## Under a minute from start to control; any button skips the story.
## Heart choice: all three hearts are shown, only the red one can be taken in
## the slice (GDD 9.4 open decision, resolved this way for now). The hearts are
## not named after sins; Karath, Ysmel and Odrun are placeholder god names.

const LINES := [
	"Three demons are at war on Earth.",
	"They corrupt the living, one heart at a time.",
	"You are already corrupted. Take a heart, and hunt.",
]
const LINE_TIME := 3.2

const HEARTS := [
	{"id": "red", "name": "Heart of Karath", "role": "Duelist: mark, lunge, feast, frenzy.", "color": Color(0.9, 0.15, 0.2), "open": true},
	{"id": "purple", "name": "Heart of Ysmel", "role": "Dodge: sealed in this slice.", "color": Color(0.6, 0.35, 0.85), "open": false},
	{"id": "green", "name": "Heart of Odrun", "role": "Tank: sealed in this slice.", "color": Color(0.35, 0.75, 0.4), "open": false},
]

var _time := 0.0
var _choosing := false
var _selected := 0
var _label: Label
var _hint: Label
var _info: Label


func _ready() -> void:
	theme = UIKit.make_theme()
	_label = UIKit.label("", 1.2)
	_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(_label)
	_hint = UIKit.label("any button: skip", 0.7, UIKit.DIM)
	_hint.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_hint.offset_top = -20
	add_child(_hint)
	_info = UIKit.label("", 0.9)
	_info.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_info.offset_top = -80
	_info.offset_bottom = -30
	add_child(_info)


func _process(delta: float) -> void:
	_time += delta
	if not _choosing:
		var index := int(_time / LINE_TIME)
		if index >= LINES.size():
			_start_choice()
		else:
			var local := fmod(_time, LINE_TIME)
			_label.text = tr(LINES[index])
			_label.modulate.a = clampf(minf(local / 0.5, (LINE_TIME - local) / 0.5), 0.0, 1.0)
	queue_redraw()


func _start_choice() -> void:
	_choosing = true
	_label.text = tr("Take a heart")
	_label.modulate.a = 1.0
	_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_label.offset_top = 50.0
	_hint.text = tr("left / right: choose    jump or strike: take")
	_update_info()


func _update_info() -> void:
	var heart: Dictionary = HEARTS[_selected]
	_info.text = "%s\n%s" % [tr(heart.name), tr(heart.role)]


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey or event is InputEventJoypadButton or event is InputEventMouseButton):
		return
	if not event.is_pressed() or event.is_echo():
		return
	# Mark the event handled first: picking a heart or going back changes the
	# scene, and after that this node has no viewport any more.
	get_viewport().set_input_as_handled()
	if not _choosing:
		_start_choice()
		return
	if event.is_action_pressed("ui_left") or event.is_action_pressed("move_left"):
		_selected = posmod(_selected - 1, HEARTS.size())
		Sfx.play("ui_move", -6.0)
		_update_info()
	elif event.is_action_pressed("ui_right") or event.is_action_pressed("move_right"):
		_selected = posmod(_selected + 1, HEARTS.size())
		Sfx.play("ui_move", -6.0)
		_update_info()
	elif event.is_action_pressed("ui_accept") or event.is_action_pressed("jump") or event.is_action_pressed("attack"):
		if HEARTS[_selected].open:
			Sfx.play("unlock")
			Progress.choose_heart(HEARTS[_selected].id)
			Game.start_level("zone1")
		else:
			Sfx.play("ui_back")
	elif event.is_action_pressed("ui_cancel"):
		Game.goto_main_menu()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.04, 0.03, 0.05))
	if not _choosing:
		return
	var spacing := 150.0
	for i in HEARTS.size():
		var heart: Dictionary = HEARTS[i]
		var c := size * 0.5 + Vector2((i - 1) * spacing, -20.0)
		var selected := i == _selected
		var beat := 1.0 + (0.12 * absf(sin(_time * 4.0)) if selected else 0.0)
		var color: Color = heart.color
		if not heart.open:
			color = color.darkened(0.55)
		if selected:
			draw_circle(c, 34.0 * beat, Color(color, 0.18))
		_draw_heart(c, 14.0 * beat, color)
		if not heart.open:
			# A chain across a sealed heart: readable without color.
			draw_line(c + Vector2(-20, -14), c + Vector2(20, 14), Color(0.6, 0.6, 0.65), 2.0)
			draw_line(c + Vector2(-20, 14), c + Vector2(20, -14), Color(0.6, 0.6, 0.65), 2.0)
		if selected:
			draw_rect(Rect2(c + Vector2(-30, 30), Vector2(60, 2)), Color(1, 1, 1, 0.7))


func _draw_heart(c: Vector2, r: float, color: Color) -> void:
	draw_circle(c + Vector2(-r * 0.5, -r * 0.2), r * 0.6, color)
	draw_circle(c + Vector2(r * 0.5, -r * 0.2), r * 0.6, color)
	draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 1.05, 0.0), c + Vector2(r * 1.05, 0.0), c + Vector2(0.0, r * 1.2)]), color)
