class_name Btn extends Control
## A button that works with every finger, not only with the first one, and can be held.

signal pressed
signal held

var text := ""
var sub := ""                         # second line
var icon: Texture2D
var badge := ""                       # small number in the corner
var cost: Array = []                  # [[icon, text, enough], ...] under the picture
var on := false                       # switched on
var weak := false                     # cannot be used now, but tells why
var primary := false
var tint := Color.WHITE
var font_size := 20
var share := -1.0                     # progress at the bottom
var can_hold := false
var pulse := false                    # the next step of the hints: blinks
var note := ""                        # what it is for, a small line on top
var wide := false                     # icon on the left, text on the right

var _down := false
var _finger := -2                     # -1 is the mouse
var _t := 0.0
var _held := false
var _hover := false

static func make(p_text: String, p_icon: Texture2D, size_: Vector2, cb: Callable) -> Btn:
	var b := Btn.new()
	b.text = p_text
	b.icon = p_icon
	b.custom_minimum_size = size_
	b.size = size_
	b.pressed.connect(cb)
	return b

func _ready() -> void:
	mouse_entered.connect(func() -> void: _hover = not App.touch; queue_redraw())
	mouse_exited.connect(func() -> void: _hover = false; queue_redraw())
	set_process(false)

func _gui_input(ev: InputEvent) -> void:
	var f := -2
	if ev is InputEventScreenTouch and ev.pressed:
		f = ev.index
	elif ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT and ev.device != InputEvent.DEVICE_ID_EMULATION:
		f = -1
	if f == -2 or _down:
		return
	_down = true
	_finger = f
	_t = 0.0
	_held = false
	set_process(can_hold)
	accept_event()
	queue_redraw()

func _process(dt: float) -> void:
	_t += dt
	if _down and not _held and _t > 0.55:
		_held = true
		Input.vibrate_handheld(25)
		held.emit()
		set_process(false)

func _input(ev: InputEvent) -> void:
	if not _down:
		return
	var up: bool = ev is InputEventScreenTouch and ev.index == _finger and not ev.pressed
	up = up or _finger == -1 and ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and not ev.pressed and ev.device != InputEvent.DEVICE_ID_EMULATION
	if not up:
		return
	_down = false
	set_process(false)
	queue_redraw()
	get_viewport().set_input_as_handled()
	var p: Vector2 = get_global_transform_with_canvas().affine_inverse() * ev.position
	if not _held and Rect2(Vector2.ZERO, size).grow(14).has_point(p) and is_visible_in_tree():
		Sfx.play("click", 0.5, 0.02)
		pressed.emit()

func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree():
		_down = false

