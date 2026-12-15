# soulkinghtclone — Godot project notes

## Engine
- **Godot 4.8-stable**, GDScript only, Forward+ renderer.
- Originally built in Godot 4.3; upgraded to 4.8 (scenes now carry `unique_id` on nodes and scripts have `.gd.uid` sidecars).
- This folder (`Godotgame2-15 (Movement + M1)`) is the active project. Sibling folders in `OurGodotGame-main/` are older 4.3 snapshots: read them for reference, do not edit them.

## Architecture
Top-down 2D shooter. All gameplay scenes and scripts live in `res://InGame/`, art in `res://sprite/`.

| Scene | Root node | Script | Role |
|---|---|---|---|
| `InGame/player.tscn` | `CharacterBody2D` "player" | `player.gd` | 8-way movement with `move_and_slide()`, 4-direction walk animations + `stand`, fires bullets in `last_direction` |
| `InGame/Bullet.tscn` | `Area2D` "Bullet" | `bullet.gd` | Moves `direction * speed` in `_process`, frees itself via `VisibleOnScreenNotifier2D.screen_exited` |
| `InGame/enemy.tscn` | `CharacterBody2D` "Enemy" | `enemy.gd` | Chases the first node in group `player` (stops at `stop_distance`); its `Hitbox` Area2D frees the enemy when the player touches it. Ported from the 22feb snapshot |
| `InGame/GameScence.tscn` | `Node2D` | none | Gameplay level: instances player, a Bullet, and an enemy (`InGame/enemy.tscn`) |
| `InGame/main_menu.tscn` | `Node2D` "MainMenu" | `main_menu.gd` | START → `change_scene_to_file("res://InGame/GameScence.tscn")`, EXIT → `quit()` |

- **Main scene** (`run/main_scene`): `res://InGame/player.tscn`.
- **Autoloads:** none.
- **Groups:** the player root is in group `player`; `enemy.gd` depends on this to find its target.
- **Bullet spawning:** `player.gd` preloads `Bullet.tscn`, instantiates it and adds it to the player's parent (bullets are siblings of the player, not children).
- **Input map** (`project.godot`): `move_left/right/up/down` = arrow keys (physical keycodes), `shoot` = left mouse button.
- **Rendering:** default canvas texture filter = Nearest (pixel art).
- **Collision layers:** all defaults (layer 1 / mask 1); no named layers yet.

## Coding conventions
- Typed GDScript for new and edited code: `var speed: float = 200.0`, `func shoot() -> void:`, typed locals where the type isn't obvious.
- `@export` for tunables (speed, damage, etc.) so they're editable in the Inspector.
- `@onready var x: Type = $NodePath` for child node references; keep node names in scenes in sync with these paths.
- Call `super()` / `super.method()` when overriding a parent's virtual that has behavior you need to keep.
- Godot 4 APIs only: `instantiate()` (not `instance()`), `change_scene_to_file()`, `signal.connect(callable)`, `CharacterBody2D.velocity` + `move_and_slide()` with no arguments, `AnimatedSprite2D.play(&"name")`.
- Animation names passed to `play()` must exist in that node's `SpriteFrames` (player: `shoot`, `stand`, `walk_down`, `walk_left`, `walk_right`, `walk_up`; bullet: `shootnormal`).
- Comments may be in Thai or English; keep existing ones.
- Signals connected in the editor appear as `[connection ...]` lines in the `.tscn`; the handler method must exist in the target script with that exact name.

## Files you must not hand-edit
- **`*.uid`** files (e.g. `player.gd.uid`): Godot owns these resource IDs. Never edit, rename or delete them by hand; move or rename scripts from the Godot FileSystem dock so the UID follows.
- **`*.import`** files: Godot regenerates them from import settings. Change import options in the editor's Import dock.
- **`.godot/`** folder: editor cache, safe to delete (Godot rebuilds it), never edit.
- When editing `.tscn` files as text, keep existing `uid=`, `unique_id=` and `ext_resource` ids intact. Prefer making structural scene changes in the editor.

## Workflow
- Audit first, then propose changes; get approval before modifying `.gd` / `.tscn` files.
- Don't change gameplay mechanics (speeds, controls, animation logic) when doing migration or cleanup fixes unless asked.
- Verify by opening the project in Godot 4.8 and checking the Output / Debugger panels for errors.
