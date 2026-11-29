class_name Level
extends Node2D
## Owns one playable space: camera bounds, the kill height, checkpoints, the
## goal, enemies, arenas, pickups, the HUD, the pause menu and the run stats.
## Put this on the root of every level scene, with the player as a child named
## "Player".
##
## Levels with a `level_id` save (GDD 7.3): at every checkpoint the run is
## written (checkpoint, time, deaths, enemies already killed), and Continue
## restores it. Practice levels (no id) never save.
##
## Enemies killed before the active checkpoint stay dead; all others reset
## when the player respawns (one-hit death, instant retry, GDD 3.2).

@export var bounds := Rect2(-16, -400, 2432, 760)
## How far below the bottom of the bounds the player dies.
@export var kill_margin := 24.0
## Save id (see Game.LEVELS). Empty = practice level, never saved.
@export var level_id := ""
@export var level_name := ""
@export var music := "zone"

var enemies: Array = []
var checkpoints := {}
var arenas: Array = []
var boss: Boss
var time := 0.0

var _hud: LevelHud
var _pause: PauseMenu
var _finished := false
var _active_checkpoint: Checkpoint
## Enemy names killed before the active checkpoint.
var _cleared := {}
var _boss_phase := 0
var _boss_arena: Arena

@onready var player: Player = $Player


func _ready() -> void:
	Hitstop.cancel()
	Enemy.reload_data()
	player.kill_y = bounds.end.y + kill_margin
	player.spawn_point = player.global_position
	player.camera.set_limits(bounds)
	for node in find_children("*", "", true, false):
		if node is Checkpoint:
			checkpoints[node.name] = node
			(node as Checkpoint).reached.connect(_on_checkpoint_reached)
		elif node is Goal:
			(node as Goal).reached.connect(_on_goal_reached)
		elif node is Enemy:
			enemies.append(node)
			if node is Boss:
				boss = node
				boss.phase_changed.connect(_on_boss_phase_changed)
				boss.defeated.connect(_on_boss_defeated)
		elif node is Arena:
			arenas.append(node)
		elif node is Pickup:
			(node as Pickup).collected.connect(_on_pickup_collected)
	for arena in arenas:
		if arena.boss != null:
			_boss_arena = arena
			arena.locked.connect(func(_a: Arena) -> void: Sfx.play_music("boss"))
	player.respawned.connect(_on_player_respawned)
	_hud = LevelHud.new()
	_hud.player = player
	_hud.boss = boss
	add_child(_hud)
	_pause = PauseMenu.new()
	_pause.level_has_save = level_id != ""
	_pause.restart_requested.connect(_restart_from_checkpoint)
	_pause.quit_requested.connect(_quit_to_menu)
	add_child(_pause)

	if level_id != "":
		Progress.mark_reached(level_id)
		if Game.consume_continue(level_id) and Progress.run_active():
			_restore(Progress.run)
		else:
			Progress.start_run(level_id)
	player.camera.snap()
	if music != "":
		Sfx.play_music(music)


func _process(delta: float) -> void:
	if Input.is_action_just_pressed("restart_level"):
		Hitstop.cancel()
		if level_id != "":
			Progress.start_run(level_id)
		get_tree().reload_current_scene()
		return
	if not _finished:
		time += delta
	_hud.show_stats(time, player.deaths)


func _notification(what: int) -> void:
	# Quitting mid-level keeps the run: Continue restores the last checkpoint.
	if what == NOTIFICATION_WM_CLOSE_REQUEST and level_id != "" and not _finished and Progress.run_active():
		_save_run()


# --- checkpoints and saving -----------------------------------------------------------

func _on_checkpoint_reached(checkpoint: Checkpoint) -> void:
	if checkpoint == _active_checkpoint:
		return
	_activate_checkpoint(checkpoint)
	for enemy in enemies:
		if not enemy.is_alive() and not enemy.is_boss:
			_cleared[String(enemy.name)] = true
	Sfx.play("checkpoint", -4.0)
	_save_run()


func _activate_checkpoint(checkpoint: Checkpoint) -> void:
	if _active_checkpoint != null:
		_active_checkpoint.active = false
	_active_checkpoint = checkpoint
	checkpoint.active = true
	player.spawn_point = checkpoint.spawn_position()


