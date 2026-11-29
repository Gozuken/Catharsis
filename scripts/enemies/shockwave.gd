class_name Shockwave
extends Node2D
## A low wave that runs along the floor (boss slam). Jump over it. Stops at walls.
## Origin is at the floor (bottom center).

const SIZE := Vector2(10, 12)

var speed := 170.0
var direction := 1
var life := 3.0
var _age := 0.0


func _ready() -> void:
	add_to_group(&"enemy_projectiles")


func _physics_process(delta: float) -> void:
	_age += delta
	if _age >= life:
		queue_free()
		return
	global_position.x += direction * speed * delta
	var query := PhysicsPointQueryParameters2D.new()
	query.position = global_position + Vector2(direction * SIZE.x * 0.5, -SIZE.y * 0.5)
	query.collision_mask = PhysicsLayers.WORLD
	if not get_world_2d().direct_space_state.intersect_point(query, 1).is_empty():
		queue_free()
		return
	var p := get_tree().get_first_node_in_group(&"player") as Player
	if p != null and p.hurt_rect().intersects(Rect2(global_position + Vector2(-SIZE.x * 0.5, -SIZE.y), SIZE)):
		p.die(&"enemy")
	queue_redraw()


func _draw() -> void:
	var flicker := 0.7 + 0.3 * sin(_age * 40.0)
	draw_colored_polygon(PackedVector2Array([
		Vector2(-SIZE.x * 0.5, 0), Vector2(0, -SIZE.y), Vector2(SIZE.x * 0.5, 0)]), Color(1.0, 0.45, 0.25, flicker))
	draw_line(Vector2(-SIZE.x, 0), Vector2(SIZE.x, 0), Color(1.0, 0.8, 0.4, 0.6), 1.0)
