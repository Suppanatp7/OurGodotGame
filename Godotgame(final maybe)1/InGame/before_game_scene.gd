extends Control

## Story screen: an illustrated, animated story told page by page
## (code-drawn pictures from StoryArt + typewriter text), then the difficulty
## pick and START. Click / Space / Enter: finish the line, then next page.
## SKIP jumps to the last page.

const FONT := preload("res://sprite/font/VCR_OSD_MONO_1.001.ttf")
const DIFF_COLORS := [Color(0.45, 0.9, 0.45), Color(0.95, 0.85, 0.3), Color(1.0, 0.35, 0.3)]
const DIFF_HINTS := ["Weaker enemies (score x0.75)", "The intended challenge", "Tougher, faster enemies (score x1.5)"]
const PAGES := [
	["cell", "You are a prisoner, locked in an underground dungeon full of danger for anyone who tries to escape."],
	["guard", "Tonight the guard is on his break... and the rusty lock on your cell has finally given way."],
	["hall", "Monsters roam the halls, and the Gate Guardian blocks the only way out."],
	["crypt", "Beyond the gate lie the Lich's crypt and an old throne room, where something waits that looks just like you."],
	["sword", "In the dark you find an old sword, still glowing with light. Take it. Escape."],
]
const CHARS_PER_SEC := 45.0
const ART_POS := Vector2(480, 40)
const ART_SIZE := Vector2(960, 540)

@onready var button_click_sound = $ButtonClickSound
@onready var StartButton = $StartButton

var _page := -1
var _art: TextureRect
var _frame := 0
var _frame_time := 0.0
var _text: Label
var _typing := false
var _continue: Label
var _dots: Array[ColorRect] = []
var _skip: Button
var _final: Control
var _diff_buttons: Array[Button] = []
var _diff_hint: Label
var _leaving := false

func _ready():
	Jukebox.play("story")
	for old in [$story1, $story2, $story3]:
		old.hide()   # replaced by the illustrated pages
	StartButton.hide()

	# Framed picture
	var frame := Panel.new()
	frame.position = ART_POS - Vector2(10, 10)
	frame.size = ART_SIZE + Vector2(20, 20)
	frame.add_theme_stylebox_override("panel", UiStyle.box(Color(0, 0, 0), Color(0.55, 0.45, 0.25), 5, 6))
	add_child(frame)
	_art = TextureRect.new()
	_art.position = ART_POS
	_art.size = ART_SIZE
	_art.stretch_mode = TextureRect.STRETCH_SCALE
	_art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_art)

	_text = UiStyle.label("", 44, Color(0.75, 0.9, 0.88))
	_text.position = Vector2(260, 600)
	_text.size = Vector2(1400, 140)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	add_child(_text)

	_continue = UiStyle.label("CLICK OR PRESS SPACE TO CONTINUE", 30, UiStyle.MUTED)
	_continue.position = Vector2(0, 990)
	_continue.size = Vector2(1920, 40)
	_continue.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_continue)
	var blink := _continue.create_tween().set_loops()
	blink.tween_property(_continue, "modulate:a", 0.3, 0.7)
	blink.tween_property(_continue, "modulate:a", 1.0, 0.7)

	var dots := HBoxContainer.new()
	dots.add_theme_constant_override("separation", 14)
	dots.position = Vector2(960 - (PAGES.size() * 26) / 2.0, 950)
	add_child(dots)
	for i in PAGES.size():
		var d := ColorRect.new()
		d.custom_minimum_size = Vector2(12, 12)
		dots.add_child(d)
		_dots.append(d)

	_skip = UiStyle.button("SKIP  >>", 34)
	_skip.position = Vector2(1650, 40)
	_skip.focus_mode = Control.FOCUS_NONE
	_skip.pressed.connect(func():
		button_click_sound.play()
		_show_page(PAGES.size() - 1, true))
	add_child(_skip)

	_build_final()
	_show_page(0)

