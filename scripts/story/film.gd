class_name Film extends Node
## A scene of the story, played live by the game itself: an ordinary map with a staged match, a camera, light and the heroes.
## A shot lasts as long as its lines. A tap goes on to the next line, the button skips the scene.

signal done
signal chosen(route: String)

var b: Battle
var s: Sim
var talk: Talk
var F := 20
var shots: Array = []
var now := {}                                    # the shot on the screen
var t := 0.0                                     # its time
var i := -1
var _i := 0
var long := 1.0
var P := {"corp": 0, "ally": 1, "col": 2}
var ui: CanvasLayer
var _black: ColorRect
var _title: Label
var _holo: MeshInstance3D
var _holo_mat: ShaderMaterial
var _holo_who := ""
var sea: MeshInstance3D
var env: Environment
var sun: DirectionalLight3D
var sky: ProceduralSkyMaterial
var shake := 0.0
var _acts: Array = []
var _things: Array = []                           # not of the match, only of this shot
var _over := false
var _noise := FastNoiseLite.new()
var _skip: Btn
var _key := ""
var _shown := 0                                   # frames of the shot, for the first look at new things

## Every campaign has its scenes in a file of its own.
static func make(key: String) -> Film:
	var c := Story.camp(int(key))
	return Film.new() if c == 1 else load("res://scripts/story/film%d.gd" % c).new()

const MAP := {"1a": "canyons", "1z": "canyons", "2a": "sea", "2z": "sea", "3a": "pole", "3z": "pole", "4a": "mariner", "4z": "mariner", "5a": "olympus", "5col": "canyons", "5ally": "sea", "5corp": "canyons",
	"6a": "sea", "6z": "sea", "7a": "mariner", "7z": "sea", "8a": "canyons", "8z": "canyons", "9a": "pole", "9z": "pole", "10a": "olympus", "10z": "olympus",
	"11a": "olympus", "11z": "olympus", "12a": "canyons", "12z": "canyons", "13a": "mariner", "13z": "mariner", "14a": "sea", "14z": "sea", "15a": "pole", "15z": "pole",
	"16a": "sea", "16z": "sea", "17a": "pole", "17z": "pole", "18a": "canyons", "18z": "canyons", "19a": "olympus", "19z": "olympus", "20a": "mariner", "20z": "mariner",
	"21a": "canyons", "21z": "canyons", "22a": "sea", "22z": "sea", "23a": "pole", "23z": "pole", "24a": "mariner", "24z": "mariner", "25a": "olympus", "25col": "canyons", "25ally": "sea", "25corp": "olympus"}

func play(key: String) -> void:
	Story.load_all()
	b = Battle.new()
	b.watch = true
	add_child(b)
	s = Sim.new().setup(MAP[key], [{"faction": "corp"}, {"faction": "ally"}, {"faction": "col"}], 7)
	s.scripted = true
	s.storm_at = 1e9
	s.storm_end = 1e9 + 1.0
	clear()
	b._open(s)
	b.hud.visible = false
	b.hud.process_mode = Node.PROCESS_MODE_DISABLED
	b.set_process_input(false)
	b.set_process_unhandled_input(false)
	b.world.cine = true
	b.cine = _cam
	b.cam.near = 0.25
	b.cam.far = 330.0
	b.ground.tick(1.0)
	_noise.frequency = 0.6
	_light()
	sea = Mission.water(b, -30.0)
	_holo = MeshInstance3D.new()
	_holo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_holo.visible = false
	b.add_child(_holo)
	_make_ui()
	call("f_" + key)
	_key = key
	_next()

func _make_ui() -> void:
	F = 20 if App.touch else 19
	ui = CanvasLayer.new()
	ui.layer = 6
	add_child(ui)
	var tap := Control.new()
	tap.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tap.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouse and ev.device == InputEvent.DEVICE_ID_EMULATION: return
		if (ev is InputEventScreenTouch or ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT) and ev.pressed: talk.next())
	ui.add_child(tap)
	talk = Talk.new().setup(true, F)
	talk.began.connect(func(l: String) -> void: talk.face(not (_holo.visible and Story.who(l) == _holo_who)))
	talk.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	talk.anchor_top = 0.52
	talk.offset_top = 0
	ui.add_child(talk)
	_title = Style.label("", 60, Color(1, 1, 1), Style.head())
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_title.offset_top = 46
	ui.add_child(_title)
	_black = ColorRect.new()
	_black.color = Color.BLACK
	_black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(_black)
	_skip = Btn.make(tr("film_skip"), Style.icon("play"), Vector2(210, 60), end)
	_skip.wide = true
	_skip.font_size = 20
	ui.add_child(_skip)
	_skip.anchor_left = 1.0
	_skip.anchor_right = 1.0
	_skip.offset_left = -244
	_skip.offset_right = -34
	_skip.offset_top = 28
	_skip.offset_bottom = 88

func _unhandled_key_input(ev: InputEvent) -> void:
	if ev.pressed and not ev.is_echo() and ev.keycode == KEY_ESCAPE and _skip.visible: end()

func end() -> void:
	if _over: return
	if shots[-1].get("choice", false) and i < shots.size():          # skipped, but the question stays
		talk.stop()
		_black.color.a = 0.0
		if i < shots.size() - 1:
			i = shots.size() - 2
			_next()
			talk.stop()
		_choose()
		return
	_over = true
	talk.stop()
	_skip.visible = false
	var w := create_tween()
	w.tween_property(_black, "color:a", 1.0, 0.45)
	w.tween_callback(func() -> void: done.emit())

