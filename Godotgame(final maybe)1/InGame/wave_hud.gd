class_name WaveHud extends CanvasLayer

## Top-centre HUD for the wave system: "WAVE 2/5 · ENEMIES 6", a big banner
## between waves, and the boss health bar while the boss is alive.

const FONT := preload("res://sprite/font/VCR_OSD_MONO_1.001.ttf")
const BOSS_NAME := "GATE GUARDIAN"

var _info: Label
var _banner: Label
var _boss_box: VBoxContainer
var _boss_bar: ProgressBar
var _boss: Node = null
var _boss_name: Label
var _banner_tween: Tween

func _ready():
	layer = 5

	_info = _label(42)
	_info.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_info.offset_left = -500
	_info.offset_right = 500
	_info.offset_top = 18
	_info.offset_bottom = 70
	add_child(_info)

	_banner = _label(150)
	_banner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_banner.offset_bottom = -300
	_banner.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_banner.modulate.a = 0.0
	add_child(_banner)

	_boss_box = VBoxContainer.new()
	_boss_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_boss_box.offset_left = -450
	_boss_box.offset_right = 450
	_boss_box.offset_top = 80
	_boss_box.offset_bottom = 160
	_boss_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_box.hide()
	add_child(_boss_box)
	var name_label := _label(34)
	name_label.text = BOSS_NAME
	_boss_name = name_label
	name_label.add_theme_color_override("font_color", Color(1, 0.85, 0.3))
	_boss_box.add_child(name_label)
	_boss_bar = ProgressBar.new()
	_boss_bar.custom_minimum_size = Vector2(900, 30)
	_boss_bar.show_percentage = false
	_boss_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0, 0, 0, 0.7)
	bg.border_color = Color.BLACK
	bg.set_border_width_all(4)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.85, 0.12, 0.12)
	_boss_bar.add_theme_stylebox_override("background", bg)
	_boss_bar.add_theme_stylebox_override("fill", fill)
	_boss_box.add_child(_boss_bar)

func _label(font_size: int) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", FONT)
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 10)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func show_banner(text: String, danger: bool = false, hold: float = 1.2) -> void:
	_banner.text = text
	_banner.add_theme_color_override("font_color", Color(1, 0.25, 0.2) if danger else Color(0.92, 0.91, 0.0))
	if _banner_tween:
		_banner_tween.kill()
	_banner.scale = Vector2(1.3, 1.3)
	_banner.pivot_offset = _banner.size / 2
	_banner_tween = create_tween()
	_banner_tween.set_parallel(true)
	_banner_tween.tween_property(_banner, "modulate:a", 1.0, 0.25)
	_banner_tween.tween_property(_banner, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_banner_tween.chain().tween_property(_banner, "modulate:a", 0.0, 0.5).set_delay(hold)

func track_boss(boss: Node) -> void:
	_boss = boss
	var custom = boss.get("boss_name")
	_boss_name.text = custom if custom else BOSS_NAME
	_boss_box.show()

func _process(_delta):
	var game = get_parent()
	if game == null:
		return
	var total: int = game.WAVES.size()
	var wave: int = game.current_wave
	if wave > 0:
		var wave_text := "BOSS WAVE" if wave == total else "WAVE %d/%d" % [wave, total - 1]
		wave_text = "LV%d  ·  %s" % [game.level, wave_text]
		_info.text = "%s  ·  ENEMIES %d" % [wave_text, game.living_enemy_count() + game._pending_spawns]
		if game.get("_exit_open"):
			_info.text = "LV%d  ·  THE GATE IS OPEN" % game.level
	if _boss_box.visible:
		if is_instance_valid(_boss) and not _boss.is_dead:
			_boss_bar.max_value = _boss.healthMax
			_boss_bar.value = _boss.currentHealth
		else:
			_boss_bar.value = 0
			if _boss_box.modulate.a >= 1.0:   # fade the bar out once the boss is gone
				var fade := _boss_box.create_tween()
				fade.tween_interval(1.0)
				fade.tween_property(_boss_box, "modulate:a", 0.0, 0.8)
				fade.tween_callback(func():
					_boss_box.hide()
					_boss_box.modulate.a = 1.0)
				_boss_box.modulate.a = 0.999
