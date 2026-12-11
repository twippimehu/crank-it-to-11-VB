extends Control

const GAME_SCENE := "res://scenes/main.tscn"
const SETTINGS_MENU_SCRIPTS := [
	"res://settings_menu.gd",
	"res://scenes/settings_menu.gd",
	"res://scripts/UI/settings_menu.gd",
]
const BACKGROUNDS := [
	"res://menuyay.png",
	"res://scenes/menu_background.png",
	"res://assets/menu_background.png",
	"res://textures/menu_background.png",
]

var _music: AudioStreamPlayer
var _settings_menu: Control
var _column: VBoxContainer
var _play_button: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()
	_make_settings_menu()
	_start_music()
	_fade_in()


func _build() -> void:
	var backdrop := ColorRect.new()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.04, 0.05, 0.07)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)
	


	var background := TextureRect.new()
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var texture := _load_background()
	if texture != null:
		background.texture = texture
		print("Menu background size: ", texture.get_size())
	add_child(background)
	
	var shade := ColorRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.02, 0.03, 0.05, 0.25)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 96)
	margin.add_theme_constant_override("margin_top", 60)
	margin.add_theme_constant_override("margin_bottom", 60)
	margin.add_theme_constant_override("margin_right", 340)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(margin)

	_column = VBoxContainer.new()
	_column.alignment = BoxContainer.ALIGNMENT_CENTER
	_column.add_theme_constant_override("separation", 10)
	margin.add_child(_column)

	var title := Label.new()
	title.text = "JACK THE PILOT"
	title.add_theme_font_size_override("font_size", 62)
	title.add_theme_color_override("font_color", Color(0.94, 0.90, 0.81))
	title.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.03))
	title.add_theme_constant_override("outline_size", 12)
	title.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_column.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "_"
	subtitle.add_theme_font_size_override("font_size", 18)
	subtitle.add_theme_color_override("font_color", Color(0.78, 0.63, 0.34))
	subtitle.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.03))
	subtitle.add_theme_constant_override("outline_size", 8)
	subtitle.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_column.add_child(subtitle)

	_add_gap(44)

	_play_button = _add_button("Play", _on_play)
	_add_button("Settings", _on_settings)
	_add_button("Quit", _on_quit)

	_add_gap(40)

	var hint := Label.new()
	hint.text = "also try minecraft"
	hint.add_theme_font_size_override("font_size", 15)
	hint.add_theme_color_override("font_color", Color(0.72, 0.74, 0.74))
	hint.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.03))
	hint.add_theme_constant_override("outline_size", 6)
	hint.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_column.add_child(hint)


func _load_background() -> Texture2D:
	for path in BACKGROUNDS:
		if ResourceLoader.exists(path):
			var res := load(path)
			if res is Texture2D:
				return res
		var abs_path := ProjectSettings.globalize_path(path)
		if FileAccess.file_exists(abs_path):
			var image := Image.load_from_file(abs_path)
			if image != null and not image.is_empty():
				return ImageTexture.create_from_image(image)
	print("Menu background not found. Looked for: ", ProjectSettings.globalize_path(BACKGROUNDS[0]))
	return null


func _add_gap(height: int) -> void:
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, height)
	_column.add_child(gap)


func _add_button(text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(320, 52)
	button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	button.add_theme_font_size_override("font_size", 22)
	_style_button(button)
	button.pressed.connect(action)
	_column.add_child(button)
	return button


func _style_button(button: Button) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.05, 0.06, 0.07, 0.72)
	normal.border_color = Color(0.62, 0.52, 0.30, 0.55)
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(4)
	normal.set_content_margin_all(12)

	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.14, 0.15, 0.16, 0.9)
	hover.border_color = Color(0.90, 0.73, 0.40, 0.95)

	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(0.03, 0.04, 0.04, 0.95)

	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("focus", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_color_override("font_color", Color(0.88, 0.87, 0.82))
	button.add_theme_color_override("font_hover_color", Color(1.0, 0.93, 0.78))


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
