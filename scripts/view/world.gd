class_name World extends Node3D
## Draws what PlayerView shows: units (one MultiMesh per type), buildings, bars, marks, shots, smoke.
## Reads the simulation, never changes it.

const MAX_PUFF := 420
const TINT_OWN := Color(0.35, 1.0, 0.45)
const TINT_FOE := Color(1.0, 0.27, 0.2)

class Look extends RefCounted:              # how one thing is drawn, between two ticks
	var a := Vector2.ZERO
	var b := Vector2.ZERO
	var fa := 0.0
	var fb := 0.0
	var phase := 0.0
	var moving := 0.0
	var flash := 0.0
	var node: MeshInstance3D
	var mat: ShaderMaterial
	var y := 0.0
	var smoke := 0.0
	var turn := 0.0

class Puff extends RefCounted:
	var p := Vector3.ZERO
	var v := Vector3.ZERO
	var t := 0.0
	var life := 1.0
	var s0 := 0.3
	var s1 := 1.0
	var c := Color.WHITE
	var light := false
	var spin := 0.0

var view: PlayerView
var ground: Terrain
var looks := {}
var types := {}                               # unit type -> MultiMesh
var selected := {}                            # id -> true, set by Battle
var ghosts := {}                              # id -> node of a remembered building
var marks: MultiMesh
var bars: MultiMesh
var tracers: MultiMesh
var puffs: MultiMesh
var _p: Array[Puff] = []
var _shots: Array = []                       # [from, to, age, life, color, width]
var _pings: Array = []                       # [pos, age, color, kind]
var _mats := {}
var _time := 0.0
var quality := 2
var place_ghost: MeshInstance3D
var place_mat: ShaderMaterial
var place_cell := Vector2.INF
var place_size := 0.0
var place_ok := false
var hints: Array[Vector2] = []             # places to show while building (warm points)

func setup(v: PlayerView, t: Terrain) -> void:
	view = v
	ground = t
	for type: String in Defs.units:
		var mesh := Terrain.model_mesh(type)
		var mat := ShaderMaterial.new()
		mat.shader = load("res://shaders/unit.gdshader")
		var d: Dictionary = Defs.units[type]
		var wheels: bool = type == "col_buggy"
		var hover: bool = d.has("hover")
		mat.set_shader_parameter("hip", d.model_h * 0.47)
		mat.set_shader_parameter("swing", 0.0 if wheels or hover else 0.6)
		mat.set_shader_parameter("bounce", 0.05 if wheels else (0.0 if hover else 0.07))
		mat.set_shader_parameter("bright", 1.35 if d.faction == "col" else 1.08)
		if mesh != null:
			mat.set_shader_parameter("tex", Terrain.model_tex(mesh))
		else:
			var c := CapsuleMesh.new()
			c.radius = d.radius
			c.height = d.model_h
			mesh = c
		types[type] = _multi(mesh, mat, 160, true)
	var q := PlaneMesh.new()
	q.size = Vector2(2, 2)
	marks = _multi(q, _shader("mark"), 260, false)
	var quad := QuadMesh.new()
	bars = _multi(quad, _shader("bar", 20), 260, false)
	tracers = _multi(quad, _shader("tracer", 6), 120, false)
	puffs = _multi(quad, _shader("puff", 8), MAX_PUFF, false)

func _shader(name: String, prio := 0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % name)
	m.render_priority = prio
	return m

func _multi(mesh: Mesh, mat: Material, n: int, shadow: bool) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = n
	mm.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.custom_aabb = AABB(Vector3(-10, -10, -10), Vector3(150, 40, 150))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mm

# ---------------------------------------------------------------- one tick of the simulation

