class_name DuelistKit
extends RefCounted
## The red heart's kit (GDD 3.4): mark, lunge, frenzy bar and feast.
##
## Mark: enemies the player damages are marked (at most duelist.mark_max, the
## oldest drops). Moving or dashing toward a marked enemy is faster.
## Lunge: an attack-dash to the best target in a fixed range. Ends on contact.
##   Cooldown, which resets when the lunge hits an already marked enemy, or on
##   any kill. No cooldown during frenzy.
## Frenzy: fills from hits on marked enemies and kills, decays when the player
##   stops attacking. Full = 6 s red haze with more speed and free lunges.
## Feast (unlockable): near a fresh body, lunge onto it and eat it for i-frames,
##   a dash and lunge refill, frenzy and a short speed boost.

signal frenzy_started
signal frenzy_ended
signal marked(enemy: Node2D)

var player: Player
var frenzy := BuildupBar.new()
## Marked enemies, oldest first.
var marks: Array = []
var lunge_cooldown := 0.0
var lunge_buffer := 0.0
## A lunge with no target, started in the air, can be used once per airtime
## (refilled with the dash and by any hit). Without this, frenzy's free lunges
## could chain in mid-air and fly over the level.
var air_whiff_used := false
var feast_buffer := 0.0
## Invulnerable to enemy attacks while > 0 (lunge, feast).
var iframes := 0.0
## Speed boost after a feast.
var sated := 0.0
## What a lunge would hit right now (for the on-screen reticle).
var preview_target: Enemy
var kills := 0


func _init(owner_player: Player) -> void:
	player = owner_player
	frenzy.triggered.connect(_on_frenzy_triggered)
	frenzy.ended.connect(func() -> void: frenzy_ended.emit())
	_configure_frenzy()


func tick(delta: float) -> void:
	var input := player.input
	lunge_buffer = Tuning.lunge_buffer if input.lunge_pressed else maxf(lunge_buffer - delta, 0.0)
	feast_buffer = Tuning.feast_buffer if input.feast_pressed else maxf(feast_buffer - delta, 0.0)
	lunge_cooldown = maxf(lunge_cooldown - delta, 0.0)
	iframes = maxf(iframes - delta, 0.0)
	sated = maxf(sated - delta, 0.0)
	_configure_frenzy()
	frenzy.tick(delta)
	_prune_marks()
	preview_target = find_lunge_target() if lunge_ready() else null


## Breaks the kit <-> bar reference cycle when the player is freed.
func dispose() -> void:
	for sig in [frenzy.triggered, frenzy.ended]:
		for connection in sig.get_connections():
			sig.disconnect(connection.callable)
	marks.clear()
	preview_target = null


func reset() -> void:
	for enemy in marks:
		if is_instance_valid(enemy):
			enemy.set_marked(false)
	marks.clear()
	frenzy.reset()
	lunge_cooldown = 0.0
	lunge_buffer = 0.0
	feast_buffer = 0.0
	iframes = 0.0
	sated = 0.0
	preview_target = null


# --- mark --------------------------------------------------------------------------

func is_marked(enemy: Node2D) -> bool:
	return enemy in marks


func mark(enemy: Node2D) -> void:
	if enemy == null or not enemy.has_method(&"set_marked") or not enemy.is_alive():
		return
	var duration := Tuning.duelist_mark_duration * Progress.mod_mult("mark_duration_mult")
	var fresh := not (enemy in marks)
	marks.erase(enemy)
	marks.append(enemy)
	enemy.set_marked(true, duration)
	while marks.size() > maxi(int(Tuning.duelist_mark_max), 1):
		var oldest: Node2D = marks.pop_front()
		if is_instance_valid(oldest):
			oldest.set_marked(false)
	if fresh:
		Sfx.play("mark", -4.0)
		marked.emit(enemy)


## Nearest marked enemy within mark range, or null.
func nearest_mark() -> Enemy:
	var best: Enemy = null
	var best_d := Tuning.duelist_mark_range
	for enemy in marks:
		var d: float = player.center().distance_to(enemy.center())
		if d <= best_d:
			best = enemy
			best_d = d
	return best


## Run speed multiplier for moving in `dir_x` (-1, 0, 1).
func speed_mult(dir_x: int) -> float:
	var mult := 1.0
	if frenzy.is_active():
		mult *= Tuning.frenzy_speed_mult
	if sated > 0.0:
		mult *= Tuning.feast_sated_speed_mult
	if dir_x != 0:
		var target := nearest_mark()
		if target != null and signf(target.center().x - player.center().x) == dir_x:
			mult *= Tuning.duelist_mark_speed_mult
	return mult


