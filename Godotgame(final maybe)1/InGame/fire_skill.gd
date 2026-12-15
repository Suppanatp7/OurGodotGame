extends Area2D

@export var lifetime = 2
@export var damage_freq = 0.3
@export var space = 64

@export var fire_damage = 15.0

@onready var sprite = $AnimatedSprite2D

var target = null
var damage_timer: Timer

var sum = 0

func _ready():	
	connect("body_entered", Callable(self, "_on_body_entered"))
	connect("body_exited", Callable(self, "_on_body_exited"))

	# ตั้ง Timer ให้ลบ skill อัตโนมัติ
	var timer = Timer.new()
	timer.wait_time = lifetime
	timer.one_shot = true
	timer.timeout.connect(queue_free)
	add_child(timer)
	timer.start()
	
	damage_timer = Timer.new()
	damage_timer.wait_time = damage_freq 
	damage_timer.timeout.connect(_on_damage_timer_timeout)
	damage_timer.one_shot = false # Make it repeat
	add_child(damage_timer)

# Fire skill
func fire_skill(position, parent):
	if parent:
		var directions = [
			Vector2(0, -1),   # Up
			Vector2(1, -1),   # Up-Right
			Vector2(1, 0),    # Right
			Vector2(1, 1),    # Down-Right
			Vector2(0, 1),    # Down
			Vector2(-1, 1),   # Down-Left
			Vector2(-1, 0),   # Left
			Vector2(-1, -1)  # Up-Left
			]

		for direction in directions:
			var fire = duplicate()
			fire.position = position + direction * space # Adjust distance as needed
			fire.rotation = direction.angle()
			parent.add_child(fire)
			
			if fire.has_node("AnimatedSprite2D"):
				fire.get_node("AnimatedSprite2D").play("fire")
	else:
		print("Parent node is null (player script):")

func _on_body_entered(body):
	if body.is_in_group("enemy"):
		target = body
		damage_timer.start()

func _on_damage_timer_timeout():
	if is_instance_valid(target):
		if target:
			target.take_damage(fire_damage)
			print(fire_damage)
			sum += fire_damage
	else:
		damage_timer.stop()

# Time is stop when enermy is not into collision area.
func _on_body_exited(body):
	if body == target:
		damage_timer.stop()
		target = null
