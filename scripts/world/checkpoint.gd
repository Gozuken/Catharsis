@tool
class_name Checkpoint
extends TriggerZone
## Touching it makes it the respawn point (GDD 3.2: one per short segment).
## The player respawns standing at its bottom center.

signal reached(checkpoint: Checkpoint)

var active := false:
	set(value):
		active = value
		queue_redraw()


func spawn_position() -> Vector2:
	return global_position + Vector2(size.x * 0.5, size.y)


func _on_player_entered(_player: Player) -> void:
	reached.emit(self)


func _draw() -> void:
	var pole_x := size.x * 0.5
	draw_rect(Rect2(Vector2(pole_x - 1.0, 0.0), Vector2(2.0, size.y)), Color(0.7, 0.7, 0.75))
	var flag := Color(0.4, 1.0, 0.55) if active else Color(0.5, 0.5, 0.55)
	draw_colored_polygon(PackedVector2Array([
		Vector2(pole_x + 1.0, 2.0), Vector2(pole_x + 11.0, 7.0), Vector2(pole_x + 1.0, 12.0)]), flag)
