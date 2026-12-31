extends Mission
## Campaign 4, "Twenty Seconds": doctor Salim and the lander Mars 3, silent since 1971.

var _find: MeshInstance3D                         # the lander in the pit

func _calm() -> void:
	sim.storm_at = 1e9
	sim.storm_end = 1e9 + 1.0

# ---- 16: warmer, colder

func _stage16() -> void:
	_calm()
	var e := hero(me, "ally_apc", start_of(me) + Vector2(4, 9), "story_lab", float(cfg.lab_hp), {"speed": cfg.speed, "dps": 0.0})
	ride(e, "corp_dish", 1.35, 0.5)
	st.lab = e.id
	for k in 2:
		var p := v2(cfg.sources[k + 1])
		spawn(foe, cfg.guards[k], p + Vector2(0, 3))
		for j in int(cfg.turrets[k]): gift(put(foe, "corp_turret", p + Vector2(-6 + j * 12, -3)))
	spawn(me, cfg.army, start_of(me) + Vector2(-2, 11))
	st.merge({"src": 0, "t": 0.0, "hunt": float(cfg.hunt.first), "wave": 0, "was": 0})

func _m16() -> void:
	if not sim.ents.has(st.lab):
		lose("lose_lab")
		return
	var l: Ent = sim.ents[st.lab]
	if sim.time > 2.0 and once("hi"):
		say(["m16_g1"])
		goal("source")
		goal("signal")
	if not st.once.has("hi"): return
	mark("lab", l.pos, 1.6, "own")
	var p := v2(cfg.sources[st.src])
	var d := l.pos.distance_to(p)
	var k := clampi(int(100.0 * (1.0 - (d - 4.0) / 90.0)), 1, 100)
	if absi(k - int(st.was)) >= 1 and sim.tick % 10 == 0:
		st.trend = "goal_warm" if k > int(st.was) else "goal_cold"
		st.was = k
	note("signal", "%d%%  %s" % [k, tr(st.get("trend", "goal_warm"))])
	note("source", "%d / 3" % st.src)
	if d < 5.0: st.t += 0.5
	else: st.t = 0.0
	if d < 5.0 and not theirs(p, 11.0).is_empty(): note("signal", tr("goal_clear"))
	elif st.t >= 2.0:
		st.src += 1
		st.t = 0.0
		note("source", "%d / 3" % st.src)
		mark("src%d" % st.src, p, 2.5, "own")
		Sfx.play("built", 1.0)
		if st.src == 1: say(["m16_g2", "m16_g3", "m16_g4"])
		elif st.src == 2:
			say(["m16_g6", "m16_g7", "m16_g8", "m16_g9"])
			sim.storm_at = sim.time + 21.0
			sim.storm_end = sim.storm_at + 70.0
		else:
			done("source")
			done("signal")
			win()
			return
	if sim.time > float(st.hunt):                             # they look for the same thing, and for the lab
		st.hunt = sim.time + float(cfg.hunt.gap)
		squad(foe, cfg.hunt.units[mini(int(st.wave), cfg.hunt.units.size() - 1)], v2(cfg.from[int(st.wave) % cfg.from.size()]), l.pos)
		st.wave += 1
		if once("hunt"): say(["m16_g5"])

# ---- 17: the dig

func _stage17() -> void:
	_calm()
	var p := sim._free_near(v2(cfg.site))
	st.merge({"x": p.x, "y": p.y, "dug": 0.0})
	spawn(me, cfg.army, p + Vector2(0, 7))
	var w := spawn(me, {"col_worker": cfg.workers}, p + Vector2(0, 3))
	b.groups[1] = w
	for i in [[-7, -6], [7, -5]]: gift(put(me, "col_turret", p + Vector2(i[0], i[1])))

