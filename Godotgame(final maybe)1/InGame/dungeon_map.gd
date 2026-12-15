@tool
class_name DungeonMap extends Node2D

## The level's arena: a dungeon drawn entirely in code as 16x16 pixel art
## (shown at 4x), plus its wall/pillar colliders, flickering torch glows and a
## screen vignette. It also renders in the editor (@tool), so you can see the
## layout there. Change the exports (size, seed, pillars, torches) to redesign it.
##
## Collision: everything here is on the "world" layer, so bullets stop on walls
## and pillars (pillars work as cover).

const T := 16           # art tile size in pixels
const PX := 4           # world pixels per art pixel
const TILE := T * PX    # 64 world px per tile

const WALL_SIDE := 2
const WALL_TOP := 3     # 1 row of wall top + 2 rows of brick face
const WALL_BOTTOM := 2

const OUTLINE := Color(0.06, 0.05, 0.08)

## Palettes. "dungeon" = level 1 (warm torches, red carpet),
## "crypt" = level 2 (cold stone, green soul-fire, purple carpet).
## "throne" = level 3 (black marble, violet fire, gold and crimson).
const THEMES := {
	"dungeon": {
		"FLOOR": Color(0.25, 0.24, 0.29), "GROUT": Color(0.14, 0.13, 0.17),
		"WALL_TOP_COLOR": Color(0.12, 0.11, 0.15), "WALL_EDGE": Color(0.27, 0.25, 0.31),
		"BRICK": Color(0.34, 0.29, 0.31), "MORTAR": Color(0.16, 0.14, 0.17), "VOID": Color(0.03, 0.02, 0.05),
		"CARPET": Color(0.4, 0.09, 0.11), "TRIM": Color(0.62, 0.47, 0.17), "MOSS": Color(0.2, 0.33, 0.18),
		"FLAME": [Color(1.0, 0.45, 0.1), Color(1.0, 0.7, 0.2), Color(1.0, 0.85, 0.4), Color(1.0, 0.95, 0.7)],
		"LIGHT": Color(1.0, 0.6, 0.25),
	},
	"crypt": {
		"FLOOR": Color(0.2, 0.25, 0.26), "GROUT": Color(0.09, 0.12, 0.13),
		"WALL_TOP_COLOR": Color(0.08, 0.1, 0.11), "WALL_EDGE": Color(0.22, 0.29, 0.29),
		"BRICK": Color(0.23, 0.29, 0.29), "MORTAR": Color(0.1, 0.13, 0.14), "VOID": Color(0.01, 0.03, 0.04),
		"CARPET": Color(0.26, 0.1, 0.33), "TRIM": Color(0.55, 0.65, 0.68), "MOSS": Color(0.12, 0.3, 0.28),
		"FLAME": [Color(0.15, 0.85, 0.45), Color(0.4, 1.0, 0.65), Color(0.7, 1.0, 0.85), Color(0.9, 1.0, 0.95)],
		"LIGHT": Color(0.3, 1.0, 0.6),
	},
	"throne": {
		"FLOOR": Color(0.17, 0.15, 0.2), "GROUT": Color(0.08, 0.06, 0.1),
		"WALL_TOP_COLOR": Color(0.06, 0.04, 0.08), "WALL_EDGE": Color(0.3, 0.24, 0.32),
		"BRICK": Color(0.22, 0.17, 0.26), "MORTAR": Color(0.09, 0.07, 0.11), "VOID": Color(0.02, 0.01, 0.03),
		"CARPET": Color(0.5, 0.08, 0.12), "TRIM": Color(0.85, 0.66, 0.22), "MOSS": Color(0.3, 0.16, 0.35),
		"FLAME": [Color(0.55, 0.2, 1.0), Color(0.7, 0.4, 1.0), Color(0.85, 0.65, 1.0), Color(0.95, 0.9, 1.0)],
		"LIGHT": Color(0.65, 0.35, 1.0),
	},
}

@export_enum("dungeon", "crypt", "throne") var map_theme: String = "dungeon"

