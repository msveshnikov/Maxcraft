extends SceneTree
## Rules of the match without graphics:
##   godot --headless --path . -s tests/sim_test.gd            all checks
##   godot --headless --path . -s tests/sim_test.gd -- group   only one of them

var bad := 0
var only := ""

func ok(what: String, cond: bool, info: Variant = "") -> void:
	print(("  ok   " if cond else "  FAIL ") + what + ("  " + str(info) if str(info) != "" else ""))
	if not cond:
		bad += 1

func _init() -> void:
	Defs.load_all()
	var args := OS.get_cmdline_user_args()
	only = args[0] if args.size() > 0 else ""
	for t in ["mining", "build_corp", "build_col", "energy", "group", "march", "distract", "fight", "stealth", "tunnel", "fog", "snapshot", "win"]:
		if only == "" or only == t:
			print(t)
			var t0 := Time.get_ticks_msec()
			call(t)
			print("       %d ms" % (Time.get_ticks_msec() - t0))
	print("RESULT ", "OK" if bad == 0 else "%d FAILED" % bad)
	quit(bad)

func game(a := "corp", b := "col", bots := ["", ""]) -> Sim:
	return Sim.new().setup("canyons", [{"faction": a, "bot": bots[0]}, {"faction": b, "bot": bots[1]}, {"faction": ""}], 5)

func run(s: Sim, sec: float) -> void:
	for i in int(sec * 10):
		s.step()

func of(s: Sim, pid: int, type: String) -> Array:
	return s.ents.values().filter(func(e: Ent) -> bool: return e.owner == pid and e.type == type)

func ids(a: Array) -> Array:
	return a.map(func(e: Ent) -> int: return e.id)

func place(s: Sim, pid: int, type: String, around: Vector2) -> Vector2i:
	for r in range(0, 16):
		for y in range(-r, r + 1):
			for x in range(-r, r + 1):
				var c := Vector2i(around) + Vector2i(x, y)
				if maxi(absi(x), absi(y)) == r and s.can_place(pid, type, c) == "":
					return c
	return Vector2i(-1, -1)

func give(s: Sim, pid: int, type: String, around: Vector2) -> Ent:
	var c := place(s, pid, type, around)
	return s._add_building(pid, type, c, Ent.READY)

func mining() -> void:
	var s := game()
	run(s, 60)
	for p in 2:
		ok("%s mines, 6 workers bring in a minute" % s.players[p].faction, s.players[p].mined > 200 and s.players[p].mined < 420, s.players[p].mined)
	var trips: float = 60.0 * 6 * 8 / s.players[0].mined
	ok("a trip near the base takes about 10 s", trips > 7.0 and trips < 13.0, "%.1f" % trips)

func build_corp() -> void:
	var s := game()
	var hq: Ent = of(s, 0, "corp_hq")[0]
	ok("no turret without an assembly module", s.command(0, {"c": "build", "type": "corp_turret", "x": 10, "y": 10}) == "err_tech")
	ok("far from the base is refused", s.command(0, {"c": "build", "type": "corp_solar", "x": 60, "y": 60}) in ["err_near", "err_dark"])
	var c := place(s, 0, "corp_assembly", hq.pos + Vector2(0, 8))
	ok("assembly ordered from the orbit", s.command(0, {"c": "build", "type": "corp_assembly", "x": c.x, "y": c.y}) == "", c)
	ok("paid", s.players[0].iron == 225.0, s.players[0].iron)
	run(s, 26)
	var a: Ent = of(s, 0, "corp_assembly")[0]
	ok("landed and unfolds", a.state == Ent.DEPLOY)
	run(s, 5)
	ok("ready", a.state == Ent.READY)
	ok("robot ordered", s.command(0, {"c": "train", "b": a.id, "u": "corp_robot"}) == "")
	run(s, 19)
	ok("robot made", of(s, 0, "corp_robot").size() == 1)

