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
var ice_left := 0.0
var iron_left := 0.0                  # in the fields next to own depots
var saving := false                  # for a second base
var broke := false                   # no iron and nothing to get it with: the last attack

func setup(sim: Sim, p: int) -> Bot:
	pid = p
	_link(sim)
	rng.seed = sim.rng.seed * 31 + p
	st.next = 1.0 + p * 0.3
	st.wave = ceili(lvl.wave_first * float(cfg.wave_k))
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
	ice_left = 0.0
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
	if v.me().ice > 350 and v.me().iron < 250:
		need = 1
	elif v.me().iron > 450 and v.me().ice < 120:
		need = roundi(total * 0.8)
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
		elif f.type == "ice" and depots.any(func(d: Vector2) -> bool: return f.pos.distance_to(d) < 13.0):
			ice_left += f.amount
	var price: float = Defs.buildings[fac.depot].iron + (75.0 if fac.build_mode == "drop" else 0.0)
	var coming := own.any(func(e: Ent) -> bool: return not e.is_unit and e.state != Ent.READY and e.def.get("depot", false))
	saving = (iron_left < 1900.0 or ice_left < 500.0 and v.me().ice < 300) and not coming and fields.any(func(f: Dictionary) -> bool: return f.amount > 600.0)
	broke = iron_left < 50.0 and not coming and v.me().iron < price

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
	var energy_type: String = fac.energy
	var coming := 0
	for e in own:
		if not e.is_unit and e.state != Ent.READY:
			if e.type == energy_type:
				coming += 1
			if fac.build_mode != "drop" and not _being_dug(e):
				v.command({"c": "resume", "b": e.id, "ids": []})
	var cap: int = p.cap
	if v.storm():                                              # weak panels are not a reason to build more of them
		cap = 0
		for e in own:
			if not e.is_unit and e.state == Ent.READY: cap += maxi(int(e.def.energy), 0)
	var spare: int = cap - p.used
	var first: String = cfg.producers.keys()[0]
	var margin := 3 if count(first) == 0 else 5 + count(first, true) * 2
	if spare + coming * int(Defs.buildings[energy_type].energy) < margin and cap < Defs.rules.energy_max and coming < 2:
		if v.can_afford(energy_type) == "":
			if Defs.buildings[energy_type].get("thermal", false):
				_place_borehole()
			else:
				_place(energy_type, home(), 13.0, true)
		elif spare < 2:
			return                                                 # saves for energy first
	var minutes := v.time() / 60.0
	if saving and not st.home:                                     # the iron at home runs out: a new base goes first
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
	for x: Array in cfg.plan:
		if minutes > float(x[1]) * float(lvl.tech) and count(x[0]) < int(x[2]) and v.can_afford(x[0]) == "" and p.iron > Defs.buildings[x[0]].iron + 80:
			if _place(x[0], home() + _to_centre() * 3.0, 14.0):
				return
	_research()
	if p.faction == "col" and minutes > 4.0 and p.iron > 250 and count("col_tunnel") < int(cfg.tunnels):
		if count("col_tunnel") == 0:
			_place("col_tunnel", home() + _to_centre() * 6.0, 8.0)
		else:
			_place("col_tunnel", _centre() - _to_centre() * 17.0, 7.0)
		return
	if minutes > 5.0 and p.iron > 420 and not saving:
		_expand()

