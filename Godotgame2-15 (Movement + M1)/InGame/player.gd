extends CharacterBody2D

@export var speed: float = 200.0
@onready var player = $AnimatedSprite2D  # แก้ให้ตรงกับชื่อจริง
@onready var bullet_scene = preload("res://InGame/Bullet.tscn")

var last_direction = Vector2.DOWN
var is_shooting: bool = false  # true ระหว่างเล่นท่ายิง

func _ready():
	player.animation_finished.connect(_on_animation_finished)

func _physics_process(delta):
	var direction = Vector2.ZERO

	direction.x = Input.get_action_strength("move_right") - Input.get_action_strength("move_left")
	direction.y = Input.get_action_strength("move_down") - Input.get_action_strength("move_up")

	if direction.length() > 0:
		last_direction = direction.normalized()

	if direction.length() > 1:
		direction = direction.normalized()

	velocity = direction * speed
	move_and_slide()

	# Animation ตามการเดิน (รอให้ท่ายิงเล่นจบก่อน)
	if is_shooting:
		return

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
	if event.is_action_pressed("shoot"):
		shoot()

func shoot():
	var bullet = bullet_scene.instantiate()
	is_shooting = true
	player.play("shoot")
	player.frame = 0  # ยิงซ้ำระหว่างท่ายิง ให้เริ่มท่าใหม่
	bullet.position = position
	bullet.direction = last_direction
	get_parent().add_child(bullet)

func _on_animation_finished():
	if player.animation == &"shoot":
		is_shooting = false
