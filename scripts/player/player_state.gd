class_name PlayerState
extends RefCounted
## Base class for one player behavior. Each frame the active state moves the
## player (at most once) and returns the state to be in next. Player checks every
## change against Player.TRANSITIONS.

var player: Player


func _init(owner_player: Player) -> void:
	player = owner_player


func enter(_previous: int) -> void:
	pass


func exit(_next: int) -> void:
	pass


## Returns the next state; return player.state to stay.
func physics_update(_delta: float) -> int:
	return player.state
