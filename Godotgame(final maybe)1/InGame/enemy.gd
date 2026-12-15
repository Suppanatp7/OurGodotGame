extends CharacterBody2D

@export var speed: float = 100.0
@export var stop_distance: float = 20.0

@export var healthMax: float = 100
@export var knockback_strength: float = 600.0  #boucne
@export var contact_damage: float = 20.0
@export var death_anim_time: float = 1.0
@export_range(0.0, 1.0) var drop_chance: float = 0.5  # chance to drop a potion on death
@onready var currentHealth: float = healthMax

@onready var sprite = $AnimatedSprite2D
@onready var player = get_tree().get_first_node_in_group("player")
@onready var hitbox = get_node_or_null("Hitbox")  # หา Hitbox

var is_dead := false

func _ready():
	if player == null:
		push_warning("Enemy: player not found in group 'player'")

	if hitbox:
		hitbox.body_entered.connect(_on_Hitbox_body_entered)
	else:
		push_warning("Enemy: Hitbox node not found")

func _has_player() -> bool:
	return is_instance_valid(player)

func _physics_process(_delta):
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
	Fx.flash(sprite)
	Fx.damage_number(get_parent(), global_position, damage, Fx.COLOR_ENEMY_HIT)
	if _has_player():
		var knockback_direction = (global_position - player.global_position).normalized()#boucne
		velocity = knockback_direction * knockback_strength#boucne
		move_and_slide()#boucne
	if currentHealth <= 0.0:
		die()

func die():
	is_dead = true
	velocity = Vector2.ZERO
	# Stop colliding / dealing contact damage while the death animation plays.
	set_deferred("collision_layer", 0)
	set_deferred("collision_mask", 0)
	if hitbox:
		hitbox.set_deferred("monitoring", false)
	sprite.play("enemydied")
	Fx.shake(get_tree(), 0.2)
	var game = get_parent()
	if game is Node2D and randf() < drop_chance:
		Pickup.spawn(game, global_position, Pickup.random_kind())
	if game != null and game.has_method("on_enemy_died"):
		game.on_enemy_died()
	# A plain connect (not await) so nothing resumes on a freed instance after a scene change.
	get_tree().create_timer(death_anim_time, false).timeout.connect(queue_free)
