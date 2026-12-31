class_name Minimap extends Control
## The whole map: own things green, enemies red, ore and ice, and the frame of the camera. A tap moves the camera.

var b: Battle
var _map: TextureRect
var _dots: Control
var _pings: Array = []
var _finger := -2

func setup(battle: Battle) -> void:
	b = battle
	clip_contents = true
	_map = TextureRect.new()
	_map.texture = load("res://assets/textures/%s_mini.jpg" % b.sim.map.name)
	_map.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_map.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_map.offset_left = 3
	_map.offset_top = 3
	_map.offset_right = -3
	_map.offset_bottom = -3
	_map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/minimap.gdshader")
	m.set_shader_parameter("fog_b", b.ground.fog_b)
	m.set_shader_parameter("fog_known", b.ground.fog_known)
	_map.material = m
	add_child(_map)
	_dots = Control.new()
	_dots.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dots.draw.connect(_draw_dots)
	add_child(_dots)

func ping(p: Vector2, c: Color) -> void:
	_pings.append([p, 0.0, c])

func frame(dt: float) -> void:
	for p in _pings:
		p[1] += dt
	_pings = _pings.filter(func(p: Array) -> bool: return p[1] < 4.0)
	_dots.queue_redraw()

func _k() -> float:
	return (size.x - 6) / b.sim.N

func _to(p: Vector2) -> Vector2:
	return Vector2(3, 3) + p * _k()

func _draw_dots() -> void:
	var d := _dots
	var u := size.x / 230.0
	for f in b.view.fields():
		d.draw_circle(_to(f.pos), 2.6 * u, Color(1.0, 0.62, 0.3) if f.type == "iron" else Color(0.65, 0.9, 1.0))
	if b.view.me().faction == "col":
		for h in b.view.heat():
			d.draw_circle(_to(h.pos), 1.8 * u, Color(1.0, 0.85, 0.3))
	var mem := b.view.memory()
	for id: int in mem:
		var s: float = Defs.buildings[mem[id].type].size * _k() * 0.9 + 2
		d.draw_rect(Rect2(_to(mem[id].pos) - Vector2.ONE * s / 2, Vector2.ONE * s), b.world.tint(mem[id].owner).darkened(0.15))
	for m in b.view.mines():
		d.draw_circle(_to(m.pos), 1.2 * u, b.world.tint(m.owner).lightened(0.3))
	if b.story != null:
		for m: Array in b.story.st.marks.values():
			d.draw_arc(_to(Vector2(m[0], m[1])), maxf(m[2] * _k(), 6.0 * u), 0, TAU, 28, Mission.COLORS[m[3]], 2.2 * u, true)
	for o in b.view.drops():
		d.draw_arc(_to(o.pos), 6.0 * u, 0, TAU, 20, Color(0.5, 0.9, 1.0), 2.0 * u, true)
	for e in b.view.shown():
		if e.inside:
			continue
		var own: bool = e.owner == b.me
		var c := b.world.tint(e.owner)
		if e.is_unit:
			d.draw_circle(_to(e.pos), (2.4 if not e.worker() else 1.7) * u, c if not b.world.selected.has(e.id) else Color.WHITE)
		elif own:
			var s: float = e.def.size * _k() * 0.9 + 2
			d.draw_rect(Rect2(_to(e.pos) - Vector2.ONE * s / 2, Vector2.ONE * s), c if e.state == Ent.READY else Color(c, 0.5))
	var r := get_viewport().get_visible_rect().size
	var q := PackedVector2Array()
	for s in [Vector2.ZERO, Vector2(r.x, 0), r, Vector2(0, r.y), Vector2.ZERO]:
		q.append(_to(b._flat(s)).clamp(Vector2(2, 2), size - Vector2(2, 2)))
	d.draw_polyline(q, Color(1, 1, 1, 0.9), 1.6 * u, true)
	for p in _pings:
		var k := fmod(p[1], 0.8) / 0.8
		d.draw_arc(_to(p[0]), (4 + 22 * (1.0 - k)) * u, 0, TAU, 24, Color(p[2], k), 2.5 * u, true)
	Style.box(Color(0, 0, 0, 0), Color(0.72, 0.36, 0.16), 3, 6).draw(d.get_canvas_item(), Rect2(Vector2.ZERO, size))

func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouse and ev.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if ev is InputEventScreenTouch and ev.pressed:
		_finger = ev.index
		_move(ev.position)
	elif ev is InputEventMouseButton and ev.pressed:
		if ev.button_index == MOUSE_BUTTON_LEFT:
			_finger = -1
			_move(ev.position)
		elif ev.button_index == MOUSE_BUTTON_RIGHT and b.own_units().size() > 0:
			var p: Vector2 = (ev.position - Vector2(3, 3)) / _k()
			b.order({"c": "amove" if b.amove else "move", "ids": b._ids(b.own_units()), "x": p.x, "y": p.y}, p)
			b.amove = false
			b.hud.refresh()
	accept_event()

func _input(ev: InputEvent) -> void:
	if _finger == -2:
		return
	if ev is InputEventScreenTouch and not ev.pressed and ev.index == _finger or ev is InputEventMouseButton and not ev.pressed and _finger == -1:
		_finger = -2
	elif ev is InputEventScreenDrag and ev.index == _finger or ev is InputEventMouseMotion and _finger == -1:
		_move(get_global_transform_with_canvas().affine_inverse() * ev.position)
		get_viewport().set_input_as_handled()

func _move(p: Vector2) -> void:
	b.go_to(((p - Vector2(3, 3)) / _k()).clamp(Vector2.ZERO, Vector2.ONE * b.sim.N), false)
