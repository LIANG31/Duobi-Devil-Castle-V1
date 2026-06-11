extends Node
## 音效 / 音樂管理。支援 .ogg 與 .wav。SFX 多播放器輪替；BGM 單一播放器並循環。

var _sfx_players: Array = []
var _music: AudioStreamPlayer
var _cache: Dictionary = {}
var current_music: String = ""

func _ready() -> void:
	for i in 12:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_sfx_players.append(p)
	_music = AudioStreamPlayer.new()
	_music.volume_db = -6.0
	add_child(_music)

func _load(name: String) -> AudioStream:
	if _cache.has(name):
		return _cache[name]
	var s: AudioStream = null
	for ext in [".ogg", ".wav"]:
		var path := "res://assets/audio/%s%s" % [name, ext]
		if ResourceLoader.exists(path):
			s = load(path)
			break
	_cache[name] = s
	return s

# 播放音效（可調音量與音高）
func play(name: String, vol_db: float = 0.0, pitch: float = 1.0) -> void:
	var s := _load(name)
	if s == null:
		return
	var chosen: AudioStreamPlayer = null
	for p in _sfx_players:
		if not p.playing:
			chosen = p
			break
	if chosen == null:
		chosen = _sfx_players[0]
	chosen.stream = s
	chosen.volume_db = vol_db
	chosen.pitch_scale = pitch
	chosen.play()

# 播放循環背景樂
func play_music(name: String, vol_db: float = -6.0) -> void:
	if current_music == name and _music.playing:
		return
	current_music = name
	var s := _load(name)
	if s == null:
		return
	if s is AudioStreamOggVorbis:
		s.loop = true
	elif s is AudioStreamWAV:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_begin = 0
		s.loop_end = int(s.data.size() / 2)
	_music.stream = s
	_music.volume_db = vol_db
	_music.play()

func stop_music() -> void:
	_music.stop()
	current_music = ""
