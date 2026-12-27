extends "res://tests/sim_test.gd"
## Rules of the second stage: godot --headless --path . -s tests/new_test.gd -- [group]

func _init() -> void:
	Defs.load_all()
	var args := OS.get_cmdline_user_args()
	only = args[0] if args.size() > 0 else ""
	for t in ["data", "ally", "study", "carry", "bunker", "air", "laying", "orbital", "research", "weather", "cold", "walls", "follow", "three", "hunt", "landing", "passes", "gate"]:
		if only == "" or only == t:
			print(t)
			call(t)
	print("RESULT ", "OK" if bad == 0 else "%d FAILED" % bad)
	quit(bad)

func duel(a: String, b: String) -> Sim:
	var s := game(a, b)
	for p in 2:
		s.players[p].iron = 5000.0
		s.players[p].ice = 5000.0
	return s

func unit(s: Sim, pid: int, type: String, p: Vector2) -> Ent:
	return s._add_unit(pid, type, s._free_near(p))

func open_place(s: Sim) -> Vector2:
	return s._free_near(Vector2(96, 60))

func data() -> void:
	for f: String in Defs.rules.factions:
		var fac := Defs.faction(f)
		for t: String in fac.builds:
			ok("%s is known" % t, Defs.buildings.has(t) and Defs.buildings[t].faction == f)
			for u: String in Defs.buildings[t].get("makes", []):
				if not Defs.units.has(u) or Defs.units[u].from != t: ok("%s makes %s" % [t, u], false)
			for u: String in Defs.buildings[t].get("research", []):
				if not Defs.ups.has(u): ok("%s studies %s" % [t, u], false)
	for t: String in Defs.units.keys() + Defs.buildings.keys() + Defs.ups.keys():
		for r: String in Defs.of(t).get("requires", []):
			if not (Defs.buildings.has(r) or Defs.ups.has(r)): ok("%s needs %s" % [t, r], false)

func ally() -> void:
	var s := duel("ally", "corp")
	var hq: Ent = of(s, 0, "ally_hq")[0]
	var w := of(s, 0, "ally_worker")
	var one := place(s, 0, "ally_reactor", hq.pos + Vector2(0, 8))
	ok("a reactor is ordered", s.command(0, {"c": "build", "type": "ally_reactor", "x": one.x, "y": one.y, "ids": [w[0].id]}) == "")
	var b: Ent = of(s, 0, "ally_reactor")[0]
	run(s, 8)
	var t0 := b.t
	run(s, 3)
	var alone := b.t - t0
	ok("others help", s.command(0, {"c": "resume", "b": b.id, "ids": [w[1].id]}) == "" and s.command(0, {"c": "resume", "b": b.id, "ids": [w[2].id]}) == "")
	run(s, 5)
	t0 = b.t
	run(s, 3)
	ok("three engineers build three times faster", absf((b.t - t0) / alone - 3.0) < 0.2, [alone, b.t - t0])

func study() -> void:
	var s := duel("ally", "corp")
	var p := open_place(s)
	var sc := unit(s, 0, "ally_scientist", p)
	var r := unit(s, 1, "corp_robot", p + Vector2(3, 0))
	r.def = r.def.duplicate()
	r.def.dps = 0
	run(s, 0.5)
	ok("study is ordered", s.command(0, {"c": "attack", "ids": [sc.id], "t": r.id}) == "" and sc.ord == Ent.STUDY)
	run(s, 9)
	ok("the robot is studied", s.players[0].studied.has("corp_robot"))
	var i := unit(s, 0, "ally_infantry", p + Vector2(0, 2))
	i.hp = 20
	run(s, 3)
	ok("the scientist heals", i.hp > 38, i.hp)
	var hp := r.hp
	i.cd = 9.0
	s._fire(i, r)
	ok("+15% against the studied kind", absf((hp - r.hp) - 9.0 * 0.6 * 1.15) < 0.01, hp - r.hp)

