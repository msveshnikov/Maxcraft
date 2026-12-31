extends Node
## The campaign by itself: --storytest=film --key=1a [--shot=2 --at=0.45 --turn=0,90]: pictures of the shots; --storytest=play --n=1 [--route=col]: plays a mission
## without drawing; --storytest=ui: the pages and windows. Pictures: renders/game/story_*.jpg
var main: Node
var f: Film
var b: Battle

func _ready() -> void:
	main = get_parent()
	App.seen_help = true
	App.vol_voice = 0.0 if App.args.has("mute") else App.vol_voice
	DirAccess.make_dir_recursive_absolute("res://renders/game")
	await get_tree().process_frame
	await call("t_" + App.args.storytest)
	print("STORY DONE")
	get_tree().quit()

func pic(n: String) -> void:
	for i in 2: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("res://renders/game/story_%s.jpg" % n, 0.9)

func jump(sec: float) -> void:
	for i in int(sec * 10):
		f.t += 0.1
		for a: Array in f._acts:
			if a[0] >= 0.0 and f.t >= a[0]:
				a[0] = -1.0
				a[1].call()
		if f.now.has("tick"): f.now.tick.call(f.t, 0.1)
		f.s.step()
		b._after_tick()
		b.world.frame(0.5, 0.1)

func t_film() -> void:
	for key: String in (App.args.key.split(",") if App.args.has("key") else Film.MAP.keys()):
		f = await main._film(key, key)
		b = f.b
		for i in 4: await get_tree().process_frame
		if main._cloth == null: for c in main.get_children(): if c is CanvasLayer: c.queue_free()
		for k in f.shots.size():
			if App.args.has("shot") and int(App.args.shot) != k: continue
			f.i = k - 1
			f.talk.stop()
			f._next()
			f._black.color.a = 0.0
			var long := f.long
			jump(long * (0.45 if not App.args.has("at") else float(App.args.at)))
			f.set_process(false)
			b.set_process(false)
			b.world.frame(0.5, 0.05)
			f._black.color.a = 0.0
			f._cam(0.0)
			if f._holo.visible:
				f.set_process(true)
				await get_tree().process_frame
				f.set_process(false)
			for az: String in App.args.get("turn", "").split(",", false):       # the same shot from other sides
				f.now.a[2] = float(az)
				f.now.z[2] = float(az)
				f._cam(0.0)
				await pic("%s_%d_%s" % [key, k, az])
			await pic("%s_%d" % [key, k])
			print(key, " ", k, " long ", snappedf(long, 0.1), " ", f.now.lines)
			f.set_process(true)
			b.set_process(true)

# ---------------------------------------------------------------- a mission played by a machine: an ordinary bot for the economy, the army goes to the goals

var m: Mission
var brain: Bot
var went := false

func t_play() -> void:
	var n := int(App.args.get("n", "1"))
	var route: String = App.args.get("route", "col")
	Story.load_all()
	Defs.bot.levels["me"] = Defs.bot.levels[App.args.get("as", "normal")].duplicate()
	Defs.bot.levels.me.peace = 99999
	Defs.bot.levels.me.wave_first = 999
	b = Battle.new()
	add_child(b)
	Mission.begin(b, n, route, int(App.args.get("seed", "5")))
	b.set_process(false)
	m = b.story
	App.coach = false
	var s := b.sim
	s.players[m.me].bot = "me"
	brain = Bot.new().setup(s, m.me)
	s.bots.append(brain)
	var limit := float(App.args.get("limit", "1800"))
	var said := []
	m.talk.began.connect(func(l: String) -> void: said.append("%s@%d" % [l, int(s.time)]))
	var report := 0.0
	while s.time < limit and s.winner < 0:
		s.step()
		b._after_tick()
		m.talk._process(0.1)
		m._process(0.1)
		if s.tick % 30 == 0: _command(n, route)
		if s.time >= report:
			report += float(App.args.get("every", "60"))
			print("%4d iron %d ice %d mine %d  foes %d  goals %s" % [int(s.time), s.players[m.me].iron, s.players[m.me].ice, _army().size(), m.fighters(m.foe, Vector2(96, 96), 999.0).size(), m.st.goals.map(func(g: Dictionary) -> String: return ("+" if g.done else "") + g.k + " " + g.x)])
			if App.args.has("where"):
				var kinds := {}
				for e: Ent in s.ents.values():
					if e.owner == m.me: kinds[e.def.id if e.def.has("id") else e.type] = kinds.get(e.def.id if e.def.has("id") else e.type, 0) + 1
				print("     ", kinds, " foes at home ", m.fighters(m.foe, m.start_of(m.me), 26.0).map(func(e: Ent) -> String: return "%s %s" % [e.type, e.pos.round()]))
		if App.args.has("save") and int(s.time) == int(App.args.save) and s.tick % 10 == 0:
			_resave()
			s = b.sim
			brain = s.bots.filter(func(x: Bot) -> bool: return x.pid == m.me)[0]
			m.talk.began.connect(func(l: String) -> void: said.append("%s@%d" % [l, int(s.time)]))
		if s.tick % 300 == 0: await get_tree().process_frame
	print("RESULT mission %d %s as %s: %s at %d:%02d  %s" % [n, route, App.args.get("as", "normal"), "WON" if s.winner == m.me else ("LOST " + m.why if s.winner >= 0 else "TIME"), int(s.time) / 60, int(s.time) % 60, " ".join(said)])