var FLOOR: Color
var GROUT: Color
var WALL_TOP_COLOR: Color
var WALL_EDGE: Color
var BRICK: Color
var MORTAR: Color
var VOID: Color
var CARPET: Color
var TRIM: Color
var MOSS: Color
var FLAME: Array
var LIGHT: Color
var gate_center: Vector2   # world-local centre of the gate (for the "gate opens" effect)
var gate_entrance: Rect2   # floor area right in front of the gate (the exit trigger)
var _gate_inner: Rect2i    # opening of the gate, in art pixels
var _gate_bars: Sprite2D   # the bars are a separate sprite so they can slide up
var _gate_open := false

@export var floor_origin := Vector2(-1408, -1152)   # top-left of the walkable floor
@export var floor_tiles := Vector2i(60, 46)
@export var map_seed := 7
@export var pillars: Array[Vector2i] = [Vector2i(10, 9), Vector2i(48, 9), Vector2i(10, 35), Vector2i(48, 35)]
@export var gate_x := 28                            # floor column where the 4-wide gate starts
@export var torch_columns: Array[int] = [5, 13, 21, 37, 45, 53]
@export var vignette_strength := 0.6
@export var carpet_length := 13                    # tiles; worn carpet leading from the gate

var floor_rect: Rect2
var _pillar_rects: Array[Rect2] = []
var _glows: Array[Sprite2D] = []
var _glow_base: Array[float] = []
var _rng := RandomNumberGenerator.new()
var _time := 0.0

func _apply_theme() -> void:
	var palette: Dictionary = THEMES.get(map_theme, THEMES["dungeon"])
	for key in palette:
		set(key, palette[key])

func _ready():
	_apply_theme()
	floor_rect = Rect2(floor_origin, Vector2(floor_tiles) * TILE)
	_pillar_rects.clear()
	for p in pillars:
		_pillar_rects.append(Rect2(floor_origin + Vector2(p) * TILE, Vector2(2, 2) * TILE))
	_build_visuals()
	_build_colliders()
	if not Engine.is_editor_hint():
		_build_vignette()

func _process(delta):
	_time += delta
	for i in _glows.size():
		var flicker := 0.85 + 0.1 * sin(_time * 9.0 + i * 1.7) + 0.05 * sin(_time * 23.0 + i * 3.1)
		_glows[i].modulate.a = _glow_base[i] * flicker

# ---------------------------------------------------------------- public API
## Area enemies may spawn in (floor minus a margin).
func get_spawn_rect(margin: float = 120.0) -> Rect2:
	return floor_rect.grow(-margin)

## True if p is inside (or within margin of) a pillar.
func is_blocked(p: Vector2, margin: float = 90.0) -> bool:
	for r in _pillar_rects:
		if r.grow(margin).has_point(p):
			return true
	return false

func clamp_point(p: Vector2, margin: float = 120.0) -> Vector2:
	var r := get_spawn_rect(margin)
	return Vector2(clampf(p.x, r.position.x, r.end.x), clampf(p.y, r.position.y, r.end.y))

