extends Node
## Films one shot of the trailer: --trailer --shot=<name> [--dur=] [--tall] [--aa=2], see tools/trailer/README.md.
## Frames before "FILM <n>" of the log are not used.
var main: Node
var b: Battle
var s: Sim
var P := {}                       # faction -> pid
var keys: Array = []               # [t, target, up, az, el, dist, fov]
var t := -1.0
var dur := 4.0
var shake := 0.0
var hand := 0.12
var eyes: Array = []                # [time, Vector3]: the camera stands there and only turns
var boom_r := 0.0
var _seen_boom := {}
var env: Environment
var sun: DirectionalLight3D
var acts: Array = []               # [time, Callable]
var focus := 0.0
var noise := FastNoiseLite.new()
var ticker := Callable()
var tall: Array = []               # for the vertical frame: wider by, farther by, aim higher by, camera higher by, degrees
const TALL := {
	"mars": [1.4, 1.0, 0.0, 4.0], "dig": [1.6, 1.1, 0.2, 14.0], "face": [1.65, 1.15, 0.0, 9.0], "drop": [1.45, 1.0, 0.0, 0.0],
	"corp": [1.45, 1.05, 0.0, 14.0], "ally": [1.5, 1.05, 0.0, 14.0], "art": [1.45, 1.0, 0.0, 5.0], "tunnel": [1.4, 1.0, 0.0, 9.0],
	"buggy": [1.5, 1.05, 0.0, 13.0], "mech": [1.5, 1.1, 0.0, 4.0], "tank": [1.55, 1.1, 0.0, 5.0], "sniper": [1.5, 1.35, 0.0, 6.0],
	"mines": [1.4, 1.0, 0.5, 9.0], "bomb": [1.45, 1.05, 0.6, 8.0], "final": [1.5, 1.05, 0.8, 11.0], "end": [1.6, 1.0, 1.5, 2.0],
}

func _ready() -> void:
	main = get_parent()
	seed(int(App.args.get("rs", "7")))
	App.quality = 2
	App.seen_help = true
	App.coach = false
	App.vol_music = 0.0
	App.vol_amb = 0.0
	App.vol_voice = 0.0
	App.vol_sfx = 0.9
	App.apply()
	get_viewport().msaa_3d = Viewport.MSAA_4X if App.args.get("aa", "4") == "4" else Viewport.MSAA_2X
	get_viewport().scaling_3d_scale = 1.0
	Sfx._volumes()
	await get_tree().process_frame
	noise.frequency = 0.6
	var shot: String = App.args.get("shot", "look")
	if App.args.has("tall"): tall = TALL.get(shot, [1.7, 1.1, 0.0, 0.0])
	await call("s_" + shot)
	if App.args.has("dur"): dur = float(App.args.dur)
	# the shaders and the fog settle, the match does not move yet
	b.paused = true
	t = 0.0
	if not b.cine.is_valid(): b._camera(1.0)
	for i in 4: await get_tree().process_frame
	b.paused = false
	t = 0.0
	print("FILM ", Engine.get_process_frames())
	while t < dur:
		await get_tree().process_frame
	print("CUT ", Engine.get_process_frames())
	get_tree().quit()

func _process(dt: float) -> void:
	if t < 0.0 or b == null or b.paused: return
	t += dt / Engine.time_scale
	if ticker.is_valid(): ticker.call()
	for a in acts:
		if a[0] >= 0.0 and t >= a[0]:
			a[0] = -1.0
			a[1].call()

# ------------------------------------------------------------ the set

func open(me := "corp", map := "canyons", cine := true) -> void:
	App.args.map = map
	var foes := {}
	for f in ["corp", "ally", "col"]:
		if f != me: foes[f] = "easy"
	b = main.battle(me, "easy", int(App.args.get("seed", "5")), foes)
	s = b.sim
	s.bots.clear()
	s.storm_at = 1e9
	s.storm_end = 2e9
	for i in 3: P[s.players[i].faction] = i
	for p in s.players:
		p.iron = 9000.0
		p.ice = 9000.0
	if not cine: return
	b.hud.visible = false
	b.hud.process_mode = Node.PROCESS_MODE_DISABLED
	b.view.all = true
	b._fog(); b._fog()
	b.ground.tick(1.0)
	b.world.cine = true
	b.cine = _cam
	b.cam.near = 0.25
	b.cam.far = 330.0
	_light()