## One study at a time in every laboratory, when there is something to spare.
func _research() -> void:
	var p := v.me()
	for e in own:
		if e.is_unit or not e.ready() or not e.def.has("research") or not e.queue.is_empty():
			continue
		for id: String in e.def.research:
			var d: Dictionary = Defs.ups[id]
			if v.can_afford(id) == "" and p.iron > d.iron + 150:
				v.command({"c": "train", "b": e.id, "u": id})
				break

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
	var kind := "ice" if ice_left < 500.0 and (iron_left > 600.0 or v.me().iron > v.me().ice + 300) else "iron"
	if not v.fields().any(func(f: Dictionary) -> bool: return f.type == kind and f.amount > 600.0):
		kind = "iron" if kind == "ice" else "ice"              # none known, the other one is better than nothing
	if st.expand != Vector2.ZERO and not v.fields().any(func(f: Dictionary) -> bool: return f.type == kind and f.amount > 600.0 and f.pos.distance_to(st.expand) < 9.0):
		st.expand = Vector2.ZERO                                   # that place is empty by now
	if st.expand == Vector2.ZERO:
		var bd := INF
		for f in v.fields():
			if f.type != kind or f.amount < 600.0:
				continue
			var d: float = f.pos.distance_to(home())
			if own.any(func(e: Ent) -> bool: return not e.is_unit and e.def.get("depot", false) and e.pos.distance_to(f.pos) < 13.0): continue
			if d > 13.0 and d < bd:
				bd = d
				st.expand = f.pos
		if st.expand == Vector2.ZERO:
			return
	for e in own:
		if not e.is_unit and e.def.get("depot", false) and e.pos.distance_to(st.expand) < 10.0:
			return
	if _place(fac.depot, st.expand, 7.0) or fac.build_mode != "drop":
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
	var want := int(lvl.workers) + (4 if depots > 1 or count(fac.depot, true) > 0 else 0)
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
			if not weights.has(u) or count(u) >= int(cfg.get("most", {}).get(u, 999)):
				continue
			var s: float = (count(u) + 0.5) / float(weights[u])
			if s < bs and v.can_afford(u) == "":
				bs = s
				best = u
		if best != "":
			v.command({"c": "train", "b": e.id, "u": best})

func _scout() -> void:
	if st.scout_i >= v.starts().size() or not v.memory().is_empty():
		st.scout = 0
		_survey()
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

## The ore at home runs out and no other is known: one fighter looks round the unknown places, the nearest first.
func _survey() -> void:
	if not saving or st.home or st.expand != Vector2.ZERO or iron_left > 1900.0 or army.is_empty():
		return
	if v.fields().any(func(f: Dictionary) -> bool: return f.type == "iron" and f.amount > 600.0 and f.pos.distance_to(home()) > 13.0):
		return
	var seen_: Array = st.get_or_add("been", [])
	var at: Vector2 = st.get("survey_at", Vector2.ZERO)
	if at == Vector2.ZERO or v.explored(at) or v.time() > float(st.get("survey_till", 0.0)):
		if at != Vector2.ZERO: seen_.append(at)
		at = Vector2.ZERO
		var bd := INF
		for y in range(8, int(v.size()), 10):
			for x in range(8, int(v.size()), 10):
				var p := Vector2(x, y)
				if p.distance_to(home()) < bd and p.distance_to(_centre()) < v.size() * 0.46 and not v.explored(p) and not seen_.has(p):
					bd = p.distance_to(home())
					at = p
		st.survey_at = at
		st.survey_till = v.time() + 45.0
		if at == Vector2.ZERO:
			return
	var s: Ent = null
	for u in army:
		if not st.wave_ids.has(u.id) and (s == null or u.id == int(st.get("surveyor", 0)) or s.id != int(st.get("surveyor", 0)) and u.def.speed > s.def.speed): s = u
	if s == null:
		return
	st.surveyor = s.id
	st.scout = s.id                                                # _war leaves it alone
	if s.ord != Ent.MOVE or s.dest.distance_to(at) > 6.0:
		v.command({"c": "move", "ids": [s.id], "x": at.x, "y": at.y})

# ---------------------------------------------------------------- war