func on_tick(events: Array[Dictionary]) -> void:
	for e: Ent in view.shown():
		var l: Look = looks.get(e.id)
		if l == null:
			l = Look.new()
			l.b = e.pos
			l.fb = e.face
			l.phase = e.id * 1.7
			looks[e.id] = l
			if not e.is_unit:
				_make_building(e, l)
		l.a = l.b
		l.fa = l.fb
		l.b = e.pos
		l.fb = e.face
		if l.a.distance_squared_to(l.b) > 9.0:            # came out of a tunnel
			l.a = l.b
	for id: int in looks.keys():
		var e := view.ent(id)
		if e == null:
			if looks[id].node != null:
				looks[id].node.queue_free()
			looks.erase(id)
	_remember()
	for i in ground.fields.size():
		var r := view._s.res[i]
		var full: float = view._s.map.resources[i].amount
		var k := 0.45 + 0.55 * clampf(r.amount / full, 0.0, 1.0)
		ground.fields[i].visible = r.amount > 0
		ground.fields[i].scale = Vector3.ONE * k
	for e in events:
		_event(e)

func _sees(e: Dictionary) -> bool:
	return e.get("owner", -1) == view.pid or e.get("seen", 0) & view.bit != 0

func _event(e: Dictionary) -> void:
	match e.e:
		"shot":
			if not _sees(e):
				return
			var d := Defs.of(e.type)
			var t := view.ent(e.t)
			var up_a: float = d.model_h * (0.62 if Defs.units.has(e.type) else 0.8)
			var up_b: float = t.def.model_h * (0.5 if t.is_unit else 0.35) if t != null else 0.8
			var dir: Vector2 = (e.to - e.from).normalized()
			var from: Vector3 = ground.at(e.from + dir * 0.7, up_a)
			var to: Vector3 = ground.at(e.to - dir * (0.2 if t == null or t.is_unit else t.radius * 0.8), up_b)
			var corp: bool = d.faction == "corp"
			var c := Color(0.35, 0.85, 1.0) if corp else Color(1.0, 0.62, 0.22)
			var sniper: bool = e.type == "col_sniper"
			_shots.append([from, to, 0.0, 0.28 if sniper else 0.13, c, 0.07 if sniper else (0.13 if corp else 0.07)])
			puff(from, Vector3.ZERO, 0.09, 0.55, 0.3, c, true)
			puff(to, Vector3.ZERO, 0.14, 0.5, 0.2, c.lightened(0.3), true)
			var l: Look = looks.get(e.t)
			if l != null:
				l.flash = 1.0
			var la: Look = looks.get(e.a)
			if la != null and not Defs.units.has(e.type):
				la.turn = PI / 2 - dir.angle()
		"die":
			if not _sees(e):
				return
			var d := Defs.of(e.type)
			var p: Vector3 = ground.at(e.pos, d.model_h * 0.4)
			var big: float = d.get("size", 1.2)
			puff(p, Vector3.ZERO, 0.25, big * 1.6, big * 0.6, Color(1.0, 0.75, 0.35), true)
			var human: bool = d.get("tags", []).has("infantry")
			for i in (6 if human else 10 + int(big * 5)):
				var v := Vector3(randf_range(-1, 1), randf_range(0.3, 1.4), randf_range(-1, 1)) * (0.8 + big * 0.45)
				puff(p + v * 0.15, v, randf_range(0.6, 1.4), 0.3 * big, 0.9 * big, Color(0.3, 0.17, 0.13, 0.6), false)
			if not human:
				for i in 6 + int(big * 3):
					puff(p, Vector3(randf_range(-1, 1), randf_range(0.8, 2.0), randf_range(-1, 1)) * (1.5 + big), randf_range(0.3, 0.7), 0.35, 0.05, Color(1.0, 0.6, 0.2), true)
		"land":
			if _visible_now(e):
				for i in 22:
					var v := Vector2.from_angle(TAU * i / 22.0)
					puff(ground.at(e.pos + v * e.size * 0.4, 0.2), Vector3(v.x, 0.25, v.y) * randf_range(2, 4), randf_range(0.7, 1.3), 0.6, 2.0, Color(0.72, 0.36, 0.22, 0.6), false)
		"dig":
			if _sees(e):
				var o := Vector2.from_angle(randf() * TAU) * randf_range(0.3, 1.4)
				puff(ground.at(e.pos + o, 0.3), Vector3(o.x, 1.6, o.y), 0.8, 0.3, 0.9, Color(0.66, 0.33, 0.2, 0.7), false)
		"tunnel":
			if _sees(e):
				for i in 4:
					puff(ground.at(e.pos, 0.3), Vector3(randf_range(-1, 1), 0.8, randf_range(-1, 1)), 0.7, 0.3, 1.0, Color(0.66, 0.36, 0.22, 0.6), false)

