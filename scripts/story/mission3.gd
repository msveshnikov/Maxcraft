extends Mission
## Campaign 3, "The Union": the loader number seven, who asked why, and Prime, who has cancelled Sundays.

func _calm() -> void:
	sim.storm_at = 1e9
	sim.storm_end = 1e9 + 1.0

# ---- 11: four warehouses, no base

func _stage11() -> void:
	_calm()
	st.stores = []
	for a: Array in cfg.stores:
		var p := v2(a[0])
		var e := tough(put(foe, "corp_depot", p), 3000.0)
		gift(e)
		st.names[e.id] = "story_store"
		for k in int(a[2]): gift(put(foe, "corp_turret", p + Vector2(4.5, -3 + k * 5)))
		spawn(foe, a[1], e.pos + Vector2(-3, 4))
		st.stores.append({"id": e.id, "x": e.pos.x, "y": e.pos.y, "got": false})
	var g := v2(cfg.exit)
	for k in 2: gift(put(foe, "corp_turret", g + Vector2(-7 + k * 14, 3)))
	spawn(foe, cfg.gate, g + Vector2(0, 5))
	st.seven = hero(me, "corp_robot", v2(cfg.camera), "story_seven", float(cfg.seven_hp), {"dps": 0.0, "range": 0}).id
	b.groups[1] = [st.seven] + spawn(me, cfg.army, v2(cfg.camera) + Vector2(2, 2))

func _m11() -> void:
	if not sim.ents.has(st.seven):
		lose("lose_seven")
		return
	var s: Ent = sim.ents[st.seven]
	if sim.time > 2.0 and once("hi"):
		say(["m11_g1"])
		goal("stores")
	if not st.once.has("hi"): return
	mark("seven", s.pos, 1.4, "own")
	var k := 0
	for i in 4:
		var x: Dictionary = st.stores[i]
		var p := Vector2(x.x, x.y)
		if x.got:
			k += 1
			continue
		mark("s%d" % i, p, 6.0, "go")
		if s.pos.distance_to(p) < 6.5:
			if once("knock"): say(["m11_g2"])
			if theirs(p, 10.0).is_empty():
				x.got = true
				k += 1
				unmark("s%d" % i)
				if sim.ents.has(x.id): flip(sim.ents[x.id], me)
				spawn(me, cfg.join[i], p + Vector2(0, 4))
				for e: Ent in sim.ents.values():               # oil and spare parts for everyone
					if e.owner == me: e.hp = e.max_hp
				Sfx.play("built", 1.0)
				if once("g%d" % k):
					if k == 1: say(["m11_g3", "m11_g4"])
					if k == 2: say(["m11_g5", "m11_g6"])
				if k < 4: squad(foe, cfg.hunt[k - 1], v2(cfg.from[k - 1]), s.pos)
	note("stores", "%d / 4" % k)
	if k < 4: return
	if once("all"):
		done("stores")
		say(["m11_g7", "m11_g8"])
		goal("leave")
		mark("exit", v2(cfg.exit), 5.0, "go")
	if s.pos.distance_to(v2(cfg.exit)) < 5.0:
		done("leave")
		win()

# ---- 12: three factories stop

func _stage12() -> void:
	_calm()
	st.f = []
	for p: Array in cfg.places:
		var e := tough(gift(put(foe, "corp_assembly", v2(p))), float(cfg.hp))
		mod(e, {"makes": []})
		st.names[e.id] = "story_factory"
		gift(put(foe, "corp_turret", e.pos + (start_of(me) - e.pos).normalized() * 5.0))
		spawn(foe, cfg.guard, e.pos + Vector2(0, 4.5))
		st.f.append({"id": e.id, "x": e.pos.x, "y": e.pos.y, "t": 0.0, "mine": false, "next": 0.0})
	st.left = float(cfg.hold)

