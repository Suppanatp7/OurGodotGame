class_name PixelArt extends RefCounted

## Procedural pixel art. Every new enemy, projectile, effect and upgrade icon is
## drawn here in code (no image files), frame by frame, then cached.
## Frames are small (24x24 for enemies) and shown scaled up with nearest filtering.
##
##   PixelArt.enemy_frames("slime")  -> SpriteFrames with "default", "attack", "enemydied"
##   PixelArt.bone_frames()          -> spinning bone projectile
##   PixelArt.explosion_frames()     -> fireball explosion
##   PixelArt.blade_texture()        -> orbit blade
##   PixelArt.icon("damage")         -> 16x16 upgrade icon

const OUTLINE := Color(0.07, 0.05, 0.09)

static var _cache := {}

# ---------------------------------------------------------------- raster helpers
class Canvas:
	var img: Image
	var w: int
	var h: int

	func _init(width: int, height: int) -> void:
		w = width
		h = height
		img = Image.create(w, h, false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 0))

	func px(x: int, y: int, c: Color) -> void:
		if x >= 0 and y >= 0 and x < w and y < h:
			img.set_pixel(x, y, c)

	func rect(x: int, y: int, rw: int, rh: int, c: Color) -> void:
		var r := Rect2i(x, y, rw, rh).intersection(Rect2i(0, 0, w, h))
		if r.has_area():
			img.fill_rect(r, c)

	func ellipse(cx: float, cy: float, rx: float, ry: float, c: Color) -> void:
		for y in range(int(floor(cy - ry)), int(ceil(cy + ry)) + 1):
			for x in range(int(floor(cx - rx)), int(ceil(cx + rx)) + 1):
				var dx := (x + 0.5 - cx) / rx
				var dy := (y + 0.5 - cy) / ry
				if dx * dx + dy * dy <= 1.0:
					px(x, y, c)

	## Ellipse lit from the top-left, with a small specular highlight.
	func ball(cx: float, cy: float, rx: float, ry: float, c: Color) -> void:
		for y in range(int(floor(cy - ry)), int(ceil(cy + ry)) + 1):
			for x in range(int(floor(cx - rx)), int(ceil(cx + rx)) + 1):
				var dx := (x + 0.5 - cx) / rx
				var dy := (y + 0.5 - cy) / ry
				if dx * dx + dy * dy > 1.0:
					continue
				var light := -(dx + dy) * 0.5
				var col := c.lightened(light * 0.45) if light > 0.0 else c.darkened(-light * 0.55)
				if (dx + 0.4) * (dx + 0.4) + (dy + 0.45) * (dy + 0.45) < 0.05:
					col = c.lightened(0.6)
				col.a = c.a
				px(x, y, col)

	func ring(cx: float, cy: float, r: float, thick: float, c: Color) -> void:
		for y in range(int(floor(cy - r)) - 1, int(ceil(cy + r)) + 2):
			for x in range(int(floor(cx - r)) - 1, int(ceil(cx + r)) + 2):
				var d := Vector2(x + 0.5 - cx, y + 0.5 - cy).length()
				if d <= r and d >= r - thick:
					px(x, y, c)

	func line(x0: float, y0: float, x1: float, y1: float, c: Color, thick: int = 1) -> void:
		var steps := int(maxf(absf(x1 - x0), absf(y1 - y0))) + 1
		for i in steps + 1:
			var t := float(i) / steps
			var x := int(round(lerpf(x0, x1, t)))
			var y := int(round(lerpf(y0, y1, t)))
			if thick <= 1:
				px(x, y, c)
			else:
				rect(x - thick / 2, y - thick / 2, thick, thick, c)

	## 1px outline around everything drawn so far.
	func outline(c: Color) -> Canvas:
		var src := img.duplicate()
		for y in h:
			for x in w:
				if src.get_pixel(x, y).a > 0.05:
					continue
				for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var q: Vector2i = Vector2i(x, y) + d
					if q.x >= 0 and q.y >= 0 and q.x < w and q.y < h:
						var a: float = src.get_pixel(q.x, q.y).a
						if a > 0.05:
							img.set_pixel(x, y, Color(c, c.a * minf(1.0, a * 1.3)))
							break
		return self

	func tex() -> ImageTexture:
		return ImageTexture.create_from_image(img)

static func _frames(anims: Dictionary) -> SpriteFrames:
	# anims: name -> [fps, loop, Array of textures]
	var sf := SpriteFrames.new()
	for anim_name in anims:
		if not sf.has_animation(anim_name):
			sf.add_animation(anim_name)
		sf.set_animation_speed(anim_name, anims[anim_name][0])
		sf.set_animation_loop(anim_name, anims[anim_name][1])
		for t in anims[anim_name][2]:
			sf.add_frame(anim_name, t)
	return sf

static func _cached(key: String, builder: Callable):
	if not _cache.has(key):
		_cache[key] = builder.call()
	return _cache[key]

