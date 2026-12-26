extends Node
## Plays through the interface by itself and takes pictures: -- --autotest=<name> [--touch] [--lang=en] --clean
## Fingers and the mouse are real input events, so gestures are tested too. Log: autotest.log, pictures: renders/game/

var main: Node
var b: Battle
var bad := 0
var out := []
var tag := ""

func _ready() -> void:
	main = get_parent()
	tag = App.args.autotest
	DirAccess.make_dir_recursive_absolute("res://renders/game")
	await get_tree().process_frame
	await call("t_" + tag)
	log_("RESULT %s %s" % [tag, "OK" if bad == 0 else "%d FAILED" % bad])
	get_tree().quit(bad)

func log_(s: String) -> void:
	print(s)

func ok(what: String, cond: bool, info: Variant = "") -> void:
	log_(("  ok   " if cond else "  FAIL ") + what + "  " + str(info))
	if not cond: bad += 1

func shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("res://renders/game/%s_%s.jpg" % [tag, n], 0.9)

func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

func skip(sec: float) -> void:                       # the match goes on without drawing
	for i in int(sec * 10):
		b.sim.step()
		b._after_tick()

func finger(i: int, p: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.position = p
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func slide(i: int, a: Vector2, c: Vector2, n := 8) -> void:
	for k in n:
		var e := InputEventScreenDrag.new()
		e.index = i
		e.position = a.lerp(c, (k + 1.0) / n)
		e.relative = (c - a) / n
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		await get_tree().process_frame

func tap(p: Vector2) -> void:
	finger(0, p, true)
	await get_tree().process_frame
	finger(0, p, false)
	await get_tree().process_frame

func press(x: Btn) -> void:
	await tap(x.get_global_rect().get_center())

func scr(p: Vector2, up := 0.3) -> Vector2:
	return b.cam.unproject_position(b.ground.at(p, up))

func mine(type: String) -> Array[Ent]:
	return b.view.mine().filter(func(e: Ent) -> bool: return e.type == type)

func t_menu() -> void:
	main.menu()
	await wait(0.4)
	await shot("1")
	main._now.choose()
	await wait(0.2)
	await shot("2")
	main._now.settings()
	await wait(0.2)
	await shot("3")
	await wait(1.0)
	ok("music of the menu", Sfx.playing().begins_with("menu"), Sfx.playing())
	Sfx._music.finished.emit()
	ok("then the other take", Sfx.playing().begins_with("menu") and Sfx._side in [0, 1], Sfx.playing())
	b = main.battle("col", "normal", 3)
	await wait(1.2)
	ok("music of the battle", Sfx.playing().begins_with("battle"), Sfx.playing())
	b.hud.help()
	await wait(0.3)
	await shot("4")
	b.hud.pause(true)
	await wait(0.2)
	await shot("5")

func _army(type: String, n: int, at: Vector2) -> Array:
	var ids := []
	for i in n:
		ids.append(b.sim._add_unit(b.me, type, b.sim._free_near(at + Vector2(i % 5, i / 5) * 1.3)).id)
	return ids

func t_touch() -> void:
	b = main.battle("corp", "easy", 3)
	await wait(0.6)
	await shot("start")
	var w := get_viewport().get_visible_rect().size
	# pan
	var l := b.look
	finger(0, w * 0.5, true)
	await get_tree().process_frame
	await slide(0, w * 0.5, w * 0.5 + Vector2(150, 0))
	finger(0, w * 0.5 + Vector2(150, 0), false)
	ok("one finger moves the map", b.look.x < l.x - 2.0, l - b.look)
	await wait(0.6)
	# pinch
	var d := b.dist
	finger(0, w * 0.5 - Vector2(60, 0), true)
	finger(1, w * 0.5 + Vector2(60, 0), true)
	await get_tree().process_frame
	await slide(1, w * 0.5 + Vector2(60, 0), w * 0.5 + Vector2(180, 0))
	finger(1, w * 0.5 + Vector2(180, 0), false)
	finger(0, w * 0.5 - Vector2(60, 0), false)
	ok("two fingers zoom", b.dist < d * 0.75, [d, b.dist])
	b.dist = d
	b.go_to(Vector2(b.view.me().start[0], b.view.me().start[1]) + Vector2(0, 3), false)
	await get_tree().process_frame
	# select a worker and send it to the ice
	var wk: Ent = mine("corp_worker")[0]
	b.sim.command(b.me, {"c": "stop", "ids": [wk.id]})
	b.go_to(wk.pos, false)
	await wait(0.2)
	await tap(b.on_screen(wk))
	ok("tap selects a worker", b.sel.size() == 1 and mine("corp_worker").any(func(e: Ent) -> bool: return e.id == b.sel[0]), b.sel)
	var ice: Array = b.view.fields().filter(func(f: Dictionary) -> bool: return f.type == "ice")
	b.go_to(ice[0].pos, false)
	await wait(0.5)
	await tap(scr(ice[0].pos, 0.6))
	var s := b.view.ent(b.sel[0])
	ok("tap on ice sends it to mine", s.ord == Ent.MINE and b.sim.res[s.rid].type == "ice", [s.ord, s.rid])
	# double tap
	await wait(0.5)
	b.go_to(Vector2(b.view.me().start[0], b.view.me().start[1]), false)
	await wait(0.2)
	wk = mine("corp_worker")[1]
	await tap(b.on_screen(wk))
	await tap(b.on_screen(b.view.ent(b.sel[0])))
	ok("double tap selects all of the kind", b.sel.size() >= 4, b.sel.size())
	# the building panel
	var hq: Ent = mine("corp_hq")[0]
	b.hud._build_open = false
	b.go_to(hq.pos, false)
	b.select([hq.id])
	await wait(0.3)
	await press(b.hud._cards[0][0])
	ok("a worker is ordered with the button", hq.queue.size() == 1, hq.queue)
	await wait(0.3)
	await shot("hq")
	b.select([], false)
	# an army of 20: box, order, attack-move
	var c := Vector2(b.view.me().start[0], b.view.me().start[1])
	c += (Vector2(96, 96) - c).normalized() * 12.0
	_army("corp_robot", 12, c)
	_army("corp_exo", 8, c + Vector2(0, 4))
	b.go_to(c + Vector2(2, 3), false)
	await wait(0.5)
	finger(0, w * Vector2(0.30, 0.16), true)
	await wait(0.4)
	await slide(0, w * Vector2(0.30, 0.16), w * Vector2(0.8, 0.62))
	await get_tree().process_frame
	await shot("box")
	finger(0, w * Vector2(0.8, 0.62), false)
	await get_tree().process_frame
	ok("hold and drag selects the army of 20", b.own_units().size() == 20, b.own_units().size())
	await shot("army")
	await press(b.hud._cmd.attack)
	ok("the attack button is on", b.amove)
	await tap(scr(c + Vector2(4, 2)))
	ok("tap sends all of them with a fight", b.own_units().all(func(e: Ent) -> bool: return e.ord == Ent.AMOVE) and not b.amove)
	# group: hold to save
	var g: Btn = b.hud._groups[0]
	finger(0, g.get_global_rect().get_center(), true)
	await wait(0.75)
	finger(0, g.get_global_rect().get_center(), false)
	await press(b.hud._cmd.deselect)
	ok("deselect", b.sel.is_empty())
	await press(g)
	ok("the group is saved by holding and taken by a tap", b.sel.size() == 20, b.sel.size())
	# build
	await press(b.hud._cmd.build)
	await wait(0.2)
	await shot("build")
	b.sim.players[b.me].iron = 900.0
	b.go_to(Vector2(b.view.me().start[0], b.view.me().start[1]) + Vector2(4, 4), false)
	await wait(0.2)
	await press(b.hud._cards[0][0])
	ok("the shadow of a panel is shown", b.placing == "corp_solar" and b.world.place_ok, b.placing)
	var at := b.place_at
	finger(0, w * 0.5, true)
	await get_tree().process_frame
	await slide(0, w * 0.5, w * 0.5 + Vector2(90, 40))
	finger(0, w * 0.5 + Vector2(90, 40), false)
	ok("a finger drags the shadow", b.place_at.distance_to(at) > 2.0, b.place_at - at)
	await wait(0.2)
	await shot("place")
	b.move_place(at)
	await press(b.hud._place_ok)
	ok("the panel is ordered", mine("corp_solar").size() == 1 and b.placing == "")
	skip(12.0)
	b.go_to(mine("corp_solar")[0].pos, false)
	await wait(0.3)
	await shot("drop")
	# minimap
	await tap(b.hud.minimap.get_global_rect().position + b.hud.minimap.size * 0.5)
	ok("tap on the minimap moves the camera", b.look.distance_to(Vector2(96, 96)) < 3.0, b.look)
	# the smallest button
	var small := 999.0
	for x: Btn in b.hud.root.find_children("*", "Btn", true, false):
		if x.is_visible_in_tree(): small = minf(small, minf(x.size.x, x.size.y))
	ok("buttons are not smaller than 48 dp on a 6.8 inch phone (78 points)", small >= 70.0, small)

func t_mouse() -> void:
	b = main.battle("col", "easy", 4)
	await wait(0.6)
	await shot("start")
	var st := Vector2(b.view.me().start[0], b.view.me().start[1])
	var c := st + (Vector2(96, 96) - st).normalized() * 12.0
	_army("col_militia", 10, c)
	_army("col_sniper", 4, c + Vector2(0, 3))
	_army("col_buggy", 4, c + Vector2(0, 6))
	b.go_to(c + Vector2(2, 3), false)
	await wait(0.4)
	var w := get_viewport().get_visible_rect().size
	await _mouse(w * Vector2(0.2, 0.12), true)
	await _mmove(w * Vector2(0.2, 0.12), w * Vector2(0.85, 0.7))
	await shot("box")
	await _mouse(w * Vector2(0.85, 0.7), false)
	ok("the box of the mouse selects 18", b.own_units().size() == 18, b.own_units().size())
	ok("the militia answers for the squad", Sfx.said.size() > 0 and Sfx.said[-1] in ["col_militia_0", "col_militia_1", "col_militia_2"], Sfx.said)
	await wait(1.2)
	await _mouse(scr(c + Vector2(-3, 1)), true, MOUSE_BUTTON_RIGHT)
	await _mouse(scr(c + Vector2(-3, 1)), false, MOUSE_BUTTON_RIGHT)
	ok("the right button sends them", b.own_units().all(func(e: Ent) -> bool: return e.ord == Ent.MOVE))
	ok("and it says that it goes", Sfx.said[-1] in ["col_militia_3", "col_militia_4", "col_militia_5"], Sfx.said)
	var lost := []
	for l in ["ru", "en"]:
		for u: String in Defs.units:
			for i in 10:
				if not ResourceLoader.exists("res://assets/audio/voice/%s/%s_%d.ogg" % [l, u, i]): lost.append([l, u, i])
	ok("every unit has ten replies in both languages", lost.is_empty(), lost)
	b.sim.players[b.me].iron = 2000.0
	b.sim.players[b.me].ice = 900.0
	b.begin_place("col_borehole")
	await wait(0.5)
	await shot("borehole")
	ok("the borehole sticks to a warm point", b.world.place_ok)
	b.confirm_place()
	b._free_place("col_tunnel", st)
	skip(36.0)
	ok("the borehole is dug", b.view.has_ready("col_borehole"))
	b.sim._add_building(b.me, "col_den", b._cell("col_den", b._free_place("col_den", st + Vector2(7, 4))), Ent.READY)
	b.sim._add_building(b.me, "col_workshop", b._cell("col_workshop", b._free_place("col_workshop", st + Vector2(-7, 5))), Ent.READY)
	b.sim._add_building(b.me, "col_tunnel", b._cell("col_tunnel", b._free_place("col_tunnel", st + Vector2(1, 8))), Ent.READY)
	b.go_to(st + Vector2(0, 3), false)
	await wait(0.6)
	await shot("base")

func _mouse(p: Vector2, down: bool, bt := MOUSE_BUTTON_LEFT) -> void:
	var e := InputEventMouseButton.new()
	e.position = p
	e.global_position = p
	e.button_index = bt
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	await get_tree().process_frame

func _mmove(a: Vector2, c: Vector2) -> void:
	for k in 8:
		var e := InputEventMouseMotion.new()
		e.position = a.lerp(c, (k + 1) / 8.0)
		e.relative = (c - a) / 8.0
		e.button_mask = MOUSE_BUTTON_MASK_LEFT
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		await get_tree().process_frame

## Bot against bot on the screen, the camera follows the fights; at the end a save in the middle is loaded and compared.
func t_match() -> void:
	App.args.autobot = "normal"
	b = main.battle("corp", "normal", int(App.args.get("seed", "11")))
	var worst := 0.0
	for m in 14:
		skip(55.0)
		if b.sim.winner >= 0: break
		var f := b.view.foes().filter(func(e: Ent) -> bool: return e.is_unit)
		var u := b.view.mine().filter(func(e: Ent) -> bool: return e.is_unit and not e.worker())
		var p := Vector2(b.view.me().start[0], b.view.me().start[1]) + Vector2(0, 2)
		if f.size() > 0: p = f[0].pos
		elif u.size() > 0 and m % 2: p = u[0].pos
		b.go_to(p, false)
		await wait(0.7)
		var t0 := Time.get_ticks_usec()
		for i in 20: await get_tree().process_frame
		worst = maxf(worst, (Time.get_ticks_usec() - t0) / 20000.0)
		await shot("%02d" % m)
		if m == 3:
			var d := b.snapshot()
			var s := Sim.new().restore(bytes_to_var(var_to_bytes(d.sim)))
			ok("the save equals the match", s.digest() == b.sim.digest())
	for i in 9000:
		if b.sim.winner >= 0: break
		b.sim.step()
		b._after_tick()
	ok("the match has ended", b.sim.winner >= 0, "%.1f min, winner %s" % [b.sim.time / 60, b.sim.winner])
	await wait(2.2)
	await shot("end")
	log_("       worst frame time %.1f ms" % worst)

## 150 units on one screen.
func t_load() -> void:
	b = main.battle("corp", "easy", 3)
	var c := Vector2(96, 96)
	for i in 75:
		b.sim._add_unit(b.me, ["corp_robot", "corp_exo"][i % 2], b.sim._free_near(c + Vector2(-9 + i % 10, -4 + i / 10)))
		b.sim._add_unit((b.me + 1) % 3 if b.sim.players[(b.me + 1) % 3].faction != "" else (b.me + 2) % 3, ["col_militia", "col_buggy", "col_sniper"][i % 3], b.sim._free_near(c + Vector2(4 + i % 10, -4 + i / 10)))
	b.go_to(c, false)
	b.dist = 42.0
	await wait(1.0)
	var t0 := Time.get_ticks_usec()
	var n := 0
	while Time.get_ticks_usec() - t0 < 3000000:
		await get_tree().process_frame
		n += 1
		if n == 30: await shot("fight")
	log_("       150 units: %.1f ms a frame, draw calls %d, triangles %d" % [(Time.get_ticks_usec() - t0) / 1000.0 / n, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
	var k := 0
	var t1 := Time.get_ticks_usec()
	for i in 50: b.sim.step()
	log_("       tick of the simulation %.2f ms" % ((Time.get_ticks_usec() - t1) / 50000.0))
	t1 = Time.get_ticks_usec()
	for i in 50: b.world.frame(0.5, 0.0)
	log_("       world.frame %.2f ms" % ((Time.get_ticks_usec() - t1) / 50000.0))

## The land without the fog, for looking at it: --autotest=look
func t_look() -> void:
	b = main.battle("corp", "easy", 3)
	b.paused = true
	b.hud.visible = false
	b._fog_tick = 1 << 30
	var all := Image.create(b.sim.N, b.sim.N, false, Image.FORMAT_L8)
	all.fill(Color.WHITE)
	b.ground.set_fog(all, all)
	b.ground.set_fog(all, all)
	b.ground.tick(1.0)
	b.world.frame(0.0, 0.0)
	var c := Vector2(96, 96)
	for v: Array in [["centre", c, 46.0], ["near", c + Vector2(-14, -24), 26.0], ["base", Vector2(b.sim.map.starts[1][0], b.sim.map.starts[1][1]), 46.0],
			["ice", Vector2(154, 62), 40.0], ["basalt", Vector2(96, 164), 40.0], ["sand", Vector2(36, 62), 40.0], ["river", Vector2(116, 66), 34.0], ["rim", Vector2(140, 20), 46.0], ["wall", Vector2(70, 60), 22.0]]:
		b.look = v[1]
		b._look_to = Vector2.INF
		b.dist = v[2]
		await wait(0.25)
		await shot(v[0])

## Save to the disk, continue, play again, back to the menu.
func t_resume() -> void:
	b = main.battle("col", "hard", 5)
	skip(150.0)
	b.go_to(Vector2(96, 96), false)
	b.groups[2] = [b.view.mine()[1].id]
	var was := b.sim.digest()
	var had := App.has_match()
	if had:
		log_("       a real saved match is on this computer, the disk is left alone")
	else:
		App.save_match(b.snapshot())
		ok("the match is on the disk", App.has_match())
	var d: Dictionary = b.snapshot() if had else App.load_match()
	main.menu()
	await wait(0.4)
	await shot("menu")
	b = main._wire(Battle.new())
	b.resume(d)
	b.paused = true
	ok("the continued match equals the saved one", b.sim.digest() == was)
	ok("camera and groups are back", b.look.distance_to(Vector2(96, 96)) < 1.0 and b.groups.has(2), [b.look, b.groups])
	b.paused = false
	await wait(1.0)
	ok("and it goes on", b.sim.time > 150.0, b.sim.time)
	await shot("on")
	if not had: App.drop_match()
	b.finished.emit()
	await wait(0.4)
	ok("play again starts a new match", main._now is Battle and main._now != b and main._now.sim.time < 2.0)
	main._now.quit.emit()
	await wait(0.4)
	ok("back to the menu", main._now is Menu)

## Pictures for the README: -- --autotest=promo --part=corp|col|phone --lang=en   (1920x1080, Vulkan)
func t_promo() -> void:
	App.quality = 2
	App.apply()
	var part: String = App.args.get("part", "corp")
	if part == "phone":
		main.menu()
		main._now.choose()
		await wait(0.5)
		await shot("choose")
	App.args.autobot = "normal"
	b = main.battle("col" if part == "col" else "corp", "normal", 33 if part == "col" else 12)
	skip(330.0)
	var me := b.view.me()
	var home := Vector2(me.start[0], me.start[1])
	b.sim.bots = b.sim.bots.filter(func(x: Bot) -> bool: return x.pid != b.me)     # from now on nobody moves our army away
	b.go_to(home + Vector2(0, 2), false)
	b.dist = 40.0
	b.hud._msg.modulate.a = 0.0
	b.hud._msg_t = 0.0
	await wait(1.5)
	await shot(part + "_base")
	if part == "phone":
		b.toggle_build() if b.has_method("toggle_build") else b.hud.toggle_build()
		await wait(0.4)
		await shot("phone_build")
		b.hud.toggle_build()
	# storm of the enemy base, seen from close by, without the buttons
	var foe := 0
	for i in 3:
		if i != b.me and b.sim.players[i].faction != "": foe = i
	var fs: Array = b.sim.players[foe].start
	var there := Vector2(fs[0], fs[1])
	var dir := (Vector2(96, 96) - there).normalized()
	var ours := ["corp_robot", "corp_exo", "corp_robot"] if me.faction == "corp" else ["col_militia", "col_buggy", "col_militia", "col_sniper"]
	var theirs := ["col_militia", "col_buggy", "col_militia", "col_sniper"] if me.faction == "corp" else ["corp_robot", "corp_exo", "corp_robot"]
	var ids := []
	for i in 16:
		ids.append(b.sim._add_unit(b.me, ours[i % ours.size()], b.sim._free_near(there + dir * 15.0 + dir.orthogonal() * (i % 8 - 3.5) * 1.5 + dir * (i / 8) * 1.8)).id)
		b.sim._add_unit(foe, theirs[i % theirs.size()], b.sim._free_near(there + dir * 7.0 + dir.orthogonal() * (i % 8 - 3.5) * 1.5 - dir * (i / 8) * 1.8))
	b.sim.command(b.me, {"c": "amove", "ids": ids, "x": there.x, "y": there.y})
	b.go_to(there + dir * 8.0, false)
	b.dist = 27.0
	b.hud.visible = part == "phone"
	if part == "phone": b.select(ids, false)
	for i in 5:
		await wait(0.9)
		await shot("%s_storm%d" % [part, i])
	if part == "col":
		b.hud.visible = true
		var t := mine("col_tunnel")
		if t.size() > 0:
			b.go_to(t[-1].pos, false)
			var sq := _army("col_militia", 8, home + Vector2(0, 5))
			b.sim.command(b.me, {"c": "tunnel", "ids": sq, "b": t[-1].id})
			b.select([t[-1].id], false)
			for i in 14:
				await wait(0.5)
				if b.view.mine().any(func(e: Ent) -> bool: return e.is_unit and not e.inside and e.pos.distance_to(t[-1].pos) < 4.0): break
			await wait(1.6)
			await shot("tunnel")

## A real tap on every own building opens its panel with working buttons, whatever was selected before.
func t_tapbuild() -> void:
	for f: String in ["corp", "col"]:
		b = main.battle(f, "easy", 3)
		await wait(0.5)
		var st := Vector2(b.view.me().start[0], b.view.me().start[1])
		var mk := "corp_assembly" if f == "corp" else "col_den"
		b.sim.players[b.me].iron = 3000.0
		b.sim.players[b.me].ice = 3000.0
		b.sim._add_building(b.me, mk, b._cell(mk, b._free_place(mk, st + Vector2(6, 5))), Ent.READY)
		await wait(0.3)
		for type: String in [f + "_hq", mk]:
			var e: Ent = mine(type)[0]
			for before: String in ["nothing", "a worker", "itself", "build list"]:
				if b.placing != "": b.stop_placing()
				b.hud._build_open = false
				b.select([], false)
				if before == "a worker": b.select([mine(f + "_worker")[0].id], false)
				elif before == "itself": b.select([e.id], false)
				elif before == "build list": b.hud.toggle_build()
				b.go_to(e.pos, false)
				await wait(0.5)
				await tap(b.on_screen(e))
				await wait(0.2)
				var r: Rect2 = b.hud._panel.get_global_rect()
				ok("%s, before: %s" % [type, before], b.sel == [e.id] and b.hud._panel.visible and b.hud._cards.size() == e.def.makes.size() and b.hud._cards[0][1] == e.def.makes[0] and get_viewport().get_visible_rect().encloses(r), [b.sel, e.id, b.hud._cards.size(), r])
			await shot(type)
			var n := e.queue.size()
			if b.hud._cards.size() > 0: await press(b.hud._cards[0][0])
			ok("  its first button orders a unit", e.queue.size() == n + 1, e.queue)

## Animation close up: every unit walks, aims, fires and falls; then a fight, a dozen frames in a row.
func t_anim() -> void:
	App.quality = 2
	b = main.battle("corp", "easy", 3)
	b.hud.visible = false
	b.sim.bots.clear()
	var c := Vector2(b.view.me().start[0], b.view.me().start[1])
	c += (Vector2(96, 96) - c).normalized() * 9.0
	var foe := (b.me + 1) % 3
	for i in 3:
		if i != b.me and b.sim.players[i].faction != "": foe = i
	var us := ["corp_robot", "corp_exo", "corp_robot", "corp_exo", "corp_robot"]
	var them := ["col_militia", "col_sniper", "col_buggy", "col_militia", "col_sniper"]
	var ids := []
	for i in 5:
		var u := b.sim._add_unit(b.me, us[i], c + Vector2(-7.5, (i - 2) * 1.7))
		var v := b.sim._add_unit(foe, them[i], c + Vector2(5.5, (i - 2) * 1.7))
		u.hp = 5000.0
		v.hp = 5000.0
		u.max_hp = 5000.0
		v.max_hp = 5000.0
		ids.append(u.id)
		b.sim.command(foe, {"c": "move", "ids": [v.id], "x": c.x + 2.2, "y": v.pos.y})
	b.sim.command(b.me, {"c": "move", "ids": ids, "x": c.x - 2.2, "y": c.y})
	b.go_to(c, false)
	b.dist = 18.0
	await wait(0.7)
	await shot("walk0")
	await wait(0.15)
	await shot("walk1")
	await wait(2.2)
	for i in 9:
		await shot("fire%d" % i)
		await wait(0.05)
	for e in b.view.shown():
		if e.is_unit and not e.worker():
			e.hp = 1.0
			e.max_hp = 100.0
	await wait(0.5)
	await shot("fall0")
	await wait(0.4)
	await shot("fall1")
	await wait(0.6)
	await shot("fall2")

## A newcomer who only presses what blinks and taps the hint to attack must beat the easy bot: -- --autotest=coach --part=corp|col
func t_coach() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var f: String = App.args.get("part", "corp")
	b = main.battle(f, "easy", int(App.args.get("seed", "3")))
	await wait(0.4)
	var pressed := 0
	var last := ""
	var seen := []
	var first := 0.0
	var early := true
	var mark := -1
	while b.sim.winner < 0 and b.sim.time < 1500.0:
		var c := b.hud.coach
		c.refresh()
		if c._key != last:
			last = c._key
			if not seen.has(last):
				seen.append(last)
				await wait(0.25)
				await shot("%s_%s" % [f, last])
		if App.args.has("trace") and int(b.sim.time) / 20 != mark:
			mark = int(b.sim.time) / 20
			var pl := b.view.me()
			print("TRACE %d:%02d key %s vis %s title '%s' target %s weak %s iron %d ice %d energy %d/%d sel %s open %s placing '%s'" % [int(b.sim.time) / 60, int(b.sim.time) % 60, last, c.visible, c._title.text, c._target.text if is_instance_valid(c._target) else "-", c._target.weak if is_instance_valid(c._target) else false, pl.iron, pl.ice, pl.used, pl.cap, b.sel, b.hud._build_open, b.placing])
			var left := []
			for e: Ent in b.sim.ents.values():
				if e.owner != b.me and not e.is_unit: left.append([e.type, Vector2i(e.pos)])
			print("ENEMY ", left.slice(0, 9), " guess ", b.enemy_guess().slice(0, 3), " starts ", b.view.starts())
		if is_instance_valid(c._target) and c.visible and c._target.is_visible_in_tree() and not c._target.weak and not last in ["go", "on"]:
			await press(c._target)
			pressed += 1
		elif last in ["go", "on", "base"] and c.visible:
			if last == "go" and first == 0.0:
				first = b.sim.time
				early = b.calm() > 0.0
			await tap(c.get_global_rect().get_center())
			pressed += 1
		skip(1.0 if first == 0.0 else 2.5)
		b.hud._state()                                    # as the game does several times a second
		await get_tree().process_frame
	ok("%s: the first attack is before the enemy may come" % f, first > 0.0 and early, "%d:%02d, steps %s" % [int(first) / 60, int(first) % 60, seen])
	ok("%s: blinking buttons beat the easy bot" % f, b.sim.winner == b.me, "%d:%02d, %d presses, winner %d, me %d" % [int(b.sim.time) / 60, int(b.sim.time) % 60, pressed, b.sim.winner, b.me])
