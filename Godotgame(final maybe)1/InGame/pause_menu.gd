class_name PauseMenu extends CanvasLayer

## In-game pause menu (Esc). Added to the game scene by game_scene.gd.
## Also opens automatically when the game window loses focus.

const FONT := preload("res://sprite/font/VCR_OSD_MONO_1.001.ttf")
const CLICK_SOUND := preload("res://sprite/Audio/game-start-6104.mp3")
const GAME_SCENE := "res://InGame/GameScene.tscn"
const MAIN_MENU := "res://InGame/main_menu.tscn"

var is_open := false
var _root: Control
var _resume_button: Button
var _volume: HSlider
var _click: AudioStreamPlayer
var _leaving := false

func _ready():
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	_root.hide()

func _build():
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_root)

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.7)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)

	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 20)
	center.add_child(box)

	var title := Label.new()
	title.text = "PAUSED"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font", FONT)
	title.add_theme_font_size_override("font_size", 150)
	title.add_theme_color_override("font_color", Color(0.92, 0.91, 0.0))
	box.add_child(title)

	_resume_button = _add_button(box, "RESUME", close)
	_add_button(box, "RESTART", _on_restart)

	var volume_row := HBoxContainer.new()
	volume_row.alignment = BoxContainer.ALIGNMENT_CENTER
	volume_row.add_theme_constant_override("separation", 30)
	box.add_child(volume_row)
	var volume_label := Label.new()
	volume_label.text = "VOLUME"
	volume_label.add_theme_font_override("font", FONT)
	volume_label.add_theme_font_size_override("font_size", 50)
	volume_row.add_child(volume_label)
	_volume = HSlider.new()
	_volume.min_value = 0.0
	_volume.max_value = 1.0
	_volume.step = 0.05
	_volume.custom_minimum_size = Vector2(450, 60)
	_volume.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_volume.value_changed.connect(func(v: float): AudioServer.set_bus_volume_db(0, linear_to_db(v)))
	volume_row.add_child(_volume)

	_add_button(box, "QUIT TO MENU", _on_quit)

	_click = AudioStreamPlayer.new()
	_click.stream = CLICK_SOUND
	add_child(_click)

func _add_button(parent: Node, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.flat = true
	button.add_theme_font_override("font", FONT)
	button.add_theme_font_size_override("font_size", 80)
	button.add_theme_color_override("font_color", Color.WHITE)
	button.add_theme_color_override("font_hover_color", Color(0.92, 0.91, 0.0))
	button.add_theme_color_override("font_focus_color", Color(0.92, 0.91, 0.0))
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	button.pressed.connect(action)
	parent.add_child(button)
	return button

func _input(event):
	if _leaving or not event.is_action_pressed("pause"):
		return
	if is_open:
		close()
	else:
		open()
	get_viewport().set_input_as_handled()

func _notification(what):
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and not is_open:
		open()

func _can_open() -> bool:
	if get_tree().paused:  # e.g. the fire-skill freeze or the time-out freeze
		return false
	var game = get_parent()
	return not (game != null and game.get("game_ended"))

func open():
	if is_open or not _can_open():
		return
	is_open = true
	get_tree().paused = true
	_volume.set_value_no_signal(db_to_linear(AudioServer.get_bus_volume_db(0)))
	_root.show()
	Fx.set_crosshair(false)
	_resume_button.grab_focus()

func close():
	if not is_open:
		return
	is_open = false
	_root.hide()
	Fx.set_crosshair(true)
	get_tree().paused = false

func _on_restart():
	_leave(GAME_SCENE)

func _on_quit():
	_leave(MAIN_MENU)

func _leave(scene_path: String) -> void:
	if _leaving:
		return
	_leaving = true
	_click.play()
	await get_tree().create_timer(0.3).timeout
	get_tree().paused = false
	get_tree().change_scene_to_file(scene_path)
