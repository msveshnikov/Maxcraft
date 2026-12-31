class_name Mission extends Node
## One mission of the campaign over an ordinary match: sets the stage, gives the goals, lets the heroes speak, decides who has won.
## Everything that must live through a saved game is in st, only plain data.

var n := 1
var route := "col"
var cfg: Dictionary
var b: Battle
var sim: Sim
var me := 0
var foe := 1                                     # the side of the enemy
var st := {"once": {}, "goals": [], "marks": {}, "free": [], "squads": [], "names": {}}
var talk: Talk
var goals: Goals
var why := ""                                    # it was lost because of
var _rings := {}
var _on := {}                                    # what rides on units
var _water: MeshInstance3D

# ---------------------------------------------------------------- the beginning

## Every campaign has its missions in a file of its own.
static func make(battle: Battle, n_: int, route_: String) -> Mission:
	var c := Story.camp(n_)
	var m: Mission = Mission.new() if c == 1 else load("res://scripts/story/mission%d.gd" % c).new()
	return m._take(battle, n_, route_)

static func begin(battle: Battle, n_: int, route_: String, seed_ := 0) -> void:
	var m := make(battle, n_, route_)
	var slots := []
	for s: String in m.cfg.slots:
		slots.append({"faction": Story.side(n_, route_) if s == "me" else s, "bot": m.cfg.get("bot", "") if s != "me" and s != "" else ""})
	m.me = m.cfg.slots.find("me")
	battle.me = m.me
	battle.story = m
	m.hold(Sim.new().setup(m.cfg.map, slots, seed_ if seed_ != 0 else int(Time.get_unix_time_from_system() * 1000.0)))
	for i in slots.size():                             # sides without a bot have only what the mission gives them
		if i != m.me and slots[i].bot == "" or i == m.me and m.cfg.get("nobase", false):
			for e: Ent in m.sim.ents.values():
				if e.owner == i: m.remove(e)
	m.sim.players[m.me].iron = float(m.cfg.iron)
	m.sim.players[m.me].ice = float(m.cfg.ice)
	m.call("_stage%d" % n_)
	if m.cfg.has("start"): m.spawn(m.me, m.cfg.start, m.start_of(m.me) + (Vector2(96, 96) - m.start_of(m.me)).normalized() * 11.0)      # those who are here from the beginning
	for a: Array in m.cfg.get("walls", []): m.gift(m.put(m.me, a[0], v2(a[1])))
	m.sim._energy()
	m.sim._rehash()
	for i in 3: m.sim._see(i)
	battle._open(m.sim)

static func wake(battle: Battle, d: Dictionary) -> Mission:
	var m := make(battle, d.n, d.route)
	m.st = d.st.duplicate(true)
	m.me = battle.me
	return m

func _take(battle: Battle, n_: int, route_: String) -> Mission:
	b = battle
	n = n_
	route = route_
	cfg = Story.mission(n)
	return self

func save() -> Dictionary: return {"n": n, "route": route, "st": st.duplicate(true)}

func hold(s: Sim) -> void:
	sim = s
	sim.scripted = true
	for i in 3:
		if i != me and sim.players[i].faction != "": foe = i
	for i: int in st.free:
		if sim.ents.has(i): _no_energy(sim.ents[i])
	for i: int in st.get("mods", {}):
		if sim.ents.has(i): _mod(sim.ents[i], st.mods[i])

## The battle is on the screen: the windows and the marks.
func join() -> void:
	b.add_child(self)
	talk = Talk.new().setup(false, b.hud.F)
	b.hud.root.add_child(talk)
	goals = Goals.new().setup(b.hud.F, b.hud.B * (3.3 if App.touch else 4.2))
	b.hud.root.add_child(goals)
	goals.tapped.connect(func() -> void:
		if not target().is_empty(): b.go_to(target()[-1]))
	if b.hud._over != null: b.hud._over.move_to_front()
	b.hud._layout()
	for k: String in st.marks: _ring(k)
	if cfg.has("camera") and sim.time < 1.0: b.go_to(v2(cfg.camera), false)
	if n == 4 or n == 5: _water = water(b, -9.0 if n == 4 else -30.0)
	_goals()

static func water(to: Node, y: float) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var p := PlaneMesh.new()
	p.size = Vector2(420, 420)
	m.mesh = p
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/water.gdshader")
	mat.set_shader_parameter("noise", load("res://assets/textures/dust.png"))
	m.material_override = mat
	m.position = Vector3(96, y, 96)
	to.add_child(m)
	return m

# ---------------------------------------------------------------- tools

func once(k: String) -> bool:
	if st.once.has(k): return false
	st.once[k] = sim.time
	return true

func since(k: String) -> float: return sim.time - float(st.once.get(k, 1e9))

