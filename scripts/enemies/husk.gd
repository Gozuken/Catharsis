class_name Husk
extends Enemy
## Husk: the basic corrupted human. Patrols, chases on sight, and swings once
## in front of itself after a clear wind-up. The elite Warden ("warden" in
## data/enemies.cfg) uses the same code with more health, more reach and a
## three-swing combo. Hits do not interrupt the wind-up, so the answer is to
## move: dodge the swing, then punish the recovery.

var _combo_left := 0
var _first_swing := true


func _on_reset() -> void:
	_combo_left = 0


func _on_enter(state: AI) -> void:
	if state == AI.TELEGRAPH:
		Sfx.play("telegraph", -8.0)


func _ai(delta: float) -> void:
	var p := player()
	var speed := float(stat("speed", 40.0))
	match ai:
		AI.IDLE:
			velocity.x = 0.0
			if ai_time > 0.3:
				set_ai(AI.PATROL)
		AI.PATROL:
			if wall_ahead(facing) or not ground_ahead(facing):
				facing = -facing
			velocity.x = facing * speed
			if sees_player(float(stat("aggro_range", 150.0)), 48.0):
				set_ai(AI.CHASE)
		AI.CHASE:
			if p == null or not sees_player(float(stat("aggro_range", 150.0)) * 1.5, 72.0):
				set_ai(AI.PATROL)
				return
			face_player()
			var dx := p.global_position.x - global_position.x
			var dy := absf(p.global_position.y - global_position.y)
			if absf(dx) <= float(stat("attack_range", 30.0)) + size.x * 0.5 and dy < 40.0:
				_combo_left = int(stat("combo", 1))
				_first_swing = true
				set_ai(AI.TELEGRAPH)
			elif ground_ahead(facing) and not wall_ahead(facing):
				velocity.x = facing * float(stat("chase_speed", 70.0))
			else:
				velocity.x = 0.0
		AI.TELEGRAPH:
			velocity.x = move_toward(velocity.x, 0.0, 600.0 * delta)
			telegraph_rect = _swing_rect()
			var wind_up := float(stat("telegraph", 0.45)) if _first_swing else float(stat("combo_telegraph", 0.25))
			if ai_time >= telegraph_time(wind_up):
				set_ai(AI.ATTACK)
				Sfx.play("swing", -2.0)
		AI.ATTACK:
			var step := float(stat("step_speed", 110.0))
			velocity.x = facing * step if ground_ahead(facing) else 0.0
			attack_rect = _swing_rect()
			attack_live = true
			if ai_time >= float(stat("active", 0.12)):
				attack_live = false
				_combo_left -= 1
				if _combo_left > 0:
					_first_swing = false
					face_player()
					set_ai(AI.TELEGRAPH)
				else:
					set_ai(AI.RECOVER)
		AI.RECOVER:
			velocity.x = move_toward(velocity.x, 0.0, 600.0 * delta)
			if ai_time >= float(stat("recover", 0.6)):
				set_ai(AI.CHASE)


func _swing_rect() -> Rect2:
	return front_rect(float(stat("reach", 24.0)), size.y * 0.85)


func _draw_details(rect: Rect2) -> void:
	# A raised arm during the wind-up, a blade line during the swing.
	var shoulder := Vector2(rect.get_center().x + facing * rect.size.x * 0.5, rect.position.y + 8.0)
	if ai == AI.TELEGRAPH:
		draw_line(shoulder, shoulder + Vector2(-facing * 4.0, -10.0), body_color.lightened(0.3), 2.0)
	elif ai == AI.ATTACK:
		draw_line(shoulder, shoulder + Vector2(facing * float(stat("reach", 24.0)), 6.0), Color.WHITE, 2.0)
	if kind == "warden":
		# Elite: a crown of spikes so it reads as different at a glance.
		for i in 3:
			var x := rect.position.x + 3.0 + i * (rect.size.x - 6.0) * 0.5
			draw_colored_polygon(PackedVector2Array([Vector2(x - 2, rect.position.y), Vector2(x, rect.position.y - 5), Vector2(x + 2, rect.position.y)]), Color(0.9, 0.75, 0.3))
