class_name Player extends CharacterBody2D

const GAME_OVER_SCENE := "res://InGame/game_over_scene.tscn"
const TIME_OUT_SCENE := "res://InGame/time_out_scene.tscn"
const FONT := preload("res://sprite/font/VCR_OSD_MONO_1.001.ttf")

# The player only collides with the world. Enemies overlap instead of pinning you;
# contact damage + knockback come from their hitboxes.
const MASK_NORMAL := 1
const MASK_DASH := 1

@onready var timeToLive: Timer = $HUD/TimeLabel/GameTimer
@onready var label: Label = $HUD/TimeLabel
@onready var shoot_sound = $ShootSound
@onready var Fireskill_sound = $FireskillSound
@export var speed: float = 1000.0
@export var healthMax: float = 500
@export var shoot_cooldown: float = 1.0   # right-click shot
@export var fire_skill_cooldown: float = 40.0
@export var hurt_iframes: float = 0.5  # invulnerable briefly after taking a hit

@export_group("Dash")
@export var dash_speed: float = 2600.0
@export var dash_time: float = 0.15
@export var dash_cooldown: float = 3.0
@export var dash_extra_iframes: float = 0.1  # invulnerable a bit after the dash ends

@export_group("Pickups")
@export var heal_amount: float = 100.0
@export var powerup_time: float = 8.0
@export var triple_shot_spread_deg: float = 12.0

@onready var currentHealth: float = healthMax
@onready var player = $AnimatedSprite2D
@onready var bullet_scene = preload("res://InGame/Bullet.tscn")
@onready var fire_scene = preload("res://InGame/fire_skill.tscn")

var last_direction = Vector2.DOWN
var is_alive: bool = true
var can_shoot: bool = true
# Fire skill has its own cooldown so it never blocks normal attacks. Read by the HUD icon.
var fire_cooldown_left: float = 0.0
var casting_fire: bool = false
var can_use_fire_skill: bool:
	get:
		return is_alive and not casting_fire and not is_dashing and fire_cooldown_left <= 0.0

# Dash state
var is_dashing: bool = false
var dash_cooldown_left: float = 0.0
var _dash_dir := Vector2.ZERO
var _dash_time_left := 0.0
var _iframes_left := 0.0
var _afterimage_timer := 0.0
var _sprite_base_scale := Vector2.ONE
var _knockback := Vector2.ZERO
var _dash_sound: AudioStreamPlayer
var can_dash: bool:
	get:
		return is_alive and not is_dashing and not casting_fire and dash_cooldown_left <= 0.0
var invulnerable: bool:
	get:
		return _iframes_left > 0.0

# Power-ups (seconds left)
var triple_shot_left: float = 0.0
var rapid_fire_left: float = 0.0
var _buff_label: Label

# Upgrades picked between waves (see UpgradeMenu.UPGRADES)
var upgrade_levels := {}
var damage_mult := 1.0
var fire_rate_mult := 1.0
var bullet_scale := 1.0
var pierce := 0
var split_shot := false
var speed_mult := 1.0
var fire_damage_mult := 1.0
var lifesteal := 0.0
var _orbit: OrbitBlades
var combat: PlayerCombat   # sword + E / R abilities

# Slowed by mummies
var _slow_mult := 1.0
var _slow_left := 0.0

# Feel: footstep dust, low-HP warning
const LOW_HP := 0.25
var _step_timer := 0.0
var _low_hp_overlay: TextureRect
var _heartbeat: AudioStreamPlayer
var _heartbeat_timer := 0.0

func _ready() -> void:
	timeToLive.timeout.connect(on_game_timer_timeout)
	timeToLive.start()
	Fx.set_crosshair(true)  # custom high-contrast crosshair for mouse aiming
	_sprite_base_scale = player.scale

	_dash_sound = AudioStreamPlayer.new()
	_dash_sound.stream = shoot_sound.stream
	_dash_sound.pitch_scale = 0.55
	_dash_sound.volume_db = -4.0
	add_child(_dash_sound)

	# Active power-ups, under the timer.
	_buff_label = Label.new()
	_buff_label.add_theme_font_override("font", FONT)
	_buff_label.add_theme_font_size_override("font_size", 36)
	_buff_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_buff_label.add_theme_constant_override("outline_size", 8)
	_buff_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_buff_label.position = Vector2(24, 95)
	$HUD.add_child(_buff_label)
	_build_low_hp_warning()

	combat = PlayerCombat.new()
	add_child(combat)
	GameStats.apply_shop_bonuses(self)
	_add_ability_icon("E", PixelArt.icon("storm"), 180, &"lightning_cooldown_left", &"lightning_cooldown_total", &"can_use_lightning", &"lightning_locked")
	_add_ability_icon("R", PixelArt.icon("radiance"), 320, &"radiant_cooldown_left", &"radiant_cooldown_total", &"can_use_radiant", &"radiant_locked")
	_add_ability_icon("F", PixelArt.icon("blink"), 460, &"blink_cooldown_left", &"blink_cooldown_total", &"can_use_blink", &"blink_locked")
	$HUD/FireSkillIcon.locked_property = &"fire_locked"

