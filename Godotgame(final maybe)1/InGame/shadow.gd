extends "res://InGame/boss.gd"

## Your Shadow: level 3 (final) boss. A dark copy of the hero that uses your
## own moves against you. Uses boss.tscn's nodes with this script swapped in
## (game_scene.gd does that and calls configure()).
## Every attack shows a red warning first:
##   lunge     - a red lane, then it dashes along it with its sword out
##   blink     - a red line to you, then it teleports through it, cutting
##   lightning - red circles under you, then lightning strikes them
##   nova      - a red circle around it, then a ring of shadow flames
##   bolts     - aimed fan of shadow shots
## At 50% HP: "THE SHADOW GROWS" - faster, and it splits off two shades.

const SHADOW_COLOR := Color(0.65, 0.35, 1.0)
const BODY_TINT := Color(0.62, 0.42, 0.85)

var boss_name := "YOUR SHADOW"
var _sword: Sprite2D
var _aura: Sprite2D

func configure() -> void:
	healthMax = 2400.0
	speed = 120.0
	enraged_speed = 165.0
	stop_distance = 300.0
	bullet_speed = 560.0
	bullet_damage = 45.0
	contact_damage = 20.0
	charge_speed = 1900.0
	charge_time = 0.4
	charge_damage = 45.0
	attack_pause = 1.1
	attack_pause_phase2 = 0.65
	knockback_strength = 250.0

func _ready():
	super._ready()
	var hero := get_tree().get_first_node_in_group("player")
	if hero and hero.get("player"):
		var hero_sprite: AnimatedSprite2D = hero.player
		sprite.sprite_frames = hero_sprite.sprite_frames
		sprite.scale = hero_sprite.scale * 1.9
		sprite.position = hero_sprite.position * 1.9 + Vector2(0, -30)
	sprite.self_modulate = BODY_TINT
	sprite.play("stand")
	# violet aura behind it
	_aura = Sprite2D.new()
	_aura.texture = Pickup._glow_texture()
	_aura.modulate = Color(SHADOW_COLOR, 0.85)
	_aura.scale = Vector2(3.0, 3.4)
	_aura.position = Vector2(0, -20)
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_aura.material = add
	add_child(_aura)
	move_child(_aura, 0)
	var pulse := _aura.create_tween().set_loops()
	pulse.tween_property(_aura, "modulate:a", 0.5, 0.6).set_trans(Tween.TRANS_SINE)
	pulse.tween_property(_aura, "modulate:a", 0.9, 0.6).set_trans(Tween.TRANS_SINE)
	# its own dark sword
	_sword = Sprite2D.new()
	_sword.texture = PixelArt.sword_texture()
	_sword.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sword.centered = false
	_sword.offset = Vector2(-2, -5.5)
	_sword.scale = Vector2(4.5, 4.5)
	_sword.modulate = Color(0.75, 0.45, 1.0)
	_sword.position = Vector2(0, 10)
	add_child(_sword)
	Fx.burst(get_parent(), global_position, SHADOW_COLOR, 30, 400.0, 0.7)

func _physics_process(delta):
	super._physics_process(delta)
	if is_dead or not _has_player():
		return
	var to: Vector2 = player.global_position - global_position
	if _charge_left <= 0.0:
		_sword.rotation = lerp_angle(_sword.rotation, to.angle() + 0.9, minf(1.0, delta * 8.0))
	if absf(velocity.x) > absf(velocity.y) and velocity.length() > 10.0:
		_play_anim("walk_right" if velocity.x > 0 else "walk_left")
	elif velocity.length() > 10.0:
		_play_anim("walk_down" if velocity.y > 0 else "walk_up")
	else:
		_play_anim("stand")

func _play_anim(anim: String) -> void:
	if sprite.sprite_frames and sprite.sprite_frames.has_animation(anim) and sprite.animation != anim:
		sprite.play(anim)

func _start_random_attack() -> void:
	var options := ["lunge", "blink", "lightning", "nova", "bolts"]
	options.erase(_last_attack)
	var attack: String = options.pick_random()
	_last_attack = attack
	var p2 := phase == 2
	match attack:
		"lunge":
			_queue([[0.0, _telegraph_charge], [0.55 if p2 else 0.75, _lunge]])
		"blink":
			_queue([[0.0, _warn_blink], [0.6 if p2 else 0.75, _blink_strike]])
			if p2:
				_steps.append([0.5, _warn_blink])
				_steps.append([0.6, _blink_strike])
		"lightning":
			_queue([[0.0, _warn_lightning.bind(5 if p2 else 3)], [0.8, _strike_lightning]])
		"nova":
			_queue([[0.0, _warn_ring], [0.5, _nova.bind(18 if p2 else 14)]])
			if p2:
				_steps.append([0.45, _nova.bind(18)])
		"bolts":
			_queue([[0.0, _warn_spread.bind(5 if p2 else 3, 40.0)], [0.45, _shoot_fan.bind(5 if p2 else 3, 40.0)]])

# ---------------------------------------------------------------- lunge
func _lunge() -> void:
	_start_charge()
	_sword.rotation = _charge_dir.angle()
	var slash := AnimatedSprite2D.new()
	slash.sprite_frames = PixelArt.slash_frames()
	slash.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	slash.modulate = SHADOW_COLOR
	slash.scale = Vector2(7, 7)
	slash.rotation = _charge_dir.angle()
	add_child(slash)
	slash.play("default")
	slash.animation_finished.connect(slash.queue_free)
	Sfx.play(get_parent(), "blink", -2.0, 0.7)

