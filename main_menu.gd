extends Control

const GAME_SCENE := "res://scenes/main.tscn"
const SETTINGS_MENU_SCRIPTS := [
	"res://settings_menu.gd",
	"res://scenes/settings_menu.gd",
	"res://scripts/UI/settings_menu.gd",
]

var _music: AudioStreamPlayer
var _settings_menu: Control
var _play_button: Button


func _ready() -> void:
	_play_button = find_child("Play", true, false) as Button
	var settings_button := find_child("Settings", true, false) as Button
	var quit_button := find_child("Quit", true, false) as Button
	if _play_button != null:
		_play_button.pressed.connect(_on_play)
		_play_button.grab_focus()
	if settings_button != null:
		settings_button.pressed.connect(_on_settings)
	if quit_button != null:
		quit_button.pressed.connect(_on_quit)
	_make_settings_menu()
	_start_music()
	_fade_in()


func _make_settings_menu() -> void:
	var script: Script = null
	for path in SETTINGS_MENU_SCRIPTS:
		if ResourceLoader.exists(path):
			script = load(path)
			print("Settings menu script: ", path)
			break
	if script == null:
		print("Settings menu script not found. Put settings_menu.gd in the project root.")
		return
	_settings_menu = script.new()
	_settings_menu.name = "SettingsMenu"
	add_child(_settings_menu)
	_settings_menu.connect("closed", _on_settings_closed)


func _fade_in() -> void:
	modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 1.0, 0.6).set_trans(Tween.TRANS_SINE)


func _start_music() -> void:
	var path := Settings.track_path()
	if path == "" or not ResourceLoader.exists(path):
		return
	_music = AudioStreamPlayer.new()
	_music.stream = load(path)
	_music.stream.set("loop", true)
	_music.volume_db = Settings.music_db()
	add_child(_music)
	_music.play()


func _on_settings_changed() -> void:
	if _music == null:
		_start_music()
		return
	_music.volume_db = Settings.music_db()
	var path := Settings.track_path()
	if path == "":
		_music.stop()
		return
	if _music.stream == null or _music.stream.resource_path != path:
		_music.stop()
		if ResourceLoader.exists(path):
			_music.stream = load(path)
			_music.stream.set("loop", true)
			_music.play()


func _on_play() -> void:
	if _music != null:
		_music.stop()
	get_tree().change_scene_to_file(GAME_SCENE)


func _on_settings() -> void:
	if _settings_menu != null:
		_settings_menu.call("open")


func _on_settings_closed() -> void:
	if _play_button != null:
		_play_button.grab_focus()


func _on_quit() -> void:
	get_tree().quit()
