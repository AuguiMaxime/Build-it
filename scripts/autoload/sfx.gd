extends Node
## Sons du jeu : effets (clic, construction, caisse, déblocage...) et musique en boucle.
## Les volumes et la vibration sont des réglages du joueur, conservés dans le profil.
## Autoload accessible via `Sfx`. Sons générés par tools/gen_audio.py.

const SOUNDS := {
	"click": preload("res://assets/audio/click.ogg"),
	"build": preload("res://assets/audio/build.ogg"),
	"cash": preload("res://assets/audio/cash.ogg"),
	"error": preload("res://assets/audio/error.ogg"),
	"demolish": preload("res://assets/audio/demolish.ogg"),
	"unlock": preload("res://assets/audio/unlock.ogg"),
	"notify": preload("res://assets/audio/notify.ogg"),
	"animal": preload("res://assets/audio/animal.ogg"),
	"victory": preload("res://assets/audio/victory.ogg"),
	"defeat": preload("res://assets/audio/defeat.ogg"),
}
const MUSIC := preload("res://assets/audio/music_park.ogg")
const VOICES := 8

var _players: Array[AudioStreamPlayer] = []
var _music: AudioStreamPlayer
var _last_play: Dictionary = {}
var _next := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	_music = AudioStreamPlayer.new()
	var m: AudioStreamOggVorbis = MUSIC.duplicate()
	m.loop = true
	_music.stream = m
	add_child(_music)
	apply_settings()
	if not DisplayServer.get_name() == "headless":
		_music.play()


func setting(key: String) -> Variant:
	return Progress.settings.get(key, Progress.DEFAULT_SETTINGS[key])


func apply_settings() -> void:
	var mv: float = setting("music")
	_music.volume_db = linear_to_db(maxf(mv, 0.0001)) - 6.0
	_music.stream_paused = mv <= 0.001
	UiJuice.haptics = bool(setting("vibration"))


## Joue un effet. throttle : délai minimal (s) entre deux mêmes sons.
func play(sound: String, volume_db := 0.0, throttle := 0.04, pitch_jitter := 0.04) -> void:
	var sv: float = setting("sfx")
	if sv <= 0.001 or not SOUNDS.has(sound):
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(_last_play.get(sound, -10.0)) < throttle:
		return
	_last_play[sound] = now
	var p := _players[_next]
	_next = (_next + 1) % VOICES
	p.stream = SOUNDS[sound]
	p.volume_db = volume_db + linear_to_db(sv)
	p.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter)
	p.play()
