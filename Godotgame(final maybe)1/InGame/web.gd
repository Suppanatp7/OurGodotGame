extends Sprite2D

## A spider web on the floor: slows the player while they stand on it, then fades.

@export var radius: float = 90.0
@export var lifetime: float = 5.0

func _ready():
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.3)
	get_tree().create_timer(lifetime, false).timeout.connect(func():
		var fade := create_tween()
		fade.tween_property(self, "modulate:a", 0.0, 0.6)
		fade.tween_callback(queue_free))

func _physics_process(_delta):
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player and player.global_position.distance_to(global_position) < radius and player.has_method("apply_slow"):
		player.apply_slow(0.5, 0.4)