func _light() -> void:
	for n in b.get_children():
		if n is DirectionalLight3D: sun = n
		if n is WorldEnvironment: env = n.environment
	sun.directional_shadow_max_distance = 80.0
	sun.shadow_opacity = 0.92
	sky = ProceduralSkyMaterial.new()
	sky.sky_curve = 0.10
	sky.ground_curve = 0.02
	sky.sun_angle_max = 9.0
	sky.sun_curve = 0.08
	var sk := Sky.new()
	sk.sky_material = sky
	env.sky = sk
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.fog_enabled = true
	env.fog_sky_affect = 0.0
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 3.0
	env.glow_enabled = true
	env.glow_intensity = 0.8
	env.glow_bloom = 0.03
	env.glow_hdr_threshold = 0.92
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.adjustment_enabled = true
	mood("day", -36, 48)

var sky: ProceduralSkyMaterial
## top of the sky, horizon and haze, sun, sun energy, ambient, ambient energy, haze, exposure, contrast, saturation
const MOODS := {
	"day": [Color(0.42, 0.27, 0.20), Color(0.80, 0.58, 0.43), Color(1.0, 0.90, 0.76), 1.25, Color(0.60, 0.62, 0.82), 0.42, 0.0065, 1.12, 1.12, 0.90],
	"dusk": [Color(0.10, 0.09, 0.17), Color(0.62, 0.42, 0.38), Color(1.0, 0.70, 0.44), 1.75, Color(0.42, 0.48, 0.82), 0.42, 0.0060, 1.22, 1.20, 0.95],
	"dust": [Color(0.40, 0.27, 0.20), Color(0.70, 0.49, 0.36), Color(1.0, 0.84, 0.66), 1.15, Color(0.58, 0.56, 0.72), 0.42, 0.014, 1.10, 1.18, 0.86],
	"dark": [Color(0.035, 0.035, 0.08), Color(0.22, 0.15, 0.20), Color(0.72, 0.76, 1.0), 0.85, Color(0.42, 0.46, 0.82), 0.42, 0.009, 1.28, 1.18, 0.98],
}
func mood(n: String, pitch: float, yaw: float) -> void:
	var m: Array = MOODS[n]
	sky.sky_top_color = m[0]
	sky.sky_horizon_color = m[1]
	sky.ground_horizon_color = m[1]
	sky.ground_bottom_color = m[1]
	sun.light_color = m[2]
	sun.light_energy = m[3]
	env.ambient_light_color = m[4]
	env.ambient_light_energy = m[5]
	env.fog_light_color = m[1]
	env.fog_density = m[6]
	env.tonemap_exposure = m[7]
	env.adjustment_contrast = m[8]
	env.adjustment_saturation = m[9]
	sun.rotation_degrees = Vector3(pitch, yaw, 0)

func U(f: String, type: String, p: Vector2, face := 999.0, tough := 1.0) -> Ent:
	var e := s._add_unit(P[f], f + "_" + type, p)
	if face < 900.0: e.face = deg_to_rad(face)
	e.max_hp *= tough
	e.hp = e.max_hp
	return e

func B(f: String, type: String, p: Vector2, state := Ent.READY) -> Ent:
	var full := f + "_" + type
	var sz := float(Defs.buildings[full].size)
	var e := s._add_building(P[f], full, Vector2i((p - Vector2.ONE * sz * 0.5).round()), state)
	return e

func go(f: String, us: Array, p: Vector2, kind := "amove") -> void:
	s.command(P[f], {"c": kind, "ids": us.map(func(u: Ent) -> int: return u.id), "x": p.x, "y": p.y})

func march(us: Array, d: Vector2, kind := Ent.MOVE) -> void:       # keeps the ranks
	for u: Ent in us:
		s._clear(u)
		u.ord = kind
		u.dest = u.pos + d
		u.place = u.pos + d
		s._go(u, u.pos + d, u.pos + d)

func skip(sec: float) -> void:
	for i in int(sec * 10):
		s.step()
		b._after_tick()
	b.world._p.clear()

func at(time: float, c: Callable) -> void: acts.append([time, c])

func clear_near(p: Vector2, r: float) -> void:                   # starting workers and houses out of the frame
	for e: Ent in s.ents.values():
		if e.pos.distance_to(p) < r: s.ents.erase(e.id)

# ------------------------------------------------------------ the camera

func K(time: float, target: Vector2, up: float, az: float, el: float, dist: float, fov := 38.0) -> void:
	keys.append([time, target, up, az, el, dist, fov])