## Save and load in the middle: the mission goes on.
func _resave() -> void:
	var d: Dictionary = bytes_to_var(var_to_bytes(b.snapshot()))
	b.queue_free()
	b = Battle.new()
	add_child(b)
	b.resume(d)
	b.set_process(false)
	m = b.story
	print("LOADED ", m.st.goals.size(), " energy ", b.view.me().used, " / ", b.view.me().cap)

func _army() -> Array: return m.fighters(m.me, Vector2(96, 96), 999.0)

func _go(us: Array, p: Vector2) -> void:
	var ids := us.filter(func(e: Ent) -> bool: return e.foe == 0 and (e.ord == Ent.IDLE or e.dest.distance_to(p) > 6.0) and e.pos.distance_to(p) > 4.0).map(func(e: Ent) -> int: return e.id)
	if ids.size() > 0: b.sim.command(m.me, {"c": "amove", "ids": ids, "x": p.x, "y": p.y})

func _build(type: String, p: Vector2, r := 9) -> bool:
	if b.view.can_afford(type) != "": return false
	for k in r * 3:
		for a in maxi(k * 4, 1):
			var c := b._cell(type, p + Vector2.from_angle(TAU * a / maxf(k * 4, 1)) * k * 0.5)
			if b.view.can_place(type, c) == "":
				return b.sim.command(m.me, {"c": "build", "type": type, "x": c.x, "y": c.y, "ids": []}) == ""
	return false

