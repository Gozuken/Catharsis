class_name Enemy
extends CharacterBody2D
## Base for every corrupted human (GDD 3.3): stats from data/enemies.cfg, a few
## hits to kill, a clear telegraph before every attack, marks, and a body that
## stays for a moment after death so it can be feasted on.
##
## Attacks never use physics areas: an attack is a world-space rect that kills the
## player while `attack_live` is on, and some attacks make the body itself lethal
## (`lethal_body`). The rect is drawn faintly during the telegraph, so what will
## hit is what was shown. Touching an enemy that is not attacking is harmless.
##
## Origin is at the feet (bottom center), like the player. Subclasses implement
## _ai(delta) and may add drawing in _draw_details(rect).

signal died(enemy: Enemy)
signal damaged(enemy: Enemy)

enum AI { IDLE, PATROL, CHASE, TELEGRAPH, ATTACK, RECOVER, STUNNED, RETURN, SPECIAL, DEAD }

const DATA_PATH := "res://data/enemies.cfg"
const GRAVITY := 1100.0
const MAX_FALL := 420.0
const FLASH_TIME := 0.08
const TELEGRAPH_COLOR := Color(1.0, 0.85, 0.3)
const MARK_COLOR := Color(1.0, 0.2, 0.25)

static var _data := {}

## Section name in data/enemies.cfg.
@export var kind := "husk"
## -1 faces left, 1 faces right.
@export_range(-1, 1, 2) var start_facing := -1

var stats := {}
var max_hp := 3
var hp := 3
var size := Vector2(14, 28)
var body_color := Color(0.6, 0.5, 0.45)
var feastable := true
var flying := false
var is_boss := false

var facing := -1
var ai := AI.IDLE
var ai_time := 0.0
var marked := false
var dead_time := 0.0
var eaten := false
## Killed before the last checkpoint: stays gone for the rest of the run.
var cleared := false
var home := Vector2.ZERO

## World-space attack area; kills the player while attack_live is true.
var attack_rect := Rect2()
var attack_live := false
## The body kills on touch (charges, dives).
var lethal_body := false
## World-space preview drawn during the telegraph.
var telegraph_rect := Rect2()
## Optional telegraph line (world space), e.g. an aim line.
var telegraph_line := PackedVector2Array()

var hurtbox: Hurtbox
var _shape: CollisionShape2D
var _hurt_shape: CollisionShape2D
var _flash := 0.0
var _mark_left := 0.0
var _knock := Vector2.ZERO
var _player: Player


static func reload_data() -> void:
	_data.clear()
	var cfg := ConfigFile.new()
	if cfg.load(DATA_PATH) != OK:
		push_warning("Enemy: could not load " + DATA_PATH)
		return
	for section in cfg.get_sections():
		var entry := {}
		for key in cfg.get_section_keys(section):
			entry[key] = cfg.get_value(section, key)
		_data[section] = entry


static func get_stats(enemy_kind: String) -> Dictionary:
	if _data.is_empty():
		reload_data()
	return _data.get(enemy_kind, {})


func _ready() -> void:
	add_to_group(&"enemies")
	stats = get_stats(kind)
	_apply_stats()
	home = global_position
	collision_layer = PhysicsLayers.ENEMY
	collision_mask = PhysicsLayers.WORLD
	floor_snap_length = 4.0
	_shape = CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = size
	_shape.shape = rect
	_shape.position = Vector2(0.0, -size.y * 0.5)
	add_child(_shape)
	hurtbox = Hurtbox.new()
	_hurt_shape = CollisionShape2D.new()
	var hurt_rect := RectangleShape2D.new()
	hurt_rect.size = size + Vector2(4.0, 4.0)
	_hurt_shape.shape = hurt_rect
	_hurt_shape.position = Vector2(0.0, -size.y * 0.5)
	hurtbox.add_child(_hurt_shape)
	add_child(hurtbox)
	reset_enemy()


func stat(key: String, default: Variant) -> Variant:
	return stats.get(key, default)


func _apply_stats() -> void:
	max_hp = int(stat("hp", max_hp))
	size = Vector2(float(stat("width", size.x)), float(stat("height", size.y)))
	var c: Variant = stat("color", body_color)
	body_color = c if c is Color else body_color
	feastable = bool(stat("feastable", true))


# --- life cycle ---------------------------------------------------------------------

## Back to the start (player respawned). Cleared enemies stay gone.
func reset_enemy() -> void:
	if cleared:
		return
	global_position = home
	velocity = Vector2.ZERO
	hp = max_hp
	facing = start_facing
	marked = false
	_mark_left = 0.0
	eaten = false
	dead_time = 0.0
	_flash = 0.0
	_knock = Vector2.ZERO
	attack_live = false
	lethal_body = false
	telegraph_rect = Rect2()
	telegraph_line = PackedVector2Array()
	visible = true
	set_physics_process(true)
	hurtbox.set_deferred(&"monitorable", true)
	_shape.set_deferred(&"disabled", false)
	set_ai(AI.IDLE)
	_on_reset()
	queue_redraw()


