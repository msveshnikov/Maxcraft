class_name Bot extends RefCounted
## Simple rules, no cheating: it knows only what PlayerView gives and acts through the same orders as a person.

var pid := 0
var v: PlayerView
var cfg: Dictionary
var lvl: Dictionary
var fac: Dictionary
var st := {"next": 0.0, "wave": 0, "wave_ids": [], "scout": 0, "scout_i": 0, "scout_at": 40.0, "home": false, "target": Vector2.ZERO, "expand": Vector2.ZERO, "raid_at": 150.0, "wave_at": 0.0}
var rng := RandomNumberGenerator.new()

# read anew at every decision
var own: Array[Ent]
var workers: Array[Ent]
var army: Array[Ent]
var foes: Array[Ent]
var hq: Ent
var iron_left := 0.0                  # in the fields next to own depots
var saving := false                  # for a second base
var broke := false                   # no iron and nothing to get it with: the last attack

func setup(sim: Sim, p: int) -> Bot:
	pid = p
	_link(sim)
	rng.seed = sim.rng.seed * 31 + p
	st.next = 1.0 + p * 0.3
	st.wave = int(lvl.wave_first)
	st.wave_at = float(lvl.peace)                                  # nobody is attacked before that
	st.raid_at = maxf(150.0, float(lvl.peace) + 30.0)
	return self

func _link(sim: Sim) -> void:
	v = PlayerView.new().setup(sim, pid)
	lvl = Defs.bot.levels[v.me().bot]
	cfg = Defs.bot[v.me().faction]
	fac = Defs.faction(v.me().faction)

func save() -> Dictionary:
	return {"pid": pid, "st": st.duplicate(true), "rng": [rng.seed, rng.state]}

func restore(sim: Sim, d: Dictionary) -> Bot:
	pid = d.pid
	_link(sim)
	st = d.st.duplicate(true)
	rng.seed = d.rng[0]
	rng.state = d.rng[1]
	return self

func step() -> void:
	if v.time() < st.next:
		return
	st.next = v.time() + float(lvl.think)
	own = v.mine()
	foes = v.foes()
	workers = []
	army = []
	hq = null
	for e in own:
		if e.is_unit:
			if e.worker():
				workers.append(e)
			elif not e.inside:
				army.append(e)
		elif e.type == fac.hq and (hq == null or hq.state != Ent.READY):
			hq = e
	_economy()
	_build()
	_train()
	_scout()
	_war()

func count(type: String, only_ready := false) -> int:
	var n := 0
	for e in own:
		if e.type == type and (not only_ready or e.ready()):
			n += 1
	return n

func home() -> Vector2:
	if hq != null:
		return hq.pos
	for e in own:
		if not e.is_unit:
			return e.pos
	return own[0].pos if own.size() > 0 else Vector2.ZERO

# ---------------------------------------------------------------- economy

func _economy() -> void:
	var fields := v.fields()
	var depots: Array[Vector2] = []
	iron_left = 0.0
	for e in own:
		if not e.is_unit and e.state == Ent.READY and e.def.get("depot", false):
			depots.append(e.pos)
	_plan_iron(fields, depots)
	if depots.is_empty():
		return
	var near: Array[Dictionary] = []
	for f in fields:
		for d in depots:
			if f.pos.distance_to(d) < 13.0:
				near.append(f)
				break
	var hands := {"iron": 0, "ice": 0}
	for f in near:
		hands[f.type] += f.n
	for w in workers:
		if w.ord == Ent.IDLE and not w.inside:
			_send_to_mine(w, near, hands)
	# keep the share of ice, one pair of hands at a time
	var total: int = hands.iron + hands.ice
	var need := roundi(total * float(cfg.ice_share))
	if v.me().ice > 500 and v.me().iron < 250:
		need = 1
	if absi(hands.ice - need) > 1:
		var from := "iron" if hands.ice < need else "ice"
		for w in workers:
			if w.ord == Ent.MINE and w.mstate == 0 and w.carry == 0 and w.rid >= 0 and _kind(near, w.rid) == from:
				_send_to_mine(w, near.filter(func(f: Dictionary) -> bool: return f.type != from), hands)
				break

