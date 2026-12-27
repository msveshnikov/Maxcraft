class_name World extends Node3D
## Draws what PlayerView shows: units (one MultiMesh per type), buildings, bars, marks, shots, smoke.
## Reads the simulation, never changes it.

const MAX_PUFF := 640
const TURRET_AIM := 0.72                      # the barrels of the turret model look that much aside
## The body of every unit for the shader: mid: axis (x, z), gun: from the hands to the muzzle, r: how thick, kick and rock: recoil
const BODY := {
	"corp_robot": {"swing": 0.5, "mid": Vector2(0.1, -0.05), "a": Vector3(-0.6, 1.15, -0.05), "b": Vector3(-0.93, 0.93, 0.38), "r": 0.24, "kick": 0.22, "rock": 0.07, "crouch": 0.07},
	"corp_exo": {"swing": 0.6, "mid": Vector2(0.0, -0.25), "a": Vector3(0.05, 1.18, 0.02), "b": Vector3(0.36, 1.0, 0.59), "r": 0.17, "kick": 0.1, "rock": 0.03, "crouch": 0.12},
	"corp_worker": {"swing": 0.0, "drone": 1.0},
	"col_worker": {"swing": 0.5, "mid": Vector2(0.0, -0.3), "a": Vector3(0.0, 1.1, 0.0), "b": Vector3(0.0, 0.35, 0.74), "r": 0.24, "kick": 0.05, "rock": 0.02, "crouch": 0.0, "drill": 1.0},
	"col_militia": {"swing": 0.62, "mid": Vector2(0.0, -0.2), "a": Vector3(-0.02, 1.12, 0.03), "b": Vector3(0.25, 0.85, 0.44), "r": 0.14, "kick": 0.09, "rock": 0.03, "crouch": 0.12},
	"col_sniper": {"swing": 0.4, "mid": Vector2(-0.1, -0.2), "a": Vector3(-0.02, 1.27, 0.1), "b": Vector3(0.68, 0.8, 0.5), "r": 0.13, "kick": 0.2, "rock": 0.08, "crouch": 0.2},
	"col_buggy": {"swing": 0.0, "wheels": Vector4(0.57, 0.42, 1.02, -0.97), "a": Vector3(0.0, 1.6, -0.1), "b": Vector3(0.0, 1.62, 0.6), "r": 0.13, "kick": 0.12, "rock": 0.03, "crouch": 0.0},
	"ally_worker": {"swing": 0.5, "mid": Vector2(0.0, -0.25), "a": Vector3(0.36, 0.84, -0.2), "b": Vector3(0.22, 0.8, 0.62), "r": 0.14, "kick": 0.05, "rock": 0.02, "crouch": 0.0, "drill": 1.0},
	"ally_infantry": {"swing": 0.55, "mid": Vector2(0.0, -0.2), "a": Vector3(0.0, 1.14, 0.12), "b": Vector3(0.42, 0.91, 0.45), "r": 0.15, "kick": 0.09, "rock": 0.03, "crouch": 0.12},
	"ally_scientist": {"swing": 0.45, "a": Vector3(-0.15, 1.16, 0.1), "b": Vector3(-0.15, 1.16, 0.42), "r": 0.14, "kick": 0.03, "rock": 0.01, "crouch": 0.04},
	"ally_apc": {"swing": 0.0, "wheels": Vector4(0.5, 0.31, 0.82, -0.93), "axle": -0.33, "a": Vector3(0.0, 1.47, 0.1), "b": Vector3(0.0, 1.47, 1.0), "r": 0.1, "kick": 0.1, "rock": 0.02, "crouch": 0.0, "roll": true},
	"ally_tank": {"swing": 0.0, "a": Vector3(0.0, 1.18, 0.55), "b": Vector3(0.0, 1.18, 1.98), "r": 0.17, "kick": 0.35, "rock": 0.1, "crouch": 0.0, "roll": true, "pair": 0.14},
	"ally_artillery": {"swing": 0.0, "a": Vector3(0.0, 1.25, -0.1), "b": Vector3(0.0, 1.6, 1.68), "r": 0.2, "kick": 0.45, "rock": 0.12, "crouch": 0.0, "roll": true, "fixed": true},
	"ally_lander": {"swing": 0.0, "fly": 0.6, "a": Vector3(0.0, 0.27, 1.0), "b": Vector3(0.0, 0.27, 1.6), "r": 0.1, "kick": 0.1, "rock": 0.02, "crouch": 0.0, "roll": true},
	"ally_interceptor": {"swing": 0.0, "fly": 1.0, "a": Vector3(0.0, 0.3, -0.2), "b": Vector3(0.0, 0.3, 0.25), "r": 0.05, "kick": 0.0, "rock": 0.03, "crouch": 0.0, "roll": true, "pair": 0.8},
	"corp_scout": {"swing": 0.0, "fly": 1.0, "roll": true},
	"corp_drone": {"swing": 0.0, "fly": 0.8, "a": Vector3(0.0, 0.7, -0.1), "b": Vector3(0.0, 0.7, 0.72), "r": 0.16, "kick": 0.06, "rock": 0.04, "crouch": 0.0, "roll": true, "pair": 0.57},
	"corp_mech": {"swing": 0.42, "mid": Vector2(0.0, -0.3), "a": Vector3(0.0, 2.85, 0.0), "b": Vector3(0.0, 2.85, 1.57), "r": 0.38, "kick": 0.2, "rock": 0.05, "crouch": 0.03, "pair": 1.2},
	"col_miner": {"swing": 0.5, "mid": Vector2(0.0, 0.1)},
	"col_harvester": {"swing": 0.0, "a": Vector3(0.0, 0.6, 0.9), "b": Vector3(0.0, 0.5, 1.85), "r": 0.6, "kick": 0.0, "rock": 0.02, "crouch": 0.0, "roll": true, "drill": 1.0},
	"col_glider": {"swing": 0.0, "fly": 1.3, "roll": true},
}
## Pale models are drawn darker; SANDY: the sand of the model takes the colour of our ground
const BRIGHT := {"corp_scout": 0.9, "corp_drone": 0.9, "corp_mech": 0.88, "corp_reactor": 0.95, "corp_hangar": 0.9, "corp_server": 0.9, "corp_mechyard": 0.86, "corp_dish": 0.88, "corp_beacon": 0.9,
	"col_harvester": 1.05, "col_glider": 0.95}
