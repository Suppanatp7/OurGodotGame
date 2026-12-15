extends CanvasLayer

## Autoload "Transition": fade to black, change scene, fade back in.
## Use Transition.change_scene(path) instead of get_tree().change_scene_to_file(path).
## Works while the game is paused, and ignores new requests during a fade.

@export var fade_time: float = 0.3

var _rect: ColorRect
var _busy := false

func _ready():
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rect = ColorRect.new()
	_rect.color = Color.BLACK
	_rect.modulate.a = 0.0
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_rect)

func is_busy() -> bool:
	return _busy

func change_scene(path: String) -> void:
	if _busy:
		return
	_busy = true
	_rect.mouse_filter = Control.MOUSE_FILTER_STOP  # block clicks during the fade
	var fade_out := create_tween()
	fade_out.tween_property(_rect, "modulate:a", 1.0, fade_time)
	await fade_out.finished
	get_tree().paused = false
	Engine.time_scale = 1.0
	get_tree().change_scene_to_file(path)
	await get_tree().process_frame
	await get_tree().process_frame
	var fade_in := create_tween()
	fade_in.tween_property(_rect, "modulate:a", 0.0, fade_time)
	await fade_in.finished
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_busy = false
