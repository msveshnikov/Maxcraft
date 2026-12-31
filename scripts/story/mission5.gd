extends Mission
## Campaign 5, "Independence": inspector Lindt has come with a bill, and all three sides stand together.

var _dome: MeshInstance3D                         # the shield over the main building

func _calm() -> void:
	sim.storm_at = 1e9
	sim.storm_end = 1e9 + 1.0

# ---- 21: tax posts

func _stage21() -> void:
	_calm()
	st.posts5 = []
	for a: Array in cfg.taxes:
		var e := tough(gift(put(foe, "corp_depot", v2(a[0]))), float(cfg.tax_hp))
		skin(e, "tax")
		st.names[e.id] = "story_tax"
		for k in int(a[2]): gift(put(foe, "corp_turret", e.pos + Vector2(4.5, -3 + k * 6)))
		spawn(foe, a[1], e.pos + Vector2(-4, 3))
		st.posts5.append(e.id)

func _m21() -> void:
	if sim.time > 2.0 and once("hi"):
		say(["m21_g1"])
		goal("taxes")
		goal("bill")
	if not st.once.has("hi"): return
	var k := 0
	for i in st.posts5.size():
		if sim.ents.has(st.posts5[i]):
			k += 1
			mark("t%d" % i, sim.ents[st.posts5[i]].pos, 4.0, "foe")
		elif st.marks.has("t%d" % i):
			unmark("t%d" % i)
			sim.players[me].iron += float(cfg.refund)
			sim.players[me].ice += float(cfg.refund) * 0.5
			b.hud.say("msg_refund")
	var p := sim.players[me]
	p.iron = maxf(p.iron - k * float(cfg.tax) * 0.5, 0.0)
	p.ice = maxf(p.ice - k * float(cfg.tax) * 0.25, 0.0)
	var down: int = st.posts5.size() - k
	note("taxes", "%d / %d" % [down, st.posts5.size()])
	note("bill", tr("goal_minute") % int(k * float(cfg.tax) * 60.0))
	if down > 0 and once("d%d" % down):
		if down == 1: say(["m21_g2", "m21_g3"])
		if down == 2: say(["m21_g4", "m21_g5"])
		if down == 3: say(["m21_g6"])
		if down == st.posts5.size() - 1: say(["m21_g7"])
	if k == 0:
		done("taxes")
		done("bill")
		win()

# ---- 22: three camps under siege

func _stage22() -> void:
	_calm()
	st.camps = []
	for c: Dictionary in cfg.camps:
		var p := v2(c.at)
		var ids := []
		var at := 0
		for type: String in c.build:
			var e := gift(put(me, type, p + Vector2.from_angle(at * 2.1 + 0.5) * (0.0 if at == 0 else 7.0)))
			mod(e, {"makes": [], "dps": 0.0})
			ids.append(e.id)
			at += 1
		var men := []
		for k in c.siege.size():
			var a: float = TAU * k / c.siege.size() + 0.6
			men += spawn(foe, c.siege[k], sim._free_near(p + Vector2.from_angle(a) * 14.0))
		st.camps.append({"x": p.x, "y": p.y, "ids": ids, "men": men, "state": 0})
	spawn(me, cfg.army, start_of(me) + Vector2(8, -8))

func _m22() -> void:
	if sim.time > 2.0 and once("hi"):
		say(["m22_g1"])
		goal("camps")
	if not st.once.has("hi"): return
	var saved := 0
	var lost := 0
	var worst := 100
	for i in 3:
		var x: Dictionary = st.camps[i]
		var c: Dictionary = cfg.camps[i]
		var p := Vector2(x.x, x.y)
		if x.state == 1: saved += 1
		if x.state == 2: lost += 1
		if x.state != 0: continue
		x.men = alive(x.men)
		var left := 1.0 - sim.time / float(c.time)
		for id: int in alive(x.ids): sim.ents[id].hp = maxf(sim.ents[id].max_hp * left, 1.0)
		worst = mini(worst, int(left * 100.0))
		mark("c%d" % i, p, 9.0, "foe")
		if sim.tick % 40 == i * 10: boom(p + Vector2.from_angle(sim.rng.randf() * TAU) * 6.0, 1.0, 0.0)
		if left <= 0.0:
			x.state = 2
			lost += 1
			unmark("c%d" % i)
			for id: int in alive(x.ids):
				boom(sim.ents[id].pos, 1.0, 0.0)
				sim._hurt(foe, sim.ents[id], 1e6, null)
			if once("lost"): say(["m22_g6"])
			if x.men.size() > 0: st.squads.append({"pid": foe, "ids": x.men, "x": start_of(me).x, "y": start_of(me).y})
			for id: int in x.men: st.posts.erase(id)
		elif x.men.is_empty() and fighters(me, p, 16.0).size() > 0:
			x.state = 1
			saved += 1
			mark("c%d" % i, p, 9.0, "own")
			for id: int in alive(x.ids):
				var e: Ent = sim.ents[id]
				st.mods.erase(id)
				e.def = Defs.of(e.type)
				_no_energy(e)
				e.hp = e.max_hp
			spawn(me, c.join, p + Vector2(0, 4))
			sim.players[me].iron += float(cfg.thanks)
			sim.players[me].ice += float(cfg.thanks) * 0.5
			Sfx.play("built", 1.0)
			say([[["m22_g4"], ["m22_g2"], ["m22_g3"]][i], ["m22_g5"] if once("gang") else []].reduce(func(a: Array, y: Array) -> Array: return a + y))
	note("camps", "%d / 3" % saved + ("  " + tr("goal_worst") % worst if saved + lost < 3 else ""))
	if lost > 1: lose("lose_camps")
	elif saved + lost == 3:
		done("camps")
		win()

