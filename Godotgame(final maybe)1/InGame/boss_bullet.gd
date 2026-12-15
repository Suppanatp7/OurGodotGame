extends Area2D

## Boss bullet. Layer "enemy_bullet"; mask: world, player.
## The fire skill's flames burn these (see fire_skill.gd); player bullets pass through.

@export var speed: float = 1000.0
@export var lifetime: float = 2.0
@export var bullet_damage: float = 100

@onready var sprite = $AnimatedSprite2D

var direction = Vector2.ZERO
var _spent := false

func _ready():
	body_entered.connect(_on_body_entered)
	get_tree().create_timer(lifetime, false).timeout.connect(queue_free)

func _process(delta):
	position += direction * speed * delta

func _on_body_entered(body):
	if _spent:
		return
	if body.is_in_group("player"):
		if body.get("invulnerable"):
			return  # dashed through it
		body.take_damage(bullet_damage)
		_despawn()
	elif body is StaticBody2D:  # walls
		_despawn()

func _despawn():
	_spent = true
	queue_free()
