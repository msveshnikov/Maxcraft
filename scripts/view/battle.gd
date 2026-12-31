class_name Battle extends Node3D
## One match on the screen: runs the simulation, moves the camera, turns fingers and the mouse into orders.

signal finished
signal quit
signal passed                          # a mission of the campaign has been won

const HOLD := 0.25                   # seconds of a still finger before the box
const SLOP := 18.0                   # how far a tap may slide, units of the interface
const DOUBLE := 0.35

var sim: Sim
var view: PlayerView
var me := 0
var ground: Terrain
var world: World
var hud: Hud
var cam: Camera3D

var look := Vector2(96, 96)          # the point of the map in the middle of the screen
var dist := 34.0
var _look_to := Vector2.INF
var acc := 0.0
var speed := 1.0
var paused := false
var net := false                      # the match goes over the network, see Net
var watch := false                    # nobody plays: three bots
var out := false                      # lost, but the others go on
var story: Mission                    # a mission of the campaign goes over the match
var _starved := true
var aim := "":                        # what the next tap places: "lay" a mine, "orbital" troops
	set(v):
		aim = v
		if hud != null: hud.refresh()
var _dust: ColorRect
var _dust_k := 0.0

var sel: Array[int] = []
var groups := {}
var amove := false:                    # the next tap goes with a fight
	set(v):
		amove = v
		if hud != null and hud._cmd.has("attack"):
			hud._cmd.attack.on = v
			hud._cmd.attack.queue_redraw()
var placing := ""                     # building being placed
var place_at := Vector2.ZERO
var _fog_tick := -9
var _saved_at := 0.0
var _alarm_at := -99.0
var alarm_pos := Vector2.INF
var _seen_low := false

# fingers
var fingers := {}                     # index -> position
var _start := Vector2.ZERO
var _down_at := 0.0
var _mode := ""                       # "", tap, pan, box, two, place, dead
var _box_from := Vector2.ZERO
var box := Rect2()
var box_on := false
var _tap_at := -9.0
var _tap_pos := Vector2.ZERO
var _tap_id := 0
var _vel := Vector2.ZERO
var _mouse := -Vector2.ONE                          # nowhere until it moves, or the camera would run to the corner
var _mdown := false
var _mid := false

## foes: sides of the bots with their levels, {"col": "easy", "ally": "hard"}; empty: one of the two others.
func start(faction: String, level: String, seed_ := 0, foes := {}) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = seed_ if seed_ != 0 else int(Time.get_unix_time_from_system() * 1000.0)
	me = r.randi() % 3
	var foe := (me + 1 + r.randi() % 2) % 3
	var slots := [{"faction": ""}, {"faction": ""}, {"faction": ""}]
	slots[me] = {"faction": faction, "bot": App.args.get("autobot", "")}
	if foes.is_empty():
		foes = {("col" if faction == "corp" else "corp"): level}
	watch = faction == "" or App.args.has("watch")
	if faction == "":                                      # only bots, the camera begins at the first of them
		faction = foes.keys()[0]
		slots[me] = {"faction": faction, "bot": foes[faction]}
	for f: String in foes:
		if f == faction: continue
		slots[foe] = {"faction": f, "bot": foes[f]}
		foe = 3 - me - foe
	if App.args.has("watch"):
		slots[me].bot = level
	_open(Sim.new().setup(App.map_name(), slots, r.randi()))

const SIDES := ["corp", "ally", "col"]

## A match with other people. snap: the state to go on from, empty at the start.
func start_net(cfg: Dictionary, snap: Dictionary) -> void:
	net = true
	Net.battle = self
	me = Net.my_slot()
	var s := Sim.new().setup(cfg.get("map", "canyons"), cfg.slots, cfg.seed) if snap.is_empty() else Sim.new().restore(snap)
	for i in cfg.slots.size():
		s.players[i].name = cfg.slots[i].name
	if Net.is_host():
		s.logging = true
	else:
		s.bots.clear()
	_open(s)
	if not view.me().alive: _lost_all()

func resume(d: Dictionary) -> void:
	me = d.me
	groups = d.get("groups", {})
	if d.has("story"): story = Mission.wake(self, d.story)
	var s := Sim.new().restore(d.sim)
	if story != null: story.hold(s)
	_open(s)
	look = d.look
	_camera(0.0)

func _open(s: Sim) -> void:
	sim = s
	view = PlayerView.new().setup(sim, me)
	view.all = watch
	Terrain.model_mesh("corp_hq")
	_light()
	ground = Terrain.new()
	add_child(ground)
	ground.setup(sim.map, sim)
	world = World.new()
	add_child(world)
	world.quality = App.quality
	world.setup(view, ground)
	cam = Camera3D.new()
	cam.fov = 38.0
	cam.near = 1.0
	cam.far = 160.0
	add_child(cam)
	var st: Array = view.me().start
	look = Vector2(st[0], st[1]) + (Vector2.ONE * sim.N * 0.5 - Vector2(st[0], st[1])).normalized() * 3.0
	dist = 34.0 if App.touch else 38.0
	hud = Hud.new()
	add_child(hud)
	hud.setup(self)
	world.on_tick([])
	_fog()
	_fog()
	_make_dust()
	_camera(0.0)
	Sfx.ambient(true)
	_music("calm")
	Sfx.warm(view.me().faction)
	if story != null: story.join()