func _command(n: int, route: String) -> void:
	var a := _army()
	for e: Ent in a: if not brain.st.get("guard", []).has(e.id): brain.st.guard = brain.st.get("guard", []) + [e.id]
	var home := m.start_of(m.me)
	if m.cfg.get("nobase", false): home = Vector2(-99, -99)
	var to: Array = m.target() if n < 6 else m.st.marks.values().filter(func(x: Array) -> bool: return x[3] == "foe").map(func(x: Array) -> Vector2: return Vector2(x[0], x[1]))
	to.sort_custom(func(x: Vector2, y: Vector2) -> bool: return x.distance_to(home) < y.distance_to(home))
	var big := int(App.args.get("squad", "16" if n == 18 else "10"))
	var guests := m.fighters(m.foe, home, 24.0)
	if guests.size() > 0 and not n in [4, 20, 24]:
		for e: Ent in a: e.foe = 0 if e.pos.distance_to(home) > 30.0 else e.foe
		_go(a, guests[0].pos)
		return
	match n:
		1:
			if m.st.goals.any(func(g: Dictionary) -> bool: return g.k == "well") and not m.is_done("well"):
				_build("col_borehole", Mission.v2(m.cfg.well), 1)
			if to.size() > 0 and (a.size() >= big or went):
				went = a.size() > 3
				_go(a, to[0])
		2:
			if m.st.once.has("open"):
				var near := Vector2.INF
				for q: Dictionary in m.st.squads: near = Vector2(q.x, q.y)
				if near != Vector2.INF: _go(a, near)
			else:
				var v: Array = m.st.v.filter(func(x: Dictionary) -> bool: return not x.got)
				if v.size() > 0 and (a.size() >= big or went):
					went = a.size() > 3
					_go(a, Vector2(v[0].x, v[0].y))
		3:
			for i in 3:
				if m.st.on[i] != 0: continue
				var p := Mission.v2(m.cfg.places[i])
				var scouts := m.sim.ents.values().filter(func(e: Ent) -> bool: return e.owner == m.me and e.worker())
				if not b.view.explored(p) and scouts.size() > 0: b.sim.command(m.me, {"c": "move", "ids": [scouts[0].id], "x": p.x, "y": p.y})
				elif not _build("corp_reactor", p, 11): if m.fighters(m.me, p, 99.0).size() >= 0 and not m.sim.ents.values().any(func(e: Ent) -> bool: return e.type == "corp_depot" and e.pos.distance_to(p) < 12.0): _build("corp_depot", p, 9)
				break
			var on: Array = m.st.on.filter(func(x: int) -> bool: return x != 0)
			_go(a, m.sim.ents[on[-1]].pos if on.size() > 0 else home + Vector2(0, 9))
		4:
			_go(a, Mission.v2(m.cfg.gate) + Vector2(0, -1))
			if b.view.me().iron > 220 and m.have(m.me, "col_turret").size() < 6: _build("col_turret", Mission.v2(m.cfg.gate), 9)
		5:
			if m.st.once.has("in"): _go(a, Vector2(96, 103))
			elif to.size() > 0 and (a.size() >= big or went):
				went = a.size() > 4
				_go(a, to[0] if route == "col" else Vector2(96, 103))
			if route == "corp" and m.st.once.has("hi") and a.size() > big and m.have(m.me, "corp_server").filter(func(e: Ent) -> bool: return e.pos.distance_to(Vector2(96, 96)) < 13.0).is_empty():
				if not _build("corp_server", Vector2(96, 96), 11) and not m.sim.ents.values().any(func(e: Ent) -> bool: return e.owner == m.me and e.type == "corp_depot" and e.pos.distance_to(Vector2(96, 96)) < 14.0): _build("corp_depot", Vector2(96, 90), 12)

		6, 9:
			if n == 6:                                            # hands to the ice, and not too many rifles
				var w: Array = m.sim.ents.values().filter(func(e: Ent) -> bool: return e.owner == m.me and e.worker())
				var ice: Array = b.view.fields().filter(func(f: Dictionary) -> bool: return f.type == "ice" and f.pos.distance_to(home) < 16.0)
				b.sim.players[m.me].bot = "me"
				if a.size() >= 16 and ice.size() > 0:
					b.sim.bots.erase(brain)
					var k := 0
					for e: Ent in w:
						if not e.has_meta("ice") and k < w.size() * 3 / 4:
							e.set_meta("ice", true)
							b.sim.command(m.me, {"c": "mine", "ids": [e.id], "r": ice[k % ice.size()].i})
						k += 1
				elif a.size() < 9 and not b.sim.bots.has(brain): b.sim.bots.append(brain)
			_go(a, _threat(m.sim.ents[m.st.ship].pos, 26.0))
		7:
			var left: Array = m.st.camps.filter(func(c: Dictionary) -> bool: return not c.done)
			var on := m.alive(m.st.carts)
			if on.size() > 0: _go(a, _threat(m.sim.ents[on[0]].pos, 30.0))
			elif left.size() > 0 and (a.size() >= big or went):
				went = a.size() > 3
				_go(a, Vector2(left[0].x, left[0].y))
		8:
			if m.st.leya != 0:                                       # back the same way: the squad first, she comes when it is quiet
				var l: Ent = m.sim.ents[m.st.leya]
				var way := [[134, 131], [98, 150], [72, 140], [44, 125], m.cfg.exit]
				if _back == 0: _back = 1
				while _back < way.size() and a.filter(func(e: Ent) -> bool: return e.pos.distance_to(Mission.v2(way[_back - 1])) < 8.0).size() * 2 > a.size() and m.theirs(l.pos, 18.0).is_empty(): _back += 1
				var p := Mission.v2(way[_back - 1])
				_go(a, _threat(l.pos, 18.0) if m.theirs(l.pos, 18.0).size() > 0 else p)
				var rear: Vector2 = Mission.v2(m.cfg.exit) if a.is_empty() or _back == way.size() and l.pos.distance_to(p) < 30.0 else a[a.size() / 2].pos
				if m.theirs(l.pos, 15.0).is_empty(): b.sim.command(m.me, {"c": "move", "ids": [l.id], "x": rear.x, "y": rear.y})
				else: b.sim.command(m.me, {"c": "stop", "ids": [l.id]})
			else:
				var way := [[47, 97], [44, 125], [72, 140], [98, 150], [134, 131], [150, 129]]
				var doc := m.have(m.me, "ally_scientist")
				while _leg < way.size() - 1 and a.filter(func(e: Ent) -> bool: return e.pos.distance_to(Mission.v2(way[_leg])) < 7.0).size() * 2 > a.size() and m.theirs(Mission.v2(way[_leg]), 12.0).is_empty(): _leg += 1
				_go(a, Mission.v2(way[_leg]))
				if doc.size() > 0 and a.size() > 0: b.sim.command(m.me, {"c": "move", "ids": [doc[0].id], "x": a[0].pos.x, "y": a[0].pos.y})
		11:
			var s: Ent = m.sim.ents.get(m.st.seven)
			if s == null: return
			var x := m.st.stores.filter(func(q: Dictionary) -> bool: return not q.got) as Array
			var p := Vector2(x[0].x, x[0].y) if x.size() > 0 else Mission.v2(m.cfg.exit)
			_go(a, p)
			var safe: bool = m.theirs(p, 13.0).is_empty()
			var q: Vector2 = p if safe else (a[0].pos if a.size() > 0 else p)
			b.sim.command(m.me, {"c": "move", "ids": [s.id], "x": q.x, "y": q.y})
		12:
			var x: Array = m.st.f.filter(func(q: Dictionary) -> bool: return not q.mine)
			if x.size() == 0:
				for q: Dictionary in m.st.f:
					if m.theirs(Vector2(q.x, q.y), 14.0).size() > 0: _go(a, Vector2(q.x, q.y))
			elif a.size() >= big or went:
				went = a.size() > 4
				_go(a, Vector2(x[0].x, x[0].y))
		13:
			_go(a, Vector2(96, 116) if m.st.carts.is_empty() else (Vector2(m.st.carts[0].x, m.st.carts[0].y)))
		14:
			var men := a.filter(func(e: Ent) -> bool: return e.infantry())
			for d in m.have(m.me, "col_den"): if d.queue.size() < 2: b.sim.command(m.me, {"c": "train", "b": d.id, "u": "col_militia"})
			if to.size() > 0 and (men.size() >= big or went):
				went = men.size() > 4
				_go(men, to[0])
		16:
			var l: Ent = m.sim.ents.get(m.st.lab)
			if l == null: return
			var p := Mission.v2(m.cfg.sources[m.st.src])
			if a.size() >= big or went or m.st.src == 0:
				went = true
				_go(a, p)
				var q: Vector2 = p if m.theirs(p, 13.0).is_empty() and a.any(func(e: Ent) -> bool: return e.pos.distance_to(p) < 9.0) else a[0].pos if a.size() > 0 else l.pos
				if m.theirs(l.pos, 9.0).is_empty() or q == p: b.sim.command(m.me, {"c": "move", "ids": [l.id], "x": q.x, "y": q.y})
		17:
			var p := Vector2(m.st.x, m.st.y)
			var men: Array = m.sim.ents.values().filter(func(e: Ent) -> bool: return e.owner == m.me and e.worker() and not e.inside)
			men.sort_custom(func(x: Ent, y: Ent) -> bool: return x.pos.distance_to(p) < y.pos.distance_to(p))
			var n_ := clampi(men.size() - 6, mini(5, men.size()), 12)
			for e: Ent in men.slice(0, n_):
				if e.pos.distance_to(p) > 5.0: b.sim.command(m.me, {"c": "move", "ids": [e.id], "x": p.x, "y": p.y})
			_go(a, _threat(p, 24.0))
		18:
			var h: Ent = m.sim.ents.get(m.st.h)
			if h == null: return
			if m.st.mine:
				_go(a, _threat(h.pos, 15.0))
				b.sim.command(m.me, {"c": "move", "ids": [h.id], "x": m.cfg.home[0], "y": m.cfg.home[1]})
			elif m.st.stop:
				for e: Ent in a.slice(0, 5): b.sim.command(m.me, {"c": "amove", "ids": [e.id], "x": h.pos.x, "y": h.pos.y})
			elif a.size() >= big or went:
				went = true
				_go(a, h.pos)
				var free: Array = a.filter(func(e: Ent) -> bool: return e.pos.distance_to(h.pos) < 10.0)
				if m.theirs(h.pos, 12.0).size() <= 1: for e: Ent in free: b.sim.command(m.me, {"c": "attack", "ids": [e.id], "t": h.id})
		19: _go(a, Mission.v2(m.cfg.centre))
		20:
			var c := Mission.v2(m.cfg.centre)
			if m.st.once.has("full"):
				var ids := m.sim.ents.values().filter(func(e: Ent) -> bool: return e.owner == m.me and e.is_unit and e.pos.distance_to(c) < 22.0).map(func(e: Ent) -> int: return e.id)
				if ids.size() > 0: b.sim.command(m.me, {"c": "move", "ids": ids, "x": home.x, "y": home.y})
				return
			_go(a, _threat(c, 22.0))
			if m.have(m.me, "ally_reactor").filter(func(e: Ent) -> bool: return e.pos.distance_to(c) < 12.0).size() < 3: _build("ally_reactor", c + Vector2(0, -4), 8)
			elif b.view.me().iron > 300: _build("ally_turret", c, 10)
		22:
			for q: Dictionary in m.st.camps:
				if q.state == 0:
					_go(a, _threat(Vector2(q.x, q.y), 20.0))
					break
		24:
			var c := Mission.v2(m.cfg.lines[m.st.line])
			_go(a, c)
			if b.view.me().iron > 250: _build("ally_turret", c, 7)
		_:
			if to.size() > 0 and (a.size() >= big or went):
				went = a.size() > 4
				_go(a, to[0])