# ---------------------------------------------------------------- enemies
static func enemy_frames(kind: String) -> SpriteFrames:
	match kind:
		"slime": return _cached("slime", _slime)
		"skeleton": return _cached("skeleton", _skeleton)
		"ghost": return _cached("ghost", _ghost)
		"bomber": return _cached("bomber", _bomber)
		"cultist": return _cached("cultist", _cultist)
		"mummy": return _cached("mummy", _mummy)
		"lich": return _cached("lich", _lich)
		"knight": return _cached("knight", _knight)
		"spider": return _cached("spider", _spider)
	push_warning("PixelArt: unknown enemy art '%s'" % kind)
	return _cached("slime", _slime)

static func _poof(size: int = 24) -> Array:
	var out := []
	for i in 4:
		var c := Canvas.new(size, size)
		var a := 0.9 - i * 0.22
		var r := 3.0 + i * 2.2
		var m := size / 2.0
		for k in 5:
			var ang := TAU * k / 5.0 + i * 0.4
			c.ball(m + cos(ang) * r, m + 3 + sin(ang) * r * 0.6, 3.2 - i * 0.4, 3.2 - i * 0.4, Color(0.75, 0.72, 0.78, a))
		out.append(c.tex())
	return out

static func _slime() -> SpriteFrames:
	var body := Color(0.38, 0.82, 0.32)
	var eye := Color(0.05, 0.12, 0.05)
	var walk := []
	for s in [1.0, 0.0, -1.0, 0.0]:
		var c := Canvas.new(24, 24)
		var rx: float = 8.5 + 1.5 * s
		var ry: float = 6.5 - 1.5 * s
		var lift := 2.0 if s < 0.0 else 0.0
		var cy: float = 21.0 - ry - lift
		c.ball(12, cy, rx, ry, body)
		c.ellipse(12, cy + ry * 0.35, rx * 0.45, ry * 0.3, body.darkened(0.25))   # core
		c.rect(int(12 - rx * 0.55), int(cy - ry * 0.55), 2, 1, Color(1, 1, 1, 0.9))
		var ey := int(cy - 1.0)
		c.rect(9, ey, 1, 2, eye)
		c.rect(14, ey, 1, 2, eye)
		c.outline(OUTLINE)
		walk.append(c.tex())
	var death := []
	for i in 4:
		var c := Canvas.new(24, 24)
		var a := 1.0 - i * 0.22
		c.ball(12, 20.5 - i * 0.3, 9.0 + i * 1.2, maxf(3.2 - i * 0.7, 0.9), Color(body, a))
		for k in 3:  # droplets flying out
			c.ellipse(12 + (k - 1) * (5 + i * 3), 16 - i * 2 + absf(k - 1) * i, 1.2, 1.2, Color(body, a))
		c.outline(Color(OUTLINE, a))
		death.append(c.tex())
	return _frames({"default": [8, true, walk], "attack": [8, true, walk], "enemydied": [7, false, death]})

static func _skeleton_frame(step: float, bob: int, arm_up: bool) -> ImageTexture:
	var bone := Color(0.9, 0.87, 0.78)
	var dark := Color(0.22, 0.18, 0.18)
	var c := Canvas.new(24, 24)
	var y0 := bob
	c.line(11, 17 + y0, 10 - step, 22, bone)
	c.line(13, 17 + y0, 14 + step, 22, bone)
	c.rect(int(9 - step), 22, 2, 1, bone)
	c.rect(int(14 + step), 22, 2, 1, bone)
	c.rect(10, 16 + y0, 5, 2, bone)
	c.line(12, 10 + y0, 12, 16 + y0, bone)
	for ry in [11, 13]:
		c.line(9, ry + y0, 15, ry + y0, bone)
	c.line(9, 11 + y0, 8 - step * 0.5, 16 + y0, bone)
	if arm_up:
		c.line(15, 11 + y0, 18, 5 + y0, bone)
		c.line(16, 3 + y0, 20, 5 + y0, bone, 2)    # bone about to be thrown
	else:
		c.line(15, 11 + y0, 16 + step * 0.5, 16 + y0, bone)
	c.ball(12, 6 + y0, 4.5, 4.0, bone)
	c.rect(10, 6 + y0, 2, 2, dark)
	c.rect(13, 6 + y0, 2, 2, dark)
	c.px(10, 6 + y0, Color(1, 0.25, 0.2))
	c.px(13, 6 + y0, Color(1, 0.25, 0.2))
	c.rect(11, 9 + y0, 3, 1, dark)
	c.outline(OUTLINE)
	return c.tex()

static func _skeleton() -> SpriteFrames:
	var walk := []
	for i in 4:
		walk.append(_skeleton_frame([-2.0, 0.0, 2.0, 0.0][i], [0, 1, 0, 1][i], false))
	var attack := [_skeleton_frame(0.0, 0, true), _skeleton_frame(0.0, 1, true)]
	var bone := Color(0.9, 0.87, 0.78)
	var death := []
	for k in 4:
		var c := Canvas.new(24, 24)
		var a := 1.0 if k < 3 else 0.6
		var col := Color(bone, a)
		c.line(5, 22, 11, 21 - (3 - k), col)       # scattered bones
		c.line(13, 22, 19, 20 + k / 2, col)
		c.line(8, 19 + k, 15, 21, col)
		c.ball(12 + k, 8 + k * 4, 4.0, 3.6, col)   # skull drops
		c.rect(10 + k, 8 + k * 4, 2, 2, Color(0.22, 0.18, 0.18, a))
		c.rect(13 + k, 8 + k * 4, 2, 2, Color(0.22, 0.18, 0.18, a))
		c.outline(Color(OUTLINE, a))
		death.append(c.tex())
	return _frames({"default": [7, true, walk], "attack": [6, true, attack], "enemydied": [6, false, death]})

