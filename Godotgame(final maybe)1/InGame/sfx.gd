class_name Sfx extends RefCounted

## Sound effects with variety: Sfx.play(world, "hit") picks a random variant
## (hit_1.wav ... hit_4.wav in sprite/Audio/gen) and a slightly random pitch,
## so repeated sounds never feel identical. The same sound can't stack more
## than a few times in a short moment (big fights stay readable).
##
##   Sfx.play(world, "die_bat")             random variant, +-8% pitch
##   Sfx.play(world, "explode", -2.0, 0.8)  volume dB, base pitch

const DIR := "res://sprite/Audio/gen/"
const MAX_PER_WINDOW := 3       # at most this many of one sound ...
const WINDOW_MS := 60           # ... within this many milliseconds

static var _variants := {}      # name -> Array[AudioStream]
static var _recent := {}        # name -> Array[int] (msec of recent plays)

static func variants(sound: String) -> Array:
	if not _variants.has(sound):
		var list := []
		if ResourceLoader.exists(DIR + sound + ".wav"):
			list.append(load(DIR + sound + ".wav"))
		for i in range(1, 7):
			var path := "%s%s_%d.wav" % [DIR, sound, i]
			if not ResourceLoader.exists(path):
				break
			list.append(load(path))
		_variants[sound] = list
	return _variants[sound]

static func play(world: Node, sound: String, volume_db: float = 0.0, pitch: float = 1.0, jitter: float = 0.08) -> void:
	if world == null or not is_instance_valid(world) or not world.is_inside_tree():
		return
	var list := variants(sound)
	if list.is_empty():
		return
	var now := Time.get_ticks_msec()
	var recent: Array = _recent.get(sound, [])
	recent = recent.filter(func(t): return now - t < WINDOW_MS)
	if recent.size() >= MAX_PER_WINDOW:
		return
	recent.append(now)
	_recent[sound] = recent
	Fx.play_sound(world, list.pick_random(), pitch * randf_range(1.0 - jitter, 1.0 + jitter), volume_db)