func carry() -> void:
	var s := duel("ally", "corp")
	var p := open_place(s)
	var apc := unit(s, 0, "ally_apc", p)
	var squad := []
	for i in 7: squad.append(unit(s, 0, "ally_infantry", p + Vector2(3 + i * 0.6, 2)))
	ok("they get in", s.command(0, {"c": "board", "ids": ids(squad), "t": apc.id}) == "")
	run(s, 6)
	ok("six fit", apc.load.size() == 6, apc.load.size())
	s.command(0, {"c": "move", "ids": [apc.id], "x": p.x, "y": p.y + 14})
	run(s, 6)
	ok("full: the next is refused", s.command(0, {"c": "board", "ids": [squad[6].id], "t": apc.id}) == "err_full")
	var d := s.snapshot()
	var q := Sim.new().restore(d)
	ok("the saved match is the same", q.digest() == s.digest())
	ok("unload", s.command(0, {"c": "unload", "ids": [apc.id]}) == "")
	ok("all outside near the carrier", squad.slice(0, 6).all(func(u: Ent) -> bool: return not u.inside and u.pos.distance_to(apc.pos) < 5.0))
	s.command(0, {"c": "board", "ids": ids(squad), "t": apc.id})
	run(s, 3)
	apc.hp = 0
	run(s, 0.2)
	ok("the crew survives the wreck, wounded", squad.all(func(u: Ent) -> bool: return s.ent(u.id) != null and not u.inside) and squad.any(func(u: Ent) -> bool: return u.hp <= u.max_hp * 0.5 + 0.1))

func bunker() -> void:
	var s := duel("ally", "corp")
	var hq: Ent = of(s, 0, "ally_hq")[0]
	var b := give(s, 0, "ally_bunker", hq.pos + Vector2(0, 9))
	var foe := unit(s, 1, "corp_robot", b.pos + Vector2(0, 5))
	run(s, 2)
	ok("an empty bunker is silent", foe.hp == foe.max_hp)
	var squad := []
	for i in 4: squad.append(unit(s, 0, "ally_infantry", b.pos + Vector2(-3 + i, -3)))
	for u: Ent in squad: u.def = u.def.duplicate(); u.def.dps = 0
	s.command(0, {"c": "board", "ids": ids(squad), "t": b.id})
	run(s, 4)
	ok("four sit inside and shoot", b.load.size() == 4 and foe.hp < foe.max_hp * 0.8, [b.load.size(), foe.hp])

func air() -> void:
	var s := duel("ally", "corp")
	var p := open_place(s)
	var tank := unit(s, 0, "ally_tank", p)
	var drone := unit(s, 1, "corp_drone", p + Vector2(4, 0))
	run(s, 1)
	ok("a tank cannot shoot at a drone", drone.hp == drone.max_hp and s.command(0, {"c": "attack", "ids": [tank.id], "t": drone.id}) == "err_air")
	ok("the drone shoots at the tank", tank.hp < tank.max_hp, tank.hp)
	var fly := unit(s, 0, "ally_interceptor", p + Vector2(-3, 0))
	run(s, 6)
	ok("an interceptor brings it down", s.ent(drone.id) == null)
	s.command(0, {"c": "move", "ids": [fly.id], "x": 96, "y": 96})
	run(s, 8)
	ok("flies over the mountains straight", fly.pos.distance_to(Vector2(96, 96)) < 1.0, fly.pos)

func laying() -> void:
	var s := duel("col", "corp")
	var p := open_place(s)
	var m := unit(s, 0, "col_miner", p)
	ok("a mine is ordered", s.command(0, {"c": "lay", "ids": [m.id], "x": p.x, "y": p.y + 3}) == "")
	run(s, 5)
	ok("the mine lies there, 15 iron paid", s.mines.size() == 1 and s.players[0].iron < 5000, s.mines.size())
	var r := unit(s, 1, "corp_exo", p + Vector2(0, 9))
	m.pos = p + Vector2(-20, 0)
	run(s, 0.4)
	ok("not seen from afar", not s.mine_seen(1, s.mines[0]))
	s.command(1, {"c": "move", "ids": [r.id], "x": s.mines[0].pos.x, "y": s.mines[0].pos.y})
	run(s, 4)
	ok("it blew up under the enemy", s.mines.is_empty() and r.hp <= 86, r.hp)

