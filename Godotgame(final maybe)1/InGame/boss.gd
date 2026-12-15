extends CharacterBody2D

@export var speed: float = 10.0
@export var stop_distance: float = 20.0
@onready var shoot_sound = $Shootsound
@export var healthMax: float = 1000
@export var knockback_strength: float = 600.0  
@onready var currentHealth: float = healthMax
@onready var sprite = $AnimatedSprite2D
@onready var player = get_tree().get_first_node_in_group("player")
@onready var hitbox = $Hitbox if has_node("Hitbox") else null  

@onready var bullet_scene = preload("res://InGame/BossBullet.tscn")  
@export var bullet_speed: float = 500.0
var last_shot_time: float = 0.0
var shoot_interval: float = 1.0
var can_shoot: bool = true  

func _ready():
	if player == null:
		print("ERROR: Player not found in group 'player'!")
	
	if hitbox:
		hitbox.body_entered.connect(_on_Hitbox_body_entered) 
	else:
		print("ERROR: Hitbox not found in Enemy.tscn!")


	last_shot_time = Time.get_ticks_msec() / 1000.0 

func _physics_process(delta):
	if player:
		var direction = (player.global_position - global_position)
		var distance = direction.length()
		
		if distance > stop_distance:
			direction = direction.normalized()
			velocity = direction * speed
			sprite.play("default")
		else:
			velocity = Vector2.ZERO
		
		move_and_slide()

		var current_time = Time.get_ticks_msec() / 1000.0
		if can_shoot and current_time - last_shot_time >= shoot_interval:
			shoot_bullet()
			shoot_sound.play()
			last_shot_time = current_time

func shoot_bullet():
	can_shoot = false 
	var bullet = bullet_scene.instantiate()
	bullet.position = position  
	var direction = (player.global_position - global_position).normalized()
	bullet.direction = direction 
	get_parent().add_child(bullet) 
	bullet.speed = bullet_speed 

	if bullet.has_node("AnimatedSprite2D"):
		bullet.get_node("AnimatedSprite2D").play("shootnormal")
	await get_tree().create_timer(0.1).timeout 
	can_shoot = true  


func _on_Hitbox_body_entered(body):
	if body.is_in_group("Bullet"): 
		body.take_damage(10) 
		
	elif body.is_in_group("player"):
		var knockback_direction = (global_position - player.global_position).normalized()#boucne
		velocity = knockback_direction * knockback_strength#boucne 
		move_and_slide()#boucne
		var knockback_direction1 = (player.global_position - global_position).normalized()#boucne
		player.velocity = knockback_direction1 * 1000
		player.move_and_slide()#boucne
		body.take_damage(10)

func take_damage(damage: int):
	currentHealth -= damage
	if currentHealth <= 0:
		queue_free()
		get_parent().on_enemy_died()
