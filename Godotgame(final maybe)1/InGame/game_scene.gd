extends Node2D

## Runs the level: spawns waves of enemies, then the boss, and owns the round's
## outcome. Win (boss dead), player death and time-out all go through end_game(),
## so only the first one to happen changes the scene.
##
## Two levels: the dungeon (boss: Gate Guardian), then through the gate into the
## crypt (boss: the Lich). Both use this scene; GameStats.level says which one,
## and the player's HP and upgrades carry over (GameStats.carry).
##
## Edit LEVEL_1 / LEVEL_2 to tune. Each wave is a list of [enemy_type, count];
## "boss" / "lich" spawn a boss. The last wave of a level must contain its boss.

const CLEAR_SCENE := "res://InGame/ending_scene.tscn"   # ending story, then GameClearScene
const GAME_SCENE := "res://InGame/GameScene.tscn"
const ENEMY_SCENE := preload("res://InGame/enemy.tscn")
const BOSS_SCENE := preload("res://InGame/boss.tscn")
const LICH_SCRIPT := preload("res://InGame/lich.gd")
const LAST_LEVEL := 2

const LEVEL_1 := [
	[["bat", 3], ["slime", 2]],
	[["bat", 3], ["runner", 2], ["skeleton", 2]],
	[["slime", 2], ["runner", 2], ["tank", 1], ["bomber", 2], ["ghost", 2]],
	[["bat", 2], ["tank", 2], ["shooter", 2], ["skeleton", 2], ["bomber", 2], ["cultist", 2]],
	[["boss", 1], ["bat", 3]],
]

const LEVEL_2 := [
	[["skeleton", 3], ["mummy", 1], ["ghost", 2]],
	[["mummy", 2], ["bomber", 3], ["cultist", 1], ["slime", 2]],
	[["ghost", 3], ["skeleton", 3], ["tank", 2], ["shooter", 2]],
	[["mummy", 3], ["cultist", 2], ["bomber", 2], ["ghost", 2], ["runner", 3]],
	[["lich", 1], ["skeleton", 2]],
]

var level := 1
var WAVES: Array = LEVEL_1   # the current level's waves (read by WaveHud)

@export var clear_delay: float = 2.0       # lets the boss death land before the clear screen
@export var wave_break: float = 3.0        # pause between waves
@export var spawn_interval: float = 0.35   # stagger between enemies of a wave
@export var spawn_warning: float = 0.8     # red marker shown before an enemy appears
@export var min_spawn_distance: float = 700.0

var game_ended := false
var current_wave := 0        # 1-based once started
var boss: Node = null
var _pending_spawns := 0
var _wave_running := false
var _hud: WaveHud

@onready var _music: AudioStreamPlayer = get_node_or_null("Music")
@onready var map: DungeonMap = $DungeonMap

func _enter_tree():
	# Runs before the map's _ready, so the map is drawn in the right theme.
	if GameStats.continuing:
		level = GameStats.level
	else:
		level = 1
		GameStats.start_run((LEVEL_1.size() - 1) + (LEVEL_2.size() - 1))
	GameStats.continuing = false
	GameStats.level = level
	WAVES = LEVEL_1 if level == 1 else LEVEL_2
	$DungeonMap.map_theme = "dungeon" if level == 1 else "crypt"

func _ready():
	if level > 1:
		_restore_player.call_deferred()
		if _music:
			_music.pitch_scale = 0.88
	add_child(PauseMenu.new())
	if level == 1 and not GameStats.tutorial_done:
		add_child(Tutorial.new())
	_hud = WaveHud.new()
	add_child(_hud)
	await get_tree().create_timer(1.0, false).timeout
	_start_wave(1)

