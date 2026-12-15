extends Node2D

## Owns the round's outcome. Win (all enemies dead), player death and time-out
## all go through end_game(), so only the first one to happen changes the scene.

const CLEAR_SCENE := "res://InGame/GameClearScene.tscn"

@export var clear_delay: float = 1.5  # lets the last enemy's death animation play

var game_ended := false

func _ready():
	add_child(PauseMenu.new())
	check_enemies()

func living_enemy_count() -> int:
	var count := 0
	for enemy in get_tree().get_nodes_in_group("enemy"):
		if is_instance_valid(enemy) and not enemy.is_queued_for_deletion() and not enemy.get("is_dead"):
			count += 1
	return count

func check_enemies():
	if living_enemy_count() == 0:
		end_game(CLEAR_SCENE, clear_delay)

func on_enemy_died():
	check_enemies()

func end_game(scene_path: String, delay: float = 0.0, freeze: bool = false) -> void:
	if game_ended:
		return
	game_ended = true
	get_tree().call_group("player", "on_round_ended")
	if freeze:
		get_tree().paused = true
	if delay > 0.0:
		await get_tree().create_timer(delay).timeout  # runs even while paused
	get_tree().paused = false
	get_tree().change_scene_to_file(scene_path)
