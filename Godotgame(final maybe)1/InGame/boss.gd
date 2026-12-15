extends CharacterBody2D

@export var speed: float = 10.0
@export var stop_distance: float = 20.0
@onready var shoot_sound = $Shootsound
@export var healthMax: float = 1000
@export var knockback_strength: float = 600.0
@export var contact_damage: float = 10.0
@onready var currentHealth: float = healthMax
@onready var sprite = $AnimatedSprite2D
@onready var player = get_tree().get_first_node_in_group("player")
@onready var hitbox = get_node_or_null("Hitbox")

@onready var bullet_scene = preload("res://InGame/BossBullet.tscn")
@export var bullet_speed: float = 500.0
@export var shoot_interval: float = 1.0
var shoot_timer: float = 0.0

var is_dead := false

func _ready():
	if player == null:
		push_warning("Boss: player not found in group 'player'")

	if hitbox:
		hitbox.body_entered.connect(_on_Hitbox_body_entered)
	else:
		push_warning("Boss: Hitbox node not found")

func _has_player() -> bool:
	return is_instance_valid(player) and player.get("is_alive") != false

func _physics_process(delta):
	if is_dead or not _has_player():
		return
	var direction = (player.global_position - global_position)
	var distance = direction.length()

	if distance > stop_distance:
		direction = direction.normalized()
		velocity = direction * speed
		sprite.play("default")
	else:
		velocity = Vector2.ZERO

	move_and_slide()

	shoot_timer += delta
	if shoot_timer >= shoot_interval:
		shoot_timer = 0.0
		shoot_bullet()

func shoot_bullet():
	var bullet = bullet_scene.instantiate()
	bullet.position = position
	bullet.direction = (player.global_position - global_position).normalized()
	bullet.speed = bullet_speed
	get_parent().add_child(bullet)
	shoot_sound.play()

func _on_Hitbox_body_entered(body):
	if is_dead or not body.is_in_group("player") or not body.get("is_alive") or body.get("invulnerable"):
		return
	var knockback_direction = (global_position - body.global_position).normalized()#boucne
	velocity = knockback_direction * knockback_strength#boucne
	move_and_slide()#boucne
	body.velocity = -knockback_direction * 1000
	body.move_and_slide()#boucne
	body.take_damage(contact_damage)

func take_damage(damage):
	if is_dead:
		return
	currentHealth = clampf(currentHealth - damage, 0.0, healthMax)
	Fx.flash(sprite, Fx.COLOR_BOSS_HIT)
	Fx.damage_number(get_parent(), global_position, damage, Fx.COLOR_BOSS_HIT)
	if currentHealth <= 0.0:
		die()

func die():
	is_dead = true
	Fx.shake(get_tree(), 0.8)
	var game = get_parent()
	if game != null and game.has_method("on_enemy_died"):
		game.on_enemy_died()
	queue_free()