func _add_ability_icon(key: String, tex: Texture2D, x: float, left: StringName, total: StringName, ready_prop: StringName, locked_prop: StringName = &"") -> void:
	var icon := Control.new()
	icon.set_script(preload("res://InGame/skill_icon.gd"))
	icon.position = Vector2(x, 920)
	icon.size = Vector2(120, 120)
	icon.icon_texture = tex
	icon.pixel_art = true
	icon.key_hint = key
	icon.cooldown_left_property = left
	icon.cooldown_total_property = total
	icon.ready_property = ready_prop
	icon.locked_property = locked_prop
	icon.source = combat
	$HUD.add_child(icon)

func _exit_tree() -> void:
	Fx.set_crosshair(false)

func _physics_process(delta):
	if not is_alive:
		velocity = Vector2.ZERO
		return

	if dash_cooldown_left > 0.0:
		dash_cooldown_left = maxf(dash_cooldown_left - delta, 0.0)
	if _iframes_left > 0.0:
		_iframes_left = maxf(_iframes_left - delta, 0.0)

	if is_dashing:
		_dash_step(delta)
		return

	# Right click: hold to keep shooting (left click is the sword, in PlayerCombat)
	if Input.is_action_pressed("shoot") and can_shoot:
		shoot()

	var direction = _input_direction()

	if direction.length() > 0:
		last_direction = direction.normalized()

	if direction.length() > 1:
		direction = direction.normalized()

	velocity = direction * speed * speed_mult * _slow_mult + _knockback
	_knockback = _knockback.move_toward(Vector2.ZERO, 6000.0 * delta)
	move_and_slide()
	if direction.length() > 0.1:
		_step_timer -= delta
		if _step_timer <= 0.0:
			_step_timer = 0.18
			_footstep_dust()

	# Animation ตามการเดิน
	if direction.length() > 0:
		if abs(direction.x) > abs(direction.y):
			if direction.x > 0:
				player.play("walk_right")
			else:
				player.play("walk_left")
		else:
			if direction.y > 0:
				player.play("walk_down")
			else:
				player.play("walk_up")
	else:
		player.play("stand")

func _input_direction() -> Vector2:
	return Vector2(
		Input.get_action_strength("move_right") - Input.get_action_strength("move_left"),
		Input.get_action_strength("move_down") - Input.get_action_strength("move_up"))

func _input(event):
	if not is_alive:
		return
	if event.is_action_pressed("dash") and can_dash:
		start_dash()
	if event.is_action_pressed("fireSkill") and can_use_fire_skill and has_ability("fire"):
		fire_skill_shooted()

