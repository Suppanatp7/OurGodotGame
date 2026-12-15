class_name StoryArt extends RefCounted

## Illustrations for the story screen, drawn in code at 192x108 and shown
## scaled up. Each scene has a few frames that loop (flicker, blink, drift).
##   StoryArt.frames("cell")  -> Array[Texture2D]
## Intro: cell, guard, hall, crypt, sword.  Ending: freed, stairs, empty, dawn
## Bad endings: fallen, eyes, back (died) / returns, caught, back (time out)

const W := 192
const H := 108
const C := PixelArt.Canvas

static var _cache := {}

static func frames(scene: String) -> Array:
	if not _cache.has(scene):
		var out := []
		for f in 4:
			out.append(_draw(scene, f))
		_cache[scene] = out
	return _cache[scene]

static func _draw(scene: String, f: int) -> Texture2D:
	var c := C.new(W, H)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(scene)  # same layout every frame; only animated bits change
	match scene:
		"cell": _cell(c, f, rng)
		"guard": _guard(c, f, rng)
		"hall": _hall(c, f, rng)
		"crypt": _crypt(c, f, rng)
		"sword": _sword(c, f, rng)
		"freed": _freed(c, f, rng)
		"stairs": _stairs(c, f, rng)
		"empty": _empty_cell(c, f, rng)
		"dawn": _dawn(c, f, rng)
		"fallen": _fallen(c, f, rng)
		"eyes": _eyes(c, f, rng)
		"returns": _guard_returns(c, f, rng)
		"caught": _caught(c, f, rng)
		"back": _back_in_cell(c, f, rng)
	return c.tex()

# ---------------------------------------------------------------- shared bits
static func _bricks(c, rng: RandomNumberGenerator, base: Color, mortar: Color, y0: int, y1: int) -> void:
	c.rect(0, y0, W, y1 - y0, mortar)
	for row in range(y0, y1, 6):
		var off := 6 if (row / 6) % 2 == 1 else 0
		for x in range(-off, W, 12):
			var shade := base.darkened(rng.randf_range(0.0, 0.18))
			c.rect(x + 1, row + 1, 11, 5, shade)
			c.rect(x + 1, row + 1, 11, 1, shade.lightened(0.08))

static func _floor(c, rng: RandomNumberGenerator, base: Color, y0: int) -> void:
	for y in range(y0, H):
		var t := float(y - y0) / (H - y0)
		c.rect(0, y, W, 1, base.lightened(t * 0.12))
	for i in 40:
		c.px(rng.randi_range(0, W - 1), rng.randi_range(y0 + 2, H - 1), base.darkened(0.3))

static func _vignette(c, strength: float) -> void:
	for y in H:
		for x in W:
			var d := Vector2((x - W / 2.0) / (W / 2.0), (y - H / 2.0) / (H / 2.0)).length()
			var a := clampf((d - 0.55) / 0.6, 0.0, 1.0) * strength
			if a > 0.0:
				var col: Color = c.img.get_pixel(x, y)
				c.img.set_pixel(x, y, col.darkened(a))

static func _glow(c, cx: float, cy: float, r: float, color: Color, strength: float) -> void:
	for y in range(int(cy - r), int(cy + r) + 1):
		for x in range(int(cx - r), int(cx + r) + 1):
			if x < 0 or y < 0 or x >= W or y >= H:
				continue
			var d := Vector2(x - cx, y - cy).length() / r
			if d >= 1.0:
				continue
			var col: Color = c.img.get_pixel(x, y)
			c.img.set_pixel(x, y, col.lerp(color, (1.0 - d) * (1.0 - d) * strength))

## The hero: small hooded figure with a glowing eye slit (like the title art).
static func _hero(c, x: int, y: int, f: int, sitting: bool = false) -> void:
	var cloak := Color(0.38, 0.4, 0.46)
	var h := 12 if sitting else 16
	for i in h:
		var hw := 3 + i / 3
		c.rect(x - hw, y - h + i, hw * 2, 1, cloak.darkened(0.15 if i > h / 2 else 0.0))
	c.ball(x, y - h - 2, 5.0, 5.0, cloak.lightened(0.05))
	c.ellipse(x, y - h - 1, 3.0, 3.2, Color(0.05, 0.05, 0.08))
	var blink := f == 3
	if not blink:
		c.rect(x, y - h - 3, 1, 4, Color(0.55, 0.95, 1.0))
	c.rect(x - 3, y, 2, 1, Color(0.1, 0.1, 0.12))
	c.rect(x + 1, y, 2, 1, Color(0.1, 0.1, 0.12))

