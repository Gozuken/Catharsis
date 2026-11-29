extends Node2D
## Placeholder art for the player (gray boxes): a body tinted by state, dash
## afterimages, a death burst, the attack swing, and the dash and stamina
## readouts shown next to the character (GDD 6.2). Duelist additions: the frenzy
## aura that grows with the bar and the frenzy sprite swap (GDD 4.2), a lunge
## reticle on the current target, i-frame blink and the Ember Trail.

const GHOST_LIFETIME := 0.18
const GHOST_INTERVAL := 0.03
const DEATH_BURST_TIME := 0.25

const STATE_COLORS := {
	Player.State.IDLE: Color(0.85, 0.85, 0.9),
	Player.State.RUN: Color(0.6, 0.85, 1.0),
	Player.State.JUMP: Color(1.0, 0.75, 0.35),
	Player.State.FALL: Color(1.0, 0.45, 0.45),
	Player.State.DASH: Color(1.0, 1.0, 1.0),
	Player.State.WALL_SLIDE: Color(0.75, 0.55, 1.0),
	Player.State.WALL_GRAB: Color(0.45, 1.0, 0.6),
	Player.State.MANTLE: Color(0.45, 1.0, 0.6),
	Player.State.ATTACK: Color(1.0, 0.9, 0.5),
	Player.State.DEAD: Color(1.0, 0.2, 0.2),
	Player.State.FLY: Color(0.3, 1.0, 1.0),
	Player.State.LUNGE: Color(1.0, 0.35, 0.3),
	Player.State.FEAST: Color(0.85, 0.15, 0.2),
}
const FRENZY_BODY := Color(0.55, 0.05, 0.1)
const FRENZY_EYE := Color(1.0, 0.85, 0.3)
const AURA_COLOR := Color(1.0, 0.15, 0.2)
const NO_DASH_COLOR := Color(0.4, 0.5, 0.95)
const EYE_COLOR := Color(0.1, 0.1, 0.13)

var _ghosts: Array = []
var _ghost_timer := 0.0
var _death_time := 0.0

@onready var _player := get_parent() as Player


func _process(delta: float) -> void:
	for ghost in _ghosts:
		ghost.age += delta
	_ghosts = _ghosts.filter(func(g: Dictionary) -> bool: return g.age < GHOST_LIFETIME)
	if _player.state == Player.State.DASH or _player.state == Player.State.LUNGE or _player.state == Player.State.FEAST:
		_ghost_timer -= delta
		if _ghost_timer <= 0.0:
			_ghosts.append({"pos": _player.global_position, "age": 0.0})
			_ghost_timer = GHOST_INTERVAL
	else:
		_ghost_timer = 0.0
	_death_time = _death_time + delta if _player.state == Player.State.DEAD else 0.0
	queue_redraw()


func _draw() -> void:
	var size := Player.BODY_SIZE
	var body := Rect2(Vector2(-size.x * 0.5, -size.y), size)

	var frenzy := _player.kit.frenzy.is_active()
	for ember in _player.trail_points():
		var a: float = 0.8 * (1.0 - ember.age / 0.6)
		draw_rect(Rect2(ember.pos - _player.global_position - Vector2(3, 3), Vector2(6, 6)), Color(1.0, 0.5, 0.15, a))
	for ghost in _ghosts:
		var alpha: float = 0.45 * (1.0 - ghost.age / GHOST_LIFETIME)
		var ghost_color := Color(1.0, 0.3, 0.3, alpha) if frenzy else Color(1, 1, 1, alpha)
		draw_rect(Rect2(body.position + (ghost.pos - _player.global_position), size), ghost_color)

	if _player.state == Player.State.DEAD:
		_draw_death_burst(body.get_center())
		return

	_draw_aura(body)
	var color: Color = STATE_COLORS[_player.state]
	if _player.dash_charges <= 0 and _player.state != Player.State.DASH:
		color = NO_DASH_COLOR
	var eye := EYE_COLOR
	if frenzy:
		# Sprite swap (GDD 3.4): dark red body, horns, glowing eyes.
		color = FRENZY_BODY.lerp(color, 0.25)
		eye = FRENZY_EYE
		draw_colored_polygon(PackedVector2Array([Vector2(-6, -size.y), Vector2(-8, -size.y - 6), Vector2(-3, -size.y)]), FRENZY_BODY)
		draw_colored_polygon(PackedVector2Array([Vector2(6, -size.y), Vector2(8, -size.y - 6), Vector2(3, -size.y)]), FRENZY_BODY)
	var blink := _player.kit.iframes > 0.0 and int(Time.get_ticks_msec() / 60) % 2 == 0
	draw_rect(body, Color(color, 0.45) if blink else color)
	draw_rect(Rect2(Vector2(_player.facing * 3.0 - 2.0, -size.y + 6.0), Vector2(4, 4)), eye)
	_draw_reticle()

	if _player.state == Player.State.ATTACK:
		_draw_swing()
	_draw_dash_pips(size)
	_draw_stamina(size)