func say(ids: Array) -> void:
	if talk != null: talk.say(ids)

func quiet() -> bool: return talk == null or not talk.busy()

func remove(e: Ent) -> void:
	if e.is_unit: sim._leave_field(e)
	elif e.state >= Ent.DEPLOY: sim._set_solid(e, false)
	for h in sim.heat:
		if h.b == e.id: h.b = 0
	sim.ents.erase(e.id)

func _no_energy(e: Ent) -> void:
	e.def = e.def.duplicate()
	e.def.energy = 0

func gift(e: Ent) -> Ent:
	_no_energy(e)
	st.free.append(e.id)
	return e

## Other numbers for one thing: {"speed": 2.0, "dps": 0.0, ...}
func mod(e: Ent, d: Dictionary) -> Ent:
	st.mods = st.get("mods", {})
	st.mods[e.id] = st.mods.get(e.id, {}).merged(d, true)
	_mod(e, d)
	return e

func _mod(e: Ent, d: Dictionary) -> void:
	e.def = e.def.duplicate()
	e.def.merge(d, true)

func tough(e: Ent, hp: float) -> Ent:
	e.max_hp = hp
	e.hp = hp
	return e

## One of the heroes, or a thing that must not be lost: its own name, strength and numbers.
func hero(pid: int, type: String, p: Vector2, key: String, hp: float, numbers := {}) -> Ent:
	var e: Ent = sim.ents[spawn(pid, {type: 1}, p)[0]]
	st.get("posts", {}).erase(e.id)
	st.names[e.id] = key
	return mod(tough(e, hp), numbers)

# ---- another look: the old ship instead of a depot, the lander on the back of a hauler

static func thing(what: String) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = Terrain.model_mesh("story/" + what if ResourceLoader.exists("res://assets/models/story/%s.glb" % what) else what)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/building.gdshader")
	mat.set_shader_parameter("tex", Terrain.model_tex(m.mesh))
	mat.set_shader_parameter("bright", 1.2)
	m.material_override = mat
	return m

func skin(e: Ent, what: String) -> Ent:
	st.skins = st.get("skins", {})
	st.skins[e.id] = what
	return e

## what rides on a unit: up above the ground, size
func ride(e: Ent, what: String, up: float, size: float) -> void:
	st.rides = st.get("rides", {})
	st.rides[e.id] = [what, up, size]

func _look() -> void:
	for i: int in st.get("skins", {}):
		var l: Variant = b.world.looks.get(i)
		if l != null and l.node != null and not l.node.has_meta("skin"):
			var t := thing(st.skins[i])
			l.node.set_meta("skin", true)
			l.node.mesh = t.mesh
			l.mat.set_shader_parameter("tex", Terrain.model_tex(t.mesh))
			l.mat.set_shader_parameter("bright", 1.2)
			t.free()
	for i: int in st.get("rides", {}):
		var l: Variant = b.world.looks.get(i)
		if l == null or not sim.ents.has(i):
			if _on.has(i): _on[i].visible = false
			continue
		if not _on.has(i):
			_on[i] = thing(st.rides[i][0])
			_on[i].scale = Vector3.ONE * float(st.rides[i][2])
			b.world.add_child(_on[i])
		_on[i].visible = true
		_on[i].position = b.ground.at(l.p, float(st.rides[i][1]))
		_on[i].rotation.y = PI / 2 - l.f

## A building at p or as near as there is a place for it.
func put(pid: int, type: String, p: Vector2, exact := false) -> Ent:
	var s := int(Defs.buildings[type].size)
	for r in 14:
		for i in maxi(r * 8, 1):
			var c := Vector2i((p + Vector2.from_angle(TAU * i / maxf(r * 8, 1)) * r - Vector2.ONE * s * 0.5).round())
			if exact or _fits(c, s): return sim._add_building(pid, type, c, Ent.READY)
	return sim._add_building(pid, type, Vector2i(p), Ent.READY)

func _fits(c: Vector2i, s: int) -> bool:
	for y in range(c.y - 1, c.y + s + 1):
		for x in range(c.x - 1, c.x + s + 1):
			if sim.blocked(x, y): return false
	var m := Vector2(c) + Vector2.ONE * s * 0.5
	for h in sim.heat:
		if h.pos.distance_to(m) < s * 0.5 + 2.2: return false
	for r in sim.res:
		if r.pos.distance_to(m) < s * 0.5 + 2.6: return false
	return true

