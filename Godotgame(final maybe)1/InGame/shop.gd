extends Control

## Soul Shop: spend souls (earned at the end of every run) on small permanent
## bonuses. The items are defined in GameStats.SHOP and applied to the player
## at the start of every level (GameStats.apply_shop_bonuses).

const MAIN_MENU := "res://InGame/main_menu.tscn"
const SOUL_COLOR := Color(0.55, 0.9, 1.0)

@onready var button_click_sound = $ButtonClickSound
var _souls_label: Label
var _cards := {}
var _leaving := false

func _ready():
	Jukebox.play("menu")
	var title := UiStyle.label("SOUL SHOP", 110, UiStyle.GOLD)
	title.add_theme_constant_override("outline_size", 14)
	title.position = Vector2(0, 40)
	title.size = Vector2(1920, 130)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(title)
	var sub := UiStyle.label("Souls are earned at the end of every run. Upgrades last forever.", 30, UiStyle.MUTED)
	sub.position = Vector2(0, 170)
	sub.size = Vector2(1920, 40)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(sub)
	_souls_label = UiStyle.label("", 56, SOUL_COLOR)
	_souls_label.position = Vector2(0, 225)
	_souls_label.size = Vector2(1920, 70)
	_souls_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_souls_label)

	var ids: Array = GameStats.SHOP.keys()
	var card_w := 330.0
	var gap := 32.0
	var x0 := (1920.0 - ids.size() * card_w - (ids.size() - 1) * gap) / 2.0
	for i in ids.size():
		_build_card(ids[i], Vector2(x0 + i * (card_w + gap), 330), Vector2(card_w, 540))

	var back := UiStyle.button("<  BACK", 52)
	back.position = Vector2(60, 950)
	back.custom_minimum_size = Vector2(300, 90)
	back.pressed.connect(_back)
	add_child(back)
	_refresh()

func _build_card(id: String, pos: Vector2, size: Vector2) -> void:
	var info: Array = GameStats.SHOP[id]
	var panel := Panel.new()
	panel.position = pos
	panel.size = size
	panel.add_theme_stylebox_override("panel", UiStyle.box(UiStyle.CARD_BG, Color(0.35, 0.35, 0.42), 4, 14))
	add_child(panel)
	var icon := TextureRect.new()
	icon.texture = PixelArt.icon(info[4])
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.stretch_mode = TextureRect.STRETCH_SCALE
	icon.size = Vector2(128, 128)
	icon.position = Vector2((size.x - 128) / 2, 30)
	panel.add_child(icon)
	var name_label := UiStyle.label(info[0], 40, UiStyle.TEXT)
	name_label.position = Vector2(0, 175)
	name_label.size = Vector2(size.x, 50)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel.add_child(name_label)
	var desc := UiStyle.label(info[1] + "\nper level", 28, UiStyle.MUTED)
	desc.position = Vector2(10, 230)
	desc.size = Vector2(size.x - 20, 80)
	desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(desc)
	var pips := HBoxContainer.new()
	pips.alignment = BoxContainer.ALIGNMENT_CENTER
	pips.add_theme_constant_override("separation", 10)
	pips.position = Vector2(0, 330)
	pips.size = Vector2(size.x, 30)
	panel.add_child(pips)
	for k in int(info[2]):
		var pip := ColorRect.new()
		pip.custom_minimum_size = Vector2(36, 18)
		pips.add_child(pip)
	var buy := UiStyle.button("BUY", 40, SOUL_COLOR)
	buy.custom_minimum_size = Vector2(size.x - 60, 84)
	buy.position = Vector2(30, 420)
	buy.pressed.connect(_buy.bind(id))
	panel.add_child(buy)
	_cards[id] = {"panel": panel, "pips": pips, "buy": buy}

func _refresh() -> void:
	_souls_label.text = "SOULS: %d" % GameStats.souls
	for id in _cards:
		var card: Dictionary = _cards[id]
		var level := GameStats.shop_level(id)
		var max_level: int = GameStats.SHOP[id][2]
		var pips: Array = card["pips"].get_children()
		for k in pips.size():
			(pips[k] as ColorRect).color = SOUL_COLOR if k < level else Color(0.22, 0.22, 0.28)
		var buy: Button = card["buy"]
		if level >= max_level:
			buy.text = "MAXED"
			buy.disabled = true
		else:
			buy.text = "BUY  %d" % GameStats.shop_cost(id)
			buy.disabled = GameStats.souls < GameStats.shop_cost(id)
		buy.modulate = Color(1, 1, 1, 0.45) if buy.disabled else Color.WHITE

func _buy(id: String) -> void:
	if GameStats.buy(id):
		button_click_sound.play()
		Sfx.play(self, "upgrade", -4.0, 1.0, 0.0)
		var panel: Panel = _cards[id]["panel"]
		panel.pivot_offset = panel.size / 2
		var pop := panel.create_tween()
		pop.tween_property(panel, "scale", Vector2(1.06, 1.06), 0.08)
		pop.tween_property(panel, "scale", Vector2.ONE, 0.15)
	_refresh()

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
