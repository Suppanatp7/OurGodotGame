extends Control
@onready var button_click_sound = $ButtonClickSound

const FONT := preload("res://sprite/font/VCR_OSD_MONO_1.001.ttf")

var _beam: TextureRect
var _lamps: Array[Sprite2D] = []
var _time := 0.0

func _ready():
	Jukebox.play("menu")
	_build_ambience()
	if OS.has_feature("web"):
		$ExitButton.hide()  # quitting does nothing in a browser tab
	if GameStats.best_score > 0:
		var best := Label.new()
		best.text = "BEST SCORE %d" % GameStats.best_score
		if GameStats.best_clear_time > 0.0:
			best.text += "   FASTEST CLEAR %s" % GameStats.format_time(GameStats.best_clear_time)
		best.add_theme_font_override("font", FONT)
		best.add_theme_font_size_override("font_size", 34)
		best.add_theme_color_override("font_color", Color(1, 0.85, 0.3))
		best.add_theme_color_override("font_outline_color", Color.BLACK)
		best.add_theme_constant_override("outline_size", 8)
		best.position = Vector2(1000, 965)
		best.size = Vector2(900, 50)
		best.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		add_child(best)
	# Menu column: START, SETTING, SHOP, ACHIEVEMENTS, EXIT
	var shop: Button = $SettingButton.duplicate()
	shop.name = "ShopButton"
	shop.text = "SHOP"
	add_child(shop)
	var trophies: Button = $SettingButton.duplicate()
	trophies.name = "AchievementsButton"
	trophies.text = "ACHIEVEMENTS"
	trophies.add_theme_font_size_override("font_size", 76)
	add_child(trophies)
	var column := [$StartButton, $SettingButton, shop, trophies, $ExitButton]
	for i in column.size():
		var b: Button = column[i]
		b.position = Vector2(1090, 270 + i * 135)
		b.size = Vector2(751, 120)
	shop.pressed.connect(_go.bind("res://InGame/shop.tscn"))
	trophies.pressed.connect(_go.bind("res://InGame/achievements.tscn"))
	for b in [shop, trophies]:
		b.mouse_entered.connect(_on_button_hover.bind(b, 1.1))
		b.mouse_exited.connect(_on_button_hover.bind(b, 1.0))
	if GameStats.souls > 0:
		var souls := UiStyle.label("SOULS %d" % GameStats.souls, 34, Color(0.55, 0.9, 1.0))
		souls.position = Vector2(1000, 1012)
		souls.size = Vector2(900, 50)
		souls.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		add_child(souls)
	$StartButton.pressed.connect(_on_start_pressed)
	$ExitButton.pressed.connect(_on_exit_pressed)
	$SettingButton.pressed.connect(_on_setting_pressed)

	# Connect hover animations
	$StartButton.mouse_entered.connect(_on_button_hover.bind($StartButton, 1.1))
	$StartButton.mouse_exited.connect(_on_button_hover.bind($StartButton, 1.0))
	$ExitButton.mouse_entered.connect(_on_button_hover.bind($ExitButton, 1.1))
	$ExitButton.mouse_exited.connect(_on_button_hover.bind($ExitButton, 1.0))
	$SettingButton.mouse_entered.connect(_on_button_hover.bind($SettingButton, 1.1))
	$SettingButton.mouse_exited.connect(_on_button_hover.bind($SettingButton, 1.0))

# ---------------------------------------------------------------- ambience
## Brings the background picture to life: a shimmering light beam, dust drifting
## in it, flickering blue lamps, and a slowly floating title.
func _build_ambience() -> void:
	var layer := Control.new()
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(layer)
	move_child(layer, $Panel.get_index() + 1)   # over the background, under the buttons

	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD

	# Light beam from above (matches the beam in bg2.png)
	var beam_grad := Gradient.new()
	beam_grad.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	beam_grad.colors = PackedColorArray([Color(0.5, 0.9, 1.0, 0.0), Color(0.55, 0.95, 1.0, 0.22), Color(0.5, 0.9, 1.0, 0.0)])
	var beam_tex := GradientTexture2D.new()
	beam_tex.gradient = beam_grad
	beam_tex.width = 64
	beam_tex.height = 4
	_beam = TextureRect.new()
	_beam.texture = beam_tex
	_beam.stretch_mode = TextureRect.STRETCH_SCALE
	_beam.material = add
	_beam.position = Vector2(800, 0)
	_beam.size = Vector2(420, 900)
	_beam.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_beam)

	# Dust motes floating up through the light
	var motes := CPUParticles2D.new()
	motes.position = Vector2(1010, 880)
	motes.amount = 60
	motes.lifetime = 7.0
	motes.preprocess = 7.0
	motes.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	motes.emission_rect_extents = Vector2(190, 20)
	motes.direction = Vector2(0, -1)
	motes.spread = 15.0
	motes.gravity = Vector2.ZERO
	motes.initial_velocity_min = 30.0
	motes.initial_velocity_max = 80.0
	motes.scale_amount_min = 3.0
	motes.scale_amount_max = 7.0
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.2, 0.8, 1.0])
	fade.colors = PackedColorArray([Color(0.7, 0.95, 1.0, 0.0), Color(0.75, 0.95, 1.0, 0.8), Color(0.75, 0.95, 1.0, 0.6), Color(0.7, 0.95, 1.0, 0.0)])
	motes.color_ramp = fade
	motes.material = add
	layer.add_child(motes)

	# Flickering lamps (the two small blue flames in the picture)
	for at in [Vector2(103, 790), Vector2(1814, 745)]:
		var lamp := Sprite2D.new()
		lamp.texture = Pickup._glow_texture()
		lamp.material = add
		lamp.modulate = Color(0.4, 0.85, 1.0, 0.7)
		lamp.position = at
		lamp.scale = Vector2(2.2, 2.2)
		layer.add_child(lamp)
		_lamps.append(lamp)

	# Floating title
	for label in [$Label, $Label2]:
		var tween: Tween = label.create_tween().set_loops()
		tween.tween_property(label, "position:y", label.position.y - 12, 1.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tween.tween_property(label, "position:y", label.position.y, 1.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func _process(delta):
	_time += delta
	if _beam:
		_beam.modulate.a = 0.75 + 0.25 * sin(_time * 1.3) + 0.08 * sin(_time * 4.1)
	for i in _lamps.size():
		var f := 0.6 + 0.25 * sin(_time * 11.0 + i * 2.0) + 0.15 * sin(_time * 27.0 + i)
		_lamps[i].modulate.a = f
		_lamps[i].scale = Vector2.ONE * (2.0 + 0.3 * f)

func _on_button_hover(button, scale_factor):
	button.pivot_offset = button.size / 2  # grow from the centre, not the top-left corner
	var tween = create_tween()
	tween.tween_property(button, "scale", Vector2(scale_factor, scale_factor), 0.2).set_trans(Tween.TRANS_LINEAR).set_ease(Tween.EASE_OUT)

func _on_start_pressed():
	button_click_sound.play()
	await get_tree().create_timer(0.25).timeout 
	Transition.change_scene("res://InGame/before_game_scene.tscn")

func _go(path: String) -> void:
	button_click_sound.play()
	await get_tree().create_timer(0.25).timeout
	Transition.change_scene(path)

func _on_setting_pressed():
	button_click_sound.play()
	await get_tree().create_timer(0.25).timeout
	Transition.change_scene("res://InGame/setting.tscn")

func _on_exit_pressed():
	button_click_sound.play()
	await get_tree().create_timer(0.25).timeout
	get_tree().quit()
