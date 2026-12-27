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
	if DisplayServer.get_name() == "headless":              # nothing is drawn, the frame would never come
		return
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
	ok("music of the match", Sfx.playing().get_slice(".", 0).trim_suffix("2") in ["calm", "battle"], Sfx.playing())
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
	var spots := [["centre", c, 46.0], ["near", c + Vector2(-14, -24), 26.0], ["base", Vector2(b.sim.map.starts[1][0], b.sim.map.starts[1][1]), 46.0],
			["ice", Vector2(154, 62), 40.0], ["basalt", Vector2(96, 164), 40.0], ["sand", Vector2(36, 62), 40.0], ["river", Vector2(116, 66), 34.0], ["rim", Vector2(140, 20), 46.0], ["wall", Vector2(70, 60), 22.0]]
	if b.sim.map.name != "canyons":
		spots = [["centre", c, 46.0], ["near", c + Vector2(0, -26), 34.0], ["base", Vector2(b.sim.map.starts[0][0], b.sim.map.starts[0][1] + 6), 46.0], ["arm", Vector2(152, 62), 46.0], ["field", c + Vector2.from_angle(deg_to_rad(-62)) * 56.0, 34.0], ["rim", c + Vector2.from_angle(deg_to_rad(90)) * 74.0, 46.0]]
		for v: Array in spots: v[0] = b.sim.map.name + "_" + v[0]
	for v: Array in spots:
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
	var side := part if part in ["col", "ally"] else "corp"
	b = main.battle(side, "normal", 33 if part == "col" else 12, {"corp" if side == "ally" else ("col" if side == "corp" else "corp"): "normal"})
	skip(420.0 if part == "ally" else 365.0)          # after the dust storm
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
	var ours := ["corp_robot", "corp_exo", "corp_robot"] if me.faction == "corp" else ["col_militia", "col_buggy", "col_harvester", "col_sniper"]
	if me.faction == "ally": ours = ["ally_infantry", "ally_tank", "ally_infantry", "ally_apc", "ally_lander", "ally_infantry"]
	var theirs := ["col_militia", "col_buggy", "col_militia", "col_sniper"] if me.faction == "corp" else ["corp_robot", "corp_exo", "corp_mech", "corp_robot", "corp_drone"]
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
		elif last in ["go", "on", "base", "ice"] and c.visible:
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