static func _torch(c, x: int, y: int, f: int, flame: Color) -> void:
	c.rect(x - 1, y, 3, 5, Color(0.25, 0.2, 0.18))
	c.rect(x - 2, y - 1, 5, 2, Color(0.35, 0.28, 0.2))
	var h: int = [3, 4, 3, 5][f]
	c.rect(x - 1, y - h, 3, h, flame)
	c.px(x, y - h - 1, flame.lightened(0.4))
	c.px(x, y - 2, Color(1, 1, 0.9))

# ---------------------------------------------------------------- scenes
static func _cell(c, f: int, rng: RandomNumberGenerator) -> void:
	_bricks(c, rng, Color(0.2, 0.22, 0.28), Color(0.1, 0.1, 0.14), 0, 78)
	_floor(c, rng, Color(0.13, 0.13, 0.17), 78)
	# barred window + moonbeam
	c.rect(120, 14, 24, 16, Color(0.05, 0.06, 0.1))
	c.rect(120, 14, 24, 16, Color(0.08, 0.1, 0.18))
	c.ball(136, 19, 3.0, 3.0, Color(0.85, 0.9, 1.0))
	for bx in [124, 130, 136, 142]:
		c.rect(bx, 14, 2, 16, Color(0.3, 0.3, 0.36))
	for y in range(30, H):
		var t := float(y - 30) / (H - 30)
		var x0 := int(lerpf(120, 70, t))
		var x1 := int(lerpf(144, 110, t))
		for x in range(x0, x1):
			var col: Color = c.img.get_pixel(x, y)
			c.img.set_pixel(x, y, col.lerp(Color(0.6, 0.75, 1.0), 0.13))
	# dust in the beam
	for i in 14:
		var bx := rng.randf_range(80, 135)
		var by := fmod(rng.randf_range(30, 100) - f * 2.0, 70.0) + 32.0
		c.px(int(bx), int(by), Color(0.8, 0.88, 1.0, 0.7))
	# chains on the wall, straw, bucket
	for cx in [30, 42]:
		for i in 7:
			c.rect(cx, 30 + i * 3, 2, 2, Color(0.38, 0.38, 0.42) if i % 2 == 0 else Color(0.28, 0.28, 0.32))
	for i in 30:
		c.line(rng.randi_range(60, 110), rng.randi_range(86, 96), rng.randi_range(60, 110), rng.randi_range(86, 96), Color(0.55, 0.45, 0.2).darkened(rng.randf_range(0.0, 0.4)))
	c.rect(160, 84, 12, 10, Color(0.35, 0.25, 0.16))
	c.rect(160, 84, 12, 2, Color(0.45, 0.33, 0.2))
	# cell bars in front
	for bx in range(4, W, 22):
		c.rect(bx, 0, 3, H, Color(0.16, 0.16, 0.2))
		c.rect(bx, 0, 1, H, Color(0.32, 0.32, 0.38))
	c.rect(0, 6, W, 3, Color(0.16, 0.16, 0.2))
	_hero(c, 88, 92, f, true)
	_vignette(c, 0.8)

static func _guard(c, f: int, rng: RandomNumberGenerator) -> void:
	_bricks(c, rng, Color(0.26, 0.22, 0.2), Color(0.12, 0.1, 0.1), 0, 74)
	_floor(c, rng, Color(0.16, 0.13, 0.12), 74)
	var candle := Vector2(112, 58)
	_glow(c, candle.x, candle.y, 60.0 + f * 2.0, Color(1.0, 0.7, 0.35), 0.45)
	# desk
	c.rect(70, 66, 74, 6, Color(0.42, 0.28, 0.16))
	c.rect(70, 66, 74, 1, Color(0.55, 0.38, 0.22))
	c.rect(74, 72, 4, 22, Color(0.3, 0.2, 0.12))
	c.rect(136, 72, 4, 22, Color(0.3, 0.2, 0.12))
	# sleeping guard: body, arms on desk, helmet
	c.ball(92, 66, 13.0, 11.0, Color(0.45, 0.2, 0.2))
	c.rect(80, 62, 26, 5, Color(0.4, 0.18, 0.18))
	c.ball(96, 57, 7.0, 6.0, Color(0.85, 0.7, 0.55))
	c.ball(95, 53, 8.0, 5.0, Color(0.6, 0.62, 0.68))
	c.rect(86, 55, 18, 2, Color(0.5, 0.52, 0.58))
	c.px(98, 58, Color(0.2, 0.15, 0.1))
	# mug, candle
	c.rect(122, 60, 6, 6, Color(0.5, 0.4, 0.3))
	c.rect(128, 61, 2, 3, Color(0.5, 0.4, 0.3))
	c.rect(111, 60, 3, 6, Color(0.92, 0.9, 0.8))
	var fh: int = [3, 4, 3, 2][f]
	c.rect(111, 60 - fh, 3, fh, Color(1.0, 0.75, 0.3))
	c.px(112, 59 - fh, Color(1, 1, 0.8))
	# Zzz drifting up
	for i in 3:
		var zy := 44 - i * 9 - f * 2
		var zx := 104 + i * 6 + (f % 2)
		var a := 1.0 - i * 0.25
		var col := Color(0.9, 0.9, 1.0, a)
		var s := 2 + i
		c.line(zx, zy, zx + s, zy, col)
		c.line(zx + s, zy, zx, zy + s, col)
		c.line(zx, zy + s, zx + s, zy + s, col)
	# keys on a hook, glinting
	c.rect(160, 30, 2, 4, Color(0.3, 0.3, 0.3))
	c.ring(161, 38, 3.5, 1.0, Color(0.85, 0.7, 0.3))
	c.rect(158, 41, 1, 6, Color(0.85, 0.7, 0.3))
	c.rect(163, 41, 1, 5, Color(0.85, 0.7, 0.3))
	if f == 1:
		c.px(160, 35, Color(1, 1, 1))
		c.px(159, 34, Color(1, 1, 0.8))
	# open cell door at the left with the hero sneaking out
	for bx in range(2, 40, 8):
		c.rect(bx, 10, 2, 84, Color(0.2, 0.2, 0.24))
	c.rect(0, 10, 40, 2, Color(0.2, 0.2, 0.24))
	_hero(c, 48, 92, f)
	_vignette(c, 0.85)