static func _ghost_frame(phase: float, alpha: float, dy: int) -> ImageTexture:
	var body := Color(0.78, 0.88, 1.0, 0.9 * alpha)
	var face := Color(0.1, 0.1, 0.25, alpha)
	var c := Canvas.new(24, 24)
	c.rect(5, 9 + dy, 15, 8, body)
	for x in range(5, 20):
		var tail := 17 + int(round(2.0 * sin((x + phase) * 0.9)))
		c.rect(x, 16 + dy, 1, tail - 16 + 1, body)
	c.ball(12, 9 + dy, 7.0, 7.0, body)
	c.rect(9, 8 + dy, 2, 3, face)
	c.rect(14, 8 + dy, 2, 3, face)
	c.rect(11, 12 + dy, 3, 2, face)
	c.px(9, 8 + dy, Color(1, 1, 1, alpha))
	c.px(14, 8 + dy, Color(1, 1, 1, alpha))
	c.outline(Color(0.18, 0.25, 0.45, 0.9 * alpha))
	return c.tex()

static func _ghost() -> SpriteFrames:
	var walk := []
	for f in 4:
		walk.append(_ghost_frame(f * 1.6, 1.0, 0))
	var attack := [_ghost_frame(0.0, 0.55, 0), _ghost_frame(1.6, 0.3, 0)]
	var death := []
	for i in 4:
		death.append(_ghost_frame(i * 1.6, 1.0 - i * 0.25, -i * 2))
	return _frames({"default": [7, true, walk], "attack": [8, true, attack], "enemydied": [6, false, death]})

static func _bomber_frame(step: int, spark: int, armed: bool) -> ImageTexture:
	var c := Canvas.new(24, 24)
	var body := Color(0.85, 0.22, 0.15) if armed else Color(0.28, 0.27, 0.33)
	var feet := Color(0.15, 0.12, 0.12)
	c.rect(8 + step, 20, 3, 2, feet)
	c.rect(13 - step, 20, 3, 2, feet)
	c.ball(12, 14, 7.5, 7.0, body)
	c.rect(9, 13, 2, 2, Color(1, 0.85, 0.2))
	c.rect(13, 13, 2, 2, Color(1, 0.85, 0.2))
	c.line(8, 11, 11, 12, Color(0.05, 0.05, 0.05))
	c.line(16, 11, 13, 12, Color(0.05, 0.05, 0.05))
	c.rect(10, 6, 4, 2, Color(0.45, 0.45, 0.5))
	c.line(12, 6, 14, 3, Color(0.55, 0.4, 0.2))
	var sparks := [Color(1, 0.95, 0.4), Color(1, 0.55, 0.1), Color(1, 1, 1)]
	c.px(15, 2, sparks[spark % 3])
	c.px(14, 1, sparks[(spark + 1) % 3])
	c.px(16, 3, sparks[(spark + 2) % 3])
	c.px(16, 1, sparks[spark % 3])
	c.outline(OUTLINE)
	return c.tex()

static func _bomber() -> SpriteFrames:
	var walk := []
	for i in 4:
		walk.append(_bomber_frame([-1, 1, -1, 1][i], i, false))
	var armed := [_bomber_frame(0, 0, true), _bomber_frame(0, 1, false)]
	return _frames({"default": [10, true, walk], "attack": [14, true, armed], "enemydied": [10, false, _poof()]})

static func _cultist_frame(bob: int, orb_dy: int, casting: bool, eyes: bool, glow: float) -> ImageTexture:
	var robe := Color(0.42, 0.2, 0.58)
	var trim := Color(0.85, 0.7, 0.25)
	var hand := Color(0.85, 0.75, 0.7)
	var c := Canvas.new(24, 24)
	for y in range(9, 23):
		var hw := 3.0 + (y - 9) * 0.45
		c.rect(int(round(12 - hw)), y, int(round(hw * 2)), 1, robe.darkened(0.18 if y > 18 else 0.0))
	c.rect(6, 22, 12, 1, trim)
	c.line(12, 13, 12, 21, trim)
	c.ball(12, 7 + bob, 5.0, 5.0, robe)
	c.ellipse(12, 8 + bob, 3.0, 2.6, Color(0.05, 0.03, 0.08))
	if eyes:
		c.px(11, 8 + bob, Color(0.7, 1.0, 0.4))
		c.px(13, 8 + bob, Color(0.7, 1.0, 0.4))
	var orb := Color(1.0, 0.45, 0.95)
	if casting:
		c.rect(5, 6, 2, 2, hand)
		c.rect(17, 6, 2, 2, hand)
		c.line(7, 12, 6, 8, robe)
		c.line(17, 12, 18, 8, robe)
		c.ball(12, 1.5, 2.0 + glow, 2.0 + glow, orb)
		c.px(12, 1, Color(1, 1, 1))
	else:
		c.rect(6, 14, 2, 2, hand)
		c.rect(17, 14, 2, 2, hand)
		c.ball(19, 10 + orb_dy, 2.0, 2.0, orb)
		c.px(19, 10 + orb_dy, Color(1, 1, 1))
	c.outline(OUTLINE)
	return c.tex()

