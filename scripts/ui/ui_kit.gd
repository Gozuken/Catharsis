class_name UIKit
extends RefCounted
## Small helpers so every menu looks the same and works with a gamepad
## (focus navigation, sounds) without hand-made scenes. Placeholder look.

const BG := Color(0.07, 0.07, 0.09, 0.94)
const ACCENT := Color(0.85, 0.2, 0.25)
const TEXT := Color(0.9, 0.88, 0.86)
const DIM := Color(0.55, 0.55, 0.6)


static func make_theme() -> Theme:
	var theme := Theme.new()
	theme.default_font_size = int(round(11.0 * Settings.text_scale))
	var normal := _box(Color(0.13, 0.13, 0.17), Color(0.25, 0.25, 0.3))
	var focus := _box(Color(0.22, 0.1, 0.12), ACCENT)
	var disabled := _box(Color(0.1, 0.1, 0.12), Color(0.16, 0.16, 0.2))
	for state in ["normal", "pressed"]:
		theme.set_stylebox(state, "Button", normal)
	theme.set_stylebox("hover", "Button", focus)
	theme.set_stylebox("focus", "Button", focus)
	theme.set_stylebox("disabled", "Button", disabled)
	theme.set_color("font_color", "Button", TEXT)
	theme.set_color("font_hover_color", "Button", Color.WHITE)
	theme.set_color("font_focus_color", "Button", Color.WHITE)
	theme.set_color("font_disabled_color", "Button", Color(0.4, 0.4, 0.45))
	theme.set_color("font_color", "Label", TEXT)
	var panel := _box(BG, Color(0.3, 0.12, 0.14))
	panel.content_margin_left = 14
	panel.content_margin_right = 14
	panel.content_margin_top = 10
	panel.content_margin_bottom = 10
	theme.set_stylebox("panel", "PanelContainer", panel)
	return theme


static func _box(fill: Color, border: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(1)
	box.content_margin_left = 8
	box.content_margin_right = 8
	box.content_margin_top = 2
	box.content_margin_bottom = 2
	return box


static func button(text: String, callback: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(170, 0)
	b.focus_mode = Control.FOCUS_ALL
	b.pressed.connect(func() -> void: Sfx.play("ui_accept", -4.0))
	b.pressed.connect(callback)
	b.focus_entered.connect(func() -> void: Sfx.play("ui_move", -8.0))
	return b


static func label(text: String, scale: float = 1.0, color: Color = TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", int(round(11.0 * scale * Settings.text_scale)))
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


static func vbox(separation: int = 4) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", separation)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	return box


## A centered panel filling the screen behind it with a dim backdrop.
static func centered_panel(parent: Control) -> VBoxContainer:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	parent.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	parent.add_child(center)
	var panel := PanelContainer.new()
	center.add_child(panel)
	var box := vbox()
	panel.add_child(box)
	return box


## Gives focus to the first enabled button under `node`.
static func focus_first(node: Node) -> void:
	for child in node.find_children("*", "Button", true, false):
		var b := child as Button
		if b.visible and not b.disabled:
			b.grab_focus.call_deferred()
			return


static func clear(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()
