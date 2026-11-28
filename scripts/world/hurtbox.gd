class_name Hurtbox
extends Area2D
## The part of a target that attacks can hit. It forwards hits to its parent,
## which implements receive_hit(damage: int, direction: Vector2) -> Result.

enum Result { IGNORED, HIT, KILLED }


func _ready() -> void:
	collision_layer = PhysicsLayers.ENEMY_HURTBOX
	collision_mask = 0
	monitoring = false


func take_hit(damage: int, direction: Vector2) -> Result:
	var target := get_parent()
	if target == null or not target.has_method(&"receive_hit"):
		return Result.IGNORED
	return target.receive_hit(damage, direction)