## The bar mirrored on the character (GDD 4.2): an outline that grows with the
## frenzy bar, and a pulsing glow while the state is active.
func _draw_aura(body: Rect2) -> void:
	var bar := _player.kit.frenzy
	var ratio := bar.ratio()
	if bar.is_active():
		var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 90.0)
		draw_rect(body.grow(3.0 + pulse * 2.0), Color(AURA_COLOR, 0.25 + 0.2 * pulse))
		draw_rect(body.grow(1.0), Color(AURA_COLOR, 0.8), false, 1.0)
	elif ratio > 0.0:
		draw_rect(body.grow(1.0 + ratio * 3.0), Color(AURA_COLOR, 0.12 + ratio * 0.3), false, 1.0)


## Small brackets around the enemy a lunge would hit.
func _draw_reticle() -> void:
	var target := _player.kit.preview_target
	if target == null or not is_instance_valid(target):
		return
	var c: Vector2 = target.center() - _player.global_position
	var r := 10.0
	var col := Color(1.0, 0.3, 0.3, 0.9)
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			var corner := c + Vector2(sx * r, sy * r)
			draw_line(corner, corner - Vector2(sx * 4.0, 0.0), col, 1.0)
			draw_line(corner, corner - Vector2(0.0, sy * 4.0), col, 1.0)


func _draw_swing() -> void:
	var shape := _player.attack_shape.shape as RectangleShape2D
	var rect := Rect2(_player.attack_shape.position - shape.size * 0.5, shape.size)
	var alpha := 0.85 if _player.attack_active else 0.25
	var tint := Color(1.0, 0.5, 0.45, alpha) if _player.kit.frenzy.is_active() else Color(1.0, 0.95, 0.7, alpha)
	draw_rect(rect, tint)


func _draw_dash_pips(size: Vector2) -> void:
	var count := _player.max_dash_charges()
	for i in count:
		var x := (i - (count - 1) * 0.5) * 5.0 - 1.5
		var c := Color(1, 1, 1) if i < _player.dash_charges else Color(1, 1, 1, 0.2)
		draw_rect(Rect2(Vector2(x, -size.y - 6.0), Vector2(3, 3)), c)


## Shown only while stamina is being used, so the screen stays clean.
func _draw_stamina(size: Vector2) -> void:
	var ratio := _player.stamina / Tuning.climb_stamina_max
	if ratio >= 1.0:
		return
	var width := 16.0
	var origin := Vector2(-width * 0.5, -size.y - 11.0)
	var low := ratio < 0.25
	var blink_on := int(Time.get_ticks_msec() / 100) % 2 == 0
	var fill := Color(1.0, 0.3, 0.3) if low and blink_on else Color(0.45, 1.0, 0.6)
	draw_rect(Rect2(origin, Vector2(width, 3)), Color(0, 0, 0, 0.5))
	draw_rect(Rect2(origin, Vector2(width * ratio, 3)), fill)


func _draw_death_burst(center: Vector2) -> void:
	var t := clampf(_death_time / DEATH_BURST_TIME, 0.0, 1.0)
	var radius := 4.0 + 22.0 * t
	var color := Color(1.0, 0.3, 0.3, 1.0 - t)
	for i in 8:
		var dir := Vector2.RIGHT.rotated(TAU * i / 8.0)
		draw_rect(Rect2(center + dir * radius - Vector2(2, 2), Vector2(4, 4)), color)
