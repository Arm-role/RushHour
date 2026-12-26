class_name AudioManager
extends Node

## Lightweight BGM + SFX manager wired to the 7 MP3 files synced from Assets/Audio/.
## Gracefully skips missing audio files if sync_unity_assets.py hasn't been run yet.

const AUDIO_BASE := "res://assets/audio/"
const SFX_POOL_SIZE := 4

var muted: bool = false
var _bgm_player: AudioStreamPlayer
var _sfx_players: Array[AudioStreamPlayer] = []
var _sfx_cursor: int = 0
var _cache: Dictionary = {}


func _ready() -> void:
	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.volume_db = -8.0
	add_child(_bgm_player)

	for i in range(SFX_POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.volume_db = -2.0
		add_child(p)
		_sfx_players.append(p)


func set_muted(value: bool) -> void:
	muted = value
	if muted and _bgm_player.playing:
		_bgm_player.stop()
	elif not muted and _bgm_player.stream != null and not _bgm_player.playing:
		_bgm_player.play()


func play_bgm(track_name: String) -> void:
	var stream := _load_stream(track_name)
	if stream == null:
		return
	if stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = true
	if _bgm_player.stream == stream and _bgm_player.playing:
		return
	_bgm_player.stream = stream
	if not muted:
		_bgm_player.play()


func play_sfx(sfx_name: String) -> void:
	if muted:
		return
	var stream := _load_stream(sfx_name)
	if stream == null:
		return
	var player := _sfx_players[_sfx_cursor]
	_sfx_cursor = (_sfx_cursor + 1) % SFX_POOL_SIZE
	player.stream = stream
	player.play()


func _load_stream(name_no_ext: String) -> AudioStream:
	if _cache.has(name_no_ext):
		return _cache[name_no_ext]
	var path := "%s%s.mp3" % [AUDIO_BASE, name_no_ext]
	if not ResourceLoader.exists(path):
		return null
	var stream := load(path) as AudioStream
	if stream != null:
		_cache[name_no_ext] = stream
	return stream