func build_col() -> void:
	var s := game()
	var hq: Ent = of(s, 1, "col_hq")[0]
	ok("no borehole off a warm point", s.command(1, {"c": "build", "type": "col_borehole", "x": int(hq.pos.x) - 6, "y": int(hq.pos.y) - 6}) == "err_heat")
	var h: Vector2 = s.heat.filter(func(q: Dictionary) -> bool: return q.pos.distance_to(hq.pos) < 12.0)[0].pos
	var err := s.command(1, {"c": "build", "type": "col_borehole", "x": roundi(h.x - 1.5), "y": roundi(h.y - 1.5)})
	ok("borehole ordered on a warm point", err == "", err)
	run(s, 38)
	ok("dug, gives energy", s.players[1].cap == 35, s.players[1].cap)
	run(s, 3)
	var w := of(s, 1, "col_worker")
	ok("the digger went back to the mine", w.all(func(e: Ent) -> bool: return e.ord == Ent.MINE))
	ok("nobody stands inside a building", w.all(func(e: Ent) -> bool: return not s.blocked_at(e.pos)))

func energy() -> void:
	var s := game()
	s.players[0].iron = 5000.0
	var hq: Ent = of(s, 0, "corp_hq")[0]
	var n := 0
	for i in 12:
		if s.command(0, {"c": "train", "b": hq.id, "u": "corp_worker"}) == "":
			n += 1
		run(s, 12.2)
	ok("the limit stops new units at 15", s.players[0].used == 15 and n == 9, [n, s.players[0].used])
	var a := give(s, 0, "corp_assembly", hq.pos + Vector2(0, 8))
	var t := give(s, 0, "corp_turret", hq.pos + Vector2(0, 8))
	run(s, 0.2)
	ok("over the limit now", s.low_energy(0))
	ok("nothing can be ordered", s.command(0, {"c": "train", "b": a.id, "u": "corp_robot"}) == "err_energy")
	var foe := s._add_unit(1, "col_militia", s._free_near(t.pos + Vector2(4, 0)))
	foe.ord = Ent.MOVE
	run(s, 2)
	ok("the turret is off", t.shot_at < 0.0)
	give(s, 0, "corp_solar", hq.pos + Vector2(8, 0))
	run(s, 3)
	ok("a panel switches it on", t.shot_at > 0.0)

func group() -> void:
	var s := game()
	var u := []
	var from := Vector2(s.map.starts[0][0], s.map.starts[0][1]) + Vector2(0, 8)
	for i in 40:
		u.append(s._add_unit(0, "corp_robot", s._free_near(from + Vector2(i % 8, i / 8) * 1.1)))
	run(s, 1)
	var to := Vector2(s.map.starts[1][0], s.map.starts[1][1]) + Vector2(-9, -6)
	to = s._free_near(Vector2(96, 96))
	var t0 := Time.get_ticks_usec()
	var worst := 0
	s.command(0, {"c": "move", "ids": ids(u), "x": to.x, "y": to.y})
	var arrived := -1.0
	for i in 600:
		var t1 := Time.get_ticks_usec()
		s.step()
		worst = maxi(worst, Time.get_ticks_usec() - t1)
		if u.all(func(e: Ent) -> bool: return e.ord == Ent.IDLE):
			arrived = i / 10.0
			break
	var far := 0.0
	for e: Ent in u:
		far = maxf(far, e.pos.distance_to(to))
	ok("40 robots pass a gate to the centre", arrived > 0 and far < 9.0, "in %.1f s, the farthest is %.1f from the goal" % [arrived, far])
	ok("nobody is in the rock", u.all(func(e: Ent) -> bool: return not s.blocked_at(e.pos)))
	var close := 0
	for a: Ent in u:
		for b: Ent in u:
			if a.id < b.id and a.pos.distance_to(b.pos) < 0.7:
				close += 1
	ok("they do not stand on each other", close <= 3, close)
	print("       tick: mean %.2f ms, worst %.2f ms" % [(Time.get_ticks_usec() - t0) / 1000.0 / maxf(arrived * 10, 1), worst / 1000.0])

func fight() -> void:
	var s := game()
	var c := s._free_near(Vector2(96, 96))
	var r := s._add_unit(0, "corp_robot", c + Vector2(-3, 0))
	var m := s._add_unit(1, "col_militia", c + Vector2(3, 0))
	run(s, 14)
	ok("robot beats a militiaman", s.ent(m.id) == null and s.ent(r.id) != null)
	var far := s._add_unit(1, "col_buggy", c + Vector2(0, -4))
	run(s, 0.5)
	s.command(1, {"c": "move", "ids": [far.id], "x": 60, "y": 90})
	run(s, 14)
	ok("does not chase farther than the leash", r.pos.distance_to(r.anchor) < 9.0, "%.1f" % r.pos.distance_to(r.anchor))
	var e := s._add_unit(0, "corp_exo", c)
	var b := s._add_unit(1, "col_buggy", c + Vector2(3, 0))
	s._fire(e, b)
	ok("exo hits vehicles 1.5 times harder", is_equal_approx(b.hp, 130.0 - 16 * 0.5 * 1.5), b.hp)

