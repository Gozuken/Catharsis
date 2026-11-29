class_name CycleButton
extends Button
## A settings row: "Label: value". Press (or right) for the next value, left for
## the previous one. Works with keyboard, mouse and gamepad.

signal value_changed(value: Variant)

var caption := ""
var options: Array = []
## Display text for each option (same order as options).
var labels: Array = []
var index := 0


func setup(text: String, values: Array, names: Array, current: Variant) -> CycleButton:
	caption = text
	options = values
	labels = names
	index = maxi(options.find(current), 0)
	for i in options.size():
		if typeof(options[i]) == TYPE_FLOAT and typeof(current) in [TYPE_FLOAT, TYPE_INT] and is_equal_approx(options[i], float(current)):
			index = i
	focus_mode = Control.FOCUS_ALL
	custom_minimum_size = Vector2(240, 0)
	alignment = HORIZONTAL_ALIGNMENT_LEFT
	pressed.connect(func() -> void: _step(1))
	focus_entered.connect(func() -> void: Sfx.play("ui_move", -8.0))
	_refresh()
	return self


func _gui_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_right"):
		_step(1)
		accept_event()
	elif event.is_action_pressed("ui_left"):
		_step(-1)
		accept_event()


func _step(direction: int) -> void:
	if options.is_empty():
		return
	index = posmod(index + direction, options.size())
	_refresh()
	Sfx.play("ui_accept", -6.0)
	value_changed.emit(options[index])


func _refresh() -> void:
	text = "%s:  < %s >" % [tr(caption), tr(str(labels[index]))]