var _leg := 0
var _back := 0

## The nearest enemy to that place, else the place.
func _threat(p: Vector2, r: float) -> Vector2:
	var t := m.theirs(p, r)
	t.sort_custom(func(x: Ent, y: Ent) -> bool: return x.pos.distance_to(p) < y.pos.distance_to(p))
	return t[0].pos if t.size() > 0 else p

# ---------------------------------------------------------------- the pages and the windows, the way a player goes through them

var tag := ""

## Many ticks at once, then some frames as usual.
func _run(sec: float) -> void:
	b = main._now
	m = b.story
	b.set_process(false)
	for i in int(sec * 10):
		if b.sim.winner >= 0: break
		b.sim.step()
		b._after_tick()
		m.talk._process(0.1)
		m._process(0.1)
		if i % 100 == 0: await get_tree().process_frame
	b.set_process(true)
	for i in 6: await get_tree().process_frame

func _press(key: String) -> void:
	for x in main.find_children("*", "Control", true, false):
		if x is Btn and x.is_visible_in_tree() and x.text == tr(key):
			x.pressed.emit()
			return
	print("NO BUTTON ", key, main.find_children("*", "Control", true, false).filter(func(x: Node) -> bool: return x is Btn).size())

func _wait_for(c: Callable) -> void:
	for i in 600:
		if c.call() and main._cloth == null: break
		await get_tree().process_frame
	for i in 8: await get_tree().process_frame
	print("  now ", main._now.get_script().get_global_name())

