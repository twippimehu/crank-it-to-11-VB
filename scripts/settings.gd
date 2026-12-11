extends Node

signal changed

const FILE_PATH := "user://settings.cfg"

const TRACKS := {
	"Night Theme": "res://music/night_theme.ogg",
	"Forest Ambience": "res://music/forest_ambience.mp3",
	"No Music": "",
}
const TRACK_NAMES := ["Night Theme", "Forest Ambience", "No Music"]

const MUSIC_BASE_DB := -12.0
const FOREST_BASE_DB := -18.0

const SENSITIVITY_NAMES := ["mouse_sensitivity", "sensitivity", "look_sensitivity", "mouse_sens"]

var music_track := "Night Theme"
var music_volume := 1.0
var forest_volume := 1.0
var mouse_sensitivity := 1.0

var _base_sensitivity := {}


func _ready() -> void:
	load_settings()
	apply_sensitivity()


func track_path() -> String:
	return TRACKS.get(music_track, "")


# how much quieter or louder than the designed level, in decibels
func music_offset_db() -> float:
	if music_volume <= 0.001:
		return -80.0
	return linear_to_db(music_volume)


func forest_offset_db() -> float:
	if forest_volume <= 0.001:
		return -80.0
	return linear_to_db(forest_volume)


func music_db() -> float:
	return MUSIC_BASE_DB + music_offset_db()


func set_music_track(track_name: String) -> void:
	if not TRACKS.has(track_name):
		return
	music_track = track_name
	save_settings()
	changed.emit()


func set_music_volume(value: float) -> void:
	music_volume = clampf(value, 0.0, 1.0)
	changed.emit()


func set_forest_volume(value: float) -> void:
	forest_volume = clampf(value, 0.0, 1.0)
	changed.emit()


func set_mouse_sensitivity(value: float) -> void:
	mouse_sensitivity = clampf(value, 0.1, 5.0)
	apply_sensitivity()
	changed.emit()



func apply_sensitivity() -> void:
	for node in get_tree().get_nodes_in_group("player"):
		var property := _find_property(node)
		if property == "":
			continue
		var id := node.get_instance_id()
		if not _base_sensitivity.has(id):
			_base_sensitivity[id] = node.get(property)
		node.set(property, float(_base_sensitivity[id]) * mouse_sensitivity)


func _find_property(node: Node) -> String:
	for info in node.get_property_list():
		if SENSITIVITY_NAMES.has(info.get("name", "")):
			return info.get("name", "")
	return ""


func load_settings() -> void:
	var config := ConfigFile.new()
	if config.load(FILE_PATH) != OK:
		return
	music_track = str(config.get_value("audio", "music_track", music_track))
	if not TRACKS.has(music_track):
		music_track = TRACK_NAMES[0]
	music_volume = clampf(float(config.get_value("audio", "music_volume", music_volume)), 0.0, 1.0)
	forest_volume = clampf(float(config.get_value("audio", "forest_volume", forest_volume)), 0.0, 1.0)
	mouse_sensitivity = clampf(float(config.get_value("input", "mouse_sensitivity", mouse_sensitivity)), 0.1, 5.0)


func save_settings() -> void:
	var config := ConfigFile.new()
	config.set_value("audio", "music_track", music_track)
	config.set_value("audio", "music_volume", music_volume)
	config.set_value("audio", "forest_volume", forest_volume)
	config.set_value("input", "mouse_sensitivity", mouse_sensitivity)
	config.save(FILE_PATH)
