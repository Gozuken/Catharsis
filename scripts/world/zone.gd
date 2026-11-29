class_name Zone
extends Level
## A level built from a text map (GDD 7.2: room data is a data file). Each
## character is one 16 px tile. Edit data/zone1.txt in any text editor and press
## F2 in game (or restart) to rebuild.
##
## Map characters:
##   #  solid            -  one-way platform     ^ / v  spikes up / down
##   P  player start     C  checkpoint           D  arena gate (open until locked)
##   h  husk             H  warden (elite)       s  spitter
##   c  charger          w  wisp (flying)        B  boss
##   m  modifier (next "@mod <id>" line)          T  hint sign (next "@sign" line)
##   F  Feast shrine     U  Blood Dash shrine     .  or space: empty
## Header lines (before "@map"):
##   @arena <id> <x0> <y0> <x1> <y1>   tile rect of a locked arena (inclusive)
##   @mod <modifier id>                 in the order the m's appear (left to right, top to bottom)
##   @sign <text>                       in the order the T's appear; {action} shows its key
## Enemies, checkpoints and pickups stand on the bottom of their tile.

const TILE := 16
const BlockScript := preload("res://scripts/block.gd")
const ENEMY_SCRIPTS := {
	"h": ["husk", preload("res://scripts/enemies/husk.gd")],
	"H": ["warden", preload("res://scripts/enemies/husk.gd")],
	"s": ["spitter", preload("res://scripts/enemies/spitter.gd")],
	"c": ["charger", preload("res://scripts/enemies/charger.gd")],
	"w": ["wisp", preload("res://scripts/enemies/wisp.gd")],
	"B": ["boss", preload("res://scripts/enemies/boss.gd")],
}
const GROUND_COLOR := Color(0.33, 0.31, 0.36)
const PLATFORM_COLOR := Color(0.5, 0.42, 0.38)
const GATE_COLOR := Color(0.6, 0.2, 0.22)

@export_file("*.txt") var map_path := "res://data/zone1.txt"

var _rows: Array[String] = []
var _width := 0
var _mods: Array[String] = []
var _signs: Array[String] = []
var _arena_defs: Array = []


func _ready() -> void:
	_build()
	super._ready()


func _build() -> void:
	if not _parse():
		return
	bounds = Rect2(0, 0, _width * TILE, _rows.size() * TILE)
	var blocks := _container("Blocks")
	var hazards := _container("Hazards")
	var things := _container("Things")
	var arena_nodes := _make_arenas(things)
	_build_solids(blocks)
	_build_runs(blocks, hazards)
	_build_doors(blocks, arena_nodes)
	_build_things(things, arena_nodes)


func _parse() -> bool:
	var file := FileAccess.open(map_path, FileAccess.READ)
	if file == null:
		push_error("Zone: cannot open " + map_path)
		return false
	var in_map := false
	while not file.eof_reached():
		var line := file.get_line()
		if in_map:
			_rows.append(line)
			_width = maxi(_width, line.length())
			continue
		var trimmed := line.strip_edges()
		if trimmed.begins_with(";") or trimmed.is_empty():
			continue
		if trimmed == "@map":
			in_map = true
		elif trimmed.begins_with("@mod "):
			_mods.append(trimmed.substr(5).strip_edges())
		elif trimmed.begins_with("@sign "):
			_signs.append(trimmed.substr(6).strip_edges())
		elif trimmed.begins_with("@arena "):
			var parts := trimmed.split(" ", false)
			if parts.size() == 6:
				_arena_defs.append({"id": parts[1], "rect": Rect2i(int(parts[2]), int(parts[3]),
					int(parts[4]) - int(parts[2]) + 1, int(parts[5]) - int(parts[3]) + 1)})
	while not _rows.is_empty() and _rows[_rows.size() - 1].strip_edges().is_empty():
		_rows.pop_back()
	return not _rows.is_empty()


func _at(x: int, y: int) -> String:
	if y < 0 or y >= _rows.size() or x < 0 or x >= _rows[y].length():
		return " "
	return _rows[y][x]


func _container(node_name: String) -> Node2D:
	var node := Node2D.new()
	node.name = node_name
	add_child(node)
	move_child(node, 0)
	return node


## Merges '#' tiles into as few rectangles as possible (greedy).
func _build_solids(parent: Node2D) -> void:
	var used := {}
	for y in _rows.size():
		for x in _width:
			if _at(x, y) != "#" or used.has(Vector2i(x, y)):
				continue
			var w := 1
			while _at(x + w, y) == "#" and not used.has(Vector2i(x + w, y)):
				w += 1
			var h := 1
			var grow := true
			while grow:
				for i in w:
					if _at(x + i, y + h) != "#" or used.has(Vector2i(x + i, y + h)):
						grow = false
						break
				if grow:
					h += 1
			for yy in h:
				for xx in w:
					used[Vector2i(x + xx, y + yy)] = true
			_add_block(parent, Vector2(x, y) * TILE, Vector2(w, h) * TILE, GROUND_COLOR)


