extends Control

## Settings: Master / Music / SFX volume, fullscreen, and a controls list.
## Values are saved by the GameStats autoload.

const FONT := preload("res://sprite/font/VCR_OSD_MONO_1.001.ttf")

@onready var button_click_sound = $ButtonClickSound

func _ready() -> void:
	# The old single VOLUME slider is replaced by the rows built below.
	$VolumeSlider.hide()
	$Label3.hide()

	var box := VBoxContainer.new()
	box.position = Vector2(120, 170)
	box.add_theme_constant_override("separation", 26)
	add_child(box)
	box.add_child(GameStats.make_volume_row("Master", "MASTER", 60, 420))
	box.add_child(GameStats.make_volume_row("Music", "MUSIC", 60, 420))
	box.add_child(GameStats.make_volume_row("SFX", "SFX", 60, 420))

	var fullscreen := CheckButton.new()
	fullscreen.text = "FULLSCREEN (F11)"
	fullscreen.add_theme_font_override("font", FONT)
	fullscreen.add_theme_font_size_override("font_size", 56)
	fullscreen.button_pressed = GameStats.fullscreen
	fullscreen.toggled.connect(func(on: bool): GameStats.set_fullscreen(on))
	box.add_child(fullscreen)

	var controls := Label.new()
	controls.text = "SPACE / SHIFT - DASH\nRIGHT CLICK - FIRE SKILL\nESC - PAUSE"
	controls.add_theme_font_override("font", FONT)
	controls.add_theme_font_size_override("font_size", 46)
	controls.position = Vector2(1040, 800)
	add_child(controls)

	$BacktoMenuButton.pressed.connect(_on_backmenu_pressed)
	$BacktoMenuButton.mouse_entered.connect(_on_button_hover.bind($BacktoMenuButton, 1.1))
	$BacktoMenuButton.mouse_exited.connect(_on_button_hover.bind($BacktoMenuButton, 1.0))

func _on_button_hover(button, scale_factor):
	button.pivot_offset = button.size / 2  # grow from the centre, not the top-left corner
	var tween = create_tween()
	tween.tween_property(button, "scale", Vector2(scale_factor, scale_factor), 0.2).set_trans(Tween.TRANS_LINEAR).set_ease(Tween.EASE_OUT)

func _on_backmenu_pressed():
	button_click_sound.play()
	await get_tree().create_timer(0.25).timeout
	Transition.change_scene("res://InGame/main_menu.tscn")
