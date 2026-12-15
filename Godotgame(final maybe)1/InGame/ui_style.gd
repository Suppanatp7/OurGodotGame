class_name UiStyle extends RefCounted

## Shared look for menus built in code (Settings, pause menu):
## dark rounded cards, gold accents, chunky sliders, key caps.

const FONT := preload("res://sprite/font/VCR_OSD_MONO_1.001.ttf")
const GOLD := Color(1.0, 0.85, 0.3)
const TEXT := Color(0.92, 0.92, 0.95)
const MUTED := Color(0.6, 0.62, 0.68)
const CARD_BG := Color(0.07, 0.07, 0.1, 0.88)

static func label(text: String, size: int, color: Color = TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", FONT)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 6)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

static func box(bg: Color, border: Color, border_w: int = 4, radius: int = 14, margin: int = 0) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = bg
	b.border_color = border
	b.set_border_width_all(border_w)
	b.set_corner_radius_all(radius)
	b.set_content_margin_all(margin)
	return b

## A titled card: PanelContainer > VBox (title, gold underline, then your content).
## Returns the VBox to add rows to.
static func card(parent: Control, title: String, pos: Vector2, size: Vector2) -> VBoxContainer:
	var panel := PanelContainer.new()
	var style := box(CARD_BG, Color(1, 1, 1, 0.12), 3, 18, 36)
	style.shadow_color = Color(0, 0, 0, 0.5)
	style.shadow_size = 24
	panel.add_theme_stylebox_override("panel", style)
	panel.position = pos
	panel.custom_minimum_size = size
	panel.size = size
	parent.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 22)
	panel.add_child(v)
	v.add_child(label(title, 54, GOLD))
	var line := ColorRect.new()
	line.color = Color(GOLD, 0.5)
	line.custom_minimum_size = Vector2(0, 3)
	v.add_child(line)
	return v

static func style_slider(slider: HSlider, accent: Color = GOLD) -> void:
	var track := box(Color(0.16, 0.16, 0.2), Color(0, 0, 0, 0.6), 2, 8)
	track.content_margin_top = 10
	track.content_margin_bottom = 10
	var fill := box(accent.darkened(0.15), Color(0, 0, 0, 0), 0, 8)
	fill.content_margin_top = 10
	fill.content_margin_bottom = 10
	slider.add_theme_stylebox_override("slider", track)
	slider.add_theme_stylebox_override("grabber_area", fill)
	slider.add_theme_stylebox_override("grabber_area_highlight", box(accent, Color(0, 0, 0, 0), 0, 8))
	slider.add_theme_icon_override("grabber", knob(accent))
	slider.add_theme_icon_override("grabber_highlight", knob(accent.lightened(0.3)))

static var _knobs := {}
static func knob(color: Color) -> Texture2D:
	var key := color.to_html()
	if _knobs.has(key):
		return _knobs[key]
	var s := 34
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in s:
		for x in s:
			var d := Vector2(x + 0.5 - s / 2.0, y + 0.5 - s / 2.0).length()
			if d <= s / 2.0:
				img.set_pixel(x, y, Color(0.05, 0.05, 0.07))
			if d <= s / 2.0 - 3.0:
				img.set_pixel(x, y, color.lightened(0.25) if y < s / 2 - 3 else color)
	_knobs[key] = ImageTexture.create_from_image(img)
	return _knobs[key]

## "LABEL  [=====o----]  80%" bound to an audio bus via GameStats.
static func volume_row(bus_name: String, text: String, font_size: int, slider_width: float) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 26)
	var name_label := label(text, font_size)
	name_label.custom_minimum_size.x = font_size * 4.0
	row.add_child(name_label)
	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.custom_minimum_size = Vector2(slider_width, 50)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	style_slider(slider)
	row.add_child(slider)
	var percent := label("", int(font_size * 0.8), GOLD)
	percent.custom_minimum_size.x = font_size * 2.6
	percent.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(percent)
	var update := func(v: float):
		percent.text = "MUTE" if v <= 0.001 else "%d%%" % int(round(v * 100))
		name_label.add_theme_color_override("font_color", MUTED if v <= 0.001 else TEXT)
	slider.value = GameStats.get_volume(bus_name)
	update.call(slider.value)
	slider.value_changed.connect(func(v: float):
		GameStats.set_volume(bus_name, v)
		update.call(v))
	return row

## A keyboard key / mouse button drawn as a key cap.
static func keycap(text: String, size: int = 36) -> PanelContainer:
	var cap := PanelContainer.new()
	var face := box(Color(0.85, 0.85, 0.88), Color(0.35, 0.35, 0.4), 3, 8)
	face.border_width_bottom = 8      # 3D bottom edge
	face.content_margin_left = 14
	face.content_margin_right = 14
	face.content_margin_top = 6
	face.content_margin_bottom = 6
	cap.custom_minimum_size = Vector2(size * 1.6, 0)
	cap.add_theme_stylebox_override("panel", face)
	var l := label(text, size, Color(0.1, 0.1, 0.13))
	l.add_theme_constant_override("outline_size", 0)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cap.add_child(l)
	return cap

## A flat menu button with a gold border on hover.
static func button(text: String, size: int = 48, accent: Color = GOLD) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_override("font", FONT)
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_color_override("font_color", TEXT)
	b.add_theme_color_override("font_hover_color", accent)
	b.add_theme_color_override("font_pressed_color", accent)
	b.add_theme_stylebox_override("normal", box(Color(0.1, 0.1, 0.14, 0.9), Color(1, 1, 1, 0.18), 3, 12, 18))
	b.add_theme_stylebox_override("hover", box(Color(0.16, 0.15, 0.2, 0.95), accent, 4, 12, 18))
	b.add_theme_stylebox_override("pressed", box(Color(accent, 0.25), accent, 4, 12, 18))
	b.add_theme_stylebox_override("focus", box(Color(0, 0, 0, 0), Color(accent, 0.6), 2, 12, 18))
	return b
