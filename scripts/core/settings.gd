extends Node
## Player settings (autoload "Settings"): volumes, window mode, resolution, interface scale and the
## tutorial notes. Stored in user://settings.cfg. A missing, damaged or hand-edited file never stops the
## game: each value is checked for type and range and falls back to its default.

signal changed

const PATH := "user://settings.cfg"
const WINDOW_MODES: PackedStringArray = ["Windowed", "Fullscreen", "Exclusive fullscreen"]
const RESOLUTIONS: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1366, 768), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1440)]
const UI_SCALES: PackedFloat32Array = [0.8, 0.9, 1.0, 1.1, 1.25, 1.5]

var master_volume := 0.8
var music_volume := 0.55
var sfx_volume := 0.8
var window_mode := 0
var resolution := Vector2i(1600, 900)
var ui_scale := 1.0
var tutorial := true
var load_error := ""
var path := PATH


func _ready() -> void:
	_ensure_buses()
	var existed := load_settings()
	apply(existed)


func _ensure_buses() -> void:
	for bus_name in ["Music", "SFX"]:
		if AudioServer.get_bus_index(bus_name) < 0:
			AudioServer.add_bus()
			var idx := AudioServer.bus_count - 1
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, "Master")


func reset_defaults() -> void:
	master_volume = 0.8
	music_volume = 0.55
	sfx_volume = 0.8
	window_mode = 0
	resolution = Vector2i(1600, 900)
	ui_scale = 1.0
	tutorial = true


## Read the file. Returns true when it existed and parsed; bad values are replaced by defaults.
func load_settings() -> bool:
	reset_defaults()
	load_error = ""
	if not FileAccess.file_exists(path):
		return false
	# A settings file is plain text; anything else is refused before Godot's parser sees it.
	var text := FileAccess.get_file_as_string(path)
	load_error = check_plain(text)
	if load_error != "":
		return false
	var cfg := ConfigFile.new()
	var err := cfg.parse(text)
	if err != OK:
		load_error = "settings file unreadable (%s); defaults used" % error_string(err)
		return false
	master_volume = _num(cfg.get_value("audio", "master", master_volume), 0.0, 1.0, master_volume)
	music_volume = _num(cfg.get_value("audio", "music", music_volume), 0.0, 1.0, music_volume)
	sfx_volume = _num(cfg.get_value("audio", "sfx", sfx_volume), 0.0, 1.0, sfx_volume)
	window_mode = int(_num(cfg.get_value("video", "window_mode", window_mode), 0.0, float(WINDOW_MODES.size() - 1), float(window_mode)))
	var res: Variant = cfg.get_value("video", "resolution", resolution)
	if res is Vector2i and RESOLUTIONS.has(res):
		resolution = res
	var sc := _num(cfg.get_value("video", "ui_scale", ui_scale), 0.5, 2.0, ui_scale)
	ui_scale = _nearest_scale(sc)
	var tut: Variant = cfg.get_value("game", "tutorial", tutorial)
	if tut is bool:
		tutorial = tut
	return true


## Godot's ConfigFile builds whatever the text names: `Object(...)` makes an engine object and
## `Resource("path")` loads a file, which runs the static initialiser of a script. A word list cannot
## keep those out (the parser accepts spaces, tabs and comments between the name and its bracket), so
## every line must have the shape the game writes: blank, a `;` comment, a `[section]`, or
## `key = value` where the value is a number, true or false, a plain string or a Vector2i.
## Returns "" for such a file, else the note shown to the player.
static func check_plain(text: String) -> String:
	var section := RegEx.create_from_string(r'^\[[A-Za-z0-9_]+\]$')
	var pair := RegEx.create_from_string(r'^[A-Za-z0-9_/]+\s*=\s*(-?[0-9]+(\.[0-9]*)?([eE][-+]?[0-9]+)?|true|false|"[^"\\]*"|Vector2i\(\s*-?[0-9]+\s*,\s*-?[0-9]+\s*\))$')
	var lines := text.split("\n")
	for i in lines.size():
		var line := lines[i].strip_edges()
		if line == "" or line.begins_with(";") or section.search(line) != null or pair.search(line) != null:
			continue
		if line.contains("("):
			return "settings file holds objects; defaults used"
		return "settings file unreadable (line %d); defaults used" % (i + 1)
	return ""


func _num(v: Variant, lo: float, hi: float, fallback: float) -> float:
	if not (v is float or v is int):
		return fallback
	var f := float(v)
	if is_nan(f) or is_inf(f):
		return fallback
	return clampf(f, lo, hi)


func _nearest_scale(s: float) -> float:
	var best := 1.0
	for v in UI_SCALES:
		if absf(v - s) < absf(best - s):
			best = v
	return best


## Write the file through a temporary file and a rename, so a crash mid-write never leaves half a file.
func save_settings() -> Error:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "master", master_volume)
	cfg.set_value("audio", "music", music_volume)
	cfg.set_value("audio", "sfx", sfx_volume)
	cfg.set_value("video", "window_mode", window_mode)
	cfg.set_value("video", "resolution", resolution)
	cfg.set_value("video", "ui_scale", ui_scale)
	cfg.set_value("game", "tutorial", tutorial)
	var tmp := path + ".tmp"
	var err := cfg.save(tmp)
	if err != OK:
		return err
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	return DirAccess.rename_absolute(tmp, path)


## Push the settings to the audio buses and, when `window` is true and a window exists, to the window.
func apply(window: bool = true) -> void:
	_set_bus("Master", master_volume)
	_set_bus("Music", music_volume)
	_set_bus("SFX", sfx_volume)
	if window and _has_window():
		_apply_window()
	changed.emit()


func _has_window() -> bool:
	if DisplayServer.get_name() == "headless":
		return false
	var cap := get_node_or_null("/root/RoninCapture")
	return not (cap != null and cap.enabled)


func _apply_window() -> void:
	match window_mode:
		1:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		2:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
		_:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			var screen := DisplayServer.screen_get_usable_rect()
			var size := Vector2i(mini(resolution.x, screen.size.x), mini(resolution.y, screen.size.y))
			DisplayServer.window_set_size(size)
			DisplayServer.window_set_position(screen.position + (screen.size - size) / 2)


func _set_bus(bus_name: String, v: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx < 0:
		return
	AudioServer.set_bus_mute(idx, v <= 0.001)
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(v, 0.001)))