func _light() -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, 38, 0)
	sun.light_color = Color(1.0, 0.92, 0.82)
	sun.light_energy = 0.78
	sun.shadow_enabled = App.quality > 0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if App.quality < 2 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 90.0
	sun.shadow_opacity = 0.75
	add_child(sun)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	var bg: Array = sim.map.get("look", {}).get("bg", [0.10, 0.045, 0.03])
	env.background_color = Color(bg[0], bg[1], bg[2])
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.78, 0.68, 0.72)
	env.ambient_light_energy = 0.42
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

func snapshot() -> Dictionary:
	var d := {"v": 3, "me": me, "look": look, "groups": groups.duplicate(true), "sim": sim.snapshot()}
	if story != null: d.story = story.save()
	return d

func autosave() -> void:
	if sim.winner < 0 and not net and not watch and not out and not App.args.has("clean"):
		App.save_match(snapshot())

func _notification(what: int) -> void:
	if sim != null and (what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_FOCUS_OUT):
		fingers.clear()
		_mode = ""
		box_on = false
		autosave()

# ---------------------------------------------------------------- time

func _process(dt: float) -> void:
	if sim == null:
		return
	dt = minf(dt, 0.1)
	if net and not Net.is_host():
		_follow(dt)
	elif not paused:
		acc += dt * speed
		var n := 0
		while acc >= Sim.DT and n < 6:
			acc -= Sim.DT
			n += 1
			sim.step()
			if net: Net.told(sim)
			_after_tick()
		if n == 6:
			acc = 0.0
	_gestures(dt)
	_keys(dt)
	_camera(dt)
	world.frame(clampf(acc / Sim.DT, 0.0, 1.0), dt)
	hud.frame(dt)
	_dust_k = move_toward(_dust_k, 1.0 if view.storm() else 0.0, dt * 0.4)
	_dust.visible = _dust_k > 0.01
	(_dust.material as ShaderMaterial).set_shader_parameter("k", _dust_k)
	(_dust.material as ShaderMaterial).set_shader_parameter("look", look * 0.012)

## The match is counted elsewhere: repeats its ticks a moment later, faster when many have gathered.
func _follow(dt: float) -> void:
	var n := Net.backlog()
	if (_starved or paused) and n < 3:
		return
	_starved = false
	acc += dt * (1.0 if n < 5 else (1.25 if n < 10 else (3.0 if n < 40 else 20.0)))
	while acc >= Sim.DT:
		acc -= Sim.DT
		if not Net.follow(sim):
			_starved = true
			acc = 0.0
			return
		_after_tick()

func _make_dust() -> void:
	var l := CanvasLayer.new()
	l.layer = 2
	add_child(l)
	_dust = ColorRect.new()
	_dust.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dust.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dust.visible = false
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/storm.gdshader")
	m.set_shader_parameter("noise", load("res://assets/textures/dust.png"))
	_dust.material = m
	l.add_child(_dust)

func _fog() -> void:
	if not view.all:
		ground.set_fog(sim.fog[me], sim.known[me])
		return
	var i := Image.create(sim.fog[me].get_width(), sim.fog[me].get_height(), false, sim.fog[me].get_format())
	i.fill(Color.WHITE)
	ground.set_fog(i, i)

## A match with others goes on without me: I see the whole map now.
func _lost_all() -> void:
	out = true
	view.all = true
	aim = ""
	stop_placing()
	select([], false)
	_fog()

signal ticked
func _after_tick() -> void:
	if sim.time - _fight_at > 30.0: _music("calm")
	ticked.emit()
	world.on_tick(sim.events)
	if sim.tick - _fog_tick >= 3:
		_fog_tick = sim.tick
		if not view.all: _fog()
		if placing != "":
			_check_place()
	var n := sel.size()
	sel = sel.filter(func(i: int) -> bool: return view.ent(i) != null)
	if sel.size() != n:
		_sel_changed()
	for e in sim.events:
		_hear(e)
	if sim.time - _saved_at > 20.0:
		_saved_at = sim.time
		autosave()
	var low := view.low_energy() and not view.all
	if low != _seen_low:
		_seen_low = low
		if low:
			hud.say("msg_low_energy", true)
	if story != null: story.tick()

func _near(p: Vector2) -> float:
	return clampf(1.25 - p.distance_to(look) / (dist * 1.1), 0.0, 1.0)

var _fight_at := -99.0

func _music(n: String) -> void:
	if sim.winner < 0 or n in ["victory", "defeat"]:
		Sfx.music(n)

