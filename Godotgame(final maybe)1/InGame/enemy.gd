extends CharacterBody2D

## One script, many enemy types. The wave spawner calls apply_type() before
## adding the enemy to the tree; an enemy placed by hand in a scene is a "bat".
##   bat      - the original enemy
##   runner   - small, red, fast, fragile
##   tank     - big, purple, slow, lots of HP, hits hard, barely knocked back
##   shooter  - green bat, keeps its distance and fires slow bullets
##   slime    - hops toward you; splits into 2 small slimes when it dies
##   skeleton - keeps its distance and throws spinning bones
##   ghost    - floats through walls and pillars, fades out and reappears next to you
##   bomber   - rushes you, lights up, then explodes (also hurts other enemies)
##   cultist  - hangs back and summons bats
##   mummy    - (level 2) slow, tough, grabs and slows you
##   knight   - (level 3) shield in front blocks 80% of damage: hit it from
##              behind, while it's stunned, or with skills that hit everywhere
##   spider   - (level 3) fast and twitchy, leaves webs that slow you
## Types with "art" use code-drawn pixel art from PixelArt instead of the bat sprite.

const TYPES := {
	"bat": {},
	"runner": {
		"speed": 260.0, "healthMax": 50.0, "contact_damage": 15.0,
		"tint": Color(1.0, 0.45, 0.45), "size_mult": 0.7,
	},
	"tank": {
		"speed": 60.0, "healthMax": 320.0, "contact_damage": 40.0, "knockback_strength": 120.0,
		"tint": Color(0.75, 0.5, 1.0), "size_mult": 1.5, "drop_chance": 0.6,
	},
	"shooter": {
		"speed": 140.0, "healthMax": 80.0, "contact_damage": 10.0,
		"tint": Color(0.45, 1.0, 0.5), "size_mult": 0.9,
		"shoot_interval": 2.2, "preferred_distance": 550.0,
	},
	"slime": {
		"art": "slime", "speed": 230.0, "healthMax": 120.0, "contact_damage": 20.0,
		"behavior": "hop", "splits": true,
	},
	"slime_small": {
		"art": "slime", "speed": 260.0, "healthMax": 40.0, "contact_damage": 10.0,
		"behavior": "hop", "size_mult": 0.55, "drop_chance": 0.05,
	},
	"skeleton": {
		"art": "skeleton", "speed": 120.0, "healthMax": 110.0, "contact_damage": 15.0,
		"behavior": "thrower", "shoot_interval": 2.0, "preferred_distance": 480.0,
		"bullet_damage": 35.0, "bullet_speed": 650.0,
	},
	"ghost": {
		"art": "ghost", "speed": 150.0, "healthMax": 90.0, "contact_damage": 25.0,
		"behavior": "ghost", "knockback_strength": 250.0,
	},
	"bomber": {
		"art": "bomber", "speed": 300.0, "healthMax": 60.0, "contact_damage": 0.0,
		"behavior": "bomber", "drop_chance": 0.1,
	},
	"cultist": {
		"art": "cultist", "speed": 110.0, "healthMax": 150.0, "contact_damage": 10.0,
		"behavior": "summoner", "preferred_distance": 650.0, "drop_chance": 0.5,
	},
	"knight": {
		"art": "knight", "speed": 95.0, "healthMax": 220.0, "contact_damage": 30.0,
		"behavior": "shield", "knockback_strength": 80.0, "size_mult": 1.1, "drop_chance": 0.4,
	},
	"spider": {
		"art": "spider", "speed": 330.0, "healthMax": 70.0, "contact_damage": 15.0,
		"behavior": "spider", "size_mult": 0.85, "drop_chance": 0.15,
	},
	"mummy": {
		"art": "mummy", "speed": 85.0, "healthMax": 260.0, "contact_damage": 30.0,
		"knockback_strength": 150.0, "size_mult": 1.15, "slows_player": true, "drop_chance": 0.35,
	},
}

const ART_SCALE := 8.0                      # 24 px art -> ~190 px, like the bat sprite
const ART_OFFSET := Vector2(-9, 26)          # line the art up with the collision circle
const BOMB_RADIUS := 260.0
const BOMB_DAMAGE := 70.0
const BOMB_ENEMY_DAMAGE := 90.0

@export var enemy_type: String = "bat"
@export var speed: float = 100.0
@export var stop_distance: float = 20.0