# ---------------------------------------------------------------- the course of the scene

## One shot. cam: two points of the way, each [target, up, azimuth, elevation, distance, angle of the lens].
func shot(lines: Array, a: Array, z: Array, mood_: Array, stage: Callable, more := {}) -> void:
	var x := {"lines": lines, "a": a, "z": z, "mood": mood_, "stage": stage}
	x.merge(more)
	shots.append(x)

func _next() -> void:
	i += 1
	if i >= shots.size():
		if shots[-1].get("choice", false): _choose()
		else: end()
		return
	now = shots[i]
	t = 0.0
	_shown = 0
	_acts = []
	_title.text = ""
	_holo.visible = false
	sea.position.y = -30.0
	clear()
	b.world._p.clear()
	b.world._bolts.clear()
	_sweep()
	now.stage.call()
	callv("mood", now.mood)
	s._rehash()
	b.world.on_tick([])
	long = 0.6
	for l: String in now.lines: long += Talk.seconds(l) + 0.6
	long = maxf(long, now.get("min", 0.0))
	talk.say(now.lines)

## Stones and wrecks that stand between the camera and the heroes are taken away for the shot.
var _swept: Array = []

func _sweep() -> void:
	for x: Array in _swept:
		if x[0] is MultiMesh: x[0].set_instance_transform(x[1], x[2])
		else: x[0].position = x[1]
	_swept = []
	var ways := []
	for k: float in [0.0, 0.5, 1.0]:
		var g: Vector2 = now.a[0].lerp(now.z[0], k)
		var az := deg_to_rad(lerpf(now.a[2], now.z[2], k))
		var el := deg_to_rad(lerpf(now.a[3], now.z[3], k))
		var d: float = lerpf(now.a[4], now.z[4], k)
		var to := Vector3(g.x, b.ground.h(g) + lerpf(now.a[1], now.z[1], k), g.y)
		ways.append([to + Vector3(sin(az) * cos(el), sin(el), cos(az) * cos(el)) * d, to])
	for m in b.ground.get_children():
		if m is MultiMeshInstance3D and m.has_meta("prop"):
			for j in m.multimesh.instance_count:
				var x: Transform3D = m.multimesh.get_instance_transform(j)
				if _in_way(ways, x.origin, m.multimesh.mesh.get_aabb(), x.basis.get_scale().x):
					_swept.append([m.multimesh, j, x])
					m.multimesh.set_instance_transform(j, Transform3D(Basis(), Vector3(0, -90, 0)))
	for m: MeshInstance3D in b.ground.fields:
		if _in_way(ways, m.position, m.mesh.get_aabb(), 1.0):
			_swept.append([m, m.position])
			m.position.y -= 60.0

func _in_way(ways: Array, p: Vector3, box: AABB, s_: float) -> bool:
	var r := maxf(box.size.x, box.size.z) * 0.5 * s_
	for w: Array in ways:
		var from := Vector2(w[0].x, w[0].z)
		var dir := Vector2(w[1].x, w[1].z) - from
		var d := dir.length()
		if from.distance_to(Vector2(p.x, p.z)) > 16.0 + r: continue
		dir /= d
		var v := Vector2(p.x, p.z) - from
		var on := v.dot(dir)
		if on < -r - 1.0 or on > minf(d * 0.85, 14.0) + r * 0.3: continue
		if absf(v.cross(dir)) > r + 0.8 + maxf(on, 0.0) * 0.32: continue
		var line := lerpf(w[0].y, w[1].y, clampf(on / d, 0.0, 1.0)) - maxf(on, 0.0) * 0.3
		if p.y + (box.position.y + box.size.y) * s_ > line: return true
	return false

func _process(dt: float) -> void:
	if _over or now.is_empty(): return
	dt = minf(dt, 0.1)
	_shown += 1
	if _shown < 3 and i == 0: return
	if i < shots.size():
		t += dt
		if i == 0 or now.get("fade", false): _black.color.a = clampf(1.0 - t * 1.4, 0.0, 1.0)
		else: _black.color.a = move_toward(_black.color.a, 0.0, dt * 4.0)
		for a: Array in _acts:
			if a[0] >= 0.0 and t >= a[0]:
				a[0] = -1.0
				a[1].call()
		if now.has("tick"): now.tick.call(t, dt)
		if t > 0.4 and not talk.busy() and t >= now.get("min", 0.0): _next()
	if _holo.visible:
		var m := Bust.lips(talk.line, talk.spoken()) if talk.line != "" and Story.who(talk.line) == _holo_who else Vector2.ZERO
		_holo_mat.set_shader_parameter("open", m.x)
		_holo_mat.set_shader_parameter("wide", m.y)
		var to := b.cam.position - _holo.position
		_holo.rotation = Vector3(0, atan2(to.x, to.z) + sin(t * 0.7) * 0.10, sin(t * 0.9) * 0.02)

func at(time: float, c: Callable) -> void: _acts.append([time, c])

