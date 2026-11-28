@tool
class_name Goal
extends TriggerZone
## End of the level. The level shows time and deaths when it is reached.

signal reached


func _on_player_entered(_player: Player) -> void:
	reached.emit()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(1.0, 0.85, 0.3, 0.25))
	draw_rect(Rect2(Vector2.ZERO, size), Color(1.0, 0.85, 0.3), false, 1.0)