func orbital() -> void:
	var s := duel("corp", "col")
	var hq: Ent = of(s, 0, "corp_hq")[0]
	for t in ["corp_assembly", "corp_server", "corp_beacon", "corp_reactor"]: give(s, 0, t, hq.pos + Vector2(0, 9))
	run(s, 0.2)
	var b: Ent = of(s, 0, "corp_beacon")[0]
	ok("not into the dark", s.command(0, {"c": "orbital", "b": b.id, "x": 150, "y": 128}) == "err_dark")
	var at := hq.pos + Vector2(-9, 4)
	ok("troops are called", s.command(0, {"c": "orbital", "b": b.id, "x": at.x, "y": at.y}) == "")
	run(s, 4.5)
	ok("4 robots and 2 troopers", of(s, 0, "corp_robot").size() == 4 and of(s, 0, "corp_exo").size() == 2)
	ok("then a pause", s.command(0, {"c": "orbital", "b": b.id, "x": at.x, "y": at.y}) == "err_wait")

func research() -> void:
	var s := duel("ally", "corp")
	var hq: Ent = of(s, 0, "ally_hq")[0]
	for t in ["ally_barracks", "ally_reactor", "ally_lab", "ally_turret"]: give(s, 0, t, hq.pos + Vector2(0, 9))
	run(s, 0.2)
	var lab: Ent = of(s, 0, "ally_lab")[0]
	ok("the second step needs the first", s.command(0, {"c": "train", "b": lab.id, "u": "ally_weapon2"}) == "err_tech")
	ok("a study begins", s.command(0, {"c": "train", "b": lab.id, "u": "ally_weapon1"}) == "")
	ok("not twice", s.command(0, {"c": "train", "b": lab.id, "u": "ally_weapon1"}) == "err_doing")
	s.command(0, {"c": "train", "b": lab.id, "u": "ally_concrete"})
	run(s, 61)
	ok("+10% damage", is_equal_approx(s.fx(0, "dmg"), 0.1) and s.command(0, {"c": "train", "b": lab.id, "u": "ally_weapon1"}) == "err_done")
	run(s, 60)
	var t: Ent = of(s, 0, "ally_turret")[0]
	ok("turrets are stronger by 30%", is_equal_approx(t.max_hp, 650) and is_equal_approx(t.hp, 650), t.hp)

func weather() -> void:
	var s := duel("corp", "col")
	var hq: Ent = of(s, 0, "corp_hq")[0]
	give(s, 0, "corp_solar", hq.pos + Vector2(0, 9))
	run(s, 0.2)
	var cap: int = s.players[0].cap
	var r := unit(s, 0, "corp_robot", open_place(s))
	var see := s.sight_of(r)
	var kinds := []
	s.time = s.storm_at - 21
	s.tick = int(s.time * 10)
	for i in 900:
		s.step()
		for e in s.events:
			if e.e.begins_with("storm"): kinds.append(e.e)
		if i == 300:
			ok("in the storm: a panel gives a quarter, robots see half as far", s.players[0].cap == cap - 8 and s.sight_of(r) == int(see * 0.5), [cap, s.players[0].cap, s.sight_of(r)])
	ok("warning, storm, end", kinds == ["storm_soon", "storm", "storm_over"], kinds)

func cold() -> void:
	var s := duel("ally", "col")
	var p := open_place(s)
	var i := unit(s, 0, "ally_infantry", p)
	var m := unit(s, 1, "col_militia", p + Vector2(40, 0))
	var home := unit(s, 0, "ally_infantry", of(s, 0, "ally_hq")[0].pos + Vector2(0, 5))
	run(s, 60)
	ok("infantry freezes in the field but not at home", i.hp < i.max_hp * 0.83 and i.cold and home.hp == home.max_hp, [i.hp, home.hp])
	ok("colonists do not", m.hp == m.max_hp)
	var apc := unit(s, 0, "ally_apc", p + Vector2(1.5, 0))
	run(s, 2)
	ok("a carrier warms those around", not i.cold)
	apc.hp = 0
	run(s, 300)
	ok("never below 30%", i.hp >= i.max_hp * 0.3 - 0.1 and i.hp < i.max_hp * 0.32, i.hp)