const SANDY := ["col_mine", "col_gliderpad", "col_hall", "col_turret"]
## Armed buildings: what is above y turns; m: the muzzles; aim: where the barrels of the model look
const HEAD := {
	"corp_turret": {"y": 0.92, "aim": TURRET_AIM, "m": [Vector3(-0.75, 1.65, 0.57), Vector3(-0.5, 1.62, 0.85)]},
	"ally_turret": {"y": 0.89, "aim": 0.0, "m": [Vector3(-0.41, 1.78, 1.55), Vector3(0.35, 1.78, 1.55)]},
	"col_turret": {"y": 0.35, "aim": 0.0, "m": [Vector3(0.0, 0.87, 0.92), Vector3(0.15, 0.82, 0.92)]},
	"ally_bunker": {"y": 99.0, "aim": 0.0, "m": [Vector3(-0.32, 0.54, 1.15), Vector3(0.36, 0.54, 1.15)]},
}
## What flies out: n bolts, gap seconds apart, speed cells a second, spread in cells, w and long: size of a bolt, back: how fast the recoil ends
const GUN := {
	"col_militia": {"n": 3, "gap": 0.075, "speed": 26.0, "c": Color(1.0, 0.66, 0.24), "w": 0.11, "long": 1.3, "spread": 0.22, "flash": 0.7, "shell": true, "back": 16.0},
	"col_buggy": {"n": 3, "gap": 0.07, "speed": 30.0, "c": Color(1.0, 0.6, 0.2), "w": 0.13, "long": 1.5, "spread": 0.3, "flash": 0.85, "shell": true, "back": 16.0},
	"col_sniper": {"n": 1, "gap": 0.0, "speed": 60.0, "c": Color(1.0, 0.8, 0.45), "w": 0.11, "long": 2.6, "spread": 0.0, "flash": 0.9, "shell": true, "trail": 0.55, "back": 4.0},
	"corp_robot": {"n": 2, "gap": 0.16, "speed": 19.0, "c": Color(0.25, 0.68, 1.0), "w": 0.32, "long": 1.1, "spread": 0.15, "flash": 1.1, "ball": 0.8, "back": 7.0},
	"corp_exo": {"n": 3, "gap": 0.08, "speed": 28.0, "c": Color(0.35, 0.95, 1.0), "w": 0.14, "long": 1.2, "spread": 0.15, "flash": 0.7, "back": 14.0},
	"corp_turret": {"n": 2, "gap": 0.12, "speed": 28.0, "c": Color(0.3, 0.75, 1.0), "w": 0.28, "long": 1.5, "spread": 0.12, "flash": 0.9, "ball": 0.6, "back": 9.0},
	"ally_infantry": {"n": 3, "gap": 0.08, "speed": 28.0, "c": Color(1.0, 0.86, 0.35), "w": 0.11, "long": 1.3, "spread": 0.2, "flash": 0.65, "shell": true, "back": 15.0},
	"ally_apc": {"n": 4, "gap": 0.06, "speed": 30.0, "c": Color(1.0, 0.86, 0.35), "w": 0.12, "long": 1.4, "spread": 0.3, "flash": 0.8, "shell": true, "back": 16.0},
	"ally_tank": {"n": 2, "gap": 0.12, "speed": 34.0, "c": Color(1.0, 0.7, 0.25), "w": 0.3, "long": 1.3, "spread": 0.2, "flash": 1.9, "trail": 0.3, "back": 4.0, "blast": 0.9},
	"ally_artillery": {"n": 1, "gap": 0.0, "speed": 13.0, "c": Color(1.0, 0.62, 0.2), "w": 0.36, "long": 1.0, "spread": 0.3, "flash": 2.2, "ball": 0.7, "back": 2.5, "arc": 0.32, "blast": 1.8},
	"ally_lander": {"n": 4, "gap": 0.07, "speed": 30.0, "c": Color(1.0, 0.8, 0.3), "w": 0.13, "long": 1.5, "spread": 0.35, "flash": 0.9, "back": 14.0},
	"ally_interceptor": {"n": 2, "gap": 0.14, "speed": 15.0, "c": Color(1.0, 0.45, 0.2), "w": 0.2, "long": 0.8, "spread": 0.1, "flash": 0.9, "trail": 0.45, "back": 6.0, "blast": 0.7},
	"ally_turret": {"n": 2, "gap": 0.12, "speed": 32.0, "c": Color(1.0, 0.75, 0.28), "w": 0.24, "long": 1.4, "spread": 0.15, "flash": 1.1, "shell": true, "back": 8.0},
	"ally_bunker": {"n": 4, "gap": 0.07, "speed": 28.0, "c": Color(1.0, 0.86, 0.35), "w": 0.11, "long": 1.3, "spread": 0.25, "flash": 0.7, "back": 12.0},
	"corp_drone": {"n": 2, "gap": 0.1, "speed": 26.0, "c": Color(0.3, 0.85, 1.0), "w": 0.18, "long": 1.2, "spread": 0.15, "flash": 0.8, "back": 12.0},
	"corp_mech": {"n": 8, "gap": 0.055, "speed": 32.0, "c": Color(0.35, 0.8, 1.0), "w": 0.2, "long": 1.6, "spread": 0.45, "flash": 1.1, "shell": true, "back": 14.0},
	"col_turret": {"n": 4, "gap": 0.07, "speed": 28.0, "c": Color(1.0, 0.62, 0.22), "w": 0.14, "long": 1.4, "spread": 0.25, "flash": 0.9, "shell": true, "back": 12.0},
	"col_glider": {"n": 1, "gap": 0.0, "speed": 8.0, "c": Color(0.5, 0.3, 0.2), "w": 0.2, "long": 0.35, "spread": 0.2, "flash": 0.0, "back": 8.0, "blast": 1.3, "drop": true},
}
const TINT_OWN := Color(0.35, 1.0, 0.45)
const TINT_FOE := Color(1.0, 0.27, 0.2)
const TINT_FOE2 := Color(0.86, 0.42, 1.0)             # the second enemy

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
	var head := 0.0
	var rec := 0.0                          # recoil, 1 right after a shot
	var aim := 0.0                          # 1: stands and points the gun
	var work := 0.0
	var p := Vector2.ZERO                   # where it is drawn now
	var f := 0.0