func _plan_iron(fields: Array[Dictionary], depots: Array[Vector2]) -> void:
	for f in fields:
		if f.type == "iron" and depots.any(func(d: Vector2) -> bool: return f.pos.distance_to(d) < 13.0):
			iron_left += f.amount
	var second: String = "corp_depot" if v.me().faction == "corp" else "col_hq"
	var price: float = Defs.buildings[second].iron + (75.0 if second == "corp_depot" else 0.0)
	var coming := own.any(func(e: Ent) -> bool: return not e.is_unit and e.state != Ent.READY and e.def.get("depot", false))
	saving = iron_left < 1100.0 and not coming and fields.any(func(f: Dictionary) -> bool: return f.type == "iron")
	broke = iron_left <= 0.0 and not coming and v.me().iron < price

func _kind(fields: Array[Dictionary], i: int) -> String:
	for f in fields:
		if f.i == i:
			return f.type
	return ""

func _send_to_mine(w: Ent, near: Array, hands: Dictionary) -> void:
	var want := "ice" if hands.ice < (hands.iron + hands.ice + 1) * float(cfg.ice_share) else "iron"
	var best := {}
	var bs := INF
	for f: Dictionary in near:
		if f.n >= Defs.rules.mining.slots:
			continue
		var s: float = w.pos.distance_to(f.pos) + f.n * 3.0 + (0.0 if f.type == want else 40.0)
		if s < bs:
			bs = s
			best = f
	if not best.is_empty() and v.command({"c": "mine", "ids": [w.id], "r": best.i}) == "":
		best.n += 1
		hands[best.type] += 1

# ---------------------------------------------------------------- building

func _build() -> void:
	if hq == null:
		_place(fac.hq, home(), 14.0)
		return
	var p := v.me()
	var energy_type := "corp_solar" if p.faction == "corp" else "col_borehole"
	var coming := 0
	for e in own:
		if not e.is_unit and e.state != Ent.READY:
			if e.type == energy_type:
				coming += 1
			if fac.build_mode == "dig" and not _being_dug(e):
				v.command({"c": "resume", "b": e.id, "ids": []})
	var spare: int = p.cap - p.used
	var first: String = cfg.producers.keys()[0]
	var margin := 3 if count(first) == 0 else 5 + count(first, true) * 2
	if spare + coming * int(Defs.buildings[energy_type].energy) < margin and p.cap < Defs.rules.energy_max and coming < 2:
		if v.can_afford(energy_type) == "":
			if energy_type == "col_borehole":
				_place_borehole()
			else:
				_place(energy_type, home(), 13.0, true)
		elif spare < 2:
			return                                                 # saves for energy first
	var minutes := v.time() / 60.0
	if saving:                                                     # the iron at home runs out: a new base goes first
		_expand()
		return
	for type: String in cfg.producers:
		var want := mini(int(cfg.producers[type]), 1 + int(minutes / 3.5) if type == first else (1 if minutes > 2.5 else 0))
		if count(type) < want and v.can_afford(type) == "":
			if count(type) == 0 or p.iron > Defs.buildings[type].iron + 120:
				_place(type, home() + _to_centre() * 5.0, 12.0)
				return
	for type: String in cfg.defence:
		var want := mini(int(cfg.defence[type]), int(minutes / 2.0))
		if count(type) < want and p.iron > Defs.buildings[type].iron + 100 and v.can_afford(type) == "":
			_place(type, home() + _to_centre() * 9.0, 8.0)
			return
	if p.faction == "col" and minutes > 4.0 and p.iron > 250 and count("col_tunnel") < int(cfg.tunnels):
		if count("col_tunnel") == 0:
			_place("col_tunnel", home() + _to_centre() * 6.0, 8.0)
		else:
			_place("col_tunnel", _centre() - _to_centre() * 17.0, 7.0)
		return
	if minutes > 5.0 and p.iron > 420 and not saving:
		_expand()

func _being_dug(b: Ent) -> bool:
	for w in workers:
		if w.ord == Ent.BUILD and w.tid == b.id:
			return true
	return false