static func _hall(c, f: int, rng: RandomNumberGenerator) -> void:
	c.rect(0, 0, W, H, Color(0.04, 0.03, 0.06))
	_bricks(c, rng, Color(0.18, 0.16, 0.2), Color(0.08, 0.07, 0.1), 20, 70)
	_floor(c, rng, Color(0.14, 0.13, 0.16), 70)
	# the gate
	c.rect(76, 24, 40, 46, Color(0.02, 0.01, 0.03))
	c.ellipse(96, 26, 20, 8, Color(0.02, 0.01, 0.03))
	for bx in range(78, 116, 5):
		c.rect(bx, 20, 2, 50, Color(0.32, 0.32, 0.38))
	c.rect(76, 40, 40, 2, Color(0.28, 0.28, 0.34))
	for tx in [40, 152]:
		_glow(c, tx, 34, 30.0, Color(1.0, 0.55, 0.2), 0.4 + 0.05 * f)
		_torch(c, tx, 34, f, Color(1.0, 0.5, 0.15))
	# Gate Guardian silhouette
	c.ellipse(96, 66, 18.0, 16.0, Color(0.07, 0.05, 0.08))
	c.ellipse(96, 46, 10.0, 9.0, Color(0.07, 0.05, 0.08))
	c.line(80, 40, 74, 30, Color(0.07, 0.05, 0.08), 3)   # horns
	c.line(112, 40, 118, 30, Color(0.07, 0.05, 0.08), 3)
	c.rect(76, 60, 6, 18, Color(0.07, 0.05, 0.08))
	c.rect(110, 60, 6, 18, Color(0.07, 0.05, 0.08))
	var eye := Color(1.0, 0.2, 0.15) if f != 2 else Color(0.6, 0.1, 0.1)
	c.rect(91, 45, 3, 2, eye)
	c.rect(99, 45, 3, 2, eye)
	_glow(c, 96, 46, 10.0, Color(1, 0.2, 0.1), 0.25)
	# glowing eyes in the dark, blinking at different times
	for i in 7:
		var ex := rng.randi_range(6, W - 10)
		var ey := rng.randi_range(4, 60)
		if ex > 60 and ex < 132:
			continue
		var col: Color = [Color(1, 0.9, 0.3), Color(0.5, 1, 0.5), Color(1, 0.3, 0.3)][i % 3]
		if (f + i) % 4 != 0:
			c.px(ex, ey, col)
			c.px(ex + 3, ey, col)
	# bats
	for i in 3:
		var bx := 30 + i * 60 + f * 3
		var by := 12 + (i * 7) % 10 + (1 if f % 2 == 0 else -1)
		var wing := 1 if f % 2 == 0 else -1
		c.rect(bx, by, 3, 2, Color(0.1, 0.08, 0.12))
		c.line(bx - 4, by - wing, bx, by, Color(0.1, 0.08, 0.12))
		c.line(bx + 3, by, bx + 7, by - wing, Color(0.1, 0.08, 0.12))
	_hero(c, 96, 104, f)
	_vignette(c, 0.7)

