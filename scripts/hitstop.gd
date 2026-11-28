extends Node
## Hitstop (GDD 4.2, 7.1): slows the whole game for a few real-time milliseconds
## on impact. The newest call wins, so overlapping hits never leave time slowed.

var _token := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func freeze(duration: float) -> void:
	if duration <= 0.0:
		return
	_token += 1
	var my_token := _token
	Engine.time_scale = clampf(Tuning.feel_hitstop_time_scale, 0.01, 1.0)
	# ignore_time_scale = true, so the timer runs on real time while the game is slowed.
	await get_tree().create_timer(duration, true, false, true).timeout
	if my_token == _token:
		Engine.time_scale = 1.0


## Ends any running hitstop right away (used on scene reload and in tests).
func cancel() -> void:
	_token += 1
	Engine.time_scale = 1.0
