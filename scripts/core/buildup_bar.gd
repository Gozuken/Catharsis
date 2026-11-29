class_name BuildupBar
extends RefCounted
## One reusable buildup bar (GDD 3.4, 7.1): fill, decay, trigger, duration and
## cooldown. A class supplies its own fill rules and visuals on top.
##
## FILLING: fill() adds, and after `decay_delay` seconds without a fill the bar
## drains at `decay_rate` per second. Reaching `max_value` triggers.
## ACTIVE: the payoff state, `duration` seconds. COOLDOWN: the bar is empty and
## cannot fill for `cooldown` seconds, so the state cannot chain forever.

signal triggered
signal ended

enum Phase { FILLING, ACTIVE, COOLDOWN }

var max_value := 100.0
var decay_delay := 1.5
var decay_rate := 20.0
var duration := 6.0
var cooldown := 3.0
## Scales every fill (modifiers).
var fill_mult := 1.0

var value := 0.0
var phase := Phase.FILLING
var time_left := 0.0
var _idle := 0.0


func fill(amount: float) -> void:
	if phase != Phase.FILLING or amount <= 0.0:
		return
	value = minf(value + amount * fill_mult, max_value)
	_idle = 0.0
	if value >= max_value:
		_trigger()


## The opposite behavior empties the bar (only while filling).
func drain(amount: float) -> void:
	if phase == Phase.FILLING:
		value = maxf(value - amount, 0.0)


func tick(delta: float) -> void:
	match phase:
		Phase.FILLING:
			_idle += delta
			if _idle >= decay_delay:
				value = maxf(value - decay_rate * delta, 0.0)
		Phase.ACTIVE:
			time_left -= delta
			if time_left <= 0.0:
				phase = Phase.COOLDOWN
				time_left = cooldown
				value = 0.0
				ended.emit()
		Phase.COOLDOWN:
			time_left -= delta
			if time_left <= 0.0:
				phase = Phase.FILLING
				time_left = 0.0
				_idle = 0.0


func is_active() -> bool:
	return phase == Phase.ACTIVE


## 0..1 for display: fill amount, or the time left while active.
func ratio() -> float:
	match phase:
		Phase.ACTIVE:
			return clampf(time_left / maxf(duration, 0.01), 0.0, 1.0)
		Phase.COOLDOWN:
			return 0.0
	return clampf(value / maxf(max_value, 0.01), 0.0, 1.0)


func reset() -> void:
	var was_active := phase == Phase.ACTIVE
	value = 0.0
	phase = Phase.FILLING
	time_left = 0.0
	_idle = 0.0
	if was_active:
		ended.emit()


func _trigger() -> void:
	phase = Phase.ACTIVE
	time_left = duration
	value = max_value
	triggered.emit()
