class_name UpgradeMenu extends CanvasLayer

## "Pick 1 of 3" upgrade cards shown between waves. Pauses the game while open.
## The upgrades themselves are applied by Player.apply_upgrade(id).
## Click a card or press 1 / 2 / 3.

signal picked(id: String)

const FONT := preload("res://sprite/font/VCR_OSD_MONO_1.001.ttf")
const CLICK_SOUND := preload("res://sprite/Audio/game-start-6104.mp3")

## id -> [name, description, max level, card colour]
const UPGRADES := {
	"damage":   ["SHARP EDGE",   "+30% damage\n(sword, shots, skills)", 5, Color(0.85, 0.88, 0.95)],
	"firerate": ["QUICK HANDS",  "Swing and shoot\n15% faster",      4, Color(1.0, 0.9, 0.25)],
	"split":    ["SPLIT SHOT",   "Shots split in two\non their first hit", 1, Color(0.5, 0.85, 1.0)],
	"pierce":   ["PIERCING",     "Shots pass through\n+1 enemy",     3, Color(0.95, 0.4, 0.4)],
	"big":      ["HEAVY ROUNDS", "Bigger shots,\n+15% damage",       3, Color(0.45, 0.75, 1.0)],
	"speed":    ["SWIFT BOOTS",  "+12% move speed",                  3, Color(0.8, 0.6, 0.4)],
	"dash":     ["SHADOW STEP",  "Dash cooldown -30%",               2, Color(0.45, 0.9, 1.0)],
	"inferno":  ["INFERNO",      "Fire Ring (Q): -25% cooldown,\n+50% burn damage", 3, Color(1.0, 0.5, 0.15)],
	"sword":    ["SWORD MASTERY", "Sword: +30% damage,\n+15% reach", 3, Color(0.6, 0.95, 1.0)],
	"storm":    ["STORM CALLER", "Lightning (E): +2 jumps,\n-20% cooldown", 2, Color(0.55, 0.8, 1.0)],
	"phantom":  ["PHANTOM STEP", "Shadow Blink (F): -25%\ncooldown, +50% damage", 2, Color(0.75, 0.6, 1.0)],
	"radiance": ["RADIANCE",     "Radiant Burst (R): -25%\ncooldown, +40% damage", 2, Color(1.0, 0.88, 0.5)],
	"vitality": ["VITALITY",     "+100 max HP\nand full heal",       3, Color(0.95, 0.3, 0.35)],
	"vampire":  ["BLOODTHIRST",  "Heal 4 HP per kill",               3, Color(0.75, 0.1, 0.2)],
	"orbit":    ["ORBIT BLADES", "+1 blade circling you",            4, Color(0.75, 0.82, 0.95)],
	# New abilities (the one picked before the run is already owned)
	"unlock_fire":      ["FIRE RING",       "Q: a ring of fire that\nburns enemies and bullets", 1, Color(1.0, 0.5, 0.15)],
	"unlock_lightning": ["CHAIN LIGHTNING", "E: lightning that jumps\nbetween enemies, stuns", 1, Color(0.55, 0.8, 1.0)],
	"unlock_blink":     ["SHADOW BLINK",    "F: teleport through\nenemies, slashing them", 1, Color(0.75, 0.6, 1.0)],
	"unlock_radiant":   ["RADIANT BURST",   "R: ultimate - a blast of\nlight, clears bullets", 1, Color(1.0, 0.88, 0.5)],
}

## Upgrades for an ability only show up once you own that ability.
const REQUIRES := {"inferno": "unlock_fire", "storm": "unlock_lightning", "phantom": "unlock_blink", "radiance": "unlock_radiant"}
const ABILITY_ICON := {"unlock_fire": "inferno", "unlock_lightning": "storm", "unlock_blink": "blink", "unlock_radiant": "radiance"}
const ABILITY_COLOR := Color(0.8, 0.55, 1.0)
## Maxing an ability's upgrade evolves the ability.
const EVOLUTIONS := {
	"inferno": ["METEOR RAIN", "Fire Ring also calls down meteors"],
	"storm": ["THUNDERSTORM", "Chain Lightning strikes twice"],
	"phantom": ["VOID STEP", "Shadow Blink leaves exploding rifts"],
	"radiance": ["SUPERNOVA", "Radiant Burst flares a second time"],
}
## The ultimate can't be found before this wave of level 1.
const RADIANT_MIN_WAVE := 3

var _choices: Array = []
var _cards: Array[Button] = []
var _done := false
var _click: AudioStreamPlayer

## Up to 3 random upgrades that are not maxed yet (ability cards included).
static func roll_choices(levels: Dictionary, count: int = 3, wave: int = 99, level: int = 1) -> Array:
	var pool := []
	for id in UPGRADES:
		if levels.get(id, 0) >= UPGRADES[id][2]:
			continue
		if REQUIRES.has(id) and levels.get(REQUIRES[id], 0) == 0:
			continue
		if id == "unlock_radiant" and level == 1 and wave < RADIANT_MIN_WAVE:
			continue
		pool.append(id)
	pool.shuffle()
	return pool.slice(0, count)

func setup(choices: Array, levels: Dictionary) -> UpgradeMenu:
	_choices = choices
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build(levels)
	return self

func _ready():
	get_tree().paused = true
	Fx.set_crosshair(false)
	_click = AudioStreamPlayer.new()
	_click.stream = CLICK_SOUND
	_click.pitch_scale = 1.3
	add_child(_click)

