@tool
class_name Spikes
extends TriggerZone
## Hazard: touching it kills the player. The hit shape is a little smaller than
## the drawing so deaths feel fair (GDD 3.2).

const SPIKE_WIDTH := 8.0
const COLOR := Color(0.9, 0.3, 0.35)

## Point the spikes down (for ceilings) instead of up.
@export var pointing_down := false:
	set(value):
		pointing_down = value
		queue_redraw()


func _init() -> void:
	shape_inset = 2.0


func _zone_layer() -> int:
	return PhysicsLayers.HAZARD


func _on_player_entered(player: Player) -> void:
	player.die()


func _draw() -> void:
	var count := maxi(int(round(size.x / SPIKE_WIDTH)), 1)
	var w := size.x / count
	for i in count:
		var x := i * w
		var base_y := 0.0 if pointing_down else size.y
		var tip_y := size.y if pointing_down else 0.0
		draw_colored_polygon(PackedVector2Array([
			Vector2(x, base_y), Vector2(x + w * 0.5, tip_y), Vector2(x + w, base_y)]), COLOR)