## Whom to believe: three heroes over the last picture.
func _choose() -> void:
	i = shots.size()
	_skip.visible = false
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 18)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(0.05, 0.02, 0.01, 0.55)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.add_child(shade)
	var q := Style.label(tr("film_choose" if _key == "5a" else "film_choose" + str(_key.to_int())), 40, Style.TEXT, Style.head())
	q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	q.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	q.offset_top = 40
	ui.add_child(q)
	ui.add_child(h)
	for r: String in Story.ROUTES:
		var who: String = {"col": "nora", "ally": "gromov", "corp": "iris"}[r]
		var x := Btn.make("", null, Vector2(360, 500), func() -> void:
			if _over: return
			_over = true
			chosen.emit(r))
		x.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var f := Bust.new().setup(400)
		f.position = Vector2(20, 8)
		f.size = Vector2(320, 320)
		f.show_hero(who)
		x.add_child(f)
		var n := Style.label(Story.name_of(who), 28, Style.ORANGE, Style.head())
		n.position = Vector2(22, 336)
		x.add_child(n)
		var d := Style.label(tr(("route_" if _key == "5a" else "route%s_" % _key.to_int()) + r), 19)
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d.position = Vector2(22, 378)
		d.size = Vector2(320, 110)
		x.add_child(d)
		h.add_child(x)

# ---------------------------------------------------------------- the set

func clear() -> void:
	for e: Ent in s.ents.values():
		if not e.is_unit and e.state >= Ent.DEPLOY: s._set_solid(e, false)
	for h in s.heat: h.b = 0
	s.ents.clear()
	for m: Node in _things: m.queue_free()
	_things = []

func U(f: String, type: String, p: Vector2, face := 90.0, tough := 1.0) -> Ent:
	var e := s._add_unit(P[f], f + "_" + type, p)
	e.face = deg_to_rad(face)
	e.max_hp *= tough
	e.hp = e.max_hp
	return e

func B(f: String, type: String, p: Vector2, state := Ent.READY) -> Ent:
	var full := f + "_" + type
	return s._add_building(P[f], full, Vector2i((p - Vector2.ONE * float(Defs.buildings[full].size) * 0.5).round()), state)

## A thing of the story instead of a building: the old ship, the lander, a tax post.
func S(what: String, p: Vector2, size := 1.0, turn := 0.0, up := 0.0) -> MeshInstance3D:
	var m := Mission.thing(what)
	m.position = b.ground.at(p, up)
	m.rotation.y = deg_to_rad(turn)
	m.scale = Vector3.ONE * size
	b.world.add_child(m)
	_things.append(m)
	return m

func block(f: String, type: String, c: Vector2, n: int, w: int, gap: Vector2, face := 90.0) -> Array:
	var o := []
	for k in n: o.append(U(f, type, c + Vector2((k % w - (w - 1) * 0.5) * gap.x, (k / w) * gap.y), face))
	return o

func march(us: Array, d: Vector2) -> void:                        # keeps the ranks
	for u: Ent in us:
		s._clear(u)
		u.ord = Ent.MOVE
		u.dest = u.pos + d
		u.place = u.pos + d
		s._go(u, u.pos + d, u.pos + d)

func holo(who: String, p: Vector2, up: float, size: float, tint := Color(0.45, 0.8, 1.0)) -> void:
	if _holo_who != who:
		_holo_who = who
		_holo_mat = Bust.dress(_holo, who, "hologram")
	_holo_mat.set_shader_parameter("tint", tint)
	_holo.position = b.ground.at(p, up)
	_holo.scale = Vector3.ONE * size
	_holo.visible = true

func _r3(up := 0.0) -> Vector3: return Vector3(randf_range(-1, 1), randf_range(-0.2 + up, 1.0 + up), randf_range(-1, 1))

func bang(p: Vector2, r: float) -> void:
	var w := b.world
	var q := b.ground.at(p, 0.5)
	w.puff(q, Vector3.ZERO, 0.16, r * 3.4, r * 2.0, Color(1.0, 0.93, 0.75), true)
	for k in 10 + int(r * 3): w.puff(q + _r3() * r * 0.35, _r3(0.3) * r * 1.5, randf_range(0.35, 0.85), r * randf_range(0.35, 0.6), r * randf_range(0.7, 1.1), Color(1.0, randf_range(0.17, 0.36), 0.035, 0.8), true)
	for k in 8 + int(r * 3): w.puff(q + _r3() * r * 0.4, _r3(0.5) * r * 0.9, randf_range(1.0, 2.2), r * 0.35, r * randf_range(0.8, 1.3), Color(0.035, 0.022, 0.02, 0.75), false)
	Sfx.play("boom", 0.8, 0.03, 0.12)
	shake = maxf(shake, 0.5)

## A pillar of smoke or steam, called every frame.
func smoke(p: Vector2, dt: float, c := Color(0.06, 0.04, 0.04, 0.5), r := 1.0) -> void:
	if randf() < dt * 9.0: b.world.puff(b.ground.at(p, 0.4) + _r3() * 0.5 * r, Vector3(0.7, 1.7, 0.2) * r, randf_range(2.0, 3.6), 0.5 * r, 2.4 * r, c, false)

## Fire of engines below a thing that flies, called every frame.
func jet(p: Vector3, dt: float, r := 1.0) -> void:
	for k in 1 + int(dt * 60.0):
		b.world.puff(p + _r3() * 0.35 * r, Vector3(randf_range(-0.6, 0.6), -7.0, randf_range(-0.6, 0.6)) * r, 0.35, 0.9 * r, 0.3 * r, Color(1.0, 0.72, 0.35, 0.9), true)
	if randf() < dt * 26.0: b.world.puff(p + Vector3(0, -1.6 * r, 0), Vector3(randf_range(-3, 3), -0.6, randf_range(-3, 3)) * r, randf_range(1.4, 2.8), 0.9 * r, 3.0 * r, Color(0.62, 0.45, 0.36, 0.5), false)