func _hear(e: Dictionary) -> void:
	var own: bool = e.get("owner", -1) == me and not view.all
	var seen: bool = own or view.all or e.get("seen", 0) & view.bit
	match e.e:
		"shot":
			if seen:
				if sim.time - _fight_at > 3.0 and _near(e.from) > 0.0:
					if sim.time - _fight_at < 8.0: _music("battle")       # a real fight, not one stray shot
					_fight_at = sim.time
				if not cine.is_valid() or randf() < 0.6:
					Sfx.play({"col_sniper": "sniper", "col_militia": "rifle", "col_buggy": "rifle", "col_worker": "dig", "corp_exo": "laser2", "corp_drone": "laser2", "ally_infantry": "rifle", "ally_apc": "rifle", "ally_lander": "rifle", "ally_bunker": "rifle", "col_turret": "rifle", "ally_tank": "cannon", "ally_artillery": "cannon", "ally_turret": "sniper", "ally_interceptor": "rocket", "col_glider": "dig", "col_harvester": "dig", "ally_worker": "dig"}.get(e.type, "laser"), _near(e.from) * 0.5, 0.06, 0.1)
		"die":
			if seen:
				Sfx.play("boom" if Defs.buildings.has(e.type) or not Defs.units[e.type].tags.has("infantry") else "hurt", _near(e.pos) * 0.9, 0.08, 0.12)
			if own and Defs.buildings.has(e.type):
				hud.say("msg_lost_building", true)
		"drop":
			if own: Sfx.play("order", 0.7)
		"land":
			if own or view.sees(e.pos): Sfx.play("land", maxf(_near(e.pos), 0.25 if own else 0.0))
		"dig":
			if seen: Sfx.play("dig", _near(e.pos))
		"built":
			if own: Sfx.play("built", 0.7)
		"born":
			if own:
				Sfx.play("born", 0.4 + 0.3 * _near(e.pos))
				if Defs.units.has(e.get("type", "")): Sfx.say(e.type, "born")
		"boom":
			if seen: Sfx.play("boom", _near(e.pos) * 0.9, 0.05, 0.1)
		"board", "unload", "mine":
			if seen: Sfx.play("born", _near(e.pos) * 0.5, 0.2)
		"learned":
			if own:
				Sfx.play("built", 0.9)
				hud.tell(tr("msg_learned") % tr(e.type))
				Sfx.news("learned")
		"studied":
			if own:
				Sfx.play("built", 0.8)
				hud.tell(tr("msg_studied") % tr(e.type))
		"storm_soon":
			hud.say("msg_storm_soon", true)
			Sfx.play("storm", 0.5, 1.0, 0.0)
		"storm":
			hud.say("msg_storm", true)
			Sfx.play("storm", 1.0, 1.0, 0.0)
		"out":
			hud.tell(tr("msg_out") % hud.who(e.owner))
			if sim.winner < 0: Sfx.news("defeat" if e.owner == me and not watch else "out")
			if e.owner == me and sim.winner < 0 and not watch:
				_lost_all()
				hud.beaten()
		"tunnel":
			if seen: Sfx.play("dig", _near(e.pos) * 0.5, 0.2)
		"alarm":
			if own and sim.time - _alarm_at > 12.0 and _near(e.pos) < 0.3:
				_alarm_at = sim.time
				alarm_pos = e.pos
				hud.say("msg_base_attacked" if e.base else "msg_army_attacked", true)
				hud.minimap.ping(e.pos, Color(1, 0.2, 0.15))
				if not e.base: Sfx.fire(view.me().faction)
				Sfx.play("alarm", 0.8, 1.0, 0.0)
		"empty":
			if view.sees(sim.res[e.r].pos): hud.say("msg_empty")
		"win":
			App.drop_match()
			amove = false
			stop_placing()
			aim = ""
			Sfx.play("win" if e.owner == me or watch else "lose", 1.0, 0.0, 0.0)
			_music("victory" if e.owner == me or watch else "defeat")
			if not watch: Sfx.news("victory" if e.owner == me else "defeat")
			hud.result(e.owner == me)

# ---------------------------------------------------------------- camera

var cine := Callable()                        # the trailer moves the camera itself

func _camera(dt: float) -> void:
	if cine.is_valid():
		cine.call(dt)
		return
	if _look_to != Vector2.INF:
		look = look.lerp(_look_to, 1.0 - exp(-dt * 14.0))
		if look.distance_to(_look_to) < 0.05:
			_look_to = Vector2.INF
	elif _mode == "" and _vel.length() > 0.5:
		look += _vel * dt
		_vel *= exp(-dt * 7.0)
	look = look.clamp(Vector2(6, 6), Vector2(sim.N - 6, sim.N - 4))
	dist = clampf(dist, 18.0, 62.0)
	var pitch := deg_to_rad(lerpf(48.0, 60.0, (dist - 18.0) / 44.0))
	var at := Vector3(look.x, ground.h(look) * 0.4, look.y)
	cam.position = at + Vector3(0, sin(pitch), cos(pitch)) * dist
	cam.rotation = Vector3(-pitch, 0, 0)
	cam.force_update_transform()

func go_to(p: Vector2, soft := true) -> void:
	_vel = Vector2.ZERO
	if soft:
		_look_to = p
	else:
		_look_to = Vector2.INF
		look = p