func _visible_now(e: Dictionary) -> bool:
	return e.owner == view.pid or view.sees(e.pos)

## Buildings of the enemy seen before stay as dark shadows of themselves.
func _remember() -> void:
	var mem := view.memory()
	for id: int in mem:
		var now: bool = looks.has(id)
		if not ghosts.has(id):
			var m: Dictionary = mem[id]
			var x := _building_node(m.type)
			x[0].position = ground.at(m.pos)
			x[1].set_shader_parameter("dark", 0.42)
			ghosts[id] = x[0]
		ghosts[id].visible = not now
	for id: int in ghosts.keys():
		if not mem.has(id):
			ghosts[id].queue_free()
			ghosts.erase(id)

func _building_node(type: String) -> Array:
	var d: Dictionary = Defs.buildings[type]
	var mesh := Terrain.model_mesh(type)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/building.gdshader")
	mat.set_shader_parameter("bright", 1.12 if d.faction == "col" else 1.08)
	if mesh != null:
		mat.set_shader_parameter("tex", Terrain.model_tex(mesh))
	else:
		var b := BoxMesh.new()
		b.size = Vector3(d.size, d.model_h, d.size) * 0.9
		mesh = b
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = mat
	add_child(n)
	return [n, mat]

func _make_building(e: Ent, l: Look) -> void:
	var x := _building_node(e.type)
	l.node = x[0]
	l.mat = x[1]
	# stands on the lowest corner, so that nothing hangs in the air
	var low := INF
	for c in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2.ZERO]:
		low = minf(low, ground.h(e.pos + c * e.radius * 0.8))
	l.y = lerpf(low, ground.h(e.pos), 0.5)
	l.node.position = Vector3(e.pos.x, l.y, e.pos.y)

# ---------------------------------------------------------------- one frame

func puff(p: Vector3, v: Vector3, life: float, s0: float, s1: float, c: Color, light: bool) -> void:
	if _p.size() >= MAX_PUFF or (quality == 0 and not light and _p.size() > 120):
		return
	var x := Puff.new()
	x.p = p
	x.v = v
	x.life = life
	x.s0 = s0
	x.s1 = s1
	x.c = c
	x.light = light
	x.spin = randf() * TAU
	_p.append(x)

func ping(p: Vector2, c: Color, kind := 0) -> void:
	_pings.append([p, 0.0, c, kind])

