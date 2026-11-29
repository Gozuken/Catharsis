class_name Wisp
extends Enemy
## Wisp: a floating, half-burnt corrupted human. Hovers at home; when the player
## comes near it locks on (the dive line shows the path), then dives in a
## straight line. After a dive it drifts home slowly and can be struck. Good
## pogo target over gaps, and a kill refills the dash.

const LOCK_BEFORE_DIVE := 0.12

var _dive_dir := Vector2.ZERO
var _dive_target := Vector2.ZERO


func _ready() -> void:
	flying = true
	super._ready()


func _on_enter(state: AI) -> void:
	if state == AI.TELEGRAPH:
		Sfx.play("telegraph", -8.0)
	lethal_body = state == AI.ATTACK


func _ai(delta: float) -> void:
	var p := player()
	match ai:
		AI.IDLE:
			var bob := home + Vector2(sin(ai_time * 1.3) * 10.0, sin(ai_time * 2.1) * 4.0)
			velocity = (bob - global_position) * 3.0
			if ai_time > 0.5 and sees_player(float(stat("sight", 170.0))):
				set_ai(AI.TELEGRAPH)
		AI.TELEGRAPH:
			velocity = velocity.move_toward(Vector2.ZERO, 300.0 * delta)
			var wind_up := telegraph_time(float(stat("telegraph", 0.5)))
			if p != null and ai_time < wind_up - LOCK_BEFORE_DIVE:
				_dive_target = p.center()
				face_player()
			telegraph_line = PackedVector2Array([center(), _dive_target])
			if ai_time >= wind_up:
				_dive_dir = (_dive_target - center()).normalized()
				set_ai(AI.ATTACK)
		AI.ATTACK:
			velocity = _dive_dir * float(stat("dive_speed", 270.0))
			var passed := (_dive_target - center()).dot(_dive_dir) < -20.0
			if ai_time >= float(stat("dive_time", 0.8)) or get_slide_collision_count() > 0 or passed:
				set_ai(AI.RETURN)
		AI.RETURN:
			var to_home := home - global_position
			velocity = to_home.normalized() * float(stat("return_speed", 60.0)) if to_home.length() > 2.0 else Vector2.ZERO
			if ai_time >= float(stat("recover", 0.6)) and to_home.length() < 6.0:
				set_ai(AI.IDLE)


func _draw_body(rect: Rect2, color: Color) -> void:
	var c := rect.get_center()
	draw_circle(c, rect.size.x * 0.5, color)
	# Trailing wisps below.
	for i in 3:
		var x := c.x - 4.0 + i * 4.0
		var sway := sin(ai_time * 8.0 + i) * 2.0
		draw_line(Vector2(x, c.y + 4.0), Vector2(x + sway, c.y + 10.0), color, 2.0)
	draw_rect(Rect2(Vector2(c.x + facing * 2.0 - 1.5, c.y - 2.0), Vector2(3, 3)), Color(1.0, 0.9, 0.4))
