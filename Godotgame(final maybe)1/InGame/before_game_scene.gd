extends Control

@onready var button_click_sound = $ButtonClickSound
@onready var story1 = $story1 
@onready var story2 = $story2
@onready var story3 = $story3
@onready var StartButton = $StartButton 

func _ready():
	story1.modulate.a = 0
	story2.modulate.a = 0
	story3.modulate.a = 0
	StartButton.modulate.a = 0  

	var tween = create_tween()
	tween.tween_property(story1, "modulate:a", 1.0, 2.0).set_trans(Tween.TRANS_LINEAR).set_ease(Tween.EASE_OUT)
	tween.tween_property(story2, "modulate:a", 1.0, 1.5).set_trans(Tween.TRANS_LINEAR).set_ease(Tween.EASE_OUT)
	tween.tween_property(story3, "modulate:a", 1.0, 2.0).set_trans(Tween.TRANS_LINEAR).set_ease(Tween.EASE_OUT)
	tween.tween_property(StartButton, "modulate:a", 1.0, 1.0).set_trans(Tween.TRANS_LINEAR).set_ease(Tween.EASE_OUT)

	StartButton.pressed.connect(_on_backmenu_pressed)
	StartButton.mouse_entered.connect(_on_button_hover.bind(StartButton, 1.1))
	StartButton.mouse_exited.connect(_on_button_hover.bind(StartButton, 1.0))

func _on_button_hover(button, scale_factor):
	button.pivot_offset = button.size / 2  # grow from the centre, not the top-left corner
	var tween = create_tween()
	tween.tween_property(button, "scale", Vector2(scale_factor, scale_factor), 0.2).set_trans(Tween.TRANS_LINEAR).set_ease(Tween.EASE_OUT)    

func _on_backmenu_pressed():
	button_click_sound.play()
	await get_tree().create_timer(0.4).timeout
	get_tree().change_scene_to_file("res://InGame/GameScene.tscn")