static func _cultist() -> SpriteFrames:
	var idle := []
	for i in 4:
		idle.append(_cultist_frame([0, 0, 1, 1][i], [0, -1, -2, -1][i], false, i != 3, 0.0))
	var cast := [_cultist_frame(0, 0, true, true, 0.0), _cultist_frame(0, 0, true, true, 1.0)]
	var death := []
	for k in 4:
		var c := Canvas.new(24, 24)
		var a := 1.0 - k * 0.2
		var robe := Color(0.42, 0.2, 0.58, a)
		c.ellipse(12, 21, 6 + k * 1.5, 3.0 - k * 0.4, robe)
		c.ball(12, 13 + k * 2.5, 5.0 - k * 0.6, 4.0 - k * 0.6, robe)
		c.ball(12 + k * 2, 8 - k * 2, 1.5, 1.5, Color(1.0, 0.45, 0.95, a))   # orb floats away
		c.outline(Color(OUTLINE, a))
		death.append(c.tex())
	return _frames({"default": [6, true, idle], "attack": [8, true, cast], "enemydied": [6, false, death]})

# Level 2 (crypt) enemies
static func _mummy_frame(step: float, bob: int, reach: bool) -> ImageTexture:
	var wrap := Color(0.82, 0.76, 0.6)
	var dark := wrap.darkened(0.35)
	var c := Canvas.new(24, 24)
	c.rect(int(9 - step), 17 + bob, 3, 6 - bob, wrap)
	c.rect(int(13 + step), 17 + bob, 3, 6 - bob, wrap)
	c.ball(12, 13 + bob, 5.0, 6.0, wrap)
	c.ball(12, 6 + bob, 4.0, 4.0, wrap)
	for y in [5, 9, 12, 15, 18]:
		c.line(7, y + bob, 17, y + 1 + bob, dark)
	c.px(10, 6 + bob, Color(1, 0.8, 0.2))
	c.px(14, 6 + bob, Color(1, 0.8, 0.2))
	var arm_y := 9 if reach else 13
	c.line(16, 11 + bob, 21, arm_y + bob, wrap, 2)
	c.line(8, 11 + bob, 3, arm_y + bob, wrap, 2)
	c.line(20, arm_y + bob + 1, 22, arm_y + bob + 3, dark)  # loose bandage
	c.outline(OUTLINE)
	return c.tex()

static func _mummy() -> SpriteFrames:
	var walk := []
	for i in 4:
		walk.append(_mummy_frame([-1.0, 0.0, 1.0, 0.0][i], [0, 1, 0, 1][i], i % 2 == 0))
	var death := []
	for k in 4:
		var c := Canvas.new(24, 24)
		var a := 1.0 - k * 0.22
		var wrap := Color(0.82, 0.76, 0.6, a)
		c.ellipse(12, 21, 7 + k, 2.5, wrap)
		c.ball(12, 14 + k * 2, 5.0 - k, 6.0 - k * 1.2, wrap)
		for s in 3:
			c.line(6 + s * 5, 21 - k * 2 - s, 8 + s * 5 + k, 23 - s, Color(0.6, 0.55, 0.42, a))
		c.outline(Color(OUTLINE, a))
		death.append(c.tex())
	return _frames({"default": [6, true, walk], "attack": [6, true, walk], "enemydied": [6, false, death]})

# Shield knight: dark armour, tall shield on its left (faces right; flip_h to face left)
static func _knight_frame(step: float, bob: int, guard: bool) -> ImageTexture:
	var steel := Color(0.48, 0.5, 0.58)
	var dark := steel.darkened(0.45)
	var c := Canvas.new(24, 24)
	c.rect(int(9 - step), 17 + bob, 3, 6 - bob, dark)
	c.rect(int(13 + step), 17 + bob, 3, 6 - bob, dark)
	c.ball(12, 13 + bob, 5.0, 5.5, steel)
	c.rect(9, 12 + bob, 7, 1, dark)
	c.ball(12, 6 + bob, 4.0, 4.2, steel)
	c.rect(9, 6 + bob, 7, 1, Color(0.05, 0.05, 0.08))           # visor slit
	c.px(13, 6 + bob, Color(1.0, 0.3, 0.2))
	c.rect(11, 1 + bob, 2, 2, Color(0.75, 0.2, 0.2))             # plume
	# spear arm (back)
	c.line(8, 12 + bob, 6, 3 + bob, Color(0.45, 0.32, 0.2))
	c.px(6, 2 + bob, Color(0.85, 0.88, 0.95))
	# shield (front, on the right side)
	var sx := 16 if guard else 15
	var shield := Color(0.62, 0.15, 0.18)
	c.rect(sx, 8 + bob, 5, 12, shield)
	c.rect(sx, 8 + bob, 5, 1, Color(0.85, 0.7, 0.3))
	c.rect(sx, 19 + bob, 5, 1, Color(0.85, 0.7, 0.3))
	c.rect(sx + 2, 10 + bob, 1, 8, Color(0.85, 0.7, 0.3))
	c.rect(sx + 1, 13 + bob, 3, 1, Color(0.85, 0.7, 0.3))
	c.outline(OUTLINE)
	return c.tex()

