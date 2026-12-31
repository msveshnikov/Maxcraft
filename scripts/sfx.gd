extends Node
## Sounds from assets/audio. Autoload "Sfx". Sounds of the battle are quieter far from the middle of the screen.
## Replies of the units: assets/audio/voice/<lang>/<unit>_<0..9>.ogg, see tools/cut_voices.py.
## Music: one or two takes of every tune (assets/audio/music/menu.ogg, menu2.ogg ...), one after the other.

const VOICES := 14
var _players: Array[AudioStreamPlayer] = []
var _last := {}
var _amb: AudioStreamPlayer
var _streams := {}
var _voice: AudioStreamPlayer
var _news: AudioStreamPlayer
var _music: AudioStreamPlayer
var _side := 0                                # which of the two takes plays
var _tune := ""
var _fade: Tween
var _said := {}                                        # the last reply of each unit and kind
var _said_at := -9.0
var _clock := 0.0
var _radio := false                                   # a hero of the campaign speaks: the rest is quieter
var said := []                                         # for the tests

func _process(dt: float) -> void: _clock += dt

## The trailer is filmed slower than it plays, so its sounds go by the clock of the film.
func _now() -> float: return _clock if App.args.has("trailer") else Time.get_ticks_msec() / 1000.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 26 if App.args.has("trailer") else VOICES:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	_amb = AudioStreamPlayer.new()
	add_child(_amb)
	_voice = AudioStreamPlayer.new()
	add_child(_voice)
	_news = AudioStreamPlayer.new()
	add_child(_news)
	_music = AudioStreamPlayer.new()
	add_child(_music)
	_music.finished.connect(_ended)
	App.settings_changed.connect(_volumes)
	_volumes()

func _volumes() -> void:
	_amb.volume_db = linear_to_db(maxf(App.vol_amb * 0.6, 0.0001))
	_voice.volume_db = linear_to_db(maxf(App.vol_voice, 0.0001))
	_news.volume_db = _voice.volume_db
	if _fade == null or not _fade.is_running():
		_music.volume_db = _music_db()

func _music_db() -> float:
	return linear_to_db(maxf(App.vol_music * (0.3 if _radio else 0.6), 0.0001))

func radio(on: bool) -> void:
	if on == _radio: return
	_radio = on
	_volumes()

const LINES := {"sel": [0, 1, 2], "go": [3, 4, 5], "hit": [6, 7, 8], "work": [6, 7, 8], "born": [9]}

## A reply of one unit. A new order may cut the reply to an older one, but not in the first moments,
## so that quick taps do not turn into a stutter; a newborn never interrupts anybody.
func say(unit: String, kind: String) -> void:
	var now := _now()
	if App.vol_voice < 0.02 or now - _said_at < {"born": 6.0, "sel": 1.1}.get(kind, 0.7):
		return
	if (_voice.playing or _radio) and kind == "born":
		return
	var lines: Array = LINES[kind]
	var k: int = lines[randi() % lines.size()]
	if lines.size() > 1 and k == _said.get(unit + kind, -1):
		k = lines[(lines.find(k) + 1 + randi() % (lines.size() - 1)) % lines.size()]
	var s := _line(unit, k)
	if s == null:
		return
	_said[unit + kind] = k
	_said_at = now
	said.append("%s_%d" % [unit, k])
	if said.size() > 50:
		said.pop_front()
	_voice.stream = s
	_voice.pitch_scale = randf_range(0.97, 1.04)
	_voice.play()

const NEWS := ["attack", "storm", "iron", "ice", "energy", "learned", "out", "victory", "defeat", "empty"]

## The announcer: news_0 .. news_9 in the order of NEWS. The same news is not repeated at once, the end of the match cuts in.
func news(what: String) -> void:
	var now := _now()
	var last_word := what in ["victory", "defeat"]
	if App.vol_voice < 0.02 or now - float(_last.get("news " + what, -99.0)) < (20.0 if what in ["iron", "ice", "energy", "attack"] else 4.0) or (_news.playing or _radio) and not last_word:
		return
	_speak("news", NEWS.find(what), "news " + what, now)

## Soldiers call for help in the words of their side.
func fire(faction: String) -> void:
	var now := _now()
	if App.vol_voice >= 0.02 and not _news.playing and not _radio and now - float(_last.get("fire", -99.0)) > 15.0:
		_speak(faction + "_fire", randi() % 3, "fire", now)

func _speak(who: String, k: int, mark: String, now: float) -> void:
	var s := _line(who, k)
	if s == null:
		return
	_last[mark] = now
	said.append("%s_%d" % [who, k])
	_news.stream = s
	_news.play()

func _line(unit: String, k: int) -> AudioStream:
	var path := "res://assets/audio/voice/%s/%s_%d.ogg" % [App.lang, unit, k]
	if not _streams.has(path):
		_streams[path] = load(path) if ResourceLoader.exists(path) else null
	return _streams[path]

## Reads the replies of a side before the match: reading them at the first tap made a visible hitch.
func warm(faction: String) -> void:
	for u: String in Defs.units:
		if Defs.units[u].faction == faction:
			for k in 10:
				_line(u, k)
	for k in 10:
		_line("news", k)
		if k < 3: _line(faction + "_fire", k)

## Changes the tune with a short fade. "" is silence.
func music(n: String) -> void:
	if n in ["calm", "victory", "defeat"] and not ResourceLoader.exists("res://assets/audio/music/%s.ogg" % n):
		n = "battle"                                          # no such tune yet
	if n == _tune:
		return
	_tune = n
	if _fade != null:
		_fade.kill()
	_fade = create_tween()
	if _music.playing:
		_fade.tween_property(_music, "volume_db", -50.0, 0.8)
	_fade.tween_callback(func() -> void:
		_music.stop()
		_take(randi() % 2))

## The end of a match has one short tune, then it is calm.
func _ended() -> void:
	if _tune in ["victory", "defeat"]:
		_tune = "calm"
	_take(1 - _side)

func _take(side: int) -> void:
	_side = side
	if _tune == "":
		return
	var path := "res://assets/audio/music/%s%s.ogg" % [_tune, ["", "2"][side]]
	_music.stream = load(path if ResourceLoader.exists(path) else "res://assets/audio/music/%s.ogg" % _tune)
	_music.volume_db = _music_db()
	_music.play()

## For the tests: what plays now and where it is.
func playing() -> String:
	return _music.stream.resource_path.get_file() if _music.playing else ""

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
	var now := _now()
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