# ---------------------------------------------------------------- drawing
func _build_visuals() -> void:
	_rng.seed = map_seed
	var gw := floor_tiles.x + WALL_SIDE * 2
	var gh := floor_tiles.y + WALL_TOP + WALL_BOTTOM
	var img := Image.create(gw * T, gh * T, false, Image.FORMAT_RGBA8)
	img.fill(VOID)

	# Tile library (a few random variants of each)
	var plain: Array[Image] = []
	for i in 8:
		plain.append(_floor_tile("plain"))
	var special := {}
	for kind in ["crack", "moss", "rubble", "bones"]:
		special[kind] = [_floor_tile(kind), _floor_tile(kind)]
	var tops: Array[Image] = [_wall_top_tile(), _wall_top_tile(), _wall_top_tile()]
	var face_hi: Array[Image] = [_wall_face_tile(0), _wall_face_tile(0)]
	var face_lo: Array[Image] = [_wall_face_tile(1), _wall_face_tile(1)]

	for gy in gh:
		for gx in gw:
			var fx := gx - WALL_SIDE
			var fy := gy - WALL_TOP
			var in_cols := fx >= 0 and fx < floor_tiles.x
			var tile: Image
			if in_cols and fy >= 0 and fy < floor_tiles.y:
				tile = _pick_floor(plain, special)
			elif in_cols and gy == WALL_TOP - 2:
				tile = face_hi[_rng.randi() % face_hi.size()]
			elif in_cols and gy == WALL_TOP - 1:
				tile = face_lo[_rng.randi() % face_lo.size()]
			else:
				tile = tops[_rng.randi() % tops.size()]
			img.blit_rect(tile, Rect2i(0, 0, T, T), Vector2i(gx * T, gy * T))

	var fx0 := WALL_SIDE * T
	var fy0 := WALL_TOP * T
	var fw := floor_tiles.x * T
	var fh := floor_tiles.y * T

	# Lit inner edges of the wall tops
	img.fill_rect(Rect2i(fx0, (WALL_TOP - 2) * T - 1, fw, 1), WALL_EDGE)           # top of the face
	img.fill_rect(Rect2i(fx0 - 1, fy0, 1, fh), WALL_EDGE)                           # left wall
	img.fill_rect(Rect2i(fx0 + fw, fy0, 1, fh), WALL_EDGE)                          # right wall
	img.fill_rect(Rect2i(fx0 - 1, fy0 + fh, fw + 2, 1), WALL_EDGE)                  # bottom wall

	# Soft shadows cast on the floor by the walls
	img.blend_rect(_gradient(fw, 14, true, 0.5), Rect2i(0, 0, fw, 14), Vector2i(fx0, fy0))
	img.blend_rect(_gradient(7, fh, false, 0.35), Rect2i(0, 0, 7, fh), Vector2i(fx0, fy0))
	var right := _gradient(7, fh, false, 0.35)
	right.flip_x()
	img.blend_rect(right, Rect2i(0, 0, 7, fh), Vector2i(fx0 + fw - 7, fy0))

	for column in torch_columns:
		_bake_torchlight(img, fx0 + column * T + T / 2, fy0 + 10)
	_draw_carpet(img, fx0 + gate_x * T + 6, fy0, T * 4 - 12, carpet_length * T)
	for p in pillars:
		_draw_pillar(img, fx0 + p.x * T, fy0 + p.y * T)
	_draw_gate(img, fx0 + gate_x * T, (WALL_TOP - 2) * T)
	for column in torch_columns:
		_draw_torch(img, fx0 + column * T + T / 2, (WALL_TOP - 2) * T + 6)

	var grid_origin := floor_origin - Vector2(WALL_SIDE, WALL_TOP) * TILE

	var backdrop := ColorRect.new()
	backdrop.color = VOID
	backdrop.size = Vector2(40000, 40000)
	backdrop.position = floor_rect.get_center() - backdrop.size / 2
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.z_index = -11
	add_child(backdrop)

	var sprite := Sprite2D.new()
	sprite.texture = ImageTexture.create_from_image(img)
	sprite.centered = false
	sprite.position = grid_origin
	sprite.scale = Vector2(PX, PX)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.z_index = -10
	add_child(sprite)

	# Torch glows (additive, flickering) on the wall and a warm pool on the floor
	var glow_tex := _radial_texture()
	var add_mat := CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	for column in torch_columns:
		var at := grid_origin + Vector2(WALL_SIDE * T + column * T + T / 2, (WALL_TOP - 2) * T + 4) * PX
		_add_glow(glow_tex, add_mat, at, 3.0, LIGHT, 0.55)
		_add_glow(glow_tex, add_mat, at + Vector2(0, 220), 6.0, LIGHT.darkened(0.05), 0.16)
	gate_center = grid_origin + Vector2(WALL_SIDE * T + gate_x * T + T * 2, (WALL_TOP - 1) * T) * PX
	gate_entrance = Rect2(Vector2(floor_origin.x + gate_x * TILE + 24, floor_origin.y), Vector2(TILE * 4 - 48, 150))
	_build_gate_bars(grid_origin)

func is_gate_open() -> bool:
	return _gate_open