static func _knight() -> SpriteFrames:
	var walk := []
	for i in 4:
		walk.append(_knight_frame([-1.0, 0.0, 1.0, 0.0][i], [0, 1, 0, 1][i], false))
	var guard := [_knight_frame(0.0, 0, true), _knight_frame(0.0, 1, true)]
	var death := []
	for k in 4:
		var c := Canvas.new(24, 24)
		var a := 1.0 - k * 0.22
		c.ellipse(12, 21, 6 + k, 2.0, Color(0.48, 0.5, 0.58, a))
		c.rect(14 + k, 15 + k, 5, 7 - k, Color(0.62, 0.15, 0.18, a))   # dropped shield
		c.ball(9 - k, 18 + k, 3.5, 3.0, Color(0.48, 0.5, 0.58, a))     # helmet rolling
		c.outline(Color(OUTLINE, a))
		death.append(c.tex())
	return _frames({"default": [6, true, walk], "attack": [4, true, guard], "enemydied": [6, false, death]})

# Spider: black, red eyes, skittering legs
static func _spider_frame(leg: int, bob: int) -> ImageTexture:
	var body := Color(0.16, 0.13, 0.18)
	var c := Canvas.new(24, 24)
	for side in [-1, 1]:
		for k in 4:
			var lx: int = 12 + side * (5 + k)
			var off: int = (leg + k) % 2 * 2 - 1
			c.line(12 + side * 3, 14 + bob, lx, 11 + k * 2 + off + bob, body.lightened(0.15))
			c.line(lx, 11 + k * 2 + off + bob, lx + side * 2, 16 + k * 2 + bob, body.lightened(0.15))
	c.ball(12, 15 + bob, 5.0, 4.2, body)
	c.ball(12, 10 + bob, 3.5, 3.0, body.lightened(0.05))
	c.px(11, 10 + bob, Color(1, 0.2, 0.2))
	c.px(13, 10 + bob, Color(1, 0.2, 0.2))
	c.px(10, 11 + bob, Color(0.8, 0.15, 0.15))
	c.px(14, 11 + bob, Color(0.8, 0.15, 0.15))
	c.rect(11, 15 + bob, 3, 2, Color(0.75, 0.15, 0.2))           # red mark
	c.outline(OUTLINE)
	return c.tex()

static func _spider() -> SpriteFrames:
	var walk := []
	for i in 4:
		walk.append(_spider_frame(i, i % 2))
	var death := []
	for k in 4:
		var c := Canvas.new(24, 24)
		var a := 1.0 - k * 0.22
		var body := Color(0.16, 0.13, 0.18, a)
		c.ball(12, 17, 5.0, 3.5 - k * 0.6, body)
		for side in [-1, 1]:
			for j in 4:
				c.line(12 + side * 3, 17, 12 + side * (6 + j), 13 + j * 2 - k, body.lightened(0.15))
		c.outline(Color(OUTLINE, a))
		death.append(c.tex())
	return _frames({"default": [12, true, walk], "attack": [12, true, walk], "enemydied": [7, false, death]})

## A sticky web on the floor (left by spiders).
static func web_texture() -> Texture2D:
	return _cached("web", func():
		var c := Canvas.new(32, 32)
		var col := Color(0.9, 0.92, 0.95, 0.55)
		for k in 8:
			var a := TAU * k / 8.0
			c.line(16, 16, 16 + cos(a) * 15, 16 + sin(a) * 15, col)
		for r in [4.0, 8.0, 12.0]:
			c.ring(16, 16, r, 0.8, col)
		return c.tex())

# Second boss: the Lich (48x48)
static func _lich_frame(bob: int, cast: float, eye: float) -> ImageTexture:
	var robe := Color(0.16, 0.2, 0.3)
	var trim := Color(0.35, 0.9, 0.75)
	var bone := Color(0.88, 0.86, 0.8)
	var c := Canvas.new(48, 48)
	for y in range(16, 46):
		var hw := 7.0 + (y - 16) * 0.45
		c.rect(int(round(24 - hw)), y, int(round(hw * 2)), 1, robe.lightened(0.05 if (y / 3) % 2 == 0 else 0.0))
	c.rect(11, 45, 26, 1, trim)
	c.line(24, 22, 24, 44, trim)
	c.ball(24, 18 + bob, 9.0, 6.0, robe.lightened(0.1))           # shoulders
	c.ball(24, 11 + bob, 6.5, 6.5, bone)                           # skull
	c.rect(20, 10 + bob, 3, 3, Color(0.05, 0.05, 0.08))
	c.rect(26, 10 + bob, 3, 3, Color(0.05, 0.05, 0.08))
	c.px(21, 11 + bob, Color(0.4, 1, 0.85, eye))
	c.px(27, 11 + bob, Color(0.4, 1, 0.85, eye))
	c.rect(21, 15 + bob, 7, 1, Color(0.2, 0.18, 0.18))
	for i in 5:                                                    # crown
		c.line(18 + i * 3, 5 + bob, 18 + i * 3, 3 + bob - (i % 2) * 2, Color(0.9, 0.75, 0.25))
	c.rect(18, 5 + bob, 13, 2, Color(0.9, 0.75, 0.25))
	# staff with a soul gem
	c.line(40, 8 + bob, 40, 46, Color(0.4, 0.3, 0.2), 2)
	c.ball(40, 6 + bob, 3.0 + cast, 3.0 + cast, Color(0.3, 1.0, 0.8))
	c.px(39, 5 + bob, Color(1, 1, 1))
	c.line(33, 22 + bob, 39, 18 + bob, bone, 2)                    # hand on staff
	c.line(15, 22 + bob, 10, 28 + bob - int(cast * 6), bone, 2)
	c.outline(OUTLINE)
	return c.tex()