## The point of the ground under a point of the screen.
func pick(s: Vector2) -> Vector2:
	var o := cam.project_ray_origin(s)
	var d := cam.project_ray_normal(s)
	var y := 0.3
	var p := Vector2.ZERO
	for i in 4:
		var t := (y - o.y) / minf(d.y, -0.05)
		p = Vector2(o.x + d.x * t, o.z + d.z * t).clamp(Vector2.ZERO, Vector2.ONE * (sim.N - 0.01))
		y = ground.h(p)
	return p

## The same on a flat plane: for dragging the map.
func _flat(s: Vector2) -> Vector2:
	var o := cam.project_ray_origin(s)
	var d := cam.project_ray_normal(s)
	var t := -o.y / minf(d.y, -0.08)
	return Vector2(o.x + d.x * t, o.z + d.z * t)

func on_screen(e: Ent) -> Vector2:
	return cam.unproject_position(ground.at(e.pos, float(e.def.model_h) * 0.45 + float(e.def.get("hover", 0.0))))

func _pan(from: Vector2, to: Vector2) -> Vector2:
	var d := _flat(from) - _flat(to)
	look += d
	_look_to = Vector2.INF
	_camera(0.0)
	return d

func zoom(k: float, at: Vector2) -> void:
	var a := _flat(at)
	dist = clampf(dist * k, 18.0, 62.0)
	_camera(0.0)
	look += a - _flat(at)
	_look_to = Vector2.INF
	_camera(0.0)

# ---------------------------------------------------------------- what is under the finger

## Things under a point: an enemy or own unit first, then a building. slack is how far from it one may miss.
func thing_at(s: Vector2, slack: float) -> Ent:
	var best: Ent = null
	var bs := 1.0
	for e in view.shown():
		if e.is_unit and not e.inside:
			var c := on_screen(e)
			var r := maxf((cam.unproject_position(ground.at(e.pos, float(e.def.model_h))) - cam.unproject_position(ground.at(e.pos))).length() * 0.55, 6.0) + slack
			var k := c.distance_to(s) / r
			if k < bs:
				bs = k
				best = e
	if best != null:
		return best
	var g := pick(s)
	for e in view.shown():
		if not e.is_unit and e.state != Ent.DROP:
			if e.dist_to(g) < 0.15 or on_screen(e).distance_to(s) < e.radius * 0.6 * _cell_px():
				return e
	return null

func _cell_px() -> float:
	return get_viewport().get_visible_rect().size.y / (2.0 * dist * tan(deg_to_rad(cam.fov * 0.5)))

func field_at(s: Vector2) -> int:
	var best := -1
	var bd := maxf(1.9, 34.0 / _cell_px())
	var g := pick(s)
	for f in view.fields():
		var d: float = minf(f.pos.distance_to(g), f.pos.distance_to(g + Vector2(0, 0.9)))
		if d < bd:
			bd = d
			best = f.i
	return best

func ghost_at(s: Vector2) -> Vector2:                  # a remembered building
	var g := pick(s)
	for m: Dictionary in view.memory().values():
		if m.pos.distance_to(g) < Defs.buildings[m.type].size * 0.6:
			return m.pos
	return Vector2.INF

# ---------------------------------------------------------------- selection

func ents(ids: Array) -> Array[Ent]:
	var out: Array[Ent] = []
	for i: int in ids:
		var e := view.ent(i)
		if e != null:
			out.append(e)
	return out

func own_units() -> Array[Ent]:
	var out: Array[Ent] = []
	for e in ents(sel):
		if e.owner == me and e.is_unit:
			out.append(e)
	return out

func select(ids: Array, sound := true) -> void:
	sel.assign(ids)
	aim = ""
	hud.close_build()                                     # or the list would hide the panel of the chosen thing
	if amove and own_units().is_empty():
		amove = false
	_sel_changed()
	if sound and sel.size() > 0 and not view.all:
		Sfx.play("select", 0.5)
		_reply(own_units(), "sel")

func _sel_changed() -> void:
	world.selected = {}
	for i in sel:
		world.selected[i] = true
	hud.refresh()

func select_army() -> void:
	var a := view.mine().filter(func(e: Ent) -> bool: return e.is_unit and not e.worker())
	if a.is_empty():
		hud.say("msg_no_army")
		return
	select(_ids(a))

var _maker_i := 0
## Opens the panel where fighters are ordered; the next press takes the next such building.
func select_maker() -> void:
	var a := view.mine().filter(func(e: Ent) -> bool: return not e.is_unit and e.def.has("makes") and not e.def.get("depot", false))
	var r := a.filter(func(e: Ent) -> bool: return e.state == Ent.READY)
	if r.is_empty():
		var type: String = Coach.PLAN[view.me().faction].make
		if a.size() > 0:
			select([a[0].id])
			go_to(a[0].pos)
			hud.say("msg_maker_wait")
		else:
			if not hud._build_open: hud.toggle_build()
			hud.say("msg_no_maker_" + type)
		return
	# the one with the shortest queue; the next press takes another one
	r.sort_custom(func(x: Ent, y: Ent) -> bool: return x.queue.size() < y.queue.size() or x.queue.size() == y.queue.size() and x.id < y.id)
	if sel.size() == 1 and r[0].id == sel[0]:
		_maker_i = (_maker_i + 1) % r.size()
	elif sel.size() != 1 or not r.any(func(e: Ent) -> bool: return e.id == sel[0]):
		_maker_i = 0
	var m: Ent = r[_maker_i]
	if sel.size() == 1 and m.id == sel[0]:
		m = r[(_maker_i + 1) % r.size()]
	select([m.id])
	go_to(m.pos + Vector2(0, 3))