class Bolt extends RefCounted:
	var who := 0                            # the shooter
	var type := ""
	var i := 0
	var wait := 0.0
	var a := Vector3.INF                    # INF: still in the barrel
	var b := Vector3.ZERO
	var t := 0.0
	var life := 0.1
	var hit := 0                            # id of the target, 0: this one goes past

class Fallen extends RefCounted:             # a unit that has just been killed
	var type := ""
	var p := Vector2.ZERO
	var f := 0.0
	var t := 0.0
	var seed_ := 0.0
	var side := 1.0
	var phase := 0.0

class Puff extends RefCounted:
	var p := Vector3.ZERO
	var v := Vector3.ZERO
	var t := 0.0
	var life := 1.0
	var s0 := 0.3
	var s1 := 1.0
	var c := Color.WHITE
	var kind := 0.0                         # as in the shader: 0 smoke, 1 light, 2 star, 3 ring
	var g := 0.0                            # falls
	var spin := 0.0

var view: PlayerView
var cine := false                             # the trailer is filmed: no bars, rings and marks
var max_puff := 2400 if App.args.has("trailer") else MAX_PUFF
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
var _bolts: Array[Bolt] = []
var _trails: Array = []                      # [from, to, age, life, color, width]
var _glows: Array = []                       # light of a shot on the ground: [pos, age, color, radius]
var _fallen: Array[Fallen] = []
var _ruins: Array = []                       # buildings that fall apart: [node, material, age, size, y]
var _muzzle := {}                            # unit type -> the end of the barrel when it aims, model space
var _rate := {}                              # unit type -> radians of the walk in one cell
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
		var wheels: bool = type == "col_buggy" or BODY[type].has("roll")
		var hover: bool = d.has("hover")
		mat.set_shader_parameter("hip", d.model_h * 0.47)
		mat.set_shader_parameter("bounce", 0.0 if wheels or hover else 0.05)
		_body(type, mat, d.model_h * 0.47)
		mat.set_shader_parameter("bright", BRIGHT.get(type, 1.35 if d.faction == "col" else 1.0 if d.faction == "ally" else 1.08))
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
	marks = _multi(q, _shader("mark"), 460, false)
	var quad := QuadMesh.new()
	bars = _multi(quad, _shader("bar", 20), 260, false)
	tracers = _multi(quad, _shader("tracer", 6), 400, false)
	puffs = _multi(quad, _shader("puff", 8), max_puff, false)

func _body(type: String, mat: ShaderMaterial, hip: float) -> void:
	var o: Dictionary = BODY[type]
	for k: Array in [["swing", "swing"], ["mid", "mid"], ["a", "gun_a"], ["b", "gun_b"], ["r", "gun_r"], ["kick", "kick"], ["rock", "rock"], ["crouch", "crouch"], ["wheels", "wheels"], ["axle", "axle"], ["drone", "drone"], ["drill", "drill"], ["fly", "fly"], ["pair", "pair"]]:
		if o.has(k[0]):
			mat.set_shader_parameter(k[1], o[k[0]])
	_rate[type] = 1.0 / o.wheels.y if o.has("wheels") else TAU / (4.0 * maxf(o.swing, 0.4) * hip)
	if not o.has("a") or o.has("drill"):
		return
	if o.has("fixed") or absf(o.a.x - o.b.x) + absf(o.a.y - o.b.y) < 0.01:      # the gun of the model looks forward already
		_muzzle[type] = o.b
		return
	# the gun of the model points down and aside: the angles that put it level and forward, and where its end is then
	var d: Vector3 = o.b - o.a
	var flat := Vector2(d.x, d.z).length()
	var yaw := -atan2(d.x, d.z)
	mat.set_shader_parameter("yaw", yaw)
	mat.set_shader_parameter("pitch", -atan2(d.y, flat))
	var mid: Vector2 = o.get("mid", Vector2.ZERO)
	var m: Vector3 = o.a + Vector3(d.x, 0, d.z) / flat * d.length() - Vector3(mid.x, 0, mid.y)
	m = m.rotated(Vector3.UP, yaw) + Vector3(mid.x, 0, mid.y)
	m.y -= o.crouch * hip
	_muzzle[type] = m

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
	mi.custom_aabb = AABB(Vector3(-10, -10, -10), Vector3(220, 60, 220))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mm

# ---------------------------------------------------------------- one tick of the simulation

