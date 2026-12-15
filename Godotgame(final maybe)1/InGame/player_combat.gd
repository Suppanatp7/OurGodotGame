class_name PlayerCombat extends Node2D

## The player's sword and the E / R abilities. Added as a child of the player
## by player.gd. (Shooting is on right click in player.gd; Fire Ring is Q.)
##
##   LEFT CLICK  sword: 3-hit combo, the 3rd hit is a big finisher. Hold to keep
##               swinging. (It does not block bullets: dodge, dash or use Q.)
##   E           Chain Lightning: hits the enemy nearest the cursor and jumps to
##               more enemies, stunning them.
##   F           Shadow Blink: teleport toward the cursor, slashing every enemy
##               on the way and leaving violet afterimages.
##   R           Radiant Burst (ultimate): a wave of light hits enemies near you
##               (bosses take half) and wipes nearby enemy bullets.

@export_group("Sword")
@export var sword_damage: float = 38.0
@export var sword_range: float = 165.0
@export var sword_arc_deg: float = 110.0
@export var sword_cooldown: float = 0.5
@export var combo_window: float = 1.1   # must be longer than the cooldown

@export_group("Chain Lightning (E)")
@export var lightning_cooldown: float = 10.0
@export var lightning_damage: float = 55.0
@export var lightning_jumps: int = 4
@export var lightning_range: float = 800.0
@export var lightning_jump_range: float = 420.0

@export_group("Shadow Blink (F)")
@export var blink_cooldown: float = 5.0
@export var blink_distance: float = 430.0
@export var blink_damage: float = 45.0
@export var blink_width: float = 70.0     # how close to the path an enemy must be

@export_group("Radiant Burst (R)")
@export var radiant_cooldown: float = 60.0
@export var radiant_damage: float = 90.0
@export var radiant_radius: float = 650.0

# Upgrade multipliers (set by Player.apply_upgrade)
var sword_mult := 1.0
var sword_reach_mult := 1.0
var lightning_cd_mult := 1.0
var radiant_cd_mult := 1.0
var radiant_dmg_mult := 1.0
var blink_cd_mult := 1.0
var blink_dmg_mult := 1.0

# Cooldowns, read by the HUD icons
var lightning_cooldown_left := 0.0
var radiant_cooldown_left := 0.0
var blink_cooldown_left := 0.0
var sword_cooldown_total := 1.0
var lightning_locked: bool:
	get: return not p.has_ability("lightning")
var blink_locked: bool:
	get: return not p.has_ability("blink")
var radiant_locked: bool:
	get: return not p.has_ability("radiant")
var blink_cooldown_total: float:
	get: return blink_cooldown * blink_cd_mult
var can_use_blink: bool:
	get: return p.is_alive and blink_cooldown_left <= 0.0 and not p.is_dashing
var lightning_cooldown_total: float:
	get: return lightning_cooldown * lightning_cd_mult
var radiant_cooldown_total: float:
	get: return radiant_cooldown * radiant_cd_mult
var can_use_lightning: bool:
	get: return p.is_alive and lightning_cooldown_left <= 0.0
var can_use_radiant: bool:
	get: return p.is_alive and radiant_cooldown_left <= 0.0

var p: Player
var _sword_pivot: Node2D
var _sword: Sprite2D
var _sword_cd := 0.0
var _combo := 0
var _combo_timer := 0.0
var _swinging := false
var _swing_dir := 1.0

var _bars: Node2D

func _ready():
	p = get_parent()
	# Two thin bars under the feet while the sword / shot recharge.
	_bars = Node2D.new()
	_bars.z_index = 8
	_bars.draw.connect(_draw_bars)
	add_child(_bars)
	_sword_pivot = Node2D.new()
	_sword_pivot.position = Vector2(0, 18)
	add_child(_sword_pivot)
	_sword = Sprite2D.new()
	_sword.texture = PixelArt.sword_texture()
	_sword.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sword.centered = false
	_sword.offset = Vector2(-2, -5.5)
	_sword.scale = Vector2(2.6, 2.6)
	_sword.position = Vector2(18, 0)
	_sword_pivot.add_child(_sword)