func t_ui() -> void:
	tag = "ui%s_%s_" % ["t" if App.touch else "", App.args.get("lang", "ru")]
	App.coach = true
	get_viewport().warp_mouse(get_viewport().get_visible_rect().size / 2)
	if App.args.get("only", "") == "choice":
		await _choice()
		return
	if App.args.get("only", "") == "missions":
		await _missions()
		return
	main.menu()
	await _wait_for(func() -> bool: return main._now is Menu)
	await pic(tag + "menu")
	_press("story_menu")
	for i in 4: await get_tree().process_frame
	await pic(tag + "page1")
	_press("start")
	await _wait_for(func() -> bool: return main._now is Film)
	await pic(tag + "film")
	var area := get_viewport().get_visible_rect()
	print("skip button ", main._now._skip.get_global_rect(), " on the screen ", area.encloses(main._now._skip.get_global_rect()))
	_press("film_skip")
	await _wait_for(func() -> bool: return main._now is Battle)
	await _run(4.0)
	await pic(tag + "m1_talk")
	await _run(25.0)
	b.select([m.have(m.me, "col_den")[0].id] if m.have(m.me, "col_den").size() > 0 else [b.sim.ents.values().filter(func(e: Ent) -> bool: return e.owner == m.me)[0].id])
	await pic(tag + "m1_goals")
	b.hud.pause(true)
	for i in 4: await get_tree().process_frame
	await pic(tag + "pause")
	b.hud.pause(false)
	App.save_match(b.snapshot())                      # (--clean itself keeps nothing)
	main.menu()
	await _wait_for(func() -> bool: return main._now is Menu)
	await pic(tag + "menu_saved")
	_press("continue")
	await _wait_for(func() -> bool: return main._now is Battle)
	await _run(2.0)
	await pic(tag + "resumed")
	m.lose("lose_base")
	for i in 90: await get_tree().process_frame
	await pic(tag + "lost")
	_press("again")
	await _wait_for(func() -> bool: return main._now is Battle and main._now != b)
	await _run(3.0)
	m.win()
	for i in 90: await get_tree().process_frame
	await pic(tag + "won")
	_press("story_next")
	await _wait_for(func() -> bool: return main._now is Film)
	main._now.end()
	await _wait_for(func() -> bool: return main._now is Menu)
	await pic(tag + "page2")
	print("done ", App.story_done, " saved match ", App.has_match())
	await _missions()
	await _choice()

