extends SceneTree
## Bot against bot without graphics: godot --headless --path . -s tests/bots.gd -- <seed> [minutes] [level0] [level1]
## Prints one CSV line per match and, with "v", a line per minute.

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var seed_ := int(a[0]) if a.size() > 0 else 1
	var limit := float(a[1]) if a.size() > 1 else 30.0
	var l0: String = a[2] if a.size() > 2 else "normal"
	var l1: String = a[3] if a.size() > 3 else "normal"
	Defs.load_all()
	Defs.bot.levels["plain"] = Defs.bot.levels.normal.duplicate()      # the same without the tricks, to compare
	Defs.bot.levels.plain.erase("tricks")
	for l: String in [l0, l1]:                                          # "no-key-grow" = normal without these parts of the clever play
		if l.begins_with("no-"): Defs.bot.levels[l] = Defs.bot.levels.normal.merged({"off": Array(l.split("-")).slice(1)}, true)
	var spots := [0, 1, 2]
	var r := RandomNumberGenerator.new()
	r.seed = seed_
	var i := r.randi() % 3
	var j := (i + 1 + r.randi() % 2) % 3
	var slots := [{"faction": ""}, {"faction": ""}, {"faction": ""}]
	var sides := (a[4] if a.size() > 4 else "corp+col").split("+")
	slots[i] = {"faction": sides[0], "bot": l0}
	slots[j] = {"faction": sides[1], "bot": l1}
	if sides.size() > 2:
		slots[3 - i - j] = {"faction": sides[2], "bot": l0}
	var s := Sim.new().setup(OS.get_environment("MAP") if OS.get_environment("MAP") != "" else "canyons", slots, seed_)
	var made := {}
	var worst := 0
	var most := 0
	var t0 := Time.get_ticks_msec()
	while s.winner < 0 and s.time < limit * 60.0:
		var t1 := Time.get_ticks_usec()
		s.step()
		worst = maxi(worst, Time.get_ticks_usec() - t1)
		for e in s.events:
			if e.e in ["born", "built"]:
				made[e.type] = made.get(e.type, 0) + 1
			if e.e in ["studied", "unload", "mine", "boom"]:
				made["*" + e.e] = made.get("*" + e.e, 0) + 1
			if e.e == "shot" and e.type == "corp_drone":
				var t := s.ent(e.t)
				if t != null and t.worker(): made["*hunt"] = made.get("*hunt", 0) + 1
			if a.has("v") and e.e == "born" and s.ents.size() > 400: print("many")
		if s.tick % 600 == 0:
			most = maxi(most, s.ents.size())
			if a.has("v"):
				var line := "%2d min" % int(s.time / 60)
				for p in ([i, j] if sides.size() < 3 else [i, j, 3 - i - j]):
					var u := 0
					var w := 0
					var b := 0
					for e: Ent in s.ents.values():
						if e.owner == p:
							if e.worker(): w += 1
							elif e.is_unit: u += 1
							else: b += 1
					var pl := s.players[p]
					line += " | %-4s fe %4d ice %4d  en %3d/%3d  work %2d army %2d bld %2d  kills %3d" % [pl.faction, pl.iron, pl.ice, pl.used, pl.cap, w, u, b, pl.killed]
				print(line)
	var ms := Time.get_ticks_msec() - t0
	print("CSV,%s,%d,%s,%.1f,%s,%s,most %d,tick %.2f ms,worst %.0f ms,%s" % [OS.get_environment("MAP") if OS.get_environment("MAP") != "" else "canyons", seed_, s.players[s.winner].faction if s.winner >= 0 else "draw", s.time / 60.0, l0, l1, most, float(ms) / s.tick, worst / 1000.0, str(made).replace(",", ";")])
	quit()
