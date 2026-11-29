class_name Spitter
extends Enemy
## Spitter: stands still and spits a slow bolt at the player. The aim line shows
## where it will go and stops tracking just before the shot, so a late step or a
## dash dodges it. Bolts can be struck away (and pogoed off).

const LOCK_BEFORE_SHOT := 0.15

var _cooldown := 0.0
var _aim := Vector2.ZERO


func _on_reset() -> void:
	_cooldown = 0.6


func _on_enter(state: AI) -> void:
	if state == AI.TELEGRAPH:
		Sfx.play("telegraph", -8.0)


func _ai(delta: float) -> void:
	velocity.x = 0.0
	_cooldown = maxf(_cooldown - delta, 0.0)
	var p := player()
	match ai:
		AI.IDLE, AI.PATROL:
			if sees_player(float(stat("range", 260.0))):
				face_player()
				if _cooldown <= 0.0:
					set_ai(AI.TELEGRAPH)
		AI.TELEGRAPH:
			var wind_up := telegraph_time(float(stat("telegraph", 0.6)))
			if p != null and ai_time < wind_up - LOCK_BEFORE_SHOT:
				face_player()
				_aim = p.center()
			telegraph_line = PackedVector2Array([_mouth(), _mouth() + (_aim - _mouth()).normalized() * 70.0])
			if ai_time >= wind_up:
				_fire()
				set_ai(AI.RECOVER)
		AI.RECOVER:
			if ai_time >= float(stat("recover", 0.4)):
				_cooldown = float(stat("cooldown", 1.5))
				set_ai(AI.IDLE)


func _mouth() -> Vector2:
	return global_position + Vector2(facing * size.x * 0.5, -size.y * 0.7)


func _fire() -> void:
	var bolt := EnemyProjectile.new()
	bolt.position = _mouth()
	bolt.velocity = (_aim - _mouth()).normalized() * float(stat("shot_speed", 140.0))
	get_parent().add_child(bolt)
	Sfx.play("shoot", -4.0)


func _draw_body(rect: Rect2, color: Color) -> void:
	# Hunched shape with a bulging throat.
	draw_rect(Rect2(rect.position + Vector2(0, 6), rect.size - Vector2(0, 6)), color)
	draw_rect(Rect2(rect.position + Vector2(rect.size.x * 0.5 + facing * 3.0 - 4.0, 0), Vector2(8, 9)), color)
	var throat := Vector2(rect.get_center().x + facing * rect.size.x * 0.5, rect.position.y + 7.0)
	var glow := 2.0 + (3.0 * ai_time / 0.6 if ai == AI.TELEGRAPH else 0.0)
	draw_circle(throat, glow, Color(1.0, 0.55, 0.2))