func on_tick(events: Array[Dictionary]) -> void:
	for e in events:
		if e.e == "die" and looks.has(e.id) and _sees(e):
			_fall(e, looks[e.id])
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
			if looks[id].node != null and not looks[id].node.has_meta("ruin"):
				looks[id].node.queue_free()
			looks.erase(id)
	_remember()
	for i in ground.fields.size():
		var r := view._s.res[i]
		var full: float = view._s.map.resources[i].amount
		var k := 0.45 + 0.55 * clampf(r.amount / full, 0.0, 1.0) if r.amount > Sim.DRY else 0.3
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
			var up_b: float = t.def.model_h * (0.5 if t.is_unit else 0.35) if t != null else 0.8
			var dir: Vector2 = (e.to - e.from).normalized()
			var to: Vector3 = ground.at(e.to - dir * (0.2 if t == null or t.is_unit else t.radius * 0.8), up_b)
			if t != null and t.def.has("hover"):
				to.y = _fly_y(t.pos) + up_b
			var la: Look = looks.get(e.a)
			if la != null and not Defs.units.has(e.type):
				la.turn = atan2(dir.x, dir.y) + float(HEAD.get(e.type, HEAD.ally_turret).aim)
			if not GUN.has(e.type):                            # a drill in the hands
				for i in 4:
					_spark(to, Color(1.0, 0.8, 0.4))
				return
			var g: Dictionary = GUN[e.type]
			for i: int in g.n:
				if _bolts.size() > 300:
					return
				var x := Bolt.new()
				x.who = e.a
				x.type = e.type
				x.i = i
				x.wait = i * float(g.gap)
				x.b = to + Vector3(randf_range(-1, 1), randf_range(-0.7, 0.7), randf_range(-1, 1)) * float(g.spread) * (1.0 if t == null or t.is_unit else 3.0)
				x.hit = e.t
				_bolts.append(x)
		"die":
			if not _sees(e):
				return
			var d := Defs.of(e.type)
			var p: Vector3 = ground.at(e.pos, d.model_h * 0.4 + float(d.get("hover", 0.0)))
			var big: float = d.get("size", 1.2)
			var human: bool = d.get("tags", []).has("infantry")
			if human:                                          # the body falls by itself, only some dust here
				for i in 5:
					puff(p, Vector3(randf_range(-1, 1), randf_range(0.2, 0.8), randf_range(-1, 1)), randf_range(0.4, 0.8), 0.25, 0.8, Color(0.55, 0.28, 0.18, 0.45), false)
				return
			puff(p, Vector3.ZERO, 0.28, big * 2.0, big * 0.8, Color(1.0, 0.75, 0.35), true)
			puff(p, Vector3.ZERO, 0.4, big * 0.5, big * 2.4, Color(1.0, 0.6, 0.3, 0.7), false, 3.0)
			_glows.append([e.pos, 0.0, Color(1.0, 0.55, 0.2), big * 2.6])
			for i in 10 + int(big * 5):
				var v := Vector3(randf_range(-1, 1), randf_range(0.3, 1.4), randf_range(-1, 1)) * (0.8 + big * 0.45)
				puff(p + v * 0.15, v, randf_range(0.6, 1.4), 0.3 * big, 0.9 * big, Color(0.3, 0.17, 0.13, 0.6), false)
			for i in 8 + int(big * 4):
				puff(p, Vector3(randf_range(-1, 1), randf_range(0.9, 2.2), randf_range(-1, 1)) * (2.0 + big), randf_range(0.5, 1.0), 0.3, 0.05, Color(1.0, 0.6, 0.2), true, -1.0, 9.0)
		"land":
			if _visible_now(e):
				for i in 22:
					var v := Vector2.from_angle(TAU * i / 22.0)
					puff(ground.at(e.pos + v * e.size * 0.4, 0.2), Vector3(v.x, 0.25, v.y) * randf_range(2, 4), randf_range(0.7, 1.3), 0.6, 2.0, Color(0.72, 0.36, 0.22, 0.6), false)
		"dig":
			if _sees(e):
				var o := Vector2.from_angle(randf() * TAU) * randf_range(0.3, 1.4)
				puff(ground.at(e.pos + o, 0.3), Vector3(o.x, 1.6, o.y), 0.8, 0.3, 0.9, Color(0.66, 0.33, 0.2, 0.7), false)
		"boom":
			if _sees(e): _blast(ground.at(e.pos, 0.3), 2.0, Color(1.0, 0.6, 0.25))
		"heal":
			if _sees(e):
				_trails.append([ground.at(e.from, 1.1), ground.at(e.pos, 1.0), 0.0, 0.5, Color(0.35, 1.0, 0.8), 0.05])
				for i in 2:
					puff(ground.at(e.pos + Vector2(randf_range(-0.3, 0.3), randf_range(-0.3, 0.3)), 0.8), Vector3(0, 1.0, 0), 0.7, 0.16, 0.05, Color(0.4, 1.0, 0.7), true, 2.0)
		"studied":
			if e.owner == view.pid:
				ping(e.pos, Color(0.35, 1.0, 0.95), 0)
				ping(e.pos, Color(0.35, 1.0, 0.95), 3)
		"board", "unload", "mine":
			if _sees(e):
				for i in 5:
					puff(ground.at(e.pos, 0.3), Vector3(randf_range(-1, 1), 0.6, randf_range(-1, 1)), 0.6, 0.25, 0.8, Color(0.7, 0.4, 0.26, 0.45), false)
		"learned":
			if e.owner == view.pid:
				for i in 14:
					var v := Vector2.from_angle(TAU * i / 14.0)
					puff(ground.at(e.pos + v * 1.4, 0.6), Vector3(0, 2.2, 0), 0.9, 0.2, 0.05, Color(0.5, 0.95, 1.0), true, 2.0)
		"tunnel":
			if _sees(e):
				for i in 4:
					puff(ground.at(e.pos, 0.3), Vector3(randf_range(-1, 1), 0.8, randf_range(-1, 1)), 0.7, 0.3, 1.0, Color(0.66, 0.36, 0.22, 0.6), false)