## Everybody on the stage is on one side: no red rings.
func friends(f := "col") -> void:
	for e: Ent in s.ents.values(): e.owner = P[f]

# ---------------------------------------------------------------- the light and the camera

func _light() -> void:
	for n in b.get_children():
		if n is DirectionalLight3D: sun = n
		if n is WorldEnvironment: env = n.environment
	sun.directional_shadow_max_distance = 80.0
	sun.shadow_opacity = 0.92
	sky = ProceduralSkyMaterial.new()
	sky.sky_curve = 0.10
	sky.ground_curve = 0.02
	sky.sun_angle_max = 9.0
	sky.sun_curve = 0.08
	var sk := Sky.new()
	sk.sky_material = sky
	env.sky = sk
	env.background_mode = Environment.BG_SKY
	env.fog_enabled = true
	env.fog_sky_affect = 0.0
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 3.0
	env.glow_enabled = App.quality > 0
	env.glow_intensity = 0.8
	env.glow_bloom = 0.03
	env.glow_hdr_threshold = 0.92
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.adjustment_enabled = true

## top of the sky, horizon and haze, sun, sun energy, ambient, ambient energy, haze, exposure, contrast, saturation
const MOODS := {
	"day": [Color(0.42, 0.27, 0.20), Color(0.80, 0.58, 0.43), Color(1.0, 0.90, 0.76), 1.25, Color(0.60, 0.62, 0.82), 0.42, 0.0065, 1.12, 1.12, 0.90],
	"dusk": [Color(0.10, 0.09, 0.17), Color(0.62, 0.42, 0.38), Color(1.0, 0.70, 0.44), 1.75, Color(0.42, 0.48, 0.82), 0.42, 0.0060, 1.22, 1.20, 0.95],
	"dust": [Color(0.40, 0.27, 0.20), Color(0.70, 0.49, 0.36), Color(1.0, 0.84, 0.66), 1.15, Color(0.58, 0.56, 0.72), 0.42, 0.014, 1.10, 1.18, 0.86],
	"dark": [Color(0.035, 0.035, 0.08), Color(0.22, 0.15, 0.20), Color(0.72, 0.76, 1.0), 0.85, Color(0.42, 0.46, 0.82), 0.42, 0.009, 1.28, 1.18, 0.98],
	"ad": [Color(0.16, 0.30, 0.50), Color(1.0, 0.66, 0.42), Color(1.0, 0.78, 0.50), 1.7, Color(0.62, 0.62, 0.86), 0.55, 0.0045, 1.2, 1.12, 1.2],
	"ice": [Color(0.10, 0.17, 0.30), Color(0.55, 0.62, 0.74), Color(0.92, 0.94, 1.0), 1.25, Color(0.46, 0.56, 0.86), 0.45, 0.008, 1.08, 1.15, 0.95],
}

func mood(n: String, pitch: float, yaw: float) -> void:
	var m: Array = MOODS[n]
	sky.sky_top_color = m[0]
	sky.sky_horizon_color = m[1]
	sky.ground_horizon_color = m[1]
	sky.ground_bottom_color = m[1]
	sun.light_color = m[2]
	sun.light_energy = m[3]
	env.ambient_light_color = m[4]
	env.ambient_light_energy = m[5]
	env.fog_light_color = m[1]
	env.fog_density = m[6]
	env.tonemap_exposure = m[7]
	env.adjustment_contrast = m[8]
	env.adjustment_saturation = m[9]
	sun.rotation_degrees = Vector3(pitch, yaw, 0)
	var w := sea.material_override as ShaderMaterial
	w.set_shader_parameter("sky", Vector3(m[1].r, m[1].g, m[1].b))

func _cam(dt: float) -> void:
	if now.is_empty(): return
	var k := clampf(t / long, 0.0, 1.0)
	k = lerpf(k, smoothstep(0.0, 1.0, k), 0.5)
	var a: Array = now.a
	var z: Array = now.z
	var g: Vector2 = a[0].lerp(z[0], k)
	var az := deg_to_rad(lerpf(a[2], z[2], k))
	var el := deg_to_rad(lerpf(a[3], z[3], k))
	var d: float = lerpf(a[4], z[4], k)
	b.look = g
	b.dist = clampf(d * 1.6, 24.0, 60.0)
	var to := Vector3(g.x, lerpf(b.ground.h(a[0]), b.ground.h(z[0]), k) + lerpf(a[1], z[1], k), g.y)
	var pos := to + Vector3(sin(az) * cos(el), sin(el), cos(az) * cos(el)) * d
	pos.y = maxf(maxf(pos.y, b.ground.h(Vector2(pos.x, pos.z)) + 0.6), sea.position.y + 0.5)
	shake = maxf(shake - dt * 1.8, 0.0)
	for e in s.events:
		if e.e in ["land", "boom"] or e.e == "die" and Defs.buildings.has(e.get("type", "")):
			shake = maxf(shake, clampf(1.1 - (e.pos as Vector2).distance_to(Vector2(pos.x, pos.z)) / 40.0, 0.0, 0.8))
	var q := 0.12 * d * 0.02 + shake * shake * 0.35 * minf(d * 0.05, 1.0)
	var f := 1.0 + shake * 22.0
	pos += Vector3(_noise.get_noise_2d(t * f * 1.4, 0), _noise.get_noise_2d(t * f * 1.4, 50), _noise.get_noise_2d(t * f * 1.4, 90)) * q * 2.0
	b.cam.fov = lerpf(a[5], z[5], k)
	b.cam.look_at_from_position(pos, to + Vector3(_noise.get_noise_2d(t * f, 130), _noise.get_noise_2d(t * f, 170), 0) * q)
	b.cam.force_update_transform()

