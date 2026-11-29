extends Node
## The game save (GDD 7.3): chosen heart, unlocked abilities, modifiers, reached
## and finished levels, best times, and the run in progress.
##
## Rules used (the GDD had two that pulled against each other, see README):
## - Saves happen at every checkpoint and when a zone is completed.
## - Abilities, modifiers and best times are written the moment they are earned
##   and are never lost, not by dying, quitting or leaving through the menu.
## - Quitting the game mid-level keeps the run; Continue restores the last checkpoint.
## - Leaving through the pause menu ends the run (the level restarts next time).

signal changed

const PATH := "user://save.cfg"
const MODIFIERS_PATH := "res://data/modifiers.cfg"
const MAX_EQUIPPED := 3

## Tests point this at another file or turn persistence off.
var save_path := PATH
var persist := true

var heart := ""
var unlocks := {}
var owned_mods: Array = []
var equipped_mods: Array = []
## Pickups already collected (permanent, by id).
var picked := {}
var reached: Array = []
var completed: Array = []
var best_times := {}
var best_deaths := {}
## The level in progress, empty when none:
## {level, checkpoint, time, deaths, cleared: [enemy names], boss_phase}
var run := {}

## Modifier definitions from data/modifiers.cfg: id -> {name, desc, stats...}.
var modifiers := {}


func _ready() -> void:
	_load_modifiers()
	if persist:
		load_game()


# --- queries -----------------------------------------------------------------------

func has_save() -> bool:
	return heart != ""


func run_active() -> bool:
	return not run.is_empty()


func has_unlock(ability: String) -> bool:
	return unlocks.get(ability, false)


func is_equipped(mod_id: String) -> bool:
	return mod_id in equipped_mods


## Product of one stat over all equipped modifiers (1.0 when none change it).
func mod_mult(stat: String) -> float:
	var value := 1.0
	for id in equipped_mods:
		var data: Dictionary = modifiers.get(id, {})
		value *= float(data.get(stat, 1.0))
	return value


## True when an equipped modifier has a flag (behavior modifiers like a trail).
func mod_flag(flag: String) -> bool:
	for id in equipped_mods:
		var data: Dictionary = modifiers.get(id, {})
		if data.get(flag, false):
			return true
	return false


func mod_name(mod_id: String) -> String:
	return str(modifiers.get(mod_id, {}).get("name", mod_id))


func mod_desc(mod_id: String) -> String:
	return str(modifiers.get(mod_id, {}).get("desc", ""))


# --- changes -----------------------------------------------------------------------

func new_game() -> void:
	heart = ""
	unlocks = {}
	owned_mods = []
	equipped_mods = []
	picked = {}
	reached = []
	completed = []
	best_times = {}
	best_deaths = {}
	run = {}
	save_game()


func choose_heart(color: String) -> void:
	heart = color
	save_game()


func unlock(ability: String) -> void:
	unlocks[ability] = true
	save_game()


## Collects a modifier and equips it if a slot is free. Returns true if equipped.
func add_modifier(mod_id: String) -> bool:
	if not (mod_id in owned_mods):
		owned_mods.append(mod_id)
	var equipped := false
	if not is_equipped(mod_id) and equipped_mods.size() < MAX_EQUIPPED:
		equipped_mods.append(mod_id)
		equipped = true
	save_game()
	return equipped


## Equips or unequips. Returns false if all slots are full.
func toggle_equip(mod_id: String) -> bool:
	if is_equipped(mod_id):
		equipped_mods.erase(mod_id)
	elif equipped_mods.size() < MAX_EQUIPPED and mod_id in owned_mods:
		equipped_mods.append(mod_id)
	else:
		return false
	save_game()
	return true


func mark_picked(pickup_id: String) -> void:
	picked[pickup_id] = true
	save_game()


func mark_reached(level_id: String) -> void:
	if not (level_id in reached):
		reached.append(level_id)
		save_game()


func start_run(level_id: String) -> void:
	run = {"level": level_id, "checkpoint": "", "time": 0.0, "deaths": 0, "cleared": [], "boss_phase": 0}
	save_game()


func save_run(data: Dictionary) -> void:
	run = data.duplicate(true)
	save_game()


func abandon_run() -> void:
	run = {}
	save_game()


## Records a finished level. Returns true if the time is a new best.
func complete_level(level_id: String, time: float, deaths: int) -> bool:
	if not (level_id in completed):
		completed.append(level_id)
	var best := not best_times.has(level_id) or time < float(best_times[level_id])
	if best:
		best_times[level_id] = time
	if not best_deaths.has(level_id) or deaths < int(best_deaths[level_id]):
		best_deaths[level_id] = deaths
	run = {}
	save_game()
	return best


# --- file --------------------------------------------------------------------------

func save_game() -> void:
	changed.emit()
	if not persist:
		return
	var cfg := ConfigFile.new()
	cfg.set_value("profile", "heart", heart)
	cfg.set_value("profile", "unlocks", unlocks)
	cfg.set_value("modifiers", "owned", owned_mods)
	cfg.set_value("modifiers", "equipped", equipped_mods)
	cfg.set_value("world", "picked", picked)
	cfg.set_value("progress", "reached", reached)
	cfg.set_value("progress", "completed", completed)
	cfg.set_value("progress", "best_times", best_times)
	cfg.set_value("progress", "best_deaths", best_deaths)
	cfg.set_value("run", "data", run)
	var err := cfg.save(save_path)
	if err != OK:
		push_warning("Progress: could not save %s (error %d)" % [save_path, err])


func load_game() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(save_path) != OK:
		return
	heart = str(cfg.get_value("profile", "heart", ""))
	unlocks = _dict(cfg.get_value("profile", "unlocks", {}))
	owned_mods = _array(cfg.get_value("modifiers", "owned", []))
	equipped_mods = _array(cfg.get_value("modifiers", "equipped", []))
	picked = _dict(cfg.get_value("world", "picked", {}))
	reached = _array(cfg.get_value("progress", "reached", []))
	completed = _array(cfg.get_value("progress", "completed", []))
	best_times = _dict(cfg.get_value("progress", "best_times", {}))
	best_deaths = _dict(cfg.get_value("progress", "best_deaths", {}))
	run = _dict(cfg.get_value("run", "data", {}))
	changed.emit()


func _dict(value: Variant) -> Dictionary:
	return value if value is Dictionary else {}


func _array(value: Variant) -> Array:
	return value if value is Array else []


func _load_modifiers() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(MODIFIERS_PATH) != OK:
		push_warning("Progress: could not load " + MODIFIERS_PATH)
		return
	for id in cfg.get_sections():
		var data := {}
		for key in cfg.get_section_keys(id):
			data[key] = cfg.get_value(id, key)
		modifiers[id] = data
