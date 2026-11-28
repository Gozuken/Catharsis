class_name Level
extends Node2D
## Owns one playable space: camera bounds, the kill height, checkpoints, the
## goal and the run stats. Put this on the root of every level scene, with the
## player as a child named "Player".

@export var bounds := Rect2(-16, -400, 2432, 760)
## How far below the bottom of the bounds the player dies.
@export var kill_margin := 24.0

var _hud: LevelHud
var _time := 0.0
var _finished := false
var _active_checkpoint: Checkpoint

@onready var player: Player = $Player


func _ready() -> void:
	Hitstop.cancel()
	player.kill_y = bounds.end.y + kill_margin
	player.spawn_point = player.global_position
	player.camera.set_limits(bounds)
	player.camera.snap()
	for node in find_children("*", "Area2D", true, false):
		if node is Checkpoint:
			(node as Checkpoint).reached.connect(_on_checkpoint_reached)
		elif node is Goal:
			(node as Goal).reached.connect(_on_goal_reached)
	_hud = LevelHud.new()
	add_child(_hud)


func _process(delta: float) -> void:
	if Input.is_action_just_pressed("restart_level"):
		Hitstop.cancel()
		get_tree().reload_current_scene()
		return
	if not _finished:
		_time += delta
	_hud.show_stats(_time, player.deaths)


func _on_checkpoint_reached(checkpoint: Checkpoint) -> void:
	if checkpoint == _active_checkpoint:
		return
	if _active_checkpoint != null:
		_active_checkpoint.active = false
	_active_checkpoint = checkpoint
	checkpoint.active = true
	player.spawn_point = checkpoint.spawn_position()


func _on_goal_reached() -> void:
	if _finished:
		return
	_finished = true
	_hud.show_banner("Bitti!  %s   olum %d\nF2: bastan" % [LevelHud.format_time(_time), player.deaths])