## Where the enemy may be: the nearest building seen before, else the starts nobody has looked at.
func enemy_guess() -> Array[Vector2]:
	if story != null and not story.target().is_empty(): return story.target()
	var out: Array[Vector2] = []
	var home := Vector2(view.me().start[0], view.me().start[1])
	for m: Dictionary in view.memory().values():
		out.append(m.pos)
	if out.is_empty():
		for e in view.shown():
			if e.owner != me: out.append(e.pos)
	if out.is_empty():
		for s: Array in view.starts():
			if not view.explored(Vector2(s[0], s[1])): out.append(Vector2(s[0], s[1]))
	out.sort_custom(func(x: Vector2, y: Vector2) -> bool: return x.distance_to(home) < y.distance_to(home))
	return out

## Seconds in which no enemy attacks yet.
func calm() -> float:
	var t := 0.0
	for i in sim.players.size():
		if i != me and sim.players[i].bot != "" and Defs.bot.levels.has(sim.players[i].bot):
			t = maxf(t, float(Defs.bot.levels[sim.players[i].bot].peace) - sim.time)
	return t

var _idle_i := 0
func select_idle() -> void:
	var a := view.mine().filter(func(e: Ent) -> bool: return e.worker() and e.ord == Ent.IDLE and not e.inside)
	if a.is_empty():
		hud.say("msg_no_idle")
		return
	_idle_i = (_idle_i + 1) % a.size()
	select([a[_idle_i].id])
	go_to(a[_idle_i].pos)

func group_save(k: int) -> void:
	var u := own_units()
	if u.is_empty():
		hud.say("msg_group_empty")
		return
	groups[k] = _ids(u)
	Sfx.play("order", 0.7)
	hud.say("msg_group_saved")

func group_take(k: int) -> void:
	var g: Array = groups.get(k, []).filter(func(i: int) -> bool: return view.ent(i) != null)
	groups[k] = g
	if g.is_empty():
		hud.say("msg_group_hint")
		return
	var again: bool = sel == g
	select(g)
	if again:                                              # the second tap moves the camera there
		var c := Vector2.ZERO
		for e in ents(g):
			c += e.pos
		go_to(c / g.size())

func same_on_screen(e: Ent) -> void:
	var r := get_viewport().get_visible_rect()
	select(_ids(view.mine().filter(func(o: Ent) -> bool: return o.type == e.type and not o.inside and r.has_point(on_screen(o)))))

func _ids(a: Array) -> Array:
	return a.map(func(e: Ent) -> int: return e.id)

func _box_select(r: Rect2) -> void:
	var a := view.mine().filter(func(e: Ent) -> bool: return e.is_unit and not e.inside and r.has_point(on_screen(e)))
	var fight := a.filter(func(e: Ent) -> bool: return not e.worker())
	if fight.size() > 0:                                   # soldiers without the workers that got into the box
		a = fight
	if a.is_empty():
		a = view.mine().filter(func(e: Ent) -> bool: return not e.is_unit and r.has_point(on_screen(e))).slice(0, 1)
	if a.size() > 0:
		select(_ids(a))

# ---------------------------------------------------------------- orders

func order(c: Dictionary, p := Vector2.INF, color := Color(0.4, 1.0, 0.5), kind := 0) -> bool:
	var err := "err_no"
	if out or watch:
		return false
	if net and not Net.is_host():
		err = sim.check(me, c)
		if err == "": Net.command(c)
	else:
		err = view.command(c)
	if err != "":
		hud.say(err, true)
		Sfx.play("error", 0.6)
		return false
	if p != Vector2.INF:
		world.ping(p, color, kind)
	Sfx.play("order", 0.45, 0.08)
	if c.has("ids"):
		_reply(ents(c.ids), {"attack": "hit", "amove": "hit", "mine": "work", "build": "work", "resume": "work", "lay": "work"}.get(c.c, "go"))
	return true

func refused(err: String) -> void:
	hud.say(err, true)
	Sfx.play("error", 0.6)

## Somebody stopped the match for everybody, or let it go on.
func net_pause(on: bool, who: String) -> void:
	if sim.winner >= 0:
		return
	paused = on
	if on: hud.net_paused(who)
	else: hud.close()

func unload() -> void:
	order({"c": "unload", "ids": sel.duplicate()})

func toggle_aim(kind: String) -> void:
	if kind == "orbital" and aim == "":
		var why := view.can_orbital()
		if why != "":
			refused(why)
			return
	aim = "" if aim == kind else kind

## The tap that chooses where the mine or the troops go.
func _aimed(p: Vector2) -> void:
	var g := pick(p)
	var done := false
	if aim == "lay":
		done = order({"c": "lay", "ids": _ids(own_units()), "x": g.x, "y": g.y}, g, Color(1.0, 0.6, 0.25), 3)
	elif sel.size() == 1:
		done = order({"c": "orbital", "b": sel[0], "x": g.x, "y": g.y}, g, Color(0.45, 0.85, 1.0), 3)
	if done:
		aim = ""