# ---------------------------------------------------------------- waves
func _start_wave(number: int) -> void:
	if game_ended:
		return
	current_wave = number
	_wave_running = true
	var is_boss_wave := number == WAVES.size()
	var title := "BOSS" if is_boss_wave else "WAVE %d" % number
	if number == 1:
		title = "LEVEL %d\n%s" % [level, "THE DUNGEON" if level == 1 else "THE CRYPT"]
	_hud.show_banner(title, is_boss_wave, 1.8 if number == 1 else 1.2)
	if is_boss_wave and _music:
		_music.pitch_scale = 1.08 if level == 1 else 0.95

	var queue := []
	for entry in WAVES[number - 1]:
		for i in entry[1]:
			queue.append(entry[0])
	if not is_boss_wave:
		queue.shuffle()
	_pending_spawns = queue.size()
	for i in queue.size():
		get_tree().create_timer(1.0 + i * spawn_interval, false).timeout.connect(_spawn_with_warning.bind(queue[i]))

func _spawn_with_warning(type_name: String) -> void:
	if game_ended:
		return
	var pos := _pick_spawn_position()
	var marker := Sprite2D.new()
	marker.texture = Pickup._glow_texture()
	marker.modulate = Color(1, 0.15, 0.15, 0.0)
	marker.position = pos
	marker.scale = Vector2(2.2, 2.2) if type_name in ["boss", "lich"] else Vector2(1.2, 1.2)
	add_child(marker)
	var tween := marker.create_tween()
	tween.tween_property(marker, "modulate:a", 0.9, spawn_warning * 0.5)
	tween.tween_property(marker, "modulate:a", 0.4, spawn_warning * 0.5)
	tween.tween_callback(func():
		marker.queue_free()
		_pending_spawns -= 1
		spawn_enemy(type_name, pos))

## Spawns an enemy (or the boss) at a local position. Returns the node.
func spawn_enemy(type_name: String, local_pos: Vector2) -> Node:
	if game_ended:
		return null
	var node: Node2D
	if type_name == "boss" or type_name == "lich":
		node = BOSS_SCENE.instantiate()
		if type_name == "lich":
			node.set_script(LICH_SCRIPT)
			node.configure()
		boss = node
		_hud.track_boss(node)
	else:
		node = ENEMY_SCENE.instantiate()
		node.apply_type(type_name)
	GameStats.apply_difficulty(node)
	node.position = local_pos
	add_child(node)
	Fx.burst(self, to_global(local_pos), Color(0.8, 0.2, 0.2), 14, 260.0, 0.4)
	return node

## Used by the boss to summon minions around itself (deferred: safe from physics callbacks).
func spawn_enemy_near(type_name: String, global_pos: Vector2, radius: float) -> void:
	var offset := Vector2.RIGHT.rotated(randf() * TAU) * radius
	var local := map.clamp_point(to_local(global_pos + offset))
	if map.is_blocked(local):
		local = _pick_spawn_position()
	call_deferred("spawn_enemy", type_name, local)

func _pick_spawn_position() -> Vector2:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	var area := map.get_spawn_rect()
	var best := area.get_center()
	var best_dist := -1.0
	for i in 40:
		var p := Vector2(randf_range(area.position.x, area.end.x), randf_range(area.position.y, area.end.y))
		if map.is_blocked(p):
			continue
		if player == null:
			return p
		var d := to_global(p).distance_to(player.global_position)
		if d >= min_spawn_distance:
			return p
		if d > best_dist:
			best_dist = d
			best = p
	return best

func living_enemy_count() -> int:
	var count := 0
	for enemy in get_tree().get_nodes_in_group("enemy"):
		if is_instance_valid(enemy) and not enemy.is_queued_for_deletion() and not enemy.get("is_dead"):
			count += 1
	return count

func on_enemy_died():
	_check_wave_cleared.call_deferred()

func _check_wave_cleared() -> void:
	if game_ended or not _wave_running or _pending_spawns > 0 or living_enemy_count() > 0:
		return
	_wave_running = false
	if current_wave >= WAVES.size():
		end_game(CLEAR_SCENE, clear_delay)  # boss wave cleared some other way
		return
	Fx.slow_motion(get_tree(), 0.35, 0.45)
	_hud.show_banner("WAVE CLEARED", false, 1.5)
	get_tree().create_timer(1.6, false).timeout.connect(_offer_upgrade)