# ---------------------------------------------------------------- 1: somebody's well

const V := Vector2(70.51, 53.57)                                 # the well

func _col_camp(c: Vector2) -> void:
	B("col", "hq", c)
	B("col", "den", c + Vector2(8, 5))
	B("col", "borehole", c + Vector2(-9, 4))
	B("col", "turret", c + Vector2(5, 9))

func _miners(r: int, n: int) -> void:
	for k in n: s._mine(U("col", "worker", s._free_near(s.res[r].pos + Vector2.from_angle(TAU * k / n + 0.3) * 2.6)), r)

func f_1a() -> void:
	var c := Vector2(96, 72)
	shot(["m1_a1"], [c, 6.0, 20, 4, 60, 40], [c, 6.0, 8, 5, 52, 40], ["ad", -5, 200], func() -> void:
		sea.position.y = 2.6
		_title.text = tr("film_ad"))
	shot(["m1_a2", "m1_a3"], [c, 9.0, 8, 3, 46, 40], [c, 10.0, -6, 3, 34, 40], ["ad", -5, 200], func() -> void:
		sea.position.y = 2.6
		_title.text = tr("film_ad")
		holo("vance", c, 1.0, 17.0))
	shot(["m1_a4"], [c, 7.0, -6, 5, 34, 42], [c, 5.0, -10, 6, 30, 42], ["dust", -30, 60], func() -> void:
		_black.color = Color(1, 1, 1, 0.9)
		Sfx.play("error", 0.5))
	shot(["m1_a5"], [Vector2(96.5, 31), 1.5, 40, 16, 24, 38], [Vector2(97, 28), 1.0, 14, 11, 14, 38], ["dusk", -18, 120], func() -> void:
		_black.color = Color(0, 0, 0, 0)
		_col_camp(Vector2(96.5, 33))
		for r in [0, 1, 2]: _miners(r, 5))
	shot(["m1_a6"], [V, 3.0, 30, 9, 26, 40], [V, 1.6, 18, 9, 15, 40], ["dusk", -20, 130], func() -> void:
		var old := B("col", "borehole", V)
		for k in 3: U("col", "worker", V + Vector2(3.5 + k * 1.2, 2.0 + k * 0.6), 200)
		var box := B("corp", "reactor", V, Ent.DROP)
		box.t = 3.2
		at(3.0, func() -> void:
			s._set_solid(old, false)
			s.ents.erase(old.id)
			bang(V, 2.4))
		at(3.4, func() -> void:
			for e: Ent in s.ents.values():
				if e.is_unit: march([e], Vector2(5, 3))))
	shot(["m1_a7"], [V + Vector2(3, 2), 1.0, 55, 10, 13, 38], [V + Vector2(3.5, 2.5), 1.0, 40, 8, 10, 38], ["dusk", -20, 130], func() -> void:
		B("corp", "reactor", V)
		for k in 3: U("corp", "robot", V + Vector2(1.0 + k * 1.8, 3.2 - k * 0.7), 30)
		U("col", "militia", V + Vector2(8.6, 5.0), 210, 40.0)
		U("col", "worker", V + Vector2(9.8, 5.8), 210, 40.0))
	shot(["m1_a8"], [Vector2(88, 45), 1.0, 60, 8, 12, 40], [Vector2(85, 47), 1.0, 75, 9, 15, 40], ["dusk", -12, 150], func() -> void:
		march(block("col", "militia", Vector2(90, 42), 12, 4, Vector2(1.5, -1.6), 130), Vector2(-14, 9)))

func f_1z() -> void:
	var c := Vector2(150, 126)
	shot(["m1_z1"], [c, 1.5, 30, 12, 20, 38], [c, 1.0, 12, 10, 14, 38], ["dusk", -16, 140], func() -> void:
		B("corp", "hq", c + Vector2(-4, -5)).hp = 300.0
		for k in 7: U("col", "militia", c + Vector2(-4 + k * 1.5, 2.0 + (k % 2) * 1.1), 270 - k * 5)
		at(1.0, func() -> void: bang(c + Vector2(-4, -5), 2.0)), {"tick": func(_t: float, dt: float) -> void:
			smoke(c + Vector2(-4, -5), dt, Color(0.06, 0.04, 0.04, 0.5), 1.6)
			smoke(c + Vector2(2, -4), dt)})
	shot(["m1_z2"], [Vector2(96, 60), 3.0, 180, 5, 30, 40], [Vector2(96, 60), 2.4, 172, 4, 22, 40], ["dark", -10, 20], func() -> void:
		march(block("ally", "tank", Vector2(96, 52), 6, 3, Vector2(4.5, 5), 270), Vector2(0, -14))
		march(block("ally", "infantry", Vector2(96, 63), 14, 7, Vector2(1.7, 1.6), 270), Vector2(0, -14)))

# ---------------------------------------------------------------- 2: evacuation

func _village(c: Vector2) -> void:
	B("col", "den", c)
	B("col", "mine", c + Vector2(-5, 3))
	B("col", "turret", c + Vector2(4.5, -3.0))
	for k in 5: U("col", "worker", c + Vector2(-2.0 + k * 1.3, 3.2 + (k % 2) * 0.8), 90)

