class_name Goals extends PanelContainer
## What the mission wants now, under the button of the menu. A tap shows the place.

signal tapped

var _v: VBoxContainer
var _f := 20
var _was := ""

func setup(f: int, w: float) -> Goals:
	_f = f
	var st := Style.panel(0.8)
	st.set_content_margin_all(int(f * 0.45))
	add_theme_stylebox_override("panel", st)
	custom_minimum_size.x = w
	_v = VBoxContainer.new()
	_v.add_theme_constant_override("separation", int(f * 0.25))
	_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_v)
	return self

## list: [[text, done, share of the time or -1], ...]
func fill(list: Array) -> void:
	var now := str(list)
	if now == _was: return
	_was = now
	for c in _v.get_children():
		_v.remove_child(c)
		c.queue_free()
	for g: Array in list:
		var h := HBoxContainer.new()
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_theme_constant_override("separation", int(_f * 0.4))
		var i := TextureRect.new()
		i.texture = Style.icon("check" if g[1] else "attack")
		i.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		i.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		i.custom_minimum_size = Vector2.ONE * _f * 1.2
		i.mouse_filter = Control.MOUSE_FILTER_IGNORE
		i.modulate.a = 0.6 if g[1] else 1.0
		h.add_child(i)
		var l := Style.label(str(g[0]).replace(" / ", "\u00a0/\u00a0"), int(_f * 0.9), Style.GREEN.lerp(Style.DIM, 0.4) if g[1] else Style.TEXT)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.custom_minimum_size.x = custom_minimum_size.x - _f * 2.6
		h.add_child(l)
		_v.add_child(h)
	reset_size()

func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouse and ev.device == InputEvent.DEVICE_ID_EMULATION: return
	if (ev is InputEventScreenTouch or ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT) and ev.pressed:
		Sfx.play("click", 0.5, 0.02)
		tapped.emit()
	accept_event()