@export var healthMax: float = 100
@export var knockback_strength: float = 600.0  #boucne
@export var contact_damage: float = 20.0
@export var death_anim_time: float = 1.0
@export var contact_cooldown: float = 0.8   # seconds between contact hits
@export var player_knockback: float = 1400.0
@export_range(0.0, 1.0) var drop_chance: float = 0.2  # chance to drop a potion on death
@export var tint: Color = Color.WHITE
@export var size_mult: float = 1.0

@export_group("Shooter")
@export var shoot_interval: float = 0.0       # 0 = doesn't shoot
@export var preferred_distance: float = 0.0   # 0 = walks straight at the player
@export var bullet_damage: float = 40.0
@export var bullet_speed: float = 600.0

# Set by apply_type()
var art: String = ""
var behavior: String = ""
var splits := false
var slows_player := false

@onready var currentHealth: float = healthMax

@onready var sprite = $AnimatedSprite2D
@onready var player = get_tree().get_first_node_in_group("player")
@onready var hitbox = get_node_or_null("Hitbox")  # หา Hitbox

const BULLET_SCENE := preload("res://InGame/BossBullet.tscn")

var is_dead := false
var _shoot_timer := 0.0
var _strafe_sign := 1.0
var _knockback := Vector2.ZERO
var _contact_cd := 0.0
var _action_timer := 0.0    # hop / teleport / summon / fuse timers
var _busy := 0.0            # seconds left in a special action (casting, fading, fuse)
var _hop_phase := 0.0
var _pending_number := 0.0  # damage hits in the same frame show one merged number
var _exploded := false
var _stun := 0.0            # lightning / radiant burst
var elite := false          # tougher, glowing gold, drops a bonus card
var _facing := Vector2.RIGHT   # knight: where its shield points (turns slowly)
var _zig := 0.0                # spider: zig-zag phase

## Elite version: bigger, 3x HP, hits harder, drops an upgrade card. Call before add_child().
func make_elite() -> void:
	elite = true
	healthMax *= 3.0
	contact_damage *= 1.3
	bullet_damage *= 1.3
	size_mult *= 1.3
	drop_chance = 0.0
	knockback_strength *= 0.5

## Freeze in place for a moment (still takes knockback).
func stun(seconds: float) -> void:
	if is_dead:
		return
	_stun = maxf(_stun, seconds)
	sprite.self_modulate = Color(0.6, 0.85, 1.0)

## Copy a preset from TYPES onto this enemy. Call before add_child().
func apply_type(type_name: String) -> void:
	enemy_type = type_name
	for key in TYPES.get(type_name, {}):
		set(key, TYPES[type_name][key])

func _ready():
	add_to_group("enemy")
	if art != "":
		sprite.sprite_frames = PixelArt.enemy_frames(art)
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sprite.scale = Vector2.ONE * ART_SCALE
		sprite.position = ART_OFFSET
	sprite.modulate = tint
	scale *= size_mult
	sprite.play("default")
	_shoot_timer = randf_range(0.5, maxf(shoot_interval, 0.5))
	_action_timer = randf_range(1.5, 3.0)
	_hop_phase = randf() * TAU
	_strafe_sign = 1.0 if randf() < 0.5 else -1.0
	if elite:
		_add_elite_aura()
	if behavior == "ghost":
		collision_mask = 0              # drifts through walls and pillars
		sprite.modulate.a = 0.85
	if player == null:
		push_warning("Enemy: player not found in group 'player'")

	if hitbox == null:
		push_warning("Enemy: Hitbox node not found")

func _add_elite_aura() -> void:
	var aura := Sprite2D.new()
	aura.texture = Pickup._glow_texture()
	aura.modulate = Color(1.0, 0.8, 0.25, 0.55)
	aura.scale = Vector2(2.4, 2.0)
	aura.position = Vector2(0, 30)
	aura.z_index = -1
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	aura.material = add
	add_child(aura)
	move_child(aura, 0)
	var pulse := aura.create_tween().set_loops()
	pulse.tween_property(aura, "modulate:a", 0.25, 0.5).set_trans(Tween.TRANS_SINE)
	pulse.tween_property(aura, "modulate:a", 0.6, 0.5).set_trans(Tween.TRANS_SINE)
	var tag := UiStyle.label("ELITE", 34, Color(1.0, 0.82, 0.3))
	tag.add_theme_constant_override("outline_size", 10)
	tag.size = Vector2(200, 40)
	tag.position = Vector2(-100, -150)
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.scale = Vector2.ONE * 1.6 / maxf(absf(scale.x), 0.1)
	tag.position = Vector2(-100, -150) * Vector2(1.6, 1.0) / maxf(absf(scale.x), 0.1) + Vector2(0, 0)
	add_child(tag)