func frame(k: float, dt: float) -> void:
	_time += dt
	ground.tick(dt)
	var n := {}
	for t in types:
		n[t] = 0
	var nm := 0
	var nb := 0
	for id: int in looks:
		var e := view.ent(id)
		if e == null:
			continue
		var l: Look = looks[id]
		l.flash = maxf(l.flash - dt * 7.0, 0.0)
		var own: bool = e.owner == view.pid
		var p := l.a.lerp(l.b, k)
		var sel: bool = selected.has(id)
		if e.is_unit:
			if e.inside:
				continue
			var step := l.a.distance_to(l.b) * 10.0
			l.moving = move_toward(l.moving, clampf(step / 2.0, 0.0, 1.0), dt * 6.0)
			l.phase += step * dt * (3.2 if not e.has_tag("worker") or own else 3.2)
			var f := lerp_angle(l.fa, l.fb, k)
			var lift: float = e.def.get("hover", 0.0)
			if lift > 0.0:
				lift += sin(_time * 2.4 + id) * 0.09
			var mm: MultiMesh = types[e.type]
			if n[e.type] < mm.instance_count:
				mm.set_instance_transform(n[e.type], Transform3D(Basis(Vector3.UP, PI / 2 - f), ground.at(p, lift)))
				mm.set_instance_custom_data(n[e.type], Color(l.phase, l.moving, l.flash, 0))
				n[e.type] += 1
			if e.carry > 0 and nm < 250:                       # what it carries
				var back := p - Vector2.from_angle(f) * 0.15
				puffless_mark(nm, back, 0.24, Color(1.0, 0.55, 0.2, 0.95) if e.ckind == "iron" else Color(0.6, 0.85, 1.0, 0.95), 2.0, 0.0, lift + e.def.model_h * 1.05)
				nm += 1
			if e.type == "col_buggy" and l.moving > 0.6 and randf() < dt * 9.0:
				puff(ground.at(p - Vector2.from_angle(f) * 1.1, 0.15), Vector3(0, 0.5, 0), 0.8, 0.3, 1.1, Color(0.75, 0.38, 0.24, 0.35), false)
			if sel and nm < 250:
				puffless_mark(nm, p, e.radius + 0.35, Color(TINT_OWN, 0.95) if own else Color(TINT_FOE, 0.95), 0.0, 0.16, 0.08)
				nm += 1
			elif not own and nm < 250:
				puffless_mark(nm, p, e.radius + 0.25, Color(TINT_FOE, 0.5), 0.0, 0.14, 0.07)
				nm += 1
			if (sel or e.hp < e.max_hp) and nb < 250:
				_bar(nb, ground.at(p, lift + e.def.model_h + 0.35), e.hp / e.max_hp, 0.9 + e.radius * 0.7, own)
				nb += 1
		else:
			_draw_building(e, l, dt)
			if sel or not own:
				puffless_mark(nm, p, e.radius + 0.25, Color(TINT_OWN if own else TINT_FOE, 0.95 if sel else 0.5), 1.0, 0.05, 0.1)
				nm += 1
			var top: float = l.y + e.def.model_h + 0.6
			if e.state == Ent.READY or e.state == Ent.DEPLOY:
				if sel or e.hp < e.max_hp:
					_bar(nb, Vector3(p.x, top, p.y), e.hp / e.max_hp, e.radius * 1.5, own)
					nb += 1
			if own and nb < 250:
				var pr := progress(e)
				if pr >= 0.0:
					_bar(nb, Vector3(p.x, top - 0.4, p.y), pr, e.radius * 1.5, own, true)
					nb += 1
			if own and sel and e.rally_on and nm < 250:
				puffless_mark(nm, e.rally, 0.5, Color(0.4, 1.0, 0.6, 0.9), 3.0, 0.25, 0.1)
				nm += 1
	for t in types:
		types[t].visible_instance_count = n[t]
	for q in _pings:
		q[1] += dt
		var a: float = 1.0 - q[1] / 0.6
		if a > 0.0 and nm < 255:
			puffless_mark(nm, q[0], 0.35 + 0.7 * a, Color(q[2], a), float(q[3]), 0.2, 0.12)
			nm += 1
	_pings = _pings.filter(func(q: Array) -> bool: return q[1] < 0.6)
	if place_cell != Vector2.INF:
		for h in hints:
			if nm < 255:
				puffless_mark(nm, h, 1.9 + 0.15 * sin(_time * 5.0), Color(1.0, 0.7, 0.2, 0.9), 0.0, 0.12, 0.14)
				nm += 1
		puffless_mark(nm, place_cell, place_size * 0.5, Color(0.4, 1.0, 0.5, 1.0) if place_ok else Color(1.0, 0.3, 0.2, 1.0), 1.0, 0.08, 0.14)
		nm += 1
	marks.visible_instance_count = nm
	bars.visible_instance_count = nb
	_effects(dt)