## Dash distance multiplier for a dash in `dir` (normalized).
func dash_mult(dir: Vector2) -> float:
	var mult := 1.0
	if frenzy.is_active():
		mult *= Tuning.frenzy_dash_mult
	var target := nearest_mark()
	if target != null:
		var to_target: Vector2 = (target.center() - player.center()).normalized()
		if to_target.dot(dir) > 0.6:
			mult *= Tuning.duelist_mark_dash_mult
	return mult


# --- hits --------------------------------------------------------------------------

## Called for every landed hit. Returns true if the target was marked before the hit.
func on_hit(target: Node2D, killed: bool) -> bool:
	if target == null or not target.has_method(&"set_marked"):
		return false
	var was_marked := is_marked(target)
	if killed:
		kills += 1
		marks.erase(target)
		target.set_marked(false)
		frenzy.fill(Tuning.frenzy_fill_marked_kill if was_marked else Tuning.frenzy_fill_kill)
		lunge_cooldown = 0.0  # A kill resets the lunge.
	else:
		if was_marked:
			frenzy.fill(Tuning.frenzy_fill_marked_hit)
		mark(target)
	return was_marked


# --- lunge -------------------------------------------------------------------------

func lunge_ready() -> bool:
	return lunge_cooldown <= 0.0 or frenzy.is_active()


func lunge_range() -> float:
	return Tuning.lunge_range * Progress.mod_mult("lunge_range_mult")


## Best lunge target: in range and in sight. Marked enemies first, then the
## ones in the aimed (or faced) direction, then the nearest.
func find_lunge_target() -> Enemy:
	var origin := player.center()
	var aim := Vector2(player.aim())
	if aim == Vector2.ZERO:
		aim = Vector2(player.facing, 0.0)
	aim = aim.normalized()
	var best: Enemy = null
	var best_score := INF
	var max_range := lunge_range()
	for node in player.get_tree().get_nodes_in_group(&"enemies"):
		var enemy := node as Enemy
		if enemy == null or not enemy.is_targetable():
			continue
		var offset: Vector2 = enemy.center() - origin
		var d: float = offset.length()
		if d > max_range:
			continue
		var facing_dot: float = offset.normalized().dot(aim) if d > 0.1 else 1.0
		if facing_dot < -0.2:
			continue  # Never lunge backwards.
		if not player.line_clear(origin, enemy.center()):
			continue
		var score: float = d - facing_dot * 40.0
		if is_marked(enemy):
			score -= 1000.0
		if score < best_score:
			best_score = score
			best = enemy
	return best


# --- feast -------------------------------------------------------------------------

func feast_available() -> bool:
	return Progress.has_unlock("feast")


func feast_range() -> float:
	return Tuning.feast_range * Progress.mod_mult("feast_range_mult")


func find_feast_target() -> Enemy:
	var origin := player.center()
	var best: Enemy = null
	var best_d := feast_range()
	for node in player.get_tree().get_nodes_in_group(&"enemies"):
		var enemy := node as Enemy
		if enemy == null or not enemy.can_be_feasted():
			continue
		var d: float = origin.distance_to(enemy.center())
		if d <= best_d and player.line_clear(origin, enemy.center()):
			best = enemy
			best_d = d
	return best


func on_feast() -> void:
	player.refill_dash()
	lunge_cooldown = 0.0
	sated = Tuning.feast_sated_time
	frenzy.fill(Tuning.frenzy_fill_feast)


# --- internals ---------------------------------------------------------------------

func _configure_frenzy() -> void:
	frenzy.max_value = maxf(Tuning.frenzy_max, 1.0)
	frenzy.decay_delay = Tuning.frenzy_decay_delay
	frenzy.decay_rate = Tuning.frenzy_decay_rate
	frenzy.duration = Tuning.frenzy_duration * Progress.mod_mult("frenzy_duration_mult")
	frenzy.cooldown = Tuning.frenzy_cooldown
	frenzy.fill_mult = Progress.mod_mult("frenzy_fill_mult")


func _prune_marks() -> void:
	var kept: Array = []
	for enemy in marks:
		if is_instance_valid(enemy) and enemy.is_alive() and enemy.marked:
			kept.append(enemy)
	marks = kept


func _on_frenzy_triggered() -> void:
	lunge_cooldown = 0.0
	Hitstop.freeze(Tuning.frenzy_hitstop)
	player.camera.shake(Tuning.feel_shake_kill, 0.2)
	Sfx.play("frenzy_on")
	frenzy_started.emit()
