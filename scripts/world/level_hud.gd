class_name LevelHud
extends CanvasLayer
## Always-visible run info (time and deaths, top right) and a center banner.

var _stats: Label
var _banner: Label


func _ready() -> void:
	layer = 10
	_stats = _make_label(10)
	_stats.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_stats.offset_left = 6.0
	_stats.offset_right = -6.0
	_stats.offset_top = 4.0
	_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_banner = _make_label(16)
	_banner.set_anchors_preset(Control.PRESET_FULL_RECT)
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_banner.visible = false


func show_stats(seconds: float, deaths: int) -> void:
	_stats.text = "%s   olum %d" % [format_time(seconds), deaths]


func show_banner(text: String) -> void:
	_banner.text = text
	_banner.visible = true


static func format_time(seconds: float) -> String:
	var total_ms := int(seconds * 1000.0)
	return "%d:%02d.%03d" % [total_ms / 60000, (total_ms / 1000) % 60, total_ms % 1000]


func _make_label(font_size: int) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 3)
	add_child(label)
	return label