func _val(i: int) -> Variant:
	var n := keys.size()
	if n == 1 or t <= keys[0][0]: return keys[0][i]
	for k in n - 1:
		if t <= keys[k + 1][0]:
			var x: float = (t - keys[k][0]) / (keys[k + 1][0] - keys[k][0])
			if n > 2:
				var p0: Variant = keys[maxi(k - 1, 0)][i]
				var p3: Variant = keys[mini(k + 2, n - 1)][i]
				return keys[k][i].cubic_interpolate(keys[k + 1][i], p0, p3, x) if keys[k][i] is Vector2 else cubic_interpolate(keys[k][i], keys[k + 1][i], p0, p3, x)
			return lerp(keys[k][i], keys[k + 1][i], x)
	return keys[n - 1][i]

func _cam(dt: float) -> void:
	var g: Vector2 = _val(1)
	var az := deg_to_rad(_val(3))
	var el := deg_to_rad(_val(4))
	var d: float = _val(5)
	if not tall.is_empty():
		d *= tall[1]
		el += deg_to_rad(tall[3])
	b.look = g
	b.dist = clampf(d * 1.6, 24.0, 60.0)
	var to := Vector3(g.x, b.ground.h(g) + float(_val(2)) + (0.0 if tall.is_empty() else float(tall[2])), g.y)
	var pos := to + Vector3(sin(az) * cos(el), sin(el), cos(az) * cos(el)) * d
	if not eyes.is_empty():
		pos = eyes[eyes.size() - 1][1]
		for i in eyes.size() - 1:
			if t < eyes[i + 1][0]:
				pos = (eyes[i][1] as Vector3).lerp(eyes[i + 1][1], (t - eyes[i][0]) / (eyes[i + 1][0] - eyes[i][0]))
				break
	pos.y = maxf(pos.y, b.ground.h(Vector2(pos.x, pos.z)) + 0.55)
	shake = maxf(shake - dt * 1.8, 0.0)
	for e in s.events:
		if e.e == "boom" and boom_r > 0.0 and _seen_boom.get(e.pos, -1) != s.tick:
			_seen_boom[e.pos] = s.tick
			fire(b.ground.at(e.pos, 0.4), boom_r)
		if e.e in ["land", "boom"] or e.e == "die" and Defs.buildings.has(e.get("type", "")):
			var q: Vector2 = e.pos
			shake = maxf(shake, clampf(1.1 - q.distance_to(Vector2(pos.x, pos.z)) / 40.0, 0.0, 0.8))
	var k := hand * d * 0.02 + shake * shake * 0.35 * minf(d * 0.05, 1.0)
	var f := 1.0 + shake * 22.0
	pos += Vector3(noise.get_noise_2d(t * f * 1.4, 0), noise.get_noise_2d(t * f * 1.4, 50), noise.get_noise_2d(t * f * 1.4, 90)) * k * 2.0
	b.cam.fov = _val(6)
	if not tall.is_empty(): b.cam.fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(b.cam.fov) * 0.5) * float(tall[0])))
	b.cam.look_at_from_position(pos, to + Vector3(noise.get_noise_2d(t * f, 130), noise.get_noise_2d(t * f, 170), 0) * k)
	b.cam.force_update_transform()

func storm() -> void:
	s.storm_at = s.time
	s.storm_end = s.time + 999.0
	b._dust_k = 1.0


func smash(e: Ent) -> void:                                  # falls now
	if s.ents.has(e.id): e.hp = 0.0

func _r3(up := 0.0) -> Vector3: return Vector3(randf_range(-1, 1), randf_range(-0.2 + up, 1.0 + up), randf_range(-1, 1))

## Fire, sparks, smoke: r is the size in cells.
func fire(p: Vector3, r: float) -> void:
	var w := b.world
	# from above, as the vertical frame sees it, the ground would cut the flash along a straight line: + 0.25 draws it over the ground
	var over := 0.0 if tall.is_empty() else 0.25
	w.puff(p, Vector3.ZERO, 0.16, r * 3.4, r * 2.0, Color(1.0, 0.93, 0.75), true, 1.0 + over)
	w.puff(p, Vector3.ZERO, 0.42, r * 0.6, r * 2.6, Color(1.0, 0.7, 0.4, 0.35), false, 3.0 + over)
	w._glows.append([Vector2(p.x, p.z), 0.0, Color(1.0, 0.6, 0.25) * (1.0 if tall.is_empty() else 0.4), r * 3.0])
	for i in 12 + int(r * 3): w.puff(p + _r3() * r * 0.35, _r3(0.3) * r * 1.5, randf_range(0.35, 0.85), r * randf_range(0.35, 0.6), r * randf_range(0.7, 1.1), Color(1.0, randf_range(0.17, 0.36), 0.035, 0.8), true)
	for i in 10 + int(r * 3): w.puff(p + _r3() * r * 0.4, _r3(0.5) * r * 0.9, randf_range(1.0, 2.2), r * 0.35, r * randf_range(0.8, 1.3), Color(0.035, 0.022, 0.02, 0.75), false)
	for i in 14 + int(r * 8): w.puff(p, _r3(0.7).normalized() * randf_range(3.0, 7.5) * sqrt(r), randf_range(0.5, 1.3), 0.13, 0.04, Color(1.0, randf_range(0.5, 0.8), 0.25), true, -1.0, 9.0)