## The page of every campaign, half passed; the choice of the last one and what follows its end.
func t_pages() -> void:
	tag = "pg%s_%s_" % ["t" if App.touch else "", App.args.get("lang", "ru")]
	App.story_done = [5, 5, 3, 0, 4]
	App.story_ends = ["col", "ally"]
	main.menu()
	await _wait_for(func() -> bool: return main._now is Menu)
	for c in 5:
		main._now.campaign(c * 5 + mini(App.story_done[c] + 1, 5))
		for i in 4: await get_tree().process_frame
		await pic(tag + str(c + 1))
	main.story(25)
	await _wait_for(func() -> bool: return main._now is Film)
	var f1: Film = main._now
	f1.i = f1.shots.size() - 1
	f1._next()
	for i in 20: await get_tree().process_frame
	await pic(tag + "choice")
	if App.args.get("only", "") == "pages": return
	f1.chosen.emit("ally")
	await _wait_for(func() -> bool: return main._now is Battle)
	await _run(6.0)
	await pic(tag + "m25")
	m.win()
	for i in 90: await get_tree().process_frame
	await pic(tag + "won")
	_press("story_next")
	await _wait_for(func() -> bool: return main._now is Film)
	main._now.end()
	await _wait_for(func() -> bool: return main._now is Menu)
	await pic(tag + "after")
	print("done ", App.story_done, App.story_ends)
	for n in [6, 11, 16, 21]:                         # every campaign goes from its film to its first mission, and from its end to the second
		main.story(n)
		await _wait_for(func() -> bool: return main._now is Film)
		main._now.end()
		await _wait_for(func() -> bool: return main._now is Battle)
		await _run(5.0)
		await pic(tag + "m%d" % n)
		m.win()
		for i in 90: await get_tree().process_frame
		_press("story_next")
		await _wait_for(func() -> bool: return main._now is Film)
		main._now.end()
		await _wait_for(func() -> bool: return main._now is Menu)
	print("done ", App.story_done, App.story_ends)

func _missions() -> void:
	for k in [[2, "col", 6.0], [3, "corp", 30.0], [4, "col", 60.0], [5, "ally", 6.0]]:
		main.mission(k[0], k[1])
		var old: Node = main._now
		await _wait_for(func() -> bool: return main._now is Battle and main._now != old)
		await _run(k[2])
		await pic(tag + "m%d" % k[0])

func _choice() -> void:
	App.story_done[0] = 4
	main.story(5)
	await _wait_for(func() -> bool: return main._now is Film)
	f = main._now
	f.i = f.shots.size() - 1
	f._next()
	for i in 20: await get_tree().process_frame
	await pic(tag + "choice")

# ---------------------------------------------------------------- the faces: rows of heroes, columns of mouths