# ---------------------------------------------------------------- pages
func _show_page(index: int, instant: bool = false) -> void:
	_page = index
	var page: Array = PAGES[index]
	_frame = 0
	_art.texture = StoryArt.frames(page[0])[0]
	# Fade the picture in with a slow zoom
	_art.modulate.a = 0.0
	_art.pivot_offset = ART_SIZE / 2
	_art.scale = Vector2(1.04, 1.04)
	var tween := create_tween().set_parallel(true)
	tween.tween_property(_art, "modulate:a", 1.0, 0.5)
	tween.tween_property(_art, "scale", Vector2.ONE, 3.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	_text.text = page[1]
	_text.visible_ratio = 1.0 if instant else 0.0
	_typing = not instant
	for i in _dots.size():
		_dots[i].color = UiStyle.GOLD if i == index else Color(0.3, 0.3, 0.35)
	var last := index == PAGES.size() - 1
	_skip.visible = not last
	_continue.visible = not last
	for d in _dots:
		d.visible = not last
	if last and instant:
		_reveal_final()

func _process(delta):
	_frame_time += delta
	if _frame_time >= 0.18 and _page >= 0:
		_frame_time = 0.0
		var f: Array = StoryArt.frames(PAGES[_page][0])
		_frame = (_frame + 1) % f.size()
		_art.texture = f[_frame]
	if _typing:
		var total := maxf(_text.text.length(), 1.0)
		_text.visible_ratio = minf(1.0, _text.visible_ratio + delta * CHARS_PER_SEC / total)
		if _text.visible_ratio >= 1.0:
			_finish_typing()

func _finish_typing() -> void:
	_typing = false
	_text.visible_ratio = 1.0
	if _page == PAGES.size() - 1:
		_reveal_final()

func _advance() -> void:
	if _typing:
		_finish_typing()
	elif _page < PAGES.size() - 1:
		button_click_sound.play()
		_show_page(_page + 1)

func _unhandled_input(event):
	if _leaving:
		return
	var go := false
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		go = true
	elif event is InputEventKey and event.pressed and not event.echo and event.physical_keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
		go = true
	if go:
		if _page == PAGES.size() - 1 and not _typing and event is InputEventKey:
			_on_start_pressed()   # Enter / Space on the last page starts the game
		else:
			_advance()

# ---------------------------------------------------------------- last page
func _build_final() -> void:
	_final = Control.new()
	_final.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_final.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_final.hide()
	add_child(_final)

	# Starting ability: pick 1 of 4 (the others can be found on upgrade cards)
	var picks := HBoxContainer.new()
	picks.add_theme_constant_override("separation", 22)
	picks.alignment = BoxContainer.ALIGNMENT_CENTER
	picks.position = Vector2(0, 688)
	picks.size = Vector2(1920, 80)
	_final.add_child(picks)
	var pick_title := UiStyle.label("START WITH:", 32, UiStyle.GOLD)
	picks.add_child(pick_title)
	for info in START_ABILITIES:
		var b := Button.new()
		b.custom_minimum_size = Vector2(300, 76)
		b.focus_mode = Control.FOCUS_NONE
		b.text = " %s  %s" % [info[1], info[2]]
		var img: Image = PixelArt.icon(info[3]).get_image()
		img.resize(44, 44, Image.INTERPOLATE_NEAREST)
		b.icon = ImageTexture.create_from_image(img)
		b.expand_icon = false
		b.add_theme_font_override("font", FONT)
		b.add_theme_font_size_override("font_size", 30)
		b.add_theme_constant_override("icon_max_width", 48)
		b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		b.pressed.connect(_set_start_ability.bind(info[0]))
		picks.add_child(b)
		_ability_buttons.append(b)
	_ability_hint = UiStyle.label("", 28)
	_ability_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ability_hint.position = Vector2(0, 772)
	_ability_hint.size = Vector2(1920, 36)
	_final.add_child(_ability_hint)
	_refresh_ability()

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 40)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.position = Vector2(0, 812)
	row.size = Vector2(1920, 66)
	_final.add_child(row)
	for i in 3:
		var b := Button.new()
		b.text = GameStats.DIFFICULTY_NAMES[i]
		b.custom_minimum_size = Vector2(280, 64)
		b.add_theme_font_override("font", FONT)
		b.add_theme_font_size_override("font_size", 40)
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(_set_difficulty.bind(i))
		row.add_child(b)
		_diff_buttons.append(b)
	_diff_hint = UiStyle.label("", 30)
	_diff_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_diff_hint.position = Vector2(0, 882)
	_diff_hint.size = Vector2(1920, 36)
	_final.add_child(_diff_hint)
	_refresh_difficulty()

	StartButton.pressed.connect(_on_start_pressed)
	StartButton.mouse_entered.connect(_on_button_hover.bind(StartButton, 1.1))
	StartButton.mouse_exited.connect(_on_button_hover.bind(StartButton, 1.0))