## Fighters of the mission need no energy. guard: a bot must not take them into its army.
func spawn(pid: int, units: Dictionary, at: Vector2, guard := true) -> Array:
	var ids := []
	for type: String in units:
		for k in int(units[type]):
			var u := gift(sim._add_unit(pid, type, sim._free_near(at + Vector2.from_angle(ids.size() * 2.4) * (0.9 + 0.55 * sqrt(ids.size())))))
			ids.append(u.id)
	if guard:
		for x in sim.bots:
			if x.pid == pid: x.st.guard = x.st.get("guard", []) + ids
		if pid == foe:
			st.posts = st.get("posts", {})
			for i: int in ids: st.posts[i] = [at.x, at.y, false]
	return ids

## A guard does not hunt across the whole map: too far from its post it goes back.
func _posts() -> void:
	var posts: Dictionary = st.get("posts", {})
	for i: int in posts.keys():
		var u: Ent = sim.ents.get(i)
		if u == null or u.owner != foe:
			posts.erase(i)
			continue
		var at := v2(posts[i])
		var far := u.pos.distance_to(at)
		if far > 20.0: posts[i][2] = true
		elif far < 5.0: posts[i][2] = false
		if posts[i][2]: sim.command(foe, {"c": "move", "ids": [i], "x": at.x, "y": at.y})

func alive(ids: Array) -> Array: return ids.filter(func(i: int) -> bool: return sim.ents.has(i))

## They go there and attack everything on the way, and do not forget about it.
func squad(pid: int, units: Dictionary, at: Vector2, to: Vector2) -> Array:
	var ids := spawn(pid, units, at)
	for i: int in ids: st.get("posts", {}).erase(i)
	st.squads.append({"pid": pid, "ids": ids, "x": to.x, "y": to.y})
	sim.command(pid, {"c": "amove", "ids": ids, "x": to.x, "y": to.y})
	return ids

func _lead() -> void:
	for q: Dictionary in st.squads:
		q.ids = alive(q.ids)
		var to := Vector2(q.x, q.y)
		var idle: Array = q.ids.filter(func(i: int) -> bool:
			var u: Ent = sim.ents[i]
			return u.ord == Ent.IDLE and u.foe == 0 and u.pos.distance_to(to) > 5.0)
		if idle.size() > 0: sim.command(q.pid, {"c": "amove", "ids": idle, "x": to.x, "y": to.y})
	st.squads = st.squads.filter(func(q: Dictionary) -> bool: return not q.ids.is_empty())

## Troops from the orbit: the same thunder as by the order of a beacon.
func drop(pid: int, units: Dictionary, at: Vector2, to: Vector2) -> void:
	at = sim._free_near(at)
	sim._emit("land", {"id": 0, "pos": at, "owner": pid, "size": 4, "troops": true})
	squad(pid, units, at, to)
	b.hud.minimap.ping(at, Color(1, 0.2, 0.15))

func flip(e: Ent, pid: int) -> void:
	e.owner = pid
	e.seen |= 1 << pid
	e.queue.clear()
	e.foe = 0
	if e.is_unit: sim._clear(e)
	if e.def.energy < 0 or e.is_unit: gift(e)
	for m in sim.memory: m.erase(e.id)

func fighters(pid: int, p: Vector2, r: float, walls := false) -> Array:
	return sim.ents.values().filter(func(e: Ent) -> bool:
		return e.owner == pid and e.hp > 0.0 and e.pos.distance_to(p) < r and (e.is_unit and e.fighter() and not e.inside or walls and not e.is_unit and e.armed() and e.state == Ent.READY))

func have(pid: int, type: String) -> Array:
	return sim.ents.values().filter(func(e: Ent) -> bool: return e.owner == pid and e.type == type)

## The place in the ring of a mark for one's own and for others: it is mine when enough of mine are there and nobody else.
func ours(p: Vector2, r: float, need := 1) -> bool: return fighters(me, p, r).size() >= need and theirs(p, r + 1.0).is_empty()

func theirs(p: Vector2, r: float, walls := true) -> Array:
	var o := []
	for i in 3:
		if i != me: o += fighters(i, p, r, walls)
	return o

func side_of(units: Dictionary) -> int:
	var f: String = Defs.units[units.keys()[0]].faction
	for i in 3:
		if i != me and sim.players[i].faction == f: return i
	return foe

## The next wave of the list when its time has come: [time, units, number of the place in cfg.from].
func waves(list: Array, to: Vector2, from_sky := false) -> bool:
	var i := int(st.get("wave", 0))
	if i >= list.size() or sim.time < float(list[i][0]): return false
	st.wave = i + 1
	var at: Array = cfg.from[int(list[i][2]) if list[i].size() > 2 else i % cfg.from.size()]
	if from_sky: drop(side_of(list[i][1]), list[i][1], v2(at), to)
	else:
		squad(side_of(list[i][1]), list[i][1], v2(at), to)
		b.hud.minimap.ping(v2(at), Color(1, 0.2, 0.15))
	return true

