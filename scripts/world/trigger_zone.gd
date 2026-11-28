@tool
class_name TriggerZone
extends Area2D
## Rectangular area that reacts when the player enters it. Set `size` in the
## inspector; position is the top-left corner. Subclasses override
## _on_player_entered, _zone_layer and _draw.

signal player_entered(player: Player)

@export var size := Vector2(16, 16):
	set(value):
		size = value.max(Vector2.ONE)
		_rebuild()

## Shrinks the detection shape on every side. Positive = more forgiving.
var shape_inset := 0.0

var _shape: CollisionShape2D


func _ready() -> void:
	_shape = get_node_or_null("AutoShape") as CollisionShape2D
	if _shape == null:
		_shape = CollisionShape2D.new()
		_shape.name = "AutoShape"
		add_child(_shape)
	_shape.shape = RectangleShape2D.new()
	_rebuild()
	if Engine.is_editor_hint():
		return
	monitorable = false
	collision_layer = _zone_layer()
	collision_mask = PhysicsLayers.PLAYER
	body_entered.connect(_on_body_entered)


func _zone_layer() -> int:
	return 0


func _on_player_entered(_player: Player) -> void:
	pass


func _on_body_entered(body: Node2D) -> void:
	var player := body as Player
	if player == null:
		return
	_on_player_entered(player)
	player_entered.emit(player)


func _rebuild() -> void:
	queue_redraw()
	if _shape == null:
		return
	var inner := (size - Vector2.ONE * shape_inset * 2.0).max(Vector2.ONE)
	(_shape.shape as RectangleShape2D).size = inner
	_shape.position = size * 0.5