static func _crypt(c, f: int, rng: RandomNumberGenerator) -> void:
	c.rect(0, 0, W, H, Color(0.02, 0.04, 0.05))
	_bricks(c, rng, Color(0.15, 0.2, 0.2), Color(0.06, 0.09, 0.09), 14, 72)
	_floor(c, rng, Color(0.1, 0.14, 0.14), 72)
	for tx in [24, 168]:
		_glow(c, tx, 30, 34.0, Color(0.3, 1.0, 0.6), 0.35 + 0.05 * f)
		_torch(c, tx, 30, f, Color(0.3, 1.0, 0.6))
	# coffins and gravestones
	for gx in [20, 160]:
		c.rect(gx, 80, 18, 8, Color(0.25, 0.22, 0.2))
		c.rect(gx, 80, 18, 1, Color(0.35, 0.3, 0.27))
	for gx in [50, 134]:
		c.rect(gx, 70, 10, 14, Color(0.3, 0.32, 0.33))
		c.ellipse(gx + 5, 70, 5, 3, Color(0.3, 0.32, 0.33))
		c.rect(gx + 4, 72, 2, 6, Color(0.18, 0.2, 0.2))
		c.rect(gx + 2, 74, 6, 2, Color(0.18, 0.2, 0.2))
	# the Lich
	var bob: int = [0, 1, 2, 1][f]
	for y in range(30, 86):
		var hw := 5 + (y - 30) / 3
		c.rect(96 - hw, y + bob, hw * 2, 1, Color(0.1, 0.13, 0.2))
	c.ball(96, 28 + bob, 7.0, 7.0, Color(0.85, 0.84, 0.78))
	c.rect(92, 27 + bob, 3, 3, Color(0.02, 0.02, 0.04))
	c.rect(98, 27 + bob, 3, 3, Color(0.02, 0.02, 0.04))
	c.px(93, 28 + bob, Color(0.4, 1, 0.85))
	c.px(99, 28 + bob, Color(0.4, 1, 0.85))
	for i in 5:
		c.rect(89 + i * 3, 18 + bob - (i % 2) * 2, 2, 3 + (i % 2) * 2, Color(0.9, 0.75, 0.25))
	c.line(116, 16 + bob, 116, 90, Color(0.4, 0.3, 0.2), 2)
	var gem: float = 3.0 + [0.0, 0.5, 1.0, 0.5][f]
	_glow(c, 116, 14 + bob, 18.0 + gem * 2, Color(0.3, 1.0, 0.8), 0.5)
	c.ball(116, 14 + bob, gem, gem, Color(0.45, 1.0, 0.85))
	# souls orbiting
	for i in 5:
		var a := TAU * i / 5.0 + f * 0.4
		var sx := 96 + cos(a) * 36
		var sy := 50 + sin(a) * 14 + bob
		c.ball(sx, sy, 2.0, 2.0, Color(0.5, 1.0, 0.85, 0.85))
		c.px(int(sx), int(sy) + 2, Color(0.5, 1.0, 0.85, 0.4))
	_hero(c, 96, 104, f)
	_vignette(c, 0.75)

static func _sword(c, f: int, rng: RandomNumberGenerator) -> void:
	c.rect(0, 0, W, H, Color(0.03, 0.03, 0.06))
	_bricks(c, rng, Color(0.14, 0.15, 0.2), Color(0.06, 0.06, 0.09), 0, 76)
	_floor(c, rng, Color(0.1, 0.1, 0.14), 76)
	# light from above
	for y in H:
		var hw := 10 + y / 4
		for x in range(96 - hw, 96 + hw):
			var t := 1.0 - absf(x - 96) / float(hw)
			var col: Color = c.img.get_pixel(x, y)
			c.img.set_pixel(x, y, col.lerp(Color(0.6, 0.95, 1.0), 0.28 * t * (0.85 + 0.15 * [0.0, 0.6, 1.0, 0.6][f])))
	# stone altar
	c.rect(78, 76, 36, 14, Color(0.32, 0.32, 0.36))
	c.rect(78, 76, 36, 2, Color(0.45, 0.45, 0.5))
	c.rect(74, 88, 44, 6, Color(0.26, 0.26, 0.3))
	# sword stuck in the altar
	var steel := Color(0.85, 0.9, 0.97)
	c.rect(94, 42, 5, 36, steel)
	c.rect(94, 42, 1, 36, steel.lightened(0.4))
	c.rect(96, 44, 1, 32, Color(0.55, 0.95, 1.0))
	c.rect(87, 38, 19, 4, Color(0.85, 0.7, 0.25))
	c.px(96, 39, Color(0.4, 0.95, 1.0))
	c.rect(95, 28, 3, 10, Color(0.38, 0.24, 0.15))
	c.ball(96.5, 27, 2.5, 2.5, Color(0.85, 0.7, 0.25))
	# glint running down the blade
	var gy := 44 + f * 8
	c.rect(94, gy, 5, 2, Color(1, 1, 1))
	c.px(92, gy, Color(1, 1, 1, 0.7))
	c.px(100, gy, Color(1, 1, 1, 0.7))
	_glow(c, 96, 55, 26.0, Color(0.55, 0.95, 1.0), 0.35)
	# sparkles
	for i in 8:
		var sx := rng.randi_range(70, 122)
		var sy := rng.randi_range(20, 80)
		if (i + f) % 3 == 0:
			c.px(sx, sy, Color(0.85, 1.0, 1.0))
	# hero reaching for it
	_hero(c, 136, 100, f)
	c.line(131, 88, 122, 84, Color(0.38, 0.4, 0.46), 2)
	_vignette(c, 0.8)

