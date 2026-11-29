class_name LevelHud
extends CanvasLayer
## In-game HUD (GDD 6.2). Minimal: run time and deaths (top right), the frenzy
## bar (top left, also mirrored on the character), a boss bar during the boss,
## short pickup messages, a center banner, and the frenzy red haze (GDD 4.2).
## No health bar: there is no HP.

const FRENZY_COLOR := Color(0.9, 0.15, 0.2)

var player: Player
var boss: Boss

var _stats: Label
var _banner: Label
var _popup: Label
var _popup_left := 0.0
var _haze: ColorRect
var _bars: Control


func _ready() -> void:
	layer = 10
	_haze = ColorRect.new()
	_haze.set_anchors_preset(Control.PRESET_FULL_RECT)
	_haze.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_haze.color = Color(0.8, 0.05, 0.1, 0.0)
	add_child(_haze)
	_bars = Control.new()
	_bars.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bars.draw.connect(_draw_bars)
	add_child(_bars)
	_stats = _make_label(10)
	_stats.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_stats.offset_left = 6.0
	_stats.offset_right = -6.0
	_stats.offset_top = 4.0
	_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_popup = _make_label(10)
	_popup.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_popup.offset_top = 40.0
	_popup.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_popup.visible = false
	_banner = _make_label(16)
	_banner.set_anchors_preset(Control.PRESET_FULL_RECT)
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_banner.visible = false


func _process(delta: float) -> void:
	if _popup_left > 0.0:
		_popup_left -= delta
		_popup.modulate.a = clampf(_popup_left / 0.5, 0.0, 1.0)
		if _popup_left <= 0.0:
			_popup.visible = false
	var haze := 0.0
	if player != null and player.kit.frenzy.is_active():
		haze = Tuning.frenzy_haze
	_haze.color.a = move_toward(_haze.color.a, haze, delta * 0.8)
	_bars.queue_redraw()


func show_stats(seconds: float, deaths: int) -> void:
	_stats.text = "%s   %s %d" % [format_time(seconds), tr("deaths"), deaths]


func show_banner(text: String) -> void:
	_banner.text = text
	_banner.visible = true


func hide_banner() -> void:
	_banner.visible = false


## A short message near the top (pickups, unlocks), then it fades.
func show_popup(text: String, seconds: float = 3.0) -> void:
	_popup.text = text
	_popup.visible = true
	_popup.modulate.a = 1.0
	_popup_left = seconds


static func format_time(seconds: float) -> String:
	var total_ms := int(seconds * 1000.0)
	return "%d:%02d.%03d" % [total_ms / 60000, (total_ms / 1000) % 60, total_ms % 1000]


func _draw_bars() -> void:
	if player != null:
		_draw_frenzy()
	if boss != null and boss.active and boss.is_alive():
		var w := 240.0
		var origin := Vector2((_bars.size.x - w) * 0.5, _bars.size.y - 18.0)
		_bars.draw_rect(Rect2(origin - Vector2(1, 1), Vector2(w + 2, 7)), Color(0, 0, 0, 0.7))
		_bars.draw_rect(Rect2(origin, Vector2(w * float(boss.hp) / maxf(boss.max_hp, 1), 5)), Color(0.8, 0.2, 0.25))
		# Phase notches, so the phase reads without color.
		for i in 3:
			var x := origin.x + w + 6.0 + i * 7.0
			var filled := i <= boss.phase
			_bars.draw_rect(Rect2(Vector2(x, origin.y - 1), Vector2(5, 7)), Color(0.9, 0.3, 0.3) if filled else Color(0.3, 0.3, 0.35))
		var title := "%s   %s %d/3" % [tr(boss.boss_name), tr("phase"), boss.phase + 1]
		var font := ThemeDB.fallback_font
		var at := Vector2(origin.x, origin.y - 4.0)
		_bars.draw_string_outline(font, at, title, HORIZONTAL_ALIGNMENT_CENTER, w, 9, 3, Color.BLACK)
		_bars.draw_string(font, at, title, HORIZONTAL_ALIGNMENT_CENTER, w, 9, Color(1.0, 0.85, 0.85))


## Frenzy bar: a diamond icon plus a bar. Active = pulsing and labelled, so the
## state never relies on color alone (GDD 6.4).
func _draw_frenzy() -> void:
	var bar := player.kit.frenzy
	var origin := Vector2(18, 8)
	var w := 80.0
	var icon := Vector2(10, 11)
	var active := bar.is_active()
	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 90.0)
	var icon_color := FRENZY_COLOR.lightened(0.3 * pulse) if active else Color(0.7, 0.25, 0.3)
	_bars.draw_colored_polygon(PackedVector2Array([icon + Vector2(0, -5), icon + Vector2(5, 0), icon + Vector2(0, 5), icon + Vector2(-5, 0)]), icon_color)
	_bars.draw_rect(Rect2(origin - Vector2(1, 1), Vector2(w + 2, 7)), Color(0, 0, 0, 0.7))
	var fill := FRENZY_COLOR.lightened(0.3 * pulse) if active else FRENZY_COLOR
	if bar.phase == BuildupBar.Phase.COOLDOWN:
		fill = Color(0.35, 0.35, 0.4)
	_bars.draw_rect(Rect2(origin, Vector2(w * bar.ratio(), 5)), fill)
	# Quarter ticks.
	for i in range(1, 4):
		_bars.draw_rect(Rect2(origin + Vector2(w * i / 4.0, 0), Vector2(1, 5)), Color(0, 0, 0, 0.5))
	var font := ThemeDB.fallback_font
	var caption := tr("FRENZY!") if active else tr("frenzy")
	_bars.draw_string_outline(font, origin + Vector2(w + 6.0, 6.0), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, 3, Color.BLACK)
	_bars.draw_string(font, origin + Vector2(w + 6.0, 6.0), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(1, 0.8, 0.8))
	# Lunge readiness, under the bar: a small fang, dim while on cooldown.
	var ready := player.kit.lunge_ready()
	var fang := Vector2(10, 22)
	var c := Color(1.0, 0.9, 0.9) if ready else Color(0.4, 0.4, 0.45)
	_bars.draw_colored_polygon(PackedVector2Array([fang + Vector2(-4, -3), fang + Vector2(4, -3), fang + Vector2(0, 4)]), c)
	_bars.draw_string_outline(font, Vector2(18, 25), tr("lunge"), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, 3, Color.BLACK)
	_bars.draw_string(font, Vector2(18, 25), tr("lunge"), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, c)


func _make_label(font_size: int) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", int(round(font_size * Settings.text_scale)))
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 3)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)
	return label