func bang(p: Vector2, r: float) -> void:
	fire(b.ground.at(p, 0.6), r)
	Sfx.play("boom", 1.0, 0.03, 0.12)
	shake = maxf(shake, 0.55)

func slow(k: float) -> void: Engine.time_scale = k

# ------------------------------------------------------------ the shots

func grid(n: int, w: int, c: Vector2, dx: float, dy: float) -> Array:
	var o := []
	for i in n: o.append(c + Vector2((i % w - (w - 1) * 0.5) * dx, (i / w) * dy))
	return o

func s_mars() -> void:
	open()
	mood("dusk", -13, 118)
	dur = 5.0
	K(0, Vector2(94, 104), 4.0, 24, 6, 56, 36)
	K(5, Vector2(96, 96), 3.4, -8, 11, 21, 36)

func s_dig() -> void:
	open("col")
	mood("dusk", -16, 120)
	dur = 2.8
	var f: Dictionary = s.res[7]
	for i in 6:
		var u := U("col", "worker", s._free_near(f.pos + Vector2.from_angle(TAU * i / 6.0 + 0.3) * 2.4))
		s._mine(u, 7)
	skip(2.4)
	K(0, f.pos, 1.0, 34, 12, 8.5, 36)
	K(3, f.pos, 1.0, 8, 9, 6.6, 36)

func s_face() -> void:
	open("corp")
	mood("dusk", -10, 215)
	dur = 4.8
	var c := Vector2(96, 130)
	var gap := 0.0 if tall.is_empty() else 2.9             # the ranks come closer in the narrow frame
	for i in 7:
		U("corp", ["robot", "robot", "mech", "robot", "robot", "mech", "robot"][i], c + Vector2(gap - 5.6 - (i % 2) * 0.8 - i * 0.25, 5.0 - i * 2.3), 0)
		U("ally", ["infantry", "tank", "infantry", "infantry", "tank", "infantry", "infantry"][i], c + Vector2(5.4 - gap + (i % 2) * 0.8 + i * 0.25, 5.0 - i * 2.3), 180)
		U("col", ["militia", "buggy", "militia", "harvester", "militia", "buggy", "militia"][i], c + Vector2((i - 3) * 2.2, -14.0 + absf(i - 3) * 0.7), 90)
	b.speed = 0.0
	b.world.on_tick([])
	K(0, c + Vector2(0, 0), 2.0, 12, 2, 14, 48)
	K(4.8, c + Vector2(0, -8.5), 1.7, -3, 4, 10.5, 48)