## Every unit and building of one side on the screen, and what is done with them through the interface: --part=corp|ally|col
func t_side() -> void:
	var f: String = App.args.get("part", "ally")
	b = main.battle(f, "easy", 3, {("corp" if f != "corp" else "ally"): "easy"})
	await wait(0.5)
	var p := b.sim.players[b.me]
	p.iron = 9000.0
	p.ice = 9000.0
	b.sim.bots.clear()
	var home := Vector2(p.start[0], p.start[1])
	Defs.buildings[Defs.faction(f).hq].energy = 200.0             # enough for all of it
	var row := 0
	for t: String in Defs.faction(f).builds:                    # in rows below the base
		if Defs.buildings[t].get("thermal", false) or t == Defs.faction(f).hq: continue
		var c := b._free_place(t, home + Vector2(-9 + (row % 4) * 6, 8 + (row / 4) * 6))
		var e := b.sim._add_building(b.me, t, b._cell(t, c), Ent.READY)
		e.hp = e.max_hp
		row += 1
	await wait(0.4)
	b.go_to(home + Vector2(0, 8), false)
	b.dist = 40.0
	await wait(0.8)
	await shot(f + "_base")
	b.hud.toggle_build()
	await wait(0.4)
	var panel := b.hud._panel.get_global_rect()
	ok("the list of buildings fits between the map and the buttons", panel.position.x >= b.hud.minimap.get_global_rect().end.x and panel.end.x <= b.hud._grid.get_global_rect().position.x, panel)
	ok("all of them are there", b.hud._cards.size() == Defs.faction(f).builds.size(), b.hud._cards.size())
	await shot(f + "_list")
	b.hud.toggle_build()
	var lab: Ent = b.view.mine().filter(func(e: Ent) -> bool: return e.def.has("research"))[0]
	b.select([lab.id])
	await wait(0.4)
	panel = b.hud._panel.get_global_rect()
	ok("the laboratory panel fits", panel.position.x >= b.hud.minimap.get_global_rect().end.x and panel.end.x <= b.hud._grid.get_global_rect().position.x, panel)
	var up: String = lab.def.research[0]
	await press(b.hud.card_of(up))
	ok("a tap starts a study", lab.queue == [up] or lab.queue.has(up), lab.queue)
	await wait(0.3)
	await shot(f + "_lab")
	await skip(Defs.ups[up].time + 1)
	ok("it is learned, the next step has appeared", p.ups.has(up) and b.hud._studies(lab).has(up.left(-1) + "2"), p.ups)
	# all the units in the open
	var field := b.sim._free_near(home.lerp(Vector2(96, 96), 0.45))
	var i := 0
	var all := {}
	for t: String in Defs.units:
		if Defs.units[t].faction == f:
			for k in (3 if Defs.units[t].tags.has("infantry") else 2):
				var u := b.sim._add_unit(b.me, t, b.sim._free_near(field + Vector2(-9 + (i % 7) * 3.0, -4 + (i / 7) * 3.2)))
				u.face = PI / 2
				all[t] = all.get(t, []) + [u]
				i += 1
	b.go_to(field, false)
	b.dist = 24.0
	await wait(0.9)
	await shot(f + "_units")
	b.select(b._ids(b.view.mine().filter(func(e: Ent) -> bool: return e.is_unit)))
	await wait(0.3)
	await shot(f + "_all")
	match f:
		"ally":
			var apc: Ent = all.ally_apc[0]
			b.select(b._ids(all.ally_infantry))
			b.dist = 18.0
			b.go_to(apc.pos, false)
			await wait(0.4)
			await tap(b.on_screen(apc))
			await skip(6)
			ok("a tap on the carrier: the soldiers are inside", apc.load.size() == 3, apc.load.size())
			b.select([apc.id])
			await wait(0.3)
			await shot(f + "_apc")
			await press(b.hud._actions.unload)
			await skip(0.3)
			ok("the button lets them out", apc.load.is_empty())
			b.begin_place("ally_wall")
			await wait(0.2)
			b.place_at = b._free_place("ally_wall", home + Vector2(8, -8))
			b.confirm_place()
			ok("a wall goes on after the first section", b.placing == "ally_wall")
			b.stop_placing()
		"corp":
			var beacon: Ent = mine("corp_beacon")[0]
			b.select([beacon.id])
			await wait(0.3)
			await press(b.hud._actions.orbital)
			ok("the button of the troops waits for a place", b.aim == "orbital")
			b.go_to(field + Vector2(0, 4), false)
			await wait(0.4)
			await shot(f + "_aim")
			await tap(get_viewport().get_visible_rect().size * Vector2(0.5, 0.42))
			ok("a tap calls them", b.sim.drops.size() == 1 and b.aim == "", b.sim.drops.size())
			await wait(3.4)
			await shot(f + "_drop")
			await wait(1.4)
			ok("they have landed", b.sim.drops.is_empty())
		"col":
			var m: Ent = all.col_miner[0]
			b.select([m.id])
			b.go_to(m.pos, false)
			await wait(0.4)
			await press(b.hud._actions.lay)
			await tap(b.on_screen(m) + Vector2(60, 60))
			await skip(4)
			ok("a mine lies there", b.sim.mines.size() == 1, b.sim.mines.size())
			await wait(0.3)
			await shot(f + "_mine")
	# a fight in a storm
	var foe := (b.me + 1) % 3 if b.sim.players[(b.me + 1) % 3].faction != "" else (b.me + 2) % 3
	for k in 6: b.sim._add_unit(foe, "corp_robot" if f != "corp" else "ally_infantry", b.sim._free_near(field + Vector2(-6 + k * 2.2, 9)))
	b.sim._add_unit(foe, "corp_mech" if f != "corp" else "ally_tank", b.sim._free_near(field + Vector2(0, 11)))
	b.sim._add_unit(foe, "corp_drone" if f != "corp" else "ally_lander", b.sim._free_near(field + Vector2(4, 10)))
	b.sim.storm_at = b.sim.time + 1.0
	b.sim.storm_end = b.sim.time + 40.0
	b.select(b._ids(b.view.mine().filter(func(e: Ent) -> bool: return e.is_unit and e.fighter())))
	b.dist = 27.0
	b.go_to(field + Vector2(0, 5), false)
	b.order({"c": "amove", "ids": b.sel.duplicate(), "x": field.x, "y": field.y + 8})
	await wait(1.2)
	await shot(f + "_fight")
	await wait(1.6)
	await shot(f + "_storm")

func t_watch() -> void:
	App.args.erase("watch")
	b = main.battle("", "normal", 5, {"corp": "normal", "ally": "normal", "col": "normal"})
	await wait(0.5)
	b.speed = 8.0
	await wait(4.0)
	ok("time goes eight times faster", b.sim.time > 20.0, b.sim.time)
	var hid := b.sim.ents.values().filter(func(e: Ent) -> bool: return e.hp > 0 and not e.inside and not b.view.shown().has(e))
	ok("the whole map is seen", hid.is_empty(), hid.map(func(e: Ent) -> String: return e.type))
	await shot("1")
	for e: Ent in b.sim.ents.values():
		if e.owner != 0: e.hp = 0
	await wait(3.0)
	await shot("2")