## An explosion that hurts all around.
func _blast(p: Vector3, r: float, c: Color) -> void:
	puff(p, Vector3.ZERO, 0.22, r * 1.5, r * 0.6, Color(1.0, 0.85, 0.5), true)
	puff(p, Vector3.ZERO, 0.35, r * 0.4, r * 1.7, Color(c, 0.8), false, 3.0)
	_glows.append([Vector2(p.x, p.z), 0.0, c, r * 2.0])
	for i in int(5 + r * 4):
		puff(p, Vector3(randf_range(-1, 1), randf_range(0.6, 1.8), randf_range(-1, 1)) * (1.0 + r), randf_range(0.3, 0.7), 0.22, 0.05, c, true, -1.0, 9.0)
		if i % 2 == 0:
			puff(p, Vector3(randf_range(-1, 1), randf_range(0.3, 1.2), randf_range(-1, 1)) * r, randf_range(0.6, 1.1), 0.3 * r, 0.8 * r, Color(0.34, 0.19, 0.14, 0.55), false)

func tint(owner: int) -> Color:
	if owner == view.pid and not view.all:
		return TINT_OWN
	if view.all:
		return [Color(0.4, 0.8, 1.0), Color(0.5, 1.0, 0.4), Color(1.0, 0.65, 0.25)][["corp", "ally", "col"].find(view._s.players[owner].faction)]
	return TINT_FOE if (owner - view.pid + 3) % 3 == 1 or view._s.players[3 - owner - view.pid].faction == "" else TINT_FOE2

func _fly_y(p: Vector2) -> float:                            # the ground under a flying thing, without the edges of the rocks
	return maxf(maxf(ground.h(p + Vector2(1.6, 0)), ground.h(p - Vector2(1.6, 0))), maxf(ground.h(p + Vector2(0, 1.6)), ground.h(p - Vector2(0, 1.6))))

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
	mat.set_shader_parameter("bright", BRIGHT.get(type, 1.12 if d.faction == "col" else 1.0 if d.faction == "ally" else 1.08))
	if type in SANDY:
		mat.set_shader_parameter("earth", Vector3(0.9, 0.7, 0.58))
	if mesh != null:
		mat.set_shader_parameter("tex", Terrain.model_tex(mesh))
	else:
		var b := BoxMesh.new()
		b.size = Vector3(d.size, d.model_h, d.size) * 0.9
		mesh = b
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = mat
	if HEAD.has(type):
		mat.set_shader_parameter("head_y", HEAD[type].y)
		mat.set_shader_parameter("head", HEAD[type].aim)
		mat.set_shader_parameter("aim0", HEAD[type].aim)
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
	l.turn = HEAD[e.type].aim if HEAD.has(e.type) else 0.0
	l.head = l.turn

# ---------------------------------------------------------------- one frame

