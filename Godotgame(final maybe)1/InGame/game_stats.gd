extends Node

## Autoload "GameStats".
## - Run statistics (kills, wave, time, HP) and the score shown on the result screens.
## - Best score / fastest clear, plus settings (volumes, fullscreen), saved to user://save.cfg.
## - Creates "Music" and "SFX" audio buses and routes every sound player to one of them
##   automatically: a player named "Music" goes to Music, everything else to SFX.
## - F11 toggles fullscreen anywhere.

const SAVE_PATH := "user://save.cfg"
const ROUND_TIME := 300.0
const FONT := preload("res://sprite/font/VCR_OSD_MONO_1.001.ttf")

# ---- current / last run
var level := 1           # level being played (1 dungeon, 2 crypt)
var level_reached := 1
var continuing := false  # true while moving from one level to the next
var carry := {}          # player HP / upgrades carried into the next level
var time_used := 0.0     # seconds spent in levels already finished
var difficulty := 1      # 0 easy, 1 normal, 2 hard (saved)
var tutorial_done := false
var kills := 0
var boss_killed := false
var damage_taken := 0.0
var wave_reached := 0
var waves_total := 4
var time_left := 0.0
var hp_left := 0.0
var result := ""        # "clear", "game_over", "time_out" ("" = no run yet)
var score := 0
var new_best := false

# ---- saved
var best_score := 0
var best_clear_time := 0.0   # seconds; 0 = never cleared
var master_volume := 1.0
var music_volume := 0.8
var sfx_volume := 1.0
var fullscreen := false

func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_buses()
	load_data()
	apply_settings()
	get_tree().node_added.connect(_on_node_added)

func _input(event):
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F11:
		set_fullscreen(not fullscreen)

# ---------------------------------------------------------------- audio
func _setup_buses() -> void:
	for bus_name in ["Music", "SFX"]:
		if AudioServer.get_bus_index(bus_name) == -1:
			AudioServer.add_bus()
			var index := AudioServer.bus_count - 1
			AudioServer.set_bus_name(index, bus_name)
			AudioServer.set_bus_send(index, "Master")

func _on_node_added(node: Node) -> void:
	if (node is AudioStreamPlayer or node is AudioStreamPlayer2D) and node.bus == &"Master":
		node.bus = &"Music" if node.name == "Music" else &"SFX"

func _apply_bus(bus_name: String, linear: float) -> void:
	var index := AudioServer.get_bus_index(bus_name)
	if index == -1:
		return
	AudioServer.set_bus_mute(index, linear <= 0.001)
	AudioServer.set_bus_volume_db(index, linear_to_db(maxf(linear, 0.001)))

func set_volume(bus_name: String, linear: float) -> void:
	match bus_name:
		"Master": master_volume = linear
		"Music": music_volume = linear
		"SFX": sfx_volume = linear
	_apply_bus(bus_name, linear)
	save_data()

func get_volume(bus_name: String) -> float:
	match bus_name:
		"Music": return music_volume
		"SFX": return sfx_volume
	return master_volume

## A "LABEL [-----o---]" row bound to an audio bus. Used by Settings and the pause menu.
func make_volume_row(bus_name: String, label_text: String, font_size: int, slider_width: float) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 30)
	var label := Label.new()
	label.text = label_text
	label.add_theme_font_override("font", FONT)
	label.add_theme_font_size_override("font_size", font_size)
	label.custom_minimum_size.x = font_size * 4.2
	row.add_child(label)
	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.custom_minimum_size = Vector2(slider_width, 60)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.value = get_volume(bus_name)
	slider.value_changed.connect(func(v: float): set_volume(bus_name, v))
	row.add_child(slider)
	return row

func set_fullscreen(on: bool, save: bool = true) -> void:
	fullscreen = on
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if on else DisplayServer.WINDOW_MODE_WINDOWED)
	if save:
		save_data()

func apply_settings() -> void:
	_apply_bus("Master", master_volume)
	_apply_bus("Music", music_volume)
	_apply_bus("SFX", sfx_volume)
	if fullscreen:
		set_fullscreen(true, false)

