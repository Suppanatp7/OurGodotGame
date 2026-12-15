class_name Player extends CharacterBody2D

const GAME_OVER_SCENE := "res://InGame/game_over_scene.tscn"
const TIME_OUT_SCENE := "res://InGame/time_out_scene.tscn"

@onready var timeToLive: Timer = $HUD/TimeLabel/GameTimer
@onready var label: Label = $HUD/TimeLabel
@onready var shoot_sound = $ShootSound
@onready var Fireskill_sound = $FireskillSound
@export var speed: float = 1000.0
@export var healthMax: float = 500
@export var shoot_cooldown: float = 0.35  # min time between M1 shots (was 0.1 = boss melted too fast)
@export var fire_skill_cooldown: float = 20.0
@onready var currentHealth: float = healthMax
@onready var player = $AnimatedSprite2D
@onready var bullet_scene = preload("res://InGame/Bullet.tscn")
@onready var fire_scene = preload("res://InGame/fire_skill.tscn")

var last_direction = Vector2.DOWN
var is_alive: bool = true
var can_shoot: bool = true
# Fire skill has its own cooldown so it never blocks normal attacks. Read by the HUD icon.
var fire_cooldown_left: float = 0.0
var casting_fire: bool = false
var can_use_fire_skill: bool:
	get:
		return is_alive and not casting_fire and fire_cooldown_left <= 0.0

func _ready() -> void:
	timeToLive.timeout.connect(on_game_timer_timeout)
	timeToLive.start()
	Fx.set_crosshair(true)  # custom high-contrast crosshair for mouse aiming

func _exit_tree() -> void:
	Fx.set_crosshair(false)

func _physics_process(_delta):
	if not is_alive:
		velocity = Vector2.ZERO
		return

	var direction = Vector2.ZERO
	direction.x = Input.get_action_strength("move_right") - Input.get_action_strength("move_left")
	direction.y = Input.get_action_strength("move_down") - Input.get_action_strength("move_up")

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
	if not is_alive:
		return
	if event.is_action_pressed("shoot") and can_shoot:
		shoot()
	if event.is_action_released("fireSkill") and can_use_fire_skill:
		fire_skill_shooted()

# Aim at the mouse; fall back to the facing direction if the cursor is on top of the player.
func aim_direction() -> Vector2:
	var to_mouse := get_global_mouse_position() - global_position
	return to_mouse.normalized() if to_mouse.length() > 4.0 else last_direction

func shoot():
	can_shoot = false
	var bullet = bullet_scene.instantiate()
	bullet.position = position
	bullet.direction = aim_direction()
	get_parent().add_child(bullet)
	shoot_sound.play()

	if bullet.has_node("AnimatedSprite2D"):
		bullet.get_node("AnimatedSprite2D").play("shootnormal")
	await get_tree().create_timer(shoot_cooldown).timeout
	can_shoot = true

func take_damage(damage):
	if not is_alive:
		return
	currentHealth = clampf(currentHealth - damage, 0.0, healthMax)
	Fx.flash(player, Fx.COLOR_PLAYER_HIT, 0.25)
	Fx.damage_number(get_parent(), global_position, damage, Fx.COLOR_PLAYER_HIT)
	Fx.shake(get_tree(), 0.45)
	if currentHealth <= 0.0:
		die()

func die():
	is_alive = false
	velocity = Vector2.ZERO
	set_deferred("collision_layer", 0)  # enemies stop hitting/pushing the body
	player.play("died")
	timeToLive.stop()
	_end_round(GAME_OVER_SCENE, 1.3)

# Called by game_scene.gd (group "player") when the round is decided.
func on_round_ended():
	timeToLive.stop()

#Function show time in format min:sec
func timer_left_to_live():
	var minute = floor(timeToLive.time_left) / 60
	var second = int(timeToLive.time_left) % 60
	return [minute, second]

func _process(delta: float) -> void:
	label.text = "%02d:%02d" % timer_left_to_live()
	if fire_cooldown_left > 0.0:
		fire_cooldown_left = maxf(fire_cooldown_left - delta, 0.0)

# Fire skill
func fire_skill_shooted():
	casting_fire = true
	Fireskill_sound.play()
	var player_velocity = velocity
	velocity = Vector2.ZERO
	set_process_input(false) #Stop player's input

	get_tree().paused = true
	await get_tree().create_timer(0.4).timeout
	get_tree().paused = false
	set_process_input(true)

	casting_fire = false
	if not is_alive:
		return
	velocity = player_velocity # Restore player's velocity
	FireSkill.spawn_ring(fire_scene, position, get_parent())
	Fx.shake(get_tree(), 0.4)
	fire_cooldown_left = fire_skill_cooldown

# Time out and game over
func on_game_timer_timeout():
	if not is_alive:
		return
	_end_round(TIME_OUT_SCENE, 0.5, true)

# Routes the end of the round through the game scene so win/lose/timeout can't race.
# Falls back to a direct scene change if player.tscn is run on its own.
func _end_round(scene_path: String, delay: float, freeze: bool = false) -> void:
	var game = get_parent()
	if game != null and game.has_method("end_game"):
		game.end_game(scene_path, delay, freeze)
	else:
		await get_tree().create_timer(delay).timeout
		get_tree().paused = false
		get_tree().change_scene_to_file(scene_path)
