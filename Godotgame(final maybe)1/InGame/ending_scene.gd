extends Control

## Ending story, told before the results screen. GameStats.ending picks it:
##   win     - the Lich is defeated (then the clear screen)
##   died    - the monsters got you (then the game over screen)
##   timeout - the guard came back (then the time-out screen)
## Same style as the opening: code-drawn animated pictures (StoryArt) and
## typewriter text. Click / Space: finish the line, then next page.

const ENDINGS := {
	"win": {
		"next": "res://InGame/GameClearScene.tscn",
		"title": "THE END", "color": Color(1.0, 0.82, 0.25),
		"sub": "THANK YOU FOR PLAYING LIGHT LONE", "music": "ending",
		"pages": [
			["freed", "Your shadow shatters like black glass. The curse on the dungeon breaks, and the trapped souls drift free."],
			["stairs", "Behind its throne, a stairway climbs toward a pale light. For the first time in years, you smell fresh air."],
			["empty", "Far below, the guard returns from his break... to an empty cell."],
			["dawn", "Dawn breaks over the hills. You are free, and the light goes with you."],
		],
	},
	"died": {
		"next": "res://InGame/game_over_scene.tscn",
		"title": "YOU FELL", "color": Color(1.0, 0.3, 0.25),
		"sub": "THE LIGHT WILL WAIT FOR YOU", "music": "sad",
		"pages": [
			["fallen", "Your light flickers... and goes out. You fall onto the cold stone."],
			["eyes", "In the dark, the monsters gather around the fading sword."],
			["back", "You wake up back in your cell. The lock is new, and the sword is gone... for now."],
		],
	},
	"timeout": {
		"next": "res://InGame/time_out_scene.tscn",
		"title": "CAUGHT", "color": Color(1.0, 0.6, 0.2),
		"sub": "ESCAPE FASTER NEXT TIME", "music": "sad",
		"pages": [
			["returns", "Footsteps echo down the hall. The guard's break is over."],
			["caught", "His lantern finds you before you find the way out."],
			["back", "The cell door slams shut behind you. Maybe tomorrow night..."],
		],
	},
}

var _ending: Dictionary = ENDINGS.get(GameStats.ending, ENDINGS["win"])
var PAGES: Array = _ending["pages"]
const CHARS_PER_SEC := 42.0
const ART_POS := Vector2(480, 40)
const ART_SIZE := Vector2(960, 540)

@onready var button_click_sound = $ButtonClickSound

var _page := -1
var _art: TextureRect
var _frame := 0
var _frame_time := 0.0
var _text: Label
var _typing := false
var _continue: Label
var _dots: Array[ColorRect] = []
var _skip: Button
var _the_end: Label
var _thanks: Label
var _done_button: Button
var _finished := false
var _leaving := false

func _ready():
	Jukebox.play(_ending["music"])
	var frame := Panel.new()
	frame.position = ART_POS - Vector2(10, 10)
	frame.size = ART_SIZE + Vector2(20, 20)
	frame.add_theme_stylebox_override("panel", UiStyle.box(Color(0, 0, 0), (_ending["color"] as Color).darkened(0.45), 5, 6))
	add_child(frame)
	_art = TextureRect.new()
	_art.position = ART_POS
	_art.size = ART_SIZE
	_art.stretch_mode = TextureRect.STRETCH_SCALE
	_art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_art)

	_text = UiStyle.label("", 44, Color(0.92, 0.88, 0.75))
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

	# Final page: THE END over the picture, then a button to the results
	_the_end = UiStyle.label(_ending["title"], 150, _ending["color"])
	_the_end.add_theme_constant_override("outline_size", 16)
	_the_end.position = Vector2(0, 200)
	_the_end.size = Vector2(1920, 200)
	_the_end.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_the_end.modulate.a = 0.0
	add_child(_the_end)
	_thanks = UiStyle.label(_ending["sub"], 36, UiStyle.TEXT)
	_thanks.position = Vector2(0, 760)
	_thanks.size = Vector2(1920, 50)
	_thanks.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_thanks.modulate.a = 0.0
	add_child(_thanks)
	_done_button = UiStyle.button("SEE RESULTS  >", 54)
	_done_button.custom_minimum_size = Vector2(520, 100)
	_done_button.position = Vector2(700, 860)
	_done_button.modulate.a = 0.0
	_done_button.hide()
	_done_button.pressed.connect(_to_results)
	add_child(_done_button)

	_show_page(0)

func _show_page(index: int, instant: bool = false) -> void:
	_page = index
	var page: Array = PAGES[index]
	_frame = 0
	_art.texture = StoryArt.frames(page[0])[0]
	_art.modulate.a = 0.0
	_art.pivot_offset = ART_SIZE / 2
	_art.scale = Vector2(1.04, 1.04)
	var tween := create_tween().set_parallel(true)
	tween.tween_property(_art, "modulate:a", 1.0, 0.6)
	tween.tween_property(_art, "scale", Vector2.ONE, 3.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_text.text = page[1]
	_text.visible_ratio = 1.0 if instant else 0.0
	_typing = not instant
	for i in _dots.size():
		_dots[i].color = UiStyle.GOLD if i == index else Color(0.3, 0.3, 0.35)
	if instant and index == PAGES.size() - 1:
		_finish()

func _process(delta):
	_frame_time += delta
	if _frame_time >= 0.2 and _page >= 0:
		_frame_time = 0.0
		var f: Array = StoryArt.frames(PAGES[_page][0])
		_frame = (_frame + 1) % f.size()
		_art.texture = f[_frame]
	if _typing:
		_text.visible_ratio = minf(1.0, _text.visible_ratio + delta * CHARS_PER_SEC / maxf(_text.text.length(), 1.0))
		if _text.visible_ratio >= 1.0:
			_typing = false
			if _page == PAGES.size() - 1:
				_finish()

func _advance() -> void:
	if _typing:
		_typing = false
		_text.visible_ratio = 1.0
		if _page == PAGES.size() - 1:
			_finish()
	elif _page < PAGES.size() - 1:
		button_click_sound.play()
		_show_page(_page + 1)
	elif _finished:
		_to_results()

## Last page done: THE END fades in over the sunrise.
func _finish() -> void:
	if _finished:
		return
	_finished = true
	_skip.hide()
	_continue.hide()
	for d in _dots:
		d.hide()
	_done_button.show()
	_the_end.pivot_offset = _the_end.size / 2
	_the_end.scale = Vector2(1.2, 1.2)
	var tween := create_tween().set_parallel(true)
	tween.tween_property(_the_end, "modulate:a", 1.0, 1.2).set_delay(0.4)
	tween.tween_property(_the_end, "scale", Vector2.ONE, 1.6).set_delay(0.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(_thanks, "modulate:a", 1.0, 0.8).set_delay(1.4)
	tween.tween_property(_done_button, "modulate:a", 1.0, 0.8).set_delay(1.8)
	Sfx.play(self, "win_sting" if GameStats.ending == "win" else "lose_sting", 0.0, 1.0)

func _unhandled_input(event):
	if _leaving:
		return
	if (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) \
			or (event is InputEventKey and event.pressed and not event.echo and event.physical_keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]):
		_advance()

func _to_results() -> void:
	if _leaving:
		return
	_leaving = true
	button_click_sound.play()
	await get_tree().create_timer(0.25).timeout
	Transition.change_scene(_ending["next"])
