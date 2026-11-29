class_name EnemyProjectile
extends Node2D
## A slow enemy bolt. Kills the player on touch, breaks on walls, and can be
## struck away by the player (a down strike on it bounces, like a pogo).

const RADIUS := 4.0

var velocity := Vector2.ZERO
var life := 4.0
var color := Color(1.0, 0.5, 0.2)
var _age := 0.0
var _hurtbox: Hurtbox


func _ready() -> void:
	add_to_group(&"enemy_projectiles")
	_hurtbox = Hurtbox.new()
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = RADIUS + 3.0
	shape.shape = circle
	_hurtbox.add_child(shape)
	add_child(_hurtbox)


func _physics_process(delta: float) -> void:
	_age += delta
	if _age >= life:
		queue_free()
		return
	global_position += velocity * delta
	var query := PhysicsPointQueryParameters2D.new()
	query.position = global_position
	query.collision_mask = PhysicsLayers.WORLD
	if not get_world_2d().direct_space_state.intersect_point(query, 1).is_empty():
		queue_free()
		return
	var p := get_tree().get_first_node_in_group(&"player") as Player
	if p != null and p.hurt_rect().intersects(Rect2(global_position - Vector2(RADIUS, RADIUS), Vector2(RADIUS, RADIUS) * 2.0)):
		p.die(&"enemy")
	queue_redraw()


func receive_hit(_damage: int, _direction: Vector2) -> Hurtbox.Result:
	_hurtbox.set_deferred(&"monitorable", false)
	queue_free()
	return Hurtbox.Result.HIT


func _draw() -> void:
	draw_circle(Vector2.ZERO, RADIUS + 2.0, Color(color, 0.3))
	draw_circle(Vector2.ZERO, RADIUS, color)
	draw_circle(Vector2.ZERO, RADIUS * 0.4, Color(1.0, 0.95, 0.7))