## Those who only walk: carts, people. They go on whatever happens. Returns who has come.
func walk(ids: Array, to: Vector2, r: float) -> Array:
	var there := ids.filter(func(i: int) -> bool: return sim.ents.has(i) and sim.ents[i].pos.distance_to(to) < r)
	var idle := ids.filter(func(i: int) -> bool: return sim.ents.has(i) and not there.has(i) and sim.ents[i].ord != Ent.MOVE)
	if idle.size() > 0: sim.command(sim.ents[idle[0]].owner, {"c": "move", "ids": idle, "x": to.x, "y": to.y})
	return there

func boom(p: Vector2, r: float, damage: float, by := -1) -> void:
	sim._emit("boom", {"pos": p, "owner": foe if by < 0 else by, "seen": 7})
	if damage <= 0.0: return
	for e in sim.around(p, r):
		if e.owner != (foe if by < 0 else by) and not e.air(): sim._hurt(foe if by < 0 else by, e, damage, null)

func start_of(i: int) -> Vector2: return Vector2(sim.map.starts[i][0], sim.map.starts[i][1])
static func v2(a: Array) -> Vector2: return Vector2(a[0], a[1])
static func clock(s: float) -> String: return "%d:%02d" % [ceili(maxf(s, 0.0)) / 60, ceili(maxf(s, 0.0)) % 60]

# ---------------------------------------------------------------- goals and marks

func goal(k: String) -> void:
	if not st.goals.any(func(g: Dictionary) -> bool: return g.k == k): st.goals.append({"k": k, "done": false, "x": ""})

func note(k: String, x: String) -> void:
	for g: Dictionary in st.goals:
		if g.k == k: g.x = x

func done(k: String) -> void:
	goal(k)
	for g: Dictionary in st.goals:
		if g.k == k and not g.done:
			g.done = true
			g.x = ""
			Sfx.play("built", 0.9)

func is_done(k: String) -> bool: return st.goals.any(func(g: Dictionary) -> bool: return g.k == k and g.done)

func _goals() -> void:
	var l := []
	for g: Dictionary in st.goals:
		l.append([tr("goal_" + g.k) + ("  " + g.x if g.x != "" else ""), g.done])
	goals.fill(l.slice(maxi(l.size() - 3, 0)))
	b.hud.place_goals()

const COLORS := {"foe": Color(1.0, 0.36, 0.24), "go": Color(1.0, 0.8, 0.3), "own": Color(0.4, 1.0, 0.5)}

func mark(k: String, p: Vector2, r: float, kind := "go") -> void:
	if st.marks.get(k, []) == [p.x, p.y, r, kind]: return
	var fresh: bool = not st.marks.has(k)
	st.marks[k] = [p.x, p.y, r, kind]
	if b.world != null:
		_ring(k)
		if fresh and b.hud != null: b.hud.minimap.ping(p, COLORS[kind])

func unmark(k: String) -> void:
	st.marks.erase(k)
	if _rings.has(k):
		_rings[k].queue_free()
		_rings.erase(k)

## A ring that lies on the ground.
func _ring(k: String) -> void:
	if _rings.has(k): _rings[k].queue_free()
	var m: Array = st.marks[k]
	var v := PackedVector3Array()
	var c := PackedColorArray()
	var steps := int(m[2] * 8.0)
	for i in steps:
		if i % 4 == 3: continue                            # dashes
		var q := []
		for e: Array in [[i, 0.0], [i + 1, 0.0], [i, 0.42], [i + 1, 0.42]]:
			q.append(b.ground.at(Vector2(m[0], m[1]) + Vector2.from_angle(TAU * e[0] / steps) * (m[2] - e[1]), 0.16))
		v.append_array([q[0], q[1], q[2], q[1], q[3], q[2]])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = Color(COLORS[m[3]], 0.75)
	var x := MeshInstance3D.new()
	x.mesh = mesh
	x.material_override = mat
	x.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b.world.add_child(x)
	_rings[k] = x

## Where to go now: for the hints, for a tap on the goals.
func target() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for k: String in st.marks: out.append(v2(st.marks[k]))
	return out

# ---------------------------------------------------------------- the course of the mission

## Called after every tick of the match.
func tick() -> void:
	if sim.winner >= 0: return
	if sim.tick % 5 == 0:
		call("_m%d" % n)
		if sim.winner >= 0: return
		_goals()
	if sim.tick % 20 == 0:
		_lead()
		_posts()
		if not cfg.get("nobase", false) and not sim.ents.values().any(func(e: Ent) -> bool: return e.owner == me and not e.is_unit and e.def.has("makes")): lose("lose_base")
		for i in 3:
			if i != me and sim.players[i].bot != "": sim.players[i].alive = sim.ents.values().any(func(e: Ent) -> bool: return e.owner == i)