func march() -> void:
	var s := game()
	var from := s._free_near(Vector2(52, 60))
	var ids := []
	for i in 6: ids.append(s._add_unit(0, "corp_robot", from + Vector2(i % 3, i / 3)).id)
	s._add_unit(1, "col_militia", from + Vector2(6, 3))
	var to := s._free_near(Vector2(72, 60))
	s.command(0, {"c": "amove", "ids": ids, "x": to.x, "y": to.y})
	run(s, 25)
	ok("after a fight on the way the squad goes on to the goal", ids.all(func(i: int) -> bool: return s.ent(i) != null and s.ent(i).pos.distance_to(to) < 4.0), ids.map(func(i: int) -> int: return int(s.ent(i).pos.distance_to(to)) if s.ent(i) else -1))
	for i in 30: ids.append(s._add_unit(0, ["corp_robot", "corp_exo"][i % 2], s._free_near(to + Vector2(-8 + i % 6, i / 6))).id)
	for i: int in ids: s.command(0, {"c": "move", "ids": [i], "x": to.x, "y": to.y})      # all to one point
	run(s, 25)
	ok("a crowd sent to one point calms down", ids.all(func(i: int) -> bool: return s.ent(i).ord == Ent.IDLE), ids.filter(func(i: int) -> bool: return s.ent(i).ord != Ent.IDLE).size())

## An enemy that is seen but cannot be shot at must not hold the army ("all army, attack, and nobody moves").
func distract() -> void:
	# from, enemy, goal, kind of enemy, map
	for c: Array in [[Vector2(144, 174), Vector2(149, 178), Vector2(126, 181), "corp_scout", "canyons"], [Vector2(172, 148), Vector2(179, 149), Vector2(185, 114), "corp_scout", "canyons"],
			[Vector2(65, 164), Vector2(60, 169), Vector2(47, 172), "col_militia", "pole"]]:
		var s := Sim.new().setup(c[4], [{"faction": "corp"}, {"faction": "col"}], 5)
		var u := []
		for i in 8: u.append(s._add_unit(0, "corp_robot", s._free_near(c[0] + Vector2(i % 3, i / 3) * 0.9)))
		var e := s._add_unit(1, c[3], c[1])
		e.def = e.def.duplicate()
		e.def.dps = 0
		e.hp = 4000.0
		run(s, 1)
		s.command(0, {"c": "amove", "ids": ids(u), "x": c[2].x, "y": c[2].y})
		run(s, 25)
		var held: Array = u.filter(func(o: Ent) -> bool: return o.pos.distance_to(c[2]) > 8.0 and s.time - o.shot_at > 3.0)
		ok("a %s out of reach does not hold the squad" % c[3], held.size() <= 1, held.size())
	var g := game("ally", "col")
	var at := place(g, 1, "col_den", Vector2(g.map.starts[1][0], g.map.starts[1][1]) + Vector2(-8, 0))
	var b := g._add_building(1, "col_den", at, Ent.READY)
	b.def = b.def.duplicate()
	b.def.hidden = false
	b.hp = 90000.0
	var a := g._add_unit(0, "ally_artillery", b.pos + Vector2(-b.radius - 3.3, 0))
	run(g, 1)
	var from := a.pos
	g.command(0, {"c": "amove", "ids": [a.id], "x": 96, "y": 96})
	run(g, 10)
	ok("artillery too near to a house to shoot goes on", a.pos.distance_to(from) > 5.0 or g.time - a.shot_at < 3.0, "%.1f" % a.pos.distance_to(from))

func stealth() -> void:
	var s := game()
	var c := s._free_near(Vector2(96, 96))
	var r := s._add_unit(0, "corp_robot", c)
	r.def = r.def.duplicate()
	r.def.dps = 0
	var n := s._add_unit(1, "col_sniper", c + Vector2(6, 0))
	n.def = n.def.duplicate()
	n.def.dps = 0
	run(s, 0.5)
	ok("a sniper that has just stopped is seen", n.seen & 1)
	run(s, 2)
	ok("standing still it is hidden at 6 cells", not (n.seen & 1))
	r.pos = n.pos + Vector2(-2.5, 0)
	run(s, 0.5)
	ok("but seen from 2.5 cells", n.seen & 1)
	var b := give(s, 1, "col_den", Vector2(s.map.starts[1][0], s.map.starts[1][1]) + Vector2(-8, 0))
	r.pos = s._free_near(b.pos + (Vector2(96, 96) - b.pos).normalized() * 10.0)
	r.anchor = r.pos
	run(s, 0.5)
	ok("an underground building is not noticed from afar", not (b.seen & 1), "%.1f" % b.dist_to(r.pos))
	r.pos = s._free_near(b.pos + Vector2(-4, 0))
	run(s, 0.5)
	ok("and is noticed nearby", b.seen & 1)

