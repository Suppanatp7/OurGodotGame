extends Control

@onready var button_click_sound = $ButtonClickSound  # Reference to the button sound
@onready var gameclear_text = $gameclear  # Reference to the text
@onready var back_menu_button = $BacktoMenuButton  # Reference to the button

func _ready():
	Jukebox.stop(1.5)   # this screen plays its own jingle
	gameclear_text.modulate.a = 0
	back_menu_button.modulate.a = 0
	var retry_button = _make_retry_button("PLAY AGAIN")  

	var tween = create_tween()
	tween.tween_property(gameclear_text, "modulate:a", 1.0, 3.0).set_trans(Tween.TRANS_LINEAR).set_ease(Tween.EASE_OUT)
	tween.tween_property(back_menu_button, "modulate:a", 1.0, 1.0).set_trans(Tween.TRANS_LINEAR).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(retry_button, "modulate:a", 1.0, 1.0)

	var summary := GameStats.add_summary_label(self, 620)
	if summary:
		summary.modulate.a = 0.0
		tween.tween_property(summary, "modulate:a", 1.0, 0.8)

	back_menu_button.pressed.connect(_on_backmenu_pressed)
	back_menu_button.mouse_entered.connect(_on_button_hover.bind(back_menu_button, 1.1))
	back_menu_button.mouse_exited.connect(_on_button_hover.bind(back_menu_button, 1.0))

# Same style as BACK TO MENU, mirrored to the bottom-right corner; restarts the level.
func _make_retry_button(label: String) -> Button:
	var retry_button: Button = back_menu_button.duplicate()
	retry_button.name = "RetryButton"
	retry_button.text = label
	add_child(retry_button)
	retry_button.position.x = 1920.0 - retry_button.size.x - back_menu_button.position.x
	retry_button.pressed.connect(_on_retry_pressed)
	retry_button.mouse_entered.connect(_on_button_hover.bind(retry_button, 1.1))
	retry_button.mouse_exited.connect(_on_button_hover.bind(retry_button, 1.0))
	return retry_button

func _on_retry_pressed():
	button_click_sound.play()
	await get_tree().create_timer(0.25).timeout
	Transition.change_scene("res://InGame/GameScene.tscn")

func _on_button_hover(button, scale_factor):
	button.pivot_offset = button.size / 2  # grow from the centre, not the top-left corner
	var tween = create_tween()
	tween.tween_property(button, "scale", Vector2(scale_factor, scale_factor), 0.2).set_trans(Tween.TRANS_LINEAR).set_ease(Tween.EASE_OUT)    

func _on_backmenu_pressed():
	button_click_sound.play()
	await get_tree().create_timer(0.25).timeout
	Transition.change_scene("res://InGame/main_menu.tscn")
