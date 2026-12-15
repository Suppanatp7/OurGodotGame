extends Node

## Background music (autoload "Jukebox"). Crossfades between looping tracks
## and keeps playing across scene changes and while the game is paused.
##   Jukebox.play("menu")    Jukebox.stop(1.5)
## Tracks: menu, story, dungeon (level 1), crypt (level 2), boss, ending, sad.
## The players are named "Music" so they use the Music volume slider.

const TRACKS := {
	"menu": "res://sprite/Audio/gen/music_menu.wav",
	"story": "res://sprite/Audio/gen/music_story.wav",
	"dungeon": "res://sprite/Audio/gamemusic.mp3",
	"crypt": "res://sprite/Audio/gen/music_crypt.wav",
	"boss": "res://sprite/Audio/gen/music_boss.wav",
	"throne": "res://sprite/Audio/gen/music_throne.wav",
	"ending": "res://sprite/Audio/gen/music_ending.wav",
	"sad": "res://sprite/Audio/gen/music_sad.wav",
}
const VOLUME := {"dungeon": -4.0, "boss": -2.0}   # per-track trim in dB (default -3)
const SILENT := -40.0

var current := ""
var _players: Array[AudioStreamPlayer] = []
var _active := 0
var _streams := {}

func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 2:
		var player := AudioStreamPlayer.new()
		player.name = "Music" if i == 0 else "Music2"
		player.bus = &"Music"
		player.volume_db = SILENT
		add_child(player)
		_players.append(player)

func _stream(track: String) -> AudioStream:
	if not _streams.has(track):
		var stream: AudioStream = load(TRACKS[track]).duplicate()
		if stream is AudioStreamWAV:
			stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
			stream.loop_begin = 0
			stream.loop_end = int(stream.get_length() * stream.mix_rate)
		elif stream is AudioStreamMP3:
			stream.loop = true
		_streams[track] = stream
	return _streams[track]

func play(track: String, fade: float = 1.0) -> void:
	if track == current or not TRACKS.has(track):
		return
	current = track
	var old := _players[_active]
	_active = 1 - _active
	var new := _players[_active]
	new.stream = _stream(track)
	new.volume_db = SILENT
	new.play()
	var target: float = VOLUME.get(track, -3.0)
	var tween := create_tween().set_parallel(true)
	tween.tween_property(new, "volume_db", target, fade).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if old.playing:
		tween.tween_property(old, "volume_db", SILENT, fade).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		tween.chain().tween_callback(old.stop)

func stop(fade: float = 1.0) -> void:
	current = ""
	for player in _players:
		if player.playing:
			var tween := create_tween()
			tween.tween_property(player, "volume_db", SILENT, fade)
			tween.tween_callback(player.stop)