func puff(p: Vector3, v: Vector3, life: float, s0: float, s1: float, c: Color, light: bool, kind := -1.0, g := 0.0) -> void:
	if _p.size() >= max_puff or (quality == 0 and not light and _p.size() > 120):
		return
	var x := Puff.new()
	x.p = p
	x.v = v
	x.life = life
	x.s0 = s0
	x.s1 = s1
	x.c = c
	x.kind = kind if kind >= 0.0 else (1.0 if light else 0.0)
	x.g = g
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
			var was := l.phase
			l.phase += step * dt * float(_rate[e.type])
			var f := lerp_angle(l.fa, l.fb, k)
			l.p = p
			l.f = f
			_acts(e, l, step, dt)
			if e.type in ["corp_robot", "corp_mech"] and int(was / PI) != int(l.phase / PI) and quality > 0:      # heavy steps
				puff(ground.at(p + Vector2.from_angle(f + PI / 2) * (0.35 if int(l.phase / PI) % 2 else -0.35), 0.1), Vector3(0, 0.3, 0), 0.5, 0.25, 0.75, Color(0.72, 0.37, 0.24, 0.4), false)
			var lift: float = e.def.get("hover", 0.0)
			if lift > 0.0:
				lift += sin(_time * 2.4 + id) * 0.09
				if e.air():                                        # slides over the rocks
					var want := _fly_y(p)
					l.y = want if l.y == 0.0 else lerpf(l.y, want, minf(dt * 3.5, 1.0))
					lift += l.y - ground.h(p)
					if quality > 0 and l.moving > 0.5 and randf() < dt * 6.0 and e.type != "col_glider":
						puff(ground.at(p - Vector2.from_angle(f) * 0.6, lift + 0.3), Vector3.ZERO, 0.4, 0.25, 0.05, Color(0.5, 0.8, 1.0) if e.def.faction == "corp" else Color(1.0, 0.7, 0.35), true)
			var mm: MultiMesh = types[e.type]
			if n[e.type] < mm.instance_count:
				mm.set_instance_transform(n[e.type], Transform3D(Basis(Vector3.UP, PI / 2 - f), ground.at(p, lift)))
				mm.set_instance_custom_data(n[e.type], Color(l.phase, l.moving, l.flash, l.rec))
				mm.set_instance_color(n[e.type], Color(l.aim, l.work, fmod(id * 0.137, 1.0), 0.0))
				n[e.type] += 1
			if e.carry > 0 and nm < 340:                       # what it carries
				var back := p - Vector2.from_angle(f) * 0.15
				puffless_mark(nm, back, 0.24, Color(1.0, 0.55, 0.2, 0.95) if e.ckind == "iron" else Color(0.6, 0.85, 1.0, 0.95), 2.0, 0.0, lift + e.def.model_h * 1.05)
				nm += 1
			if e.type in ["col_buggy", "ally_apc", "ally_tank", "ally_artillery", "col_harvester"] and l.moving > 0.6 and randf() < dt * 9.0:
				puff(ground.at(p - Vector2.from_angle(f) * 1.1, 0.15), Vector3(0, 0.5, 0), 0.8, 0.3, 1.1, Color(0.75, 0.38, 0.24, 0.35), false)
			if sel and nm < 340:
				puffless_mark(nm, p, e.radius + 0.35, Color(tint(e.owner), 0.95), 0.0, 0.16, 0.08)
				nm += 1
			elif not own and nm < 340 and not cine:
				puffless_mark(nm, p, e.radius + 0.25, Color(tint(e.owner), 0.5), 0.0, 0.14, 0.07)
				nm += 1
			if own and not cine and e.cold and nm < 340 and int(_time * 2.0 + id) % 3 == 0:      # freezes
				puffless_mark(nm, p, 0.3, Color(0.6, 0.88, 1.0, 0.8), 3.0, 0.22, lift + e.def.model_h + 0.15)
				nm += 1
			if (sel or e.hp < e.max_hp) and nb < 250 and not cine:
				_bar(nb, ground.at(p, lift + e.def.model_h + 0.35), e.hp / e.max_hp, 0.9 + e.radius * 0.7, own)
				nb += 1
		else:
			_draw_building(e, l, dt)
			if (sel or not own) and not cine:
				puffless_mark(nm, p, e.radius + 0.25, Color(tint(e.owner), 0.95 if sel else 0.5), 1.0, 0.05, 0.1)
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
			if own and sel and e.rally_on and nm < 340:
				puffless_mark(nm, e.rally, 0.5, Color(0.4, 1.0, 0.6, 0.9), 3.0, 0.25, 0.1)
				nm += 1
	for m in view.mines():
		if nm < 380:
			var mc := tint(m.owner)
			puffless_mark(nm, m.pos, 0.42, Color(0.10, 0.07, 0.06, 0.95), 2.0, 0.0, 0.1)
			puffless_mark(nm + 1, m.pos, 0.34, Color(mc, 0.55 + 0.45 * sin(_time * 5.0 + m.pos.x)), 0.0, 0.3, 0.12)
			nm += 2
	for d in view.drops():                                       # troops from the orbit
		var left: float = d.t - view.time()
		if nm < 380:
			puffless_mark(nm, d.pos, 2.4 + 0.3 * sin(_time * 8.0), Color(0.45, 0.85, 1.0, 0.95), 0.0, 0.1, 0.14)
			puffless_mark(nm + 1, d.pos, 1.2, Color(0.45, 0.85, 1.0, 0.8), 3.0, 0.14, 0.14)
			nm += 2
		if left < 1.4 and randf() < dt * 50.0:
			var q: Vector2 = d.pos + Vector2(randf_range(-1.6, 1.6), randf_range(-1.6, 1.6))
			puff(ground.at(q, left * 24.0), Vector3(0, -14, 0), 0.4, 1.0, 0.4, Color(0.5, 0.8, 1.0), true)
	_draw_fallen(n, dt)
	for t in types:
		types[t].visible_instance_count = n[t]
	for g in _glows:
		g[1] += dt
		var a: float = 1.0 - g[1] / 0.16
		if a > 0.0 and nm < 440:
			puffless_mark(nm, g[0], g[3], Color(g[2], 0.5 * a), 2.0, 0.0, 0.12)
			nm += 1
	_glows = _glows.filter(func(g: Array) -> bool: return g[1] < 0.16)
	for q in _pings:
		q[1] += dt
		var a: float = 1.0 - q[1] / 0.6
		if a > 0.0 and nm < 400:
			puffless_mark(nm, q[0], 0.35 + 0.7 * a, Color(q[2], a), float(q[3]), 0.2, 0.12)
			nm += 1
	_pings = _pings.filter(func(q: Array) -> bool: return q[1] < 0.6)
	if place_cell != Vector2.INF:
		for h in hints:
			if nm < 400:
				puffless_mark(nm, h, 1.9 + 0.15 * sin(_time * 5.0), Color(1.0, 0.7, 0.2, 0.9), 0.0, 0.12, 0.14)
				nm += 1
		puffless_mark(nm, place_cell, place_size * 0.5, Color(0.4, 1.0, 0.5, 1.0) if place_ok else Color(1.0, 0.3, 0.2, 1.0), 1.0, 0.08, 0.14)
		nm += 1
	marks.visible_instance_count = nm
	bars.visible_instance_count = 0 if cine else nb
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
				return minf(e.qt / float(Defs.of(e.queue[0]).time), 1.0)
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
		l.head = lerp_angle(l.head, l.turn, minf(dt * 12.0, 1.0))
		l.rec = maxf(l.rec - dt * 9.0, 0.0)
		l.mat.set_shader_parameter("head", l.head)
		l.mat.set_shader_parameter("kick", l.rec * 0.22)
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
	if not cine and int(_time * 2.0 + e.id) % 2 == 0 and _pings.size() < 20 and randf() < 0.12:
		ping(e.pos, Color(0.45, 0.85, 1.0), 1)