# ---------------------------------------------------------------- dash
## Dash in the movement direction (or toward the mouse when standing still).
## Passes through enemies and dodges bullets; walls still block it.
func start_dash() -> void:
	var dir := _input_direction()
	_dash_dir = dir.normalized() if dir.length() > 0.1 else aim_direction()
	is_dashing = true
	_dash_time_left = dash_time
	_iframes_left = dash_time + dash_extra_iframes
	dash_cooldown_left = dash_cooldown
	_afterimage_timer = 0.0
	collision_mask = MASK_DASH

	_dash_sound.play()
	Fx.burst(get_parent(), global_position + Vector2(0, 30), Color(0.85, 0.85, 0.8), 12, 220.0, 0.35)
	# Squash & stretch along the dash
	var stretch := Vector2(1.3, 0.75) if absf(_dash_dir.x) >= absf(_dash_dir.y) else Vector2(0.75, 1.3)
	player.scale = _sprite_base_scale * stretch
	create_tween().tween_property(player, "scale", _sprite_base_scale, dash_time + 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _dash_step(delta: float) -> void:
	velocity = _dash_dir * dash_speed
	move_and_slide()
	_afterimage_timer -= delta
	if _afterimage_timer <= 0.0:
		_afterimage_timer = 0.025
		_spawn_afterimage()
	_dash_time_left -= delta
	if _dash_time_left <= 0.0:
		_end_dash()

func _end_dash() -> void:
	is_dashing = false
	velocity = Vector2.ZERO
	collision_mask = MASK_NORMAL

func _spawn_afterimage() -> void:
	var tex: Texture2D = player.sprite_frames.get_frame_texture(player.animation, player.frame)
	var world := get_parent()
	if tex == null or world == null:
		return
	var ghost := Sprite2D.new()
	ghost.texture = tex
	ghost.flip_h = player.flip_h
	ghost.modulate = Color(0.45, 0.9, 1.0, 0.6)
	world.add_child(ghost)
	world.move_child(ghost, get_index())  # draw under the player, over the map
	ghost.global_position = player.global_position
	ghost.global_scale = player.global_scale
	var tween := ghost.create_tween()
	tween.tween_property(ghost, "modulate:a", 0.0, 0.25)
	tween.tween_callback(ghost.queue_free)

# ---------------------------------------------------------------- shooting
# Aim at the mouse; fall back to the facing direction if the cursor is on top of the player.
func aim_direction() -> Vector2:
	var to_mouse := get_global_mouse_position() - global_position
	return to_mouse.normalized() if to_mouse.length() > 4.0 else last_direction

func shoot():
	can_shoot = false
	var dir := aim_direction()
	var angles := [0.0]
	if triple_shot_left > 0.0:
		var spread := deg_to_rad(triple_shot_spread_deg)
		angles = [-spread, 0.0, spread]
	for angle in angles:
		var bullet = bullet_scene.instantiate()
		bullet.position = position
		bullet.direction = dir.rotated(angle)
		bullet.bullet_damage *= damage_mult
		bullet.scale *= bullet_scale
		bullet.pierce = pierce
		bullet.split = split_shot
		get_parent().add_child(bullet)
		if bullet.has_node("AnimatedSprite2D"):
			bullet.get_node("AnimatedSprite2D").play("shootnormal")
	_shoot_animation(dir)

	var cooldown := shoot_cooldown * fire_rate_mult * (0.5 if rapid_fire_left > 0.0 else 1.0)
	shot_cooldown_total = cooldown
	shot_ready_msec = Time.get_ticks_msec() + int(cooldown * 1000.0)
	await get_tree().create_timer(cooldown).timeout
	can_shoot = true

## Right-click cast: a muzzle flash pops on the aim side, a ring of light
## spreads, and the body kicks back a little.
var _recoil_tween: Tween

func _shoot_animation(dir: Vector2) -> void:
	var world := get_parent()
	Sfx.play(world, "shoot", -9.0)
	var muzzle_pos := global_position + Vector2(0, 14) + dir * 52.0
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	var flash := AnimatedSprite2D.new()
	flash.sprite_frames = PixelArt.muzzle_frames()
	flash.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	flash.scale = Vector2(3.2, 3.2) * clampf(bullet_scale, 1.0, 1.6)
	flash.rotation = dir.angle()
	flash.material = add
	flash.z_index = 6
	world.add_child(flash)
	flash.global_position = muzzle_pos
	flash.play("default")
	flash.animation_finished.connect(flash.queue_free)
	var ring := Sprite2D.new()
	ring.texture = Pickup._glow_texture()
	ring.modulate = Color(0.5, 0.9, 1.0, 0.8)
	ring.material = add
	ring.scale = Vector2(0.25, 0.25)
	ring.z_index = 5
	world.add_child(ring)
	ring.global_position = muzzle_pos
	var grow := ring.create_tween().set_parallel(true)
	grow.tween_property(ring, "scale", Vector2(0.9, 0.9), 0.18)
	grow.tween_property(ring, "modulate:a", 0.0, 0.18)
	grow.chain().tween_callback(ring.queue_free)
	# recoil: body pushed back against the aim, then settles
	if _recoil_tween and _recoil_tween.is_valid():
		_recoil_tween.kill()
	player.offset = Vector2.ZERO
	var back := -dir * 5.0 / maxf(absf(player.scale.x), 0.01)
	_recoil_tween = create_tween()
	_recoil_tween.tween_property(player, "offset", back, 0.04)
	_recoil_tween.tween_property(player, "offset", Vector2.ZERO, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

# ---------------------------------------------------------------- health
func take_damage(damage):
	if not is_alive or invulnerable:
		return
	damage *= GameStats.damage_taken_mult()
	currentHealth = clampf(currentHealth - damage, 0.0, healthMax)
	GameStats.damage_taken += damage
	_iframes_left = maxf(_iframes_left, hurt_iframes)
	Fx.flash(player, Fx.COLOR_PLAYER_HIT, 0.25)
	Sfx.play(get_parent(), "hurt", -3.0)
	Fx.damage_number(get_parent(), global_position, damage, Fx.COLOR_PLAYER_HIT)
	Fx.shake(get_tree(), 0.45)
	if currentHealth <= 0.0:
		die()

## Pushes the player away (decays over ~0.2 s). Ignored while dashing.
func apply_knockback(impulse: Vector2) -> void:
	if not is_dashing:
		_knockback = impulse

## Called by Pickup. Returns false if the pickup should stay on the ground.
func apply_pickup(kind: int) -> bool:
	if not is_alive:
		return false
	var world := get_parent()
	match kind:
		Pickup.Kind.HEAL:
			if currentHealth >= healthMax:
				return false
			var healed := minf(heal_amount, healthMax - currentHealth)
			currentHealth += healed
			Fx.flash(player, Color(0.35, 1.0, 0.45), 0.35)
			Fx.float_text(world, global_position, "+%d" % int(healed), Color(0.35, 1.0, 0.45))
		Pickup.Kind.TRIPLE_SHOT:
			triple_shot_left = powerup_time
			Fx.flash(player, Pickup.LIQUID_COLORS[kind], 0.35)
			Fx.float_text(world, global_position, "TRIPLE SHOT!", Pickup.LIQUID_COLORS[kind])
		Pickup.Kind.RAPID_FIRE:
			rapid_fire_left = powerup_time
			Fx.flash(player, Pickup.LIQUID_COLORS[kind], 0.35)
			Fx.float_text(world, global_position, "RAPID FIRE!", Pickup.LIQUID_COLORS[kind])
		Pickup.Kind.CARD:
			if world.has_method("offer_bonus_card"):
				world.offer_bonus_card.call_deferred()
	return true

func die():
	is_alive = false
	is_dashing = false
	velocity = Vector2.ZERO
	set_deferred("collision_layer", 0)  # enemies stop hitting/pushing the body
	player.modulate.a = 1.0
	player.play("died")
	timeToLive.stop()
	_end_round(GAME_OVER_SCENE, 1.3)

# Called by game_scene.gd (group "player") when the round is decided.
func on_round_ended():
	timeToLive.paused = true   # keep time_left for the score

#Function show time in format min:sec
func timer_left_to_live():
	var minute = floor(timeToLive.time_left) / 60
	var second = int(timeToLive.time_left) % 60
	return [minute, second]

func _process(delta: float) -> void:
	label.text = "%02d:%02d" % timer_left_to_live()
	if fire_cooldown_left > 0.0:
		fire_cooldown_left = maxf(fire_cooldown_left - delta, 0.0)
	if triple_shot_left > 0.0:
		triple_shot_left = maxf(triple_shot_left - delta, 0.0)
	if rapid_fire_left > 0.0:
		rapid_fire_left = maxf(rapid_fire_left - delta, 0.0)
	if _slow_left > 0.0:
		_slow_left -= delta
		if _slow_left <= 0.0:
			_slow_mult = 1.0
			player.self_modulate = Color.WHITE

	# Flicker while invulnerable
	if is_alive:
		player.modulate.a = 0.45 if invulnerable else 1.0

	var buffs := PackedStringArray()
	if triple_shot_left > 0.0:
		buffs.append("TRIPLE SHOT %ds" % ceili(triple_shot_left))
	if rapid_fire_left > 0.0:
		buffs.append("RAPID FIRE %ds" % ceili(rapid_fire_left))
	_buff_label.text = "\n".join(buffs)
	_update_low_hp(delta)

# Fire skill
func fire_skill_shooted():
	# Casts instantly on right-click press. (It used to freeze the whole game for
	# 0.4 s and only fire on release, which felt like lag.)
	if not is_alive:
		return
	Fireskill_sound.play()
	FireSkill.spawn_ring(fire_scene, position, get_parent(), 64.0, fire_damage_mult)
	var world := get_parent()
	Fx.impact(world, global_position, Color(1.0, 0.55, 0.15), 5.0, 0)
	Fx.burst(world, global_position, Color(1.0, 0.6, 0.15), 30, 700.0, 0.45)
	Fx.flash(player, Color(1.0, 0.6, 0.2), 0.3)
	Fx.shake(get_tree(), 0.4)
	fire_cooldown_left = fire_skill_cooldown
	if is_evolved("inferno"):
		combat.meteor_rain()

# ---------------------------------------------------------------- feel
func _footstep_dust() -> void:
	var world := get_parent()
	if world == null:
		return
	var puff := Sprite2D.new()
	puff.texture = PixelArt.dust_texture()
	puff.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	puff.scale = Vector2(4, 4)
	puff.modulate = Color(1, 1, 1, 0.55)
	world.add_child(puff)
	world.move_child(puff, get_index())   # under the player
	puff.global_position = global_position + Vector2(randf_range(-14, 14), 52)
	var tween := puff.create_tween().set_parallel(true)
	tween.tween_property(puff, "position:y", puff.position.y - 18, 0.4)
	tween.tween_property(puff, "scale", Vector2(7, 7), 0.4)
	tween.tween_property(puff, "modulate:a", 0.0, 0.4)
	tween.chain().tween_callback(puff.queue_free)

## Red pulsing screen edges + a heartbeat when HP is under 25%.
func _build_low_hp_warning() -> void:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	gradient.colors = PackedColorArray([Color(0.8, 0, 0, 0), Color(0.8, 0, 0, 0.05), Color(0.85, 0.02, 0.02, 0.75)])
	var tex := GradientTexture2D.new()
	tex.gradient = gradient
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.05, 1.05)
	tex.width = 256
	tex.height = 256
	_low_hp_overlay = TextureRect.new()
	_low_hp_overlay.texture = tex
	_low_hp_overlay.stretch_mode = TextureRect.STRETCH_SCALE
	_low_hp_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_low_hp_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_low_hp_overlay.modulate.a = 0.0
	$HUD.add_child(_low_hp_overlay)
	$HUD.move_child(_low_hp_overlay, 0)   # behind the HUD widgets
	_heartbeat = AudioStreamPlayer.new()
	_heartbeat.stream = _heartbeat_sound()
	_heartbeat.volume_db = -2.0
	add_child(_heartbeat)

func _update_low_hp(delta: float) -> void:
	var low := is_alive and currentHealth > 0.0 and currentHealth <= healthMax * LOW_HP
	if not low:
		_low_hp_overlay.modulate.a = move_toward(_low_hp_overlay.modulate.a, 0.0, delta * 2.0)
		_heartbeat_timer = 0.0
		return
	_heartbeat_timer -= delta
	if _heartbeat_timer <= 0.0:
		_heartbeat_timer = 0.85
		_heartbeat.play()
	var beat := 1.0 - fmod(0.85 - _heartbeat_timer, 0.85) / 0.85   # 1 right on the beat, fades
	_low_hp_overlay.modulate.a = 0.45 + 0.55 * beat * beat

## "Lub-dub": two low decaying thumps, synthesised once.
static var _heartbeat_stream: AudioStreamWAV
static func _heartbeat_sound() -> AudioStreamWAV:
	if _heartbeat_stream:
		return _heartbeat_stream
	var rate := 22050
	var data := PackedByteArray()
	var length := int(rate * 0.5)
	data.resize(length * 2)
	for i in length:
		var t := float(i) / rate
		var v := 0.0
		for thump in [[0.0, 1.0], [0.17, 0.7]]:
			var dt: float = t - thump[0]
			if dt >= 0.0:
				v += thump[1] * sin(TAU * (48.0 + 30.0 * exp(-dt * 30.0)) * dt) * exp(-dt * 16.0)
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 30000.0))
	_heartbeat_stream = AudioStreamWAV.new()
	_heartbeat_stream.format = AudioStreamWAV.FORMAT_16_BITS
	_heartbeat_stream.mix_rate = rate
	_heartbeat_stream.data = data
	return _heartbeat_stream