func _physics_process(delta):
	_sword_cd = maxf(_sword_cd - delta, 0.0)
	_combo_timer = maxf(_combo_timer - delta, 0.0)
	lightning_cooldown_left = maxf(lightning_cooldown_left - delta, 0.0)
	radiant_cooldown_left = maxf(radiant_cooldown_left - delta, 0.0)
	blink_cooldown_left = maxf(blink_cooldown_left - delta, 0.0)
	if not p.is_alive:
		_sword_pivot.visible = false
		return
	var aim := p.aim_direction()
	if not _swinging:
		# Resting pose: sword held low, toward the cursor.
		var rest := aim.angle() + 0.9 * (1.0 if aim.x >= 0.0 else -1.0)
		_sword_pivot.rotation = lerp_angle(_sword_pivot.rotation, rest, minf(1.0, delta * 14.0))
	z_index = -1 if aim.y < -0.3 else 1   # behind the body when aiming up
	_bars.queue_redraw()
	if Input.is_action_pressed("attack") and _sword_cd <= 0.0 and not p.is_dashing:
		swing()

func _input(event):
	if not p.is_alive or get_tree().paused:
		return
	if event.is_action_pressed("ability_e") and p.has_ability("lightning"):
		if can_use_lightning:
			cast_lightning()
		else:
			_not_ready()
	if event.is_action_pressed("ability_f") and p.has_ability("blink"):
		if can_use_blink:
			cast_blink()
		else:
			_not_ready()
	if event.is_action_pressed("ability_r") and p.has_ability("radiant"):
		if can_use_radiant:
			cast_radiant()
		else:
			_not_ready()

func _not_ready() -> void:
	Fx.play_sound(p.get_parent(), Fx.synth("clang"), 0.6, -14.0)

func _draw_bars() -> void:
	var rows := [
		[_sword_cd, sword_cooldown_total, Color(0.6, 0.95, 1.0)],
		[p.shot_cooldown_left, p.shot_cooldown_total, Color(0.4, 0.6, 1.0)],
	]
	var y := 62.0
	for row in rows:
		var left: float = row[0]
		if left > 0.0:
			var ratio := 1.0 - clampf(left / maxf(row[1], 0.01), 0.0, 1.0)
			_bars.draw_rect(Rect2(-36, y, 72, 7), Color(0, 0, 0, 0.6))
			_bars.draw_rect(Rect2(-35, y + 1, 70 * ratio, 5), row[2])
		y += 10.0