static func _lich() -> SpriteFrames:
	var idle := []
	for i in 4:
		idle.append(_lich_frame([0, 1, 2, 1][i], 0.0, 1.0))
	var cast := [_lich_frame(0, 1.0, 1.0), _lich_frame(-1, 2.0, 0.6)]
	return _frames({"default": [5, true, idle], "attack": [8, true, cast], "enemydied": [6, false, _poof(48)]})

# ---------------------------------------------------------------- projectiles / effects
static func bone_frames() -> SpriteFrames:
	return _cached("bone", func():
		var bone := Color(0.92, 0.89, 0.8)
		var frames := []
		for i in 4:
			var a := i * PI / 4.0
			var c := Canvas.new(14, 14)
			var d := Vector2(cos(a), sin(a)) * 4.0
			var n := Vector2(-d.y, d.x).normalized() * 1.3
			c.line(7 - d.x, 7 - d.y, 7 + d.x, 7 + d.y, bone, 2)
			for e in [-1.0, 1.0]:
				var p: Vector2 = Vector2(7, 7) + d * e * 1.1
				c.ball(p.x + n.x, p.y + n.y, 1.5, 1.5, bone)
				c.ball(p.x - n.x, p.y - n.y, 1.5, 1.5, bone)
			c.outline(OUTLINE)
			frames.append(c.tex())
		return _frames({"default": [14, true, frames]}))

static func soul_frames() -> SpriteFrames:
	return _cached("soul", func():
		var frames := []
		for i in 4:
			var c := Canvas.new(14, 14)
			c.ellipse(7, 7, 5.5, 5.5, Color(0.3, 1.0, 0.8, 0.35))
			c.ball(7, 7, 3.5 + (i % 2) * 0.5, 3.5 + (i % 2) * 0.5, Color(0.5, 1.0, 0.85))
			c.px(6, 6, Color(1, 1, 1))
			c.px(int(7 + cos(i * PI / 2) * 5), int(7 + sin(i * PI / 2) * 5), Color(0.8, 1, 0.95))
			frames.append(c.tex())
		return _frames({"default": [12, true, frames]}))

static func explosion_frames() -> SpriteFrames:
	return _cached("explosion", func():
		var frames := []
		for i in 7:
			var t := i / 6.0
			var c := Canvas.new(32, 32)
			var r := 4.0 + 11.0 * t
			if i >= 2:  # smoke puffs
				for k in 7:
					var ang := TAU * k / 7.0 + t
					c.ball(16 + cos(ang) * r * 0.9, 16 + sin(ang) * r * 0.9, 3.0 + t * 2, 3.0 + t * 2, Color(0.35, 0.32, 0.35, 0.9 - t * 0.8))
			if i < 6:
				c.ellipse(16, 16, r, r, Color(1.0, 0.45, 0.1, 1.0 - t * 0.5))
				c.ellipse(16, 16, r * 0.68, r * 0.68, Color(1.0, 0.78, 0.2, 1.0 - t * 0.4))
				c.ellipse(16, 16, r * 0.38, r * 0.38, Color(1.0, 1.0, 0.85, 1.0 - t))
			frames.append(c.tex())
		return _frames({"default": [16, false, frames]}))

static func blade_texture() -> Texture2D:
	return _cached("blade", func():
		var c := Canvas.new(16, 16)
		var steel := Color(0.8, 0.85, 0.95)
		for k in 4:
			var a := k * PI / 2.0
			var tip := Vector2(8, 8) + Vector2(cos(a), sin(a)) * 7.0
			var side := Vector2(8, 8) + Vector2(cos(a + 0.6), sin(a + 0.6)) * 3.0
			c.line(8, 8, tip.x, tip.y, steel, 2)
			c.line(side.x, side.y, tip.x, tip.y, steel.darkened(0.25))
		c.ball(8, 8, 2.5, 2.5, Color(0.55, 0.85, 1.0))
		c.outline(OUTLINE)
		return c.tex())

static func dust_texture() -> Texture2D:
	return _cached("dust", func():
		var c := Canvas.new(8, 8)
		c.ellipse(4, 4, 3.5, 3.0, Color(0.8, 0.78, 0.74, 0.8))
		c.ellipse(3, 3, 1.5, 1.2, Color(0.95, 0.93, 0.9, 0.9))
		return c.tex())