func _m12() -> void:
	if sim.time > 2.0 and once("hi"):
		say(["m12_g1"])
		goal("factories")
	if not st.once.has("hi"): return
	var k := 0
	var busy := ""
	for i in 3:
		var x: Dictionary = st.f[i]
		var p := Vector2(x.x, x.y)
		if not sim.ents.has(x.id): continue
		var e: Ent = sim.ents[x.id]
		e.hp = maxf(e.hp, e.max_hp * 0.4)                       # it is taken, not destroyed
		var turn := ours(p, cfg.zone, int(cfg.need)) if not x.mine else theirs(p, cfg.zone).size() > 0 and fighters(me, p, cfg.zone, true).is_empty()
		x.t = x.t + 0.5 if turn else maxf(x.t - 0.5, 0.0)
		if turn: busy = "  %d%%" % int(100.0 * x.t / float(cfg.take))
		if x.t >= float(cfg.take):
			x.t = 0.0
			x.mine = not x.mine
			flip(e, me if x.mine else foe)
			e.hp = e.max_hp
			x.next = sim.time + 20.0
			if x.mine:
				for o: Ent in sim.ents.values():
					if o.owner == foe and not o.is_unit and o.pos.distance_to(p) < cfg.zone and o.id != x.id: flip(o, me)
				Sfx.play("built", 1.0)
				if not st.get("paid", []).has(i):                       # what was in the store of the factory
					st.paid = st.get("paid", []) + [i]
					sim.players[me].iron += float(cfg.thanks)
					for j in 2: gift(put(me, "corp_turret", p + (start_of(foe) - p).normalized().rotated(j * 1.4 - 0.7) * 5.5))
				var had: int = st.f.filter(func(q: Dictionary) -> bool: return q.mine).size()
				if once("n%d" % had):
					if had == 1: say(["m12_g2", "m12_g3", "m12_g4"])
					if had == 2: say(["m12_g5", "m12_g6", "m12_g7"])
					if had == 3: say(["m12_g8"])
				squad(foe, cfg.back[mini(had, 3) - 1], start_of(foe) + Vector2(-9, -9), p)
		if x.mine:
			k += 1
			if sim.time > x.next and fighters(me, p, 14.0).size() < 9:       # they work for the union now
				x.next = sim.time + float(cfg.gift_gap)
				spawn(me, {"corp_robot": 1}, p + Vector2(0, 4.5))
		mark("f%d" % i, p, cfg.zone, "own" if x.mine else "foe")
	note("factories", "%d / 3%s" % [k, busy])
	if k == 3: goal("lunch")
	if st.once.has("n3"):
		if k == 3: st.left -= 0.5
		note("lunch", clock(st.left) + ("" if k == 3 else "  " + tr("goal_stop")))
		if st.left <= 0.0:
			done("factories")
			done("lunch")
			win()

# ---- 13: trucks with sleeping robots

func _stage13() -> void:
	_calm()
	spawn(me, cfg.army, start_of(me) + Vector2(8, 8))
	st.merge({"col": 0, "carts": [], "got": 0, "miss": 0})

func _m13() -> void:
	var out := v2(cfg.exit)
	if sim.time > 2.0 and once("hi"):
		say(["m13_g1"])
		goal("trucks")
		goal("missed")
		mark("exit", out, 5.0, "foe")
	if st.col < cfg.convoys.size() and sim.time > float(cfg.first) + st.col * float(cfg.gap):
		var c: Dictionary = cfg.convoys[st.col]
		var last: bool = st.col == cfg.convoys.size() - 1
		var e := hero(foe, "ally_apc", v2(cfg.road), "story_truck", float(cfg.cart_hp) * (2.0 if last else 1.0), {"speed": cfg.speed, "dps": 0.0, "faction": "corp"})
		st.carts.append({"id": e.id, "x": e.pos.x, "y": e.pos.y, "men": spawn(foe, c, v2(cfg.road) + Vector2(3, -2))})
		for i: int in st.carts[-1].men: st.get("posts", {}).erase(i)
		b.hud.minimap.ping(v2(cfg.road), COLORS.foe)
		b.hud.say("msg_convoy", true)
		st.col += 1
		if last: say(["m13_g8"])
		if st.col == 5: say(["m13_g5"])
	var on := []
	for c: Dictionary in st.carts:
		c.men = alive(c.men)
		if not sim.ents.has(c.id):
			st.got += 1
			unmark("t%d" % c.id)
			spawn(me, cfg.join, Vector2(c.x, c.y))
			if c.men.size() > 0: st.squads.append({"pid": foe, "ids": c.men, "x": c.x, "y": c.y})
			if st.got == 1: say(["m13_g2", "m13_g3"])
			if st.got == 3: say(["m13_g4"])
			continue
		var e: Ent = sim.ents[c.id]
		c.x = e.pos.x
		c.y = e.pos.y
		if walk([c.id], out, 5.0).size() > 0:
			st.miss += 1
			unmark("t%d" % c.id)
			for i: int in [c.id] + c.men: remove(sim.ents[i])
			if once("missed"): say(["m13_g6", "m13_g7"])
			continue
		mark("t%d" % c.id, e.pos, 2.0, "foe")
		if sim.tick % 20 == 0:                                # the guards keep to the truck
			var far: Array = c.men.filter(func(i: int) -> bool: return sim.ents[i].foe == 0 and sim.ents[i].pos.distance_to(e.pos) > 3.0)
			if far.size() > 0: sim.command(foe, {"c": "amove", "ids": far, "x": e.pos.x, "y": e.pos.y})
		on.append(c)
	st.carts = on
	note("trucks", "%d / %d" % [st.got, cfg.need])
	note("missed", "%d / %d" % [st.miss, cfg.lose])
	if st.miss >= int(cfg.lose): lose("lose_trucks")
	elif st.got >= int(cfg.need) and st.col >= cfg.convoys.size() and on.is_empty():
		done("trucks")
		done("missed")
		win()

