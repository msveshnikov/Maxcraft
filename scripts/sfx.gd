extends Node
## Sounds from assets/audio. Autoload "Sfx". Sounds of the battle are quieter far from the middle of the screen.

const VOICES := 14
var _players: Array[AudioStreamPlayer] = []
var _last := {}
var _amb: AudioStreamPlayer
var _streams := {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	_amb = AudioStreamPlayer.new()
	add_child(_amb)
	App.settings_changed.connect(_volumes)
	_volumes()

func _volumes() -> void:
	_amb.volume_db = linear_to_db(maxf(App.vol_amb * 0.6, 0.0001))

func stream(n: String) -> AudioStream:
	if not _streams.has(n):
		var path := "res://assets/audio/%s.wav" % n
		_streams[n] = load(path) if ResourceLoader.exists(path) else null
	return _streams[n]

func ambient(on: bool) -> void:
	if on and not _amb.playing:
		_amb.stream = stream("wind")
		_amb.play()
	elif not on:
		_amb.stop()

func play(n: String, vol := 1.0, gap := 0.05, spread := 0.06) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if vol * App.vol_sfx < 0.02 or now - float(_last.get(n, -9.0)) < gap:
		return
	var s := stream(n)
	if s == null:
		return
	_last[n] = now
	for p in _players:
		if not p.playing:
			p.stream = s
			p.volume_db = linear_to_db(vol * App.vol_sfx)
			p.pitch_scale = 1.0 + randf_range(-spread, spread)
			p.play()
			return