func _process(dt: float) -> void:
	talk.paused = b.paused
	_look()
	if _water != null: _water.position.y = move_toward(_water.position.y, _level(), dt * (0.06 if absf(_water.position.y - _level()) < 1.0 else 9.0))

func win() -> void: _over(me)

func lose(reason: String) -> void:
	why = reason
	_over(foe)

func _over(who: int) -> void:
	if sim.winner >= 0: return
	sim.winner = who
	talk.stop()
	goals.visible = false
	if who == me: Story.passed(n, route)
	b._hear({"e": "win", "owner": who})

# ---- 1: the well

func _stage1() -> void:
	sim.storm_at = 1e9
	sim.storm_end = 1e9 + 1.0
	var w := v2(cfg.well)
	st.post = [put(foe, "corp_reactor", w, true).id, put(foe, "corp_turret", w + Vector2(5, -1)).id, put(foe, "corp_solar", w + Vector2(-5, 1)).id]
	for i in cfg.guard.size(): st.post += spawn(foe, {cfg.guard[i]: 1}, w + Vector2(4.0, 3.5 - i * 3.0))
	spawn(foe, cfg.home, start_of(foe) + Vector2(-9, -9))

func _m1() -> void:
	var w := v2(cfg.well)
	if since("hi") < 0.0 and sim.time > 2.0 and once("hi"):
		say(["m1_g1"])
		goal("den")
	if not is_done("den") and sim.has_ready(me, "col_den"):
		done("den")
		goal("army")
	if is_done("den") and not is_done("army"):
		var k := fighters(me, Vector2(96, 96), 999.0).size()
		note("army", "%d / %d" % [k, cfg.army])
		if k >= int(cfg.army):
			done("army")
			say(["m1_g2", "m1_g3"])
			goal("post")
			mark("post", w, 9.0, "foe")
	if not is_done("post"):
		st.post = alive(st.post)
		if st.post.is_empty():
			for g: String in ["den", "army", "post"]: done(g)
			say(["m1_g4"])
			unmark("post")
			goal("well")
			mark("well", w, 3.0, "go")
	elif not is_done("well"):
		if have(me, "col_borehole").any(func(e: Ent) -> bool: return e.state == Ent.READY and e.pos.distance_to(w) < 2.5):
			done("well")
			unmark("well")
			say(["m1_g5", "m1_g6", "m1_g7", "m1_g8"])
			goal("hq")
			mark("hq", start_of(foe), 9.0, "foe")
	if have(foe, "corp_hq").is_empty():
		done("hq")
		win()

# ---- 2: three villages

func _stage2() -> void:
	foe = cfg.slots.find("col")
	sim.storm_at = 1e9
	sim.storm_end = 1e9 + 1.0
	st.v = []
	for v: Dictionary in cfg.villages:
		var p := v2(v.at)
		var den := put(foe, "col_den", p)
		put(foe, "col_mine", p + Vector2(-5, 3))
		for i in int(v.turrets): gift(put(foe, "col_turret", p + Vector2(4.5, -3.5)))
		var near := {}
		for h in sim.heat:
			if h.b == 0 and h.pos.distance_to(p) < 15.0 and (near.is_empty() or h.pos.distance_to(p) < near.pos.distance_to(p)): near = h
		if not near.is_empty(): put(foe, "col_borehole", near.pos, true)
		st.v.append({"den": den.id, "x": den.pos.x, "y": den.pos.y, "got": false, "men": spawn(foe, v.guard, p + Vector2(0, 4))})
	st.raid = float(cfg.raid.first)