## Removes the enemy for the rest of the run (killed before the active checkpoint).
func set_cleared() -> void:
	cleared = true
	hp = 0
	ai = AI.DEAD
	eaten = true
	marked = false
	attack_live = false
	lethal_body = false
	visible = false
	set_physics_process(false)
	hurtbox.set_deferred(&"monitorable", false)
	_shape.set_deferred(&"disabled", true)


func is_alive() -> bool:
	return hp > 0 and not cleared


func is_targetable() -> bool:
	return is_alive() and visible and not _invulnerable()


func can_be_feasted() -> bool:
	return feastable and ai == AI.DEAD and not eaten and not cleared and dead_time < Tuning.feast_window


func consume() -> void:
	eaten = true
	queue_redraw()


func get_hurtbox() -> Area2D:
	return hurtbox


func center() -> Vector2:
	return global_position + Vector2(0.0, -size.y * 0.5)


func body_rect() -> Rect2:
	return Rect2(global_position + Vector2(-size.x * 0.5, -size.y), size)


func set_marked(on: bool, duration: float = 0.0) -> void:
	marked = on and is_alive()
	_mark_left = duration
	queue_redraw()


func receive_hit(damage: int, direction: Vector2) -> Hurtbox.Result:
	if not is_alive() or _invulnerable():
		return Hurtbox.Result.IGNORED
	hp = maxi(hp - maxi(damage, 1), 0)
	_flash = FLASH_TIME
	_knock = direction * 3.0
	_on_hurt(direction)
	damaged.emit(self)
	if hp > 0:
		return Hurtbox.Result.HIT
	_die()
	return Hurtbox.Result.KILLED


func _die() -> void:
	set_ai(AI.DEAD)
	dead_time = 0.0
	attack_live = false
	lethal_body = false
	marked = false
	telegraph_rect = Rect2()
	telegraph_line = PackedVector2Array()
	velocity = Vector2(0.0, -80.0)
	hurtbox.set_deferred(&"monitorable", false)
	_on_died()
	died.emit(self)


# --- per frame ----------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	_flash = maxf(_flash - delta, 0.0)
	_knock = _knock.move_toward(Vector2.ZERO, 30.0 * delta)
	if marked:
		_mark_left -= delta
		if _mark_left <= 0.0:
			marked = false
	if ai == AI.DEAD:
		dead_time += delta
		velocity.x = move_toward(velocity.x, 0.0, 400.0 * delta)
		velocity.y = minf(velocity.y + GRAVITY * delta, MAX_FALL)
		move_and_slide()
		queue_redraw()
		return
	ai_time += delta
	_ai(delta)
	if not flying:
		velocity.y = minf(velocity.y + GRAVITY * delta, MAX_FALL)
	move_and_slide()
	_check_player_hits()
	queue_redraw()


func _check_player_hits() -> void:
	var p := player()
	if p == null:
		return
	var target := p.hurt_rect()
	if attack_live and attack_rect.intersects(target):
		p.die(&"enemy")
	elif lethal_body and body_rect().grow(-1.0).intersects(target):
		p.die(&"enemy")


# --- helpers for subclasses ---------------------------------------------------------

func player() -> Player:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group(&"player") as Player
	return _player


func set_ai(next: AI) -> void:
	ai = next
	ai_time = 0.0
	if next != AI.TELEGRAPH:
		telegraph_rect = Rect2()
		telegraph_line = PackedVector2Array()
	if next != AI.ATTACK:
		attack_live = false
	_on_enter(next)


## Telegraph length with the assist setting applied (GDD 6.4).
func telegraph_time(base: float) -> float:
	return base * Settings.assist_telegraph


## True if the player is alive, within `reach`, within `max_dy` vertically, and in sight.
func sees_player(reach: float, max_dy: float = INF) -> bool:
	var p := player()
	if p == null or p.state == Player.State.DEAD or p.state == Player.State.FLY:
		return false
	var offset := p.center() - center()
	if offset.length() > reach or absf(offset.y) > max_dy:
		return false
	return line_clear(center(), p.center())


func line_clear(from: Vector2, to: Vector2) -> bool:
	var query := PhysicsRayQueryParameters2D.create(from, to, PhysicsLayers.WORLD)
	return get_world_2d().direct_space_state.intersect_ray(query).is_empty()


func face_player() -> void:
	var p := player()
	if p != null and absf(p.global_position.x - global_position.x) > 1.0:
		facing = int(signf(p.global_position.x - global_position.x))


## True if there is floor just ahead of the feet in `dir`.
func ground_ahead(dir: int) -> bool:
	var probe := global_transform.translated(Vector2(dir * (size.x * 0.5 + 3.0), -2.0))
	return test_move(probe, Vector2(0.0, 10.0))


func wall_ahead(dir: int) -> bool:
	return test_move(global_transform.translated(Vector2(0.0, -2.0)), Vector2(dir * 3.0, 0.0))