# ---------------------------------------------------------------- ending
static func _freed(c, f: int, rng: RandomNumberGenerator) -> void:
	c.rect(0, 0, W, H, Color(0.02, 0.04, 0.05))
	_bricks(c, rng, Color(0.15, 0.2, 0.2), Color(0.06, 0.09, 0.09), 14, 72)
	_floor(c, rng, Color(0.1, 0.14, 0.14), 72)
	for tx in [24, 168]:
		_glow(c, tx, 30, 30.0, Color(0.3, 1.0, 0.6), 0.25)
		_torch(c, tx, 30, f, Color(0.3, 1.0, 0.6))
	# the Lich's empty robe and crown in a pile of dust
	c.ellipse(96, 88, 26, 5, Color(0.45, 0.45, 0.42))
	c.ellipse(96, 86, 18, 4, Color(0.1, 0.13, 0.2))
	c.ball(90, 84, 4.0, 3.5, Color(0.8, 0.79, 0.73))
	c.rect(88, 83, 2, 2, Color(0.05, 0.05, 0.05))
	for i in 5:
		c.rect(100 + i * 3, 82 - (i % 2) * 2, 2, 3 + (i % 2) * 2, Color(0.9, 0.75, 0.25))
	c.rect(100, 85, 14, 2, Color(0.9, 0.75, 0.25))
	c.line(120, 88, 140, 80, Color(0.4, 0.3, 0.2), 2)          # broken staff
	# freed souls rising
	for i in 9:
		var sx := 50 + i * 12 + sin(f * 0.8 + i) * 3.0
		var sy := fmod(70.0 - i * 9.0 - f * 4.0 + 200.0, 66.0) + 4.0
		_glow(c, sx, sy, 7.0, Color(0.6, 1.0, 0.9), 0.5)
		c.ball(sx, sy, 1.8, 1.8, Color(0.85, 1.0, 0.95))
	# dust drifting
	for i in 20:
		c.px(rng.randi_range(66, 126), int(fmod(rng.randf_range(40, 90) - f * 3.0, 50.0)) + 40, Color(0.6, 0.6, 0.55, 0.7))
	_hero(c, 150, 100, f)
	_vignette(c, 0.7)

static func _stairs(c, f: int, rng: RandomNumberGenerator) -> void:
	c.rect(0, 0, W, H, Color(0.03, 0.03, 0.05))
	_bricks(c, rng, Color(0.18, 0.18, 0.22), Color(0.07, 0.07, 0.1), 0, H)
	# doorway of daylight at the top
	var door := Rect2i(120, 6, 30, 26)
	c.rect(door.position.x - 3, door.position.y - 3, door.size.x + 6, door.size.y + 3, Color(0.3, 0.27, 0.25))
	for y in door.size.y:
		var t := float(y) / door.size.y
		c.rect(door.position.x, door.position.y + y, door.size.x, 1, Color(0.95, 0.85, 0.6).lerp(Color(1.0, 0.97, 0.85), t))
	_glow(c, 135, 22, 70.0 + f * 2.0, Color(1.0, 0.9, 0.65), 0.45)
	# light spilling down the stairs
	for y in range(32, H):
		var t := float(y - 32) / (H - 32)
		var x0 := int(lerpf(118, 30, t))
		var x1 := int(lerpf(152, 110, t))
		for x in range(x0, x1):
			var col: Color = c.img.get_pixel(x, y)
			c.img.set_pixel(x, y, col.lerp(Color(1.0, 0.9, 0.65), 0.18 * (1.0 - t * 0.5)))
	# the staircase
	for i in 9:
		var sx := 20 + i * 12
		var sy := 100 - i * 8
		c.rect(sx, sy, 22, 8, Color(0.36, 0.34, 0.36).lightened(i * 0.03))
		c.rect(sx, sy, 22, 1, Color(0.55, 0.52, 0.5).lightened(i * 0.03))
	# motes in the light
	for i in 12:
		var mx := rng.randi_range(50, 140)
		var my := int(fmod(rng.randf_range(30, 100) + f * 2.0, 70.0)) + 30
		c.px(mx, my, Color(1, 0.95, 0.8, 0.8))
	_hero(c, 70 + f, 70, f)
	_vignette(c, 0.75)

