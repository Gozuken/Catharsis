extends Node
## Player settings (GDD 6.1, 6.4): language, audio, display, accessibility,
## assist mode and keyboard bindings. Saved to user://settings.cfg, separate
## from the game save so settings survive a new game.

signal changed

const PATH := "user://settings.cfg"
const LANGUAGES := ["en", "tr"]
const GAME_SPEEDS := [1.0, 0.9, 0.8, 0.7, 0.5]
const Translations := preload("res://scripts/core/translations.gd")

## Tests turn this off so they never touch the real settings file.
var persist := true

var language := "en"
var master_volume := 0.8
var music_volume := 0.6
var sfx_volume := 0.8
var fullscreen := false
## Screenshake strength multiplier: 1, 0.5 or 0 (GDD 6.4 reduced screenshake).
var screenshake := 1.0
var reduce_flashes := false
## Text size multiplier for menus and HUD (GDD 6.4).
var text_scale := 1.0

# Assist mode (GDD 6.4, Celeste style).
var assist_extra_dash := 0
var assist_game_speed := 1.0
## Multiplier on every enemy telegraph (1.0 or 1.5).
var assist_telegraph := 1.0
var assist_invincible := false

## action name -> physical keycode, only for actions the player rebound.
var keybinds := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_make_buses()
	_register_translations()
	if persist:
		load_settings()
	apply()


func game_speed() -> float:
	return clampf(assist_game_speed, 0.3, 1.0)


func apply() -> void:
	TranslationServer.set_locale(language)
	_set_bus_volume("Master", master_volume)
	_set_bus_volume("Music", music_volume)
	_set_bus_volume("SFX", sfx_volume)
	if DisplayServer.get_name() != "headless":
		var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
		if DisplayServer.window_get_mode() != mode:
			DisplayServer.window_set_mode(mode)
	for action in keybinds:
		InputSetup.rebind_key(StringName(action), int(keybinds[action]))
	Engine.time_scale = game_speed()
	changed.emit()


func set_value(key: String, value: Variant) -> void:
	set(key, value)
	apply()
	save_settings()


func rebind(action: StringName, physical_keycode: int) -> void:
	keybinds[String(action)] = physical_keycode
	apply()
	save_settings()


func reset_bindings() -> void:
	keybinds.clear()
	InputSetup.bind_defaults()
	apply()
	save_settings()


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return
	language = str(cfg.get_value("general", "language", language))
	if not (language in LANGUAGES):
		language = "en"
	master_volume = float(cfg.get_value("audio", "master", master_volume))
	music_volume = float(cfg.get_value("audio", "music", music_volume))
	sfx_volume = float(cfg.get_value("audio", "sfx", sfx_volume))
	fullscreen = bool(cfg.get_value("display", "fullscreen", fullscreen))
	screenshake = float(cfg.get_value("display", "screenshake", screenshake))
	reduce_flashes = bool(cfg.get_value("display", "reduce_flashes", reduce_flashes))
	text_scale = float(cfg.get_value("display", "text_scale", text_scale))
	assist_extra_dash = int(cfg.get_value("assist", "extra_dash", assist_extra_dash))
	assist_game_speed = float(cfg.get_value("assist", "game_speed", assist_game_speed))
	assist_telegraph = float(cfg.get_value("assist", "telegraph", assist_telegraph))
	assist_invincible = bool(cfg.get_value("assist", "invincible", assist_invincible))
	var binds: Variant = cfg.get_value("controls", "keys", {})
	keybinds = binds if binds is Dictionary else {}


func save_settings() -> void:
	if not persist:
		return
	var cfg := ConfigFile.new()
	cfg.set_value("general", "language", language)
	cfg.set_value("audio", "master", master_volume)
	cfg.set_value("audio", "music", music_volume)
	cfg.set_value("audio", "sfx", sfx_volume)
	cfg.set_value("display", "fullscreen", fullscreen)
	cfg.set_value("display", "screenshake", screenshake)
	cfg.set_value("display", "reduce_flashes", reduce_flashes)
	cfg.set_value("display", "text_scale", text_scale)
	cfg.set_value("assist", "extra_dash", assist_extra_dash)
	cfg.set_value("assist", "game_speed", assist_game_speed)
	cfg.set_value("assist", "telegraph", assist_telegraph)
	cfg.set_value("assist", "invincible", assist_invincible)
	cfg.set_value("controls", "keys", keybinds)
	cfg.save(PATH)


## True when any assist option is on (shown on the zone complete screen).
func assist_used() -> bool:
	return assist_extra_dash > 0 or assist_game_speed < 1.0 or assist_telegraph > 1.0 or assist_invincible


func _make_buses() -> void:
	for bus_name in ["Music", "SFX"]:
		if AudioServer.get_bus_index(bus_name) == -1:
			AudioServer.add_bus()
			var index := AudioServer.bus_count - 1
			AudioServer.set_bus_name(index, bus_name)
			AudioServer.set_bus_send(index, "Master")


func _set_bus_volume(bus_name: String, volume: float) -> void:
	var index := AudioServer.get_bus_index(bus_name)
	if index == -1:
		return
	AudioServer.set_bus_volume_db(index, linear_to_db(maxf(volume, 0.0001)))
	AudioServer.set_bus_mute(index, volume <= 0.001)


## Text tables (GDD 7.1): English strings are the keys, other languages map them.
func _register_translations() -> void:
	var tr_table := Translation.new()
	tr_table.locale = "tr"
	for key in Translations.TR:
		tr_table.add_message(key, Translations.TR[key])
	TranslationServer.add_translation(tr_table)