## A rect in front of the body: `reach` wide, `height` tall, standing on the feet.
func front_rect(reach: float, height: float) -> Rect2:
	var x := global_position.x + (size.x * 0.5 if facing > 0 else -size.x * 0.5 - reach)
	return Rect2(Vector2(x, global_position.y - height), Vector2(reach, height))


# --- overridables -------------------------------------------------------------------

func _ai(_delta: float) -> void:
	pass


func _on_enter(_state: AI) -> void:
	pass


func _on_reset() -> void:
	pass


func _on_hurt(_direction: Vector2) -> void:
	pass


func _on_died() -> void:
	pass


func _invulnerable() -> bool:
	return false


func _draw_details(_rect: Rect2) -> void:
	pass


# --- drawing ------------------------------------------------------------------------

func _local(world: Rect2) -> Rect2:
	return Rect2(world.position - global_position, world.size)


func _draw() -> void:
	if cleared:
		return
	if ai == AI.DEAD:
		_draw_corpse()
		return
	var rect := Rect2(Vector2(-size.x * 0.5, -size.y) + _knock, size)
	if telegraph_rect.size != Vector2.ZERO:
		var t := clampf(ai_time / 0.5, 0.0, 1.0)
		var area := _local(telegraph_rect)
		draw_rect(area, Color(1.0, 0.25, 0.2, 0.12 + 0.18 * t))
		draw_rect(area, Color(1.0, 0.3, 0.25, 0.6), false, 1.0)
	if telegraph_line.size() == 2:
		draw_line(telegraph_line[0] - global_position, telegraph_line[1] - global_position, Color(1.0, 0.3, 0.25, 0.55), 1.0)
	var color := body_color
	if ai == AI.TELEGRAPH:
		var pulse := 0.5 + 0.5 * sin(ai_time * 30.0)
		color = body_color.lerp(TELEGRAPH_COLOR, 0.45 + 0.35 * pulse)
	if _flash > 0.0:
		color = color.lightened(0.5) if Settings.reduce_flashes else Color.WHITE
	_draw_body(rect, color)
	_draw_details(rect)
	if ai == AI.TELEGRAPH:
		# "!" above the head: shape, not only color (GDD 6.4).
		var top := rect.position + Vector2(rect.size.x * 0.5, -10.0)
		draw_rect(Rect2(top + Vector2(-1, -6), Vector2(3, 5)), TELEGRAPH_COLOR)
		draw_rect(Rect2(top + Vector2(-1, 1), Vector2(3, 2)), TELEGRAPH_COLOR)
	if attack_live:
		draw_rect(_local(attack_rect), Color(1.0, 0.35, 0.3, 0.75))
	if marked:
		draw_rect(rect.grow(1.0), MARK_COLOR, false, 1.0)
		var m := rect.position + Vector2(rect.size.x * 0.5, -6.0 if ai != AI.TELEGRAPH else -20.0)
		draw_colored_polygon(PackedVector2Array([m + Vector2(0, -4), m + Vector2(4, 0), m + Vector2(0, 4), m + Vector2(-4, 0)]), MARK_COLOR)
	_draw_hp(rect)


func _draw_body(rect: Rect2, color: Color) -> void:
	draw_rect(rect, color)
	# Head and eye so the silhouette reads as a person and shows facing.
	var eye_x := rect.get_center().x + facing * rect.size.x * 0.22 - 1.5
	draw_rect(Rect2(Vector2(eye_x, rect.position.y + 5.0), Vector2(3, 2)), Color(1.0, 0.3, 0.25))


func _draw_hp(rect: Rect2) -> void:
	if hp >= max_hp or max_hp > 12:
		return
	for i in hp:
		draw_rect(Rect2(Vector2(rect.position.x + i * 4.0, rect.end.y + 2.0), Vector2(3, 2)), Color(1.0, 0.45, 0.4, 0.8))


func _draw_corpse() -> void:
	if eaten:
		return
	var w := size.x + 6.0
	var rect := Rect2(Vector2(-w * 0.5, -6.0), Vector2(w, 6.0))
	var fresh := can_be_feasted()
	var color := body_color.darkened(0.55)
	if not fresh:
		color.a = 0.45
	draw_rect(rect, color)
	if fresh and Progress.has_unlock("feast"):
		var pulse := 0.5 + 0.5 * sin(dead_time * 18.0)
		draw_rect(rect.grow(1.0 + pulse), Color(MARK_COLOR, 0.6), false, 1.0)
		# Two fangs: feast prompt.
		var c := rect.get_center() + Vector2(0.0, -12.0)
		draw_colored_polygon(PackedVector2Array([c + Vector2(-4, 0), c + Vector2(-1, 0), c + Vector2(-2.5, 4)]), Color.WHITE)
		draw_colored_polygon(PackedVector2Array([c + Vector2(1, 0), c + Vector2(4, 0), c + Vector2(2.5, 4)]), Color.WHITE)
