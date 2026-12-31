extends Mission
## Campaign 2, "The Last Flight": the old ship Nadezhda and the forty thousand who want to board it.

func _calm() -> void:                                 # no storms but those of the mission
	sim.storm_at = 1e9
	sim.storm_end = 1e9 + 1.0

func _ship(p: Vector2) -> void:
	var f: String = {"corp": "corp_depot", "ally": "ally_depot", "col": "col_mine"}[sim.players[me].faction]
	var e := tough(gift(put(me, f, p)), float(cfg.ship_hp))
	st.ship = e.id
	st.names[e.id] = "story_ship"
	skin(e, "ship")

## Is the ship whole? Its strength goes into the goal.
func _guard() -> bool:
	if not sim.ents.has(st.ship):
		lose("lose_ship")
		return false
	var e: Ent = sim.ents[st.ship]
	note("ship", "%d%%" % ceili(100.0 * e.hp / e.max_hp))
	return true

# ---- 6: ice for the tanks, and a queue

func _stage6() -> void:
	_calm()
	_ship(v2(cfg.ship))
	st.tank = 0.0

func _m6() -> void:
	if not _guard(): return
	var ship: Vector2 = sim.ents[st.ship].pos
	if sim.time > 2.0 and once("hi"):
		say(["m6_g1"])
		goal("tank")
		goal("ship")
		goal("window")
		mark("ship", ship, 3.5, "own")
	var p := sim.players[me]
	if p.ice > float(cfg.keep):
		var take := minf(p.ice - float(cfg.keep), float(cfg.rate) * 0.5)
		p.ice -= take
		st.tank += take
	var k: float = st.tank / float(cfg.tank)
	note("tank", "%d / %d" % [mini(int(st.tank), int(cfg.tank)), cfg.tank])
	note("window", clock(float(cfg.limit) - sim.time))
	if waves(cfg.waves, ship):
		if st.wave == 1: say(["m6_g3"])
		if st.wave == cfg.waves.size() - 1: say(["m6_g9"])
	if sim.time > 45.0 and once("last"): say(["m6_g2"])
	if k > 0.33 and once("third"): say(["m6_g4", "m6_g5", "m6_g6"])
	if k > 0.66 and once("two"): say(["m6_g7", "m6_g8"])
	if k >= 1.0:
		done("tank")
		win()
	elif sim.time > float(cfg.limit): lose("lose_window")

# ---- 7: twelve tankers through the canyon

func _stage7() -> void:
	_calm()
	st.camps = []
	for a: Array in cfg.ambush:
		var p := v2(a[0])
		var gun := gift(put(foe, "corp_turret", p + Vector2(3, -2)))
		st.camps.append({"x": p.x, "y": p.y, "ids": [gun.id] + spawn(foe, a[1], p), "done": false})
	for k in 2: st.names[gift(put(me, "ally_reactor", v2(cfg.plant) + Vector2(k * 5 - 2, -5))).id] = "story_plant"
	spawn(me, cfg.army, start_of(me) + Vector2(8, -8))
	st.merge({"col": 0, "carts": [], "saved": 0, "dead": 0, "next": 0})

func _m7() -> void:
	var home := v2(cfg.home)
	if sim.time > 2.0 and once("hi"):
		say(["m7_g1"])
		goal("ambush")
		goal("tankers")
		mark("home", home, 4.0, "own")
	if not st.once.has("hi"): return
	var left := 0
	for i in st.camps.size():
		var c: Dictionary = st.camps[i]
		c.ids = alive(c.ids)
		if c.ids.is_empty():
			if not c.done and once("camp"): say(["m7_g2"])
			c.done = true
			unmark("a%d" % i)
		else:
			left += 1
			mark("a%d" % i, Vector2(c.x, c.y), 7.0, "foe")
	note("ambush", "%d / %d" % [st.camps.size() - left, st.camps.size()])
	if left == 0: done("ambush")
	if st.col < cfg.times.size() and sim.time > float(cfg.times[st.col]):
		for k in int(cfg.carts):
			var e := hero(me, "ally_apc", v2(cfg.plant) + Vector2(k % 2 * 2.6, k * 2.4), "story_tanker", float(cfg.cart_hp), {"speed": cfg.speed, "dps": 0.0})
			st.carts.append(e.id)
		b.hud.minimap.ping(v2(cfg.plant), COLORS.own)
		st.col += 1
		say([["m7_g3"], ["m7_g6", "m7_g7"], ["m7_g8"]][st.col - 1])
	# robots fall on the road before the carts
	if st.next < cfg.raids.size() and sim.time > float(cfg.raids[st.next][0]):
		drop(foe, cfg.raids[st.next][1], v2(cfg.raids[st.next][2]), v2(cfg.raids[st.next][3]))
		st.next += 1
	var on := alive(st.carts)
	st.dead += st.carts.size() - on.size()
	if st.dead > 0 and once("bang"): say(["m7_g5"])
	for i: int in walk(on, home, 5.0):
		on.erase(i)
		remove(sim.ents[i])
		b.world.ping(home, COLORS.own, 1)
		st.saved += 1
		if once("came"): say(["m7_g4"])
	st.carts = on
	note("tankers", "%d / %d" % [st.saved, cfg.need] + (tr("goal_dead") % [st.dead, cfg.lose] if st.dead > 0 else ""))
	if st.dead >= int(cfg.lose): lose("lose_tankers")
	elif st.saved >= int(cfg.need) and on.is_empty():
		done("tankers")
		win()

