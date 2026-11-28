@tool
extends StaticBody2D
## Gray-box block: set `size` in the inspector and it builds its own collider and
## draws itself. Position is the top-left corner.

@export var size := Vector2(64, 16):
	set(value):
		size = value
		_rebuild()
@export var color := Color(0.36, 0.37, 0.43):
	set(value):
		color = value
		queue_redraw()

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


func _rebuild() -> void:
	queue_redraw()
	if _shape == null:
		return
	(_shape.shape as RectangleShape2D).size = size
	_shape.position = size * 0.5


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), color)
	draw_rect(Rect2(Vector2.ZERO, Vector2(size.x, 2)), color.lightened(0.25))