func t_pages() -> void:
	var m: Menu = main.menu()
	await wait(0.3)
	await shot("first")
	m.choose()
	await wait(0.2)
	await shot("sides")
	m.online()
	await wait(0.2)
	await shot("online")
	m.pad()
	m._digit("4")
	m._digit("7")
	await wait(0.2)
	await shot("pad")

## Three people in one room: tools/nettest.sh starts --role=1 (makes the room), 2 and 3.
var _trace := false
var _bot_seen := false

## In the network test: what every copy of the match looks like after the same ticks, nettest.sh compares them.
func _process(_dt: float) -> void:
	if _trace and is_instance_valid(Net.battle) and not Net.battle.ticked.is_connected(_sums):
		Net.battle.ticked.connect(_sums)

func _sums() -> void:
	var s: Sim = Net.battle.sim
	_bot_seen = _bot_seen or s.players.any(func(p: Dictionary) -> bool: return p.bot != "")
	if s.tick % 10 == 0:
		log_("SUMS %d %s" % [s.tick, str(s.sums()).md5_text().left(10)])

func t_net() -> void:
	var role: String = App.args.role
	Net.my_name = {"1": "Макс", "2": "Оля", "3": "Гость"}[role] if not App.args.has("back") else "Макс"
	_trace = true
	var file := "res://renders/logs/net_code.txt"
	var m: Menu = main.menu()
	if role == "3": Net.my_maps = App.MAPS.slice(0, 3)            # as a version that has no new maps
	if role == "1":
		m._wait()
		Net.create()
	else:
		while not FileAccess.file_exists(file): await wait(0.2)
		await wait(0.3 * int(role))
		m.enter(FileAccess.get_file_as_string(file))
	if not await until(func() -> bool: return Net.online, 8.0):
		ok("connected", false)
		return
	if App.args.has("back"):                                    # the first one returns to the same match
		ok("the match is given back", await until(func() -> bool: return Net.in_match(), 8.0))
		b = Net.battle
		Net.battle.hud.close()
		var t := b.sim.tick
		await wait(6.0)
		ok("it goes on for the one who came back", b.sim.tick > t + 40, b.sim.tick - t)
		ok("the bot has left the seat", b.sim.players[b.me].bot == "", b.sim.players[b.me].bot)
		ok("own side, not the host now", b.view.me().faction == App.last.faction and not Net.is_host(), Net.host_id)
		await shot("back")
		await wait(8.0)
		return
	if role == "1":
		FileAccess.open(file, FileAccess.WRITE).store_string(Net.room)
		ok("all three are in the room", await until(func() -> bool: return Net.people.size() == 2 and Net.lobby.values().all(func(x: Dictionary) -> bool: return x.kind == "human"), 20.0), Net.lobby)
		await wait(0.5)
		await shot("room")
		ok("only the maps that all of them have", Net.maps() == App.MAPS.slice(0, 3), Net.maps())
		var seen_ := {}
		for i in 5:
			seen_[Net.map] = true
			Net.turn_map()
		ok("the button goes round these maps", seen_.size() == 3, seen_.keys())
		Net.map = "pole"
		Net._lobby()
		ok("a map that somebody lacks is changed", Net.map == "canyons", Net.map)
		Net.start()
	else:
		ok("sees the room of the host", await until(func() -> bool: return Net.lobby.size() == 3 and Net.side_of(Net.uid) != "", 10.0), Net.side_of(Net.uid))
		await wait(0.4)
		if role == "2": await shot("guest")
	ok("the match has begun", await until(func() -> bool: return Net.in_match(), 20.0))
	b = Net.battle
	var old := Net.epoch
	b.hud.close()
	ok("I play the side I took", b.view.me().faction == Net.side_of(Net.uid), b.view.me().faction)
	await wait(2.0)
	var u: Ent = b.view.mine().filter(func(e: Ent) -> bool: return e.worker())[0]
	var to := u.pos + Vector2(5, 3)
	b.sel = [u.id] as Array[int]
	var sent := Time.get_ticks_msec()
	b.order({"c": "move", "ids": [u.id], "x": to.x, "y": to.y})
	ok("my order is carried out", await until(func() -> bool: return u.ord == Ent.MOVE or b.view.ent(u.id).ord == Ent.MOVE, 3.0), "%d ms" % (Time.get_ticks_msec() - sent))
	var hq: Ent = b.view.mine().filter(func(e: Ent) -> bool: return not e.is_unit)[0]
	sent = Time.get_ticks_msec()
	b.order({"c": "train", "b": hq.id, "u": hq.def.makes[0]})
	ok("a worker is ordered", await until(func() -> bool: return b.view.ent(hq.id).queue.size() == 1, 3.0), "%d ms" % (Time.get_ticks_msec() - sent))
	if role == "3":                                             # as if another processor had counted
		for e in b.view.mine():
			if e.is_unit: e.pos += Vector2(0.4, 0.2)
		await wait(4.5)
		ok("a match that has parted is put right", Net.stat.full >= 1 and Net.stat.asked >= 1, Net.stat)
	else:
		await wait(4.5)
	if role == "2":
		b.hud.pause(true)
		await wait(1.0)
		var t := b.sim.tick
		await wait(1.0)
		ok("a pause stops the match", b.sim.tick == t)
		b.hud.pause(false)
		await wait(0.8)
		ok("and lets it go on", b.sim.tick > t, b.sim.tick - t)
	elif role == "3":
		await wait(1.0)
		ok("the pause of another player is shown", b.paused and b.hud._over_open())
		await shot("paused")
		await wait(2.0)
	if role == "1":
		await wait(5.0)
		log_("STAT %s in %.0f s" % [Net.stat, b.sim.time])
		log_("RESULT net OK, the first one is off")
		OS.kill(OS.get_process_id())                            # as if the phone had died
		return
	ok("another one counts the match now", await until(func() -> bool: return Net.epoch != old, 10.0), "host %d, I am %d" % [Net.host_id, Net.my_id])
	var t1 := b.sim.tick
	await wait(3.0)
	ok("the match goes on without the first", b.sim.tick > t1 + 15, b.sim.tick - t1)
	ok("a bot sat in the empty seat", _bot_seen)
	ok("the first one has come back", await until(func() -> bool: return Net.people.size() == 2, 25.0))
	await wait(3.0)
	ok("no bots again", b.sim.players.all(func(p: Dictionary) -> bool: return p.bot == ""))
	log_("STAT %s in %.0f s" % [Net.stat, b.sim.time])
	await wait(1.0)
	if role == "2": await shot("end")
	await wait(14.0)

