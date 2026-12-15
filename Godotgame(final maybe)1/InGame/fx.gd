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
	float_text(world, global_pos, str(int(round(amount))), color)

## Floating text (damage numbers, "+50", "TRIPLE SHOT!").
static func float_text(world: Node, global_pos: Vector2, text: String, color: Color = Color.WHITE) -> void:
	if not is_instance_valid(world) or not world.is_inside_tree():
		return
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", FONT)
	label.add_theme_font_size_override("font_size", 44)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 10)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.z_index = 100
	world.add_child(label)
	label.size = Vector2(400, 50)
	label.global_position = global_pos + Vector2(-200 + randf_range(-25, 25), -110 + randf_range(-10, 10))

	var tween := label.create_tween().set_parallel(true)
	tween.tween_property(label, "position:y", label.position.y - 90, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "modulate:a", 0.0, 0.45).set_delay(0.3)
	tween.chain().tween_callback(label.queue_free)

static var _ring_tex: GradientTexture2D
static var _add_mat: CanvasItemMaterial

static func _ring_texture() -> GradientTexture2D:
	if _ring_tex:
		return _ring_tex
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.5, 0.78, 1.0])
	gradient.colors = PackedColorArray([Color(1, 1, 1, 0.25), Color(1, 1, 1, 0.0), Color(1, 1, 1, 1.0), Color(1, 1, 1, 0.0)])
	_ring_tex = GradientTexture2D.new()
	_ring_tex.gradient = gradient
	_ring_tex.fill = GradientTexture2D.FILL_RADIAL
	_ring_tex.fill_from = Vector2(0.5, 0.5)
	_ring_tex.fill_to = Vector2(0.5, 0.0)
	_ring_tex.width = 64
	_ring_tex.height = 64
	return _ring_tex