func puffless_mark(i: int, p: Vector2, r: float, c: Color, kind: float, thick: float, up: float) -> void:
	marks.set_instance_transform(i, Transform3D(_tilt(p).scaled_local(Vector3(r, 1, r)), ground.at(p, up)))
	marks.set_instance_color(i, c)
	marks.set_instance_custom_data(i, Color(kind, thick, 0, 0))

func _tilt(p: Vector2) -> Basis:
	var n := Vector3(ground.h(p - Vector2(0.5, 0)) - ground.h(p + Vector2(0.5, 0)), 1.0, ground.h(p - Vector2(0, 0.5)) - ground.h(p + Vector2(0, 0.5))).normalized()
	var x := Vector3.RIGHT.slide(n).normalized()
	return Basis(x, n, x.cross(n))

func _bar(i: int, p: Vector3, share: float, w: float, own: bool, work := false) -> void:
	bars.set_instance_transform(i, Transform3D(Basis.IDENTITY, p))
	var c := Color(0.35, 0.7, 1.0) if work else (Color(0.95, 0.25, 0.18) if not own else (Color(0.3, 0.9, 0.35) if share > 0.5 else (Color(0.98, 0.8, 0.2) if share > 0.25 else Color(1.0, 0.45, 0.15))))
	bars.set_instance_color(i, c)
	bars.set_instance_custom_data(i, Color(clampf(share, 0, 1), w, 0, 0))

static func progress(e: Ent) -> float:
	match e.state:
		Ent.DROP: return 1.0 - e.t / float(e.def.time)
		Ent.DEPLOY: return 1.0 - e.t / float(Defs.rules.drop.deploy_seconds)
		Ent.DIG, Ent.PLAN: return e.t / float(e.def.time)
		Ent.READY:
			if not e.queue.is_empty():
				return e.qt / float(Defs.units[e.queue[0]].time)
	return -1.0

func _draw_building(e: Ent, l: Look, dt: float) -> void:
	var n := l.node
	l.mat.set_shader_parameter("flash", l.flash)
	var y := 0.0
	var s := Vector3.ONE
	var tint := Color(1, 1, 1, 0)
	match e.state:
		Ent.DROP:                                        # falls in the last two seconds with the engines on
			var left := e.t
			n.visible = left < 2.2
			y = 34.0 * pow(left / 2.2, 1.6)
			s = Vector3(0.75, 0.75, 0.75)
			if n.visible:
				for i in 2:
					puff(Vector3(e.pos.x + randf_range(-0.5, 0.5), l.y + y, e.pos.y + randf_range(-0.5, 0.5)), Vector3(0, -5, 0), 0.35, 1.2, 0.4, Color(0.5, 0.8, 1.0), true)
			puffless_target(e, dt)
		Ent.DEPLOY:
			n.visible = true
			var k := 1.0 - e.t / float(Defs.rules.drop.deploy_seconds)
			s = Vector3(0.75 + 0.25 * k, 0.75 + 0.25 * k, 0.75 + 0.25 * k)
		Ent.PLAN:
			n.visible = true
			s = Vector3(1, 0.12, 1)
			tint = Color(0.5, 1.0, 0.6, 0.75)
		Ent.DIG:
			n.visible = true
			var k: float = e.t / float(e.def.time)
			y = -(1.0 - k) * e.def.model_h * 0.85
		Ent.READY:
			n.visible = true
			if e.owner == view.pid and view.low_energy() and (e.armed() or e.def.has("makes")):
				tint = Color(0.45, 0.35, 0.35, 0.45)
	if e.armed() and e.state == Ent.READY:
		n.rotation.y = lerp_angle(n.rotation.y, l.turn, minf(dt * 8.0, 1.0))
	l.mat.set_shader_parameter("tint", tint)
	n.position.y = l.y + y
	n.scale = s
	if e.ready():
		l.smoke -= dt
		if l.smoke <= 0.0 and (e.type == "col_borehole" or e.hp < e.max_hp * 0.5):
			l.smoke = 0.22 if quality > 0 else 0.5
			var hurt: bool = e.hp < e.max_hp * 0.5
			puff(Vector3(e.pos.x + randf_range(-0.2, 0.2) + (0.6 if not hurt else 0.0), l.y + e.def.model_h * (0.85 if not hurt else 0.6), e.pos.y), Vector3(0.35, 1.3, 0.1), 2.0, 0.35, 1.5,
				Color(0.12, 0.09, 0.09, 0.5) if hurt else Color(0.85, 0.8, 0.78, 0.35), false)