func s_drop() -> void:                                     # the mech yard hits the ground at 2.4
	open("corp")
	mood("dusk", -18, 130)
	dur = 5.0
	var c := Vector2(96, 134)
	var hit := 2.4
	var list := [["mechyard", Vector2(0, 0), 0.0], ["assembly", Vector2(-7.0, -1.0), 0.571], ["reactor", Vector2(6.4, -1.0), 1.143], ["solar", Vector2(4.2, 4.0), 1.43], ["turret", Vector2(-4.2, 4.2), 1.714]]
	var es := []
	for l in list:
		var e := B("corp", l[0], c + l[1], Ent.DROP)
		e.t = hit + l[2]
		es.append(e)
	var down := {}
	ticker = func() -> void:
		for e: Ent in es:
			var n: Node3D = b.world.looks[e.id].node if b.world.looks.has(e.id) else null
			if n == null: continue
			if e.state == Ent.DROP and e.t < 2.2:
				for i in 3:
					b.world.puff(n.position + Vector3(randf_range(-1, 1), 0.1, randf_range(-1, 1)) * e.radius * 0.5, Vector3(randf_range(-1, 1), -9, randf_range(-1, 1)), 0.4, e.radius * 0.8, 0.3, Color(0.45, 0.72, 1.0) if i else Color(1.0, 0.75, 0.4), true)
				b.world.puff(n.position + Vector3(randf_range(-1, 1), 1.5, randf_range(-1, 1)) * e.radius * 0.5, Vector3(0, 1.5, 0), 1.6, e.radius * 0.4, e.radius * 1.1, Color(0.55, 0.42, 0.40, 0.30), false)
				if e.t < 0.8:
					var a := randf() * TAU
					b.world.puff(b.ground.at(e.pos, 0.2), Vector3(cos(a), 0.12, sin(a)) * 8.0, 0.8, 0.5, 2.2, Color(0.60, 0.33, 0.22, 0.5), false)
			elif e.state != Ent.DROP and not down.has(e.id):
				down[e.id] = 1
				shake = maxf(shake, 1.0 if down.size() == 1 else 0.6)
				for i in 46:
					var v := Vector2.from_angle(TAU * i / 46.0)
					b.world.puff(b.ground.at(e.pos + v * e.radius * 0.8, 0.3), Vector3(v.x, 0.14, v.y) * randf_range(5, 11), randf_range(0.9, 1.7), 0.7, 2.6, Color(0.62, 0.34, 0.23, 0.6), false)
				for i in 30: b.world.puff(b.ground.at(e.pos, 0.4), _r3(0.6).normalized() * randf_range(5, 11), randf_range(0.5, 1.1), 0.14, 0.04, Color(0.7, 0.88, 1.0), true, -1.0, 9.0)
	var g := b.ground.h(c)
	eyes = [[0.0, Vector3(c.x + 4.0, g + 1.0, c.y + 10.5)], [2.4, Vector3(c.x + 3.0, g + 1.2, c.y + 11.0)], [5.0, Vector3(c.x - 1.5, g + 2.8, c.y + 14.5)]]
	K(0, c, 30.0, 0, 0, 16, 52)
	K(0.7, c, 24.0, 0, 0, 16, 52)
	K(1.3, c, 12.5, 0, 0, 16, 52)
	K(1.9, c, 5.5, 0, 0, 16, 50)
	K(2.4, c, 3.6, 0, 0, 16, 48)
	K(5.0, c, 3.4, 0, 0, 16, 48)

func s_corp() -> void:
	open("corp")
	mood("day", -30, 60)
	dur = 2.8
	var c := Vector2(96, 134)
	var us := []
	for p in grid(15, 5, c, 2.0, -2.2): us.append(U("corp", "robot", p, 90))
	for x in [-7.2, 7.2]: us.append(U("corp", "mech", c + Vector2(x, -1), 90))
	us.append(U("corp", "mech", c + Vector2(0, -9), 90))
	for x in [-3, 4]: us.append(U("corp", "drone", c + Vector2(x, -3), 90))
	march(us, Vector2(0, 16))
	skip(0.6)
	K(0, c + Vector2(-0.6, 2.6), 1.6, -34, 2, 5.6, 50)
	K(2.8, c + Vector2(0.8, 7.6), 1.9, 12, 4, 7.2, 50)

func s_ally() -> void:
	open("ally")
	mood("day", -26, 100)
	dur = 2.8
	var c := Vector2(96, 134)
	var us := []
	for x in [-4.6, 0, 4.6]:
		for y in [0, -5.0]: us.append(U("ally", "tank", c + Vector2(x, y + absf(x) * -0.5), 90))
	for x in [-2.3, 2.3, -6.9, 6.9]:
		for y in [0.5, -1.4, -3.3, -5.2]: us.append(U("ally", "infantry", c + Vector2(x, y - absf(x) * 0.3), 90))
	for x in [-5.5, 5]: us.append(U("ally", "lander", c + Vector2(x, -7), 90))
	march(us, Vector2(0, 16))
	skip(0.6)
	K(0, c + Vector2(0.8, 2.6), 1.2, 34, 2, 6.0, 50)
	K(2.8, c + Vector2(-0.4, 5.6), 1.7, -8, 5, 8.0, 50)

