extends SceneTree
## Cost of the parts of a tick with 150 units in one fight.  godot --headless --path . -s tests/tick_cost.gd
func _init() -> void:
	var s := Sim.new().setup("canyons", [{"faction": "corp"}, {"faction": "col"}, {"faction": ""}], 3)
	for i in 75:
		s._add_unit(0, ["corp_robot", "corp_exo"][i % 2], s._free_near(Vector2(51 + i % 10, 56 + i / 10)))
		s._add_unit(1, ["col_militia", "col_buggy", "col_sniper"][i % 3], s._free_near(Vector2(64 + i % 10, 56 + i / 10)))
	for e: Ent in s.ents.values(): e.hp *= 20.0
	var t := {}
	var add := func(n: String, f: Callable) -> void:
		var a := Time.get_ticks_usec()
		f.call()
		t[n] = t.get(n, 0) + Time.get_ticks_usec() - a
	var worst := 0
	for k in 200:
		if k == 100: s.command(0, {"c": "move", "ids": s.ents.values().filter(func(e: Ent) -> bool: return e.owner == 0 and e.is_unit).map(func(e: Ent) -> int: return e.id), "x": 60.0, "y": 80.0})
		var a := Time.get_ticks_usec()
		s.events.clear(); s.tick += 1; s.time = s.tick * Sim.DT; s._path_cache.clear()
		add.call("energy", s._energy); add.call("hash", s._rehash)
		add.call("units", func() -> void:
			for e: Ent in s.ents.values():
				if e.is_unit and e.hp > 0.0: s._unit(e))
		add.call("paths", s._paths); add.call("push", s._push_apart)
		add.call("see", func() -> void:
			for i in 3:
				if s.tick % 3 == i: s._see(i))
		add.call("bury", s._bury)
		worst = maxi(worst, Time.get_ticks_usec() - a)
	for n: String in t: print("%-8s %.2f ms" % [n, t[n] / 200000.0])
	print("worst %.1f ms" % (worst / 1000.0))
	quit()
