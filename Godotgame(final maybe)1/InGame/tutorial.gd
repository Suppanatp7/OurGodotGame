class_name Tutorial extends CanvasLayer

## First-run tutorial: shows one control prompt at a time at the bottom of the
## screen and moves on when the player does it. Shown until finished once
## (GameStats.tutorial_done is saved).

const FONT := preload("res://sprite/font/VCR_OSD_MONO_1.001.ttf")
const STEPS := [
	["WASD", "MOVE", ["move_up", "move_down", "move_left", "move_right"]],
	["LEFT CLICK", "SWORD - HOLD FOR A 3-HIT COMBO", ["attack"]],
	["RIGHT CLICK", "SHOOT AT THE CURSOR", ["shoot"]],
	["SPACE", "DASH THROUGH ENEMIES AND BULLETS", ["dash"]],
	["Q", "FIRE RING - BURNS ENEMIES AND BULLETS", ["fireSkill"]],
	["E", "CHAIN LIGHTNING - STUNS A GROUP", ["ability_e"]],
	["F", "SHADOW BLINK - TELEPORT THROUGH ENEMIES", ["ability_f"]],
	["R", "RADIANT BURST - YOUR ULTIMATE", ["ability_r"]],
]

const ABILITY_OF := {"fireSkill": "fire", "ability_e": "lightning", "ability_f": "blink", "ability_r": "radiant"}

var _step := 0
var _steps: Array = []
var _panel: PanelContainer
var _key: Label
var _text: Label
var _advancing := false

func _ready():
	layer = 6
	var player := get_tree().get_first_node_in_group("player")
	for step in STEPS:
		var ability: String = ABILITY_OF.get(step[2][0], "")
		if ability == "" or (player and player.has_ability(ability)):
			_steps.append(step)
	_panel = PanelContainer.new()
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.05, 0.05, 0.08, 0.85)
	box.border_color = Color(1, 0.85, 0.3)
	box.set_border_width_all(4)
	box.set_corner_radius_all(12)
	box.content_margin_left = 30
	box.content_margin_right = 30
	box.content_margin_top = 14
	box.content_margin_bottom = 14
	_panel.add_theme_stylebox_override("panel", box)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 26)
	_panel.add_child(row)
	_key = _label(52, Color(1, 0.85, 0.3))
	_text = _label(40, Color.WHITE)
	row.add_child(_key)
	row.add_child(_text)
	_show_step()

func _label(size: int, color: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", FONT)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l

func _show_step() -> void:
	_key.text = _steps[_step][0]
	_text.text = _steps[_step][1]
	_panel.reset_size()
	_panel.position = Vector2((1920 - _panel.size.x) / 2, 1080)
	_panel.modulate.a = 0.0
	var tween := create_tween().set_parallel(true)
	tween.tween_property(_panel, "position:y", 880.0, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(_panel, "modulate:a", 1.0, 0.25)

func _unhandled_input(event):
	if _advancing or get_tree().paused:
		return
	for action in _steps[_step][2]:
		if event.is_action_pressed(action):
			_complete_step()
			return

func _complete_step() -> void:
	_advancing = true
	_key.text = "OK!"
	_key.add_theme_color_override("font_color", Color(0.4, 1.0, 0.5))
	var tween := create_tween()
	tween.tween_interval(0.6)
	tween.tween_property(_panel, "modulate:a", 0.0, 0.25)
	tween.tween_callback(func():
		_key.add_theme_color_override("font_color", Color(1, 0.85, 0.3))
		_step += 1
		_advancing = false
		if _step >= _steps.size():
			GameStats.tutorial_done = true
			GameStats.save_data()
			queue_free()
		else:
			_show_step())