func s_art() -> void:
	open("ally")
	mood("dark", -30, 120)
	dur = 2.8
	var c := Vector2(92, 136)
	for i in 6: U("ally", "artillery", c + Vector2(-(i % 2) * 1.2, (i - 2.5) * 2.7), 0).cd = 0.5 + i * 0.12
	for p in [Vector2(6.5, -4), Vector2(6.8, 1), Vector2(6.5, 5)]: U("ally", "infantry", c + p, 0, 9.0)
	for q in [["den", Vector2(12.5, -4)], ["hall", Vector2(12.5, 1)], ["turret", Vector2(11.2, 5)], ["workshop", Vector2(16.5, -2)]]: B("col", q[0], c + q[1])
	skip(0.3)
	K(0, c + Vector2(4, 0), 2.4, -52, 7, 13, 48)
	K(2.8, c + Vector2(6, 0), 2.4, -30, 11, 15, 48)

func s_tunnel() -> void:
	open("col")
	mood("day", -28, 140)
	dur = 2.8
	var c := Vector2(96, 136)
	var a := B("col", "tunnel", c)
	var z := B("col", "tunnel", c + Vector2(0, 20))
	var us := []
	for p in grid(14, 5, z.pos + Vector2(0, 2.5), 0.9, 0.9): us.append(U("col", "militia", p, 90))
	skip(0.2)
	s.command(P.col, {"c": "tunnel", "ids": us.map(func(u: Ent) -> int: return u.id), "b": a.id})
	for i in 200:
		skip(0.1)
		if us.filter(func(u: Ent) -> bool: return not u.inside and u.pos.distance_to(a.pos) < 5.0).size() >= 2: break
	ticker = func() -> void:
		for u: Ent in us:
			if not u.inside and u.pos.distance_to(a.pos) < 4.5 and u.ord == Ent.IDLE: march([u], Vector2(randf_range(-2.5, 2.5), 9))
	K(0, c + Vector2(0, 0.6), 1.0, 26, 3, 5.0, 50)
	K(2.8, c + Vector2(0, 1.8), 1.1, -6, 5, 6.4, 50)

func s_buggy() -> void:
	open("col")
	mood("dust", -24, 120)
	dur = 2.8
	b._dust_k = 0.0
	var c := Vector2(92, 128)
	var us := []
	for p in grid(9, 3, c, 3.0, -3.0): us.append(U("col", "buggy", p + Vector2(randf_range(-0.6, 0.6), randf_range(-0.6, 0.6)), 60))
	for p in grid(4, 4, c + Vector2(0, -5), 3.6, 2.0): us.append(U("col", "glider", p, 60))
	march(us, Vector2(8, 24))
	skip(0.7)
	K(0, c + Vector2(1.6, 4.2), 1.2, 40, 2, 7.0, 52)
	K(2.8, c + Vector2(5.2, 15.0), 1.3, -2, 3, 6.0, 52)

func s_bomb() -> void:
	open("col")
	mood("dusk", -16, 130)
	dur = 2.8
	var c := Vector2(96, 134)
	var bs := []
	for q in [["solar", Vector2(-4, 0)], ["solar", Vector2(0, 1.5)], ["solar", Vector2(4, 0)], ["depot", Vector2(-1.5, -4)]]: bs.append(B("corp", q[0], c + q[1]))
	var us := []
	for p in [Vector2(-4.5, -6), Vector2(0, -4.5), Vector2(4.5, -6), Vector2(-2.2, -9), Vector2(2.4, -9)]: us.append(U("col", "glider", c + p, 90, 9.0))
	march(us, Vector2(0, 26))
	skip(0.4)
	for i in 4:
		at([0.16, 0.36, 0.57, 0.8][i], bang.bind(bs[[3, 0, 1, 2][i]].pos, 2.6))
		at([0.18, 0.38, 0.59, 0.82][i], smash.bind(bs[[3, 0, 1, 2][i]]))
	K(0, c + Vector2(0, -0.5), 2.2, 20, 2, 12, 50)
	K(2.8, c + Vector2(0, 0), 2.6, -4, 4, 10.5, 50)

func s_mech() -> void:
	open("corp")
	mood("dark", -28, 60)
	dur = 2.2
	var c := Vector2(96, 136)
	for p in [Vector2(0, 0), Vector2(-1.5, -3.6), Vector2(-1.2, 3.8)]: U("corp", "mech", c + p, 0, 5.0)
	for p in grid(8, 4, c + Vector2(6.8, -1), 1.3, 2.6): U("col", "militia", Vector2(p.x, p.y), 180, 1.6)
	for y in [-4.5, 5]: U("col", "buggy", c + Vector2(6.0, y), 180, 1.5)
	skip(0.5)
	K(0, c + Vector2(1.5, 0), 2.3, 62, 1, 7.5, 50)
	K(2.2, c + Vector2(2.0, 0), 2.4, 40, 3, 8.5, 50)