func puffless_target(e: Ent, _dt: float) -> void:
	if int(_time * 2.0 + e.id) % 2 == 0 and _pings.size() < 20 and randf() < 0.12:
		ping(e.pos, Color(0.45, 0.85, 1.0), 1)

func _effects(dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	var i := 0
	for s in _shots:
		s[2] += dt
		var k: float = s[2] / s[3]
		if k >= 1.0 or i >= tracers.instance_count:
			continue
		var a: Vector3 = s[0].lerp(s[1], clampf(k * 1.5 - 0.5, 0, 1) if s[3] < 0.2 else 0.0)
		var b: Vector3 = s[0].lerp(s[1], clampf(k * 2.5 + 0.3, 0, 1))
		var y := b - a
		if y.length() < 0.05:
			continue
		var x := y.cross(cam.global_position - a).normalized() * float(s[5]) * 2.2
		tracers.set_instance_transform(i, Transform3D(Basis(x, y, x.cross(y).normalized()), (a + b) * 0.5))
		tracers.set_instance_color(i, Color(s[4], 1.0 - k * 0.7))
		i += 1
	tracers.visible_instance_count = i
	_shots = _shots.filter(func(s: Array) -> bool: return s[2] < s[3])
	i = 0
	var j := 0
	while j < _p.size():
		var p := _p[j]
		p.t += dt
		if p.t >= p.life:
			_p[j] = _p[_p.size() - 1]
			_p.pop_back()
			continue
		p.p += p.v * dt
		p.v *= 1.0 - minf(dt * (1.2 if p.light else 1.8), 0.9)
		var k := p.t / p.life
		puffs.set_instance_transform(i, Transform3D(Basis.IDENTITY, p.p))
		puffs.set_instance_color(i, Color(p.c, p.c.a * (1.0 - k) * minf(k * 8.0 + (1.0 if p.light else 0.2), 1.0)))
		puffs.set_instance_custom_data(i, Color(lerpf(p.s0, p.s1, sqrt(k)), 1.0 if p.light else 0.0, p.spin, 0))
		i += 1
		j += 1
	puffs.visible_instance_count = i

# ---------------------------------------------------------------- the shadow of a building to be placed

func show_place(type: String) -> void:
	hide_place()
	var mesh := Terrain.model_mesh(type)
	if mesh == null:
		mesh = BoxMesh.new()
	place_mat = _shader("ghost", 2)
	place_mat.set_shader_parameter("tex", Terrain.model_tex(mesh) if not mesh is BoxMesh else null)
	place_ghost = MeshInstance3D.new()
	place_ghost.mesh = mesh
	place_ghost.material_override = place_mat
	place_ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(place_ghost)
	place_size = Defs.buildings[type].size

func move_place(c: Vector2, ok: bool) -> void:
	place_cell = c
	place_ok = ok
	place_ghost.position = ground.at(c, 0.05)
	place_mat.set_shader_parameter("tint", Color(0.45, 1.0, 0.55, 0.62) if ok else Color(1.0, 0.3, 0.22, 0.55))

func hide_place() -> void:
	if place_ghost != null:
		place_ghost.queue_free()
		place_ghost = null
	place_cell = Vector2.INF
	hints = []