func _m2() -> void:
	if sim.time > 2.0 and once("hi"):
		say(["m2_g1"])
		goal("villages")
	for i in 3:
		var v: Dictionary = st.v[i]
		var p := Vector2(v.x, v.y)
		if st.once.has("hi") and not st.once.has("open"): mark("v%d" % i, p, cfg.zone, "own" if v.got else "foe")
		if not v.got and not st.once.has("open") and fighters(me, p, cfg.zone).size() >= int(cfg.need) and fighters(foe, p, cfg.zone + 1.0, true).is_empty():
			_village(i)
			var k: int = st.v.filter(func(x: Dictionary) -> bool: return x.got).size()
			if k == 1:
				say(["m2_g2", "m2_g3", "m2_g4"])
				sim.storm_at = sim.time + 21.0
				sim.storm_end = sim.storm_at + 50.0
			elif k == 2 and once("truth"):
				say(["m2_g5", "m2_g6", "m2_g7", "m2_g8", "m2_g9", "m2_g10", "m2_g11", "m2_g12"])
	note("villages", "%d / 3" % st.v.filter(func(x: Dictionary) -> bool: return x.got).size())
	if not st.once.has("truth") and sim.time > st.raid:
		st.raid = sim.time + float(cfg.raid.gap)
		for v: Dictionary in st.v:
			if not v.got:
				squad(foe, cfg.raid.units, Vector2(v.x, v.y) + Vector2(0, 5), start_of(me))
				break
	# the grandmothers and the major on the same side
	if st.once.has("truth") and (since("truth") > 60.0 or since("truth") > 3.0 and quiet()) and once("open"):
		for i in 3:
			if not st.v[i].got: _village(i)
			for u in spawn(me, {"col_militia": cfg.helpers}, Vector2(st.v[i].x, st.v[i].y) + Vector2(0, 4)): sim.ents[u].anchor = sim.ents[u].pos
			mark("v%d" % i, Vector2(st.v[i].x, st.v[i].y), cfg.zone, "own")
		for e: Ent in sim.ents.values():
			if e.owner == foe: flip(e, me)
		st.squads = []
		foe = cfg.slots.find("corp")
		done("villages")
		goal("hold")
		st.drop = 0
	if st.once.has("open"):
		foe = cfg.slots.find("corp")
		var t := since("open")
		var k := 0
		for i in 3:
			if sim.ents.has(st.v[i].den): k += 1
			else: unmark("v%d" % i)
		note("hold", "%s,  %d / 3" % [clock(float(cfg.hold) - t), k])
		if k < 2:
			lose("lose_villages")
			return
		if st.drop < cfg.drops.size() and t > float(cfg.drops[st.drop][0]):
			var d: Array = cfg.drops[st.drop]
			st.drop += 1
			var p := Vector2(st.v[st.into].x, st.v[st.into].y)
			unmark("drop")
			drop(foe, {"corp_robot": d[2], "corp_exo": d[3]}, Vector2(st.land[0], st.land[1]), p)
		elif st.drop < cfg.drops.size() and t > float(cfg.drops[st.drop][0]) - float(cfg.warn) and not st.marks.has("drop"):      # the place is seen before they land
			st.into = int(cfg.drops[st.drop][1])
			if not sim.ents.has(st.v[st.into].den): st.into = (st.into + 1) % 3
			var p := sim._free_near((Vector2(st.v[st.into].x, st.v[st.into].y) + Vector2.from_angle(sim.rng.randf() * TAU) * float(cfg.far)).clamp(Vector2(20, 20), Vector2(172, 172)))
			st.land = [p.x, p.y]
			mark("drop", p, 3.0, "foe")
			b.hud.say("msg_drop", true)
		if t > float(cfg.hold): win()

func _village(i: int) -> void:
	var v: Dictionary = st.v[i]
	var p := Vector2(v.x, v.y)
	v.got = true
	for e: Ent in sim.ents.values():
		if e.owner == foe and e.pos.distance_to(p) < 16.0 and not e.is_unit: flip(e, me)
	if not sim.ents.has(v.den):
		var den := put(me, "col_den", p)
		gift(den)
		v.den = den.id
	sim.ents[v.den].max_hp = float(cfg.den_hp)
	sim.ents[v.den].hp = float(cfg.den_hp)
	var w := spawn(me, {"col_worker": cfg.workers}, p + Vector2(3, 3))
	for id: int in w:
		var f := sim.near_fields(p, 14.0)
		if f.size() > 0: sim._mine(sim.ents[id], f[id % f.size()])
	Sfx.play("built", 1.0)

# ---- 3: three heat stations

func _stage3() -> void:
	st.on = [0, 0, 0]
	st.again = 1e9
	st.left = float(cfg.count)

func _m3() -> void:
	if sim.time > 2.0 and once("hi"):
		say(["m3_g1"])
		goal("heat")
	if not st.once.has("hi"): return
	var k := 0
	var last := Vector2.ZERO
	for i in 3:
		var p := v2(cfg.places[i])
		var r := have(me, "corp_reactor").filter(func(e: Ent) -> bool: return e.state == Ent.READY and e.pos.distance_to(p) < float(cfg.zone))
		if r.size() > 0:
			k += 1
			if st.on[i] == 0:
				last = r[0].pos
				if once("st%d" % i):                               # Iris guards what she has built
					r[0].max_hp = float(cfg.station_hp)
					r[0].hp = r[0].max_hp
					for k2 in int(cfg.turrets): gift(put(me, "corp_turret", r[0].pos + Vector2.from_angle((start_of(foe) - r[0].pos).angle() + k2 * 1.2 - 0.6) * 5.0))
		st.on[i] = r[0].id if r.size() > 0 else 0
		mark("p%d" % i, p, cfg.zone, "own" if r.size() > 0 else "go")
	note("heat", "%d / 3" % k)
	if last != Vector2.ZERO and once("on%d" % k):
		if k == 1:
			say(["m3_g2"])
			st.again = sim.time + 150.0
		elif k == 2: say(["m3_g6", "m3_g7"])
		else:
			say(["m3_g8"])
			goal("launch")
		squad(foe, cfg.squads[k - 1], start_of(foe) + Vector2(-9, -9), last)
	if since("on1") > 40.0 and once("talk"): say(["m3_g3", "m3_g4", "m3_g5"])
	if sim.time > st.again and k > 0 and not st.once.has("on3"):
		st.again = sim.time + 150.0
		var to: int = st.on.filter(func(x: int) -> bool: return x != 0)[0]
		squad(foe, cfg.squads[0], start_of(foe) + Vector2(-9, -9), sim.ents[to].pos)
	if st.once.has("on3"):
		if k == 3: st.left -= 0.5
		note("launch", clock(st.left))
		if st.left <= 0.0:
			done("heat")
			done("launch")
			win()

