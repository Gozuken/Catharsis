class_name Arena
extends Node2D
## A locked arena (GDD 3.6: only for elite and boss fights). When the player is
## well inside, the gates close; when every enemy inside is dead, they open.
## If the player dies before that, the gates open again and the fight resets
## with the rest of the level. A boss arena also starts the boss.

signal locked(arena: Arena)
signal completed(arena: Arena)

var arena_id := ""
## World-space area.
var rect := Rect2()
var doors: Array = []
var enemies: Array = []
var boss: Boss
var is_locked := false
var is_completed := false


func _physics_process(_delta: float) -> void:
	if is_completed:
		return
	if not is_locked:
		var p := get_tree().get_first_node_in_group(&"player") as Player
		if p != null and p.state != Player.State.DEAD and p.state != Player.State.FLY \
				and rect.grow_individual(-20.0, 0.0, -20.0, 0.0).has_point(p.center()):
			lock()
	elif _all_dead():
		complete()


func lock() -> void:
	is_locked = true
	for door in doors:
		door.set_solid(true)
	Sfx.play("door")
	if boss != null:
		boss.activate()
	locked.emit(self)


func complete() -> void:
	is_completed = true
	is_locked = false
	for door in doors:
		door.set_solid(false)
	Sfx.play("door")
	completed.emit(self)


## After a player death: open the gates; the level resets the enemies.
func reset_for_retry() -> void:
	if is_completed:
		return
	is_locked = false
	for door in doors:
		door.set_solid(false)


## Restored from a save: the fight was already won.
func set_completed() -> void:
	is_completed = true
	is_locked = false
	for door in doors:
		door.set_solid(false)


func _all_dead() -> bool:
	if enemies.is_empty():
		return false
	for enemy in enemies:
		if enemy.is_alive():
			return false
	return true