func _m17() -> void:
	var p := Vector2(st.x, st.y)
	if sim.time > 2.0 and once("hi"):
		say(["m17_g1", "m17_g2", "m17_g3"])
		goal("dig")
		mark("site", p, 6.0, "go")
	if not st.once.has("hi"): return
	var men: Array = sim.ents.values().filter(func(e: Ent) -> bool: return e.owner == me and e.worker() and not e.inside and e.pos.distance_to(p) < 6.2)
	var n_ := mini(men.size(), int(cfg.most))
	st.dug += n_ * 0.5
	if b.world.quality > 0:
		for e: Ent in men:
			if randf() < 0.35: b.world.puff(b.ground.at(e.pos + Vector2.from_angle(randf() * TAU) * 0.6, 0.2), Vector3(0, 1.4, 0), 0.7, 0.2, 0.9, Color(0.75, 0.38, 0.24, 0.45), false)
	var k: float = st.dug / float(cfg.work)
	note("dig", "%d%%  %s" % [mini(int(k * 100.0), 100), tr("goal_shovels") % n_])
	if waves(cfg.waves, p) and st.wave == 1: say(["m17_g4"])
	if k > 0.33 and once("petal"): say(["m17_g5", "m17_g6"])
	if k > 0.66 and once("click"): say(["m17_g7"])
	if k > 0.85 and once("more"): say(["m17_g8"])
	if k >= 1.0:
		done("dig")
		win()

func _process(dt: float) -> void:
	super(dt)
	if n != 17 and n != 16: return
	if _find == null:
		_find = thing("mars3")
		_find.visible = false
		b.world.add_child(_find)
	if n == 17:                                                # it comes out of the ground
		_find.visible = true
		_find.position = b.ground.at(Vector2(st.x, st.y), lerpf(-2.3, 0.1, clampf(st.dug / float(cfg.work), 0.0, 1.0)))
	elif int(st.src) >= 1:                                     # what has been found: a kettle is too small to be seen, the buoy is not
		pass

# ---- 18: the hauler

func _stage18() -> void:
	_calm()
	var e := hero(foe, "col_harvester", v2(cfg.way[0][0]), "story_hauler", float(cfg.hp), {"speed": cfg.speed, "dps": 0.0, "faction": "corp"})
	ride(e, "mars3", 1.75, 0.62)
	st.h = e.id
	for w: Array in cfg.way:
		if w[2].size() > 0: spawn(foe, w[2], v2(w[0]) + Vector2(3, 3))
	put(foe, "corp_hq", start_of(foe))
	for k in 2: gift(put(foe, "corp_turret", start_of(foe) + Vector2(-9, -4 + k * 8)))
	gift(put(me, "col_den", start_of(me) + Vector2(-8, 5)))
	gift(put(me, "col_workshop", start_of(me) + Vector2(8, 6)))
	b.groups[1] = spawn(me, cfg.army, start_of(me) + Vector2(0, 11))
	st.merge({"men": spawn(foe, cfg.escort, v2(cfg.way[0][0]) + Vector2(2, 2)), "to": 1, "wait": float(cfg.first), "mine": false, "wave": 0, "stop": false})
	for i: int in st.men: st.posts.erase(i)