func _effects(dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	var i := _draw_bolts(cam, dt)
	for s in _trails:
		s[2] += dt
		var k: float = s[2] / s[3]
		if k < 1.0 and i < tracers.instance_count:
			_streak(i, cam, s[0], s[1], s[5] * (1.0 + k), Color(s[4], 0.55 * (1.0 - k) * (1.0 - k)), 1.0)
			i += 1
	_trails = _trails.filter(func(s: Array) -> bool: return s[2] < s[3])
	tracers.visible_instance_count = i
	_draw_ruins(dt)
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
		p.v.y -= p.g * dt
		p.v *= 1.0 - minf(dt * (1.2 if p.kind > 0.5 else 1.8), 0.9)
		var k := p.t / p.life
		puffs.set_instance_transform(i, Transform3D(Basis.IDENTITY, p.p))
		puffs.set_instance_color(i, Color(p.c, p.c.a * (1.0 - k) * minf(k * 8.0 + (1.0 if p.kind > 0.5 else 0.2), 1.0)))
		puffs.set_instance_custom_data(i, Color(lerpf(p.s0, p.s1, sqrt(k)), p.kind, p.spin, 0))
		i += 1
		j += 1
	puffs.visible_instance_count = i

# ---------------------------------------------------------------- shots, work and death

## What the body does now: points the gun, works, takes the recoil.
func _acts(e: Ent, l: Look, step: float, dt: float) -> void:
	var gun: Dictionary = GUN.get(e.type, {})
	l.rec = maxf(l.rec - dt * float(gun.get("back", 8.0)), 0.0)
	var fights: bool = not gun.is_empty() and (e.foe != 0 or view.time() - e.shot_at < float(e.def.cooldown) + 0.5)
	l.aim = move_toward(l.aim, 1.0 if fights and step < 0.8 else 0.0, dt * (9.0 if fights else 3.5))
	var digs: bool = e.worker() and step < 0.8 and (e.ord == Ent.MINE and e.mstate == 1 or e.ord == Ent.BUILD or view.time() - e.shot_at < 1.0)
	l.work = move_toward(l.work, 1.0 if digs else 0.0, dt * 5.0)
	if l.work > 0.8:
		l.smoke -= dt
		if l.smoke <= 0.0:
			l.smoke = randf_range(0.10, 0.3) if quality > 0 else 0.6
			var p := ground.at(l.p + Vector2.from_angle(l.f) * 0.75, 0.35)
			var ice: bool = e.ord == Ent.MINE and e.ckind == "ice"
			if randf() < 0.6:
				_spark(p, Color(0.7, 0.92, 1.0) if ice else Color(1.0, 0.72, 0.3))
			else:
				puff(p, Vector3(randf_range(-0.4, 0.4), 0.7, randf_range(-0.4, 0.4)), 0.7, 0.18, 0.6, Color(0.8, 0.9, 1.0, 0.4) if ice else Color(0.7, 0.36, 0.23, 0.45), false)

func _spark(p: Vector3, c: Color) -> void:
	if _p.size() < 460:
		puff(p, Vector3(randf_range(-1, 1), randf_range(0.5, 1.6), randf_range(-1, 1)) * 2.2, randf_range(0.18, 0.4), 0.13, 0.04, c, true, -1.0, 9.0)

func _barrel(x: Bolt) -> Vector3:
	var l: Look = looks.get(x.who)
	if l == null:
		return Vector3.INF
	if l.node != null:                                         # the turret fires from its two barrels in turn
		var hd: Dictionary = HEAD[x.type]
		return l.node.position + (hd.m[x.i % 2] as Vector3).rotated(Vector3.UP, l.head if hd.y < 9.0 else l.turn)
	var lift: float = Defs.units[x.type].get("hover", 0.0)
	var mz: Vector3 = _muzzle.get(x.type, Vector3(0, 0.2, 0))
	mz.x += float(BODY[x.type].get("pair", 0.0)) * (1.0 if x.i % 2 == 0 else -1.0)
	return Vector3(l.p.x, (l.y if lift > 1.0 else ground.h(l.p)) + lift, l.p.y) + mz.rotated(Vector3.UP, PI / 2 - l.f)

func _streak(i: int, cam: Camera3D, a: Vector3, b: Vector3, w: float, c: Color, even: float) -> void:
	var y := b - a
	var x := y.cross(cam.global_position - a).normalized() * w * 2.0
	tracers.set_instance_transform(i, Transform3D(Basis(x, y, x.cross(y).normalized()), (a + b) * 0.5))
	tracers.set_instance_color(i, c)
	tracers.set_instance_custom_data(i, Color(even, 0, 0, 0))

func _draw_bolts(cam: Camera3D, dt: float) -> int:
	var n := 0
	var k := 0
	while k < _bolts.size():
		var x := _bolts[k]
		var g: Dictionary = GUN[x.type]
		var c: Color = g.c
		x.wait -= dt
		if x.wait > 0.0:
			k += 1
			continue
		var dead := false
		if x.a == Vector3.INF:                                  # leaves the barrel
			x.a = _barrel(x)
			if x.a == Vector3.INF:
				dead = true
			else:
				var l: Look = looks[x.who]
				l.rec = 1.0
				x.life = maxf(x.a.distance_to(x.b) / float(g.speed), 0.03)
				var out := (x.b - x.a).normalized()
				if g.has("drop"):
					x.life = 0.75
				else:
					puff(x.a + out * 0.12, Vector3.ZERO, 0.07, g.flash, float(g.flash) * 0.7, c.lightened(0.25), true, 2.0)
					_glows.append([Vector2(x.a.x, x.a.z), 0.0, c, float(g.flash) * 2.2])
				if g.has("shell") and quality > 0 and _p.size() < 420:
					var side := out.cross(Vector3.UP)
					puff(x.a - out * 0.45, side * randf_range(0.8, 1.6) + Vector3(0, 1.8, 0), 0.45, 0.075, 0.075, Color(1.0, 0.8, 0.35), false, -1.0, 9.0)
				if g.has("trail"):
					_trails.append([x.a, x.b, 0.0, g.trail, Color(0.95, 0.85, 0.7), 0.045])
					puff(x.a + out * 0.3, out * 1.2, 0.5, 0.2, 0.8, Color(0.85, 0.75, 0.68, 0.4), false)
		else:
			x.t += dt
			dead = x.t >= x.life
			if dead:
				_impact(x, g, c)
		if dead:
			_bolts[k] = _bolts[_bolts.size() - 1]
			_bolts.pop_back()
			continue
		if n < tracers.instance_count - 1:
			var dir := (x.b - x.a).normalized()
			var kt := clampf(x.t / x.life, 0.0, 1.0)
			var head := x.a.lerp(x.b, kt) + dir * 0.15
			if g.has("arc"):                                       # a shell flies over the hills
				head.y += sin(kt * PI) * x.a.distance_to(x.b) * float(g.arc)
				dir = (dir + Vector3(0, cos(kt * PI) * PI * float(g.arc), 0)).normalized()
			elif g.has("drop"):
				head.y = lerpf(x.a.y, x.b.y, kt * kt)
				dir = Vector3.DOWN
			var tail := head - dir * minf(float(g.long), x.t * float(g.speed) + 0.3)
			_streak(n, cam, tail, head, g.w, Color(c, 1.0), 0.0)
			n += 1
			if g.has("ball"):                                    # a round charge with a halo
				var o := dir * float(g.ball) * 0.5
				_streak(n, cam, head - dir * 0.2 - o, head - dir * 0.2 + o, float(g.ball) * 0.5, Color(c, 0.9), 2.0)
				n += 1
		k += 1
	return n

func _impact(x: Bolt, g: Dictionary, c: Color) -> void:
	var l: Look = looks.get(x.hit)
	if l != null:
		l.flash = 0.3 if cine else 1.0
	puff(x.b, Vector3.ZERO, 0.12, float(g.flash) * 0.9, float(g.flash) * 0.4, c.lightened(0.3), true)
	if g.has("blast"):
		_blast(x.b, g.blast, c if not g.has("drop") else Color(1.0, 0.6, 0.25))
	if g.has("ball"):
		puff(x.b, Vector3.ZERO, 0.22, 0.2, 0.85, Color(c, 0.8), false, 3.0)
	for i in (3 if _p.size() < 260 else 1) + (3 if g.has("trail") else 0):
		_spark(x.b, c.lightened(0.35))
	if randf() < 0.35 and quality > 0:
		puff(x.b, Vector3(randf_range(-0.3, 0.3), 0.6, randf_range(-0.3, 0.3)), 0.6, 0.2, 0.7, Color(0.5, 0.3, 0.24, 0.4), false)

func _fall(e: Dictionary, l: Look) -> void:
	if l.node != null:
		l.node.set_meta("ruin", true)
		_ruins.append([l.node, l.mat, 0.0, float(Defs.buildings[e.type].size), l.node.position.y])
		return
	var x := Fallen.new()
	x.type = e.type
	x.p = l.p if l.p != Vector2.ZERO else l.b
	x.f = l.f if l.p != Vector2.ZERO else l.fb
	x.seed_ = fmod(e.id * 0.137, 1.0)
	x.side = 1.0 if randf() < 0.5 else -1.0
	x.phase = l.phase
	_fallen.append(x)
	if _fallen.size() > 40:
		_fallen.pop_front()

func _draw_fallen(n: Dictionary, dt: float) -> void:
	for x in _fallen:
		x.t += dt
		var mm: MultiMesh = types[x.type]
		if n[x.type] >= mm.instance_count:
			continue
		var d: Dictionary = Defs.units[x.type]
		var human: bool = d.tags.has("infantry")
		var k := clampf(x.t / (0.45 if human else 0.6), 0.0, 1.0)
		var y := 0.0
		var turn := Basis.IDENTITY
		if x.type in ["col_buggy", "ally_apc"]:                               # thrown up and onto its side
			turn = Basis(Vector3.BACK, x.side * 1.75 * k)
			y = sin(k * PI) * 1.3 + 0.75 * k
		elif d.has("hover"):
			turn = Basis(Vector3.BACK, x.side * 0.6 * k) * Basis(Vector3.UP, k * 3.0)
			y = float(d.hover) * (1.0 - k * k) - 0.15 * k
		elif BODY[x.type].has("roll"):                          # heavy: sinks and leans
			turn = Basis(Vector3.BACK, x.side * 0.16 * k) * Basis(Vector3.RIGHT, 0.1 * k)
			y = -0.2 * k
		else:
			turn = Basis(Vector3.UP, x.side * 0.5 * k) * Basis(Vector3.RIGHT, -1.45 * k * k)
			y = 0.18 * k * d.model_h * 0.6
		y -= maxf(x.t - 3.2, 0.0) * 0.7                         # goes into the dust
		var dark := clampf(x.t * 2.0, 0.0, 0.25 if human else 0.9)
		mm.set_instance_transform(n[x.type], Transform3D(Basis(Vector3.UP, PI / 2 - x.f) * turn, ground.at(x.p, y)))
		mm.set_instance_custom_data(n[x.type], Color(x.phase, 0, 0, 0))
		mm.set_instance_color(n[x.type], Color(0, 0, x.seed_, dark))
		n[x.type] += 1
		if not human and x.t < 2.6 and randf() < dt * 9.0:
			puff(ground.at(x.p + Vector2(randf_range(-0.3, 0.3), randf_range(-0.3, 0.3)), 0.6), Vector3(0.2, 1.4, 0), 1.3, 0.25, 1.0, Color(0.1, 0.07, 0.07, 0.5), false)
			puff(ground.at(x.p, 0.5), Vector3(0, 1.0, 0), 0.35, 0.5, 0.15, Color(1.0, 0.5, 0.15), true)
	_fallen = _fallen.filter(func(x: Fallen) -> bool: return x.t < 5.2)

func _draw_ruins(dt: float) -> void:
	for x in _ruins:
		x[2] += dt
		var k: float = x[2] / 1.5
		var node: MeshInstance3D = x[0]
		if k >= 1.0:
			node.queue_free()
			continue
		node.position.y = x[4] - k * k * 3.4
		node.rotation = Vector3(0.10 * k, 0, -0.16 * k) + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * 0.012
		x[1].set_shader_parameter("dark", 1.0 - 0.75 * minf(k * 3.0, 1.0))
		if randf() < dt * 26.0:
			var p := node.position * Vector3(1, 0, 1) + Vector3(randf_range(-0.5, 0.5) * x[3], x[4] + randf_range(0.3, 1.6), randf_range(-0.5, 0.5) * x[3])
			puff(p, Vector3.ZERO, 0.25, 1.4, 0.5, Color(1.0, 0.65, 0.25), true)
			puff(p, Vector3(randf_range(-0.6, 0.6), 1.8, randf_range(-0.6, 0.6)), 1.2, 0.6, 2.0, Color(0.22, 0.13, 0.11, 0.6), false)
	_ruins = _ruins.filter(func(x: Array) -> bool: return x[2] < 1.5)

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