# ---- 4: eight columns through the gate

func _stage4() -> void:
	sim.storm_at = 1e9
	sim.storm_end = 1e9 + 1.0
	var g := v2(cfg.gate)
	var e := put(me, "col_tunnel", g)
	e.max_hp = float(cfg.gate_hp)
	e.hp = e.max_hp
	st.gate = e.id
	st.names[e.id] = "story_gate"
	gift(put(me, "col_turret", g + Vector2(-6, 1)))
	gift(put(me, "col_turret", g + Vector2(6, 1)))
	gift(put(me, "col_den", start_of(me) + Vector2(-1, 11)))
	spawn(me, cfg.army, g + Vector2(0, -4))
	st.merge({"col": 0, "wave": 0, "people": [], "saved": 0, "dead": 0})

func _m4() -> void:
	if not sim.ents.has(st.gate):
		lose("lose_gate")
		return
	var gate: Ent = sim.ents[st.gate]
	if sim.time > 2.0 and once("hi"):
		say(["m4_g1"])
		goal("columns")
		goal("gate")
		mark("gate", gate.pos, 5.0, "own")
	# the columns
	if st.col < int(cfg.columns) and sim.time > float(cfg.first) + st.col * float(cfg.gap):
		var ids := spawn(me, {"col_worker": cfg.people}, v2(cfg.from[st.col]))
		st.people += ids
		b.hud.minimap.ping(v2(cfg.from[st.col]), COLORS.own)
		st.col += 1
		match int(st.col):
			2: say(["m4_g2"])
			5:
				say(["m4_g4"])
				b.groups[4] = spawn(me, cfg.help, start_of(me) + Vector2(0, 9))
				b.hud.say("msg_help")
			6: say(["m4_g5", "m4_g6", "m4_g7"])
			8: say(["m4_g8"])
	var stay := []
	for id: int in st.people:
		if not sim.ents.has(id):
			st.dead += 1
			continue
		var u: Ent = sim.ents[id]
		if gate.dist_to(u.pos) < 1.6:
			st.saved += 1
			remove(u)
			b.world.ping(gate.pos, COLORS.own, 1)
			continue
		stay.append(id)
	st.people = stay
	var idle: Array = stay.filter(func(id: int) -> bool: return sim.ents[id].ord != Ent.MOVE)
	if idle.size() > 0: sim.command(me, {"c": "move", "ids": idle, "x": gate.pos.x, "y": gate.pos.y + 2.0})
	var all := int(cfg.columns) * int(cfg.people)
	note("columns", "%d / %d" % [st.saved, all] + (tr("goal_dead") % [st.dead, cfg.lose] if st.dead > 0 else ""))
	note("gate", "%d%%" % ceili(100.0 * gate.hp / gate.max_hp))
	if st.dead >= int(cfg.lose):
		lose("lose_people")
		return
	# the robots come from two sides
	if st.wave < cfg.waves.size() and sim.time > float(cfg.waves[st.wave][0]):
		var parts := [{}, {}]
		var i: int = st.wave
		for type: String in cfg.waves[st.wave][1]:
			for k in int(cfg.waves[st.wave][1][type]):
				parts[i % 2][type] = parts[i % 2].get(type, 0) + 1
				i += 1
		for s in 2:
			if not parts[s].is_empty(): drop(foe, parts[s], v2(cfg.sides[s]), gate.pos)
		if st.wave == 0: say(["m4_g3"])
		st.wave += 1
	if st.col >= int(cfg.columns) and stay.is_empty():
		if once("last"):
			done("columns")
			say(["m4_g9"])
		if since("last") > 12.0 or since("last") > 1.0 and quiet():
			done("gate")
			win()

# ---- 5: three ways to stop the water