## Hit / expire effect: an expanding, fading glow ring plus a few sparks.
## size ~1.0 for a bullet hit; sparks = 0 for a quiet puff.
static func impact(world: Node, global_pos: Vector2, color: Color, size: float = 1.0, sparks: int = 8) -> void:
	if not is_instance_valid(world) or not world.is_inside_tree():
		return
	if _add_mat == null:
		_add_mat = CanvasItemMaterial.new()
		_add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	var ring := Sprite2D.new()
	ring.texture = _ring_texture()
	ring.material = _add_mat
	ring.modulate = color
	ring.scale = Vector2.ONE * 0.5 * size
	ring.z_index = 40
	world.add_child(ring)
	ring.global_position = global_pos
	var tween := ring.create_tween().set_parallel(true)
	tween.tween_property(ring, "scale", Vector2.ONE * 2.2 * size, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(ring, "modulate:a", 0.0, 0.25)
	tween.chain().tween_callback(ring.queue_free)
	if sparks > 0:
		burst(world, global_pos, color.lightened(0.3), sparks, 260.0 * size, 0.3)

## One-shot particle burst (dust, sparkles). Plain squares, no texture needed.
static func burst(world: Node, global_pos: Vector2, color: Color, amount: int = 16, speed: float = 320.0, life: float = 0.5) -> void:
	if not is_instance_valid(world) or not world.is_inside_tree():
		return
	var p := CPUParticles2D.new()
	p.one_shot = true
	p.amount = amount
	p.lifetime = life
	p.explosiveness = 1.0
	p.spread = 180.0
	p.gravity = Vector2.ZERO
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.damping_min = speed * 0.8
	p.damping_max = speed * 1.2
	p.scale_amount_min = 6.0
	p.scale_amount_max = 11.0
	var ramp := Gradient.new()
	ramp.set_color(0, color)
	ramp.set_color(1, Color(color, 0.0))
	p.color_ramp = ramp
	p.z_index = 50
	world.add_child.call_deferred(p)
	p.set_deferred("global_position", global_pos)
	p.set_deferred("emitting", true)
	p.finished.connect(p.queue_free)

## Fire-and-forget sound that frees itself.
## Small synthesized sound effects (no audio files), cached:
##   "whoosh" sword swing, "zap" lightning, "holy" radiant burst, "clang" bullet cut
static var _synth := {}
static func synth(kind: String) -> AudioStreamWAV:
	if _synth.has(kind):
		return _synth[kind]
	var rate := 22050
	var length: float = {"whoosh": 0.2, "zap": 0.35, "holy": 1.1, "clang": 0.25}.get(kind, 0.2)
	var n := int(rate * length)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(kind)
	var smooth := 0.0
	for i in n:
		var t := float(i) / rate
		var u := t / length
		var v := 0.0
		match kind:
			"whoosh":   # filtered noise swelling then fading
				smooth = lerpf(smooth, rng.randf_range(-1, 1), 0.12 + 0.3 * u)
				v = smooth * sin(PI * u) * 1.6
			"zap":      # crackling buzz
				var buzz := signf(sin(TAU * (90.0 + 400.0 * (1.0 - u)) * t))
				v = (buzz * 0.4 + rng.randf_range(-1, 1) * 0.6) * pow(1.0 - u, 2.0) * (0.6 + 0.4 * float(rng.randf() < 0.7))
			"holy":     # bright chord with a soft attack
				for f in [523.25, 659.25, 783.99, 1046.5]:
					v += sin(TAU * f * t) * 0.22
				v += rng.randf_range(-1, 1) * 0.15 * exp(-t * 10.0)
				v *= minf(t * 30.0, 1.0) * exp(-t * 2.8)
			"clang":    # metallic ping
				v = (sin(TAU * 1250.0 * t) * 0.5 + sin(TAU * 1870.0 * t) * 0.35 + sin(TAU * 2930.0 * t) * 0.2) * exp(-t * 18.0)
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 26000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = data
	_synth[kind] = wav
	return wav

static func play_sound(world: Node, stream: AudioStream, pitch: float = 1.0, volume_db: float = 0.0) -> void:
	if not is_instance_valid(world) or not world.is_inside_tree() or stream == null:
		return
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.pitch_scale = pitch
	player.volume_db = volume_db
	player.autoplay = true
	player.finished.connect(player.queue_free)
	world.add_child.call_deferred(player)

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
## Slow motion for a moment (real time), e.g. on a boss kill. Always restores
## normal speed, also if another slow-mo starts meanwhile.
static var _slowmo_id := 0
static func slow_motion(tree: SceneTree, time_scale: float, real_seconds: float) -> void:
	_slowmo_id += 1
	var id := _slowmo_id
	Engine.time_scale = time_scale
	tree.create_timer(real_seconds, true, false, true).timeout.connect(func():
		if id == _slowmo_id:
			Engine.time_scale = 1.0)

## An explosion sprite (PixelArt) at a position; frees itself.
static func explosion(world: Node, global_pos: Vector2, size: float = 1.0) -> void:
	if not is_instance_valid(world) or not world.is_inside_tree():
		return
	var boom := AnimatedSprite2D.new()
	boom.sprite_frames = PixelArt.explosion_frames()
	boom.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	boom.scale = Vector2.ONE * 8.0 * size
	boom.z_index = 30
	world.add_child(boom)
	boom.global_position = global_pos
	boom.play("default")
	boom.animation_finished.connect(boom.queue_free)
	Sfx.play(world, "explode", -4.0 + size * 2.0, clampf(1.2 - size * 0.15, 0.6, 1.2))

# ---------------------------------------------------------------- attack warnings
## Red danger shapes shown before a boss attack lands. They pulse, fill up as the
## attack gets closer, then vanish when it fires (after `time` seconds).
const WARN_COLOR := Color(1.0, 0.15, 0.1)

static func _warn_node(world: Node, global_pos: Vector2, time: float) -> Node2D:
	var node := Node2D.new()
	node.z_index = -3
	world.add_child(node)
	node.global_position = global_pos
	node.modulate.a = 0.0
	var tween := node.create_tween()
	tween.tween_property(node, "modulate:a", 1.0, minf(0.12, time * 0.3))
	tween.tween_interval(maxf(time - 0.12, 0.05))
	tween.tween_property(node, "modulate:a", 0.0, 0.1)
	tween.tween_callback(node.queue_free)
	return node

static func _poly(points: PackedVector2Array, color: Color) -> Polygon2D:
	var poly := Polygon2D.new()
	poly.polygon = points
	poly.color = color
	return poly

## A lane the attack will travel along (charges, aimed shots).
static func warn_line(world: Node, from: Vector2, dir: Vector2, length: float, width: float, time: float) -> void:
	if not is_instance_valid(world) or not world.is_inside_tree():
		return
	var node := _warn_node(world, from, time)
	node.rotation = dir.angle()
	var h := width / 2.0
	node.add_child(_poly(PackedVector2Array([Vector2(0, -h), Vector2(length, -h), Vector2(length, h), Vector2(0, h)]), Color(WARN_COLOR, 0.18)))
	var fill := _poly(PackedVector2Array([Vector2(0, -h), Vector2(length, -h), Vector2(length, h), Vector2(0, h)]), Color(WARN_COLOR, 0.3))
	fill.scale = Vector2(0.0, 1.0)
	node.add_child(fill)
	fill.create_tween().tween_property(fill, "scale:x", 1.0, time)
	var edge := Line2D.new()
	edge.points = PackedVector2Array([Vector2(0, -h), Vector2(length, -h), Vector2(length, h), Vector2(0, h), Vector2(0, -h)])
	edge.width = 4.0
	edge.default_color = Color(WARN_COLOR, 0.8)
	node.add_child(edge)

## A circle around a point (rings, blasts).
static func warn_circle(world: Node, center: Vector2, radius: float, time: float) -> void:
	if not is_instance_valid(world) or not world.is_inside_tree():
		return
	var node := _warn_node(world, center, time)
	var pts := PackedVector2Array()
	for i in 40:
		pts.append(Vector2.RIGHT.rotated(TAU * i / 40.0) * radius * Vector2(1.0, 0.8))
	node.add_child(_poly(pts, Color(WARN_COLOR, 0.15)))
	var fill := _poly(pts, Color(WARN_COLOR, 0.28))
	fill.scale = Vector2.ZERO
	node.add_child(fill)
	fill.create_tween().tween_property(fill, "scale", Vector2.ONE, time)
	var edge := Line2D.new()
	pts.append(pts[0])
	edge.points = pts
	edge.width = 5.0
	edge.default_color = Color(WARN_COLOR, 0.85)
	node.add_child(edge)

## Thin lines showing each bullet of a fan.
static func warn_fan(world: Node, from: Vector2, dir: Vector2, count: int, arc_deg: float, length: float, time: float) -> void:
	if not is_instance_valid(world) or not world.is_inside_tree():
		return
	var node := _warn_node(world, from, time)
	var arc := deg_to_rad(arc_deg)
	for i in count:
		var t := 0.0 if count == 1 else float(i) / (count - 1) - 0.5
		var line := Line2D.new()
		line.points = PackedVector2Array([Vector2.ZERO, dir.rotated(arc * t) * length])
		line.width = 10.0
		line.default_color = Color(WARN_COLOR, 0.45)
		line.begin_cap_mode = Line2D.LINE_CAP_ROUND
		node.add_child(line)

static func shake(tree: SceneTree, amount: float) -> void:
	if tree:
		tree.call_group("camera_shake", "add_trauma", amount)
