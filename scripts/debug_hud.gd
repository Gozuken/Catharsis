extends CanvasLayer
## Tuning readout: state, speed, timers, resources, last jump and dash. F1 toggles.

const CONTROLS := "A/D kos  W zipla  Shift dash  Space tutun  J vur  L atil  F ye  Esc duraklat  R checkpoint  F2 bastan  F3 ucus  F1 gizle"

@export var player_path := NodePath("../Player")

var _label: Label
var _reload_note := 0.0

@onready var _player := get_node(player_path) as Player


func _ready() -> void:
	_label = Label.new()
	_label.position = Vector2(6, 34)
	_label.add_theme_font_size_override("font_size", 8)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 3)
	add_child(_label)
	# Shown by default only in the practice rooms; F1 toggles it anywhere.
	var level := get_parent() as Level
	_label.visible = level == null or level.level_id == ""
	Tuning.reloaded.connect(func() -> void: _reload_note = 1.5)


func _process(delta: float) -> void:
	if Input.is_action_just_pressed("toggle_debug"):
		_label.visible = not _label.visible
	_reload_note = maxf(_reload_note - delta, 0.0)
	if not _label.visible or _player == null:
		return
	var p := _player
	var lines := PackedStringArray([
		"FPS %d   state %s" % [Engine.get_frames_per_second(), p.state_name()],
		"vel %6.1f, %6.1f   olum %d" % [p.velocity.x, p.velocity.y, p.deaths],
		"coyote %.2f  zipla buf %.2f  dash buf %.2f" % [p.coyote_timer, p.jump_buffer, p.dash_buffer],
		"dash %d   stamina %d   son dash %.0f px   son ziplama %.0f px" % [
			p.dash_charges, int(p.stamina), p.last_dash_distance, p.last_jump_height],
		"frenzy %.0f (%s)   atilma bekleme %.2f   isaret %d   dokunulmazlik %.2f" % [
			p.kit.frenzy.value, BuildupBar.Phase.keys()[p.kit.frenzy.phase], p.kit.lunge_cooldown, p.kit.marks.size(), p.kit.iframes],
		CONTROLS,
	])
	if p.state == Player.State.FLY:
		lines.append("UCUS MODU (F3 kapatir): WASD ile uc, duvarlardan gecersin, olmezsin")
	if _reload_note > 0.0:
		lines.append("tuning.cfg yeniden yuklendi")
	_label.text = "\n".join(lines)