func s_tank() -> void:
	open("ally")
	mood("dust", -26, 300)
	dur = 2.2
	var c := Vector2(96, 136)
	for i in 4: U("ally", "tank", c + Vector2(-4.2 - (i % 2) * 0.8, (i - 1.5) * 3.0), 0, 3.0).cd = 0.45 + 0.14 * i
	for i in 5: U("ally", "infantry", c + Vector2(-2.6, (i - 2) * 2.6 + 0.6), 0, 3.0)
	for i in 6: U("corp", "robot", c + Vector2(2.6 + (i % 2) * 1.5, (i - 2.5) * 1.7), 180, 0.7 if i % 2 else 2.5)
	U("corp", "mech", c + Vector2(5.0, 0), 180, 0.35)
	skip(0.4)
	K(0, c + Vector2(-0.6, 0), 1.3, -34, 4, 8.5, 50)
	K(2.2, c + Vector2(0.4, 0), 1.4, -14, 6, 9.0, 50)

func s_sniper() -> void:
	open("col")
	mood("dusk", -12, 250)
	dur = 1.8
	var c := Vector2(91, 131)
	for i in 3: U("col", "sniper", c + Vector2(-(i % 2) * 0.8, -i * 1.6), 0).cd = 1.15 + 0.3 * i
	for i in 6: U("ally", "infantry", c + Vector2(8.2 + (i % 2), i * 1.2 - 3.0), 180, 0.5).cd = 9.0
	U("col", "militia", c + Vector2(3.5, 6), 0, 9.0).cd = 9.0
	skip(0.9)
	K(0, c + Vector2(1.6, -0.4), 1.2, -38, 5, 4.6, 48)
	K(1.8, c + Vector2(2.4, -0.4), 1.2, -28, 6, 5.0, 48)

func s_mines() -> void:
	open("col")
	mood("day", -24, 130)
	boom_r = 2.6
	dur = 2.2
	var c := Vector2(96, 136)
	var us := []
	for p in grid(12, 4, c + Vector2(0, -4.5), 1.7, -1.7): us.append(U("corp", "exo", p, 90, 0.4))
	us.append(U("corp", "robot", c + Vector2(4.6, -5), 90, 0.4))
	us.append(U("corp", "robot", c + Vector2(-4.6, -5), 90, 0.4))
	for q in [Vector2(0.6, -2.0), Vector2(-2.6, -1.0), Vector2(2.9, -0.4), Vector2(-0.6, 0.6)]:
		s.mines.append({"id": s.next_id, "pos": c + q, "owner": P.col, "by": 0, "t": -1.0})
		s.next_id += 1
	march(us, Vector2(0, 12))
	skip(0.2)
	at(0.52, bang.bind(c + Vector2(2.9, -2.6), 2.2))
	K(0, c + Vector2(0, -2.8), 1.1, 18, 3, 7.0, 48)
	K(2.2, c + Vector2(0, -2.0), 1.3, 4, 5, 7.0, 48)

