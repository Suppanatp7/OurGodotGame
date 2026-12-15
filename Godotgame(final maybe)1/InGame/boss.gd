extends CharacterBody2D

## Gate Guardian. Walks toward the player and cycles through attack patterns:
##   burst  - 3 aimed shots
##   spread - a fan of bullets
##   ring   - bullets in every direction (phase 2: two offset rings)
##   charge - flashes red, then rams toward where the player was
## At 50% HP it enrages (phase 2): faster, shorter pauses, bigger patterns,
## and summons minions. Attacks are a timed step list driven from
## _physics_process (no awaits), so nothing breaks if the scene changes mid-attack.

signal phase_changed(phase: int)

@export var speed: float = 60.0
@export var stop_distance: float = 250.0
@onready var shoot_sound = $Shootsound
@export var healthMax: float = 1000
@export var knockback_strength: float = 600.0
@export var contact_damage: float = 10.0
@export var contact_cooldown: float = 0.8
@export var player_knockback: float = 1600.0
@onready var currentHealth: float = healthMax
@onready var sprite = $AnimatedSprite2D
@onready var player = get_tree().get_first_node_in_group("player")
@onready var hitbox = get_node_or_null("Hitbox")

@onready var bullet_scene = preload("res://InGame/BossBullet.tscn")
@export var bullet_speed: float = 500.0
@export var bullet_damage: float = 60.0  # per bullet; rings fire many, so lower than the old 100

@export_group("Attacks")
@export var attack_pause: float = 1.4          # time between attacks (phase 1)
@export var attack_pause_phase2: float = 0.8
@export var enraged_speed: float = 110.0
@export var charge_speed: float = 1500.0
@export var charge_time: float = 0.5
@export var charge_damage: float = 30.0
@export var minions_on_enrage: int = 3

var is_dead := false
var phase := 1
var _cooldown := 1.5
var _steps: Array = []   # [[wait_before, Callable], ...]
var _step_wait := 0.0
var _telegraphing := false
var _charge_left := 0.0
var _charge_dir := Vector2.ZERO
var _last_attack := ""
var _knockback := Vector2.ZERO
var _contact_cd := 0.0

func _ready():
	if player == null:
		push_warning("Boss: player not found in group 'player'")

	if hitbox == null:
		push_warning("Boss: Hitbox node not found")

func _has_player() -> bool:
	return is_instance_valid(player) and player.get("is_alive") != false

func _physics_process(delta):
	if is_dead or not _has_player():
		return
	_check_contact(delta)

	if _charge_left > 0.0:
		_charge_left -= delta
		velocity = _charge_dir * charge_speed
		move_and_slide()
		if _charge_left <= 0.0:
			velocity = Vector2.ZERO
		return

	# Walk toward the player (stand still while winding up a charge)
	var to_player: Vector2 = player.global_position - global_position
	if _telegraphing or to_player.length() <= stop_distance:
		velocity = Vector2.ZERO
	else:
		velocity = to_player.normalized() * (enraged_speed if phase == 2 else speed)
		if sprite.sprite_frames and sprite.sprite_frames.has_animation("default"):
			sprite.play("default")
	velocity += _knockback
	_knockback = _knockback.move_toward(Vector2.ZERO, 3000.0 * delta)
	move_and_slide()

	if not _steps.is_empty():
		_run_steps(delta)
	else:
		_cooldown -= delta
		if _cooldown <= 0.0:
			_start_random_attack()

func _run_steps(delta: float) -> void:
	_step_wait -= delta
	while not _steps.is_empty() and _step_wait <= 0.0:
		var step: Array = _steps.pop_front()
		(step[1] as Callable).call()
		if not _steps.is_empty():
			_step_wait += _steps[0][0]
	if _steps.is_empty():
		_cooldown = attack_pause_phase2 if phase == 2 else attack_pause

func _queue(steps: Array) -> void:
	_steps = steps
	_step_wait = steps[0][0] if not steps.is_empty() else 0.0

func _start_random_attack() -> void:
	var options := ["burst", "spread", "ring", "charge"]
	options.erase(_last_attack)  # never the same attack twice in a row
	var attack: String = options.pick_random()
	_last_attack = attack
	var p2 := phase == 2
	match attack:
		"burst":
			var shots := 5 if p2 else 3
			var steps := [[0.0, _warn_aim]]
			for i in shots:
				steps.append([0.4 if i == 0 else 0.15, _shoot_aimed])
			_queue(steps)
		"spread":
			_queue([[0.0, _warn_spread.bind(7 if p2 else 5, 70.0)], [0.45, _shoot_fan.bind(7 if p2 else 5, 70.0)]])
			if p2:
				_steps.append([0.35, _shoot_fan.bind(6, 60.0)])
		"ring":
			_queue([[0.0, _warn_ring], [0.5, _shoot_ring.bind(16 if p2 else 12, 0.0)]])
			if p2:
				_steps.append([0.4, _shoot_ring.bind(16, PI / 16.0)])
		"charge":
			_queue([[0.0, _telegraph_charge], [0.6 if p2 else 0.8, _start_charge]])

# ---------------------------------------------------------------- patterns
func _aim() -> Vector2:
	return (player.global_position - global_position).normalized()

func _shoot_aimed() -> void:
	if _has_player():
		_fire(_aim())

func _shoot_fan(count: int, arc_deg: float) -> void:
	if not _has_player():
		return
	var base := _aim()
	var arc := deg_to_rad(arc_deg)
	for i in count:
		var t := 0.0 if count == 1 else float(i) / (count - 1) - 0.5
		_fire(base.rotated(arc * t), false)
	shoot_sound.play()

func _shoot_ring(count: int, offset: float) -> void:
	for i in count:
		_fire(Vector2.RIGHT.rotated(offset + TAU * i / count), false)
	shoot_sound.play()

