extends Control

## Settings screen, built in code with UiStyle:
##   left card  - Master / Music / SFX volume, fullscreen, difficulty, tutorial
##   right card - controls drawn as key caps
## Everything is saved by the GameStats autoload. Esc also goes back.

const MAIN_MENU := "res://InGame/main_menu.tscn"
const DIFF_COLORS := [Color(0.45, 0.9, 0.45), Color(0.95, 0.85, 0.3), Color(1.0, 0.35, 0.3)]
const CONTROLS := [
	[["W", "A", "S", "D"], "MOVE"],
	[["LEFT CLICK"], "SWORD"],
	[["RIGHT CLICK"], "SHOOT"],
	[["SPACE", "SHIFT"], "DASH"],
	[["Q"], "FIRE RING"],
	[["E"], "LIGHTNING"],
	[["F"], "SHADOW BLINK"],
	[["R"], "RADIANT BURST"],
	[["ESC"], "PAUSE"],
]

@onready var button_click_sound = $ButtonClickSound

var _fullscreen_button: Button
var _diff_buttons: Array[Button] = []
var _tutorial_button: Button
var _leaving := false

func _ready() -> void:
	var title := UiStyle.label("SETTINGS", 110, UiStyle.GOLD)
	title.position = Vector2(0, 50)
	title.size = Vector2(1920, 130)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(title)

	_build_options()
	_build_controls()

	var back := UiStyle.button("<  BACK", 54)
	back.position = Vector2(120, 940)
	back.custom_minimum_size = Vector2(360, 100)
	back.pressed.connect(_on_backmenu_pressed)
	_add_hover(back)
	add_child(back)
	var hint := UiStyle.label("ESC TO GO BACK", 30, UiStyle.MUTED)
	hint.position = Vector2(510, 970)
	add_child(hint)

	# Slide the cards in
	for i in get_child_count():
		var node := get_child(i)
		if node is PanelContainer:
			var target: float = node.position.y
			node.position.y += 60
			node.modulate.a = 0.0
			var tween := node.create_tween().set_parallel(true)
			tween.tween_property(node, "position:y", target, 0.4).set_delay(0.08 * i).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tween.tween_property(node, "modulate:a", 1.0, 0.3).set_delay(0.08 * i)

# ---------------------------------------------------------------- left card
func _build_options() -> void:
	var v := UiStyle.card(self, "AUDIO & DISPLAY", Vector2(120, 210), Vector2(930, 690))
	v.add_theme_constant_override("separation", 22)
	v.add_child(UiStyle.volume_row("Master", "MASTER", 46, 400))
	v.add_child(UiStyle.volume_row("Music", "MUSIC", 46, 400))
	var sfx := UiStyle.volume_row("SFX", "SFX", 46, 400)
	# Play a sample sound when you let go of the SFX slider
	(sfx.get_child(1) as HSlider).drag_ended.connect(func(_changed): button_click_sound.play())
	v.add_child(sfx)

	v.add_child(_spacer(2))
	var fs_row := _row("FULLSCREEN")
	_fullscreen_button = UiStyle.button("", 40)
	_fullscreen_button.custom_minimum_size = Vector2(170, 64)
	_fullscreen_button.pressed.connect(func():
		_click()
		GameStats.set_fullscreen(not GameStats.fullscreen)
		_refresh())
	fs_row.add_child(_fullscreen_button)
	v.add_child(fs_row)

	var diff_row := _row("DIFFICULTY")
	for i in 3:
		var b := UiStyle.button(GameStats.DIFFICULTY_NAMES[i], 34, DIFF_COLORS[i])
		b.custom_minimum_size = Vector2(170, 64)
		b.pressed.connect(func():
			_click()
			GameStats.set_difficulty(i)
			_refresh())
		diff_row.add_child(b)
		_diff_buttons.append(b)
	v.add_child(diff_row)

	var tut_row := _row("TUTORIAL TIPS")
	_tutorial_button = UiStyle.button("", 34)
	_tutorial_button.custom_minimum_size = Vector2(170, 64)
	_tutorial_button.pressed.connect(func():
		_click()
		GameStats.tutorial_done = not GameStats.tutorial_done
		GameStats.save_data()
		_refresh())
	tut_row.add_child(_tutorial_button)
	v.add_child(tut_row)
	_refresh()

func _row(text: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	var l := UiStyle.label(text, 46)
	l.custom_minimum_size.x = 330
	row.add_child(l)
	return row

func _spacer(h: int) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	return c

## Show the current state on the toggle buttons.
func _refresh() -> void:
	var on := GameStats.fullscreen
	_fullscreen_button.text = "ON" if on else "OFF"
	_fullscreen_button.add_theme_color_override("font_color", Color(0.45, 0.95, 0.5) if on else UiStyle.MUTED)
	for i in 3:
		var selected := i == GameStats.difficulty
		var b := _diff_buttons[i]
		b.add_theme_color_override("font_color", DIFF_COLORS[i] if selected else UiStyle.MUTED)
		b.add_theme_stylebox_override("normal", UiStyle.box(Color(DIFF_COLORS[i], 0.22) if selected else Color(0.1, 0.1, 0.14, 0.9),
			DIFF_COLORS[i] if selected else Color(1, 1, 1, 0.18), 4 if selected else 3, 12, 18))
	var tut_on := not GameStats.tutorial_done   # ON = show the tutorial on the next run
	_tutorial_button.text = "ON" if tut_on else "OFF"
	_tutorial_button.add_theme_color_override("font_color", Color(0.45, 0.95, 0.5) if tut_on else UiStyle.MUTED)

# ---------------------------------------------------------------- right card
func _build_controls() -> void:
	var v := UiStyle.card(self, "CONTROLS", Vector2(1110, 210), Vector2(690, 690))
	v.add_theme_constant_override("separation", 24)
	for entry in CONTROLS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var keys := HBoxContainer.new()
		keys.add_theme_constant_override("separation", 8)
		keys.custom_minimum_size.x = 360
		for k in entry[0]:
			keys.add_child(UiStyle.keycap(k, 34))
		row.add_child(keys)
		var l := UiStyle.label(entry[1], 40)
		row.add_child(l)
		v.add_child(row)

# ---------------------------------------------------------------- navigation
func _add_hover(button: Button) -> void:
	button.mouse_entered.connect(_on_button_hover.bind(button, 1.06))
	button.mouse_exited.connect(_on_button_hover.bind(button, 1.0))

func _on_button_hover(button, scale_factor):
	button.pivot_offset = button.size / 2  # grow from the centre, not the top-left corner
	var tween = create_tween()
	tween.tween_property(button, "scale", Vector2(scale_factor, scale_factor), 0.15).set_trans(Tween.TRANS_LINEAR).set_ease(Tween.EASE_OUT)

func _click() -> void:
	button_click_sound.play()

func _unhandled_input(event):
	if event.is_action_pressed("pause"):
		_on_backmenu_pressed()

func _on_backmenu_pressed():
	if _leaving:
		return
	_leaving = true
	button_click_sound.play()
	await get_tree().create_timer(0.25).timeout
	Transition.change_scene(MAIN_MENU)