## One voice answers for the whole squad: the most numerous kind of unit in it.
func _reply(who: Array[Ent], kind: String) -> void:
	var n := {}
	for e in who:
		if e.is_unit and (kind != "work" or e.worker()):
			n[e.type] = n.get(e.type, 0) + 1
	if n.is_empty():
		return
	var best: String = n.keys().reduce(func(a: String, b: String) -> String: return b if n[b] > n[a] else a)
	Sfx.say(best, "go" if kind == "hit" and Defs.units[best].tags.has("worker") else kind)

func act(s: Vector2, slack: float) -> bool:
	## The order that fits the thing under the finger. False: there was nothing to order to.
	var u := own_units()
	if u.is_empty():
		var b := ents(sel)
		if b.size() == 1 and b[0].owner == me and b[0].def.has("makes"):    # rally point
			var g := pick(s)
			var r := field_at(s)
			return order({"c": "rally", "b": b[0].id, "x": g.x, "y": g.y, "r": r}, g)
		return false
	var ids := _ids(u)
	var e := thing_at(s, slack)
	if e != null and e.owner != me:
		amove = false
		return order({"c": "attack", "ids": ids, "t": e.id}, e.pos, Color(1, 0.3, 0.2))
	if e != null and not e.is_unit:
		if e.def.get("tunnel", false) and e.state == Ent.READY:
			amove = false
			return order({"c": "tunnel", "ids": ids, "b": e.id}, e.pos)
		if e.owner == me and e.def.has("cargo") and e.state == Ent.READY and u.any(func(w: Ent) -> bool: return w.infantry()):
			return order({"c": "board", "ids": _ids(u.filter(func(w: Ent) -> bool: return w.infantry())), "t": e.id}, e.pos, Color(0.5, 0.9, 1.0))
		if e.state == Ent.PLAN or e.state == Ent.DIG:
			if u.any(func(w: Ent) -> bool: return w.worker()):
				return order({"c": "resume", "b": e.id, "ids": ids}, e.pos)
	if e != null and e.is_unit and e.def.has("cargo") and u.any(func(w: Ent) -> bool: return w.infantry()):
		return order({"c": "board", "ids": _ids(u.filter(func(w: Ent) -> bool: return w.infantry())), "t": e.id}, e.pos, Color(0.5, 0.9, 1.0))
	var f := field_at(s)
	if f >= 0 and not amove and u.any(func(w: Ent) -> bool: return w.worker()):
		return order({"c": "mine", "ids": ids, "r": f}, sim.res[f].pos, Color(1.0, 0.8, 0.3))
	var g := ghost_at(s)
	if g != Vector2.INF:
		amove = false
		return order({"c": "amove", "ids": ids, "x": g.x, "y": g.y}, g, Color(1, 0.3, 0.2))
	g = pick(s)
	var ok := order({"c": "amove" if amove else "move", "ids": ids, "x": g.x, "y": g.y}, g, Color(1, 0.35, 0.2) if amove else Color(0.4, 1.0, 0.5))
	amove = false
	hud.refresh()
	return ok

func stop_units() -> void:
	if own_units().size() > 0:
		order({"c": "stop", "ids": _ids(own_units())})

func toggle_amove() -> void:
	if own_units().is_empty():
		hud.say("msg_select_first")
		return
	amove = not amove
	hud.refresh()

# ---------------------------------------------------------------- placing a building

func begin_place(type: String) -> void:
	aim = ""
	var why := view.can_afford(type)
	if why != "":
		hud.say(why, true)
		Sfx.play("error", 0.6)
		return
	placing = type
	amove = false
	world.show_place(type)
	if Defs.buildings[type].get("thermal", false):
		world.hints = []
		var best := Vector2.INF
		for h in view.heat():
			if h.free:
				world.hints.append(h.pos)
				if h.pos.distance_to(look) < best.distance_to(look):
					best = h.pos
		place_at = best if best != Vector2.INF else look
		if best != Vector2.INF and best.distance_to(look) > 8.0:
			go_to(best)
	else:
		place_at = _free_place(type, look)
	_check_place()
	hud.refresh()

## The nearest place to the middle of the screen where it can stand, so that one tap is often enough.
func _free_place(type: String, p: Vector2) -> Vector2:
	for r in range(0, 9):
		for i in maxi(r * 6, 1):
			var q := p + Vector2.from_angle(TAU * i / maxf(r * 6, 1)) * r
			if view.can_place(type, _cell(type, q)) == "":
				return q
	return p

func _cell(type: String, p: Vector2) -> Vector2i:
	return Vector2i((p - Vector2.ONE * float(Defs.buildings[type].size) * 0.5).round())

func _check_place() -> void:
	var s: float = Defs.buildings[placing].size
	if Defs.buildings[placing].get("thermal", false):      # sticks to a warm point
		for h in view.heat():
			if h.pos.distance_to(place_at) < 3.0:
				place_at = h.pos
	var c := _cell(placing, place_at)
	var why := view.can_place(placing, c)
	world.move_place(Vector2(c) + Vector2.ONE * s * 0.5, why == "")
	hud.place_state(why)

