extends TextureProgressBar

## Reads healthMax / currentHealth from the character it belongs to.
## Works both as a direct child of the character and inside a HUD CanvasLayer
## of the character's scene (then the scene owner is used).

@onready var timer = $Timer
@onready var damageBar = $damageBar

var parent
var health: float

func _ready():
	mouse_filter = Control.MOUSE_FILTER_IGNORE  # never block clicks / the crosshair
	damageBar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent = get_parent()
	if not ("currentHealth" in parent):
		parent = owner
	health = parent.healthMax
	self.max_value = health
	damageBar.max_value = health
	self.value = health
	damageBar.value = health
	timer.start()

func _process(_delta):
	if not is_instance_valid(parent):
		return
	if parent.healthMax != max_value:   # max HP can change (VITALITY upgrade, difficulty)
		max_value = parent.healthMax
		damageBar.max_value = parent.healthMax
		health = parent.healthMax
	if parent is Player:
		self.visible = true
		damageBar.visible = true
		damageBar.value = parent.currentHealth
	elif (parent.currentHealth != health) and (parent.currentHealth > 0):
		self.visible = true
		damageBar.visible = true
		damageBar.value = parent.currentHealth  # Instantly update damageBar
	else:
		self.visible = false

func _on_timer_timeout() -> void:
	if is_instance_valid(parent):
		self.value = parent.currentHealth  # After delay, update HP bar