# ---- 8: a few of them, no base

func _stage8() -> void:
	_calm()
	for a: Array in cfg.posts:
		var p := v2(a[0])
		for k in int(a[2]): gift(put(foe, "corp_turret", p + Vector2(k * 5 - 3, -3)))
		spawn(foe, a[1], p)
	st.names[tough(gift(put(foe, "corp_hangar", v2(cfg.prison), true)), 3000.0).id] = "story_prison"
	put(foe, "corp_solar", v2(cfg.prison) + Vector2(8, 3))
	put(foe, "corp_depot", v2(cfg.prison) + Vector2(-7, 6))
	b.groups[1] = spawn(me, cfg.army, v2(cfg.camera))
	st.leya = 0

func _m8() -> void:
	var jail := v2(cfg.prison) + Vector2(0, 5)
	var out := v2(cfg.exit)
	var us := fighters(me, Vector2(96, 96), 999.0)
	if sim.time > 2.0 and once("hi"):
		say(["m8_g1"])
		goal("friends")
		mark("friends", v2(cfg.friends), 5.0, "go")
	for e: Ent in us:
		if not st.once.has("post") and e.pos.distance_to(v2(cfg.posts[0][0])) < 20.0 and once("post"): say(["m8_g2"])
		if not is_done("friends") and e.pos.distance_to(v2(cfg.friends)) < 6.0:
			done("friends")
			unmark("friends")
			spawn(me, cfg.help, v2(cfg.friends))
			say(["m8_g3", "m8_g4"])
			goal("prison")
			mark("prison", jail, 7.0, "foe")
		if not st.once.has("near") and e.pos.distance_to(jail) < 24.0 and once("near"): say(["m8_g5"])
	if st.leya == 0 and ours(jail, 7.0, 2):
		done("friends")
		done("prison")
		unmark("friends")
		unmark("prison")
		st.leya = hero(me, "ally_scientist", jail, "story_leya", float(cfg.leya_hp)).id
		say(["m8_g6", "m8_g7", "m8_g8"])
		goal("exit")
		mark("exit", out, 5.0, "go")
		once("free")
	if st.leya != 0:
		if not sim.ents.has(st.leya):
			lose("lose_leya")
			return
		var l: Ent = sim.ents[st.leya]
		mark("leya", l.pos, 1.4, "own")
		if st.get("wave", 0) < cfg.chase.size() and since("free") > float(cfg.chase[st.get("wave", 0)][0]):
			var c: Array = cfg.chase[st.get("wave", 0)]
			st.wave = st.get("wave", 0) + 1
			drop(foe, c[1], l.pos + (out - l.pos).limit_length(17.0), l.pos)
		if l.pos.distance_to(out) < 5.5:
			done("exit")
			win()
	elif us.is_empty(): lose("lose_squad")

# ---- 9: boarding by ticket

func _stage9() -> void:
	sim.storm_at = float(cfg.storms[0][0])
	sim.storm_end = sim.storm_at + float(cfg.storms[0][1])
	st.storm = 1
	_ship(v2(cfg.ship))
	st.left = float(cfg.hold)

