extends Camera2D

## Trauma-based screen shake. Call add_trauma(0..1) or Fx.shake().

@export var max_offset: float = 35.0
@export var decay: float = 2.5  # trauma lost per second

var trauma := 0.0

func _ready():
	add_to_group("camera_shake")

func add_trauma(amount: float) -> void:
	trauma = clampf(trauma + amount, 0.0, 1.0)

func _process(delta):
	if trauma > 0.0:
		trauma = maxf(trauma - decay * delta, 0.0)
		var strength := trauma * trauma  # squared feels smoother
		offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * max_offset * strength
	elif offset != Vector2.ZERO:
		offset = Vector2.ZERO
