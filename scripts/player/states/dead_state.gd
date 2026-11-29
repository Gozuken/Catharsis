extends PlayerState
## DEAD: one hit kills (GDD 3.2). A very short beat, then instant respawn at the
## last checkpoint, with no fade or loading.

var _time_left := 0.0


func enter(_previous: int) -> void:
	var p := player
	p.velocity = Vector2.ZERO
	p.attack_active = false
	p.deaths += 1
	_time_left = Tuning.feel_respawn_delay
	p.camera.shake(Tuning.feel_shake_death, 0.15)
	Sfx.play("death")
	p.died.emit()


func physics_update(delta: float) -> int:
	var p := player
	p.mark_moved()
	_time_left -= delta
	if _time_left > 0.0:
		return Player.State.DEAD
	p.respawn()
	return p.state