## One-way platforms and spikes, merged along rows.
func _build_runs(blocks: Node2D, hazards: Node2D) -> void:
	for y in _rows.size():
		var x := 0
		while x < _width:
			var c := _at(x, y)
			if c != "-" and c != "^" and c != "v":
				x += 1
				continue
			var run := 1
			while _at(x + run, y) == c:
				run += 1
			match c:
				"-":
					var block = _add_block(blocks, Vector2(x, y) * TILE, Vector2(run * TILE, TILE), PLATFORM_COLOR)
					block.one_way = true
				"^", "v":
					var spikes := Spikes.new()
					spikes.pointing_down = c == "v"
					spikes.position = Vector2(x * TILE, y * TILE + (0 if c == "v" else TILE / 2))
					spikes.size = Vector2(run * TILE, TILE / 2)
					hazards.add_child(spikes)
			x += run


## Arena gates: vertical runs of 'D', open until the arena locks.
func _build_doors(parent: Node2D, arena_nodes: Array) -> void:
	for x in _width:
		var y := 0
		while y < _rows.size():
			if _at(x, y) != "D":
				y += 1
				continue
			var run := 1
			while _at(x, y + run) == "D":
				run += 1
			var door = _add_block(parent, Vector2(x, y) * TILE, Vector2(TILE, run * TILE), GATE_COLOR)
			door.set_solid(false)
			for arena in arena_nodes:
				if Rect2i(arena.get_meta(&"tiles")).grow(1).has_point(Vector2i(x, y)):
					arena.doors.append(door)
			y += run


func _make_arenas(parent: Node2D) -> Array:
	var nodes: Array = []
	for def in _arena_defs:
		var arena := Arena.new()
		arena.name = "Arena_" + def.id
		arena.arena_id = def.id
		var r: Rect2i = def.rect
		arena.rect = Rect2(r.position * TILE, r.size * TILE)
		arena.set_meta(&"tiles", r)
		parent.add_child(arena)
		nodes.append(arena)
	return nodes


func _build_things(parent: Node2D, arena_nodes: Array) -> void:
	var mod_index := 0
	var sign_index := 0
	for y in _rows.size():
		for x in _width:
			var c := _at(x, y)
			var feet := Vector2(x * TILE + TILE * 0.5, (y + 1) * TILE)
			match c:
				"P":
					player.position = feet
				"C":
					var cp := Checkpoint.new()
					cp.name = "cp_%d_%d" % [x, y]
					cp.size = Vector2(TILE, TILE * 2)
					cp.position = Vector2(x * TILE, (y + 1) * TILE - TILE * 2)
					parent.add_child(cp)
				"m":
					var mod := _mods[mod_index] if mod_index < _mods.size() else ""
					mod_index += 1
					if mod == "":
						continue
					var pickup := Pickup.new()
					pickup.kind = Pickup.Kind.MODIFIER
					pickup.item = mod
					pickup.pickup_id = "%s_mod_%s" % [level_id, mod]
					pickup.size = Vector2(TILE, TILE)
					pickup.position = Vector2(x * TILE, y * TILE)
					parent.add_child(pickup)
				"F", "U":
					var shrine := Pickup.new()
					shrine.kind = Pickup.Kind.ABILITY
					shrine.item = "feast" if c == "F" else "blood_dash"
					shrine.pickup_id = "%s_ability_%s" % [level_id, shrine.item]
					shrine.size = Vector2(24, 32)
					shrine.position = Vector2(x * TILE - 4, (y + 1) * TILE - 32)
					parent.add_child(shrine)
				"T":
					var hint := HintSign.new()
					hint.text = _signs[sign_index] if sign_index < _signs.size() else ""
					sign_index += 1
					hint.position = feet
					parent.add_child(hint)
				_:
					if ENEMY_SCRIPTS.has(c):
						_add_enemy(parent, c, x, y, feet, arena_nodes)


func _add_enemy(parent: Node2D, c: String, x: int, y: int, feet: Vector2, arena_nodes: Array) -> void:
	var entry: Array = ENEMY_SCRIPTS[c]
	var enemy := (entry[1] as GDScript).new() as Enemy
	enemy.kind = entry[0]
	enemy.name = "%s_%d_%d" % [entry[0], x, y]
	enemy.position = feet if entry[0] != "wisp" else Vector2(feet.x, y * TILE + TILE * 0.5 + 7.0)
	parent.add_child(enemy)
	for arena in arena_nodes:
		if Rect2i(arena.get_meta(&"tiles")).has_point(Vector2i(x, y)):
			arena.enemies.append(enemy)
			if enemy is Boss:
				arena.boss = enemy
				(enemy as Boss).arena_rect = arena.rect


func _add_block(parent: Node2D, pos: Vector2, block_size: Vector2, color: Color) -> StaticBody2D:
	var block = BlockScript.new()
	block.position = pos
	block.size = block_size
	block.color = color
	parent.add_child(block)
	return block
