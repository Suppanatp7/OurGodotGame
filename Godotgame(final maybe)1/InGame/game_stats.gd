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
var start_ability := "fire"   # fire / lightning / blink / radiant (saved)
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
var ending := "win"   # which story the ending scene tells: win / died / timeout
var souls := 0              # currency for the shop (saved)
var souls_earned := 0       # this run
var shop_levels := {}       # shop item id -> level (saved)
var achievements := {}      # achievement id -> true (saved)
var total_kills := 0        # all runs (saved)
var elite_kills := 0        # all runs (saved)
var _wave_damage_start := 0.0
var _toast_layer: CanvasLayer
var _toast_queue: Array = []
var _toast_busy := false

# ---------------------------------------------------------------- shop
## id -> [name, description per level, max level, base cost, icon]
const SHOP := {
	"hp":    ["TOUGH SKIN",  "+40 max HP",            5, 40, "vitality"],
	"power": ["SHARP MIND",  "+6% damage",            5, 50, "damage"],
	"swift": ["LIGHT FEET",  "+5% move speed",        3, 40, "speed"],
	"dash":  ["QUICK STEP",  "-8% dash cooldown",     3, 45, "dash"],
	"luck":  ["LUCKY CHARM", "+5% potion drop chance", 3, 35, "vampire"],
}

func shop_level(id: String) -> int:
	return int(shop_levels.get(id, 0))

func shop_cost(id: String) -> int:
	return int(SHOP[id][3]) * (shop_level(id) + 1)

func buy(id: String) -> bool:
	if shop_level(id) >= int(SHOP[id][2]) or souls < shop_cost(id):
		return false
	souls -= shop_cost(id)
	shop_levels[id] = shop_level(id) + 1
	var bought := 0
	for k in shop_levels:
		bought += int(shop_levels[k])
	if bought >= 5:
		unlock("shopper")
	save_data()
	return true

## Permanent shop bonuses, applied to the player at the start of every level.
func apply_shop_bonuses(player: Node) -> void:
	player.healthMax += 40.0 * shop_level("hp")
	player.currentHealth = player.healthMax
	player.damage_mult *= 1.0 + 0.06 * shop_level("power")
	player.speed_mult *= 1.0 + 0.05 * shop_level("swift")
	player.dash_cooldown *= 1.0 - 0.08 * shop_level("dash")

func drop_bonus() -> float:
	return 0.05 * shop_level("luck")

# ---------------------------------------------------------------- achievements
## id -> [name, how to get it, icon]
const ACHIEVEMENTS := {
	"first_wave":  ["FIRST STEPS",    "Clear your first wave", "speed"],
	"guardian":    ["GATEBREAKER",    "Defeat the Gate Guardian", "pierce"],
	"lich":        ["SOUL RELEASE",   "Defeat the Lich", "storm"],
	"escape":      ["FREEDOM",        "Defeat your Shadow and escape", "radiance"],
	"hard_win":    ["NO MERCY",       "Escape on HARD", "inferno"],
	"speedrun":    ["SWIFT ESCAPE",   "Escape in under 13 minutes", "firerate"],
	"untouchable": ["UNTOUCHABLE",    "Clear a wave without getting hit", "dash"],
	"elite10":     ["ELITE HUNTER",   "Defeat 10 elites", "big"],
	"slayer":      ["SLAYER",         "Defeat 500 enemies in total", "sword"],
	"full_kit":    ["FULL ARSENAL",   "Own all 4 abilities in one run", "orbit"],
	"evolved":     ["EVOLUTION",      "Evolve an ability", "blink"],
	"shopper":     ["INVESTOR",       "Buy 5 shop upgrades", "vitality"],
}

func has_achievement(id: String) -> bool:
	return achievements.get(id, false)

func unlock(id: String) -> void:
	if has_achievement(id) or not ACHIEVEMENTS.has(id):
		return
	achievements[id] = true
	save_data()
	_toast_queue.append(id)
	if not _toast_busy:
		_show_next_toast()

func _show_next_toast() -> void:
	if _toast_queue.is_empty():
		_toast_busy = false
		return
	_toast_busy = true
	var id: String = _toast_queue.pop_front()
	if _toast_layer == null:
		_toast_layer = CanvasLayer.new()
		_toast_layer.layer = 90
		add_child(_toast_layer)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiStyle.box(Color(0.06, 0.05, 0.09, 0.95), UiStyle.GOLD, 4, 12, 16))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	panel.add_child(row)
	var icon := TextureRect.new()
	icon.texture = PixelArt.icon(ACHIEVEMENTS[id][2])
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.custom_minimum_size = Vector2(64, 64)
	icon.stretch_mode = TextureRect.STRETCH_SCALE
	row.add_child(icon)
	var col := VBoxContainer.new()
	col.add_child(UiStyle.label("ACHIEVEMENT UNLOCKED", 24, UiStyle.GOLD))
	col.add_child(UiStyle.label(ACHIEVEMENTS[id][0], 36, UiStyle.TEXT))
	row.add_child(col)
	_toast_layer.add_child(panel)
	panel.reset_size()
	panel.position = Vector2(1920 - panel.size.x - 30, -160)
	var tween := panel.create_tween()
	tween.tween_property(panel, "position:y", 30.0, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_interval(2.6)
	tween.tween_property(panel, "position:y", -160.0, 0.3)
	tween.tween_callback(func():
		panel.queue_free()
		_show_next_toast())

## Event hooks (called by the game)
func on_wave_started() -> void:
	_wave_damage_start = damage_taken

func on_wave_cleared() -> void:
	unlock("first_wave")
	if damage_taken - _wave_damage_start <= 0.0:
		unlock("untouchable")

func on_enemy_killed(was_elite: bool) -> void:
	total_kills += 1
	if was_elite:
		elite_kills += 1
		if elite_kills >= 10:
			unlock("elite10")
	if total_kills >= 500:
		unlock("slayer")

func on_boss_defeated(lvl: int) -> void:
	match lvl:
		1: unlock("guardian")
		2: unlock("lich")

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
	souls_earned = int((kills + wave_reached * 5 + (150 if result == "clear" else 0)) * [0.75, 1.0, 1.5][difficulty])
	souls += souls_earned
	if result == "clear":
		unlock("escape")
		if difficulty == 2:
			unlock("hard_win")
		if time_left < 13 * 60:
			unlock("speedrun")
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
	lines.append("SCORE %d   %s   +%d SOULS" % [score, "NEW BEST!" if new_best else "BEST %d" % best_score, souls_earned])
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
	cfg.set_value("settings", "start_ability", start_ability)
	cfg.set_value("settings", "tutorial_done", tutorial_done)
	cfg.set_value("progress", "souls", souls)
	cfg.set_value("progress", "shop", shop_levels)
	cfg.set_value("progress", "achievements", achievements)
	cfg.set_value("progress", "total_kills", total_kills)
	cfg.set_value("progress", "elite_kills", elite_kills)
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
	start_ability = cfg.get_value("settings", "start_ability", "fire")
	tutorial_done = cfg.get_value("settings", "tutorial_done", false)
	souls = cfg.get_value("progress", "souls", 0)
	shop_levels = cfg.get_value("progress", "shop", {})
	achievements = cfg.get_value("progress", "achievements", {})
	total_kills = cfg.get_value("progress", "total_kills", 0)
	elite_kills = cfg.get_value("progress", "elite_kills", 0)