func _build(levels: Dictionary) -> void:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.0)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	create_tween().tween_property(dim, "color:a", 0.65, 0.25)

	var title := _label("CHOOSE AN UPGRADE", 90, Color(1, 0.85, 0.3))
	title.position = Vector2(0, 110)
	title.size = Vector2(1920, 110)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(title)
	var hint := _label("CLICK A CARD OR PRESS 1 / 2 / 3", 36, Color(0.8, 0.8, 0.85))
	hint.position = Vector2(0, 930)
	hint.size = Vector2(1920, 60)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(hint)

	var card_size := Vector2(460, 600)
	var gap := 60.0
	var total := _choices.size() * card_size.x + (_choices.size() - 1) * gap
	for i in _choices.size():
		var id: String = _choices[i]
		var info: Array = UPGRADES[id]
		var card := Button.new()
		card.size = card_size
		card.pivot_offset = card_size / 2
		var target := Vector2((1920 - total) / 2 + i * (card_size.x + gap), 270)
		card.position = target + Vector2(0, 80)
		card.modulate.a = 0.0
		card.focus_mode = Control.FOCUS_NONE
		var is_ability := id.begins_with("unlock_")
		_style_card(card, ABILITY_COLOR if is_ability else info[3])
		add_child(card)
		_cards.append(card)

		var icon := TextureRect.new()
		icon.texture = PixelArt.icon(ABILITY_ICON.get(id, id))
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.stretch_mode = TextureRect.STRETCH_SCALE
		icon.size = Vector2(160, 160)
		icon.position = Vector2((card_size.x - 160) / 2, 60)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(icon)

		var level: int = levels.get(id, 0)
		var name_label := _label(info[0], 52, info[3])
		# Shrink long descriptions so every line fits inside the card.
		var longest := 0
		for line in String(info[1]).split("\n"):
			longest = maxi(longest, line.length())
		var desc := _label(info[1], clampi(int(720.0 / maxf(longest, 1.0)), 22, 34), Color(0.92, 0.92, 0.95))
		var lvl := _label("NEW!" if level == 0 else "LV %d > %d" % [level, level + 1], 32, Color(1, 0.85, 0.3))
		if EVOLUTIONS.has(id) and level == int(info[2]) - 1:
			lvl = _label("EVOLVES: " + EVOLUTIONS[id][0], 30, Color(1.0, 0.82, 0.3))
			var evo_glow := card.create_tween().set_loops()
			evo_glow.tween_property(lvl, "modulate", Color(1.5, 1.5, 1.5), 0.4)
			evo_glow.tween_property(lvl, "modulate", Color.WHITE, 0.4)
		if is_ability:
			lvl = _label("* NEW ABILITY *", 34, ABILITY_COLOR)
			var tag_glow := card.create_tween().set_loops()
			tag_glow.tween_property(lvl, "modulate", Color(1.4, 1.4, 1.4), 0.5)
			tag_glow.tween_property(lvl, "modulate", Color.WHITE, 0.5)
		var key := _label("[%d]" % (i + 1), 32, Color(0.6, 0.6, 0.7))
		for pair in [[name_label, 250, 70], [desc, 330, 120], [lvl, 470, 50], [key, 530, 50]]:
			var l: Label = pair[0]
			l.position = Vector2(10, pair[1])
			l.size = Vector2(card_size.x - 20, pair[2])
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			card.add_child(l)

		card.pressed.connect(_pick.bind(i))
		card.mouse_entered.connect(func(): if not _done: card.create_tween().tween_property(card, "scale", Vector2(1.06, 1.06), 0.12))
		card.mouse_exited.connect(func(): if not _done: card.create_tween().tween_property(card, "scale", Vector2.ONE, 0.12))

		# Deal the cards in one after another.
		var tween := card.create_tween().set_parallel(true)
		tween.tween_property(card, "position", target, 0.35).set_delay(0.1 + i * 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.tween_property(card, "modulate:a", 1.0, 0.25).set_delay(0.1 + i * 0.12)

func _label(text: String, font_size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", FONT)
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 8)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _style_card(card: Button, accent: Color) -> void:
	for state in ["normal", "hover", "pressed", "focus"]:
		var box := StyleBoxFlat.new()
		box.bg_color = Color(0.09, 0.08, 0.12, 0.96) if state != "hover" else Color(0.15, 0.13, 0.2, 0.98)
		box.border_color = accent if state != "normal" else accent.darkened(0.35)
		box.set_border_width_all(6)
		box.set_corner_radius_all(14)
		box.shadow_color = Color(accent, 0.35) if state == "hover" else Color(0, 0, 0, 0.5)
		box.shadow_size = 18
		card.add_theme_stylebox_override(state, box)

func _unhandled_input(event):
	if _done:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var index: int = event.physical_keycode - KEY_1
		if index >= 0 and index < _choices.size():
			_pick(index)
			get_viewport().set_input_as_handled()

func _pick(index: int) -> void:
	if _done:
		return
	_done = true
	_click.play()
	for i in _cards.size():
		var card := _cards[i]
		var tween := card.create_tween().set_parallel(true)
		if i == index:
			tween.tween_property(card, "scale", Vector2(1.15, 1.15), 0.15)
			tween.tween_property(card, "modulate:a", 0.0, 0.3).set_delay(0.2)
		else:
			tween.tween_property(card, "position:y", card.position.y + 120, 0.25)
			tween.tween_property(card, "modulate:a", 0.0, 0.25)
	await get_tree().create_timer(0.5).timeout
	get_tree().paused = false
	Fx.set_crosshair(true)
	picked.emit(_choices[index])
	queue_free()