# ---------------------------------------------------------------- blink strike
var _blink_target := Vector2.ZERO

func _warn_blink() -> void:
	if not _has_player():
		return
	var dir := _aim()
	var dist := minf(global_position.distance_to(player.global_position) + 250.0, 900.0)
	_blink_target = global_position + dir * dist
	var game = get_parent()
	if game and "map" in game and game.map:
		_blink_target = game.to_global(game.map.clamp_point(game.to_local(_blink_target), 150.0))
	var to := _blink_target - global_position
	Fx.warn_line(get_parent(), global_position, to.normalized(), to.length(), 150.0, 0.6 if phase == 2 else 0.75)
	_telegraphing = true

func _blink_strike() -> void:
	_telegraphing = false
	var start := global_position
	var finish := _blink_target
	var world := get_parent()
	# afterimages along the path
	for i in 5:
		var ghost := Sprite2D.new()
		ghost.texture = sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame) if sprite.sprite_frames else null
		ghost.scale = sprite.global_scale
		ghost.modulate = Color(SHADOW_COLOR, 0.6 - i * 0.1)
		world.add_child(ghost)
		ghost.global_position = start.lerp(finish, i / 5.0) + sprite.position
		var fade := ghost.create_tween()
		fade.tween_property(ghost, "modulate:a", 0.0, 0.4)
		fade.tween_callback(ghost.queue_free)
	global_position = finish
	Fx.burst(world, finish, SHADOW_COLOR, 18, 320.0, 0.45)
	Sfx.play(world, "blink", -2.0, 0.8)
	if _has_player() and not player.get("invulnerable"):
		var closest := Geometry2D.get_closest_point_to_segment(player.global_position, start, finish)
		if closest.distance_to(player.global_position) < 95.0:
			player.take_damage(charge_damage)
			if player.has_method("apply_knockback"):
				player.apply_knockback((finish - start).normalized().orthogonal() * 900.0)

# ---------------------------------------------------------------- lightning
var _strike_points: Array[Vector2] = []

func _warn_lightning(count: int) -> void:
	_strike_points.clear()
	if not _has_player():
		return
	for i in count:
		var p: Vector2 = player.global_position
		if i > 0:
			p += Vector2.RIGHT.rotated(randf() * TAU) * randf_range(150.0, 330.0)
		_strike_points.append(p)
		Fx.warn_circle(get_parent(), p, 120.0, 0.8)
	sprite.self_modulate = Color(0.5, 0.5, 1.0)

func _strike_lightning() -> void:
	sprite.self_modulate = BODY_TINT
	var world := get_parent()
	for p in _strike_points:
		var bolt := Line2D.new()
		var pts := PackedVector2Array()
		var top := p + Vector2(randf_range(-60, 60), -900)
		for k in 9:
			var t := k / 8.0
			pts.append(top.lerp(p, t) + Vector2(randf_range(-30, 30) if k > 0 and k < 8 else 0.0, 0))
		bolt.points = pts
		bolt.width = 12.0
		bolt.default_color = Color(0.75, 0.6, 1.0)
		var add := CanvasItemMaterial.new()
		add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		bolt.material = add
		bolt.z_index = 20
		world.add_child(bolt)
		var fade := bolt.create_tween()
		fade.tween_property(bolt, "modulate:a", 0.0, 0.3)
		fade.tween_callback(bolt.queue_free)
		Fx.impact(world, p, Color(0.75, 0.6, 1.0), 2.0, 14)
		if _has_player() and not player.get("invulnerable") and player.global_position.distance_to(p) < 120.0:
			player.take_damage(bullet_damage)
	Sfx.play(world, "explode", -6.0, 1.4)
	Fx.shake(get_tree(), 0.35)

# ---------------------------------------------------------------- nova (its fire ring)
func _nova(count: int) -> void:
	var offset := randf() * TAU
	for i in count:
		_fire(Vector2.RIGHT.rotated(offset + TAU * i / count), false)
	shoot_sound.play()

func _fire(dir: Vector2, with_sound: bool = true) -> void:
	var bolt = bullet_scene.instantiate()
	bolt.position = position
	bolt.direction = dir
	bolt.speed = bullet_speed
	bolt.bullet_damage = bullet_damage
	bolt.impact_color = SHADOW_COLOR
	bolt.modulate = Color(0.8, 0.5, 1.0)
	get_parent().add_child(bolt)
	if with_sound:
		shoot_sound.play()

func _enrage() -> void:
	phase = 2
	_steps.clear()
	_telegraphing = false
	_cooldown = 1.0
	_aura.scale = Vector2(4.0, 4.4)
	Fx.shake(get_tree(), 0.7)
	Fx.float_text(get_parent(), global_position + Vector2(0, -220), "THE SHADOW GROWS!", SHADOW_COLOR)
	Fx.burst(get_parent(), global_position, SHADOW_COLOR, 40, 600.0, 0.7)
	var game = get_parent()
	if game != null and game.has_method("spawn_enemy_near"):
		for i in 2:
			game.spawn_enemy_near("ghost", global_position, 350.0)
	phase_changed.emit(phase)
