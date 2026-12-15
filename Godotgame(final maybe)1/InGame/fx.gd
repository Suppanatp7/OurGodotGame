class_name Fx extends RefCounted

## Small "game feel" helpers: hit flash, floating damage numbers, screen shake.

const FLASH_SHADER := preload("res://InGame/hit_flash.gdshader")
const FONT := preload("res://sprite/font/VCR_OSD_MONO_1.001.ttf")

const COLOR_ENEMY_HIT := Color(1, 1, 1)
const COLOR_BOSS_HIT := Color(1, 0.85, 0.2)
const COLOR_PLAYER_HIT := Color(1, 0.25, 0.25)

## Briefly tints a sprite (white by default) and fades back.
static func flash(item: CanvasItem, color: Color = Color.WHITE, duration: float = 0.15) -> void:
	if not is_instance_valid(item):
		return
	var mat := item.material as ShaderMaterial
	if mat == null or mat.shader != FLASH_SHADER:
		mat = ShaderMaterial.new()
		mat.shader = FLASH_SHADER
		item.material = mat
	mat.set_shader_parameter("flash_color", color)
	var tween := item.create_tween()
	tween.tween_method(func(v: float): mat.set_shader_parameter("flash", v), 1.0, 0.0, duration)

## Spawns a number that floats up and fades out above global_pos.
static func damage_number(world: Node, global_pos: Vector2, amount: float, color: Color = Color.WHITE) -> void:
	if not is_instance_valid(world) or not world.is_inside_tree():
		return
	var label := Label.new()
	label.text = str(int(round(amount)))
	label.add_theme_font_override("font", FONT)
	label.add_theme_font_size_override("font_size", 44)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 10)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.z_index = 100
	world.add_child(label)
	label.size = Vector2(200, 50)
	label.global_position = global_pos + Vector2(-100 + randf_range(-25, 25), -110 + randf_range(-10, 10))

	var tween := label.create_tween().set_parallel(true)
	tween.tween_property(label, "position:y", label.position.y - 90, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "modulate:a", 0.0, 0.45).set_delay(0.3)
	tween.chain().tween_callback(label.queue_free)

# ---------------------------------------------------------------- crosshair
const CROSSHAIR_SIZE := 48
const CROSSHAIR_COLOR := Color(1.0, 0.18, 0.18)  # bright red, readable on the light map
static var _crosshair: ImageTexture

## Builds (once) a red crosshair with a thick black outline so it shows on any background.
static func crosshair_texture() -> ImageTexture:
	if _crosshair:
		return _crosshair
	var n := CROSSHAIR_SIZE
	var c := (n - 1) / 2.0
	var shape := PackedByteArray()
	shape.resize(n * n)
	for y in n:
		for x in n:
			var dx := x - c
			var dy := y - c
			var d := sqrt(dx * dx + dy * dy)
			var ring := absf(d - 13.0) <= 1.6
			var arm_h := absf(dy) <= 1.0 and absf(dx) >= 6.0 and absf(dx) <= 20.0
			var arm_v := absf(dx) <= 1.0 and absf(dy) >= 6.0 and absf(dy) <= 20.0
			var dot := d <= 2.0
			shape[y * n + x] = 1 if (ring or arm_h or arm_v or dot) else 0
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in n:
		for x in n:
			if shape[y * n + x] == 1:
				img.set_pixel(x, y, CROSSHAIR_COLOR)
				continue
			# black outline: any shape pixel within 2 px
			var near := false
			for oy in range(-2, 3):
				for ox in range(-2, 3):
					var sx := x + ox
					var sy := y + oy
					if sx >= 0 and sy >= 0 and sx < n and sy < n and shape[sy * n + sx] == 1:
						near = true
			if near:
				img.set_pixel(x, y, Color.BLACK)
	_crosshair = ImageTexture.create_from_image(img)
	return _crosshair

## Crosshair on during gameplay, normal arrow in menus.
static func set_crosshair(enabled: bool) -> void:
	if enabled:
		var half := CROSSHAIR_SIZE / 2
		Input.set_custom_mouse_cursor(crosshair_texture(), Input.CURSOR_ARROW, Vector2(half, half))
	else:
		Input.set_custom_mouse_cursor(null, Input.CURSOR_ARROW)

## Adds screen shake (0..1) to every camera in the "camera_shake" group.
static func shake(tree: SceneTree, amount: float) -> void:
	if tree:
		tree.call_group("camera_shake", "add_trauma", amount)
