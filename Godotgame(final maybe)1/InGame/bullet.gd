extends Area2D

## Player bullet. Layer "player_bullet"; mask: world, enemy, enemy_bullet.

@export var speed: float = 1000.0
@export var lifetime: float = 2.0  # ตั้งเวลาให้กระสุนหายอัตโนมัติ
@export var bullet_damage: float = 10

@onready var sprite = $AnimatedSprite2D

var direction = Vector2.ZERO
var _spent := false  # so one bullet can't hit two things in the same frame

func _ready():
	body_entered.connect(_on_body_entered)
	area_entered.connect(_on_area_entered)
	get_tree().create_timer(lifetime, false).timeout.connect(queue_free)

func _process(delta):
	position += direction * speed * delta

func _on_body_entered(body):
	if _spent:
		return
	if body.is_in_group("enemy"):
		if body.has_method("take_damage"):
			body.take_damage(bullet_damage)
		_despawn()
	elif body is StaticBody2D:  # walls
		_despawn()

# Player bullets cancel boss bullets.
func _on_area_entered(area):
	if _spent:
		return
	if area.is_in_group("BossBullet"):
		area.queue_free()
		_despawn()

func _despawn():
	_spent = true
	queue_free()
