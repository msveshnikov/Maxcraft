extends SceneTree
## When does the bot come to a player who does nothing: -s tests/newbie.gd -- <seed> <level> <faction of the player>
## Prints the time of the first shot at the player, how many came, and the time of the defeat.

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var seed_ := int(a[0])
	var i := seed_ % 3
	var j := (i + 1 + seed_ / 3 % 2) % 3
	var slots := [{"faction": ""}, {"faction": ""}, {"faction": ""}]
	slots[i] = {"faction": a[2], "bot": ""}
	slots[j] = {"faction": "col" if a[2] == "corp" else "corp", "bot": a[1]}
	var s := Sim.new().setup("craters", slots, seed_)
	var first := -1.0
	var many := 0
	while s.winner < 0 and s.time < 1200.0:
		s.step()
		for e in s.events:
			if e.e == "shot" and e.owner == j and first < 0.0:
				first = s.time
		if first > 0.0 and absf(s.time - first - 15.0) < 0.05:
			for e: Ent in s.ents.values():
				if e.owner == j and e.is_unit and not e.worker() and e.pos.distance_to(Vector2(s.players[i].start[0], s.players[i].start[1])) < 22.0:
					many += 1
	print("NEW,%s,%s,seed %d,first shot %d:%02d,came %d,defeat %d:%02d" % [a[1], a[2], seed_, int(first) / 60, int(first) % 60, many, int(s.time) / 60, int(s.time) % 60])
	quit()
