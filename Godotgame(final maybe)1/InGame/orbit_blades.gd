class_name OrbitBlades extends Node2D

## Blades circling the player (ORBIT BLADES upgrade). Each blade is an Area2D
## (mask: enemy) that hurts an enemy it touches at most once every hit_cooldown.

@export var radius: float = 170.0
@export var spin_speed: float = 3.2   # radians per second
@export var damage: float = 14.0
@export var hit_cooldown: float = 0.45

var _blades: Array[Area2D] = []
var _recent := {}   # enemy instance id -> seconds until it can be hit again
var damage_mult := 1.0

func set_count(count: int) -> void:
	while _blades.size() < count:
		var blade := Area2D.new()
		blade.collision_layer = 0
		blade.collision_mask = 4   # enemy
		var shape := CollisionShape2D.new()
		var circle := CircleShape2D.new()
		circle.radius = 34.0
		shape.shape = circle
		blade.add_child(shape)
		var art := Sprite2D.new()
		art.texture = PixelArt.blade_texture()
		art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		art.scale = Vector2(5, 5)
		blade.add_child(art)
		add_child(blade)
		_blades.append(blade)
		Fx.burst(get_parent().get_parent(), global_position, Color(0.75, 0.85, 1.0), 12, 220.0, 0.35)

func _physics_process(delta):
	if _blades.is_empty():
		return
	rotation += spin_speed * delta
	for i in _blades.size():
		var blade := _blades[i]
		blade.position = Vector2.RIGHT.rotated(TAU * i / _blades.size()) * radius
		blade.get_child(1).rotation -= 14.0 * delta   # each blade spins on itself too
	for id in _recent.keys():
		_recent[id] -= delta
		if _recent[id] <= 0.0:
			_recent.erase(id)
	for blade in _blades:
		for body in blade.get_overlapping_bodies():
			if body.is_in_group("enemy") and not body.get("is_dead") and not _recent.has(body.get_instance_id()):
				_recent[body.get_instance_id()] = hit_cooldown
				body.take_damage(damage * damage_mult)
				Fx.impact(get_parent().get_parent(), blade.global_position, Color(0.8, 0.9, 1.0), 0.5, 4)