func _m18() -> void:
	if not sim.ents.has(st.h):
		lose("lose_hauler")
		return
	var e: Ent = sim.ents[st.h]
	if sim.time > 2.0 and once("hi"):
		say(["m18_g1"])
		goal("hauler")
	if not st.once.has("hi"): return
	if not st.mine:
		mark("hauler", e.pos, 2.4, "foe")
		var least := e.max_hp * 0.3
		if e.hp <= least:                                       # the wheels are gone, the load must stay whole
			e.hp = least
			st.stop = true
			sim._clear(e)
			note("hauler", tr("goal_near"))
			if ours(e.pos, 8.0, 2):
				flip(e, me)
				_no_energy(e)
				mod(e, {"speed": cfg.back_speed, "dps": 0.0})
				e.hp = e.max_hp
				st.mine = true
				unmark("end")
				done("hauler")
				goal("bring")
				mark("home", v2(cfg.home), 4.0, "own")
				say(["m18_g5", "m18_g6", "m18_g7"])
				st.again = sim.time + 25.0
			return
		var to := v2(cfg.way[st.to][0])
		mark("end", v2(cfg.way[-1][0]), 4.0, "foe")
		note("hauler", tr("goal_stops") % (cfg.way.size() - 1 - int(st.to)))
		if sim.time > float(st.wait):
			if walk([st.h], to, 4.0).size() > 0:
				if st.to == cfg.way.size() - 1:
					lose("lose_hauler_gone")
					return
				st.wait = sim.time + float(cfg.way[st.to][1])
				st.to += 1
				if st.to == 2: say(["m18_g2"])
				if st.to == 3: say(["m18_g3", "m18_g4"])
				if st.to == cfg.way.size() - 1: say(["m18_g8"])
				sim._clear(e)
		st.men = alive(st.men)
		if sim.tick % 20 == 0:
			var far: Array = st.men.filter(func(i: int) -> bool: return sim.ents[i].foe == 0 and sim.ents[i].pos.distance_to(e.pos) > 4.0)
			if far.size() > 0: sim.command(foe, {"c": "amove", "ids": far, "x": e.pos.x, "y": e.pos.y})
		return
	mark("hauler", e.pos, 2.0, "own")
	note("bring", "%d%%" % ceili(100.0 * e.hp / e.max_hp))
	if sim.time > float(st.again):
		st.again = sim.time + float(cfg.back.gap)
		var u: Dictionary = cfg.back.units[mini(int(st.wave), cfg.back.units.size() - 1)]
		st.wave += 1
		drop(foe, u, e.pos + (v2(cfg.home) - e.pos).limit_length(16.0).rotated(0.5 if int(st.wave) % 2 else -0.5), e.pos)
	if e.pos.distance_to(v2(cfg.home)) < 5.0:
		done("bring")
		win()

# ---- 19: the height, three scores

func _stage19() -> void:
	_calm()
	var e := tough(gift(put(me, "corp_dish", v2(cfg.centre) + Vector2(0, -3))), 99999.0)      # everybody needs it whole
	mod(e, {"shield": true})
	st.names[e.id] = "story_antenna"
	st.dish = e.id
	st.merge({"score": [0.0, 0.0, 0.0], "wave": 0, "go": float(cfg.go.first)})

func _m19() -> void:
	var c := v2(cfg.centre)
	if sim.time > 2.0 and once("hi"):
		say(["m19_g1"])
		goal("tune")
		goal("rivals")
	if not st.once.has("hi"): return
	if sim.ents.has(st.dish): sim.ents[st.dish].hp = 99999.0
	var power := [0, 0, 0]
	for i in 3: power[i] = fighters(i, c, cfg.zone).size()
	var top := power.find(power.max())
	var who := top if power[top] > 0 and power.count(power[top]) == 1 else -1
	if who >= 0: st.score[who] += 0.5
	mark("centre", c, cfg.zone, "own" if who == me else ("go" if who < 0 else "foe"))
	var share := func(i: int) -> int: return mini(int(100.0 * st.score[i] / float(cfg.need)), 100)
	var other := []
	for i in 3:
		if i != me: other.append("%s %d%%" % [tr("fac_" + sim.players[i].faction), share.call(i)])
	note("tune", "%d%%" % share.call(me) + ("" if who == me else "  " + tr("goal_stop")))
	note("rivals", ", ".join(other))
	if who == me and once("ours"): say(["m19_g2"])
	if sim.time > float(st.go):
		st.go = sim.time + float(cfg.go.gap)
		var i := (me + 1 + int(st.wave) % 2) % 3
		var u: Dictionary = cfg.go.units[sim.players[i].faction].duplicate()
		for t: String in u: u[t] = int(u[t]) + int(st.wave) / int(cfg.go.grow) * (1 if u[t] > 1 else 0)
		squad(i, u, start_of(i) + (c - start_of(i)).normalized() * 11.0, c)
		b.hud.minimap.ping(start_of(i), COLORS.foe)
		if st.wave == 0: say(["m19_g3", "m19_g4"])
		if st.wave == 1: say(["m19_g5"])
		st.wave += 1
	if share.call(me) >= 50 and once("half"): say(["m19_g6"])
	if share.call(me) >= 85 and once("near"): say(["m19_g8"])
	for i in 3:
		if i != me and st.score[i] > st.score[me] and share.call(i) >= 30 and once("ahead"): say(["m19_g7"])
		if share.call(i) >= 100:
			if i == me:
				done("tune")
				win()
			else: lose("lose_height")
			return