func _has_player() -> bool:
	return is_instance_valid(player)

func _physics_process(delta):
	if is_dead or not _has_player():
		return
	var to_player: Vector2 = player.global_position - global_position
	var distance := to_player.length()
	var dir := to_player.normalized()
	if _stun > 0.0:
		_stun -= delta
		velocity = _knockback
		_knockback = _knockback.move_toward(Vector2.ZERO, 3000.0 * delta)
		move_and_slide()
		if _stun <= 0.0:
			sprite.self_modulate = Color.WHITE
		return
	_busy = maxf(_busy - delta, 0.0)
	_action_timer -= delta

	velocity = _move_for_behavior(dir, distance, delta)
	if art != "" and behavior != "shield" and absf(velocity.x) > 5.0:
		sprite.flip_h = velocity.x < 0.0
	velocity += _knockback
	_knockback = _knockback.move_toward(Vector2.ZERO, 3000.0 * delta)
	move_and_slide()
	_check_contact(delta)

	if shoot_interval > 0.0 and player.get("is_alive"):
		_shoot_timer -= delta
		if _shoot_timer <= 0.0 and distance < 1200.0:
			_shoot_timer = shoot_interval
			if behavior == "thrower":
				_throw_bone(dir)
			else:
				_shoot(dir)

func _keep_range(dir: Vector2, distance: float) -> Vector2:
	if distance > preferred_distance + 80.0:
		return dir * speed
	elif distance < preferred_distance - 80.0:
		return -dir * speed
	return dir.orthogonal() * speed * 0.5 * _strafe_sign

func _move_for_behavior(dir: Vector2, distance: float, delta: float) -> Vector2:
	match behavior:
		"hop":
			# Squash, leap, land: moves only in the air part of each hop.
			_hop_phase += delta * 5.0
			var s := sin(_hop_phase)
			sprite.scale = Vector2.ONE * ART_SCALE * Vector2(1.0 - s * 0.12, 1.0 + s * 0.12)
			return dir * speed * maxf(s, 0.0) * 1.6
		"thrower":
			_play("attack" if _shoot_timer < 0.35 else "default")
			return _keep_range(dir, distance) * (0.3 if _shoot_timer < 0.35 else 1.0)
		"ghost":
			if _busy > 0.0:
				return Vector2.ZERO
			if _action_timer <= 0.0 and distance > 250.0:
				_action_timer = randf_range(3.5, 5.0)
				_teleport()
				return Vector2.ZERO
			_play("default")
			sprite.position.y = ART_OFFSET.y + sin(Time.get_ticks_msec() * 0.006) * 10.0
			return dir * speed
		"bomber":
			if _busy > 0.0:
				return Vector2.ZERO
			if distance < 190.0 and _action_timer > -100.0:
				_light_fuse()
				return Vector2.ZERO
			_play("default")
			return dir * speed
		"shield":
			# turns toward you slowly: circle around it (or blink) to hit its back
			_facing = _facing.slerp(dir, minf(1.0, delta * 1.4)).normalized()
			sprite.flip_h = _facing.x < 0.0
			_play("attack" if distance < 260.0 else "default")
			return dir * speed * (0.6 if distance < 260.0 else 1.0)
		"spider":
			_zig += delta * 9.0
			if _action_timer <= 0.0:
				_action_timer = randf_range(3.5, 5.0)
				_lay_web()
			_play("default")
			return (dir + dir.orthogonal() * sin(_zig) * 0.9).normalized() * speed
		"summoner":
			if _busy > 0.0:
				_play("attack")
				return Vector2.ZERO
			_play("default")
			if _action_timer <= 0.0:
				_action_timer = randf_range(6.0, 8.0)
				_summon()
			return _keep_range(dir, distance)
	_play("default")
	if preferred_distance > 0.0:
		# Shooter: hold range, back off if the player gets close, strafe otherwise.
		return _keep_range(dir, distance)
	elif distance > stop_distance:
		return dir * speed
	return Vector2.ZERO

func _play(anim: String) -> void:
	if sprite.animation != anim:
		sprite.play(anim)

# ---------------------------------------------------------------- special attacks
func _shoot(dir: Vector2) -> void:
	var bullet = BULLET_SCENE.instantiate()
	bullet.position = position
	bullet.direction = dir
	bullet.speed = bullet_speed
	bullet.bullet_damage = bullet_damage
	bullet.scale = Vector2(0.6, 0.6)
	bullet.modulate = Color(0.6, 1.0, 0.6)
	get_parent().add_child(bullet)