# ---------------------------------------------------------------- player sword
## The hero's sword, pointing right, grip at the left edge (pivot there).
static func sword_texture() -> Texture2D:
	return _cached("sword", func():
		var c := Canvas.new(36, 11)
		var steel := Color(0.82, 0.88, 0.96)
		var edge := Color(0.55, 0.95, 1.0)      # the blade glows with light
		c.rect(0, 4, 6, 3, Color(0.35, 0.22, 0.14))      # grip
		c.px(1, 5, Color(0.5, 0.33, 0.2))
		c.px(4, 5, Color(0.5, 0.33, 0.2))
		c.ball(0.5, 5.5, 1.6, 1.6, Color(0.85, 0.7, 0.25))   # pommel
		c.rect(6, 1, 3, 9, Color(0.85, 0.7, 0.25))       # crossguard
		c.px(7, 5, Color(0.4, 0.9, 1.0))                  # gem
		c.rect(9, 3, 23, 5, steel)                        # blade
		c.rect(9, 3, 23, 1, steel.lightened(0.4))
		c.rect(9, 7, 23, 1, steel.darkened(0.25))
		c.rect(10, 5, 20, 1, edge)                        # glowing fuller
		for i in 3:                                       # tip
			c.rect(32 + i, 4 + i / 2, 1, 3 - i, steel)
		c.px(35, 5, edge)
		c.outline(OUTLINE)
		return c.tex())

## Crescent slash, 5 frames sweeping clockwise and fading. Faces right.
static func slash_frames() -> SpriteFrames:
	return _cached("slash", func():
		var frames := []
		for f in 5:
			var c := Canvas.new(48, 48)
			var t := f / 4.0
			var start := -1.15 + t * 0.5
			var finish := start + 1.4 + t * 0.9
			for y in 48:
				for x in 48:
					var v := Vector2(x + 0.5 - 24.0, y + 0.5 - 24.0)
					var d := v.length()
					var a := v.angle()
					if a < start or a > finish:
						continue
					var along := (a - start) / (finish - start)       # 0 tail .. 1 head
					var thick := 2.0 + 6.0 * along
					var r := 21.0
					if d > r or d < r - thick:
						continue
					var inner := (r - d) / thick
					var col := Color(0.75, 0.97, 1.0).lerp(Color(0.35, 0.75, 1.0), inner)
					col.a = (0.25 + 0.75 * along) * (1.0 - t * 0.85)
					if d > r - 1.5:
						col = Color(1, 1, 1, col.a)
					c.px(x, y, col)
			frames.append(c.tex())
		return _frames({"default": [30, false, frames]}))

## Muzzle flash for the right-click shot: a cyan star that pops and fades.
## Points along +x (rotate it to the aim).
static func muzzle_frames() -> SpriteFrames:
	return _cached("muzzle", func():
		var frames := []
		for f in 4:
			var c := Canvas.new(24, 24)
			var t := f / 3.0
			var size := 10.0 - t * 5.0
			var a := 1.0 - t * 0.7
			var glow := Color(0.45, 0.85, 1.0, 0.5 * a)
			c.ball(12, 12, size * 0.8, size * 0.8, glow)
			c.line(12, 12, 12 + size * 1.2, 12, Color(0.85, 0.97, 1.0, a), 3)
			c.line(12, 12 - size * 0.7, 12, 12 + size * 0.7, Color(0.6, 0.9, 1.0, a * 0.8), 1)
			c.line(12 + size * 0.5, 12 - size * 0.5, 12 + size * 0.5, 12 + size * 0.5, Color(0.6, 0.9, 1.0, a * 0.6), 1)
			c.ball(12, 12, size * 0.35 + 1, size * 0.35 + 1, Color(1, 1, 1, a))
			frames.append(c.tex())
		return _frames({"default": [24, false, frames]}))

# ---------------------------------------------------------------- upgrade icons
static func icon(id: String) -> Texture2D:
	return _cached("icon_" + id, func(): return _draw_icon(id))