# ---------------------------------------------------------------- shadow blink
func cast_blink() -> void:
	var world := p.get_parent()
	var start := p.global_position
	var aim := p.aim_direction()
	var want := minf(blink_distance, maxf(80.0, (p.get_global_mouse_position() - start).length()))
	# walk the path in small steps and stop before any wall (enemies don't block)
	var travel := 0.0
	var step := 16.0
	var xform := p.global_transform
	while travel + step <= want:
		if p.test_move(xform, aim * step):
			break
		xform.origin += aim * step
		travel += step
	if travel < 24.0:
		_not_ready()
		return
	blink_cooldown_left = blink_cooldown_total
	var finish := start + aim * travel

	# afterimages along the path
	var frame_tex: Texture2D = null
	var body: AnimatedSprite2D = p.player
	if body and body.sprite_frames:
		frame_tex = body.sprite_frames.get_frame_texture(body.animation, body.frame)
	var count := 5
	for i in count:
		var ghost := Sprite2D.new()
		ghost.texture = frame_tex
		ghost.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ghost.scale = body.global_scale if body else Vector2.ONE
		ghost.flip_h = body.flip_h if body else false
		ghost.modulate = Color(0.7, 0.45, 1.0, 0.65 - i * 0.08)
		var add := CanvasItemMaterial.new()
		add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		ghost.material = add
		ghost.z_index = 4
		world.add_child(ghost)
		ghost.global_position = (body.global_position if body else start) + aim * travel * (float(i) / count)
		var fade := ghost.create_tween()
		fade.tween_interval(0.03 * i)
		fade.tween_property(ghost, "modulate:a", 0.0, 0.35)
		fade.tween_callback(ghost.queue_free)

	# slash trail
	var trail := Line2D.new()
	trail.points = PackedVector2Array([start + Vector2(0, 18), finish + Vector2(0, 18)])
	trail.width = 34.0
	trail.default_color = Color(0.7, 0.45, 1.0, 0.75)
	trail.begin_cap_mode = Line2D.LINE_CAP_ROUND
	trail.end_cap_mode = Line2D.LINE_CAP_ROUND
	var add_mat := CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	trail.material = add_mat
	trail.z_index = 3
	world.add_child(trail)
	var core := Line2D.new()
	core.points = trail.points
	core.width = 8.0
	core.default_color = Color(1, 0.95, 1.0, 0.9)
	trail.add_child(core)
	var shrink := trail.create_tween().set_parallel(true)
	shrink.tween_property(trail, "width", 0.0, 0.3)
	shrink.tween_property(core, "width", 0.0, 0.3)
	shrink.chain().tween_callback(trail.queue_free)

	Fx.burst(world, start + Vector2(0, 18), Color(0.7, 0.45, 1.0), 14, 260.0, 0.4)
	p.global_position = finish
	p.velocity = Vector2.ZERO
	p._iframes_left = maxf(p._iframes_left, 0.35)
	Fx.burst(world, finish + Vector2(0, 18), Color(0.85, 0.7, 1.0), 18, 320.0, 0.45)
	Sfx.play(world, "blink", -3.0)
	if p.is_evolved("phantom"):
		for spot in [start + Vector2(0, 18), finish + Vector2(0, 18)]:
			_void_rift(world, spot, blink_damage * p.damage_mult * blink_dmg_mult)

	# slash everything near the path
	var damage := blink_damage * p.damage_mult * blink_dmg_mult
	var hits := 0
	var a := start + Vector2(0, 18)
	var b := finish + Vector2(0, 18)
	for e in _living_enemies():
		var c := body_center(e)
		var closest := Geometry2D.get_closest_point_to_segment(c, a, b)
		if closest.distance_to(c) > blink_width + body_radius(e):
			continue
		e.take_damage(damage)
		if e.has_method("stun"):
			e.stun(0.4)
		Fx.impact(world, c, Color(0.8, 0.6, 1.0), 1.0, 8)
		hits += 1
	if hits > 0:
		Sfx.play(world, "sword_hit", -3.0, 0.8)
		Fx.shake(get_tree(), 0.25)
		Fx.slow_motion(get_tree(), 0.15, 0.06)

# ---------------------------------------------------------------- evolutions
## METEOR RAIN (Fire Ring evolved): meteors fall on nearby enemies.
func meteor_rain() -> void:
	var world := p.get_parent()
	var targets := _living_enemies().filter(func(e): return body_center(e).distance_to(global_position) < 900.0)
	targets.shuffle()
	var spots: Array[Vector2] = []
	for e in targets.slice(0, 6):
		spots.append(body_center(e))
	while spots.size() < 6:
		spots.append(global_position + Vector2.RIGHT.rotated(randf() * TAU) * randf_range(200.0, 600.0))
	for i in spots.size():
		get_tree().create_timer(0.15 + i * 0.18, false).timeout.connect(_meteor.bind(world, spots[i]))

