@tool
class_name TrainingDummy
extends Node2D
## Harmless target for practicing attacks. Takes a few hits like regular
## enemies (GDD 3.3), then comes back after a while. Can float in the air for
## pogo and dash-refill practice. Origin is at its feet (bottom center).

signal killed

const SIZE := Vector2(16, 28)
const BODY_COLOR := Color(0.75, 0.6, 0.45)
const FLASH_TIME := 0.08

@export_range(1, 20) var max_hp := 3:
	set(value):
		max_hp = maxi(value, 1)
		queue_redraw()
@export var respawn_time := 2.5

var hp := 0
var _flash_left := 0.0
var _knock := Vector2.ZERO
var _respawn_left := 0.0
var _hurtbox: Hurtbox


func _ready() -> void:
	hp = max_hp
	if Engine.is_editor_hint():
		return
	_hurtbox = Hurtbox.new()
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = SIZE
	shape.shape = rect
	shape.position = Vector2(0.0, -SIZE.y * 0.5)
	_hurtbox.add_child(shape)
	add_child(_hurtbox)


func is_alive() -> bool:
	return hp > 0


func receive_hit(damage: int, direction: Vector2) -> Hurtbox.Result:
	if hp <= 0:
		return Hurtbox.Result.IGNORED
	hp = maxi(hp - maxi(damage, 1), 0)
	_flash_left = FLASH_TIME
	_knock = direction * 3.0
	queue_redraw()
	if hp > 0:
		return Hurtbox.Result.HIT
	_hurtbox.set_deferred(&"monitorable", false)
	_respawn_left = respawn_time
	killed.emit()
	return Hurtbox.Result.KILLED


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_flash_left = maxf(_flash_left - delta, 0.0)
	_knock = _knock.move_toward(Vector2.ZERO, 30.0 * delta)
	if hp <= 0:
		_respawn_left -= delta
		if _respawn_left <= 0.0:
			hp = max_hp
			_hurtbox.set_deferred(&"monitorable", true)
	queue_redraw()


func _draw() -> void:
	var rect := Rect2(Vector2(-SIZE.x * 0.5, -SIZE.y) + _knock, SIZE)
	if hp <= 0 and not Engine.is_editor_hint():
		draw_rect(rect, Color(BODY_COLOR, 0.25), false, 1.0)
		return
	draw_rect(rect, Color.WHITE if _flash_left > 0.0 else BODY_COLOR)
	var shown := max_hp if Engine.is_editor_hint() else hp
	for i in shown:
		draw_rect(Rect2(Vector2(-SIZE.x * 0.5 + 2.0 + i * 4.0, -SIZE.y - 5.0), Vector2(3, 3)), Color(1.0, 0.4, 0.4))
