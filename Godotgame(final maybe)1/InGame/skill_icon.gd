extends Control

## HUD cooldown icon (fire skill, dash). A dark overlay drains away as the cooldown
## recharges, the time left is shown in the middle, and the icon pulses when ready.
## Reads the three player properties named below from the scene owner (the player).

const FONT := preload("res://sprite/font/VCR_OSD_MONO_1.001.ttf")

@export var icon_texture: Texture2D
@export var key_hint: String = "RMB"
@export var icon_text: String = ""  # shown when there's no icon_texture
@export var cooldown_left_property: StringName = &"fire_cooldown_left"
@export var cooldown_total_property: StringName = &"fire_skill_cooldown"
@export var ready_property: StringName = &"can_use_fire_skill"
@export var pixel_art := false   # small code-drawn icon: scale with nearest filtering
@export var locked_property: StringName = &""   # if set and true: shown with a padlock

## Object the cooldown properties are read from. Defaults to the player that owns the HUD.
var source: Object

var player
var _shade: ColorRect
var _seconds: Label
var _was_ready := true
var _lock: TextureRect
var _was_locked := false

func _ready():
	player = source if source else owner
	if player == null:
		var node := get_parent()
		while node and not (node is Player):
			node = node.get_parent()
		player = node
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	pivot_offset = size / 2

	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.55)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var icon := TextureRect.new()
	icon.texture = icon_texture
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if pixel_art:
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		icon.offset_left = 18
		icon.offset_top = 14
		icon.offset_right = -18
		icon.offset_bottom = -22
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not pixel_art:
		icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(icon)

	if icon_texture == null and icon_text != "":
		var text := _make_label(34)
		text.text = icon_text
		text.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		text.add_theme_color_override("font_color", Color(0.55, 0.92, 1.0))
		add_child(text)

	_shade = ColorRect.new()
	_shade.color = Color(0, 0, 0, 0.7)
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_shade)

	_seconds = _make_label(48)
	_seconds.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_seconds.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(_seconds)

	_lock = TextureRect.new()
	_lock.texture = PixelArt.icon("lock")
	_lock.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_lock.stretch_mode = TextureRect.STRETCH_SCALE
	_lock.size = Vector2(56, 56)
	_lock.position = (size - _lock.size) / 2 - Vector2(0, 6)
	_lock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lock.hide()
	add_child(_lock)

	var key := _make_label(26)
	key.text = key_hint
	key.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	key.offset_top = 0
	key.offset_bottom = 32
	add_child(key)

## Gold frame + star once the ability has evolved.
func set_evolved() -> void:
	if has_node("Evolved"):
		return
	var frame := Panel.new()
	frame.name = "Evolved"
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0, 0, 0, 0)
	box.border_color = Color(1.0, 0.82, 0.3)
	box.set_border_width_all(5)
	frame.add_theme_stylebox_override("panel", box)
	add_child(frame)
	var star := _make_label(30)
	star.text = "*"
	star.add_theme_color_override("font_color", Color(1.0, 0.82, 0.3))
	star.position = Vector2(size.x - 30, -6)
	star.size = Vector2(30, 34)
	add_child(star)
	var pop := create_tween()
	pop.tween_property(self, "scale", Vector2(1.5, 1.5), 0.15)
	pop.tween_property(self, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _make_label(font_size: int) -> Label:
	var label := Label.new()
	label.add_theme_font_override("font", FONT)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 8)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label

func _process(_delta):
	if not is_instance_valid(player):
		return
	var total: float = maxf(player.get(cooldown_total_property), 0.001)
	var left: float = player.get(cooldown_left_property)
	var ratio := clampf(left / total, 0.0, 1.0)

	# Overlay shrinks from the top down as the skill recharges.
	_shade.position = Vector2(0, size.y * (1.0 - ratio))
	_shade.size = Vector2(size.x, size.y * ratio)
	if left <= 0.0:
		_seconds.text = ""
	elif total < 3.0:
		_seconds.text = "%.1f" % left
	else:
		_seconds.text = str(ceili(left))

	var locked: bool = locked_property != &"" and bool(player.get(locked_property))
	_lock.visible = locked
	if locked:
		_shade.position = Vector2.ZERO
		_shade.size = size
		_seconds.text = ""
		modulate = Color(0.55, 0.55, 0.6)
		_was_locked = true
		return
	if _was_locked:   # just unlocked: big pop
		_was_locked = false
		var pop := create_tween()
		pop.tween_property(self, "scale", Vector2(1.45, 1.45), 0.15)
		pop.tween_property(self, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var is_ready: bool = player.get(ready_property)
	modulate = Color.WHITE if is_ready else Color(0.75, 0.75, 0.75)
	if is_ready and not _was_ready:
		var tween := create_tween()
		tween.tween_property(self, "scale", Vector2(1.2, 1.2), 0.1)
		tween.tween_property(self, "scale", Vector2.ONE, 0.15)
	_was_ready = is_ready