# ---------------------------------------------------------------- upgrades
## Abilities (Q fire, E lightning, F blink, R radiant) start locked except the one
## picked before the run; the others are unlocked by "unlock_<name>" cards.
## They are stored in upgrade_levels, so they carry over to the next level.
func has_ability(ability: String) -> bool:
	return upgrade_levels.get("unlock_" + ability, 0) > 0

var fire_locked: bool:
	get: return not has_ability("fire")

var shot_cooldown_total := 1.0
var shot_ready_msec := 0
var shot_cooldown_left: float:
	get: return maxf(0.0, (shot_ready_msec - Time.get_ticks_msec()) / 1000.0)

## True once an ability's upgrade (inferno / storm / phantom / radiance) is maxed.
func is_evolved(upgrade: String) -> bool:
	return upgrade_levels.get(upgrade, 0) >= int(UpgradeMenu.UPGRADES[upgrade][2])

const EVOLVE_KEYS := {"inferno": "Q", "storm": "E", "phantom": "F", "radiance": "R"}

func _on_evolved(upgrade: String, quiet: bool) -> void:
	for icon in $HUD.get_children():
		if icon.get("key_hint") == EVOLVE_KEYS[upgrade] and icon.has_method("set_evolved"):
			icon.set_evolved()
	if quiet:
		return
	GameStats.unlock("evolved")
	var world := get_parent()
	Fx.float_text(world, global_position + Vector2(0, -140), "EVOLVED: " + UpgradeMenu.EVOLUTIONS[upgrade][0] + "!", Color(1.0, 0.82, 0.3))
	Fx.burst(world, global_position, Color(1.0, 0.82, 0.3), 40, 600.0, 0.8)
	Fx.shake(get_tree(), 0.5)

