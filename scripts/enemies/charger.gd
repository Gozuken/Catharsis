class_name Charger
extends Enemy
## Charger: when the player is on its level and in sight, it scrapes its feet
## (telegraph, the lane it will run is shown) and charges until it hits a wall,
## runs out of floor, or runs out of breath. Hitting a wall stuns it for a long,
## safe punish window. Its body only kills while charging.


func _on_enter(state: AI) -> void:
	match state:
		AI.TELEGRAPH:
			Sfx.play("telegraph", -8.0)
		AI.ATTACK:
			Sfx.play("charge", -3.0)
		AI.STUNNED:
			Sfx.play("slam", -8.0)
	lethal_body = state == AI.ATTACK


func _ai(delta: float) -> void:
	var sight := float(stat("sight", 230.0))
	match ai:
		AI.IDLE:
			velocity.x = 0.0
			if ai_time > 0.4:
				set_ai(AI.PATROL)
		AI.PATROL:
			if wall_ahead(facing) or not ground_ahead(facing):
				facing = -facing
			velocity.x = facing * float(stat("speed", 30.0))
			if sees_player(sight, 28.0):
				face_player()
				set_ai(AI.TELEGRAPH)
		AI.TELEGRAPH:
			velocity.x = 0.0
			telegraph_rect = front_rect(sight * 0.6, size.y)
			if ai_time >= telegraph_time(float(stat("telegraph", 0.55))):
				set_ai(AI.ATTACK)
		AI.ATTACK:
			velocity.x = facing * float(stat("charge_speed", 260.0))
			if is_on_wall() or wall_ahead(facing):
				velocity.x = 0.0
				var p := player()
				if p != null:
					p.camera.shake(Tuning.feel_shake_hit, 0.15)
				set_ai(AI.STUNNED)
			elif not ground_ahead(facing):
				velocity.x = 0.0
				set_ai(AI.RECOVER)
			elif ai_time >= float(stat("charge_time", 1.6)):
				set_ai(AI.RECOVER)
		AI.STUNNED:
			velocity.x = 0.0
			if ai_time >= float(stat("stun", 1.4)):
				facing = -facing
				set_ai(AI.PATROL)
		AI.RECOVER:
			velocity.x = move_toward(velocity.x, 0.0, 800.0 * delta)
			if ai_time >= float(stat("recover", 0.6)):
				set_ai(AI.PATROL)


func _draw_body(rect: Rect2, color: Color) -> void:
	# Low, wide body with a horned head in front.
	draw_rect(rect, color)
	var head_x := rect.get_center().x + facing * (rect.size.x * 0.5)
	var head := Rect2(Vector2(head_x - (0.0 if facing > 0 else 8.0), rect.position.y + 4.0), Vector2(8, 10))
	draw_rect(head, color.darkened(0.2))
	var horn := Vector2(head_x + facing * 8.0, rect.position.y + 5.0)
	draw_colored_polygon(PackedVector2Array([horn, horn + Vector2(facing * 5.0, -4.0), horn + Vector2(0, 3)]), Color(0.9, 0.85, 0.7))


func _draw_details(rect: Rect2) -> void:
	if ai == AI.STUNNED:
		# Circling stars: the punish window.
		for i in 3:
			var a := ai_time * 6.0 + TAU * i / 3.0
			var p := rect.position + Vector2(rect.size.x * 0.5, -6.0) + Vector2(cos(a) * 8.0, sin(a) * 3.0)
			draw_rect(Rect2(p - Vector2(1.5, 1.5), Vector2(3, 3)), Color(1.0, 0.95, 0.5))
	elif ai == AI.ATTACK:
		for i in 3:
			var y := rect.position.y + 6.0 + i * 6.0
			var x := rect.get_center().x - facing * (rect.size.x * 0.5 + 4.0 + i * 3.0)
			draw_line(Vector2(x, y), Vector2(x - facing * 6.0, y), Color(1, 1, 1, 0.5), 1.0)