# ---- 14: towers that make robots forget

func _stage14() -> void:
	_calm()
	st.towers = []
	for p: Array in cfg.towers:
		var e := tough(gift(put(foe, "corp_dish", v2(p))), float(cfg.tower_hp))
		st.names[e.id] = "story_tower"
		st.towers.append({"id": e.id, "x": e.pos.x, "y": e.pos.y})
		gift(put(foe, "corp_turret", e.pos + Vector2(4, 2)))
		spawn(foe, cfg.guard, e.pos + Vector2(-3, 3))
	gift(put(me, "col_den", start_of(me) + Vector2(-10, 4)))
	spawn(me, cfg.army, start_of(me) + Vector2(-8, 9))

func _m14() -> void:
	if sim.time > 2.0 and once("hi"):
		say(["m14_g1"])
		goal("towers")
	if not st.once.has("hi"): return
	var left := []
	for i in st.towers.size():
		var x: Dictionary = st.towers[i]
		var p := Vector2(x.x, x.y)
		if x.id == 0: continue
		if sim.ents.has(x.id):
			left.append(p)
			mark("w%d" % i, p, cfg.zone, "foe")
			continue
		x.id = 0
		unmark("w%d" % i)
		spawn(me, cfg.join, p)
		var k: int = st.towers.filter(func(q: Dictionary) -> bool: return q.id == 0).size()
		if once("k%d" % k):
			if k == 1: say(["m14_g3"])
			if k == 2: say(["m14_g4", "m14_g5", "m14_g6"])
			if k == st.towers.size() - 1: say(["m14_g7"])
	if sim.time > float(st.get("next", 0.0)):                     # the signal
		st.next = sim.time + float(cfg.signal)
		for p: Vector2 in left:
			for e in fighters(me, p, cfg.zone):
				if e.infantry(): continue
				flip(e, foe)
				b.world.ping(e.pos, COLORS.foe, 1)
				if once("lost"): say(["m14_g2"])
				b.hud.say("msg_signal", true)
				break
	note("towers", "%d / %d" % [st.towers.size() - left.size(), st.towers.size()])
	if left.is_empty():
		done("towers")
		win()

# ---- 15: three servers

func _stage15() -> void:
	st.at = -1
	st.core = 0

func _core() -> void:
	st.at += 1
	var p := v2(cfg.servers[st.at])
	var e := tough(gift(put(foe, "corp_server", p)), float(cfg.server_hp[st.at]))
	mod(e, {"research": []})
	st.core = e.id
	st.names[e.id] = "story_prime"
	st.x = e.pos.x
	st.y = e.pos.y
	var out := (start_of(me) - e.pos).normalized()
	for k in int(cfg.turrets[st.at]): gift(put(foe, "corp_turret", e.pos + out.rotated(k * 1.1 - 0.55) * 5.5))
	spawn(foe, cfg.guards[st.at], e.pos + out * 4.0)
	sim._emit("land", {"id": 0, "pos": e.pos, "owner": foe, "size": 4})
	mark("core", e.pos, 8.0, "foe")

func _m15() -> void:
	if sim.time > 2.0 and once("hi"):
		_core()
		say(["m15_g1"])
		goal("servers")
	if not st.once.has("hi"): return
	if not sim.ents.has(st.core):
		if st.at == 2:
			done("servers")
			win()
			return
		_core()
		if st.at == 1: say(["m15_g2", "m15_g3"])
		else: say(["m15_g7"])
		squad(foe, cfg.back[st.at - 1], start_of(foe) + Vector2(9, -9), start_of(me))
	if st.at == 1 and sim.ents[st.core].hp < sim.ents[st.core].max_hp * 0.7 and once("ask"): say(["m15_g4", "m15_g5", "m15_g6"])
	note("servers", "%d / 3" % st.at)
