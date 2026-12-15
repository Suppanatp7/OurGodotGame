class_name Pickup extends Area2D

## A potion dropped by enemies. Built entirely in code (no .tscn) and drawn as
## 16x16 pixel art so it needs no image files. Swap in real art later by setting
## `texture_override` (or editing _potion_texture) — the behaviour stays the same.
## Layer "pickup"; mask "player".

enum Kind { HEAL, TRIPLE_SHOT, RAPID_FIRE, CARD }

const LIQUID_COLORS := {
	Kind.HEAL: Color(0.95, 0.15, 0.2),        # red
	Kind.TRIPLE_SHOT: Color(1.0, 0.78, 0.1),  # gold
	Kind.RAPID_FIRE: Color(0.2, 0.8, 1.0),    # cyan
	Kind.CARD: Color(0.8, 0.55, 1.0),         # purple: dropped by elites, opens a card pick
}
const PIXEL_SCALE := 5.0
const PICKUP_SOUND := preload("res://sprite/Audio/game-start-6104.mp3")

# 16x16 potion. o=outline c=cork g=glass h=highlight l=liquid d=dark liquid
const POTION_ART := [
	"......oooo......",
	"......occo......",
	"......occo......",
	".....oooooo.....",
	"......ogho......",
	"......oggo......",
	".....oggggo.....",
	"....oggggggo....",
	"...ogllllllgo...",
	"..ohllllllllgo..",
	"..ohllllllllgo..",
	"..ollllllllllo..",
	"..olllllllddlo..",
	"...oddddddddo...",
	"....oooooooo....",
	"................",
]

@export var kind: Kind = Kind.HEAL
@export var lifetime: float = 12.0
@export var texture_override: Texture2D

static var _textures := {}

var _taken := false
var _sprite: Sprite2D
var _glow: Sprite2D

static func random_kind() -> Kind:
	var r := randf()
	if r < 0.5:
		return Kind.HEAL
	elif r < 0.75:
		return Kind.TRIPLE_SHOT
	return Kind.RAPID_FIRE

## Safe to call from physics callbacks (adds the node deferred).
static func spawn(world: Node2D, global_pos: Vector2, pickup_kind: Kind) -> Pickup:
	var pickup := Pickup.new()
	pickup.kind = pickup_kind
	pickup.position = world.to_local(global_pos)
	world.add_child.call_deferred(pickup)
	return pickup

static func _potion_texture(liquid: Color) -> ImageTexture:
	var key := liquid.to_html()
	if _textures.has(key):
		return _textures[key]
	var palette := {
		"o": Color(0.08, 0.05, 0.1),
		"c": Color(0.55, 0.35, 0.15),
		"g": Color(0.85, 0.93, 1.0, 0.6),
		"h": Color(1, 1, 1),
		"l": liquid,
		"d": liquid.darkened(0.35),
	}
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in 16:
		var row: String = POTION_ART[y]
		for x in 16:
			var ch := row[x]
			if palette.has(ch):
				img.set_pixel(x, y, palette[ch])
	var tex := ImageTexture.create_from_image(img)
	_textures[key] = tex
	return tex

## A glowing card with a star, for elite drops.
static func _card_texture() -> ImageTexture:
	if _textures.has("card"):
		return _textures["card"]
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in range(1, 15):
		for x in range(3, 13):
			var edge := x == 3 or x == 12 or y == 1 or y == 14
			img.set_pixel(x, y, Color(0.12, 0.06, 0.2) if edge else Color(0.55, 0.3, 0.85))
	for y in range(3, 13):
		img.set_pixel(4, y, Color(0.8, 0.6, 1.0))
	for p in [Vector2i(8, 4), Vector2i(7, 6), Vector2i(8, 6), Vector2i(9, 6), Vector2i(5, 7), Vector2i(6, 7), Vector2i(7, 7), Vector2i(8, 7), Vector2i(9, 7), Vector2i(10, 7), Vector2i(7, 8), Vector2i(8, 8), Vector2i(9, 8), Vector2i(6, 9), Vector2i(7, 9), Vector2i(9, 9), Vector2i(10, 9), Vector2i(6, 10), Vector2i(10, 10), Vector2i(8, 5)]:
		img.set_pixel(p.x, p.y, Color(1.0, 0.9, 0.4))
	var tex := ImageTexture.create_from_image(img)
	_textures["card"] = tex
	return tex

static func _glow_texture() -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(1, 1, 1, 0.8))
	gradient.set_color(1, Color(1, 1, 1, 0))
	var tex := GradientTexture2D.new()
	tex.gradient = gradient
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	tex.width = 128
	tex.height = 128
	return tex

func _ready():
	add_to_group("pickup")
	collision_layer = 32  # layer 6 "pickup"
	collision_mask = 2    # player
	monitorable = false

	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 45.0
	shape.shape = circle
	add_child(shape)

	var color: Color = LIQUID_COLORS[kind]
	_glow = Sprite2D.new()
	_glow.texture = _glow_texture()
	_glow.modulate = Color(color, 0.7)
	_glow.scale = Vector2(1.1, 1.1)
	add_child(_glow)

	_sprite = Sprite2D.new()
	_sprite.texture = texture_override if texture_override else (_card_texture() if kind == Kind.CARD else _potion_texture(color))
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.scale = Vector2.ONE * PIXEL_SCALE
	add_child(_sprite)

	body_entered.connect(_on_body_entered)

	# Pop in
	scale = Vector2.ZERO
	create_tween().tween_property(self, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# Bob + glow pulse
	var bob := create_tween().set_loops()
	bob.tween_property(_sprite, "position:y", -10.0, 0.6).set_trans(Tween.TRANS_SINE)
	bob.tween_property(_sprite, "position:y", 0.0, 0.6).set_trans(Tween.TRANS_SINE)
	var pulse := create_tween().set_loops()
	pulse.tween_property(_glow, "scale", Vector2(1.35, 1.35), 0.6).set_trans(Tween.TRANS_SINE)
	pulse.tween_property(_glow, "scale", Vector2(1.1, 1.1), 0.6).set_trans(Tween.TRANS_SINE)
	# Blink for the last 3 s, then disappear
	get_tree().create_timer(maxf(lifetime - 3.0, 0.1), false).timeout.connect(_start_expiring)

func _start_expiring():
	if _taken:
		return
	var blink := create_tween().set_loops(10)
	blink.tween_property(self, "modulate:a", 0.2, 0.15)
	blink.tween_property(self, "modulate:a", 1.0, 0.15)
	blink.finished.connect(queue_free)

func _on_body_entered(body):
	if _taken or not body.has_method("apply_pickup"):
		return
	if not body.apply_pickup(kind):
		return  # e.g. heal at full HP: leave it on the ground
	_taken = true
	set_deferred("monitoring", false)
	var color: Color = LIQUID_COLORS[kind]
	Fx.burst(get_parent(), global_position, color, 20)
	Sfx.play(get_parent(), "pickup", -4.0)
	var tween := create_tween().set_parallel(true)
	tween.tween_property(self, "scale", Vector2(1.6, 1.6), 0.15)
	tween.tween_property(self, "modulate:a", 0.0, 0.15)
	tween.chain().tween_callback(queue_free)
