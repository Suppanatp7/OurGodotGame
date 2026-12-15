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
const SHADOW_SCRIPT := preload("res://InGame/shadow.gd")
const LAST_LEVEL := 3
const LEVEL_NAMES := ["THE DUNGEON", "THE CRYPT", "THE THRONE"]
const LEVEL_THEMES := ["dungeon", "crypt", "throne"]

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

const LEVEL_3 := [
	[["knight", 2], ["spider", 3], ["ghost", 2]],
	[["spider", 4], ["skeleton", 2], ["knight", 2], ["bomber", 2]],
	[["knight", 3], ["cultist", 2], ["mummy", 2], ["spider", 3]],
	[["knight", 3], ["spider", 4], ["ghost", 3], ["tank", 2], ["shooter", 2]],
	[["shadow", 1], ["spider", 2]],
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

@onready var map: DungeonMap = $DungeonMap

func _enter_tree():
	# Runs before the map's _ready, so the map is drawn in the right theme.
	if GameStats.continuing:
		level = GameStats.level
	else:
		level = 1
		GameStats.start_run((LEVEL_1.size() - 1) + (LEVEL_2.size() - 1) + (LEVEL_3.size() - 1))
	GameStats.continuing = false
	GameStats.level = level
	WAVES = [LEVEL_1, LEVEL_2, LEVEL_3][clampi(level, 1, 3) - 1]
	$DungeonMap.map_theme = LEVEL_THEMES[clampi(level, 1, 3) - 1]

func _ready():
	if level > 1:
		_restore_player.call_deferred()
	else:
		var player := get_tree().get_first_node_in_group("player")
		if player:
			player.apply_upgrade("unlock_" + GameStats.start_ability, true)
	Jukebox.play(["dungeon", "crypt", "throne"][clampi(level, 1, 3) - 1], 1.5)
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
	GameStats.on_wave_started()
	var is_boss_wave := number == WAVES.size()
	var title := "BOSS" if is_boss_wave else "WAVE %d" % number
	if number == 1:
		title = "LEVEL %d\n%s" % [level, LEVEL_NAMES[clampi(level, 1, 3) - 1]]
	_hud.show_banner(title, is_boss_wave, 1.8 if number == 1 else 1.2)
	if is_boss_wave:
		Jukebox.play("boss", 0.6)
		Sfx.play(self, "boss_roar", 0.0, [1.0, 0.8, 0.65][clampi(level, 1, 3) - 1], 0.0)
	else:
		Sfx.play(self, "wave_start", -4.0, 1.0, 0.0)

	var queue := []
	for entry in WAVES[number - 1]:
		for i in entry[1]:
			queue.append(entry[0])
	if not is_boss_wave:
		queue.shuffle()
	# From wave 2, some enemies come as elites (more in later levels).
	var elites := 0 if (is_boss_wave or number < 2) else (1 if level == 1 else 2)
	var elite_slots := []
	for i in elites:
		elite_slots.append(queue.size() - 1 - i)   # the last ones to spawn
	_pending_spawns = queue.size()
	for i in queue.size():
		get_tree().create_timer(1.0 + i * spawn_interval, false).timeout.connect(_spawn_with_warning.bind(queue[i], i in elite_slots))

func _spawn_with_warning(type_name: String, elite: bool = false) -> void:
	if game_ended or _exit_open:
		return
	var pos := _pick_spawn_position()
	var marker := Sprite2D.new()
	marker.texture = Pickup._glow_texture()
	marker.modulate = Color(1, 0.15, 0.15, 0.0)
	marker.position = pos
	marker.scale = Vector2(2.2, 2.2) if type_name in ["boss", "lich", "shadow"] or elite else Vector2(1.2, 1.2)
	add_child(marker)
	var tween := marker.create_tween()
	tween.tween_property(marker, "modulate:a", 0.9, spawn_warning * 0.5)
	tween.tween_property(marker, "modulate:a", 0.4, spawn_warning * 0.5)
	tween.tween_callback(func():
		marker.queue_free()
		_pending_spawns -= 1
		if not _exit_open:
			spawn_enemy(type_name, pos, elite))

## Spawns an enemy (or the boss) at a local position. Returns the node.
func spawn_enemy(type_name: String, local_pos: Vector2, elite: bool = false) -> Node:
	if game_ended:
		return null
	var node: Node2D
	if type_name in ["boss", "lich", "shadow"]:
		node = BOSS_SCENE.instantiate()
		if type_name == "lich":
			node.set_script(LICH_SCRIPT)
			node.configure()
		elif type_name == "shadow":
			node.set_script(SHADOW_SCRIPT)
			node.configure()
		boss = node
		_hud.track_boss(node)
	else:
		node = ENEMY_SCENE.instantiate()
		node.apply_type(type_name)
		if elite:
			node.make_elite()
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
	GameStats.on_wave_cleared()
	Sfx.play(self, "wave_clear", -3.0, 1.0, 0.0)
	get_tree().create_timer(1.6, false).timeout.connect(_offer_upgrade)

## An elite's card: a free pick of 3 (ability cards first if any are left).
func offer_bonus_card() -> void:
	if game_ended or _exit_open:
		return
	if get_tree().paused:   # another menu is open: try again once it closes
		get_tree().create_timer(0.3, false).timeout.connect(offer_bonus_card)
		return
	var player := get_tree().get_first_node_in_group("player")
	if player == null or not player.is_alive:
		return
	var levels: Dictionary = player.upgrade_levels
	var pool := UpgradeMenu.roll_choices(levels, 12, current_wave, level)
	var abilities := pool.filter(func(id): return String(id).begins_with("unlock_"))
	var others := pool.filter(func(id): return not String(id).begins_with("unlock_"))
	var choices: Array = (abilities.slice(0, 1) + others).slice(0, 3)
	if choices.is_empty():
		return
	var menu := UpgradeMenu.new().setup(choices, levels)
	menu.picked.connect(func(id: String):
		if is_instance_valid(player):
			player.apply_upgrade(id)
			Sfx.play(self, "upgrade", -4.0, 1.0, 0.0))
	add_child(menu)

## Between waves: pick 1 of 3 upgrades, then the next wave starts.
func _offer_upgrade() -> void:
	if game_ended:
		return
	var player := get_tree().get_first_node_in_group("player")
	var choices := UpgradeMenu.roll_choices(player.upgrade_levels if player else {}, 3, current_wave + 1, level)
	if player == null or choices.is_empty() or not player.is_alive:
		get_tree().create_timer(wave_break, false).timeout.connect(_start_wave.bind(current_wave + 1))
		return
	var menu := UpgradeMenu.new().setup(choices, player.upgrade_levels)
	menu.picked.connect(func(id: String):
		if is_instance_valid(player):
			player.apply_upgrade(id)
			Sfx.play(self, "upgrade", -4.0, 1.0, 0.0)
		get_tree().create_timer(wave_break - 1.0, false).timeout.connect(_start_wave.bind(current_wave + 1)))
	add_child(menu)

func on_boss_died():
	GameStats.on_boss_defeated(level)
	# Killing the boss wins the level; remaining minions die with it.
	for enemy in get_tree().get_nodes_in_group("enemy"):
		if is_instance_valid(enemy) and enemy != boss and not enemy.get("is_dead") and enemy.has_method("die"):
			enemy.drop_chance = 0.0
			enemy.die()
	_open_exit()

## Boss down: the gate opens and the player walks into it to leave the level
## (to the next level, or to the ending after the last boss).
var _exit_open := false
var _exit_arrow: Node2D

func _open_exit() -> void:
	if game_ended or _exit_open:
		return
	_exit_open = true
	_wave_running = false
	var player := get_tree().get_first_node_in_group("player")
	if player:
		player.on_round_ended()          # pauses the clock
		player._iframes_left = 9999.0    # nothing can hurt you now
	for b in get_tree().get_nodes_in_group("BossBullet"):
		if is_instance_valid(b) and b.has_method("cut"):
			b.cut()
	# anything still alive or about to spawn goes away too
	for enemy in get_tree().get_nodes_in_group("enemy"):
		if is_instance_valid(enemy) and not enemy.get("is_dead") and enemy.has_method("die"):
			enemy.drop_chance = 0.0
			enemy.die()
	var last := level >= LAST_LEVEL
	_hud.show_banner("VICTORY!" if last else ["GUARDIAN DEFEATED!", "THE LICH FALLS!"][clampi(level, 1, 2) - 1], last, 1.6)
	Jukebox.stop(2.0)
	Sfx.play(self, "win_sting", -3.0, 1.0, 0.0)
	get_tree().create_timer(2.0, false).timeout.connect(func():
		if not is_inside_tree():
			return
		map.open_gate()
		Fx.shake(get_tree(), 0.5)
		Sfx.play(self, "gate_open", 0.0, 1.0, 0.0)
		Jukebox.play("ending" if level >= LAST_LEVEL else "story", 3.0)
		_hud.show_banner("THE GATE OPENS...", false, 1.6)
		get_tree().create_timer(1.8, false).timeout.connect(func():
			if is_inside_tree():
				_hud.show_banner("ENTER THE GATE", false, 1.2)
				_show_exit_arrow()))

## A bouncing arrow over the gate, plus one around the player pointing at it.
func _show_exit_arrow() -> void:
	_exit_arrow = Node2D.new()
	_exit_arrow.z_index = 20
	add_child(_exit_arrow)
	var over := Polygon2D.new()
	over.polygon = PackedVector2Array([Vector2(-26, -40), Vector2(26, -40), Vector2(0, 0)])
	over.color = Color(1.0, 0.92, 0.4)
	over.position = map.position + map.gate_center + Vector2(0, -150)
	_exit_arrow.add_child(over)
	var bob := over.create_tween().set_loops()
	bob.tween_property(over, "position:y", over.position.y + 24, 0.45).set_trans(Tween.TRANS_SINE)
	bob.tween_property(over, "position:y", over.position.y, 0.45).set_trans(Tween.TRANS_SINE)
	var pointer := Polygon2D.new()
	pointer.name = "Pointer"
	pointer.polygon = PackedVector2Array([Vector2(0, -26), Vector2(52, 0), Vector2(0, 26), Vector2(14, 0)])
	pointer.color = Color(1.0, 0.92, 0.4, 0.95)
	var outline := Line2D.new()
	outline.points = PackedVector2Array([Vector2(0, -26), Vector2(52, 0), Vector2(0, 26), Vector2(14, 0), Vector2(0, -26)])
	outline.width = 5.0
	outline.default_color = Color(0.15, 0.1, 0.02)
	outline.show_behind_parent = true
	pointer.add_child(outline)
	_exit_arrow.add_child(pointer)

func _physics_process(_delta: float) -> void:
	if not _exit_open or game_ended:
		return
	var player := get_tree().get_first_node_in_group("player")
	if player == null:
		return
	var local := to_local(player.global_position)
	var gate := map.position + map.gate_center
	if _exit_arrow:
		var pointer: Polygon2D = _exit_arrow.get_node("Pointer")
		var dir := (gate - local).normalized()
		pointer.position = local + dir * (150.0 + 12.0 * sin(Time.get_ticks_msec() * 0.008))
		pointer.rotation = dir.angle()
		pointer.visible = local.distance_to(gate) > 420.0
	var entrance: Rect2 = map.gate_entrance
	entrance.position += map.position
	if map.is_gate_open() and entrance.grow(30).has_point(local):
		_teleport(player)

## Walk into the light: the player is pulled into the gate and vanishes.
func _teleport(player: Node2D) -> void:
	game_ended = true
	var last := level >= LAST_LEVEL
	if last:
		_record_result(CLEAR_SCENE)
		GameStats.ending = "win"
	else:
		GameStats.carry = {
			"hp": player.currentHealth,
			"upgrades": player.upgrade_levels.duplicate(),
			"fire_cd": player.fire_cooldown_left,
		}
		GameStats.time_used += GameStats.ROUND_TIME - player.timeToLive.time_left
		GameStats.level = level + 1
		GameStats.continuing = true
	if _exit_arrow:
		_exit_arrow.queue_free()
	player.is_alive = false              # stops input and movement
	player.velocity = Vector2.ZERO
	var gate_global := to_global(map.position + map.gate_center + Vector2(0, 40))
	Fx.play_sound(self, Fx.synth("holy"), 1.2, -2.0)
	var color: Color = [Color(1.0, 0.95, 0.75), Color(0.6, 1.0, 0.85), Color(0.8, 0.6, 1.0)][clampi(level, 1, 3) - 1]
	var tween := player.create_tween()
	tween.tween_property(player, "global_position", gate_global, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(player, "scale", Vector2(0.15, 1.6), 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(player, "modulate", Color(3, 3, 3, 0.0), 0.55)
	tween.tween_callback(func():
		Fx.burst(self, gate_global, color, 40, 600.0, 0.8)
		Fx.shake(get_tree(), 0.35)
		_white_flash(color))
	tween.tween_interval(0.6)
	tween.tween_callback(func(): Transition.change_scene(CLEAR_SCENE if last else GAME_SCENE))

func _white_flash(color: Color) -> void:
	var flash := ColorRect.new()
	flash.color = color
	flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(flash)
	flash.create_tween().tween_property(flash, "modulate:a", 0.0, 0.7)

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
	# Every ending (win, death, time-out) is told by the ending story first.
	GameStats.ending = "win"
	if scene_path.contains("game_over"):
		GameStats.ending = "died"
		scene_path = CLEAR_SCENE
	elif scene_path.contains("time_out"):
		GameStats.ending = "timeout"
		scene_path = CLEAR_SCENE
	if freeze:
		get_tree().paused = true
	if delay > 0.0:
		await get_tree().create_timer(delay).timeout  # runs even while paused
	get_tree().paused = false
	Transition.change_scene(scene_path)