## Level-end effect: the portcullis grinds up into the wall and light pours out.
func open_gate() -> void:
	if _gate_open:
		return
	_gate_open = true
	if _gate_bars:
		var full: Rect2 = _gate_bars.region_rect
		var lift := create_tween()
		lift.tween_method(func(h: float):
			_gate_bars.region_rect = Rect2(0, full.size.y - h, full.size.x, h), full.size.y, 0.0, 1.6) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		lift.tween_callback(_gate_bars.hide)
	# swirling light inside the doorway
	var swirl := CPUParticles2D.new()
	swirl.position = gate_center + Vector2(0, 10)
	swirl.amount = 40
	swirl.lifetime = 1.4
	swirl.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	swirl.emission_rect_extents = Vector2(90, 60)
	swirl.direction = Vector2(0, -1)
	swirl.gravity = Vector2.ZERO
	swirl.initial_velocity_min = 20.0
	swirl.initial_velocity_max = 70.0
	swirl.orbit_velocity_min = 0.2
	swirl.orbit_velocity_max = 0.5
	swirl.scale_amount_min = 4.0
	swirl.scale_amount_max = 9.0
	swirl.color = {"dungeon": Color(1.0, 0.95, 0.75, 0.8), "crypt": Color(0.6, 1.0, 0.85, 0.8)}.get(map_theme, Color(0.8, 0.6, 1.0, 0.8))
	swirl.z_index = -4
	add_child(swirl)
	var glow := Sprite2D.new()
	glow.texture = _radial_texture()
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	glow.material = mat
	glow.modulate = Color(1.0, 0.95, 0.75, 0.0)
	glow.position = gate_center
	glow.scale = Vector2(2, 2)
	glow.z_index = -5
	add_child(glow)
	var tween := glow.create_tween().set_parallel(true)
	tween.tween_property(glow, "modulate:a", 0.9, 1.2)
	tween.tween_property(glow, "scale", Vector2(9, 6), 1.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	for i in 4:
		get_tree().create_timer(0.3 * i, false).timeout.connect(func():
			if is_inside_tree():
				Fx.burst(self, to_global(gate_center + Vector2(randf_range(-100, 100), 40)), Color(0.8, 0.75, 0.65), 16, 300.0, 0.6))

func _add_glow(tex: Texture2D, mat: Material, at: Vector2, size: float, color: Color, alpha: float) -> void:
	var glow := Sprite2D.new()
	glow.texture = tex
	glow.material = mat
	glow.position = at
	glow.scale = Vector2(size, size)
	glow.modulate = Color(color, alpha)
	glow.z_index = -9
	add_child(glow)
	_glows.append(glow)
	_glow_base.append(alpha)

func _build_colliders() -> void:
	var body := StaticBody2D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	var f := floor_rect
	var thick := 600.0
	_add_rect(body, Rect2(f.position.x - thick, f.position.y - thick, f.size.x + thick * 2, thick))  # top
	_add_rect(body, Rect2(f.position.x - thick, f.end.y, f.size.x + thick * 2, thick))               # bottom
	_add_rect(body, Rect2(f.position.x - thick, f.position.y, thick, f.size.y))                      # left
	_add_rect(body, Rect2(f.end.x, f.position.y, thick, f.size.y))                                   # right
	for r in _pillar_rects:
		_add_rect(body, r)

func _add_rect(body: StaticBody2D, r: Rect2) -> void:
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = r.size
	shape.shape = rect
	shape.position = r.get_center()
	body.add_child(shape)

func _build_vignette() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 1  # above the world, below the HUD (layer 2+)
	add_child(layer)
	var gradient := Gradient.new()
	gradient.set_color(0, Color(0, 0, 0, 0))
	gradient.set_color(1, Color(0, 0, 0, vignette_strength))
	gradient.add_point(0.55, Color(0, 0, 0, 0))
	var tex := GradientTexture2D.new()
	tex.gradient = gradient
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 1.0)
	var rect := TextureRect.new()
	rect.texture = tex
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(rect)

# ---------------------------------------------------------------- tiles
static func _shade(c: Color, f: float) -> Color:
	return Color(c.r * f, c.g * f, c.b * f, c.a)