func _war() -> void:
	_specials()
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
		if army.size() < strength and float(Defs.units[fac.worker].dps) > 0.0 and danger.distance_to(home()) < 12.0:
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
		if now and (free.size() >= st.wave or (free.size() >= 12 and float(lvl.wave_most) > 1.0 and v.time() > float(st.get("wave_at", 0.0)) + 150.0) or (full and free.size() > 5) or (broke and free.size() > 0)):
			var most := free.size() if full or broke or v.time() > 840.0 and float(lvl.wave_most) > 1.0 else ceili(st.wave * float(lvl.wave_most))
			alive = free.slice(0, most).map(func(u: Ent) -> int: return u.id)
			st.wave += int(lvl.wave_grow)
			st.wave_at = v.time() + float(lvl.wave_gap)
			st.target = _aim(true)
			_send(alive, true)
			_troops()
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
		if free.size() >= maxi(int(st.wave), 8) and float(lvl.wave_most) > 1.0:   # a second wave after the first
			var more := free.map(func(u: Ent) -> int: return u.id)
			_send(more, true)
			alive = alive + more
			free = []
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

## Miners hide mines before the base, soldiers sit in the bunkers.
func _specials() -> void:
	for u in army:
		if u.def.has("mines") and u.ord == Ent.IDLE and v.me().iron > 200 and v.time() > float(st.get("mine_at", 0.0)):
			var p := home() + _to_centre().rotated(rng.randf_range(-0.7, 0.7)) * rng.randf_range(13.0, 24.0)
			v.command({"c": "lay", "ids": [u.id], "x": p.x, "y": p.y})
			st.mine_at = v.time() + 12.0
	for e in own:
		if e.is_unit or not e.ready() or not e.def.has("cargo") or e.load.size() >= int(e.def.cargo):
			continue
		var in_ := army.filter(func(u: Ent) -> bool: return u.infantry() and u.fighter() and u.ord == Ent.IDLE and u.pos.distance_to(e.pos) < 20.0).slice(0, int(e.def.cargo) - e.load.size())
		if in_.size() > 0 and army.size() > 6:
			v.command({"c": "board", "ids": in_.map(func(u: Ent) -> int: return u.id), "t": e.id})

## With the big wave: troops from the orbit into the rear of the enemy.
func _troops() -> void:
	for e in own:
		if not e.is_unit and e.def.get("beacon", false) and e.ready() and v.can_orbital() == "":
			var p: Vector2 = st.target + (st.target - home()).normalized() * 6.0
			if v.command({"c": "orbital", "b": e.id, "x": p.x, "y": p.y}) != "":
				v.command({"c": "orbital", "b": e.id, "x": st.target.x, "y": st.target.y})
			return

## The nearest enemy building it remembers, else a start it has not looked at, else a random corner.
## A new wave (fresh) goes more often to the one who is ahead, judged only by what this bot has seen itself.
func _aim(fresh := false) -> Vector2:
	var best := Vector2.INF
	var only := -1
	if fresh:
		var power := {}
		for m: Dictionary in v.memory().values(): power[m.owner] = int(power.get(m.owner, 0)) + 2
		for f in foes:
			if f.is_unit: power[f.owner] = int(power.get(f.owner, 0)) + 1
		if power.size() > 1 and rng.randf() < 0.7:
			for o: int in power:
				if only < 0 or power[o] > power[only]: only = o
	for m: Dictionary in v.memory().values():
		if (only < 0 or m.owner == only) and m.pos.distance_to(home()) < best.distance_to(home()):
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
	# Nothing known: hidden buildings are seen only from close by, so first the homes of the others, then the ore, then in turns
	var places: Array[Vector2] = []
	for s: Array in v.starts():
		if Vector2(s[0], s[1]).distance_to(home()) > 12.0: places.append(Vector2(s[0], s[1]))
	for f in v.fields():
		if f.pos.distance_to(home()) > 16.0 and not places.any(func(q: Vector2) -> bool: return q.distance_to(f.pos) < 7.0): places.append(f.pos)
	for i in 12:
		places.append(_centre() + Vector2.from_angle(i * 2.4) * sqrt((i + 0.5) / 12.0) * v.size() * 0.42)
	st.look = int(st.get("look", -1)) + 1
	return places[int(st.look) % places.size()]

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