func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	var bg := Color(0.20, 0.10, 0.065, 0.9)
	var edge := Color(0.72, 0.36, 0.16)
	if primary:
		bg = Color(0.78, 0.32, 0.09, 0.96)
		edge = Color(1.0, 0.68, 0.36)
	if on:
		bg = Color(0.50, 0.19, 0.05, 0.96)
		edge = Color(1.0, 0.78, 0.35)
	if _hover:
		bg = bg.lightened(0.08)
	if _down:
		bg = bg.lightened(0.18)
		r = r.grow(-2)
	Style.box(bg, edge, 4 if on else 2, int(minf(size.y * 0.16, 14))).draw(get_canvas_item(), r)
	if pulse:
		var k := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.007)
		for i in 3:
			draw_style_box(Style.box(Color(0, 0, 0, 0), Color(1.0, 0.85, 0.3, (0.95 - i * 0.28) * (0.35 + 0.65 * k)), 4, 14 + i * 4), r.grow(3 + i * 4 + 3 * k))
	var fade := 0.45 if weak else 1.0
	var ink := Color(Style.TEXT, 1.0 if not weak else 0.7)
	var y0 := 5.0
	if wide:
		var x := 14.0
		if icon != null:
			var s := size.y * 0.62
			draw_texture_rect(icon, Rect2(x, (size.y - s) / 2, s, s), false, Color(tint, fade))
			x += s + 12.0
		var fs := Style.fit(Style.head(), text, font_size, size.x - x - 12)
		var ww := Style.head().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var sfs := Style.fit(Style.body(), sub, int(font_size * 0.66), size.x - x - 12)
		if icon == null:
			x = (size.x - ww) / 2
		var ty := size.y / 2 + fs * 0.36 - (sfs * 0.62 if sub != "" else 0.0)
		draw_string(Style.head(), Vector2(x, ty), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)
		if sub != "":
			var sx := x if icon != null else (size.x - Style.body().get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, sfs).x) / 2
			draw_string(Style.body(), Vector2(sx, ty + sfs * 1.35), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, sfs, Color(ink, 0.85))
		return
	var bottom := 0.0
	if cost.size() > 0:
		bottom += font_size * 1.15
	# a long name under a picture takes two lines
	var two: bool = icon != null and text.count(" ") == 1 and Style.fit(Style.body(), text, font_size, size.x - 10) < font_size * 0.8
	if text != "":
		bottom += font_size * (1.9 if two else 1.2)
	if note != "":
		var nfs := Style.fit(Style.body(), note, int(font_size * 0.86), size.x - 8)
		draw_string(Style.body(), Vector2(0, y0 + nfs), note, HORIZONTAL_ALIGNMENT_CENTER, size.x, nfs, Color(1.0, 0.8, 0.42, 1.0 if not weak else 0.75))
		y0 += font_size * 1.0
		bottom += font_size * 1.0
	if icon != null:
		var s := minf(size.x - 10, size.y - bottom - 9)
		draw_texture_rect(icon, Rect2((size.x - s) / 2, y0, s, s), false, Color(tint, fade))
	if two:
		var low := size.y - 7 - (font_size * 1.15 if cost.size() > 0 else 0.0) - (9.0 if share >= 0.0 else 0.0)
		var words := text.split(" ")
		var f2 := mini(Style.fit(Style.body(), words[0], int(font_size * 0.92), size.x - 8), Style.fit(Style.body(), words[1], int(font_size * 0.92), size.x - 8))
		for i in 2:
			draw_string(Style.body(), Vector2(0, low - (1 - i) * f2 * 1.0), words[i], HORIZONTAL_ALIGNMENT_CENTER, size.x, f2, ink)
	elif text != "":
		var fs := Style.fit(Style.body(), text, font_size, size.x - 10)
		var w := Style.body().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var y := size.y - 7 - (font_size * 1.15 if cost.size() > 0 else 0.0) - (9.0 if share >= 0.0 else 0.0)
		if icon == null:
			y = size.y / 2 + fs * 0.35
		var x := (size.x - w) / 2
		if icon == null and badge != "" and text.length() == 1:      # group number, the count is in the other corner
			x = size.x * 0.16
			y = size.y * 0.84
		draw_string(Style.body(), Vector2(x, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)
	if cost.size() > 0:
		var fs := int(font_size * 0.92)
		var w := 0.0
		for c: Array in cost:
			w += fs * 1.15 + Style.body().get_string_size(c[1], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 5
		var k := minf(1.0, (size.x - 8) / w)
		fs = int(fs * k)
		var x := (size.x - w * k) / 2
		for c: Array in cost:
			draw_texture_rect(c[0], Rect2(x, size.y - 6 - fs * 1.02, fs * 1.1, fs * 1.1), false)
			x += fs * 1.15
			draw_string(Style.body(), Vector2(x, size.y - 8), c[1], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Style.TEXT if c[2] else Style.RED)
			x += Style.body().get_string_size(c[1], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 5 * k
	if badge != "":
		var fs := int(font_size * 1.15)
		var w := Style.head().get_string_size(badge, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string_outline(Style.head(), Vector2(size.x - w - 7, fs + 3), badge, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 7, Color(0.08, 0.03, 0.02))
		draw_string(Style.head(), Vector2(size.x - w - 7, fs + 3), badge, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
	if share >= 0.0:
		draw_rect(Rect2(6, size.y - 9, size.x - 12, 5), Color(0.05, 0.02, 0.02))
		draw_rect(Rect2(6, size.y - 9, (size.x - 12) * share, 5), Color(0.4, 0.75, 1.0))