func walls() -> void:
	var s := duel("ally", "corp")
	var hq: Ent = of(s, 0, "ally_hq")[0]
	give(s, 0, "ally_barracks", hq.pos + Vector2(0, 9))
	run(s, 0.2)
	var w: Ent = of(s, 0, "ally_worker")[0]
	for i in 3:
		var c := place(s, 0, "ally_wall", hq.pos + Vector2(-9, 3))
		s.command(0, {"c": "build", "type": "ally_wall", "x": c.x, "y": c.y, "ids": [w.id]})
	run(s, 30)
	var n := of(s, 0, "ally_wall").filter(func(e: Ent) -> bool: return e.state == Ent.READY).size()
	ok("one engineer builds the row to the end", n == of(s, 0, "ally_wall").size() and n >= 2, n)

## The network: a copy that gets only orders and sums goes the same way as the host.
func follow() -> void:
	var slots := [{"faction": "corp", "bot": "hard"}, {"faction": "ally", "bot": "hard"}, {"faction": "col", "bot": "hard"}]
	var host := Sim.new().setup("canyons", slots, 11)
	host.logging = true
	var copy := Sim.new().setup("canyons", slots, 11)
	copy.bots.clear()
	var parted := -1
	for i in 1800:
		host.step()
		copy.step(host.log.slice(0, host.split), host.log.slice(host.split))
		host.log.clear()
		if parted < 0 and i % 20 == 0 and Sim.parted(host.sums(), copy.sums()): parted = i
	ok("three minutes of three bots, the copy has not parted", parted < 0, parted)
	for e: Ent in copy.ents.values():                             # as if another processor had counted
		if e.is_unit: e.pos += Vector2(0.3, 0.1)
	ok("a difference is noticed", Sim.parted(host.sums(), copy.sums()))
	var t0 := Time.get_ticks_usec()
	var d := host.snapshot()
	d.erase("known")
	var b := var_to_bytes(d).compress(FileAccess.COMPRESSION_DEFLATE)
	var t1 := Time.get_ticks_usec()
	copy.sync(bytes_to_var(b.decompress_dynamic(20000000, FileAccess.COMPRESSION_DEFLATE)))
	var t2 := Time.get_ticks_usec()
	ok("after the state of the host they are the same", not Sim.parted(host.sums(), copy.sums()), "%d things, %d KB, pack %.1f ms, apply %.1f ms" % [host.ents.size(), b.size() / 1024, (t1 - t0) / 1000.0, (t2 - t1) / 1000.0])
	for i in 600:
		host.step()
		copy.step(host.log.slice(0, host.split), host.log.slice(host.split))
		host.log.clear()
	ok("and go on together", not Sim.parted(host.sums(), copy.sums()))

func three() -> void:
	var s := Sim.new().setup("canyons", [{"faction": "corp"}, {"faction": "ally"}, {"faction": "col"}], 5)
	run(s, 1)
	for e: Ent in s.ents.values():
		if e.owner == 1: e.hp = 0
	run(s, 0.3)
	ok("one is out, the match goes on", not s.players[1].alive and s.winner < 0)
	for e: Ent in s.ents.values():
		if e.owner == 2: e.hp = 0
	run(s, 0.3)
	ok("the last one wins", s.winner == 0)

## A match at the seventh minute: the bot of side a knows the base of the other.
func late(a: String, b: String) -> Sim:
	var s := game(a, b, ["normal", ""])
	s.tick = 4200
	s.time = 420.0
	s.storm_at = 5000.0
	s.storm_end = 5050.0
	var hq: Ent = of(s, 1, b + "_hq")[0]
	s.memory[0][hq.id] = {"type": hq.type, "pos": hq.pos, "owner": 1}
	return s

