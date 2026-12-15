class_name FireSkill extends Area2D

## One flame of the fire skill. Damages every enemy standing in it every damage_freq seconds,
## and burns away enemy bullets that touch it (a defensive panic button).
## Layer: none; mask: enemy, enemy_bullet.

const DIRECTIONS := [
	Vector2(0, -1),   # Up
	Vector2(1, -1),   # Up-Right
	Vector2(1, 0),    # Right
	Vector2(1, 1),    # Down-Right
	Vector2(0, 1),    # Down
	Vector2(-1, 1),   # Down-Left
	Vector2(-1, 0),   # Left
	Vector2(-1, -1),  # Up-Left
]

@export var lifetime: float = 2.0
@export var damage_freq: float = 0.3
@export var fire_damage: float = 10.0

@onready var sprite = $AnimatedSprite2D

var targets: Array[Node2D] = []
var damage_timer: Timer

# Spawns the ring of 8 flames around origin.
static func spawn_ring(scene: PackedScene, origin: Vector2, parent: Node, spacing: float = 64.0, damage_mult: float = 1.0) -> void:
	if parent == null:
		push_warning("FireSkill.spawn_ring: parent is null")
		return
	for direction in DIRECTIONS:
		var fire = scene.instantiate()
		fire.position = origin + direction * spacing
		fire.rotation = direction.angle()
		fire.fire_damage *= damage_mult
		parent.add_child(fire)

func _ready():
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	area_entered.connect(_on_area_entered)
	sprite.play("fire")

	# Pop in, then fade out at the end of the lifetime (ตั้ง Timer ให้ลบ skill อัตโนมัติ)
	var base_scale := scale
	scale = base_scale * 0.4
	create_tween().tween_property(self, "scale", base_scale, 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	get_tree().create_timer(maxf(lifetime - 0.35, 0.05), false).timeout.connect(_fade_out)

	damage_timer = Timer.new()
	damage_timer.wait_time = damage_freq
	damage_timer.one_shot = false # Make it repeat
	damage_timer.timeout.connect(_on_damage_timer_timeout)
	add_child(damage_timer)

func _on_body_entered(body):
	if body.is_in_group("enemy") and not targets.has(body):
		targets.append(body)
		if damage_timer.is_stopped():
			damage_timer.start()

# Burn enemy bullets.
func _on_area_entered(area):
	if area.is_in_group("BossBullet") and area.has_method("burn"):
		area.burn()

func _fade_out() -> void:
	set_deferred("monitoring", false)
	damage_timer.stop()
	var tween := create_tween().set_parallel(true)
	tween.tween_property(self, "modulate:a", 0.0, 0.35)
	tween.tween_property(self, "scale", scale * 1.15, 0.35)
	tween.chain().tween_callback(queue_free)

## Last time each enemy was burned (instance id -> msec). A big enemy standing in
## many flames at once is still only burned once per tick.
static var _last_burn := {}

func _on_damage_timer_timeout():
	var now := Time.get_ticks_msec()
	for target in targets.duplicate():
		if is_instance_valid(target) and not target.get("is_dead"):
			var id: int = target.get_instance_id()
			if now - int(_last_burn.get(id, -100000)) < int(damage_freq * 900.0):
				continue
			_last_burn[id] = now
			target.take_damage(fire_damage)
		else:
			targets.erase(target)
	if targets.is_empty():
		damage_timer.stop()

func _on_body_exited(body):
	targets.erase(body)
	if targets.is_empty():
		damage_timer.stop()