func move_place(p: Vector2) -> void:
	place_at = p
	_check_place()

func confirm_place() -> void:
	var c := _cell(placing, place_at)
	var ids := _ids(own_units())
	if order({"c": "build", "type": placing, "x": c.x, "y": c.y, "ids": ids}, world.place_cell, Color(0.4, 1.0, 0.5), 1):
		if Defs.buildings[placing].get("wall", false) and view.can_afford(placing) == "":
			place_at = _free_place(placing, world.place_cell + Vector2(Defs.buildings[placing].size, 0))      # a wall goes on
			_check_place()
		elif not Input.is_key_pressed(KEY_SHIFT):
			hud.close_build()
			stop_placing()

func stop_placing() -> void:
	placing = ""
	world.hide_place()
	hud.refresh()

# ---------------------------------------------------------------- fingers

## Fingers and the mouse that began on the map stay with the map, even when they slide over a button.
func _input(ev: InputEvent) -> void:
	if sim == null:
		return
	if ev is InputEventScreenTouch and not ev.pressed and fingers.has(ev.index):
		_touch(ev.index, ev.position, false)
		get_viewport().set_input_as_handled()
	elif ev is InputEventScreenDrag and fingers.has(ev.index):
		_drag(ev.index, ev.position)
		get_viewport().set_input_as_handled()
	elif ev is InputEventMouse and ev.device != InputEvent.DEVICE_ID_EMULATION:
		_mouse = ev.position
		if _mid or _mdown and (ev is InputEventMouseMotion or ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and not ev.pressed):
			_mouse_input(ev)
			get_viewport().set_input_as_handled()

func _unhandled_input(ev: InputEvent) -> void:
	if sim == null or paused or sim.winner >= 0:
		return
	if ev is InputEventScreenTouch:
		_touch(ev.index, ev.position, ev.pressed)
	elif ev is InputEventMouse:
		if ev.device == InputEvent.DEVICE_ID_EMULATION:       # made from a finger
			return
		_mouse_input(ev)
	elif ev is InputEventKey and ev.pressed and not ev.echo:
		_key(ev)
	elif ev is InputEventMagnifyGesture:
		zoom(1.0 / ev.factor, ev.position)

func _now() -> float:
	return Time.get_ticks_msec() / 1000.0

func _touch(i: int, p: Vector2, down: bool) -> void:
	if down:
		fingers[i] = p
		if fingers.size() == 1:
			_start = p
			_down_at = _now()
			_vel = Vector2.ZERO
			_look_to = Vector2.INF
			_mode = "place" if placing != "" else "tap"
			if placing != "":
				_box_from = place_at - pick(p)
		elif fingers.size() == 2:
			_mode = "two"
			box_on = false
		return
	if not fingers.has(i):
		return
	fingers.erase(i)
	if _mode == "tap" and _now() - _down_at < 0.6:
		tap(p)
	elif _mode == "place" and p.distance_to(_start) < SLOP:
		move_place(pick(p))
	elif _mode == "box" and box_on:
		_box_select(box)
	elif _mode == "box":
		tap(p)
	box_on = false
	_mode = "" if fingers.is_empty() else "dead"

func _drag(i: int, p: Vector2) -> void:
	if not fingers.has(i):
		return
	var old: Vector2 = fingers[i]
	match _mode:
		"tap":
			if p.distance_to(_start) > SLOP:
				_mode = "pan"
				_pan(_start, p)
		"pan":
			var d := _pan(old, p)
			_vel = _vel.lerp(d / maxf(get_process_delta_time(), 0.008), 0.35).limit_length(60.0)
		"box":
			box = Rect2(_box_from, Vector2.ZERO).expand(p)
			box_on = box.size.length() > SLOP
		"place":
			if p.distance_to(_start) > SLOP * 0.6:
				move_place((pick(p) + _box_from).clamp(Vector2.ONE, Vector2.ONE * (sim.N - 1)))
		"two":
			var k: Array = fingers.keys()
			if k.size() >= 2 and (i == k[0] or i == k[1]):
				var o: Vector2 = fingers[k[1] if i == k[0] else k[0]]
				var m0 := (old + o) * 0.5
				var m1 := (p + o) * 0.5
				var z := old.distance_to(o) / maxf(p.distance_to(o), 20.0)
				_pan(m0, m1)
				zoom(z, m1)
	fingers[i] = p

func _gestures(_dt: float) -> void:
	if _mode == "tap" and fingers.size() == 1 and _now() - _down_at >= HOLD:
		_mode = "box"
		_box_from = _start
		box = Rect2(_start, Vector2.ZERO)
		Input.vibrate_handheld(25)
		hud.hold_mark(_start)
	if _mode == "pan" and fingers.size() == 1:
		_vel *= 0.9