func tunnel() -> void:
	var s := game()
	var home := Vector2(s.map.starts[1][0], s.map.starts[1][1])
	var a := give(s, 1, "col_tunnel", home + Vector2(-7, 3))
	var b := s._add_building(1, "col_tunnel", Vector2i(s._free_near(Vector2(96, 96))), Ent.READY)
	var u := []
	for i in 8:
		u.append(s._add_unit(1, "col_militia", s._free_near(a.pos + Vector2(3, i * 0.5))))
	run(s, 0.2)
	s.command(1, {"c": "tunnel", "ids": ids(u), "b": b.id})
	var t := 0.0
	while t < 60.0 and not u.all(func(e: Ent) -> bool: return not e.inside and e.pos.distance_to(b.pos) < 6.0):
		run(s, 0.5)
		t += 0.5
	var walk: float = a.pos.distance_to(b.pos) / 3.3
	ok("8 fighters came out of the other end", t < walk * 0.8, "%.1f s, on foot at least %.1f" % [t, walk])
	s.command(1, {"c": "tunnel", "ids": ids(u), "b": a.id})
	run(s, 3)
	a.hp = 0.0
	run(s, 30)
	ok("the exit fell: they come out of the one that is left", u.all(func(e: Ent) -> bool: return not e.inside and e.hp > 0.0))

func fog() -> void:
	var s := game()
	var v := PlayerView.new().setup(s, 0)
	run(s, 1)
	ok("the enemy base is not seen", v.foes().is_empty() and v.memory().is_empty())
	var hq: Ent = of(s, 1, "col_hq")[0]
	var r := s._add_unit(0, "corp_robot", s._free_near(hq.pos + Vector2(-6, 0)))
	run(s, 0.5)
	ok("a robot next to it sees it", v.memory().has(hq.id))
	ok("and the order to attack is accepted", v.command({"c": "attack", "ids": [r.id], "t": hq.id}) == "")
	r.hp = 0.0
	run(s, 1)
	ok("without the robot the building stays only in memory", v.ent(hq.id) == null and v.memory().has(hq.id))
	ok("and cannot be attacked blindly", v.command({"c": "attack", "ids": [], "t": hq.id}) == "err_no")

func snapshot() -> void:
	var s := game("corp", "col", ["normal", "normal"])
	run(s, 240)
	var data := var_to_bytes(s.snapshot())
	var c := Sim.new().restore(bytes_to_var(data))
	ok("a copy equals the original", s.digest() == c.digest(), "%d KB, packed %d KB" % [data.size() / 1024, data.compress(FileAccess.COMPRESSION_ZSTD).size() / 1024])
	run(s, 90)
	run(c, 90)
	ok("and after 90 seconds more they are still equal", s.digest() == c.digest(), [s.ents.size(), c.ents.size()])

func win() -> void:
	var s := game()
	for e: Ent in s.ents.values():
		if e.owner == 1 and (e.worker() or not e.is_unit):
			e.hp = 0.0
	var m := s._add_unit(1, "col_sniper", s._free_near(Vector2(96, 96)))
	run(s, 3)
	ok("without base and workers the last sniper is seen by all", m.seen & 1 and s.winner == -1)
	var h := game()
	for e: Ent in h.ents.values():
		if e.owner == 1 and not e.is_unit: e.hp = 0.0
	var w: Ent = h.ents.values().filter(func(e: Ent) -> bool: return e.owner == 1 and e.is_unit)[0]
	run(h, 15)
	ok("without the base the workers are still hidden at first", not w.seen & 1)
	run(h, 8)
	ok("20 seconds without the base: all is seen", w.seen & 1 and h.winner == -1)
	m.hp = 0.0
	run(s, 0.5)
	ok("no units left: the other one wins", s.winner == 0)