func _noise(img: Image, amount: float) -> void:
	for y in img.get_height():
		for x in img.get_width():
			img.set_pixel(x, y, _shade(img.get_pixel(x, y), 1.0 + _rng.randf_range(-amount, amount)))

func _pick_floor(plain: Array[Image], special: Dictionary) -> Image:
	var r := _rng.randf()
	var kind := ""
	if r < 0.035:
		kind = "crack"
	elif r < 0.06:
		kind = "moss"
	elif r < 0.08:
		kind = "rubble"
	elif r < 0.083:
		kind = "bones"
	if kind != "":
		var options: Array = special[kind]
		return options[_rng.randi() % options.size()]
	return plain[_rng.randi() % plain.size()]

func _floor_tile(kind: String) -> Image:
	var img := Image.create(T, T, false, Image.FORMAT_RGBA8)
	var big := _rng.randf() < 0.6    # one large slab instead of four
	if big:
		img.fill(_shade(FLOOR, 1.0 + _rng.randf_range(-0.05, 0.05)))
	else:
		for sy in 2:
			for sx in 2:
				img.fill_rect(Rect2i(sx * 8, sy * 8, 8, 8), _shade(FLOOR, 1.0 + _rng.randf_range(-0.08, 0.08)))
	_noise(img, 0.035)
	# grout, with a lighter top-left lip on each slab
	img.fill_rect(Rect2i(0, 0, T, 1), GROUT)
	img.fill_rect(Rect2i(0, 0, 1, T), GROUT)
	img.fill_rect(Rect2i(1, 1, T - 1, 1), _shade(FLOOR, 1.12))
	if not big:
		img.fill_rect(Rect2i(0, 8, T, 1), GROUT)
		img.fill_rect(Rect2i(8, 0, 1, T), GROUT)
		img.fill_rect(Rect2i(1, 9, T - 1, 1), _shade(FLOOR, 1.12))

	match kind:
		"crack":
			var p := Vector2i(_rng.randi_range(3, 12), _rng.randi_range(2, 5))
			for i in 10:
				img.set_pixelv(p, GROUT.darkened(0.3))
				p += Vector2i(_rng.randi_range(-1, 1), 1)
				p = p.clamp(Vector2i(1, 1), Vector2i(T - 2, T - 2))
		"moss":
			var c := Vector2i(_rng.randi_range(4, 11), _rng.randi_range(4, 11))
			for i in 16:
				var q := c + Vector2i(_rng.randi_range(-3, 3), _rng.randi_range(-2, 2))
				img.set_pixelv(q.clamp(Vector2i.ZERO, Vector2i(T - 1, T - 1)),
					MOSS.lightened(_rng.randf_range(0.0, 0.2)))
		"rubble":
			for i in 5:
				var q := Vector2i(_rng.randi_range(2, 13), _rng.randi_range(2, 13))
				var stone := _shade(FLOOR, _rng.randf_range(0.6, 1.4))
				img.fill_rect(Rect2i(q.x, q.y, _rng.randi_range(1, 2), _rng.randi_range(1, 2)), stone)
		"bones":
			var bone := Color(0.78, 0.75, 0.66)
			for i in 6:
				img.set_pixel(4 + i, 5 + i, bone)
			for q in [Vector2i(3, 4), Vector2i(4, 3), Vector2i(10, 11), Vector2i(11, 10)]:
				img.set_pixelv(q, bone)
			img.fill_rect(Rect2i(9, 3, 3, 3), bone)          # little skull
			img.set_pixel(9, 4, OUTLINE)
			img.set_pixel(11, 4, OUTLINE)
	return img

func _wall_top_tile() -> Image:
	var img := Image.create(T, T, false, Image.FORMAT_RGBA8)
	img.fill(WALL_TOP_COLOR)
	for row in 4:
		var y := row * 4
		img.fill_rect(Rect2i(0, y, T, 1), _shade(WALL_TOP_COLOR, 0.7))
		var offset := 4 if row % 2 == 1 else 0
		for x in range(offset, T, 8):
			img.fill_rect(Rect2i(x, y, 1, 4), _shade(WALL_TOP_COLOR, 0.7))
	_noise(img, 0.06)
	return img