func _save_run() -> void:
	if level_id == "":
		return
	Progress.save_run({
		"level": level_id,
		"checkpoint": String(_active_checkpoint.name) if _active_checkpoint != null else "",
		"time": time,
		"deaths": player.deaths,
		"cleared": _cleared.keys(),
		"boss_phase": _boss_phase,
	})


func _restore(run: Dictionary) -> void:
	time = float(run.get("time", 0.0))
	player.deaths = int(run.get("deaths", 0))
	for enemy_name in run.get("cleared", []):
		_cleared[str(enemy_name)] = true
	for enemy in enemies:
		if _cleared.has(String(enemy.name)):
			enemy.set_cleared()
	for arena in arenas:
		if not arena.enemies.is_empty() and arena.enemies.all(func(e: Enemy) -> bool: return e.cleared):
			arena.set_completed()
	var cp_name := str(run.get("checkpoint", ""))
	if checkpoints.has(cp_name):
		_activate_checkpoint(checkpoints[cp_name])
	_boss_phase = int(run.get("boss_phase", 0))
	if boss != null and _boss_phase > 0:
		boss.start_phase = _boss_phase
		boss.reset_enemy()
		player.spawn_point = _boss_spawn()
	player.respawn()


# --- respawn ---------------------------------------------------------------------------

func _on_player_respawned() -> void:
	for bolt in get_tree().get_nodes_in_group(&"enemy_projectiles"):
		bolt.queue_free()
	for enemy in enemies:
		if not _cleared.has(String(enemy.name)):
			enemy.reset_enemy()
	for arena in arenas:
		arena.reset_for_retry()
	if music != "" and _boss_arena != null and not _boss_arena.is_locked and _boss_phase == 0:
		Sfx.play_music(music)
	Sfx.play("respawn", -6.0)


func _restart_from_checkpoint() -> void:
	player.respawn()


func _quit_to_menu() -> void:
	if level_id != "":
		Progress.abandon_run()  # GDD 6.1: leaving through the menu resets the level.
	Game.goto_main_menu()


# --- pickups, boss, goal ----------------------------------------------------------------

func _on_pickup_collected(pickup: Pickup) -> void:
	if pickup.kind == Pickup.Kind.MODIFIER:
		var equipped := Progress.is_equipped(pickup.item)
		var note := tr("equipped") if equipped else tr("slots full: equip it from the pause menu")
		_hud.show_popup("%s: %s\n%s  (%s)" % [tr("Modifier"), tr(Progress.mod_name(pickup.item)), tr(Progress.mod_desc(pickup.item)), note], 4.0)
	else:
		var text: String = {
			"feast": tr("FEAST unlocked\nPress {feast} near a fresh body to eat it: i-frames, dash and lunge back, frenzy."),
			"blood_dash": tr("BLOOD DASH unlocked\nDashing through a marked enemy cuts it."),
		}.get(pickup.item, pickup.item)
		_hud.show_popup(text.replace("{feast}", InputSetup.key_label(&"feast")), 6.0)
	# Abilities and modifiers are saved at once and never lost (GDD 7.3).


func _on_boss_phase_changed(phase: int) -> void:
	_boss_phase = phase
	boss.start_phase = phase
	player.spawn_point = _boss_spawn()
	_save_run()
	_hud.show_popup(tr("Phase %d") % (phase + 1), 1.5)


func _boss_spawn() -> Vector2:
	if _boss_arena != null:
		var r := _boss_arena.rect
		return Vector2(r.position.x + 40.0, r.end.y)
	return player.spawn_point


func _on_boss_defeated() -> void:
	await get_tree().create_timer(1.2).timeout
	_complete_level()


func _on_goal_reached() -> void:
	if _finished:
		return
	if level_id != "":
		_complete_level()
		return
	_finished = true
	_hud.show_banner(tr("Done!  %s   deaths %d\nF2: restart") % [LevelHud.format_time(time), player.deaths])


func _complete_level() -> void:
	if _finished:
		return
	_finished = true
	var new_best := Progress.complete_level(level_id, time, player.deaths)
	var screen := ZoneComplete.new()
	screen.level_name = level_name
	screen.time = time
	screen.deaths = player.deaths
	screen.best_time = float(Progress.best_times.get(level_id, time))
	screen.new_best = new_best
	screen.abilities = Progress.unlocks.keys()
	screen.assist = Settings.assist_used()
	add_child(screen)
	Sfx.play("unlock")