# ---------------------------------------------------------------- runs
func start_run(total_waves: int) -> void:
	level = 1
	level_reached = 1
	carry = {}
	time_used = 0.0
	kills = 0
	boss_killed = false
	damage_taken = 0.0
	wave_reached = 0
	waves_total = total_waves
	time_left = 0.0
	hp_left = 0.0
	result = ""
	score = 0
	new_best = false

func finish_run(run_result: String, seconds_left: float, hp: float, wave: int, lvl: int = 1) -> void:
	result = run_result
	time_left = seconds_left
	hp_left = hp
	wave_reached = wave
	level_reached = lvl
	score = kills * 50 + wave_reached * 100 + (lvl - 1) * 1000
	if result == "clear":
		score += 2000 + int(time_left) * 5 + int(hp_left)
		var used := time_used + ROUND_TIME - time_left
		time_left = used   # shown as the total clear time
		if best_clear_time <= 0.0 or used < best_clear_time:
			best_clear_time = used
	score = int(score * [0.75, 1.0, 1.5][difficulty])
	new_best = score > best_score
	if new_best:
		best_score = score
	save_data()

static func format_time(seconds: float) -> String:
	return "%02d:%02d" % [int(seconds) / 60, int(seconds) % 60]

func summary_text() -> String:
	var lines := PackedStringArray()
	if result == "clear":
		lines.append("TIME %s   KILLS %d   HP %d" % [format_time(time_left), kills, int(hp_left)])
	else:
		var wave_text := "FINAL BOSS" if wave_reached > waves_total else "%d/%d" % [maxi(wave_reached, 1), waves_total]
		lines.append("LEVEL %d   WAVE %s   KILLS %d" % [level_reached, wave_text, kills])
	lines.append("SCORE %d   %s" % [score, "NEW BEST!" if new_best else "BEST %d" % best_score])
	return "\n".join(lines)

## Adds the run summary to a result screen. Returns null if there was no run.
func add_summary_label(parent: Control, top: float) -> Label:
	if result == "":
		return null
	var label := Label.new()
	label.text = summary_text()
	label.add_theme_font_override("font", FONT)
	label.add_theme_font_size_override("font_size", 56)
	label.add_theme_color_override("font_color", Color(1, 0.85, 0.3) if new_best else Color.WHITE)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 10)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.position = Vector2(0, top)
	label.size = Vector2(1920, 150)
	parent.add_child(label)
	return label

# ---------------------------------------------------------------- difficulty
const DIFFICULTY_NAMES := ["EASY", "NORMAL", "HARD"]

## Scales an enemy or boss for the chosen difficulty. Call before add_child().
func apply_difficulty(enemy: Node) -> void:
	var hp: float = [0.7, 1.0, 1.4][difficulty]
	var dmg: float = [0.7, 1.0, 1.3][difficulty]
	enemy.healthMax *= hp
	for key in ["contact_damage", "bullet_damage", "charge_damage"]:
		if key in enemy:
			enemy.set(key, enemy.get(key) * dmg)
	if difficulty == 2 and "speed" in enemy:
		enemy.speed *= 1.1

## Extra damage multiplier on the player (the hits themselves are already scaled).
func damage_taken_mult() -> float:
	return 1.0

func set_difficulty(value: int) -> void:
	difficulty = clampi(value, 0, 2)
	save_data()

# ---------------------------------------------------------------- save
func save_data() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("best", "score", best_score)
	cfg.set_value("best", "clear_time", best_clear_time)
	cfg.set_value("settings", "master", master_volume)
	cfg.set_value("settings", "music", music_volume)
	cfg.set_value("settings", "sfx", sfx_volume)
	cfg.set_value("settings", "fullscreen", fullscreen)
	cfg.set_value("settings", "difficulty", difficulty)
	cfg.set_value("settings", "tutorial_done", tutorial_done)
	cfg.save(SAVE_PATH)

func load_data() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	best_score = cfg.get_value("best", "score", 0)
	best_clear_time = cfg.get_value("best", "clear_time", 0.0)
	master_volume = cfg.get_value("settings", "master", 1.0)
	music_volume = cfg.get_value("settings", "music", 0.8)
	sfx_volume = cfg.get_value("settings", "sfx", 1.0)
	fullscreen = cfg.get_value("settings", "fullscreen", false)
	difficulty = cfg.get_value("settings", "difficulty", 1)
	tutorial_done = cfg.get_value("settings", "tutorial_done", false)