## row 0 = upper half of the wall face (lit), row 1 = lower half (darker, meets the floor)
func _wall_face_tile(row: int) -> Image:
	var img := Image.create(T, T, false, Image.FORMAT_RGBA8)
	var base := BRICK if row == 0 else _shade(BRICK, 0.78)
	for brick_row in 4:
		var shade := 1.0 - 0.05 * brick_row
		var offset := 4 if brick_row % 2 == 1 else 0
		for bx in range(-offset, T, 8):
			img.fill_rect(Rect2i(bx, brick_row * 4, 8, 4), _shade(base, shade * (1.0 + _rng.randf_range(-0.08, 0.08))))
	_noise(img, 0.04)
	for brick_row in 4:
		var y := brick_row * 4
		img.fill_rect(Rect2i(0, y, T, 1), MORTAR)
		var offset := 4 if brick_row % 2 == 1 else 0
		for x in range(offset, T, 8):
			img.fill_rect(Rect2i(x, y, 1, 4), MORTAR)
	if row == 1:
		img.fill_rect(Rect2i(0, T - 2, T, 2), _shade(MORTAR, 0.6))  # foot of the wall
	return img

func _gradient(w: int, h: int, vertical: bool, max_alpha: float) -> Image:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			var t := float(y) / maxf(h - 1, 1) if vertical else float(x) / maxf(w - 1, 1)
			img.set_pixel(x, y, Color(0, 0, 0, max_alpha * (1.0 - t)))
	return img

func _draw_pillar(img: Image, px: int, py: int) -> void:
	var size := T * 2
	var cap_h := 20
	img.blend_rect(_gradient(size, 8, true, 0.45), Rect2i(0, 0, size, 8), Vector2i(px, py + size))
	for y in size:
		for x in size:
			var c: Color
			if x == 0 or y == 0 or x == size - 1 or y == size - 1:
				c = OUTLINE
			elif y < cap_h:
				c = Color(0.37, 0.35, 0.41)
				if y == 1 or x == 1:
					c = c.lightened(0.15)
				elif x == 4 or x == size - 5 or y == 4 or y == cap_h - 4:
					if x >= 4 and x <= size - 5 and y >= 4 and y <= cap_h - 4:
						c = c.darkened(0.25)  # carved inset
				elif y == cap_h - 1:
					c = c.darkened(0.3)
			else:
				var fy := y - cap_h
				var offset := 4 if (fy / 4) % 2 == 1 else 0
				var mortar := fy % 4 == 0 or (x + offset) % 8 == 0
				c = MORTAR if mortar else _shade(BRICK, 0.9 - 0.04 * fy)
			img.set_pixel(px + x, py + y, _shade(c, 1.0 + _rng.randf_range(-0.04, 0.04)))

func _draw_gate(img: Image, px: int, py: int) -> void:
	var w := T * 4
	var h := T * 2
	img.fill_rect(Rect2i(px - 2, py - 3, w + 4, h + 3), _shade(WALL_TOP_COLOR, 0.8))   # stone frame
	img.fill_rect(Rect2i(px - 2, py - 3, w + 4, 1), WALL_EDGE)
	var inner := Rect2i(px + 5, py + 3, w - 10, h - 3)
	var radius := inner.size.x / 2.0
	var center := Vector2(inner.position.x + radius, inner.position.y + radius * 0.55)
	for y in range(inner.position.y, inner.end.y):
		for x in range(inner.position.x, inner.end.x):
			var arch_ok := y >= center.y or Vector2(x + 0.5, (y + 0.5 - center.y) * 1.8 + center.y).distance_to(center) <= radius
			if not arch_ok:
				continue
			img.set_pixel(x, y, Color(0.02, 0.01, 0.03))
	_gate_inner = inner

## True if (x, y) in art pixels is inside the arched gate opening.
func _in_arch(x: int, y: int) -> bool:
	var inner := _gate_inner
	var radius := inner.size.x / 2.0
	var center := Vector2(inner.position.x + radius, inner.position.y + radius * 0.55)
	return y >= center.y or Vector2(x + 0.5, (y + 0.5 - center.y) * 1.8 + center.y).distance_to(center) <= radius