static func _draw_icon(id: String) -> Texture2D:
	var c := Canvas.new(16, 16)
	match id:
		"damage":   # a sharp glowing shot
			c.line(1, 14, 8, 7, Color(0.4, 0.7, 1.0, 0.6), 2)
			c.ball(10, 5, 3.5, 3.5, Color(0.55, 0.85, 1.0))
			c.px(9, 4, Color(1, 1, 1))
			c.line(13, 1, 15, 0, Color(1, 1, 1))
			c.line(14, 3, 15, 3, Color(1, 1, 1))
		"firerate": # stopwatch
			c.ring(8, 9, 6.5, 2.0, Color(1.0, 0.85, 0.25))
			c.ellipse(8, 9, 4.6, 4.6, Color(0.95, 0.95, 0.9))
			c.rect(7, 1, 3, 2, Color(1.0, 0.85, 0.25))
			c.line(8, 9, 8, 5, Color(0.1, 0.1, 0.1))
			c.line(8, 9, 11, 10, Color(0.85, 0.2, 0.2))
		"sword":
			c.line(3, 13, 13, 3, Color(0.82, 0.88, 0.96), 2)
			c.line(5, 11, 12, 4, Color(0.55, 0.95, 1.0))
			c.line(2, 10, 6, 14, Color(0.85, 0.7, 0.25), 2)
			c.rect(1, 14, 2, 2, Color(0.45, 0.28, 0.16))
			c.px(14, 2, Color(1, 1, 1))
		"lock":
			c.ring(8, 6, 4.0, 1.6, Color(0.75, 0.75, 0.8))
			c.rect(3, 7, 11, 8, Color(0.85, 0.7, 0.3))
			c.rect(3, 7, 11, 1, Color(1.0, 0.88, 0.5))
			c.rect(7, 9, 3, 2, Color(0.2, 0.15, 0.1))
			c.rect(8, 11, 1, 2, Color(0.2, 0.15, 0.1))
		"blink", "phantom":   # shadow step: a figure with violet afterimages
			for k in 3:
				var col := Color(0.65, 0.4, 1.0, 0.3 + k * 0.3)
				c.ball(3 + k * 4, 6, 2.2, 2.2, col)
				c.rect(1 + k * 4, 8, 5, 6, col)
			c.ball(12, 5, 2.6, 2.6, Color(0.85, 0.75, 1.0))
			c.rect(10, 8, 5, 7, Color(0.85, 0.75, 1.0))
			c.px(12, 5, Color(0.55, 0.95, 1.0))
		"storm":    # forked lightning
			var b := Color(0.55, 0.85, 1.0)
			c.line(11, 0, 6, 7, b, 2)
			c.line(6, 7, 10, 8, b, 2)
			c.line(10, 8, 4, 15, b, 2)
			c.line(8, 10, 13, 13, Color(0.85, 0.95, 1.0))
			c.px(10, 8, Color(1, 1, 1))
		"radiance": # sun burst
			var g := Color(1.0, 0.88, 0.45)
			for k in 8:
				var a := k * PI / 4.0
				c.line(8 + cos(a) * 4, 8 + sin(a) * 4, 8 + cos(a) * 7.5, 8 + sin(a) * 7.5, g)
			c.ball(8, 8, 3.8, 3.8, Color(1.0, 0.95, 0.7))
			c.px(7, 7, Color(1, 1, 1))
		"split":
			for p in [Vector2(3, 4), Vector2(8, 2), Vector2(13, 4)]:
				c.line(8, 14, p.x, p.y, Color(0.4, 0.6, 0.9))
				c.ball(p.x, p.y, 2.2, 2.2, Color(0.5, 0.85, 1.0))
		"pierce":
			c.ring(8, 8, 6, 1.6, Color(0.95, 0.35, 0.35))
			c.line(1, 8, 14, 8, Color(0.85, 0.88, 0.95), 2)
			c.line(11, 5, 14, 8, Color(0.85, 0.88, 0.95), 2)
			c.line(11, 11, 14, 8, Color(0.85, 0.88, 0.95), 2)
		"big":
			c.ball(8, 8, 6.5, 6.5, Color(0.45, 0.75, 1.0))
		"speed":
			c.rect(5, 2, 4, 8, Color(0.55, 0.35, 0.2))
			c.rect(5, 10, 8, 3, Color(0.45, 0.28, 0.15))
			c.line(1, 4, 4, 4, Color(1, 1, 1))
			c.line(0, 7, 4, 7, Color(1, 1, 1))
			c.line(1, 10, 4, 10, Color(1, 1, 1))
		"dash":
			var cyan := Color(0.45, 0.9, 1.0)
			c.line(2, 3, 7, 8, cyan, 2)
			c.line(7, 8, 2, 13, cyan, 2)
			c.line(8, 3, 13, 8, cyan, 2)
			c.line(13, 8, 8, 13, cyan, 2)
		"inferno":
			c.ball(8, 10, 5.0, 5.0, Color(1.0, 0.45, 0.1))
			c.line(8, 1, 8, 7, Color(1.0, 0.45, 0.1), 2)
			c.line(4, 4, 5, 8, Color(1.0, 0.45, 0.1), 2)
			c.line(12, 4, 11, 8, Color(1.0, 0.45, 0.1), 2)
			c.ball(8, 11, 2.8, 2.8, Color(1.0, 0.85, 0.3))
		"vitality":
			var red := Color(0.95, 0.2, 0.25)
			c.ball(5, 6, 3.6, 3.6, red)
			c.ball(11, 6, 3.6, 3.6, red)
			for y in range(7, 15):
				var hw := int(7 - (y - 7))
				c.rect(8 - hw, y, hw * 2, 1, red.darkened(0.05 * (y - 7)))
			c.px(4, 4, Color(1, 1, 1))
		"vampire":
			c.ball(8, 10, 4.5, 4.5, Color(0.65, 0.05, 0.1))
			c.line(8, 2, 5, 8, Color(0.65, 0.05, 0.1), 2)
			c.line(8, 2, 11, 8, Color(0.65, 0.05, 0.1), 2)
			c.px(6, 9, Color(1, 0.6, 0.6))
		"orbit":
			c.ring(8, 8, 6.5, 1.0, Color(0.6, 0.7, 0.85, 0.7))
			c.ball(8, 8, 2.5, 2.5, Color(0.8, 0.8, 0.85))
			c.line(12, 1, 14, 6, Color(0.85, 0.9, 1.0), 2)
			c.line(11, 4, 15, 3, Color(0.85, 0.9, 1.0), 2)
	c.outline(OUTLINE)
	return c.tex()