func f_2a() -> void:
	var r := Vector2(96, 116)
	shot(["m2_a1"], [r, 1.6, 200, 7, 15, 40], [r + Vector2(0, -3), 1.6, 188, 7, 13, 40], ["dusk", -14, 40], func() -> void:
		march(block("ally", "tank", r + Vector2(0, 0), 9, 3, Vector2(4.4, 5.0), 270), Vector2(0, -20)))
	shot(["m2_a2"], [r, 1.2, 150, 9, 12, 38], [r + Vector2(-2, -2), 1.2, 165, 8, 10, 38], ["dusk", -14, 40], func() -> void:
		march(block("ally", "infantry", r, 24, 6, Vector2(1.5, 1.5), 270), Vector2(0, -20))
		march([U("ally", "apc", r + Vector2(7, 1), 270), U("ally", "apc", r + Vector2(-7, 1), 270)], Vector2(0, -20)))
	shot(["m2_a3"], [Vector2(96, 92), 9.0, 12, 5, 44, 40], [Vector2(96, 94), 9.0, 2, 5, 34, 40], ["dusk", -8, 200], func() -> void:
		holo("vance", Vector2(96, 92), 2.0, 15.0)
		block("ally", "infantry", Vector2(96, 104), 12, 12, Vector2(1.7, 1.4), 270))
	var v := Vector2(61, 93)
	shot(["m2_a4"], [v + Vector2(2, 5), 1.2, 60, 14, 20, 38], [v + Vector2(1, 4), 1.0, 40, 12, 15, 38], ["dust", -26, 120], func() -> void:
		_village(v)
		for k in 6: U("col", "militia", v + Vector2(-3 + k * 1.5, 5.5), 90, 12.0)
		for k in 7: U("ally", "infantry", v + Vector2(-4 + k * 1.5, 10.5 + (k % 2)), 270, 12.0)
		U("ally", "tank", v + Vector2(1, 14), 270)
		for k in 3: at(1.5 + k * 1.7, func() -> void: bang(v + Vector2(-5 + k * 5, 7 + k % 2), 1.0)))
	shot(["m2_a5"], [v + Vector2(1, 4), 1.0, 20, 9, 10, 36], [v + Vector2(1, 4), 1.0, 5, 8, 8, 36], ["dust", -26, 120], func() -> void:
		_village(v)
		for k in 5: U("col", "sniper" if k == 2 else "militia", v + Vector2(-2.4 + k * 1.7, 5.4 + absf(k - 2) * 0.4), 90))

func f_2z() -> void:
	var v := Vector2(83, 65)
	var both := func() -> void:
		_village(v)
		for k in 4: U("col", "militia", v + Vector2(-3.0 + k * 1.4, 6.0), 100)
	shot(["m2_z1", "m2_z2"], [v + Vector2(0, 5), 1.0, -48, 9, 13, 38], [v + Vector2(1, 5), 1.0, -36, 8, 10, 38], ["dusk", -12, 150], both, {"tick": func(_t: float, dt: float) -> void: smoke(v + Vector2(9, -6), dt)})
	shot(["m2_z3"], [v, 2.0, -30, 16, 22, 40], [Vector2(96, 90), 4.0, -4, 42, 95, 40], ["dusk", -12, 150], both, {"min": 5.0})

# ---------------------------------------------------------------- 3: count the ice

func f_3a() -> void:
	var c := Vector2(96.5, 34)
	var base := func() -> void:
		B("corp", "hq", c)
		B("corp", "server", c + Vector2(-8, 2))
		B("corp", "dish", c + Vector2(6, 6))
		B("corp", "dish", c + Vector2(-6, 7))
		B("corp", "hangar", c + Vector2(9, 0))
		for k in 5: march([U("corp", "drone", c + Vector2(-14 - k * 3.0, 6 + k % 2 * 2), 0)], Vector2(44, -3))
		for k in 6: U("corp", "worker", c + Vector2(-4 + k * 1.7, 6.5), 90)
	shot(["m3_a1"], [c, 3.0, 28, 9, 34, 40], [c, 2.6, 10, 9, 22, 40], ["dark", -28, 40], base)
	shot(["m3_a2"], [Vector2(105, 59), 1.0, 40, 12, 40, 42], [Vector2(105, 59), 1.0, 10, 20, 30, 42], ["ice", -18, 130], func() -> void:
		for k in 3: march([U("corp", "scout", Vector2(92 + k * 3, 68 - k * 2), 0)], Vector2(30, -12)))
	shot(["m3_a3", "m3_a4"], [c + Vector2(0, 4), 7.0, 14, 5, 36, 40], [c + Vector2(0, 4), 7.0, 2, 5, 28, 40], ["dark", -28, 40], func() -> void:
		base.call()
		holo("vance", c + Vector2(0, 2), 5.0, 13.0))
	shot(["m3_a5"], [Vector2(118, 92), 1.6, 215, 8, 20, 40], [Vector2(118, 90), 1.4, 200, 7, 15, 40], ["ice", -14, 40], func() -> void:
		block("ally", "infantry", Vector2(118, 88), 16, 8, Vector2(1.7, 1.7), 270)
		block("ally", "tank", Vector2(118, 94), 3, 3, Vector2(5, 3), 270)
		B("ally", "bunker", Vector2(109, 90))
		B("ally", "bunker", Vector2(127, 90)))

