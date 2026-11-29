@tool
extends StaticBody2D
## Gray-box block: set `size` in the inspector and it builds its own collider and
## draws itself. Position is the top-left corner.
## `one_way`: a platform you can jump up through and stand on.
## Arena gates use set_solid() to open and close.

@export var size := Vector2(64, 16):
	set(value):
		size = value
		_rebuild()
@export var color := Color(0.36, 0.37, 0.43):
	set(value):
		color = value
		queue_redraw()
@export var one_way := false:
	set(value):
		one_way = value
		_rebuild()

var solid := true
var _shape: CollisionShape2D


func _ready() -> void:
	# Reuse a shape child copied by Ctrl+D in the editor, but give it its own resource.
	_shape = get_node_or_null("AutoShape") as CollisionShape2D
	if _shape == null:
		_shape = CollisionShape2D.new()
		_shape.name = "AutoShape"
		add_child(_shape)
	_shape.shape = RectangleShape2D.new()
	_rebuild()


## Opens (false) or closes (true) the block, for arena gates.
func set_solid(value: bool) -> void:
	solid = value
	collision_layer = PhysicsLayers.WORLD if value else 0
	queue_redraw()


func _rebuild() -> void:
	queue_redraw()
	if _shape == null:
		return
	var height := minf(size.y, 6.0) if one_way else size.y
	(_shape.shape as RectangleShape2D).size = Vector2(size.x, height)
	_shape.position = Vector2(size.x * 0.5, height * 0.5)
	_shape.one_way_collision = one_way


func _draw() -> void:
	if not solid:
		draw_rect(Rect2(Vector2.ZERO, size), Color(color, 0.25), false, 1.0)
		return
	if one_way:
		draw_rect(Rect2(Vector2.ZERO, Vector2(size.x, 4)), color.lightened(0.15))
		for x in range(2, int(size.x), 8):
			draw_line(Vector2(x, 4), Vector2(x + 3, 9), Color(color, 0.6), 1.0)
		return
	draw_rect(Rect2(Vector2.ZERO, size), color)
	draw_rect(Rect2(Vector2.ZERO, Vector2(size.x, 2)), color.lightened(0.25))