func hunt() -> void:
	var s := late("corp", "col")
	var hq: Ent = of(s, 0, "corp_hq")[0]
	for i in 4: unit(s, 0, "corp_drone", hq.pos + Vector2(6 + i, 6))
	var n := of(s, 1, "col_worker").size()
	var most := 0
	for i in 60:
		run(s, 1)
		most = maxi(most, of(s, 0, "corp_drone").filter(func(e: Ent) -> bool: return e.ord == Ent.ATTACK and s.ent(e.tid) != null and s.ent(e.tid).worker()).size())
	ok("drones chase the workers", most >= 3, most)
	ok("and kill some", of(s, 1, "col_worker").size() < n, [n, of(s, 1, "col_worker").size()])

func landing() -> void:
	var s := late("ally", "corp")
	var hq: Ent = of(s, 0, "ally_hq")[0]
	var there: Vector2 = of(s, 1, "corp_hq")[0].pos
	var ship := unit(s, 0, "ally_lander", hq.pos + Vector2(7, 7))
	for i in 8: unit(s, 0, "ally_infantry", hq.pos + Vector2(5 + i % 4, 9 + i / 4))
	var most := 0
	var near := INF
	for i in 110:
		run(s, 1)
		if s.ent(ship.id) == null: break
		most = maxi(most, ship.load.size())
		if most > 0 and ship.load.is_empty():
			near = ship.pos.distance_to(there)
			break
	ok("infantry gets into the lander", most >= 6, most)
	ok("and gets out behind the enemy base", near < 14.0, near)

func passes() -> void:
	var s := late("col", "corp")
	s.exp[0].fill(1)
	var b: Bot = s.bots[0]
	b.step()
	var p: Array = b._passes()
	ok("narrow places are found", p.size() >= 2, p)
	ok("they are narrow and not at home", p.all(func(q: Vector2) -> bool: return not s.blocked_at(q) and q.distance_to(b.home()) > 10.0))
	var hq: Ent = of(s, 0, "col_hq")[0]
	unit(s, 0, "col_miner", hq.pos + Vector2(6, 6))
	s.players[0].iron = 900.0
	run(s, 90)
	ok("mines lie there", s.mines.filter(func(m: Dictionary) -> bool: return b.st.passes.any(func(q: Vector2) -> bool: return q.distance_to(m.pos) < 4.0)).size() >= 2, s.mines.map(func(m: Dictionary) -> String: return "%s %.1f" % [m.pos, b.st.passes.reduce(func(a: float, q: Vector2) -> float: return minf(a, q.distance_to(m.pos)), 99.0)]))

func long(from: Vector2, way: PackedVector2Array) -> float:
	var l := from.distance_to(way[0])
	for i in range(1, way.size()): l += way[i - 1].distance_to(way[i])
	return l

func gate() -> void:
	var s := late("ally", "corp")
	s.exp[0].fill(1)
	var b: Bot = s.bots[0]
	b.step()
	var c := b._to_centre()
	var out := s._free_near(b.home() + c * 24.0)
	var free := long(b.home() + c * 6.0, s._find(b.home() + c * 6.0, out))
	for k in [3.4, -3.4, 5.4, -5.4, 7.4, -7.4]:
		var q := b.home() + c * 15.0 + c.orthogonal() * float(k)
		if s.can_place(0, "ally_wall", b._cell("ally_wall", q)) == "": s._add_building(0, "ally_wall", b._cell("ally_wall", q), Ent.READY)
	var n := of(s, 0, "ally_wall").size()
	var now := long(b.home() + c * 6.0, s._find(b.home() + c * 6.0, out))
	ok("walls stand and the gate is open", n >= 2 and now < free + 2.0, [n, free, now])
	var t := unit(s, 0, "ally_tank", b.home() + c * 9.0)
	s.bots.clear()
	s.command(0, {"c": "move", "ids": [t.id], "x": (b.home() + c * 24.0).x, "y": (b.home() + c * 24.0).y})
	run(s, 14)
	ok("a tank drives through", t.pos.distance_to(b.home()) > 18.0, t.pos.distance_to(b.home()))