static func _empty_cell(c, f: int, rng: RandomNumberGenerator) -> void:
	_bricks(c, rng, Color(0.2, 0.22, 0.28), Color(0.1, 0.1, 0.14), 0, 78)
	_floor(c, rng, Color(0.13, 0.13, 0.17), 78)
	_glow(c, 60, 70, 50.0, Color(1.0, 0.7, 0.35), 0.35)
	# empty straw bed
	for i in 30:
		c.line(rng.randi_range(110, 160), rng.randi_range(86, 96), rng.randi_range(110, 160), rng.randi_range(86, 96), Color(0.55, 0.45, 0.2).darkened(rng.randf_range(0.0, 0.4)))
	# cell door hanging open
	for bx in range(96, 176, 10):
		c.rect(bx, 10, 2, 84, Color(0.22, 0.22, 0.27))
	c.rect(96, 10, 80, 2, Color(0.22, 0.22, 0.27))
	c.line(96, 10, 80, 20, Color(0.22, 0.22, 0.27), 2)
	c.line(96, 92, 80, 96, Color(0.22, 0.22, 0.27), 2)
	# the guard, holding a lantern, scratching his head
	var gx := 58
	c.ball(gx, 74, 10.0, 13.0, Color(0.45, 0.2, 0.2))
	c.rect(gx - 6, 84, 4, 10, Color(0.3, 0.15, 0.15))
	c.rect(gx + 2, 84, 4, 10, Color(0.3, 0.15, 0.15))
	c.ball(gx, 56, 6.0, 6.0, Color(0.85, 0.7, 0.55))
	c.ball(gx, 52, 7.0, 4.0, Color(0.6, 0.62, 0.68))
	c.rect(gx + 1, 56, 1, 1, Color(0.1, 0.1, 0.1))
	c.rect(gx + 4, 56, 1, 1, Color(0.1, 0.1, 0.1))
	var arm: int = [0, -1, 0, 1][f]
	c.line(gx - 8, 66, gx - 8, 54 + arm, Color(0.45, 0.2, 0.2), 2)        # hand to the helmet
	c.line(gx + 9, 68, gx + 16, 74, Color(0.45, 0.2, 0.2), 2)
	c.rect(gx + 14, 74, 5, 7, Color(0.95, 0.75, 0.35))                  # lantern
	c.rect(gx + 14, 74, 5, 1, Color(0.3, 0.25, 0.2))
	# "?" above his head, bobbing
	var qy: int = 34 + [0, -1, -2, -1][f]
	var q := Color(1.0, 0.9, 0.4)
	c.rect(gx - 2, qy, 5, 1, q)
	c.rect(gx + 3, qy + 1, 1, 3, q)
	c.rect(gx, qy + 4, 3, 1, q)
	c.rect(gx, qy + 5, 1, 2, q)
	c.rect(gx, qy + 8, 1, 1, q)
	_vignette(c, 0.8)

static func _dawn(c, f: int, rng: RandomNumberGenerator) -> void:
	# sky gradient
	for y in 70:
		var t := y / 70.0
		c.rect(0, y, W, 1, Color(0.25, 0.3, 0.6).lerp(Color(1.0, 0.65, 0.4), t))
	# sun rising
	var sun_y := 62 - f
	_glow(c, 130, sun_y, 50.0, Color(1.0, 0.85, 0.5), 0.55)
	c.ball(130, sun_y, 11.0, 11.0, Color(1.0, 0.92, 0.65))
	# clouds drifting
	for i in 3:
		var cx := fmod(30.0 + i * 70.0 + f * 1.5, W + 40.0) - 20.0
		c.ellipse(cx, 18 + i * 8, 16, 3, Color(1.0, 0.8, 0.7, 0.8))
	# hills
	for x in W:
		var h1 := 74 + int(6.0 * sin(x * 0.03) + 3.0 * sin(x * 0.11))
		c.rect(x, h1, 1, H - h1, Color(0.2, 0.25, 0.3))
		var h2 := 84 + int(5.0 * sin(x * 0.05 + 1.0))
		c.rect(x, h2, 1, H - h2, Color(0.13, 0.17, 0.2))
	# the dungeon entrance behind
	c.rect(18, 70, 26, 18, Color(0.3, 0.3, 0.33))
	c.rect(24, 76, 14, 12, Color(0.05, 0.05, 0.07))
	c.ellipse(31, 76, 7, 4, Color(0.05, 0.05, 0.07))
	# grass blades
	for i in 40:
		var gx := rng.randi_range(0, W - 1)
		c.line(gx, 100, gx + rng.randi_range(-1, 1), 96, Color(0.25, 0.35, 0.25))
	# birds
	for i in 2:
		var bx := 60 + i * 20 + f * 2
		var by := 30 + i * 6
		c.line(bx - 3, by - (f % 2), bx, by, Color(0.15, 0.12, 0.15))
		c.line(bx, by, bx + 3, by - (f % 2), Color(0.15, 0.12, 0.15))
	# hero on the hill, sword on the back glowing
	_hero(c, 96, 92, f)
	c.line(92, 70, 101, 84, Color(0.55, 0.95, 1.0))
	_glow(c, 96, 78, 14.0, Color(0.55, 0.95, 1.0), 0.3)