func _centre() -> Vector2:
	return Vector2.ONE * v.size() * 0.5

func _to_centre() -> Vector2:
	return (_centre() - home()).normalized()

func _cell(type: String, p: Vector2) -> Vector2i:
	var s: float = Defs.buildings[type].size
	return Vector2i((p - Vector2.ONE * s * 0.5).round())

## Tries places around p, keeping lanes between buildings.
func _place(type: String, p: Vector2, r: float, tight := false) -> bool:
	if v.can_afford(type) != "":
		return false
	var s: float = Defs.buildings[type].size
	for i in 40:
		var q := p + Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * r
		var ok := true
		for e in own:
			if not e.is_unit and maxf(absf(e.pos.x - q.x), absf(e.pos.y - q.y)) < e.radius + s * 0.5 + (0.6 if tight and e.type == type else 2.0):
				ok = false
				break
		if not ok or _in_mining_lane(q, s * 0.5 + 0.5):
			continue
		if v.can_place(type, _cell(type, q)) == "":
			return v.command({"c": "build", "type": type, "x": _cell(type, q).x, "y": _cell(type, q).y, "ids": []}) == ""
	return false

func _in_mining_lane(q: Vector2, r: float) -> bool:
	for f in v.fields():
		var d: Vector2 = f.pos - home()
		if d.length() < 13.0 and Geometry2D.get_closest_point_to_segment(q, home(), f.pos).distance_to(q) < r + 1.0:
			return true
	return false

func _place_borehole() -> void:
	var best := Vector2.INF
	for h in v.heat():
		if h.free and h.pos.distance_to(home()) < best.distance_to(home()) and v.can_place("col_borehole", _cell("col_borehole", h.pos)) == "":
			best = h.pos
	if best != Vector2.INF:
		v.command({"c": "build", "type": "col_borehole", "x": _cell("col_borehole", best).x, "y": _cell("col_borehole", best).y, "ids": []})
	elif count("col_hq") < 2 and v.can_afford("col_hq") == "":
		_place("col_hq", home(), 16.0)                           # no warm points left: a second shelter gives energy too

## A second base at the nearest free fields. The Corporation gets there by a chain of its own modules.
func _expand() -> void:
	if st.expand != Vector2.ZERO and not v.fields().any(func(f: Dictionary) -> bool: return f.type == "iron" and f.pos.distance_to(st.expand) < 9.0):
		st.expand = Vector2.ZERO                                   # that place is empty by now
	if st.expand == Vector2.ZERO:
		var bd := INF
		for f in v.fields():
			if f.type != "iron":
				continue
			var d: float = f.pos.distance_to(home())
			if d > 16.0 and d < bd:
				bd = d
				st.expand = f.pos
		if st.expand == Vector2.ZERO:
			return
	for e in own:
		if not e.is_unit and e.def.get("depot", false) and e.pos.distance_to(st.expand) < 10.0:
			return
	var type := "corp_depot" if v.me().faction == "corp" else "col_hq"
	if _place(type, st.expand, 7.0) or v.me().faction == "col":
		return
	var tip := home()
	for e in own:
		if not e.is_unit and e.pos.distance_to(st.expand) < tip.distance_to(st.expand):
			tip = e.pos
	for k in [11.0, 9.0, 7.0]:
		if _place("corp_solar", tip + (st.expand - tip).normalized() * k, 3.5):
			return

# ---------------------------------------------------------------- units