func f_3z() -> void:
	var z := Vector2(105, 60)
	shot(["m3_z1"], [z + Vector2(3, -6), 1.5, 74, 11, 32, 42], [z + Vector2(3, -6), 1.5, 58, 9, 24, 42], ["ice", -10, 250], func() -> void:
		for k in 3: B("corp", "reactor", z + Vector2(-9 + k * 8.0, -8 - (k % 2) * 2.0)), {"tick": func(t_: float, dt: float) -> void:
			sea.position.y = lerpf(-2.6, 0.5, minf(t_ / 7.0, 1.0))
			for k in 3: smoke(z + Vector2(-9 + k * 8.0, -8 - (k % 2) * 2.0), dt, Color(0.9, 0.93, 1.0, 0.4), 2.0)})
	shot(["m3_z2", "m3_z3", "m3_z4"], [z + Vector2(0, -8), 2.0, 20, 7, 20, 40], [z + Vector2(0, -8), 2.4, 2, 6, 12, 40], ["dark", -14, 60], func() -> void:
		B("corp", "dish", z + Vector2(0, -8))
		B("corp", "reactor", z + Vector2(-7, -10))
		B("corp", "reactor", z + Vector2(7, -11)), {"tick": func(_t: float, _dt: float) -> void: sea.position.y = 0.2})

# ---------------------------------------------------------------- 4: the flood

## The old ship with its queue.
func _queue(c: Vector2, n: int, d := Vector2(-1.1, 1.0)) -> void:
	for k in n:
		var p := c + d * (2.6 + k * 0.85) + Vector2(_noise.get_noise_1d(k * 11.0), _noise.get_noise_1d(k * 7.0 + 50.0)) * 1.4
		U("col" if k % 5 != 3 else "ally", "worker", p, rad_to_deg((-d).angle()))

func _crowd(c: Vector2, n: int, w: int, face: float) -> Array:
	var o := []
	for k in n: o.append(U("col", "worker", c + Vector2((k % w - (w - 1) * 0.5) * 1.5 + _noise.get_noise_1d(k * 9.0), (k / w) * 1.6 + _noise.get_noise_1d(k * 5.0 + 70.0)), face))
	return o

func f_4a() -> void:
	var d := Vector2(96, 140)
	shot(["m4_a1"], [d + Vector2(0, 10), 2.0, 4, 9, 34, 44], [d + Vector2(0, 4), 1.6, -4, 8, 28, 44], ["dusk", -9, 188], func() -> void: pass, {"tick": func(t_: float, _dt: float) -> void: sea.position.y = lerpf(-6.6, -3.9, minf(t_ / 7.0, 1.0))})
	shot(["m4_a2"], [Vector2(136, 50), 1.5, 40, 9, 17, 40], [Vector2(133, 50), 1.5, 25, 9, 14, 40], ["dusk", -12, 150], func() -> void:
		march(block("corp", "robot", Vector2(137, 49), 10, 5, Vector2(2.2, 2.2), 180), Vector2(-14, 1))
		march([U("corp", "mech", Vector2(142, 51), 180)], Vector2(-14, 1)))
	var g := Vector2(96, 62)
	shot(["m4_a3"], [g, 1.2, 22, 12, 16, 38], [g, 1.0, 8, 9, 10, 38], ["dusk", -14, 140], func() -> void:
		B("col", "tunnel", g)
		B("col", "turret", g + Vector2(-5, 0))
		B("col", "turret", g + Vector2(5, 0))
		march(_crowd(g + Vector2(0, 5), 10, 2, 270), Vector2(0, -4)))
	shot(["m4_a4"], [g, 6.0, 8, 5, 30, 40], [g, 6.0, -4, 5, 24, 40], ["dusk", -14, 140], func() -> void:
		B("col", "tunnel", g)
		for k in 7: U("col", "militia", g + Vector2(-5 + k * 1.7, 5), 270)
		holo("vance", g + Vector2(0, -3), 1.5, 11.0))
	shot(["m4_a5"], [Vector2(96, 44), 1.5, 160, 8, 16, 40], [Vector2(96, 44), 1.3, 175, 7, 13, 40], ["dusk", -14, 20], func() -> void:
		block("ally", "tank", Vector2(96, 42), 3, 3, Vector2(4.6, 4), 270)
		block("ally", "infantry", Vector2(96, 39.5), 9, 9, Vector2(1.5, 1), 270))
	shot(["m4_a6"], [Vector2(96, 120), 1.0, 160, 16, 26, 40], [Vector2(96, 114), 1.0, 176, 11, 18, 40], ["dusk", -16, 60], func() -> void: march(_crowd(Vector2(96, 114), 48, 4, 270), Vector2(0, -22)), {"tick": func(t_: float, _dt: float) -> void: sea.position.y = lerpf(-6.4, -5.5, minf(t_ / 8.0, 1.0))})

func f_4z() -> void:
	var g := Vector2(96, 62)
	shot(["m4_z1"], [g, 1.5, 24, 9, 18, 40], [g, 1.2, 12, 7, 12, 40], ["dark", -12, 140], func() -> void:
		B("col", "tunnel", g)
		for k in 4: at(0.3 + k * 0.7, func() -> void: bang(g + Vector2(-5 + k * 3.3, 3 + k % 2 * 2), 1.4)), {"min": 4.0, "tick": func(_t: float, dt: float) -> void:
			sea.position.y = 0.1
			smoke(g + Vector2(3, 3), dt)})
	shot(["m4_z2"], [Vector2(96, 45), 1.0, 20, 9, 11, 38], [Vector2(96, 45), 0.9, 8, 7, 8, 38], ["dusk", -10, 150], func() -> void:
		B("col", "tunnel", Vector2(96, 42))
		U("col", "worker", Vector2(96, 44.6), 90)
		U("col", "sniper", Vector2(93.8, 46), 330)
		_crowd(Vector2(103, 41), 8, 4, 180))
	shot(["m4_z3"], [Vector2(96, 40), 1.5, 10, 14, 24, 40], [Vector2(96, 44), 3.0, -6, 24, 60, 40], ["dusk", -10, 150], func() -> void:
		_crowd(Vector2(96, 38), 80, 10, 270), {"min": 6.0, "tick": func(_t: float, _dt: float) -> void: sea.position.y = -1.6})