# ---------------------------------------------------------------- bad endings
## The guard standing, lantern in hand (used by the time-out ending).
static func _standing_guard(c, gx: int, gy: int, f: int, lantern_lit: bool = true) -> void:
	c.ball(gx, gy - 18, 10.0, 13.0, Color(0.45, 0.2, 0.2))
	var step: int = [0, 1, 0, -1][f]
	c.rect(gx - 6, gy - 8, 4, 8 + step, Color(0.3, 0.15, 0.15))
	c.rect(gx + 2, gy - 8, 4, 8 - step, Color(0.3, 0.15, 0.15))
	c.ball(gx, gy - 36, 6.0, 6.0, Color(0.85, 0.7, 0.55))
	c.ball(gx, gy - 40, 7.0, 4.0, Color(0.6, 0.62, 0.68))
	c.rect(gx - 7, gy - 39, 14, 2, Color(0.5, 0.52, 0.58))
	c.rect(gx - 3, gy - 36, 1, 1, Color(0.1, 0.1, 0.1))
	c.rect(gx + 2, gy - 36, 1, 1, Color(0.1, 0.1, 0.1))
	c.line(gx + 9, gy - 24, gx + 15, gy - 16, Color(0.45, 0.2, 0.2), 2)
	if lantern_lit:
		_glow(c, gx + 16, gy - 12, 34.0 + f * 1.5, Color(1.0, 0.75, 0.35), 0.4)
	c.rect(gx + 13, gy - 16, 6, 8, Color(0.95, 0.75, 0.35) if lantern_lit else Color(0.4, 0.35, 0.3))
	c.rect(gx + 13, gy - 16, 6, 1, Color(0.3, 0.25, 0.2))

static func _fallen(c, f: int, rng: RandomNumberGenerator) -> void:
	_bricks(c, rng, Color(0.17, 0.17, 0.21), Color(0.07, 0.07, 0.1), 0, 70)
	_floor(c, rng, Color(0.11, 0.11, 0.14), 70)
	# the hero lying on the floor
	var cloak := Color(0.38, 0.4, 0.46)
	c.ellipse(86, 90, 18, 4, Color(0.03, 0.03, 0.05))
	c.ellipse(84, 86, 16, 5, cloak.darkened(0.15))
	c.ball(102, 84, 5.0, 4.5, cloak)
	c.ellipse(104, 84, 2.5, 2.5, Color(0.05, 0.05, 0.08))
	# the eye slit flickers out
	if f == 0 or f == 2:
		c.rect(104, 84, 2, 1, Color(0.55, 0.95, 1.0, 0.5 if f == 2 else 0.9))
	# sword dropped, its glow dying
	var a: float = [0.35, 0.25, 0.3, 0.15][f]
	_glow(c, 128, 92, 22.0, Color(0.55, 0.95, 1.0), a)
	c.line(116, 95, 140, 89, Color(0.75, 0.82, 0.85), 2)
	c.line(119, 96, 117, 91, Color(0.85, 0.7, 0.3), 1)
	# red embers of the last hit drifting away
	for i in 8:
		var ex := 70 + i * 6 + int(sin(f + i) * 2.0)
		var ey := int(fmod(80.0 - i * 7.0 - f * 3.0 + 100.0, 50.0)) + 30
		c.px(ex, ey, Color(0.9, 0.3, 0.2, 0.7))
	_vignette(c, 0.95)

static func _eyes(c, f: int, rng: RandomNumberGenerator) -> void:
	c.rect(0, 0, W, H, Color(0.02, 0.02, 0.03))
	# the dim sword in the middle, almost out
	_glow(c, 96, 74, 26.0 - f, Color(0.55, 0.95, 1.0), 0.22)
	c.line(84, 78, 108, 72, Color(0.45, 0.55, 0.6), 2)
	# eyes all around, blinking at different times
	var colors := [Color(1.0, 0.25, 0.2), Color(1.0, 0.8, 0.2), Color(0.6, 1.0, 0.4), Color(0.9, 0.4, 1.0)]
	for i in 16:
		var ex := rng.randi_range(8, W - 14)
		var ey := rng.randi_range(10, 70)
		if Vector2(ex - 96, ey - 70).length() < 30:
			continue
		if (i + f) % 5 == 0:
			continue   # blinking
		var col: Color = colors[i % colors.size()]
		var gap := rng.randi_range(4, 7)
		c.rect(ex, ey, 2, 1, col)
		c.rect(ex + gap, ey, 2, 1, col)
		_glow(c, ex + gap / 2.0, ey, 5.0, col, 0.15)
	# shapes creeping closer (bottom silhouettes)
	for i in 5:
		var sx := 20 + i * 38
		var sh := 14 + (i % 3) * 6 + (f % 2)
		c.ellipse(sx, H - 4, 14, sh, Color(0.05, 0.05, 0.07))