## Warnings: red danger shapes shown just before each attack.
func _warn_aim() -> void:
	if _has_player():
		Fx.warn_line(get_parent(), global_position, _aim(), 900.0, 40.0, 0.4)

func _warn_spread(count: int, arc_deg: float) -> void:
	if _has_player():
		Fx.warn_fan(get_parent(), global_position, _aim(), count, arc_deg, 700.0, 0.45)

func _warn_ring() -> void:
	Fx.warn_circle(get_parent(), global_position, 330.0, 0.5)

func _telegraph_charge() -> void:
	_telegraphing = true
	Fx.flash(sprite, Color(1, 0.1, 0.1), 0.8)
	Fx.shake(get_tree(), 0.15)
	if _has_player():
		_charge_dir = _aim()   # locked now, so the warning lane is honest
		Fx.warn_line(get_parent(), global_position, _charge_dir, charge_speed * charge_time + 120.0, 200.0, 0.6 if phase == 2 else 0.8)

func _start_charge() -> void:
	_telegraphing = false
	if not _has_player():
		return
	if _charge_dir == Vector2.ZERO:
		_charge_dir = _aim()
	_charge_left = charge_time
	Fx.shake(get_tree(), 0.3)

func _fire(dir: Vector2, with_sound: bool = true) -> void:
	var bullet = bullet_scene.instantiate()
	bullet.position = position
	bullet.direction = dir
	bullet.speed = bullet_speed
	bullet.bullet_damage = bullet_damage
	get_parent().add_child(bullet)
	if with_sound:
		shoot_sound.play()

# ---------------------------------------------------------------- damage
# Contact damage: checked every physics frame while touching (not only on entry),
# with a per-enemy cooldown, so an enemy standing on the player keeps hurting.
func _check_contact(delta: float) -> void:
	_contact_cd = maxf(_contact_cd - delta, 0.0)
	if _contact_cd > 0.0 or hitbox == null:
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
	if _charge_left <= 0.0:
		_knockback = -push * knockback_strength * 0.3
	body.take_damage(charge_damage if _charge_left > 0.0 else contact_damage)

func take_damage(damage):
	if is_dead:
		return
	currentHealth = clampf(currentHealth - damage, 0.0, healthMax)
	Fx.flash(sprite, Fx.COLOR_BOSS_HIT)
	# Several hits in one frame show as one number.
	if _pending_number <= 0.0:
		_flush_number.call_deferred()
	_pending_number += damage
	if currentHealth <= 0.0:
		die()
	elif phase == 1 and currentHealth <= healthMax * 0.5:
		_enrage()

var _pending_number := 0.0

func _flush_number() -> void:
	if _pending_number > 0.0 and is_inside_tree():
		Fx.damage_number(get_parent(), global_position, _pending_number, Fx.COLOR_BOSS_HIT)
	_pending_number = 0.0

func _enrage() -> void:
	phase = 2
	_steps.clear()
	_telegraphing = false
	_cooldown = 1.0
	sprite.modulate = Color(1.0, 0.65, 0.65)
	Fx.shake(get_tree(), 0.7)
	Fx.float_text(get_parent(), global_position + Vector2(0, -120), "ENRAGED!", Color(1, 0.3, 0.2))
	Fx.burst(get_parent(), global_position, Color(1, 0.3, 0.2), 30, 500.0, 0.6)
	var game = get_parent()
	if game != null and game.has_method("spawn_enemy_near"):
		for i in minions_on_enrage:
			game.spawn_enemy_near("runner", global_position, 350.0)
	phase_changed.emit(phase)

func die():
	if is_dead:
		return
	is_dead = true
	_steps.clear()
	GameStats.kills += 1
	GameStats.boss_killed = true
	get_tree().call_group("player", "on_enemy_killed", global_position)
	velocity = Vector2.ZERO
	_charge_left = 0.0
	set_deferred("collision_layer", 0)
	set_deferred("collision_mask", 0)
	if hitbox:
		hitbox.set_deferred("monitoring", false)
	if has_node("healthBar"):
		$healthBar.hide()
	Fx.shake(get_tree(), 0.9)
	Fx.slow_motion(get_tree(), 0.3, 1.0)
	Fx.burst(get_parent(), global_position, Color(1, 0.85, 0.2), 40, 600.0, 0.8)
	Sfx.play(get_parent(), "boss_roar", 0.0, 1.3, 0.0)
	var game = get_parent()
	if game != null and game.has_method("on_boss_died"):
		game.on_boss_died()
	elif game != null and game.has_method("on_enemy_died"):
		game.on_enemy_died()
	_death_sequence()

## Flashing body + a chain of explosions, then one big blast and it's gone.
## Timers (not awaits) so a scene change mid-sequence is harmless.
func _death_sequence() -> void:
	var world := get_parent()
	sprite.pause()
	var flicker := create_tween().set_loops(8)
	flicker.tween_property(sprite, "modulate", Color(3, 3, 3), 0.06)
	flicker.tween_property(sprite, "modulate", Color(1, 0.4, 0.3), 0.06)
	for i in 7:
		get_tree().create_timer(0.12 * i, false).timeout.connect(func():
			if is_inside_tree():
				var offset := Vector2(randf_range(-120, 120), randf_range(-160, 60))
				Fx.explosion(world, global_position + offset, randf_range(0.7, 1.2))
				Fx.shake(get_tree(), 0.3))
	get_tree().create_timer(0.95, false).timeout.connect(func():
		if is_inside_tree():
			Fx.explosion(world, global_position + Vector2(0, -40), 3.0)
			Fx.impact(world, global_position, Color(1, 0.8, 0.3), 8.0, 40)
			Fx.shake(get_tree(), 1.0)
			queue_free())
