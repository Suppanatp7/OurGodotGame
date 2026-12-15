extends Area2D

## Player bullet. Layer "player_bullet"; mask: world, enemy.
## Passes through enemy bullets (only the fire skill burns those).
## Never just vanishes: hits play an impact, and at the end of its life it fizzles out.

const IMPACT_COLOR := Color(0.55, 0.85, 1.0)

@export var speed: float = 1000.0
@export var lifetime: float = 2.0  # ตั้งเวลาให้กระสุนหายอัตโนมัติ
@export var bullet_damage: float = 26.0

@onready var sprite = $AnimatedSprite2D

var direction = Vector2.ZERO
var pierce := 0          # enemies it can pass through (upgrade)
var split := false       # splits into 2 smaller shots on its first hit (upgrade)
var _spent := false      # so one bullet can't hit two things in the same frame
var _hit: Array = []     # enemies already hit (piercing / split shots skip them)

func _ready():
	body_entered.connect(_on_body_entered)
	if not sprite.is_playing():
		sprite.play("shootnormal")
	get_tree().create_timer(lifetime, false).timeout.connect(_expire)

func _process(delta):
	position += direction * speed * delta

func _on_body_entered(body):
	if _spent:
		return
	if body.is_in_group("enemy"):
		if _hit.has(body):
			return
		_hit.append(body)
		if body.has_method("take_damage"):
			body.take_damage(bullet_damage)
		if split:
			split = false
			_spawn_splits()
		if pierce > 0:
			pierce -= 1
			Fx.impact(get_parent(), global_position, Color(1.0, 0.95, 0.7), 0.6, 4)
			return
		_despawn(Color(1.0, 0.95, 0.7), 1.0)
	elif body is StaticBody2D:  # walls, pillars
		_despawn(IMPACT_COLOR, 1.1)

func _spawn_splits() -> void:
	var world := get_parent()
	if world == null:
		return
	for angle in [-0.7, 0.7]:
		var shard = duplicate()
		shard.direction = direction.rotated(angle)
		shard.bullet_damage = bullet_damage * 0.5
		shard.scale = scale * 0.65
		shard.pierce = 0
		shard.split = false
		shard._hit = _hit.duplicate()
		shard.position = position
		world.add_child.call_deferred(shard)

## Hit something: impact ring + sparks, bullet pops.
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

## Lifetime over: shrink and fade with a small puff.
func _expire() -> void:
	if _spent:
		return
	_spent = true
	set_deferred("monitoring", false)
	Fx.impact(get_parent(), global_position, IMPACT_COLOR, 0.5, 0)
	var tween := create_tween().set_parallel(true)
	tween.tween_property(self, "scale", scale * 0.2, 0.2)
	tween.tween_property(self, "modulate:a", 0.0, 0.2)
	tween.chain().tween_callback(queue_free)