func _train() -> void:
	var p := v.me()
	var depots := count(fac.hq, true)
	var want := int(lvl.workers) + (4 if depots > 1 or count("corp_depot", true) > 0 else 0)
	var have := workers.size()
	for e in own:
		have += e.queue.count(fac.worker)
	var first: String = cfg.producers.keys()[0]
	for e in own:
		if e.type == fac.hq and e.ready() and e.queue.size() < 1 and have < want:
			if v.command({"c": "train", "b": e.id, "u": fac.worker}) == "":
				have += 1
	if count(first) == 0 and p.iron < 320:
		return                                                    # saves for the first barracks
	if saving and not broke and p.iron < 450 and not st.home:
		return
	if army.size() >= int(st.wave) + int(lvl.spare) and not st.home:
		return                                                    # the easy one keeps a small army
	var weights: Dictionary = cfg.army
	for e in own:
		if e.is_unit or not e.ready() or e.queue.size() > (0 if lvl.think < 3.0 else 1) or e.type == fac.hq:
			continue
		var best := ""
		var bs := INF
		for u: String in e.def.get("makes", []):
			var s: float = (count(u) + 0.5) / float(weights.get(u, 1))
			if s < bs and v.can_afford(u) == "":
				bs = s
				best = u
		if best != "":
			v.command({"c": "train", "b": e.id, "u": best})

func _scout() -> void:
	if st.scout_i >= v.starts().size() or not v.memory().is_empty():
		st.scout = 0
		return
	if v.time() < st.scout_at:
		return
	var s := v.ent(st.scout)
	if s == null or s.owner != pid:
		var pool := army if army.size() > 0 else workers
		if pool.is_empty():
			return
		s = pool[0]
		for u in pool:
			if u.def.speed > s.def.speed:
				s = u
		st.scout = s.id
	var at := Vector2(v.starts()[st.scout_i][0], v.starts()[st.scout_i][1])
	if at.distance_to(home()) < 12.0 or s.pos.distance_to(at) < 9.0 or (v.sees(at) and s.pos.distance_to(at) < 14.0):
		st.scout_i += 1
		if st.scout_i < v.starts().size():
			at = Vector2(v.starts()[st.scout_i][0], v.starts()[st.scout_i][1])
			v.command({"c": "move", "ids": [s.id], "x": at.x, "y": at.y})
		else:
			v.command({"c": "move", "ids": [s.id], "x": home().x, "y": home().y})
	elif s.ord != Ent.MOVE:
		v.command({"c": "move", "ids": [s.id], "x": at.x, "y": at.y})

# ---------------------------------------------------------------- war

func _war() -> void:
	# somebody is at the gates: everyone goes home
	var danger := Vector2.INF
	var strength := 0
	for f in foes:
		if not f.is_unit or not f.armed() or f.worker():
			continue
		for e in own:
			if not e.is_unit and e.dist_to(f.pos) < 11.0:
				strength += 1
				if danger == Vector2.INF or f.pos.distance_to(home()) < danger.distance_to(home()):
					danger = f.pos
				break
	if danger != Vector2.INF:
		var ids := army.filter(func(u: Ent) -> bool: return u.foe == 0 and (u.ord == Ent.IDLE or not st.home)).map(func(u: Ent) -> int: return u.id)
		if ids.size() > 0:
			v.command({"c": "amove", "ids": ids, "x": danger.x, "y": danger.y})
		if army.size() < strength and fac.worker == "col_worker" and danger.distance_to(home()) < 12.0:
			var help := workers.filter(func(w: Ent) -> bool: return w.ord != Ent.ATTACK and w.ord != Ent.BUILD).slice(0, 5)
			for f in foes:
				if f.is_unit and f.pos.distance_to(danger) < 3.0 and help.size() > 0:
					v.command({"c": "attack", "ids": help.map(func(w: Ent) -> int: return w.id), "t": f.id})
					break
		st.home = true
		st.wave_ids = []
		return
	st.home = false
	var alive: Array = st.wave_ids.filter(func(i: int) -> bool: return v.ent(i) != null)
	var free := army.filter(func(u: Ent) -> bool: return not alive.has(u.id) and u.id != st.scout)
	if alive.is_empty():
		var full: bool = v.me().used >= Defs.rules.energy_max - 6
		var now: bool = v.time() >= float(st.get("wave_at", 0.0))
		if now and (free.size() >= st.wave or (full and free.size() > 5) or (broke and free.size() > 0)):
			var most := free.size() if full or broke else ceili(st.wave * float(lvl.wave_most))
			alive = free.slice(0, most).map(func(u: Ent) -> int: return u.id)
			st.wave += int(lvl.wave_grow)
			st.wave_at = v.time() + float(lvl.wave_gap)
			st.target = _aim()
			_send(alive, true)
		elif int(cfg.raid) > 0 and free.size() >= int(cfg.raid) and v.time() > st.raid_at:
			# partisans: a small fast group bites the workers and buildings between the big waves
			free.sort_custom(func(a: Ent, b: Ent) -> bool: return a.def.speed > b.def.speed)
			alive = free.slice(0, int(cfg.raid)).map(func(u: Ent) -> int: return u.id)
			st.raid_at = v.time() + 75.0
			st.target = _aim()
			_send(alive, true)
		else:
			_gather(free)
	else:
		_gather(free)
		var us: Array[Ent] = []
		var mid := Vector2.ZERO
		for i: int in alive:
			var u := v.ent(i)
			if not u.inside:
				us.append(u)
				mid += u.pos
		if us.size() > 0:
			mid /= us.size()
			var there := foes.filter(func(f: Ent) -> bool: return f.armed() and not f.worker() and f.pos.distance_to(mid) < 13.0).size()
			if cfg.raid > 0 and there > us.size() * 1.6 and alive.size() <= int(cfg.raid):
				_retreat(alive)
				alive = []
			elif st.target.distance_to(mid) < 7.0 and foes.filter(func(f: Ent) -> bool: return f.pos.distance_to(mid) < 12.0).is_empty():
				st.target = _aim()
				_send(alive, false)
			else:
				var idle := us.filter(func(u: Ent) -> bool: return u.ord == Ent.IDLE and u.foe == 0).map(func(u: Ent) -> int: return u.id)
				if idle.size() > 0:
					if st.target.distance_to(mid) < 7.0:       # the target is gone, others stand a little farther than the guns reach
						var near := Vector2.INF
						for f in foes:
							if f.pos.distance_to(mid) < near.distance_to(mid):
								near = f.pos
						st.target = near
					v.command({"c": "amove", "ids": idle, "x": st.target.x, "y": st.target.y})
	st.wave_ids = alive