func tap(p: Vector2) -> void:
	if aim != "":
		_aimed(p)
		return
	var slack := 26.0
	var e := thing_at(p, slack)
	var twice := _now() - _tap_at < DOUBLE and _tap_pos.distance_to(p) < 60.0
	_tap_at = _now()
	_tap_pos = p
	var u := own_units()
	if u.size() > 0 and e != null and e.owner == me:
		e = thing_at(p, 6.0)                              # with a squad in hand a tap beside an own unit is an order
	if e != null and e.owner == me and not amove:
		if twice and _tap_id == e.id and e.is_unit:
			same_on_screen(e)
			return
		_tap_id = e.id
		var special: bool = u.size() > 0 and e.def.has("cargo") and not u.has(e) and u.any(func(w: Ent) -> bool: return w.infantry()) or u.size() > 0 and not e.is_unit and (e.def.get("tunnel", false) and e.state == Ent.READY or (e.state == Ent.PLAN or e.state == Ent.DIG) and u.any(func(w: Ent) -> bool: return w.worker()))
		if not special:
			select([e.id])
			return
	elif e != null and u.is_empty():
		select([e.id])                                    # to look at the enemy
		return
	if not act(p, slack) and e == null:
		select([])

# ---------------------------------------------------------------- mouse and keys

func _mouse_input(ev: InputEventMouse) -> void:
	_mouse = ev.position
	if ev is InputEventMouseMotion:
		if _mid:
			_pan(ev.position - ev.relative, ev.position)
		elif placing != "":
			move_place(pick(ev.position))
		elif _mdown:
			box = Rect2(_box_from, Vector2.ZERO).expand(ev.position)
			box_on = box.size.length() > 10.0
		return
	var b := ev as InputEventMouseButton
	match b.button_index:
		MOUSE_BUTTON_WHEEL_UP:
			if b.pressed: zoom(0.9, b.position)
		MOUSE_BUTTON_WHEEL_DOWN:
			if b.pressed: zoom(1.0 / 0.9, b.position)
		MOUSE_BUTTON_MIDDLE:
			_mid = b.pressed
		MOUSE_BUTTON_RIGHT:
			if b.pressed:
				if placing != "":
					stop_placing()
				elif aim != "":
					aim = ""
				else:
					amove = false
					act(b.position, 4.0)
		MOUSE_BUTTON_LEFT:
			if b.pressed:
				if placing != "":
					move_place(pick(b.position))
					confirm_place()
				elif aim != "":
					_aimed(b.position)
				elif amove:
					act(b.position, 4.0)
				else:
					_mdown = true
					_box_from = b.position
			elif _mdown:
				_mdown = false
				if box_on:
					_box_select(box)
				else:
					var e := thing_at(b.position, 4.0)
					if e != null:
						if e.is_unit and e.owner == me and (_now() - _tap_at < DOUBLE and _tap_id == e.id or b.ctrl_pressed):
							same_on_screen(e)
						elif b.shift_pressed and e.owner == me and e.is_unit:
							var ids := _ids(own_units())
							if ids.has(e.id): ids.erase(e.id)
							else: ids.append(e.id)
							select(ids)
						else:
							select([e.id])
						_tap_id = e.id
					elif not own_units().size() > 0:
						select([])
					_tap_at = _now()
				box_on = false

func _key(ev: InputEventKey) -> void:
	var k := ev.physical_keycode
	if k >= KEY_1 and k <= KEY_9:
		if ev.ctrl_pressed:
			group_save(k - KEY_0)
		else:
			group_take(k - KEY_0)
		return
	match k:
		KEY_ESCAPE:
			if placing != "": stop_placing()
			elif aim != "": aim = ""
			elif amove: toggle_amove()
			else: hud.pause(true)
		KEY_F: toggle_amove()
		KEY_A:                                                  # with an army it is an order, without one the camera
			if own_units().size() > 0: toggle_amove()
		KEY_X: stop_units()
		KEY_F2, KEY_Q: select_army()
		KEY_F1, KEY_E: select_idle()
		KEY_B:
			if not view.all: hud.toggle_build()
		KEY_U: unload()
		KEY_G: toggle_aim("lay")
		KEY_T: select_maker()
		KEY_SPACE:
			if alarm_pos != Vector2.INF: go_to(alarm_pos)

func _keys(dt: float) -> void:
	if paused or App.touch or App.args.has("autotest"):
		return
	var d := Vector2(Input.get_axis("ui_left", "ui_right"), Input.get_axis("ui_up", "ui_down"))
	if Input.is_physical_key_pressed(KEY_A) and own_units().is_empty(): d.x -= 1
	if Input.is_physical_key_pressed(KEY_D): d.x += 1
	if Input.is_physical_key_pressed(KEY_W): d.y -= 1
	if Input.is_physical_key_pressed(KEY_S) : d.y += 1
	var r := get_viewport().get_visible_rect().size
	if get_window().has_focus() and Rect2(Vector2.ZERO, r).has_point(_mouse) and not OS.has_feature("web"):
		if _mouse.x < 6: d.x -= 1
		if _mouse.x > r.x - 6: d.x += 1
		if _mouse.y < 6: d.y -= 1
		if _mouse.y > r.y - 6: d.y += 1
	if d != Vector2.ZERO:
		_look_to = Vector2.INF
		look += d.limit_length(1.0) * dist * 0.95 * dt
