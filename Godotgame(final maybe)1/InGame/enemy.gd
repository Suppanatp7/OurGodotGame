extends CharacterBody2D

## One script, several enemy types. The wave spawner calls apply_type() before
## adding the enemy to the tree; an enemy placed by hand in a scene is a "bat".
##   bat     - the original enemy
##   runner  - small, red, fast, fragile
##   tank    - big, purple, slow, lots of HP, hits hard, barely knocked back
##   shooter - green, keeps its distance and fires slow bullets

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
}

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

## Copy a preset from TYPES onto this enemy. Call before add_child().
func apply_type(type_name: String) -> void:
	enemy_type = type_name
	for key in TYPES.get(type_name, {}):
		set(key, TYPES[type_name][key])

func _ready():
	add_to_group("enemy")
	sprite.modulate = tint
	scale *= size_mult
	_shoot_timer = randf_range(0.5, maxf(shoot_interval, 0.5))
	_strafe_sign = 1.0 if randf() < 0.5 else -1.0
	if player == null:
		push_warning("Enemy: player not found in group 'player'")

	if hitbox == null:
		push_warning("Enemy: Hitbox node not found")

func _has_player() -> bool:
	return is_instance_valid(player)

func _physics_process(delta):
	if is_dead or not _has_player():
		return
	var to_player: Vector2 = player.global_position - global_position
	var distance := to_player.length()
	var dir := to_player.normalized()

	if preferred_distance > 0.0:
		# Shooter: hold range, back off if the player gets close, strafe otherwise.
		if distance > preferred_distance + 80.0:
			velocity = dir * speed
		elif distance < preferred_distance - 80.0:
			velocity = -dir * speed
		else:
			velocity = dir.orthogonal() * speed * 0.5 * _strafe_sign
	elif distance > stop_distance:
		velocity = dir * speed
	else:
		velocity = Vector2.ZERO

	velocity += _knockback
	_knockback = _knockback.move_toward(Vector2.ZERO, 3000.0 * delta)
	sprite.play("default")
	move_and_slide()
	_check_contact(delta)

	if shoot_interval > 0.0 and player.get("is_alive"):
		_shoot_timer -= delta
		if _shoot_timer <= 0.0 and distance < 1200.0:
			_shoot_timer = shoot_interval
			_shoot(dir)

func _shoot(dir: Vector2) -> void:
	var bullet = BULLET_SCENE.instantiate()
	bullet.position = position
	bullet.direction = dir
	bullet.speed = bullet_speed
	bullet.bullet_damage = bullet_damage
	bullet.scale = Vector2(0.6, 0.6)
	bullet.modulate = Color(0.6, 1.0, 0.6)
	get_parent().add_child(bullet)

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
	_knockback = -push * knockback_strength
	body.take_damage(contact_damage)

func take_damage(damage):
	if is_dead:
		return
	currentHealth = clampf(currentHealth - damage, 0.0, healthMax)
	Fx.flash(sprite)
	Fx.damage_number(get_parent(), global_position, damage, Fx.COLOR_ENEMY_HIT)
	if _has_player():
		_knockback = (global_position - player.global_position).normalized() * knockback_strength  #boucne
	if currentHealth <= 0.0:
		die()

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
	sprite.play("enemydied")
	Fx.shake(get_tree(), 0.2)
	GameStats.kills += 1
	var game = get_parent()
	if game is Node2D and randf() < drop_chance:
		Pickup.spawn(game, global_position, Pickup.random_kind())
	if game != null and game.has_method("on_enemy_died"):
		game.on_enemy_died()
	# A plain connect (not await) so nothing resumes on a freed instance after a scene change.
	get_tree().create_timer(death_anim_time, false).timeout.connect(queue_free)