# ---- 23: beacons

func _stage23() -> void:
	st.lights = []
	for i in cfg.beacons.size():
		var e := tough(gift(put(foe, "corp_beacon", v2(cfg.beacons[i]))), float(cfg.beacon_hp))
		st.names[e.id] = "story_beacon"
		for k in 1 + i / 2: gift(put(foe, "corp_turret", e.pos + (start_of(me) - e.pos).normalized().rotated(k * 1.2 - 0.6) * 5.0))
		spawn(foe, cfg.guards[i], e.pos + (start_of(me) - e.pos).normalized() * 3.5)
		st.lights.append(e.id)
	st.merge({"next": float(cfg.first), "turn": 0})

func _m23() -> void:
	if sim.time > 2.0 and once("hi"):
		say(["m23_g1"])
		goal("beacons")
		goal("landing")
	if not st.once.has("hi"): return
	var on: Array = alive(st.lights)
	for i in st.lights.size():
		if on.has(st.lights[i]): mark("b%d" % i, sim.ents[st.lights[i]].pos, 4.0, "foe")
		else: unmark("b%d" % i)
	var down: int = st.lights.size() - on.size()
	if down > 0 and once("d%d" % down):
		if down == 1: say(["m23_g2", "m23_g3"])
		if down == 3: say(["m23_g4", "m23_g5", "m23_g6"])
		if down == 4: say(["m23_g7"])
	note("beacons", "%d / %d" % [down, st.lights.size()])
	if on.is_empty():
		done("beacons")
		done("landing")
		win()
		return
	note("landing", clock(float(st.next) - sim.time))
	if sim.time > float(st.next):
		var e: Ent = sim.ents[on[int(st.turn) % on.size()]]
		st.turn += 1
		st.next = sim.time + float(cfg.round) / on.size()
		var u: Dictionary = cfg.troops.duplicate()
		u.corp_robot = int(u.corp_robot) + int(st.turn) / int(cfg.grow)
		drop(foe, u, e.pos + (start_of(me) - e.pos).normalized() * 6.0, start_of(me))

# ---- 24: three lines

func _stage24() -> void:
	_calm()
	st.merge({"line": 0, "out": 0.0, "wave": 0, "people": [], "col": 0})
	var p := v2(cfg.lines[0])
	for a: Array in cfg.fort: gift(put(me, a[0], p + Vector2(a[1], a[2])))
	b.groups[1] = spawn(me, cfg.army, p + Vector2(0, -3))

func _m24() -> void:
	var c := v2(cfg.lines[st.line])
	if sim.time > 2.0 and once("hi"):
		say(["m24_g1"])
		goal("exodus")
		goal("line")
	if not st.once.has("hi"): return
	mark("line", c, cfg.zone, "own" if st.out == 0.0 else "foe")
	var left := float(cfg.hold) - sim.time
	note("exodus", clock(left))
	note("line", "%d / 3" % (int(st.line) + 1) + ("  %d" % ceili(float(cfg.fall) - st.out) if st.out > 0.0 else ""))
	# the people go through all the lines
	if st.col < int(cfg.columns) and sim.time > 8.0 + st.col * float(cfg.gap):
		st.people += spawn(me, {"col_worker": 5}, v2(cfg.people))
		st.col += 1
	var on := alive(st.people)
	for i: int in walk(on, v2(cfg.gate), 4.0):
		on.erase(i)
		remove(sim.ents[i])
	st.people = on
	if waves(cfg.waves, c): pass
	# a line falls when nobody of ours has stood there for some seconds
	if theirs(c, cfg.zone).size() > 0 and fighters(me, c, cfg.zone, true).is_empty(): st.out += 0.5
	else: st.out = maxf(st.out - 0.5, 0.0)
	if st.out >= float(cfg.fall):
		if st.line == 2:
			lose("lose_line")
			return
		st.line += 1
		st.out = 0.0
		c = v2(cfg.lines[st.line])
		for q: Dictionary in st.squads:
			q.x = c.x
			q.y = c.y
		say(["m24_g2"] if st.line == 1 else ["m24_g4"])
		b.hud.minimap.ping(c, COLORS.own)
	if sim.time > float(cfg.hold) * 0.4 and once("leya"): say(["m24_g3"])
	if sim.time > float(cfg.hold) * 0.6 and once("union"):
		say(["m24_g5", "m24_g6", "m24_g7"])
		b.groups[2] = spawn(me, cfg.help, v2(cfg.lines[2]) + Vector2(0, -6))
		b.hud.say("msg_union")
	if left < 62.0 and once("last"): say(["m24_g8"])
	if left <= 0.0:
		done("exodus")
		done("line")
		win()

