## O que atravessa a troca de cena: carreira aberta e ajustes.
class_name Session
extends RefCounted

const DEFAULTS := {"volume": 80.0, "fullscreen": false, "replay": true, "round_time": 60.0}

static var save_path := "user://career.json"
static var settings_path := "user://settings.json"
static var settings: Dictionary = DEFAULTS.duplicate()
static var career: Career
static var career_fight := false   # a proxima luta vale para a carreira

static func reset() -> void:
	save_path = "user://career.json"
	settings_path = "user://settings.json"
	settings = DEFAULTS.duplicate()
	career = null
	career_fight = false

static func load_settings() -> void:
	settings = DEFAULTS.duplicate()
	if FileAccess.file_exists(settings_path):
		var data = JSON.parse_string(FileAccess.get_file_as_string(settings_path))
		if data is Dictionary:
			for k in DEFAULTS:
				if typeof(data.get(k)) == typeof(DEFAULTS[k]):
					settings[k] = data[k]

static func save_settings() -> void:
	var f := FileAccess.open(settings_path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(settings))

static func apply_settings() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(settings.volume / 100.0, 0.0001)))
	if DisplayServer.get_name() != "headless":
		var want := DisplayServer.WINDOW_MODE_FULLSCREEN if settings.fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
		if (DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN) != settings.fullscreen:
			DisplayServer.window_set_mode(want)