## The portcullis, drawn on its own sprite over the opening.
func _build_gate_bars(grid_origin: Vector2) -> void:
	var inner := _gate_inner
	var bars := Image.create(inner.size.x, inner.size.y, false, Image.FORMAT_RGBA8)
	bars.fill(Color(0, 0, 0, 0))
	for y in inner.size.y:
		for x in inner.size.x:
			if not _in_arch(inner.position.x + x, inner.position.y + y):
				continue
			var c := Color(0, 0, 0, 0)
			if x % 6 == 3:
				c = Color(0.36, 0.36, 0.42)
			elif x % 6 == 4:
				c = Color(0.2, 0.2, 0.25)
			if y == 12 or y == inner.size.y - 6:
				c = Color(0.3, 0.3, 0.36)
			if y == inner.size.y - 1 and x % 6 == 3:
				c = Color(0.5, 0.5, 0.56)   # spikes at the bottom
			bars.set_pixel(x, y, c)
	_gate_bars = Sprite2D.new()
	_gate_bars.texture = ImageTexture.create_from_image(bars)
	_gate_bars.centered = false
	_gate_bars.region_enabled = true
	_gate_bars.region_rect = Rect2(0, 0, inner.size.x, inner.size.y)
	_gate_bars.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_gate_bars.position = grid_origin + Vector2(inner.position) * PX
	_gate_bars.scale = Vector2(PX, PX)
	_gate_bars.z_index = -9
	add_child(_gate_bars)

func _draw_carpet(img: Image, px: int, py: int, w: int, h: int) -> void:
	var red := CARPET
	var gold := TRIM
	for y in h:
		var fade := 1.0 - 0.35 * float(y) / h          # more worn further from the gate
		for x in w:
			var c := red
			var edge := mini(x, w - 1 - x)
			if edge == 0:
				c = red.darkened(0.45)
			elif edge == 2:
				c = gold
			elif edge > 4 and (x + y) % 12 == 0 and (x - y) % 12 != 0:
				c = red.lightened(0.12)                 # faint woven diamonds
			c = _shade(c, fade * (1.0 + _rng.randf_range(-0.07, 0.07)))
			if _rng.randf() < 0.015 * (1.0 + 2.0 * y / h):
				continue                                # bare spots
			img.set_pixel(px + x, py + y, c)
	for x in w:                                         # frayed end
		for y in _rng.randi_range(0, 3):
			img.set_pixel(px + x, py + h + y, _shade(red, 0.6))
	img.fill_rect(Rect2i(px, py + h - 1, w, 1), red.darkened(0.4))

func _bake_torchlight(img: Image, cx: int, cy: int) -> void:
	var r := 46
	var warm := Image.create(r * 2, r * 2, false, Image.FORMAT_RGBA8)
	for y in r * 2:
		for x in r * 2:
			var d := Vector2(x - r, (y - r) * 1.3).length() / r
			warm.set_pixel(x, y, Color(LIGHT, 0.16 * clampf(1.0 - d, 0.0, 1.0)))
	img.blend_rect(warm, Rect2i(0, 0, r * 2, r * 2), Vector2i(cx - r, cy - r / 2))

func _draw_torch(img: Image, cx: int, cy: int) -> void:
	img.fill_rect(Rect2i(cx - 1, cy + 2, 3, 6), Color(0.2, 0.17, 0.16))     # bracket
	img.fill_rect(Rect2i(cx - 3, cy + 1, 7, 2), Color(0.32, 0.26, 0.2))     # bowl
	img.fill_rect(Rect2i(cx - 2, cy - 2, 5, 3), FLAME[0])      # flame
	img.fill_rect(Rect2i(cx - 1, cy - 4, 3, 3), FLAME[1])
	img.set_pixel(cx, cy - 5, FLAME[2])
	img.set_pixel(cx, cy - 1, FLAME[3])

func _radial_texture() -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(1, 1, 1, 1))
	gradient.set_color(1, Color(1, 1, 1, 0))
	var tex := GradientTexture2D.new()
	tex.gradient = gradient
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	tex.width = 128
	tex.height = 128
	return tex