func _meteor(world: Node, spot: Vector2) -> void:
	if not is_instance_valid(world) or not world.is_inside_tree():
		return
	var rock := Sprite2D.new()
	rock.texture = Pickup._glow_texture()
	rock.modulate = Color(1.0, 0.55, 0.15)
	rock.scale = Vector2(0.7, 0.7)
	rock.z_index = 25
	world.add_child(rock)
	rock.global_position = spot + Vector2(-260, -700)
	var trail := CPUParticles2D.new()
	trail.amount = 20
	trail.lifetime = 0.3
	trail.gravity = Vector2.ZERO
	trail.scale_amount_min = 6.0
	trail.scale_amount_max = 10.0
	trail.color = Color(1.0, 0.6, 0.2, 0.8)
	rock.add_child(trail)
	var fall := rock.create_tween()
	fall.tween_property(rock, "global_position", spot, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fall.tween_callback(func():
		rock.queue_free()
		Fx.explosion(world, spot, 0.9)
		Fx.shake(get_tree(), 0.2)
		var damage := 55.0 * p.damage_mult * p.fire_damage_mult
		for e in _living_enemies():
			if body_center(e).distance_to(spot) < 150.0 + body_radius(e) * 0.5:
				e.take_damage(damage))

## THUNDERSTORM (Chain Lightning evolved): the same chain strikes again.
func _thunder_echo(targets: Array, damage: float) -> void:
	var world := p.get_parent()
	var points: Array[Vector2] = [global_position]
	for e in targets:
		if is_instance_valid(e) and not e.get("is_dead"):
			points.append(body_center(e))
			e.take_damage(damage)
			Fx.impact(world, body_center(e), Color(1.0, 0.95, 0.6), 1.0, 8)
	if points.size() > 1:
		_draw_bolt(world, points)
		Fx.play_sound(world, Fx.synth("zap"), 1.25, -5.0)

## VOID STEP (Shadow Blink evolved): a rift that bursts after a moment.
func _void_rift(world: Node, spot: Vector2, damage: float) -> void:
	var rift := Sprite2D.new()
	rift.texture = Pickup._glow_texture()
	rift.modulate = Color(0.6, 0.3, 1.0, 0.9)
	rift.scale = Vector2(0.3, 0.3)
	rift.z_index = 3
	world.add_child(rift)
	rift.global_position = spot
	var grow := rift.create_tween()
	grow.tween_property(rift, "scale", Vector2(1.6, 1.3), 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	grow.tween_callback(func():
		rift.queue_free()
		Fx.impact(world, spot, Color(0.75, 0.5, 1.0), 3.0, 18)
		Fx.shake(get_tree(), 0.25)
		Sfx.play(world, "explode", -6.0, 1.3)
		for e in _living_enemies():
			if body_center(e).distance_to(spot) < 200.0 + body_radius(e) * 0.5:
				e.take_damage(damage)
				if e.has_method("stun"):
					e.stun(0.5))

## SUPERNOVA (Radiant Burst evolved): a second, smaller flare.
func _supernova() -> void:
	var world := p.get_parent()
	var damage := radiant_damage * p.damage_mult * radiant_dmg_mult * 0.6
	Fx.impact(world, global_position, Color(1.0, 0.9, 0.5), 8.0, 30)
	Fx.shake(get_tree(), 0.6)
	Fx.play_sound(world, Fx.synth("holy"), 1.3, -4.0)
	for e in _living_enemies():
		if body_center(e).distance_to(global_position) <= radiant_radius:
			var is_boss: bool = not e.has_method("stun")
			e.take_damage(damage * (0.5 if is_boss else 1.0))
	for b in get_tree().get_nodes_in_group("BossBullet"):
		if is_instance_valid(b) and b.global_position.distance_to(global_position) <= radiant_radius:
			b.cut()

# ---------------------------------------------------------------- helpers
## Centre and radius of an enemy's body (its collision circle).
static func body_center(e: Node2D) -> Vector2:
	var shape := e.get_node_or_null("CollisionShape2D") as CollisionShape2D
	return shape.global_position if shape else e.global_position

static func body_radius(e: Node2D) -> float:
	var shape := e.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if shape and shape.shape is CircleShape2D:
		return (shape.shape as CircleShape2D).radius * absf(shape.global_scale.x)
	return 60.0

func _living_enemies() -> Array:
	return get_tree().get_nodes_in_group("enemy").filter(func(e):
		return is_instance_valid(e) and not e.get("is_dead") and e.collision_layer != 0)

# ---------------------------------------------------------------- sword
func swing() -> void:
	_combo = _combo + 1 if _combo_timer > 0.0 and _combo < 3 else 1
	_combo_timer = combo_window
	var finisher := _combo == 3
	_sword_cd = sword_cooldown * p.fire_rate_mult * (1.4 if finisher else 1.0)
	sword_cooldown_total = _sword_cd
	var aim := p.aim_direction()
	var reach := sword_range * sword_reach_mult * (1.2 if finisher else 1.0)
	var arc := deg_to_rad(sword_arc_deg * (1.25 if finisher else 1.0))
	var damage := sword_damage * p.damage_mult * sword_mult * (2.0 if finisher else 1.0)
	var world := p.get_parent()
	var origin := global_position + Vector2(0, 18)

	var hits := 0
	for e in _living_enemies():
		var center := body_center(e)
		var to := center - origin
		var dist := to.length()
		var radius := body_radius(e)
		if dist - radius > reach:
			continue
		if dist > radius and absf(aim.angle_to(to)) > arc / 2.0 + atan2(radius, dist):
			continue
		e.take_damage(damage)
		Sfx.play(world, "sword_hit", -5.0 if not finisher else -2.0, 0.85 if finisher else 1.0)
		if finisher and "_knockback" in e:
			e._knockback = to.normalized() * 1400.0
		Fx.impact(world, center - to.normalized() * radius * 0.4, Color(0.7, 0.95, 1.0), 1.2 if finisher else 0.8, 8)
		hits += 1

	_swing_visual(aim, arc, reach, finisher)
	Fx.play_sound(world, Fx.synth("whoosh"), randf_range(0.9, 1.15) * (0.75 if finisher else 1.0), -6.0 if finisher else -9.0)
	if hits > 0:
		Fx.shake(get_tree(), 0.35 if finisher else 0.12)
		Fx.slow_motion(get_tree(), 0.08, 0.06 if finisher else 0.035)   # hit-stop
	# Small lunge forward
	p.apply_knockback(aim * (900.0 if finisher else 350.0))

func _swing_visual(aim: Vector2, arc: float, reach: float, finisher: bool) -> void:
	_swinging = true
	_swing_dir = -_swing_dir
	var start := aim.angle() - arc / 2.0 * _swing_dir
	var finish := aim.angle() + arc / 2.0 * _swing_dir
	if finisher:   # full spin
		finish = start + TAU * _swing_dir
	_sword_pivot.rotation = start
	_sword.scale = Vector2(2.6, 2.6) * (1.25 if finisher else 1.0)
	var tween := create_tween()
	tween.tween_property(_sword_pivot, "rotation", finish, 0.2 if finisher else 0.11).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_callback(func():
		_swinging = false
		_sword.scale = Vector2(2.6, 2.6))

	var slash := AnimatedSprite2D.new()
	slash.sprite_frames = PixelArt.slash_frames()
	slash.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	slash.material = mat
	slash.rotation = aim.angle() - 0.35 * _swing_dir
	slash.flip_v = _swing_dir < 0.0
	slash.scale = Vector2.ONE * (reach / 21.0)
	slash.modulate = Color(1.0, 0.95, 0.7) if finisher else Color.WHITE
	slash.z_index = 20
	var world := p.get_parent()
	world.add_child(slash)
	slash.global_position = global_position + Vector2(0, 18)
	slash.play("default")
	slash.animation_finished.connect(slash.queue_free)
	if finisher:
		Fx.impact(world, slash.global_position, Color(1.0, 0.95, 0.7), reach / 60.0, 0)

# ---------------------------------------------------------------- E: chain lightning
func cast_lightning() -> void:
	var world := p.get_parent()
	var mouse := p.get_global_mouse_position()
	var first: Node2D = null
	var best := INF
	for e in _living_enemies():
		var c := body_center(e)
		if c.distance_to(global_position) > lightning_range:
			continue
		var d := c.distance_to(mouse)
		if d < best:
			best = d
			first = e
	if first == null:
		Fx.float_text(world, global_position + Vector2(0, -80), "NO TARGET", Color(0.6, 0.8, 1.0))
		_not_ready()
		return

	var points: Array[Vector2] = [global_position]
	var hit: Array = []
	var current: Node2D = first
	var damage := lightning_damage * p.damage_mult
	for i in lightning_jumps + 1:
		hit.append(current)
		var c := body_center(current)
		points.append(c)
		current.take_damage(damage)
		if current.has_method("stun"):
			current.stun(0.8)
		Fx.impact(world, c, Color(0.55, 0.85, 1.0), 1.0, 10)
		damage *= 0.85
		var next: Node2D = null
		var nd := lightning_jump_range
		for e in _living_enemies():
			if hit.has(e):
				continue
			var d := body_center(e).distance_to(c)
			if d < nd:
				nd = d
				next = e
		if next == null:
			break
		current = next

	_draw_bolt(world, points)
	Fx.play_sound(world, Fx.synth("zap"), randf_range(0.95, 1.1), -4.0)
	Fx.shake(get_tree(), 0.25)
	Fx.flash(p.player, Color(0.6, 0.9, 1.0), 0.25)
	lightning_cooldown_left = lightning_cooldown_total
	if p.is_evolved("storm"):
		get_tree().create_timer(0.45, false).timeout.connect(_thunder_echo.bind(hit, lightning_damage * p.damage_mult * 0.6))

func _draw_bolt(world: Node, points: Array[Vector2]) -> void:
	var jagged := PackedVector2Array()
	for i in points.size() - 1:
		var a := points[i]
		var b := points[i + 1]
		var steps := maxi(3, int(a.distance_to(b) / 40.0))
		var normal := (b - a).normalized().orthogonal()
		for s in steps:
			var t := float(s) / steps
			jagged.append(a.lerp(b, t) + normal * (0.0 if s == 0 else randf_range(-22.0, 22.0)))
	jagged.append(points[-1])
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	for layer in [[30.0, Color(0.3, 0.6, 1.0, 0.45)], [10.0, Color(0.75, 0.95, 1.0, 1.0)], [3.0, Color(1, 1, 1, 1)]]:
		var line := Line2D.new()
		line.points = jagged
		line.width = layer[0]
		line.default_color = layer[1]
		line.joint_mode = Line2D.LINE_JOINT_ROUND
		line.material = add
		line.z_index = 25
		world.add_child(line)
		line.global_position = Vector2.ZERO
		var tween := line.create_tween()
		tween.tween_property(line, "modulate:a", 0.0, 0.3).set_delay(0.08)
		tween.tween_callback(line.queue_free)

# ---------------------------------------------------------------- R: radiant burst
func cast_radiant() -> void:
	var world := p.get_parent()
	var origin := global_position
	radiant_cooldown_left = radiant_cooldown_total
	p._iframes_left = maxf(p._iframes_left, 0.4)
	Fx.slow_motion(get_tree(), 0.3, 0.4)
	Fx.play_sound(world, Fx.synth("holy"), 1.0, -2.0)
	Fx.shake(get_tree(), 0.9)
	Fx.flash(p.player, Color(1.0, 0.95, 0.7), 0.5)

	# Screen flash
	var flash := ColorRect.new()
	flash.color = Color(1.0, 0.97, 0.85, 0.75)
	flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.get_node("HUD").add_child(flash)
	var ft := flash.create_tween()
	ft.tween_property(flash, "color:a", 0.0, 0.6)
	ft.tween_callback(flash.queue_free)

	# Expanding rings of light
	for i in 3:
		get_tree().create_timer(0.08 * i, true, false, true).timeout.connect(func():
			if is_instance_valid(world) and world.is_inside_tree():
				Fx.impact(world, origin, Color(1.0, 0.9, 0.55), radiant_radius / 32.0 * (0.6 + 0.2 * i), 0))
	Fx.burst(world, origin, Color(1.0, 0.92, 0.6), 60, 1200.0, 0.7)

	var damage := radiant_damage * p.damage_mult * radiant_dmg_mult
	for e in _living_enemies():
		var c := body_center(e)
		var d := c.distance_to(origin)
		if d > radiant_radius:
			continue
		var is_boss: bool = not e.has_method("stun")
		e.take_damage(damage * (0.5 if is_boss else 1.0))
		if "_knockback" in e:
			e._knockback = (c - origin).normalized() * 1200.0
		if not is_boss:
			e.stun(0.5)
	for b in get_tree().get_nodes_in_group("BossBullet"):
		if is_instance_valid(b) and b.global_position.distance_to(origin) <= radiant_radius:
			b.cut()
	Fx.float_text(world, origin + Vector2(0, -100), "RADIANT BURST!", Color(1.0, 0.9, 0.5))
	if p.is_evolved("radiance"):
		get_tree().create_timer(1.0, false).timeout.connect(_supernova)