func _throw_bone(dir: Vector2) -> void:
	var bone = BULLET_SCENE.instantiate()
	bone.position = position + Vector2(10, -30)
	bone.direction = dir
	bone.speed = bullet_speed
	bone.bullet_damage = bullet_damage
	bone.impact_color = Color(0.95, 0.92, 0.82)
	get_parent().add_child(bone)
	var art_sprite: AnimatedSprite2D = bone.get_node("AnimatedSprite2D")
	art_sprite.sprite_frames = PixelArt.bone_frames()
	art_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	art_sprite.scale = Vector2(5, 5)
	art_sprite.position = Vector2.ZERO
	art_sprite.play("default")

func _teleport() -> void:
	_busy = 0.9
	_play("attack")
	var tween := create_tween()
	tween.tween_property(sprite, "modulate:a", 0.0, 0.35)
	tween.tween_callback(func():
		if is_dead or not _has_player():
			return
		var game = get_parent()
		var angle := randf() * TAU
		var target: Vector2 = player.global_position + Vector2.RIGHT.rotated(angle) * 230.0
		if game and "map" in game and game.map:
			target = game.to_global(game.map.clamp_point(game.to_local(target)))
		Fx.burst(get_parent(), global_position, Color(0.7, 0.8, 1.0), 10, 160.0, 0.4)
		global_position = target
		Fx.burst(get_parent(), global_position, Color(0.7, 0.8, 1.0), 10, 160.0, 0.4))
	tween.tween_property(sprite, "modulate:a", 0.85, 0.35)

func _lay_web() -> void:
	var game = get_parent()
	if game == null:
		return
	var web := Sprite2D.new()
	web.texture = PixelArt.web_texture()
	web.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	web.scale = Vector2(6, 6)
	web.z_index = -4
	web.set_script(preload("res://InGame/web.gd"))
	game.add_child(web)
	web.global_position = global_position + Vector2(0, 30)

func _light_fuse() -> void:
	_action_timer = -1000.0   # only once
	_busy = 0.75
	_play("attack")
	Fx.float_text(get_parent(), global_position + Vector2(0, -90), "!", Color(1, 0.4, 0.2))
	var tween := create_tween()
	tween.tween_property(sprite, "scale", sprite.scale * 1.3, 0.75).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	get_tree().create_timer(0.75, false).timeout.connect(_explode)

## Each kind of enemy dies with its own sound.
func death_sound() -> String:
	match enemy_type:
		"bat": return "die_bat"
		"slime", "slime_small": return "die_slime"
		"skeleton", "mummy": return "die_bone"
		"ghost", "cultist": return "die_ghost"
		"spider": return "die_slime"
		"knight": return "die_bone"
	return "die"

func _explode() -> void:
	if _exploded or not is_inside_tree():
		return
	_exploded = true
	var world := get_parent()
	var center := global_position + Vector2(-9, 30) * scale
	var boom := AnimatedSprite2D.new()
	boom.sprite_frames = PixelArt.explosion_frames()
	boom.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	boom.scale = Vector2(BOMB_RADIUS / 14.0, BOMB_RADIUS / 14.0)
	boom.z_index = 30
	world.add_child(boom)
	boom.global_position = center
	boom.play("default")
	boom.animation_finished.connect(boom.queue_free)
	Fx.impact(world, center, Color(1.0, 0.55, 0.15), 4.0, 24)
	Fx.shake(get_tree(), 0.6)
	Sfx.play(world, "explode", -2.0)
	if _has_player() and player.global_position.distance_to(center) < BOMB_RADIUS and not player.get("invulnerable"):
		player.apply_knockback((player.global_position - center).normalized() * 2000.0)
		player.take_damage(BOMB_DAMAGE)
	for other in get_tree().get_nodes_in_group("enemy"):
		if other != self and is_instance_valid(other) and not other.get("is_dead") \
				and other.global_position.distance_to(center) < BOMB_RADIUS:
			other.take_damage(BOMB_ENEMY_DAMAGE)
	drop_chance = 0.0
	if not is_dead:
		die()
	sprite.visible = false

func _summon() -> void:
	var game = get_parent()
	if game == null or not game.has_method("spawn_enemy_near"):
		return
	if game.has_method("living_enemy_count") and game.living_enemy_count() > 16:
		return
	_busy = 0.9
	Fx.burst(game, global_position + Vector2(0, -60), Color(1.0, 0.45, 0.95), 16, 240.0, 0.5)
	for i in 2:
		game.spawn_enemy_near("bat", global_position, 140.0)