## The nearest enemy building it remembers, else a start it has not looked at, else a random corner.
func _aim() -> Vector2:
	var best := Vector2.INF
	for m: Dictionary in v.memory().values():
		if m.pos.distance_to(home()) < best.distance_to(home()):
			best = m.pos
	for f in foes:
		if best == Vector2.INF:
			best = f.pos
	if best != Vector2.INF:
		return best
	for s: Array in v.starts():
		var p := Vector2(s[0], s[1])
		if not v.explored(p):
			return p
	for i in 60:
		var p := _centre() + Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * v.size() * 0.45
		if not v.sees(p):
			return p
	return _centre()

func _send(ids: Array, use_tunnel: bool) -> void:
	if use_tunnel:
		var exit: Ent = null
		for e in own:
			if not e.is_unit and e.def.get("tunnel", false) and e.ready() and e.pos.distance_to(st.target) + 12.0 < home().distance_to(st.target):
				if exit == null or e.pos.distance_to(st.target) < exit.pos.distance_to(st.target):
					exit = e
		if exit != null and count("col_tunnel", true) > 1:
			v.command({"c": "tunnel", "ids": ids, "b": exit.id})
			return                                                  # those who come out idle are sent on by _war
	v.command({"c": "amove", "ids": ids, "x": st.target.x, "y": st.target.y})

func _retreat(ids: Array) -> void:
	for e in own:
		if not e.is_unit and e.def.get("tunnel", false) and e.ready() and e.pos.distance_to(home()) < 14.0:
			v.command({"c": "tunnel", "ids": ids, "b": e.id})
			return
	v.command({"c": "move", "ids": ids, "x": home().x, "y": home().y})

func _gather(free: Array) -> void:
	var post := home() + _to_centre() * 10.0
	var ids := free.filter(func(u: Ent) -> bool: return u.ord == Ent.IDLE and u.foe == 0 and u.pos.distance_to(post) > 7.0).map(func(u: Ent) -> int: return u.id)
	if ids.size() > 0:
		v.command({"c": "amove", "ids": ids, "x": post.x, "y": post.y})
