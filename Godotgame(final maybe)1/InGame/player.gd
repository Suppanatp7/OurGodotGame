class_name Player extends CharacterBody2D
@onready var timeToLive = $TimeLabel/GameTimer
@onready var label = $TimeLabel
@onready var shoot_sound = $ShootSound  
@onready var Fireskill_sound = $FireskillSound
@export var speed: float = 1000.0
@export var healthMax: float = 500
@onready var currentHealth: float = healthMax
@onready var player = $AnimatedSprite2D 
@onready var bullet_scene = preload("res://InGame/Bullet.tscn")
@onready var fire_scene = preload("res://InGame/fire_skill.tscn")

var last_direction = Vector2.DOWN
var is_alive:bool = true#new
var can_shoot: bool = true

func _physics_process(delta):
	var direction = Vector2.ZERO

	direction.x = Input.get_action_strength("move_right") - Input.get_action_strength("move_left")
	direction.y = Input.get_action_strength("move_down") - Input.get_action_strength("move_up")
	if is_alive:#new
		if direction.length() > 0:
			last_direction = direction.normalized()

		if direction.length() > 1:
			direction = direction.normalized()

		velocity = direction * speed
		move_and_slide()

		# Animation ตามการเดิน
		if direction.length() > 0:
			if abs(direction.x) > abs(direction.y):
				if direction.x > 0:
					player.play("walk_right")
				else:
					player.play("walk_left")
			else:
				if direction.y > 0:
					player.play("walk_down")
				else:
					player.play("walk_up")
		else:
			player.play("stand")

func _input(event):
	if event.is_action_pressed("shoot") and can_shoot == true:
		shoot()
	if event.is_action_released("fireSkill") and can_shoot == true:
		fire_skill_shooted()
		Fireskill_sound.play()
		
func shoot():
	can_shoot = false
	var bullet = bullet_scene.instantiate()
	bullet.position = position
	bullet.direction = last_direction
	get_parent().add_child(bullet)
	shoot_sound.play()
	
	if bullet.has_node("AnimatedSprite2D"):
		bullet.get_node("AnimatedSprite2D").play("shootnormal")
	await get_tree().create_timer(0.1).timeout  # Wait for cooldowncan_shoot = true  # Allow shooting again	
	can_shoot = true

func take_damage(damage):
	currentHealth -= damage
	if currentHealth <= 0:
		is_alive = false #new
		die()

func die(): #new
	if is_alive == false:
		player.play("died")
		await get_tree().create_timer(1.3).timeout 
		get_tree().change_scene_to_file("res://InGame/game_over_scene.tscn")
		
func _ready() -> void:
	timeToLive.start()
	timeToLive.timeout.connect(on_game_timer_timeout)

#Function show time in format min:sec
func timer_left_to_live():
	var time_left = timeToLive.time_left
	var minute = floor(timeToLive.time_left) / 60
	var second = int(timeToLive.time_left) % 60
	return [minute, second]

func _process(delta: float) -> void:
	label.text = "%02d:%02d" % timer_left_to_live()


# Fire skill
func fire_skill_shooted():	
	var player_velocity = velocity
	velocity = Vector2.ZERO 
	set_process_input(false) #Stop player's input 

	get_tree().paused = true 
	await get_tree().create_timer(0.4).timeout 
	get_tree().paused = false
	
	velocity = player_velocity # Restore player's velocity
	set_process_input(true)
	
	can_shoot = false
	var fire = fire_scene.instantiate()
	fire.fire_skill(position, get_parent())
	await get_tree().create_timer(20).timeout  # Wait for cooldowncan_shoot = true  # Allow shooting again	
	can_shoot = true

# Time out and game over
func on_game_timer_timeout():
	get_tree().paused = true 
	await get_tree().create_timer(0.5).timeout 
	get_tree().paused = false
	get_tree().change_scene_to_file("res://InGame/time_out_scene.tscn")
