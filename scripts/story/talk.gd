class_name Talk extends Control
## Who speaks and what: the face, the name, the words, the voice. Lines wait in a queue. Two looks: a small window of the radio
## during a mission and a wide one at the bottom of a scene. A tap goes on to the next line.

signal began(id: String)
signal quiet                                    # the queue is over

var film := false
var paused := false
var line := ""                                  # the line that sounds now
var left := 0.0                                 # seconds to its end
var F := 20
var _queue: Array = []
var _bust: Bust
var _box: Panel
var _name: Label
var _text: Label
var _voice: AudioStreamPlayer
var _gap := 0.0
var _rest := 0.0                                # silence after the line
var _k := 0.0                                   # 0 hidden, 1 shown

func setup(wide: bool, f: int) -> Talk:
	film = wide
	F = f
	mouse_filter = Control.MOUSE_FILTER_IGNORE if film else Control.MOUSE_FILTER_STOP
	_box = Panel.new()
	var st := Style.panel(0.9)
	if film: st = Style.box(Color(0.05, 0.02, 0.015, 0.72), Color(0.62, 0.30, 0.14, 0.0), 0, 0)
	_box.add_theme_stylebox_override("panel", st)
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_box)
	_bust = Bust.new().setup((640 if App.quality > 0 else 400) if film else 256)
	add_child(_bust)
	_name = Style.label("", int(F * 1.0), Style.ORANGE, Style.head())
	add_child(_name)
	_text = Style.label("", int(F * (1.25 if film else 0.98)))
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	add_child(_text)
	_voice = AudioStreamPlayer.new()
	add_child(_voice)
	resized.connect(_layout)
	modulate.a = 0.0
	visible = false
	return self

func _layout() -> void:
	var m := F * 0.5
	if film:
		var side := size.y
		var strip := F * 5.6
		_box.position = Vector2(0, size.y - strip)
		_box.size = Vector2(size.x, strip)
		_bust.position = Vector2(size.x * 0.02, 0)
		_bust.size = Vector2.ONE * side
		var x := _bust.position.x + side * 0.98 + F * 0.6 if _bust.visible else size.x * 0.12
		var w := minf(size.x - x - F * 9.0, 900.0)
		_name.position = Vector2(x, _box.position.y + m)
		_text.position = Vector2(x, _box.position.y + m + F * 1.5)
		_text.size = Vector2(w, strip - F * 2.0)
	else:
		_box.size = size
		_bust.position = Vector2(3, 3)
		_bust.size = Vector2.ONE * (size.y - 6)
		_name.position = Vector2(size.y + m, m * 0.6)
		_text.position = Vector2(size.y + m, m * 0.6 + F * 1.35)
		_text.size = Vector2(size.x - size.y - m * 2.0, size.y - F * 1.8)

## Without the face: it is already in the sky as a huge picture of light.
func face(on: bool) -> void:
	_bust.visible = on
	_layout()

func busy() -> bool: return line != "" or not _queue.is_empty()

func say(ids: Array) -> void:
	_queue.append_array(ids)

func stop() -> void:
	_queue.clear()
	_end()
	_k = 0.0
	visible = false

## The next line at once.
func next() -> void:
	if line != "": _end()
	_gap = 0.0

static func seconds(id: String) -> float:
	var v := Story.voice(id)
	return v.get_length() if v != null and App.vol_voice >= 0.02 else clampf(Story.text(id).length() * 0.062, 1.6, 12.0)

func _start(id: String) -> void:
	line = id
	_rest = 0.35 if film else 0.2
	left = seconds(id) + _rest
	var who := Story.who(id)
	_bust.show_hero(who)
	_bust.talking = true
	_name.text = Story.name_of(who)
	_text.text = Story.text(id)
	var v := Story.voice(id)
	if v != null and App.vol_voice >= 0.02:
		_voice.stream = v
		_voice.volume_db = linear_to_db(App.vol_voice * 1.15)
		_voice.play()
	Sfx.radio(true)
	began.emit(id)

func _end() -> void:
	line = ""
	_bust.talking = false
	_voice.stop()
	Sfx.radio(false)

## Seconds since the beginning of the line, by the sound itself; -1 when the voice is over.
func spoken() -> float:
	if line == "": return -1.0
	if _voice.playing and not _voice.stream_paused: return _voice.get_playback_position() + AudioServer.get_time_since_last_mix() - minf(AudioServer.get_output_latency(), 0.25) + 0.03
	return seconds(line) - left + _rest if left > _rest else -1.0

func _exit_tree() -> void: Sfx.radio(false)

func _process(dt: float) -> void:
	_voice.stream_paused = paused
	if paused: return
	dt = minf(dt, 0.25)
	if line != "":
		left -= dt
		_bust.talking = spoken() >= 0.0
		if _bust.talking: _bust.say(line, spoken())
		if left <= 0.0:
			_end()
			_gap = 0.25
			if _queue.is_empty(): quiet.emit()
	elif not _queue.is_empty():
		_gap -= dt
		if _gap <= 0.0: _start(_queue.pop_front())
	_k = move_toward(_k, 1.0 if busy() else 0.0, dt * 5.0)
	visible = _k > 0.0
	modulate.a = _k

func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouse and ev.device == InputEvent.DEVICE_ID_EMULATION: return
	if (ev is InputEventScreenTouch or ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT) and ev.pressed:
		next()
	accept_event()
