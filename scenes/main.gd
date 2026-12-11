extends Node3D

@export var player: Player
@export var world_environment: WorldEnvironment
@export var crank_display: CrankDisplay

@export_group("Sound")
@export var music_path := "res://music/night_theme.ogg"
@export var music_db := -12.0
@export var ambience_path := "res://music/forest_ambience.mp3"
@export var ambience_db := -18.0


@export_group("Fog")
@export var fog_density := 0.008    

var _music_offset_db := 0.0
var _forest_offset_db := 0.0

func _ready() -> void:
	var env := world_environment.environment
	env.fog_enabled = true
	env.fog_density = fog_density
	
	# use the choices from the main menu
	_music_offset_db = Settings.music_offset_db()
	_forest_offset_db = Settings.forest_offset_db()
	if Settings.track_path() != "":
		music_path = Settings.track_path()
	Settings.apply_sensitivity()

	crank_display.set_level(1, false)

	_play_loop(music_path, music_db + _music_offset_db)
	_play_loop(ambience_path, ambience_db + _forest_offset_db)

func _play_loop(path: String, volume_db: float) -> void:
	if not ResourceLoader.exists(path):
		return
	var stream: AudioStream = load(path)
	if stream == null:
		return
	stream.set("loop", true)
	var audio := AudioStreamPlayer.new()
	audio.stream = stream
	audio.volume_db = volume_db
	add_child(audio)
	audio.play()