func _m9() -> void:
	if not _guard(): return
	var ship: Vector2 = sim.ents[st.ship].pos
	if sim.time > 2.0 and once("hi"):
		say(["m9_g1"])
		goal("engines")
		goal("ship")
		mark("ship", ship, 3.5, "own")
	if sim.storm() and st.storm < cfg.storms.size():
		if once("storm"): say(["m9_g4"])
	if sim.time > float(cfg.storms[st.storm - 1][0]) + float(cfg.storms[st.storm - 1][1]) + 1.0:
		if st.storm < cfg.storms.size():
			sim.storm_at = float(cfg.storms[st.storm][0])
			sim.storm_end = sim.storm_at + float(cfg.storms[st.storm][1])
			st.storm += 1
		else: _calm()
	var on := not sim.low_energy(me)
	if on: st.left -= 0.5
	note("engines", clock(st.left) + ("" if on else "  " + tr("goal_power")))
	if waves(cfg.waves, ship):
		if st.wave == 1: say(["m9_g2", "m9_g3"])
	if st.left < float(cfg.hold) * 0.7 and once("vance"): say(["m9_g5", "m9_g6"])
	if st.left < float(cfg.hold) * 0.5 and once("half"): say(["m9_g7"])
	if st.left < 62.0 and once("song"):
		say(["m9_g8"])
		for a: Array in cfg.last: squad(side_of(a[0]), a[0], v2(a[1]), ship)
	if st.left <= 0.0:
		done("engines")
		win()

# ---- 10: four stations lock the sky

func _stage10() -> void:
	_ship(v2(cfg.ship))
	st.locks = []
	for p: Array in cfg.locks:
		var e := tough(gift(put(foe, "corp_beacon", v2(p))), float(cfg.lock_hp))
		st.locks.append(e.id)
		st.names[e.id] = "story_lock"
		var out := (e.pos - Vector2(96, 96)).normalized().orthogonal()
		gift(put(foe, "corp_turret", e.pos + out * 4.5))
		spawn(foe, cfg.guard, e.pos - out * 4.0)
	st.merge({"hit": float(cfg.strike.first), "aim": [], "left": float(cfg.hold)})

func _m10() -> void:
	if not _guard(): return
	var ship: Vector2 = sim.ents[st.ship].pos
	if sim.time > 2.0 and once("hi"):
		say(["m10_g1"])
		goal("locks")
		goal("ship")
		goal("window")
	if not st.once.has("hi"): return
	var k := 0
	for i in 4:
		if sim.ents.has(st.locks[i]): mark("l%d" % i, sim.ents[st.locks[i]].pos, 4.0, "foe")
		else:
			unmark("l%d" % i)
			k += 1
	note("locks", "%d / 4" % k)
	if k > 0 and once("k%d" % k):
		if k == 1: say(["m10_g2"])
		if k == 2: say(["m10_g3", "m10_g4"])
	# the fire of the stations from the mountain: first a red circle, then the blow
	if k < 4 and sim.time > st.hit and st.aim.is_empty():
		var all: Array = sim.ents.values().filter(func(e: Ent) -> bool: return e.owner == me and e.id != st.ship and (not e.is_unit or e.fighter()) and e.pos.distance_to(ship) > 7.0)
		if all.size() > 0:
			var p: Vector2 = all[sim.rng.randi() % all.size()].pos
			st.aim = [p.x, p.y, sim.time + float(cfg.strike.warn)]
			mark("aim", p, float(cfg.strike.r), "foe")
	if not st.aim.is_empty() and sim.time > st.aim[2]:
		boom(v2(st.aim), float(cfg.strike.r), float(cfg.strike.damage))
		unmark("aim")
		st.aim = []
		st.hit = sim.time + float(cfg.strike.gap) * (1.0 + k * 0.4)
	if k < 4:
		note("window", clock(float(cfg.limit) - sim.time))
		if sim.time > float(cfg.limit): lose("lose_window")
		return
	if once("open"):
		unmark("aim")
		done("locks")
		st.goals = st.goals.filter(func(g: Dictionary) -> bool: return g.k != "window")
		goal("start")
		mark("ship", ship, 9.0, "own")
		say(["m10_g5", "m10_g6", "m10_g7", "m10_g8"])
		for a: Array in cfg.last: drop(foe, a[0], v2(a[1]), ship)
	st.left -= 0.5
	note("start", clock(st.left))
	if st.left <= 0.0:
		done("start")
		done("ship")
		win()