# ---- 20: twenty seconds of silence

func _stage20() -> void:
	_calm()
	var e := tough(gift(put(me, "ally_relay", v2(cfg.centre) + Vector2(0, 5))), float(cfg.hp))
	st.names[e.id] = "story_mars3"
	skin(e, "mars3")
	st.probe = e.id
	spawn(me, cfg.army, v2(cfg.centre) + Vector2(0, 9))
	st.merge({"charge": float(cfg.charge), "left": 20.0, "wave": 0})

func _m20() -> void:
	if not sim.ents.has(st.probe):
		lose("lose_probe")
		return
	var c := v2(cfg.centre)
	if sim.time > 2.0 and once("hi"):
		say(["m20_g1"])
		goal("reactors")
		goal("probe")
		mark("centre", c, cfg.zone, "go")
	if not st.once.has("hi"): return
	note("probe", "%d%%" % ceili(100.0 * sim.ents[st.probe].hp / sim.ents[st.probe].max_hp))
	if not st.once.has("full"):
		var k := mini(have(me, "ally_reactor").filter(func(e: Ent) -> bool: return e.state == Ent.READY and e.pos.distance_to(c) < float(cfg.zone)).size(), 3)
		note("reactors", "%d / 3" % k)
		if k == 1 and once("k1"): say(["m20_g2", "m20_g3"])
		if k == 3:
			if once("k3"): say(["m20_g4"])
			goal("charge")
		if st.once.has("k3"):
			if k == 3: st.charge -= 0.5
			note("charge", clock(st.charge) + ("" if k == 3 else "  " + tr("goal_stop")))
		var i := int(st.wave)
		if sim.time > float(cfg.go.first) + i * float(cfg.go.gap):
			squad(side_of(cfg.go.units[i % cfg.go.units.size()]), _more(cfg.go.units[i % cfg.go.units.size()], i / cfg.go.units.size()), v2(cfg.from[i % cfg.from.size()]), c)
			b.hud.minimap.ping(v2(cfg.from[i % cfg.from.size()]), COLORS.foe)
			st.wave += 1
		if st.charge <= 0.0 and once("full"):
			for g: String in ["reactors", "charge"]: done(g)
			goal("silence")
			mark("centre", c, cfg.zone, "foe")
			say(["m20_g5", "m20_g6", "m20_g7", "m20_g8"])
			st.squads = []
		return
	# everybody leaves; no shot for twenty seconds
	for e: Ent in sim.ents.values():
		if e.owner == me or not e.is_unit: continue
		if e.pos.distance_to(c) > 34.0:
			remove(e)
			continue
		e.foe = 0
		var out := c + (e.pos - c).normalized() * 40.0
		if e.ord != Ent.MOVE: sim.command(e.owner, {"c": "move", "ids": [e.id], "x": out.x, "y": out.y})
	var mine := fighters(me, c, cfg.zone).size()
	var foes := theirs(c, cfg.zone + 2.0).size()
	if mine + foes == 0: st.left -= 0.5
	else: st.left = 20.0
	note("silence", clock(st.left) if mine + foes == 0 else tr("goal_inside") % (mine + foes))
	mark("centre", c, cfg.zone, "own" if mine + foes == 0 else "foe")
	if st.left <= 0.0:
		done("silence")
		win()

func _more(u: Dictionary, k: int) -> Dictionary:
	var o := u.duplicate()
	for t: String in o:
		if o[t] > 1: o[t] = int(o[t]) + k
	return o