func apply_upgrade(id: String, quiet: bool = false) -> void:
	upgrade_levels[id] = upgrade_levels.get(id, 0) + 1
	if UpgradeMenu.EVOLUTIONS.has(id) and is_evolved(id):
		_on_evolved.call_deferred(id, quiet)
	if id.begins_with("unlock_") and ["fire", "lightning", "blink", "radiant"].all(func(a): return has_ability(a)):
		GameStats.unlock("full_kit")
	if id.begins_with("unlock_") and not quiet:
		Fx.float_text(get_parent(), global_position + Vector2(0, -110), "NEW ABILITY!", Color(0.8, 0.6, 1.0))
		Fx.burst(get_parent(), global_position, Color(0.8, 0.6, 1.0), 24, 380.0, 0.6)
	match id:
		"damage": damage_mult *= 1.3
		"firerate": fire_rate_mult *= 0.85
		"split": split_shot = true
		"pierce": pierce += 1
		"big":
			bullet_scale *= 1.25
			damage_mult *= 1.15
		"speed": speed_mult *= 1.12
		"dash": dash_cooldown *= 0.7
		"inferno":
			fire_skill_cooldown *= 0.75
			fire_cooldown_left = minf(fire_cooldown_left, fire_skill_cooldown)
			fire_damage_mult *= 1.5
		"vitality":
			healthMax += 100.0
			currentHealth = healthMax
		"vampire": lifesteal += 4.0
		"sword":
			combat.sword_mult *= 1.3
			combat.sword_reach_mult *= 1.15
		"storm":
			combat.lightning_jumps += 2
			combat.lightning_cd_mult *= 0.8
		"phantom":
			combat.blink_cd_mult *= 0.75
			combat.blink_dmg_mult *= 1.5
		"radiance":
			combat.radiant_cd_mult *= 0.75
			combat.radiant_dmg_mult *= 1.4
		"orbit":
			if _orbit == null:
				_orbit = OrbitBlades.new()
				add_child(_orbit)
			_orbit.set_count(upgrade_levels[id])
	if _orbit:
		_orbit.damage_mult = damage_mult
	if quiet:
		return
	var info: Array = UpgradeMenu.UPGRADES[id]
	Fx.flash(player, info[3], 0.4)
	Fx.float_text(get_parent(), global_position + Vector2(0, -60), info[0] + "!", info[3])
	Fx.burst(get_parent(), global_position, info[3], 24, 400.0, 0.5)

## Called (group "player") by every enemy that dies.
func on_enemy_killed(_where: Vector2) -> void:
	if lifesteal > 0.0 and is_alive and currentHealth < healthMax:
		currentHealth = minf(currentHealth + lifesteal, healthMax)

## Mummies slow you down for a moment.
func apply_slow(mult: float, seconds: float) -> void:
	_slow_mult = mult
	_slow_left = seconds
	player.self_modulate = Color(0.85, 0.8, 0.6)

# Time out and game over
func on_game_timer_timeout():
	if not is_alive:
		return
	_end_round(TIME_OUT_SCENE, 0.5, true)

# Routes the end of the round through the game scene so win/lose/timeout can't race.
# Falls back to a direct scene change if player.tscn is run on its own.
func _end_round(scene_path: String, delay: float, freeze: bool = false) -> void:
	var game = get_parent()
	if game != null and game.has_method("end_game"):
		game.end_game(scene_path, delay, freeze)
	else:
		await get_tree().create_timer(delay).timeout
		get_tree().paused = false
		Transition.change_scene(scene_path)