static func _guard_returns(c, f: int, rng: RandomNumberGenerator) -> void:
	# a long corridor in perspective, the guard walking toward you
	c.rect(0, 0, W, H, Color(0.04, 0.04, 0.06))
	for y in H:
		var t := absf(y - 50.0) / 58.0
		var half := int(lerpf(14, 110, t))
		var shade := Color(0.16, 0.15, 0.18).darkened(0.6 - t * 0.6)
		c.rect(96 - half, y, half * 2, 1, shade)
	for i in 8:
		var y := 50 + int(pow(i / 8.0, 1.6) * 58)
		c.rect(0, y, W, 1, Color(0.1, 0.1, 0.12))
	for side in [-1, 1]:
		for i in 4:
			var t := i / 4.0
			_torch(c, 96 + side * int(lerpf(20, 80, t)), int(lerpf(42, 20, t)), (f + i) % 4, Color(1.0, 0.6, 0.25))
	var scale_step := f
	_standing_guard(c, 96, 76 + scale_step, f)
	# "!" over his head
	var e := Color(1.0, 0.35, 0.25)
	c.rect(95, 22, 2, 7, e)
	c.rect(95, 31, 2, 2, e)
	_vignette(c, 0.8)

static func _caught(c, f: int, rng: RandomNumberGenerator) -> void:
	_bricks(c, rng, Color(0.2, 0.18, 0.18), Color(0.09, 0.08, 0.08), 0, 74)
	_floor(c, rng, Color(0.13, 0.12, 0.12), 74)
	# lantern light on the hero, a huge guard shadow on the wall
	c.ellipse(70, 46, 26, 40, Color(0.06, 0.05, 0.05))
	c.ball(70, 12, 12.0, 10.0, Color(0.06, 0.05, 0.05))
	_standing_guard(c, 140, 98, f)
	_glow(c, 60, 82, 30.0, Color(1.0, 0.75, 0.35), 0.35)
	# the hero frozen, hands up
	_hero(c, 60, 96, 0)
	c.line(53, 84, 50, 76, Color(0.38, 0.4, 0.46), 2)
	c.line(67, 84, 70, 76, Color(0.38, 0.4, 0.46), 2)
	# sweat drop / shock lines
	if f % 2 == 0:
		c.line(46, 70, 43, 66, Color(1, 1, 1, 0.8))
		c.line(74, 70, 77, 66, Color(1, 1, 1, 0.8))
	_vignette(c, 0.85)

static func _back_in_cell(c, f: int, rng: RandomNumberGenerator) -> void:
	_bricks(c, rng, Color(0.2, 0.22, 0.28), Color(0.1, 0.1, 0.14), 0, 78)
	_floor(c, rng, Color(0.13, 0.13, 0.17), 78)
	# rain through the window this time
	c.rect(120, 14, 24, 16, Color(0.06, 0.07, 0.1))
	for i in 8:
		var rx := 121 + (i * 3 + f * 5) % 22
		var ry := 15 + (i * 5 + f * 4) % 12
		c.line(rx, ry, rx - 1, ry + 3, Color(0.5, 0.6, 0.8, 0.7))
	for bx in [124, 130, 136, 142]:
		c.rect(bx, 14, 2, 16, Color(0.3, 0.3, 0.36))
	for i in 30:
		c.line(rng.randi_range(60, 110), rng.randi_range(86, 96), rng.randi_range(60, 110), rng.randi_range(86, 96), Color(0.55, 0.45, 0.2).darkened(rng.randf_range(0.0, 0.4)))
	_hero(c, 88, 92, f, true)
	# a brand-new lock on the bars, shining
	for bx in range(4, W, 22):
		c.rect(bx, 0, 3, H, Color(0.16, 0.16, 0.2))
		c.rect(bx, 0, 1, H, Color(0.32, 0.32, 0.38))
	c.rect(0, 6, W, 3, Color(0.16, 0.16, 0.2))
	c.rect(0, 58, W, 3, Color(0.16, 0.16, 0.2))
	c.rect(150, 54, 12, 12, Color(0.85, 0.7, 0.3))
	c.ring(156, 52, 4.0, 1.5, Color(0.7, 0.7, 0.75))
	c.rect(155, 58, 2, 4, Color(0.2, 0.15, 0.1))
	if f == 1:
		c.px(152, 56, Color(1, 1, 1))
		c.px(153, 55, Color(1, 1, 0.85))
	_vignette(c, 0.9)