# ---------------------------------------------------------------- 5: the button

func f_5a() -> void:
	var c := Vector2(96, 96)
	var fort := func() -> void:
		for p: Vector2 in [Vector2(96, 78), Vector2(114, 97), Vector2(78, 97)]: B("corp", "reactor", p)
		B("corp", "dish", Vector2(90, 104))
		B("corp", "server", Vector2(103, 104))
		for k in 8: U("corp", "robot", Vector2(89 + k * 2, 110), 90)
		U("corp", "mech", Vector2(92, 113), 90)
		U("corp", "mech", Vector2(100, 113), 90)
	shot(["m5_a1"], [c, 5.0, 40, 10, 70, 40], [c, 5.0, 14, 8, 40, 40], ["dark", -14, 60], fort)
	shot(["m5_a2"], [c, 9.0, 14, 5, 44, 40], [c, 9.0, 2, 5, 34, 40], ["dark", -14, 60], func() -> void:
		fort.call()
		holo("vance", c + Vector2(0, 4), 5.0, 14.0))
	shot(["m5_a3"], [Vector2(97, 43), 1.4, 328, 8, 15, 40], [Vector2(97, 43), 1.2, 316, 8, 13, 40], ["dusk", -12, 160], func() -> void:
		block("col", "militia", Vector2(92.5, 42), 10, 5, Vector2(1.5, 1.6), 80)
		block("ally", "infantry", Vector2(102, 42), 10, 5, Vector2(1.5, 1.6), 80)
		s.ents.values().map(func(e: Ent) -> void: e.owner = P.col)
		U("col", "buggy", Vector2(97.3, 42), 80))
	shot(["m5_a4"], [c, 9.0, 2, 5, 40, 40], [c, 9.0, -8, 5, 36, 40], ["dark", -14, 60], func() -> void:
		fort.call()
		holo("iris", c + Vector2(0, 4), 5.0, 14.0, Color(0.7, 0.9, 1.0)), {"choice": true})

func f_5col() -> void:
	shot(["m5_x1"], [Vector2(96, 72), 6.0, 20, 6, 50, 42], [Vector2(96, 72), 5.0, 4, 6, 40, 42], ["dusk", -8, 190], func() -> void: march(_crowd(Vector2(90, 74), 12, 4, 0), Vector2(16, 0)))
	var l := Vector2(110.5, 95)
	shot(["m5_x2", "m5_x3", "m5_x4"], [l, 1.0, 144, 10, 13, 40], [l, 1.0, 130, 8, 9.5, 40], ["ad", -7, 268], func() -> void:
		sea.position.y = -0.32
		U("col", "worker", l + Vector2(1.0, -0.7), 180)
		U("col", "sniper", l + Vector2(1.2, 1.0), 180), {"min": 9.0})

func f_5ally() -> void:
	var c := Vector2(96, 134)
	shot(["m5_y1"], [c, 2.0, 40, 22, 40, 40], [c, 1.5, 20, 16, 28, 40], ["day", -30, 60], func() -> void:
		for y in 3:
			for x in 5: B("ally", "dome" if (x + y) % 2 == 0 else "barracks", c + Vector2(-16 + x * 8, -10 + y * 8))
		march(block("ally", "infantry", c + Vector2(-14, 2), 12, 6, Vector2(1.4, 1.4), 0), Vector2(26, 0)))
	shot(["m5_y2", "m5_y3", "m5_y4", "m5_y5"], [c + Vector2(0, 8), 1.0, 20, 9, 11, 38], [c + Vector2(0, 8), 1.0, 4, 8, 8, 38], ["dusk", -10, 150], func() -> void:
		B("ally", "dome", c + Vector2(-5, 0))
		B("ally", "barracks", c + Vector2(4, 0))
		U("ally", "infantry", c + Vector2(-1.0, 8), 0)
		U("col", "sniper", c + Vector2(1.0, 8), 180)
		for e: Ent in s.ents.values(): e.owner = P.ally)

func f_5corp() -> void:
	var c := Vector2(96, 72)
	shot(["m5_w1"], [c, 6.0, 24, 6, 54, 42], [c, 5.0, 6, 6, 42, 42], ["ad", -7, 200], func() -> void:
		for k in 5: march([U("corp", "drone", c + Vector2(-20 - k * 3, k % 3 * 2), 0)], Vector2(50, 0)), {"tick": func(t_: float, _dt: float) -> void: sea.position.y = lerpf(-1.8, 0.6, minf(t_ / 8.0, 1.0))})
	shot(["m5_w2", "m5_w3", "m5_w4"], [c, 7.0, 6, 5, 34, 40], [c, 7.0, -6, 5, 26, 40], ["ad", -7, 200], func() -> void:
		sea.position.y = 0.6
		holo("iris", c, 5.5, 12.0, Color(0.16, 0.38, 0.75)), {"min": 8.0})
