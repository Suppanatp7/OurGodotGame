extends Control

@onready var button_click_sound = $ButtonClickSound
@onready var story1 = $story1 
@onready var story2 = $story2
@onready var story3 = $story3
@onready var StartButton = $StartButton 

const FONT := preload("res://sprite/font/VCR_OSD_MONO_1.001.ttf")
const DIFF_COLORS := [Color(0.45, 0.9, 0.45), Color(0.95, 0.85, 0.3), Color(1.0, 0.35, 0.3)]
const DIFF_HINTS := ["Weaker enemies (score x0.75)", "The intended challenge", "Tougher, faster enemies (score x1.5)"]

var _diff_row: HBoxContainer
var _diff_buttons: Array[Button] = []
var _diff_hint: Label

func _ready():
	story1.modulate.a = 0
	story2.modulate.a = 0
	story3.modulate.a = 0
	StartButton.modulate.a = 0  
	_build_difficulty()

	var tween = create_tween()
	tween.tween_property(story1, "modulate:a", 1.0, 2.0).set_trans(Tween.TRANS_LINEAR).set_ease(Tween.EASE_OUT)
	tween.tween_property(story2, "modulate:a", 1.0, 1.5).set_trans(Tween.TRANS_LINEAR).set_ease(Tween.EASE_OUT)
	tween.tween_property(story3, "modulate:a", 1.0, 2.0).set_trans(Tween.TRANS_LINEAR).set_ease(Tween.EASE_OUT)
	tween.tween_property(_diff_row, "modulate:a", 1.0, 0.6)
	tween.parallel().tween_property(_diff_hint, "modulate:a", 1.0, 0.6)
	tween.tween_property(StartButton, "modulate:a", 1.0, 1.0).set_trans(Tween.TRANS_LINEAR).set_ease(Tween.EASE_OUT)

	StartButton.pressed.connect(_on_backmenu_pressed)
	StartButton.mouse_entered.connect(_on_button_hover.bind(StartButton, 1.1))
	StartButton.mouse_exited.connect(_on_button_hover.bind(StartButton, 1.0))

## EASY / NORMAL / HARD selector above the START button (saved in GameStats).
func _build_difficulty() -> void:
	_diff_row = HBoxContainer.new()
	_diff_row.add_theme_constant_override("separation", 40)
	_diff_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_diff_row.position = Vector2(0, 730)
	_diff_row.size = Vector2(1920, 90)
	_diff_row.modulate.a = 0
	add_child(_diff_row)
	for i in 3:
		var b := Button.new()
		b.text = GameStats.DIFFICULTY_NAMES[i]
		b.custom_minimum_size = Vector2(300, 80)
		b.add_theme_font_override("font", FONT)
		b.add_theme_font_size_override("font_size", 50)
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(_set_difficulty.bind(i))
		_diff_row.add_child(b)
		_diff_buttons.append(b)
	_diff_hint = Label.new()
	_diff_hint.add_theme_font_override("font", FONT)
	_diff_hint.add_theme_font_size_override("font_size", 34)
	_diff_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_diff_hint.position = Vector2(0, 830)
	_diff_hint.size = Vector2(1920, 50)
	_diff_hint.modulate.a = 0
	add_child(_diff_hint)
	_refresh_difficulty()

func _set_difficulty(value: int) -> void:
	button_click_sound.play()
	GameStats.set_difficulty(value)
	_refresh_difficulty()

func _refresh_difficulty() -> void:
	for i in 3:
		var selected := i == GameStats.difficulty
		var box := StyleBoxFlat.new()
		box.bg_color = Color(DIFF_COLORS[i], 0.25) if selected else Color(0.08, 0.08, 0.1, 0.8)
		box.border_color = DIFF_COLORS[i] if selected else Color(0.3, 0.3, 0.35)
		box.set_border_width_all(5)
		box.set_corner_radius_all(10)
		for state in ["normal", "hover", "pressed"]:
			_diff_buttons[i].add_theme_stylebox_override(state, box)
		_diff_buttons[i].add_theme_color_override("font_color", DIFF_COLORS[i] if selected else Color(0.7, 0.7, 0.75))
		_diff_buttons[i].add_theme_color_override("font_hover_color", DIFF_COLORS[i])
	_diff_hint.text = DIFF_HINTS[GameStats.difficulty]
	_diff_hint.add_theme_color_override("font_color", DIFF_COLORS[GameStats.difficulty])

func _on_button_hover(button, scale_factor):
	button.pivot_offset = button.size / 2  # grow from the centre, not the top-left corner
	var tween = create_tween()
	tween.tween_property(button, "scale", Vector2(scale_factor, scale_factor), 0.2).set_trans(Tween.TRANS_LINEAR).set_ease(Tween.EASE_OUT)    

func _on_backmenu_pressed():
	button_click_sound.play()
	await get_tree().create_timer(0.25).timeout
	Transition.change_scene("res://InGame/GameScene.tscn")