# ---- 25: the president

func _stage25() -> void:
	st.gens = []
	for p: Array in cfg.gens:
		var e := tough(gift(put(foe, "corp_reactor", v2(p))), float(cfg.gen_hp))
		st.gens.append(e.id)
		st.names[e.id] = "story_gen"
		var out := (e.pos - v2(cfg.core)).normalized()
		for k in int(cfg.turrets): gift(put(foe, "corp_turret", e.pos + out.rotated(k * 1.4 - 0.7) * 4.8))
		spawn(foe, cfg.guard, e.pos + out * 3.5)
	var h := tough(gift(put(foe, "corp_hq", v2(cfg.core))), float(cfg.core_hp))
	mod(h, {"makes": [], "shield": true})
	st.core = h.id
	st.names[h.id] = "story_office"
	spawn(foe, cfg.inner, v2(cfg.core) + Vector2(0, 6))
	put(me, cfg.camp[route], start_of(me) + Vector2(-1, 11))
	spawn(me, cfg.army[route], start_of(me) + Vector2(4, 14))
	st.merge({"help": float(cfg.help.first), "wave": 0})

func _m25() -> void:
	if sim.time > 2.0 and once("hi"):
		say([{"col": "m25_c1", "ally": "m25_b1", "corp": "m25_i1"}[route]])
		goal("gens")
		goal("office")
	if not st.once.has("hi"): return
	var k := 0
	for i in 3:
		if sim.ents.has(st.gens[i]): mark("g%d" % i, sim.ents[st.gens[i]].pos, 3.5, "foe")
		else:
			unmark("g%d" % i)
			k += 1
	note("gens", "%d / 3" % k)
	if k > 0 and once("k%d" % k):
		if k == 1: say(["m25_v1"])
		if k == 2: say(["m25_v2"])
		if k == 3:
			say(["m25_v4"])
			done("gens")
			mod(sim.ents[st.core], {"shield": false})
			mark("office", sim.ents[st.core].pos, 5.0, "foe")
	if not sim.ents.has(st.core):
		done("gens")
		done("office")
		win()
		return
	var h: Ent = sim.ents[st.core]
	if k < 3: h.hp = h.max_hp                                     # the shield
	else: note("office", "%d%%" % ceili(100.0 * h.hp / h.max_hp))
	if sim.time > float(st.help):                                # the others come too
		st.help = sim.time + float(cfg.help.gap)
		var others: Array = Story.ROUTES.filter(func(r: String) -> bool: return r != route)
		var ids := spawn(me, cfg.help.units[others[int(st.wave) % 2]], start_of(me) + Vector2(-6 + 12 * (int(st.wave) % 2), 12), false)
		b.hud.minimap.ping(sim.ents[ids[0]].pos, COLORS.own)
		b.hud.say("msg_friends")
		st.wave += 1
		if once("friends"): say(["m25_v3"])

func _process(dt: float) -> void:
	super(dt)
	if n != 25: return
	if _dome == null:
		_dome = MeshInstance3D.new()
		var s := SphereMesh.new()
		s.radius = 5.6
		s.height = 11.2
		_dome.mesh = s
		_dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat := ShaderMaterial.new()
		mat.shader = load("res://shaders/dome.gdshader")
		_dome.material_override = mat
		b.world.add_child(_dome)
	if sim.ents.has(st.core): _dome.position = b.ground.at(sim.ents[st.core].pos, 0.0)
	_dome.visible = alive(st.gens).size() > 0 and b.view.explored(Vector2(_dome.position.x, _dome.position.z))
	(_dome.material_override as ShaderMaterial).set_shader_parameter("power", alive(st.gens).size() / 3.0)