## Between waves: pick 1 of 3 upgrades, then the next wave starts.
func _offer_upgrade() -> void:
	if game_ended:
		return
	var player := get_tree().get_first_node_in_group("player")
	var choices := UpgradeMenu.roll_choices(player.upgrade_levels if player else {})
	if player == null or choices.is_empty() or not player.is_alive:
		get_tree().create_timer(wave_break, false).timeout.connect(_start_wave.bind(current_wave + 1))
		return
	var menu := UpgradeMenu.new().setup(choices, player.upgrade_levels)
	menu.picked.connect(func(id: String):
		if is_instance_valid(player):
			player.apply_upgrade(id)
		get_tree().create_timer(wave_break - 1.0, false).timeout.connect(_start_wave.bind(current_wave + 1)))
	add_child(menu)

func on_boss_died():
	# Killing the boss wins the level; remaining minions die with it.
	for enemy in get_tree().get_nodes_in_group("enemy"):
		if is_instance_valid(enemy) and enemy != boss and not enemy.get("is_dead") and enemy.has_method("die"):
			enemy.drop_chance = 0.0
			enemy.die()
	if level < LAST_LEVEL:
		_advance_level()
		return
	_hud.show_banner("VICTORY!", true, 2.0)
	end_game(CLEAR_SCENE, clear_delay)

## Level boss down: the gate opens and the run continues in the next level.
func _advance_level() -> void:
	if game_ended:
		return
	game_ended = true
	get_tree().call_group("player", "on_round_ended")
	var player := get_tree().get_first_node_in_group("player")
	if player:
		GameStats.carry = {
			"hp": player.currentHealth,
			"upgrades": player.upgrade_levels.duplicate(),
			"fire_cd": player.fire_cooldown_left,
		}
		GameStats.time_used += GameStats.ROUND_TIME - player.timeToLive.time_left
	GameStats.level = level + 1
	GameStats.continuing = true
	_hud.show_banner("GUARDIAN DEFEATED!", false, 1.6)
	get_tree().create_timer(2.0, false).timeout.connect(func():
		map.open_gate()
		Fx.shake(get_tree(), 0.5)
		_hud.show_banner("THE GATE OPENS...", false, 1.8))
	get_tree().create_timer(5.0, false).timeout.connect(func(): Transition.change_scene(GAME_SCENE))

## Level 2+: give the player back their HP and upgrades from the last level.
func _restore_player() -> void:
	var player := get_tree().get_first_node_in_group("player")
	if player == null or GameStats.carry.is_empty():
		return
	for id in GameStats.carry["upgrades"]:
		for i in GameStats.carry["upgrades"][id]:
			player.apply_upgrade(id, true)
	player.currentHealth = minf(GameStats.carry["hp"] + 150.0, player.healthMax)  # a little rest between levels
	player.fire_cooldown_left = GameStats.carry["fire_cd"]

# ---------------------------------------------------------------- outcome
func _record_result(scene_path: String) -> void:
	var result := "clear"
	if scene_path.contains("game_over"):
		result = "game_over"
	elif scene_path.contains("time_out"):
		result = "time_out"
	var player := get_tree().get_first_node_in_group("player")
	var seconds_left := 0.0
	var hp := 0.0
	if player:
		seconds_left = player.timeToLive.time_left if result != "time_out" else 0.0
		hp = player.currentHealth
	var waves_before := (LEVEL_1.size() - 1) * (level - 1)
	var wave_number := waves_before + mini(current_wave, WAVES.size() - 1)
	if result == "clear" or (current_wave == WAVES.size() and level == LAST_LEVEL):
		wave_number += 1   # reached the final boss
	GameStats.finish_run(result, seconds_left, hp, wave_number, level)

func end_game(scene_path: String, delay: float = 0.0, freeze: bool = false) -> void:
	if game_ended:
		return
	game_ended = true
	_record_result(scene_path)
	get_tree().call_group("player", "on_round_ended")
	if freeze:
		get_tree().paused = true
	if delay > 0.0:
		await get_tree().create_timer(delay).timeout  # runs even while paused
	get_tree().paused = false
	Transition.change_scene(scene_path)
