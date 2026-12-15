extends "res://InGame/boss.gd"

## The Lich: level 2 boss. Uses boss.tscn's nodes with this script swapped in
## (game_scene.gd does that and sets its stats), and code-drawn pixel art.
## Keeps its distance and casts:
##   spiral - a rotating stream of soul orbs (phase 2: two arms)
##   volley - two aimed fans of souls
##   raise  - raises skeletons (phase 2: and a mummy)
##   blink  - vanishes, reappears elsewhere and bursts a ring of souls
## At 50% HP: "THE LICH AWAKENS" - faster casting, bigger patterns, summons mummies.

const SOUL_COLOR := Color(0.4, 1.0, 0.8)
const ART_SCALE := 10.0

var boss_name := "THE LICH"
var _spiral_angle := 0.0

## Stats for the Lich; call right after set_script(), before add_child().
func configure() -> void:
	healthMax = 1600.0
	speed = 70.0
	enraged_speed = 95.0
	stop_distance = 480.0
	bullet_speed = 430.0
	bullet_damage = 45.0
	contact_damage = 20.0
	attack_pause = 1.2
	attack_pause_phase2 = 0.7
	knockback_strength = 200.0

func _ready():
	super._ready()
	sprite.sprite_frames = PixelArt.enemy_frames("lich")
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.scale = Vector2.ONE * ART_SCALE
	sprite.position = Vector2(14, -90)
	sprite.play("default")
	Fx.burst(get_parent(), global_position, SOUL_COLOR, 30, 400.0, 0.7)

func _physics_process(delta):
	super._physics_process(delta)
	if not is_dead and _has_player():
		sprite.flip_h = player.global_position.x < global_position.x

func _start_random_attack() -> void:
	var options := ["spiral", "volley", "raise", "blink"]
	options.erase(_last_attack)
	var game = get_parent()
	if game and game.has_method("living_enemy_count") and game.living_enemy_count() > 9:
		options.erase("raise")
	var attack: String = options.pick_random()
	_last_attack = attack
	var p2 := phase == 2
	sprite.play("attack")
	match attack:
		"spiral":
			var steps := [[0.0, _warn_ring]]
			var shots := 30 if p2 else 22
			for i in shots:
				steps.append([0.5 if i == 0 else 0.07, _spiral_shot.bind(p2)])
			_queue(steps)
		"volley":
			_queue([[0.0, _warn_spread.bind(7 if p2 else 5, 55.0)], [0.45, _shoot_fan.bind(7 if p2 else 5, 55.0)], [0.45, _shoot_fan.bind(6 if p2 else 4, 40.0)]])
		"raise":
			_queue([[0.0, _raise_flash], [0.7, _raise]])
		"blink":
			_queue([[0.0, _blink_out], [0.45, _blink_in], [0.0, _warn_ring], [0.5, _shoot_ring.bind(20 if p2 else 14, randf() * TAU)]])

func _spiral_shot(double: bool) -> void:
	_spiral_angle += 0.42
	_fire(Vector2.RIGHT.rotated(_spiral_angle), false)
	if double:
		_fire(Vector2.LEFT.rotated(_spiral_angle), false)
	if int(_spiral_angle / 0.42) % 4 == 0:
		shoot_sound.play()

func _raise_flash() -> void:
	_telegraphing = true
	Fx.flash(sprite, SOUL_COLOR, 0.7)
	Fx.float_text(get_parent(), global_position + Vector2(0, -260), "RISE!", SOUL_COLOR)

func _raise() -> void:
	_telegraphing = false
	var game = get_parent()
	if game == null or not game.has_method("spawn_enemy_near"):
		return
	for i in 2:
		game.spawn_enemy_near("skeleton", global_position, 320.0)
	if phase == 2:
		game.spawn_enemy_near("mummy", global_position, 320.0)

func _blink_out() -> void:
	_telegraphing = true
	set_deferred("collision_layer", 0)
	Fx.burst(get_parent(), global_position, SOUL_COLOR, 18, 300.0, 0.4)
	create_tween().tween_property(sprite, "modulate:a", 0.0, 0.3)

func _blink_in() -> void:
	var game = get_parent()
	if _has_player() and game and "map" in game and game.map:
		# Somewhere on the floor, not on top of the player and not in a pillar.
		for i in 20:
			var area: Rect2 = game.map.get_spawn_rect(250.0)
			var local := Vector2(randf_range(area.position.x, area.end.x), randf_range(area.position.y, area.end.y))
			var at: Vector2 = game.to_global(local)
			if at.distance_to(player.global_position) > 450.0 and not game.map.is_blocked(local, 150.0):
				global_position = at
				break
	set_deferred("collision_layer", 4)
	_telegraphing = false
	Fx.burst(get_parent(), global_position, SOUL_COLOR, 18, 300.0, 0.4)
	create_tween().tween_property(sprite, "modulate:a", 1.0, 0.2)

func _fire(dir: Vector2, with_sound: bool = true) -> void:
	var soul = bullet_scene.instantiate()
	soul.position = position + Vector2(0, -40)
	soul.direction = dir
	soul.speed = bullet_speed
	soul.bullet_damage = bullet_damage
	soul.impact_color = SOUL_COLOR
	get_parent().add_child(soul)
	var art: AnimatedSprite2D = soul.get_node("AnimatedSprite2D")
	art.sprite_frames = PixelArt.soul_frames()
	art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	art.scale = Vector2(6, 6)
	art.position = Vector2.ZERO
	art.play("default")
	if with_sound:
		shoot_sound.play()

func _enrage() -> void:
	phase = 2
	_steps.clear()
	_telegraphing = false
	_cooldown = 1.0
	sprite.modulate = Color(0.75, 1.0, 0.9)
	Fx.shake(get_tree(), 0.7)
	Fx.float_text(get_parent(), global_position + Vector2(0, -260), "THE LICH AWAKENS!", SOUL_COLOR)
	Fx.burst(get_parent(), global_position, SOUL_COLOR, 40, 600.0, 0.7)
	var game = get_parent()
	if game != null and game.has_method("spawn_enemy_near"):
		for i in 2:
			game.spawn_enemy_near("mummy", global_position, 350.0)
	phase_changed.emit(phase)
