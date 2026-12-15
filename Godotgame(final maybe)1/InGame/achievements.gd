extends Control

## Achievements: 12 badges (GameStats.ACHIEVEMENTS). Unlocked ones are bright
## with their icon; locked ones are grey with a padlock and say how to get them.

const MAIN_MENU := "res://InGame/main_menu.tscn"

@onready var button_click_sound = $ButtonClickSound
var _leaving := false

func _ready():
	Jukebox.play("menu")
	var got := 0
	for id in GameStats.ACHIEVEMENTS:
		if GameStats.has_achievement(id):
			got += 1
	var title := UiStyle.label("ACHIEVEMENTS", 100, UiStyle.GOLD)
	title.add_theme_constant_override("outline_size", 14)
	title.position = Vector2(0, 30)
	title.size = Vector2(1920, 120)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(title)
	var count := UiStyle.label("%d / %d UNLOCKED      TOTAL KILLS %d      ELITES %d" % [got, GameStats.ACHIEVEMENTS.size(), GameStats.total_kills, GameStats.elite_kills], 32, UiStyle.MUTED)
	count.position = Vector2(0, 150)
	count.size = Vector2(1920, 40)
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(count)

	var ids: Array = GameStats.ACHIEVEMENTS.keys()
	var cols := 4
	var card := Vector2(420, 210)
	var gap := Vector2(26, 24)
	var x0 := (1920.0 - cols * card.x - (cols - 1) * gap.x) / 2.0
	for i in ids.size():
		var pos := Vector2(x0 + (i % cols) * (card.x + gap.x), 215 + (i / cols) * (card.y + gap.y))
		_badge(ids[i], pos, card)

	var back := UiStyle.button("<  BACK", 52)
	back.position = Vector2(60, 950)
	back.custom_minimum_size = Vector2(300, 90)
	back.pressed.connect(_back)
	add_child(back)

func _badge(id: String, pos: Vector2, size: Vector2) -> void:
	var info: Array = GameStats.ACHIEVEMENTS[id]
	var have := GameStats.has_achievement(id)
	var panel := Panel.new()
	panel.position = pos
	panel.size = size
	panel.add_theme_stylebox_override("panel", UiStyle.box(UiStyle.CARD_BG, UiStyle.GOLD if have else Color(0.3, 0.3, 0.35), 4, 14))
	add_child(panel)
	var icon := TextureRect.new()
	icon.texture = PixelArt.icon(info[2] if have else "lock")
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.stretch_mode = TextureRect.STRETCH_SCALE
	icon.size = Vector2(96, 96)
	icon.position = Vector2(22, (size.y - 96) / 2)
	icon.modulate = Color.WHITE if have else Color(0.6, 0.6, 0.65)
	panel.add_child(icon)
	var name_label := UiStyle.label(info[0], 34, UiStyle.GOLD if have else Color(0.6, 0.6, 0.65))
	name_label.position = Vector2(135, 40)
	name_label.size = Vector2(size.x - 150, 44)
	panel.add_child(name_label)
	var desc := UiStyle.label(info[1], 26, UiStyle.TEXT if have else UiStyle.MUTED)
	desc.position = Vector2(135, 92)
	desc.size = Vector2(size.x - 150, 90)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(desc)

func _unhandled_input(event):
	if event.is_action_pressed("pause"):
		_back()

func _back() -> void:
	if _leaving:
		return
	_leaving = true
	button_click_sound.play()
	await get_tree().create_timer(0.25).timeout
	Transition.change_scene(MAIN_MENU)