func _reveal_final() -> void:
	if _final.visible:
		return
	_final.show()
	_final.modulate.a = 0.0
	StartButton.show()
	StartButton.position.y = 930
	StartButton.modulate.a = 0.0
	var tween := create_tween().set_parallel(true)
	tween.tween_property(_final, "modulate:a", 1.0, 0.5)
	tween.tween_property(StartButton, "modulate:a", 1.0, 0.6).set_delay(0.2)

## [id, key, name, icon, description]
const START_ABILITIES := [
	["fire", "Q", "FIRE RING", "inferno", "Q: a fire ring that burns enemies and bullets"],
	["lightning", "E", "LIGHTNING", "storm", "E: lightning that jumps between enemies, stuns"],
	["blink", "F", "BLINK", "blink", "F: teleport through enemies, slashing them"],
	["radiant", "R", "BURST", "radiance", "R: ultimate blast of light, clears bullets"],
]
const ABILITY_COLOR := Color(0.8, 0.55, 1.0)
var _ability_buttons: Array[Button] = []
var _ability_hint: Label

func _set_start_ability(id: String) -> void:
	button_click_sound.play()
	GameStats.start_ability = id
	GameStats.save_data()
	_refresh_ability()

func _refresh_ability() -> void:
	for i in START_ABILITIES.size():
		var info: Array = START_ABILITIES[i]
		var selected: bool = info[0] == GameStats.start_ability
		var b := _ability_buttons[i]
		var box := UiStyle.box(Color(ABILITY_COLOR, 0.22) if selected else Color(0.08, 0.08, 0.1, 0.8),
			ABILITY_COLOR if selected else Color(0.3, 0.3, 0.35), 4, 10)
		for state in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(state, box)
		b.add_theme_color_override("font_color", Color.WHITE if selected else Color(0.65, 0.65, 0.7))
		b.add_theme_color_override("font_hover_color", Color.WHITE)
		b.modulate = Color.WHITE if selected else Color(0.85, 0.85, 0.85)
		if selected:
			_ability_hint.text = info[4] + "   -   the others come from upgrade cards"
			_ability_hint.add_theme_color_override("font_color", ABILITY_COLOR.lightened(0.3))

func _set_difficulty(value: int) -> void:
	button_click_sound.play()
	GameStats.set_difficulty(value)
	_refresh_difficulty()

func _refresh_difficulty() -> void:
	for i in 3:
		var selected := i == GameStats.difficulty
		var b := _diff_buttons[i]
		var box := UiStyle.box(Color(DIFF_COLORS[i], 0.25) if selected else Color(0.08, 0.08, 0.1, 0.8),
			DIFF_COLORS[i] if selected else Color(0.3, 0.3, 0.35), 5, 10)
		for state in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(state, box)
		b.add_theme_color_override("font_color", DIFF_COLORS[i] if selected else Color(0.7, 0.7, 0.75))
		b.add_theme_color_override("font_hover_color", DIFF_COLORS[i])
	_diff_hint.text = DIFF_HINTS[GameStats.difficulty]
	_diff_hint.add_theme_color_override("font_color", DIFF_COLORS[GameStats.difficulty])

func _on_button_hover(button, scale_factor):
	button.pivot_offset = button.size / 2  # grow from the centre, not the top-left corner
	var tween = create_tween()
	tween.tween_property(button, "scale", Vector2(scale_factor, scale_factor), 0.2).set_trans(Tween.TRANS_LINEAR).set_ease(Tween.EASE_OUT)

func _on_start_pressed():
	if _leaving:
		return
	_leaving = true
	button_click_sound.play()
	await get_tree().create_timer(0.25).timeout
	Transition.change_scene("res://InGame/GameScene.tscn")