func t_face() -> void:
	Story.load_all()
	var shapes := [Vector2(0, 0), Vector2(0.35, 0.0), Vector2(0.7, 0.0), Vector2(1, 0), Vector2(0.35, 1), Vector2(0.4, -1)]
	for h: String in App.args.get("who", "nora,stepan,gromov,iris,vance").split(","):
		var all: Array[Bust] = []
		for i in shapes.size():
			var x := Bust.new().setup(700)
			add_child(x)
			x.position = Vector2(i % 3 * 426, i / 3 * 360)
			x.size = Vector2(426, 360)
			x.show_hero(h)
			x.set_process(false)
			x._mat.set_shader_parameter("open", shapes[i].x)
			x._mat.set_shader_parameter("wide", shapes[i].y)
			x._mesh.rotation.y = 0.12 if i < 5 else 0.6
			var cam: Camera3D = x._vp.find_children("*", "Camera3D", true, false)[0]
			if App.args.has("near"):
				cam.fov = 8.0
				cam.look_at_from_position(Vector3(0.0, 0.60, 2.05), Vector3(0, float(App.args.near), 0))
			all.append(x)
		for i in 4: await get_tree().process_frame
		await pic("face_" + h)
		for x in all: x.queue_free()

## The portraits of the menu: --storytest=face_png --who=leya,salim
func t_face_png() -> void:
	Story.load_all()
	for h: String in App.args.who.split(","):
		var x := Bust.new().setup(512)
		add_child(x)
		x.size = Vector2(512, 512)
		x.show_hero(h)
		x.set_process(false)
		x._mesh.rotation.y = 0.16
		for i in 4: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var i := x._vp.get_texture().get_image()
		i.convert(Image.FORMAT_RGBA8)
		i.resize(256, 256, Image.INTERPOLATE_LANCZOS)
		i.save_png("res://assets/ui/hero_%s.png" % h)
		x.queue_free()

# ---------------------------------------------------------------- the ground: --storytest=way --map=sea --pts=96,32:150,126:...

func t_way() -> void:
	var s := Sim.new().setup(App.args.map, [{"faction": "corp"}, {"faction": ""}, {"faction": ""}], 1)
	var last := Vector2.INF
	for x: String in App.args.pts.split(":"):
		var p := Vector2(float(x.split(",")[0]), float(x.split(",")[1]))
		var q := s._free_near(p)
		var room := 0
		for dy in range(-6, 7):
			for dx in range(-6, 7):
				if not s.blocked(int(p.x) + dx, int(p.y) + dy): room += 1
		var way := 0.0
		var turns := []
		if last != Vector2.INF:
			var w := s._find(last, q)
			var a := last
			for v in w:
				way += a.distance_to(v)
				a = v
				turns.append(v.round())
		print(p, " free ", q.round(), " room %d%%" % (room * 100 / 169), " way %.0f" % way, " ", turns.slice(0, 40, 3))
		last = q

## Do all the scripts of the campaigns compile?
func t_check() -> void:
	for c in range(2, 6):
		for k: String in ["mission", "film"]:
			var p := "res://scripts/story/%s%d.gd" % [k, c]
			if ResourceLoader.exists(p): print(k, c, " ", load(p).can_instantiate())

## A look at missions: --storytest=look --list=6:20,7:260 [--route=col]: number and second.
func t_look() -> void:
	App.coach = false
	Story.load_all()
	for x: String in App.args.list.split(","):
		var n := int(x.split(":")[0])
		main.mission(n, App.args.get("route", "col"))
		var old: Node = main._now
		await _wait_for(func() -> bool: return main._now is Battle and main._now != old)
		await _run(float(x.split(":")[1]))
		if App.args.has("open"):
			for q in m.sim.ents.values(): if q.owner != m.me: q.seen |= 1 << m.me
			for i in 9:
				m.sim._add_unit(m.me, "corp_scout", m.sim._free_near(Vector2(float(x.split(":")[2]) - 10 + i % 3 * 10, float(x.split(":")[3]) - 8 + i / 3 * 8)))
			for i in 25:
				m.sim.step()
				b._after_tick()
		if x.split(":").size() > 2: b.go_to(Vector2(float(x.split(":")[2]), float(x.split(":")[3])), false)
		for i in 30: await get_tree().process_frame
		await pic("look_%d" % n)