func until(f: Callable, sec: float) -> bool:
	var t := 0.0
	while t < sec:
		if f.call(): return true
		await get_tree().process_frame
		t += get_process_delta_time()
	return f.call()

## Round corners of a phone must not cut the buttons: -- --autotest=corners --touch   (R is the radius when the height is 720)
func t_corners() -> void:
	const R := 100.0
	b = main.battle("corp", "easy", 3)
	b.hud.close()
	await wait(1.0)
	var h := b.hud
	var w := h.root.size
	for x: Array in [["menu", h._cmd.menu], ["map", h.minimap], ["help", h._cmd.help], ["hint", h.coach], ["place", h._place_ok]]:
		var r: Rect2 = x[1].get_global_rect()
		var worst := 0.0
		for p: Vector2 in [r.position, r.position + Vector2(r.size.x, 0), r.position + Vector2(0, r.size.y), r.end]:
			var q := Vector2(minf(p.x, w.x - p.x), minf(p.y, w.y - p.y))
			var c := q + Vector2(12, 12)                              # the buttons have round corners too
			if c.x < R and c.y < R: worst = maxf(worst, c.distance_to(Vector2(R, R)) + 12.0 - R)
		ok("%s is inside the round corner" % x[0], worst <= 0.0, worst)
	for x: Array in [["hint", h.coach, "groups", h._group_box], ["map", h.minimap, "groups", h._group_box], ["menu", h._cmd.menu, "buttons", h._grid]]:
		ok("%s and %s do not overlap" % [x[0], x[2]], not x[1].get_global_rect().intersects(x[3].get_global_rect()), [x[1].get_global_rect(), x[3].get_global_rect()])
	await shot("1")
	var hit := []
	for x: Btn in h._groups + [h._cmd.build, h._cmd.worker, h._cmd.stop]:      # a finger still finds the moved buttons
		x.pressed.connect(func() -> void: hit.append(x), CONNECT_ONE_SHOT)
		await press(x)
	ok("groups and commands answer a finger", hit.size() == 7, hit.size())
	for x: Btn in [h._cmd.menu, h._cmd.help]:
		await press(x)
		ok("the button in the corner opens its window", h._over_open(), x.text)
		b.hud.pause(false)
		for i in 5: await get_tree().process_frame
	b.begin_place("corp_solar")
	await wait(0.3)
	await shot("2")
	var n := b.view.mine().size()
	await press(h._place_ok)
	ok("a building is ordered with the button in the corner", await until(func() -> bool: return b.view.mine().size() > n, 3.0) or b.placing == "", b.placing)
