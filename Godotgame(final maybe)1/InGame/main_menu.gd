extends Control
@onready var button_click_sound = $ButtonClickSound

const FONT := preload("res://sprite/font/VCR_OSD_MONO_1.001.ttf")

func _ready():
	if OS.has_feature("web"):
		$ExitButton.hide()  # quitting does nothing in a browser tab
	if GameStats.best_score > 0:
		var best := Label.new()
		best.text = "BEST SCORE %d" % GameStats.best_score
		if GameStats.best_clear_time > 0.0:
			best.text += "   FASTEST CLEAR %s" % GameStats.format_time(GameStats.best_clear_time)
		best.add_theme_font_override("font", FONT)
		best.add_theme_font_size_override("font_size", 44)
		best.add_theme_color_override("font_color", Color(1, 0.85, 0.3))
		best.add_theme_color_override("font_outline_color", Color.BLACK)
		best.add_theme_constant_override("outline_size", 8)
		best.position = Vector2(1095, 880)
		add_child(best)
	$StartButton.pressed.connect(_on_start_pressed)
	$ExitButton.pressed.connect(_on_exit_pressed)
	$SettingButton.pressed.connect(_on_setting_pressed)

	# Connect hover animations
	$StartButton.mouse_entered.connect(_on_button_hover.bind($StartButton, 1.1))
	$StartButton.mouse_exited.connect(_on_button_hover.bind($StartButton, 1.0))
	$ExitButton.mouse_entered.connect(_on_button_hover.bind($ExitButton, 1.1))
	$ExitButton.mouse_exited.connect(_on_button_hover.bind($ExitButton, 1.0))
	$SettingButton.mouse_entered.connect(_on_button_hover.bind($SettingButton, 1.1))
	$SettingButton.mouse_exited.connect(_on_button_hover.bind($SettingButton, 1.0))

func _on_button_hover(button, scale_factor):
	button.pivot_offset = button.size / 2  # grow from the centre, not the top-left corner
	var tween = create_tween()
	tween.tween_property(button, "scale", Vector2(scale_factor, scale_factor), 0.2).set_trans(Tween.TRANS_LINEAR).set_ease(Tween.EASE_OUT)

func _on_start_pressed():
	button_click_sound.play()
	await get_tree().create_timer(0.25).timeout 
	Transition.change_scene("res://InGame/before_game_scene.tscn")

func _on_setting_pressed():
	button_click_sound.play()
	await get_tree().create_timer(0.25).timeout
	Transition.change_scene("res://InGame/setting.tscn")

func _on_exit_pressed():
	button_click_sound.play()
	await get_tree().create_timer(0.25).timeout
	get_tree().quit()
