extends Area2D

## Boss / shooter bullet. Layer "enemy_bullet"; mask: world, player.
## The fire skill's flames burn these (burn()); player bullets pass through.
## Never just vanishes: hits play an impact, and at the end of its life it fizzles out.

const IMPACT_COLOR := Color(1.0, 0.35, 0.4)

@export var speed: float = 1000.0
@export var lifetime: float = 2.0
@export var bullet_damage: float = 100

@onready var sprite = $AnimatedSprite2D

var direction = Vector2.ZERO
var impact_color := Color(0, 0, 0, 0)  # set by throwers (bones); else from modulate
var _spent := false

func _ready():
	body_entered.connect(_on_body_entered)
	get_tree().create_timer(lifetime, false).timeout.connect(_expire)

func _process(delta):
	position += direction * speed * delta

# Shooter bullets are tinted green via modulate; match the impact to it.
func _color() -> Color:
	if impact_color.a > 0.0:
		return impact_color
	return IMPACT_COLOR if modulate.is_equal_approx(Color.WHITE) else Color(modulate, 1.0)

func _on_body_entered(body):
	if _spent:
		return
	if body.is_in_group("player"):
		if body.get("invulnerable"):
			return  # dashed through it
		body.take_damage(bullet_damage)
		_despawn(_color(), 1.2)
	elif body is StaticBody2D:  # walls, pillars
		_despawn(_color(), 1.0)

## Burned by the fire skill.
func burn() -> void:
	_despawn(Color(1.0, 0.55, 0.15), 1.0)

## Cut by the sword / wiped by Radiant Burst.
func cut() -> void:
	_despawn(Color(0.8, 0.95, 1.0), 0.9)

func _despawn(color: Color, size: float) -> void:
	if _spent:
		return
	_spent = true
	set_process(false)
	set_deferred("monitoring", false)
	Fx.impact(get_parent(), global_position, color, size)
	var tween := create_tween().set_parallel(true)
	tween.tween_property(self, "scale", scale * 1.5, 0.08)
	tween.tween_property(self, "modulate:a", 0.0, 0.08)
	tween.chain().tween_callback(queue_free)

func _expire() -> void:
	if _spent:
		return
	_spent = true
	set_deferred("monitoring", false)
	Fx.impact(get_parent(), global_position, _color(), 0.6, 0)
	var tween := create_tween().set_parallel(true)
	tween.tween_property(self, "scale", scale * 0.2, 0.25)
	tween.tween_property(self, "modulate:a", 0.0, 0.25)
	tween.chain().tween_callback(queue_free)
