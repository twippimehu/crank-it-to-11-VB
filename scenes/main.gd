extends Node3D

@export var player: Player
@export var world_environment: WorldEnvironment
@export var crank_display: CrankDisplay

@export_group("Sound")
@export var music_path := "res://music/night_theme.ogg"
@export var music_db := -12.0
@export var ambience_path := "res://music/forest_ambience.mp3"
@export var ambience_db := -18.0

@export_group("Dark")
@export var start_darkness := 0.55
@export var fog_on_camera := true
@export var crash_fire := true

@export_group("Fog")
@export var fog_density := 0.008

@export_group("Harder every hour")
@export var fog_at_last_hour := 0.040
@export var music_db_at_last_hour := -6.0
@export var pitch_at_last_hour := 0.86
@export var ambience_db_at_last_hour := -8.0
@export var light_at_last_hour := 0.22
@export var ambient_at_last_hour := 0.10
@export var background_at_last_hour := 0.16

var _music: AudioStreamPlayer
var _ambience: AudioStreamPlayer
var _music_offset_db := 0.0
var _forest_offset_db := 0.0
var _lights: Array[DirectionalLight3D] = []
var _light_energy: PackedFloat32Array = PackedFloat32Array()
var _ambient_energy := 0.7
var _background_energy := 1.0

func _ready() -> void:
	var env := world_environment.environment
	env.fog_enabled = true
	env.fog_density = fog_density
	_ambient_energy = env.ambient_light_energy
	_background_energy = env.background_energy_multiplier
	_collect_lights()
	_apply_darkness()
	_add_crash_site()
	
	_music_offset_db = Settings.music_offset_db()
	_forest_offset_db = Settings.forest_offset_db()
	if Settings.track_path() != "":
		music_path = Settings.track_path()
	Settings.apply_sensitivity()

	crank_display.set_level(1, false)

	_music = _play_loop(music_path, music_db + _music_offset_db)
	_ambience = _play_loop(ambience_path, ambience_db + _forest_offset_db)

	crank_display.hour_changed.connect(_on_hour_changed)

func _apply_darkness() -> void:
	var env := world_environment.environment
	_ambient_energy *= start_darkness
	env.ambient_light_energy = _ambient_energy
	_background_energy *= start_darkness
	env.background_energy_multiplier = _background_energy
	for i in _lights.size():
		_light_energy[i] *= start_darkness
		if is_instance_valid(_lights[i]):
			_lights[i].light_energy = _light_energy[i]
	var cam_env := _camera_environment()
	if cam_env == null:
		return
	cam_env.background_energy_multiplier = cam_env.background_energy_multiplier * start_darkness
	if fog_on_camera:
		cam_env.fog_enabled = true
		cam_env.fog_density = fog_density


func _camera_environment() -> Environment:
	var camera := get_viewport().get_camera_3d()
	if camera == null or camera.environment == null:
		return null
	return camera.environment


func _ramp_camera_fog(t: float) -> void:
	if not fog_on_camera:
		return
	var cam_env := _camera_environment()
	if cam_env == null:
		return
	cam_env.fog_enabled = true
	cam_env.fog_density = lerpf(fog_density, fog_at_last_hour, t)


func _add_crash_site() -> void:
	var helicopter := _find_helicopter(self)
	if helicopter == null:
		push_warning("No helicopter found. The crash site stays plain.")
		return
	var script := load("res://scripts/scene/crash_site.gd")
	if script == null:
		push_warning("Crash site script not found at res://scripts/scene/crash_site.gd")
		return
	var site: Node3D = script.new()
	site.name = "CrashSite"
	site.set("fire_on", crash_fire)
	add_child(site)
	site.global_position = helicopter.global_position
	site.global_rotation = Vector3(0, helicopter.global_rotation.y, 0)


func _find_helicopter(node: Node) -> Node3D:
	for child in node.get_children():
		if "rotor_repaired" in child:
			return child as Node3D
		var found := _find_helicopter(child)
		if found != null:
			return found
	return null

func _play_loop(path: String, volume_db: float) -> AudioStreamPlayer:
	if not ResourceLoader.exists(path):
		return null
	var stream: AudioStream = load(path)
	if stream == null:
		return null
	stream.set("loop", true)
	var audio := AudioStreamPlayer.new()
	audio.stream = stream
	audio.volume_db = volume_db
	add_child(audio)
	audio.play()
	return audio

func _collect_lights() -> void:
	for node in find_children("*", "DirectionalLight3D", true, false):
		var light := node as DirectionalLight3D
		if light == null:
			continue
		_lights.append(light)
		_light_energy.append(light.light_energy)

func _on_hour_changed(hour: int) -> void:
	var nights := maxi(crank_display.last_hour - 1, 1)
	var t := clampf(float(hour - 1) / float(nights), 0.0, 1.0)
	var env := world_environment.environment
	env.fog_density = lerpf(fog_density, fog_at_last_hour, t)
	env.ambient_light_energy = lerpf(_ambient_energy, ambient_at_last_hour, t)
	env.background_energy_multiplier = lerpf(_background_energy, background_at_last_hour, t)
	_ramp_camera_fog(t)
	for i in _lights.size():
		if is_instance_valid(_lights[i]):
			_lights[i].light_energy = lerpf(_light_energy[i], light_at_last_hour, t)
	if _music != null:
		_music.volume_db = lerpf(music_db, music_db_at_last_hour, t) + _music_offset_db
		_music.pitch_scale = lerpf(1.0, pitch_at_last_hour, t)
	if _ambience != null:
		_ambience.volume_db = lerpf(ambience_db, ambience_db_at_last_hour, t) + _forest_offset_db