func _stage5() -> void:
	st.pumps = []
	for p: Array in cfg.pumps:
		var e := put(foe, "corp_reactor", v2(p))
		e.max_hp = float(cfg.pump_hp)
		e.hp = e.max_hp
		st.pumps.append(e.id)
		st.names[e.id] = "story_pump"
		var out := (e.pos - v2(cfg.core)).normalized()
		gift(put(foe, "corp_turret", e.pos + out * 4.5 + out.orthogonal() * 2.0))
		spawn(foe, cfg.guard, e.pos + out * 3.5 - out.orthogonal() * 2.5)
	st.core = put(foe, "corp_dish", v2(cfg.core) + Vector2(-6, 0)).id
	st.names[st.core] = "story_core"
	spawn(foe, cfg.inner, v2(cfg.core) + Vector2(0, 7))
	if route == "ally": spawn(foe, cfg.more, v2(cfg.core) + Vector2(3, -7))
	put(me, cfg.camp[route], start_of(me) + Vector2(-1, 11))
	spawn(me, cfg.army[route], start_of(me) + Vector2(4, 14))
	st.left = float(cfg.hold[route])
	st.wave = 0

func _m5() -> void:
	var c := v2(cfg.core)
	match route:
		"col":
			if sim.time > 2.0 and once("hi"):
				say(["m5_c1"])
				goal("pumps")
			if not st.once.has("hi"): return
			var k := 0
			for i in 4:
				if sim.ents.has(st.pumps[i]): mark("p%d" % i, sim.ents[st.pumps[i]].pos, 3.5, "foe")
				else:
					unmark("p%d" % i)
					k += 1
			note("pumps", "%d / 4" % k)
			if k >= 2 and once("two"): say(["m5_c2"])
			if k >= 3 and once("vance"): say(["m5_v1"])
			if k == 4:
				done("pumps")
				win()
		"ally":
			if sim.time > 2.0 and once("hi"):
				say(["m5_b1"])
				goal("core")
				mark("core", c, cfg.zone, "foe")
			var mine := fighters(me, c, cfg.zone).size()
			var theirs := fighters(foe, c, cfg.zone, true).size()
			if st.once.has("hi") and not st.once.has("in") and mine >= int(cfg.need) and theirs == 0 and once("in"):
				done("core")
				say(["m5_b2"])
				goal("hold_core")
				for type: String in cfg.post:                       # the engineers with their warm dome
					for k in int(cfg.post[type]):
						var e := gift(put(me, type, c + Vector2.from_angle(k * 2.6 + type.length()) * 8.5))
						sim._emit("land", {"id": e.id, "pos": e.pos, "owner": me, "size": e.def.size})
				b.hud.say("msg_help")
			if st.once.has("in"): _hold(c, fighters(me, c, cfg.zone, true).size() >= maxi(theirs, 1))
		"corp":
			if sim.time > 2.0 and once("hi"):
				say(["m5_i1"])
				goal("node")
				mark("core", c, cfg.zone, "go")
			var node := have(me, "corp_server").filter(func(e: Ent) -> bool: return e.state == Ent.READY and e.pos.distance_to(c) < float(cfg.zone))
			if st.once.has("hi") and node.size() > 0 and once("in"):
				done("node")
				say(["m5_i2"])
				goal("hold_node")
			if st.once.has("in"): _hold(c, node.size() > 0)

## The time goes only while the centre is ours; the Corporation wants it back.
func _hold(c: Vector2, ours: bool) -> void:
	var k := "hold_core" if route == "ally" else "hold_node"
	mark("core", c, cfg.zone, "own" if ours else "foe")
	if ours: st.left -= 0.5
	note(k, clock(st.left) + ("" if ours else "  " + tr("goal_stop")))
	if st.left < float(cfg.hold[route]) * 0.5 and once("vance"): say(["m5_v1"])
	var there := 0
	for q: Dictionary in st.squads: there += q.ids.size()
	if ours and there < int(cfg.back.most) and since("in") > float(cfg.back.first) and sim.time > float(st.get("next", 0.0)):
		st.next = sim.time + float(cfg.back.gap)
		var u: Dictionary = cfg.back.units.duplicate()
		u.corp_robot += int(cfg.back.grow) * int(st.wave) / 2
		var a: Vector2 = [Vector2(150, 110), Vector2(60, 110), Vector2(135, 75), Vector2(62, 72)][int(st.wave) % 4]
		st.wave += 1
		drop(foe, u, a, c)
	if st.left <= 0.0:
		done(k)
		win()

func _level() -> float:
	if n != 4: return -30.0
	var w: Array = cfg.water
	for i in range(1, w.size()):
		if sim.time < w[i][0]: return lerpf(w[i - 1][1], w[i][1], (sim.time - w[i - 1][0]) / (w[i][0] - w[i - 1][0]))
	return w[-1][1]