# ---------------------------------------------------------------- contact
# Contact damage: checked every physics frame while touching (not only on entry),
# with a per-enemy cooldown, so an enemy standing on the player keeps hurting.
func _check_contact(delta: float) -> void:
	_contact_cd = maxf(_contact_cd - delta, 0.0)
	if _contact_cd > 0.0 or hitbox == null or contact_damage <= 0.0:
		return
	for body in hitbox.get_overlapping_bodies():
		if body.is_in_group("player"):
			_hit_player(body)
			return

func _hit_player(body) -> void:
	if not body.get("is_alive") or body.get("invulnerable"):
		return
	_contact_cd = contact_cooldown
	var push: Vector2 = (body.global_position - global_position).normalized()
	if body.has_method("apply_knockback"):
		body.apply_knockback(push * player_knockback)
	if slows_player and body.has_method("apply_slow"):
		body.apply_slow(0.5, 1.2)
	_knockback = -push * knockback_strength
	body.take_damage(contact_damage)

# ---------------------------------------------------------------- damage
func take_damage(damage):
	if is_dead:
		return
	if behavior == "shield" and _stun <= 0.0 and _has_player():
		var from: Vector2 = (player.global_position - global_position).normalized()
		if _facing.dot(from) > 0.35:   # hit on the shield
			damage *= 0.2
			if randf() < 0.5:
				Fx.float_text(get_parent(), global_position + Vector2(0, -110), "BLOCK", Color(0.8, 0.85, 0.95))
			Fx.impact(get_parent(), global_position + _facing * 60.0, Color(0.9, 0.9, 1.0), 0.6, 5)
	currentHealth = clampf(currentHealth - damage, 0.0, healthMax)
	Fx.flash(sprite)
	if currentHealth > 0.0:
		Sfx.play(get_parent(), "hit", -7.0, 1.25 if scale.x < 0.9 else 1.0)
	# Several hits in one frame (fire ring, split shots) show as one number.
	if _pending_number <= 0.0:
		_flush_number.call_deferred()
	_pending_number += damage
	if _has_player():
		_knockback = (global_position - player.global_position).normalized() * knockback_strength  #boucne
	if currentHealth <= 0.0:
		die()

func _flush_number() -> void:
	if _pending_number > 0.0 and is_inside_tree():
		Fx.damage_number(get_parent(), global_position, _pending_number, Fx.COLOR_ENEMY_HIT)
	_pending_number = 0.0

func die():
	if is_dead:
		return
	is_dead = true
	velocity = Vector2.ZERO
	# Stop colliding / dealing contact damage while the death animation plays.
	set_deferred("collision_layer", 0)
	set_deferred("collision_mask", 0)
	if hitbox:
		hitbox.set_deferred("monitoring", false)
	sprite.position = ART_OFFSET if art != "" else sprite.position
	sprite.play("enemydied")
	Fx.shake(get_tree(), 0.2)
	Sfx.play(get_parent(), death_sound(), -4.0)
	Fx.burst(get_parent(), global_position, Color(tint.r * 0.9, tint.g * 0.6, tint.b * 0.6), 10, 240.0, 0.45)
	GameStats.kills += 1
	GameStats.on_enemy_killed(elite)
	get_tree().call_group("player", "on_enemy_killed", global_position)
	var game = get_parent()
	if game is Node2D and elite:
		Pickup.spawn(game, global_position, Pickup.Kind.CARD)
		Fx.float_text(game, global_position + Vector2(0, -120), "ELITE DOWN!", Color(1.0, 0.82, 0.3))
	elif game is Node2D and randf() < drop_chance + GameStats.drop_bonus():
		Pickup.spawn(game, global_position, Pickup.random_kind())
	if splits and game != null and game.has_method("spawn_enemy"):
		for i in 2:
			var offset := Vector2(-70 if i == 0 else 70, 20)
			game.call_deferred("spawn_enemy", "slime_small", game.to_local(global_position) + offset)
	if behavior == "bomber" and not _exploded:
		_explode.call_deferred()   # shot before it reached you: still goes off
	if game != null and game.has_method("on_enemy_died"):
		game.on_enemy_died()
	# Fade out over the end of the death animation.
	var fade := create_tween()
	fade.tween_interval(death_anim_time * 0.6)
	fade.tween_property(self, "modulate:a", 0.0, death_anim_time * 0.4)
	# A plain connect (not await) so nothing resumes on a freed instance after a scene change.
	get_tree().create_timer(death_anim_time, false).timeout.connect(queue_free)
