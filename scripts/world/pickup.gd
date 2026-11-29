@tool
class_name Pickup
extends TriggerZone
## A collectible: a loot modifier (GDD 3.5) or an ability shrine (GDD 3.5:
## new mechanics unlock through progression). Collected once, kept forever.

signal collected(pickup: Pickup)

enum Kind { MODIFIER, ABILITY }

@export var kind := Kind.MODIFIER:
	set(value):
		kind = value
		queue_redraw()
## Modifier id (data/modifiers.cfg) or ability id ("feast", "blood_dash").
@export var item := ""
## Unique id in the save.
@export var pickup_id := ""

var _time := 0.0
var _taken := false


func _ready() -> void:
	super._ready()
	if Engine.is_editor_hint():
		return
	if Progress.picked.has(pickup_id):
		_taken = true
		visible = false


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_time += delta
	queue_redraw()


func _on_player_entered(_player: Player) -> void:
	if _taken:
		return
	_taken = true
	visible = false
	if kind == Kind.MODIFIER:
		Progress.add_modifier(item)
		Sfx.play("pickup")
	else:
		Progress.unlock(item)
		Sfx.play("unlock")
	Progress.mark_picked(pickup_id)
	collected.emit(self)


func _draw() -> void:
	var c := size * 0.5
	if kind == Kind.MODIFIER:
		var bob := sin(_time * 3.0) * 2.0
		var r := 5.0
		var p := c + Vector2(0, bob)
		draw_colored_polygon(PackedVector2Array([p + Vector2(0, -r), p + Vector2(r, 0), p + Vector2(0, r), p + Vector2(-r, 0)]), Color(0.45, 0.8, 1.0))
		draw_rect(Rect2(p - Vector2(1, 1), Vector2(2, 2)), Color.WHITE)
	else:
		# Shrine: a stone altar with a beating red heart.
		draw_rect(Rect2(Vector2(0, size.y - 10.0), Vector2(size.x, 10.0)), Color(0.45, 0.42, 0.48))
		var beat := 1.0 + 0.15 * absf(sin(_time * 4.0))
		var h := c + Vector2(0, -4)
		draw_circle(h + Vector2(-3, 0) * beat, 4.0 * beat, Color(0.9, 0.15, 0.2))
		draw_circle(h + Vector2(3, 0) * beat, 4.0 * beat, Color(0.9, 0.15, 0.2))
		draw_colored_polygon(PackedVector2Array([h + Vector2(-7, 1) * beat, h + Vector2(7, 1) * beat, h + Vector2(0, 9) * beat]), Color(0.9, 0.15, 0.2))
