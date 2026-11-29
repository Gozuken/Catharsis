class_name HintSign
extends Node2D
## A small in-world hint near the spot that teaches a verb (GDD 6.4: taught in
## the room that needs it, not through text screens). Shows only when the
## player is close. "{action}" in the text becomes the bound key.

const SHOW_DISTANCE := Vector2(120.0, 90.0)

var text := ""
var _label: Label
var _alpha := 0.0


func _ready() -> void:
	_label = Label.new()
	_label.add_theme_font_size_override("font_size", 8)
	_label.add_theme_color_override("font_color", Color(0.85, 0.85, 0.9))
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 3)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_label.size = Vector2(200, 30)
	_label.position = Vector2(-100, -44)
	add_child(_label)
	_refresh()
	Settings.changed.connect(_refresh)


func _refresh() -> void:
	var shown := tr(text)
	for action in InputSetup.REBINDABLE:
		shown = shown.replace("{%s}" % action, InputSetup.key_label(action))
	_label.text = shown


func _process(delta: float) -> void:
	var p := get_tree().get_first_node_in_group(&"player") as Player
	var near := false
	if p != null:
		var d := (p.global_position - global_position).abs()
		near = d.x < SHOW_DISTANCE.x and d.y < SHOW_DISTANCE.y
	_alpha = move_toward(_alpha, 1.0 if near else 0.0, delta * 4.0)
	_label.modulate.a = _alpha


func _draw() -> void:
	draw_rect(Rect2(Vector2(-1, -12), Vector2(2, 12)), Color(0.5, 0.45, 0.4))
	draw_rect(Rect2(Vector2(-6, -16), Vector2(12, 7)), Color(0.55, 0.48, 0.4))