## The three sides at the volcano, the shelter of the Colonists blows up.
func s_final() -> void:
	open("corp")
	mood("dark", -24, 150)
	dur = 5.2
	var c := Vector2(96, 137)
	var hq := B("col", "hq", c)
	var side := []
	for q in [["den", Vector2(-7, -3)], ["workshop", Vector2(7, -3.5)], ["turret", Vector2(-4.5, 3.5)], ["turret", Vector2(4.5, 3.5)], ["bigdrill", Vector2(0, -7)]]:
		var e := B("col", q[0], c + q[1])
		e.max_hp *= 20.0
		e.hp = e.max_hp
		side.append(e)
	hq.max_hp *= 40.0
	hq.hp = hq.max_hp * 0.45
	for i in 14: U("col", ["militia", "militia", "buggy", "harvester", "militia"][i % 5], c + Vector2((i - 6.5) * 1.1, 4.5 + (i % 3) * 1.1), 90, 2.4)
	var l := []
	var r := []
	for i in 14: l.append(U("corp", ["robot", "exo", "robot", "mech"][i % 4], c + Vector2(-9.5 - (i / 5) * 2.4, (i % 5 - 2) * 2.4 + 5.0), 0, 2.2))
	for i in 14: r.append(U("ally", ["infantry", "tank", "infantry", "apc"][i % 4], c + Vector2(9.5 + (i / 5) * 2.4, (i % 5 - 2) * 2.4 + 5.0), 180, 2.2))
	for i in 3: r.append(U("ally", "lander", c + Vector2(8.0, 2.0 + i * 3.5), 180, 3.0))
	for i in 3: l.append(U("corp", "drone", c + Vector2(-8.0, 2.0 + i * 3.0), 0, 3.0))
	go("corp", l, c + Vector2(0, 5))
	go("ally", r, c + Vector2(0, 5))
	skip(1.6)
	for x in [[0.35, Vector2(-7, -3), 2.6], [0.95, Vector2(5, 4), 1.8], [1.4, Vector2(7, -3), 3.0], [1.75, Vector2(-3, 3), 1.8], [2.0, Vector2(0, -7), 3.0]]:
		at(x[0], bang.bind(c + x[1], x[2]))
	at(0.37, func() -> void: smash(side[0]))
	at(1.42, func() -> void: smash(side[1]))
	at(2.02, func() -> void: smash(side[4]))
	at(2.27, func() -> void:
		smash(hq)
		for i in 7: bang(c + Vector2.from_angle(TAU * i / 7.0) * 2.4, 2.8)
		fire(b.ground.at(c, 2.5), 6.0)
		shake = 1.0)
	at(2.5, slow.bind(0.35))
	K(0, c + Vector2(0, 3.5), 1.6, 9, 4, 12.5, 50)
	K(2.3, c + Vector2(0, 1.5), 2.4, -3, 6, 13.5, 50)
	K(5.2, c + Vector2(0, 1), 3.2, -13, 10, 18, 50)

func s_end() -> void:
	open("corp")
	mood("dusk", -8, 128)
	dur = 7.0
	K(0, Vector2(96, 96), 4.6, 10, 5, 24, 40)
	K(7, Vector2(96, 96), 5.0, -6, 7, 20, 40)

# ------------------------------------------------------------ as the player sees it

func s_phone() -> void: s_hud("corp")

func s_hud(part := "ally") -> void:
	App.args.autobot = "normal"
	b = main.battle(part, "normal", 12, {"col" if part == "corp" else "corp": "normal"})
	s = b.sim
	b.ground.tick(1.0)
	for i in 3300:
		s.step()
		if i % 30 == 0 or i > 3200: b._after_tick()
	b._after_tick()
	b.world._p.clear()
	b.world._bolts.clear()
	var me := b.view.me()
	s.bots.clear()
	var foe := 0
	for i in 3:
		if i != b.me and s.players[i].faction != "": foe = i
	var fs: Array = s.players[foe].start
	var there := Vector2(fs[0], fs[1])
	var dir := (Vector2(96, 96) - there).normalized()
	var ours := ["ally_infantry", "ally_tank", "ally_infantry", "ally_apc", "ally_lander", "ally_infantry"]
	var theirs := ["corp_robot", "corp_exo", "corp_mech", "corp_robot", "corp_drone"]
	if part == "corp":
		ours = ["corp_robot", "corp_exo", "corp_mech", "corp_robot", "corp_drone", "corp_exo"]
		theirs = ["col_militia", "col_buggy", "col_harvester", "col_sniper", "col_militia"]
	var ids := []
	for i in 18:
		ids.append(s._add_unit(b.me, ours[i % 6], s._free_near(there + dir * 15.0 + dir.orthogonal() * (i % 9 - 4) * 1.6 + dir * (i / 9) * 2.0)).id)
		if i < 14: s._add_unit(foe, theirs[i % 5], s._free_near(there + dir * 6.5 + dir.orthogonal() * (i % 7 - 3) * 1.6 - dir * (i / 7) * 2.0))
	s.command(b.me, {"c": "amove", "ids": ids, "x": there.x, "y": there.y})
	b.go_to(there + dir * 11.5, false)
	b.dist = 27.0
	b.select(ids, false)
	for i in 25:
		s.step()
		b._after_tick()
	b.hud._msg.modulate.a = 0.0
	b.hud._msg_t = 0.0
	b.hud.coach.visible = false
	b.hud._msg.visible = false
	s.storm_at = 1e9
	s.storm_end = 2e9
	b._dust_k = 0.0
	ticker = func() -> void:
		b._look_to = Vector2.INF
		b._vel = Vector2.ZERO
		b.look = there + dir * (11.5 - t * 0.9)
		b.dist = 27.0 - t * 0.8
	dur = 3.0

func s_look() -> void:
	open()
	dur = 1.0
	K(0, Vector2(96, 136), 0, 0, 55, 60, 45)
