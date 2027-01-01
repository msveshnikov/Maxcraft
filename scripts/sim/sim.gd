class_name Sim extends RefCounted
## The whole match without graphics. step() is one tick (10 a second). Orders come only through command(),
## as plain dictionaries, so the same code will serve a network host. snapshot() / restore() hold everything.

const DT := 0.1
const HASH := 4                                           # side of a bucket of the neighbour search, cells
const PATHS_PER_TICK := 8
const FAR_TICKS := 20                                     # so long it remembers whether an enemy can be reached

var map: Dictionary
var N := 0
var base_block := PackedByteArray()                      # rock
var block := PackedByteArray()                           # rock and buildings
var astar := AStarGrid2D.new()

var tick := 0
var time := 0.0
var next_id := 1
var rng := RandomNumberGenerator.new()
var ents := {}                                            # id -> Ent
var players: Array[Dictionary] = []
const DRY := 2.0                                         # a vein never ends, but the last crumbs are carried by two
var res: Array[Dictionary] = []                          # {type, pos, amount, n}
var heat: Array[Dictionary] = []                         # {pos, b}: b is the borehole on it
var winner := -1                                          # -1 the match goes on
var scripted := false                                     # a mission of the campaign: it decides itself who is out and who has won
var bots: Array[Bot] = []
var storm_at := 0.0                                        # the next dust storm, or the one that blows now
var storm_end := 0.0
var drops: Array[Dictionary] = []                        # troops on the way from the orbit: {owner, pos, t}
var mines: Array[Dictionary] = []                        # {id, pos, owner, by, t}
var log := []                                             # orders that were carried out since the last tick, for the network
var logging := false
var split := 0                                             # orders of people come before it, of bots after it
var _told := 0                                            # events that the screen has already got

var events: Array[Dictionary] = []                       # of the last tick, for graphics and sound
var fog: Array[Image] = []                                # visible now, one per player
var known: Array[Image] = []                              # ever seen
var vis: Array[PackedByteArray] = []
var exp: Array[PackedByteArray] = []
var memory: Array[Dictionary] = []                       # per player: id -> {type, pos, owner} of enemy buildings seen before

var _hash: Array = []
var _hw := 0
var _path_queue: Array[int] = []
var _path_cache := {}
var _far := {}                                            # [unit's place, enemy, range] -> [tick, can it be reached]: see _gets_to
static var _stamps := {}

# ---------------------------------------------------------------- start

## slots: [{faction, bot}] by start position; faction "" leaves the start empty.
func setup(map_name: String, slots: Array, seed_: int) -> Sim:
	Defs.load_all()
	_load_map(map_name)
	rng.seed = seed_
	for i in slots.size():
		var f: String = slots[i].get("faction", "")
		players.append({"faction": f, "iron": float(Defs.rules.start.iron), "ice": float(Defs.rules.start.ice), "cap": 0, "used": 0,
			"alive": f != "", "bare": false, "ups": {}, "fx": {}, "studied": {}, "drop_at": 0.0, "name": slots[i].get("name", ""), "home_at": 0.0, "bot": slots[i].get("bot", ""), "income": 1.0, "start": map.starts[i],
			"mined": 0.0, "lost": 0, "killed": 0, "hit_at": -99.0})
	for r in map.resources:
		res.append({"type": r.type, "pos": Vector2(r.x, r.y), "amount": float(r.amount), "n": 0})
	for h in map.thermals:
		heat.append({"pos": Vector2(h[0], h[1]), "b": 0})
	storm_at = rng.randf_range(Defs.rules.storm.first[0], Defs.rules.storm.first[1])
	storm_end = storm_at + rng.randf_range(Defs.rules.storm.long[0], Defs.rules.storm.long[1])
	_make_fog()
	for i in players.size():
		if players[i].faction == "":
			continue
		var f := Defs.faction(players[i].faction)
		var s := Vector2(map.starts[i][0], map.starts[i][1])
		var size: int = Defs.buildings[f.hq].size
		var hq := _add_building(i, f.hq, Vector2i(int(s.x - size * 0.5 + 0.5), int(s.y - size * 0.5 + 0.5)), Ent.READY)
		var fields := near_fields(s, 13.0)
		for k in int(Defs.rules.start.workers):
			var a := TAU * k / float(Defs.rules.start.workers)
			var w := _add_unit(i, f.worker, _free_near(hq.pos + Vector2.from_angle(a) * (size * 0.5 + 1.0)))
			if fields.size() > 0:
				_mine(w, fields[k % fields.size()])
		if players[i].bot != "":
			players[i].income = Defs.bot.levels[players[i].bot].income
			bots.append(Bot.new().setup(self, i))
	_energy()
	_rehash()
	for i in players.size():
		_see(i)
	return self

func _load_map(map_name: String) -> void:
	map = Defs.map(map_name)
	N = int(map.size)
	base_block.resize(N * N)
	for y in N:
		var row: String = map.blocked[y]
		for x in N:
			base_block[y * N + x] = 1 if row.unicode_at(x) == 49 else 0
	block = base_block.duplicate()
	_hw = int(ceil(float(N) / HASH))
	_hash.resize(_hw * _hw)
	_make_grid()

func _make_grid() -> void:
	astar.region = Rect2i(0, 0, N, N)
	astar.cell_size = Vector2.ONE
	astar.offset = Vector2(0.5, 0.5)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	astar.update()
	for y in N:
		for x in N:
			if block[y * N + x]:
				astar.set_point_solid(Vector2i(x, y))
			elif _touches(x, y):
				astar.set_point_weight_scale(Vector2i(x, y), 1.6)

func _touches(x: int, y: int) -> bool:
	for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if blocked(x + d.x, y + d.y):
			return true
	return false

func _make_fog() -> void:
	for i in players.size():
		fog.append(Image.create(N, N, false, Image.FORMAT_L8))
		known.append(Image.create(N, N, false, Image.FORMAT_L8))
		vis.append(fog[i].get_data())
		exp.append(known[i].get_data())
		memory.append({})

# ---------------------------------------------------------------- snapshot

func snapshot() -> Dictionary:
	var es := []
	for e: Ent in ents.values():
		es.append(e.save())
	var kn := []
	for k in known:
		kn.append(k.get_data())
	return {"v": 2, "storm": [storm_at, storm_end], "drops": drops.duplicate(true), "mines": mines.duplicate(true), "map": map.name, "tick": tick, "time": time, "next_id": next_id, "rng": [rng.seed, rng.state], "ents": es,
		"players": players.duplicate(true), "res": res.duplicate(true), "heat": heat.duplicate(true), "winner": winner,
		"known": kn, "memory": memory.duplicate(true), "paths": _path_queue.duplicate(), "far": _far.duplicate(true), "bots": bots.map(func(b: Bot) -> Dictionary: return b.save())}

func restore(d: Dictionary) -> Sim:
	Defs.load_all()
	_load_map(d.map)
	tick = d.tick
	time = d.time
	next_id = d.next_id
	rng.seed = d.rng[0]
	rng.state = d.rng[1]
	_restore_rest(d)
	players.assign(d.players.duplicate(true))
	res.assign(d.res.duplicate(true))
	heat.assign(d.heat.duplicate(true))
	_make_fog()
	memory.assign(d.memory.duplicate(true))
	_path_queue.assign(d.paths)
	_far = d.get("far", {}).duplicate(true)                 # (older versions do not send it)
	for x: Dictionary in d.ents:
		var e := Ent.load_from(x)
		ents[e.id] = e
		if not e.is_unit and e.state >= Ent.DEPLOY:
			_set_solid(e, true)
	for i in players.size():
		known[i] = Image.create_from_data(N, N, false, Image.FORMAT_L8, d.known[i])
	_rehash()
	for i in players.size():
		var bits := {}
		for e: Ent in ents.values():
			bits[e.id] = e.seen
		_see(i)
		for e: Ent in ents.values():
			e.seen = bits[e.id]                       # exactly what was known at that moment
	for b: Dictionary in d.bots:
		bots.append(Bot.new().restore(self, b))
	return self

func _restore_rest(d: Dictionary) -> void:
	winner = d.winner
	storm_at = d.storm[0]
	storm_end = d.storm[1]
	drops.assign(d.drops.duplicate(true))
	mines.assign(d.mines.duplicate(true))

## Puts the state of the host over the own one, without building the map anew. The picture goes on from where it was.
func sync(d: Dictionary) -> void:
	tick = d.tick
	time = d.time
	next_id = d.next_id
	rng.seed = d.rng[0]
	rng.state = d.rng[1]
	_restore_rest(d)
	players.assign(d.players.duplicate(true))
	res.assign(d.res.duplicate(true))
	heat.assign(d.heat.duplicate(true))
	memory.assign(d.memory.duplicate(true))
	_path_queue.assign(d.paths)
	_far = d.get("far", {}).duplicate(true)                 # (older versions do not send it)
	var was := ents
	ents = {}
	for x: Dictionary in d.ents:
		var e := Ent.load_from(x)
		ents[e.id] = e
	for e: Ent in was.values():
		if not e.is_unit and e.state >= Ent.DEPLOY and not (ents.has(e.id) and ents[e.id].state >= Ent.DEPLOY):
			_set_solid(e, false)
	for e: Ent in ents.values():
		if not e.is_unit and e.state >= Ent.DEPLOY and not (was.has(e.id) and was[e.id].state >= Ent.DEPLOY):
			_set_solid(e, true)
	if d.has("known"):
		for i in players.size():
			known[i] = Image.create_from_data(N, N, false, Image.FORMAT_L8, d.known[i])
	_rehash()
	for i in players.size():
		_look(i)

## A few sums that show whether two copies of the match have parted.
func sums() -> PackedFloat64Array:
	var s := PackedFloat64Array([next_id, ents.size(), 0, 0, 0])
	for e: Ent in ents.values():
		var k := 1.0 + e.id % 7
		s[2] += e.pos.x * k
		s[3] += e.pos.y * k
		s[4] += e.hp
	for p in players:
		s.append(p.iron)
		s.append(p.ice)
	return s

static func parted(a: PackedFloat64Array, b: PackedFloat64Array) -> bool:
	if a.size() != b.size() or a[0] != b[0] or a[1] != b[1]:
		return true
	for i in range(2, a.size()):
		if absf(a[i] - b[i]) > 0.5:
			return true
	return false

## A short fingerprint of the match, to compare two runs.
func digest() -> int:
	var s := snapshot()
	s.erase("known")
	return hash(var_to_str(s))

# ---------------------------------------------------------------- tick

## before and during: orders that came from the host, of people before the tick and of bots inside it.
func step(before := [], during := []) -> void:
	events = events.slice(_told)                            # what orders between the ticks have caused stays
	_told = 0
	if winner >= 0:
		return
	for o: Array in before:
		command(o[0], o[1])
	split = log.size()
	tick += 1
	time = tick * DT
	_path_cache.clear()
	if tick % 50 == 0:
		for k: Vector4i in _far.keys():
			if tick - int(_far[k][0]) >= FAR_TICKS: _far.erase(k)
	for o: Array in during:
		command(o[0], o[1])
	for b in bots:
		if players[b.pid].alive:
			b.step()
	_weather()
	_energy()
	_rehash()
	if tick % 10 == 0:
		_cold()
	_drops()
	var all := ents.values()
	for e: Ent in all:
		if not e.is_unit:
			_building(e)
	for e: Ent in all:
		if e.is_unit and e.hp > 0.0:
			_unit(e)
	_paths()
	_push_apart()
	if tick % 2 == 0 and not mines.is_empty():
		_mines()
	for i in players.size():
		if tick % 3 == i:
			_see(i)
	_bury()
	_told = events.size()

func ent(id: int) -> Ent:
	return ents.get(id)

func blocked(x: int, y: int) -> bool:
	return x < 0 or y < 0 or x >= N or y >= N or block[y * N + x] != 0

func blocked_at(p: Vector2) -> bool:
	return blocked(int(floor(p.x)), int(floor(p.y)))

func _emit(kind: String, d := {}) -> void:
	d.e = kind
	events.append(d)

func storm() -> bool:
	return time >= storm_at and time < storm_end

func _weather() -> void:
	var r: Dictionary = Defs.rules.storm
	if tick == int(ceil((storm_at - float(r.warn)) * 10.0)):
		_emit("storm_soon")
	elif tick == int(ceil(storm_at * 10.0)):
		_emit("storm")
	elif time >= storm_end:
		_emit("storm_over")
		storm_at = time + rng.randf_range(r.gap[0], r.gap[1])
		storm_end = storm_at + rng.randf_range(r.long[0], r.long[1])

## What the upgrades of a player add: "dmg", "armor", "range:corp_robot"...
func fx(pid: int, key: String) -> float:
	return players[pid].fx.get(key, 0.0)

func range_of(e: Ent) -> float:
	return e.def.range + players[e.owner].fx.get("range:" + e.type, 0.0)

func speed_of(u: Ent) -> float:
	var v: float = u.def.speed
	var f: Dictionary = players[u.owner].fx
	if not f.is_empty():
		v *= 1.0 + f.get("speed:infantry" if u.infantry() else "speed:mech", 0.0)
	if u.cold:
		v *= lerpf(Defs.rules.cold.slow, 1.0, f.get("warm", 0.0))
	if storm():
		if u.type == "col_glider":
			v *= Defs.rules.storm.glider
		elif u.def.get("air", false):
			v *= Defs.rules.storm.air
		if f.has("storm"):
			v *= 1.2
	return v

## Infantry freezes far from powered buildings; the colonists are used to it.
func _cold() -> void:
	var warm: Array[Ent] = []
	for e: Ent in ents.values():
		if e.is_unit and e.def.has("heat") and not e.inside or not e.is_unit and e.state == Ent.READY and (e.def.has("heat") or e.def.energy != 0):
			warm.append(e)
	for u: Ent in ents.values():
		if not u.infantry() or u.def.faction == "col":
			continue
		u.cold = false
		if u.inside:
			continue
		u.cold = true
		for h in warm:
			if h.owner == u.owner and h.dist_to(u.pos) < float(h.def.get("heat", Defs.rules.heat.building)) and not (h.def.energy < 0 and not h.is_unit and low_energy(h.owner)):
				u.cold = false
				if h.def.has("heals"):
					u.hp = minf(u.hp + h.def.heals, u.max_hp)
				else:
					continue
				break
		if u.cold and u.hp > u.max_hp * Defs.rules.cold.least:
			u.hp = maxf(u.hp - u.max_hp * float(Defs.rules.cold.share_per_second) * (1.0 - fx(u.owner, "warm")), u.max_hp * Defs.rules.cold.least)

func _drops() -> void:
	for d in drops:
		if time >= d.t:
			var i := 0
			for type: String in Defs.rules.orbital.units:
				for k in int(Defs.rules.orbital.units[type]):
					var u := _add_unit(d.owner, type, _free_near(d.pos + Vector2.from_angle(i * 1.05) * 1.7))
					players[d.owner].made = players[d.owner].get("made", 0) + 1
					u.ord = Ent.AMOVE
					u.dest = u.pos
					u.place = u.pos
					i += 1
			_emit("land", {"id": 0, "pos": d.pos, "owner": d.owner, "size": 4, "troops": true})
	drops = drops.filter(func(d: Dictionary) -> bool: return time < d.t)

func _mines() -> void:
	var r: Dictionary = Defs.rules.mine
	var left: Array[Dictionary] = []
	for m in mines:
		var hit := false
		if time > m.t:
			for e in around(m.pos, r.touch):
				if e.owner != m.owner and e.is_unit and not e.air():
					hit = true
					break
		if not hit:
			left.append(m)
			continue
		var seen := 1 << int(m.owner)
		for e in around(m.pos, r.radius):
			if e.owner != m.owner and not e.air():
				seen |= 1 << e.owner
				_hurt(m.owner, e, float(r.damage) * (1.0 + fx(m.owner, "dmg")), null)
		_emit("boom", {"pos": m.pos, "owner": m.owner, "seen": seen})
	mines = left

## A mine is seen by its owner and by those who come close.
func mine_seen(pid: int, m: Dictionary) -> bool:
	if m.owner == pid:
		return true
	if vis[pid][int(m.pos.y) * N + int(m.pos.x)] == 0:
		return false
	for o in around(m.pos, 5.0):
		if o.owner == pid and o.ready() and o.dist_to(m.pos) <= maxf(Defs.rules.mine.seen_within, o.def.get("detect", 0.0)):
			return true
	return false

func _energy() -> void:
	var dust := storm()
	for p in players:
		p.cap = 0
		p.used = 0
		p.bare = true
	for e: Ent in ents.values():
		var p := players[e.owner]
		if e.is_unit:
			p.used += int(e.def.energy)
			if e.worker():
				p.bare = false
			continue
		var v := int(e.def.energy)
		if v < 0:
			p.used -= v
		elif e.state == Ent.READY:
			if e.def.get("solar", false):
				v += int(p.fx.get("solar", 0.0))
				if dust:
					v = int(v * float(Defs.rules.storm.solar))
			p.cap += v
		if e.state >= Ent.DEPLOY and e.def.get("depot", false) and e.def.has("makes"):
			p.home_at = time
		if e.state >= Ent.DEPLOY and e.def.has("makes"):      # panels and turrets alone cannot bring the base back
			p.bare = false
		for u: String in e.queue:
			if Defs.units.has(u):
				p.used += int(Defs.units[u].energy)
	for p in players:
		p.cap = mini(p.cap, int(Defs.rules.energy_max))
		if time - p.get("home_at", time) > Defs.rules.homeless_seconds:      # lost the main base: no hunt for the last hidden building
			p.bare = true
		if scripted: p.bare = false

func low_energy(pid: int) -> bool:
	return players[pid].used > players[pid].cap

func _rehash() -> void:
	for i in _hash.size():
		_hash[i] = null
	for e: Ent in ents.values():
		if not e.solid():
			continue
		var r := 0 if e.is_unit else int(e.radius / HASH) + 1
		var cx := int(e.pos.x) / HASH
		var cy := int(e.pos.y) / HASH
		for y in range(maxi(cy - r, 0), mini(cy + r, _hw - 1) + 1):
			for x in range(maxi(cx - r, 0), mini(cx + r, _hw - 1) + 1):
				if r > 0 and e.dist_to(Vector2(clampf(e.pos.x, x * HASH, (x + 1) * HASH), clampf(e.pos.y, y * HASH, (y + 1) * HASH))) > 0.01:
					continue
				var k := y * _hw + x
				if _hash[k] == null:
					_hash[k] = []
				_hash[k].append(e)

## Everything that stands within r of p (measured to the edge).
func around(p: Vector2, r: float) -> Array[Ent]:
	var out: Array[Ent] = []
	var a := r + 1.0
	for y in range(maxi(int((p.y - a) / HASH), 0), mini(int((p.y + a) / HASH), _hw - 1) + 1):
		for x in range(maxi(int((p.x - a) / HASH), 0), mini(int((p.x + a) / HASH), _hw - 1) + 1):
			var b: Variant = _hash[y * _hw + x]
			if b == null:
				continue
			for e: Ent in b:
				if e.hp > 0.0 and e.dist_to(p) <= r and (e.is_unit or not out.has(e)):
					out.append(e)
	return out

# ---------------------------------------------------------------- making and removing

func _add_unit(pid: int, type: String, p: Vector2) -> Ent:
	var e := Ent.new().setup(type)
	e.id = next_id
	next_id += 1
	e.owner = pid
	e.pos = p
	e.hp = e.max_hp
	e.anchor = p
	e.goal = p
	e.slot = p
	e.face = (Vector2(N, N) * 0.5 - p).angle()
	e.seen = 1 << pid
	ents[e.id] = e
	return e

func _add_building(pid: int, type: String, cell: Vector2i, state: int) -> Ent:
	var e := Ent.new().setup(type)
	e.id = next_id
	next_id += 1
	e.owner = pid
	e.cell = cell
	e.pos = Vector2(cell) + Vector2.ONE * e.radius
	e.state = state
	e.seen = 1 << pid
	e.max_hp *= 1.0 + fx(pid, "hp:" + type)
	e.hp = e.max_hp if state == Ent.READY else e.max_hp * 0.1
	e.rally = e.pos
	ents[e.id] = e
	if state >= Ent.DEPLOY:
		_set_solid(e, true)
	if e.def.get("thermal", false):
		for h in heat:
			if h.pos.distance_to(e.pos) < 1.5:
				h.b = e.id
	return e

func _set_solid(e: Ent, on: bool) -> void:
	var s := int(e.def.size)
	for y in range(e.cell.y, e.cell.y + s):
		for x in range(e.cell.x, e.cell.x + s):
			block[y * N + x] = 1 if on else base_block[y * N + x]
			astar.set_point_solid(Vector2i(x, y), block[y * N + x] != 0)

func _bury() -> void:
	for e: Ent in ents.values():
		if e.hp > 0.0:
			continue
		if not e.load.is_empty():
			_let_out(e, 1.0 if not e.is_unit else 0.5)
		if not e.is_unit:
			if e.state >= Ent.DEPLOY:
				_set_solid(e, false)
			for h in heat:
				if h.b == e.id:
					h.b = 0
		players[e.owner].lost += 1
		ents.erase(e.id)
		_emit("die", {"id": e.id, "type": e.type, "pos": e.pos, "owner": e.owner, "seen": e.seen})
	if scripted: return
	var left := 0
	var last := -1
	for i in players.size():
		var p := players[i]
		if not p.alive:
			continue
		var any := false
		for e: Ent in ents.values():
			if e.owner == i and (e.is_unit or e.state != Ent.PLAN):
				any = true
				break
		if not any:
			p.alive = false
			_emit("out", {"owner": i})
			continue
		left += 1
		last = i
	if left <= 1:
		winner = last if last >= 0 else 0
		_emit("win", {"owner": winner})

# ---------------------------------------------------------------- orders

## Returns "" or the key of the reason why it cannot be done.
func command(pid: int, c: Dictionary) -> String:
	if pid < 0 or pid >= players.size() or not players[pid].alive or winner >= 0:
		return "err_no"
	var err := _command(pid, c)
	if err == "" and logging:
		log.append([pid, c])
	return err

func _command(pid: int, c: Dictionary) -> String:
	match c.c:
		"move", "amove": return _c_go(pid, c)
		"stop":
			for u in _mine_units(pid, c.ids):
				_clear(u)
			return ""
		"attack": return _c_attack(pid, c)
		"mine": return _c_mine(pid, c)
		"build": return _c_build(pid, c)
		"resume": return _c_resume(pid, c)
		"train": return _c_train(pid, c)
		"untrain": return _c_untrain(pid, c)
		"cancel": return _c_cancel(pid, c)
		"rally":
			var b := ent(c.b)
			if b == null or b.owner != pid or not b.def.has("makes"):
				return "err_no"
			b.rally = Vector2(c.x, c.y)
			b.rally_on = true
			b.rally_rid = c.get("r", -1)
			return ""
		"tunnel": return _c_tunnel(pid, c)
		"board": return _c_board(pid, c)
		"unload": return _c_unload(pid, c)
		"lay": return _c_lay(pid, c)
		"orbital": return _c_orbital(pid, c)
		"seat":                                                   # a bot plays for the one who has left
			players[pid].bot = c.bot
			return ""
	return "err_no"

## Why an order will be refused, as far as it can be known at once: for a player whose match is counted elsewhere.
func check(pid: int, c: Dictionary) -> String:
	match c.c:
		"build":
			var why := can_afford(pid, c.type)
			return why if why != "" else can_place(pid, c.type, Vector2i(c.x, c.y))
		"train":
			var b := ent(c.b)
			return "err_queue" if b != null and b.queue.size() >= Defs.rules.queue_max else can_afford(pid, c.u)
		"orbital":
			return can_orbital(pid)
	return ""

func _mine_units(pid: int, ids: Array) -> Array[Ent]:
	var out: Array[Ent] = []
	for i: int in ids:
		var e := ent(i)
		if e != null and e.is_unit and e.owner == pid and not e.inside:
			out.append(e)
	return out

func _clear(u: Ent) -> void:
	_leave_field(u)
	u.ord = Ent.IDLE
	u.tid = 0
	u.foe = 0
	u.path.clear()
	u.want_path = false
	u.anchor = u.pos
	u.stuck = 0.0
	u.tries = 0
	u.job = -1

func _leave_field(u: Ent) -> void:
	if u.rid >= 0:
		res[u.rid].n -= 1
		u.rid = -1
	u.mstate = 0

func _go(u: Ent, goal: Vector2, slot: Vector2) -> void:
	u.goal = goal
	u.slot = slot
	u.path.clear()
	u.pi = 0
	u.tries = 0
	u.stuck = 0.0
	_ask_path(u)

func _ask_path(u: Ent) -> void:
	if not u.want_path:
		u.want_path = true
		_path_queue.append(u.id)

func _c_go(pid: int, c: Dictionary) -> String:
	var us := _mine_units(pid, c.ids)
	if us.is_empty():
		return "err_no"
	var fly := us.all(func(u: Ent) -> bool: return u.air())
	var g := Vector2(clampf(c.x, 1, N - 1.01), clampf(c.y, 1, N - 1.01))
	if not fly:
		g = _free_near(g)
	var slots := _slots(g, us, fly)
	for i in us.size():
		_clear(us[i])
		us[i].ord = Ent.AMOVE if c.c == "amove" and us[i].armed() else Ent.MOVE
		us[i].dest = g
		us[i].place = slots[i]
		_go(us[i], g, slots[i])
	return ""

## Places around the goal: nearest places go to the units that are already on that side.
func _slots(g: Vector2, us: Array[Ent], fly := false) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.resize(us.size())
	if us.size() == 1:
		out[0] = g
		return out
	var gap := 0.0
	for u in us:
		gap = maxf(gap, u.radius)
	gap = gap * 2.0 + 0.25
	var free := PackedVector2Array()
	var ring := 0
	while free.size() < us.size() and ring < 14:
		for y in range(-ring, ring + 1):
			for x in range(-ring, ring + 1):
				if maxi(absi(x), absi(y)) != ring:
					continue
				var p := g + Vector2(x + (0.5 if y & 1 else 0.0), y * 0.88) * gap
				if fly or not blocked_at(p) and (ring == 0 or clear_line(g, p)):
					free.append(p)
		ring += 1
	while free.size() < us.size():
		free.append(g)
	var from := Vector2.ZERO
	for u in us:
		from += u.pos
	from /= us.size()
	var dir := (g - from).normalized()
	var order := range(us.size())
	order.sort_custom(func(a: int, b: int) -> bool: return (us[a].pos - from).dot(dir) > (us[b].pos - from).dot(dir))
	var places := range(us.size())
	places.sort_custom(func(a: int, b: int) -> bool: return (free[a] - g).dot(dir) > (free[b] - g).dot(dir))
	for i in us.size():
		out[order[i]] = free[places[i]]
	return out

func _c_attack(pid: int, c: Dictionary) -> String:
	var t := ent(c.t)
	if t == null or t.owner == pid or not (t.seen & (1 << pid)):
		return "err_no"
	var last := "err_air"
	for u in _mine_units(pid, c.ids):
		if u.armed() and not _reaches(u, t):                    # a tank cannot shoot at a plane
			continue
		last = ""
		_clear(u)
		if u.def.has("heal") and t.is_unit and not players[pid].studied.has(t.type):
			u.ord = Ent.STUDY
			u.tid = t.id
			u.mt = 0.0
		elif u.armed():
			u.ord = Ent.ATTACK
			u.tid = t.id
		else:
			u.ord = Ent.MOVE
			_go(u, _free_near(t.pos), _free_near(t.pos))
	return last

func _c_mine(pid: int, c: Dictionary) -> String:
	if c.r < 0 or c.r >= res.size() or res[c.r].amount <= 0:
		return "err_no"
	var left: Array[Ent] = []
	for u in _mine_units(pid, c.ids):
		if u.worker():
			_clear(u)
			_mine(u, c.r)
		else:
			left.append(u)
	if left.size() > 0:
		return _c_go(pid, {"c": "move", "ids": left.map(func(u: Ent) -> int: return u.id), "x": res[c.r].pos.x, "y": res[c.r].pos.y})
	return ""

func _mine(u: Ent, r: int) -> void:
	_leave_field(u)
	# too many hands on one field: take the neighbour of the same kind
	if res[r].n >= Defs.rules.mining.slots:
		var o := _other_field(res[r].pos, res[r].type)
		if o >= 0:
			r = o
	u.ord = Ent.MINE
	u.rid = r
	res[r].n += 1
	u.mstate = 2 if u.carry > 0 and u.ckind == res[r].type else 0
	u.path.clear()
	u.stuck = 0.0
	u.tries = 0

func _other_field(p: Vector2, type: String, r := 14.0) -> int:
	var best := -1
	var bd := r
	for i in res.size():
		if res[i].type == type and res[i].amount > DRY and res[i].n < Defs.rules.mining.slots and res[i].pos.distance_to(p) < bd:
			bd = res[i].pos.distance_to(p)
			best = i
	return best

func near_fields(p: Vector2, r: float) -> Array[int]:
	var out: Array[int] = []
	for i in res.size():
		if res[i].amount > 0 and res[i].pos.distance_to(p) < r:
			out.append(i)
	return out

## Why a building cannot stand there: "" when it can.
func explored_at(pid: int, p: Vector2) -> bool:
	return exp[pid][int(p.y) * N + int(p.x)] != 0

func can_place(pid: int, type: String, cell: Vector2i) -> String:
	var d: Dictionary = Defs.buildings[type]
	var s := int(d.size)
	var c := Vector2(cell) + Vector2.ONE * s * 0.5
	for y in range(cell.y, cell.y + s):
		for x in range(cell.x, cell.x + s):
			if blocked(x, y):
				return "err_place"
			if exp[pid][y * N + x] == 0:
				return "err_dark"
	var hot := false
	for h in heat:
		var on: bool = absf(h.pos.x - c.x) < s * 0.5 + 0.5 and absf(h.pos.y - c.y) < s * 0.5 + 0.5
		if d.get("thermal", false):
			hot = hot or (h.pos.distance_to(c) < 1.0 and h.b == 0)
		elif on:
			return "err_place"
	if d.get("thermal", false) and not hot:
		return "err_heat"
	var gap: float = Defs.rules.build.resource_gap
	for r in res:
		if r.amount > 0 and maxf(absf(r.pos.x - c.x), absf(r.pos.y - c.y)) < s * 0.5 + gap:
			return "err_place"
	var near := false
	var reach: float = Defs.rules.drop.near
	for e: Ent in ents.values():
		if e.is_unit:
			continue
		if e.state < Ent.DEPLOY and e.owner == pid and absf(e.pos.x - c.x) < e.radius + s * 0.5 and absf(e.pos.y - c.y) < e.radius + s * 0.5:
			return "err_place"
		if e.owner == pid and e.state == Ent.READY and maxf(absf(e.pos.x - c.x), absf(e.pos.y - c.y)) < e.radius + s * 0.5 + reach:
			near = true
	if d.get("depot", false):                                     # an outpost lands at any known vein
		near = near or res.any(func(r: Dictionary) -> bool: return r.amount > DRY and r.pos.distance_to(c) < 9.0 and explored_at(pid, r.pos))
	if Defs.faction(players[pid].faction).build_mode == "drop" and not near:
		return "err_near"
	return ""

func has_ready(pid: int, type: String) -> bool:
	if Defs.ups.has(type):
		return players[pid].ups.has(type)
	for e: Ent in ents.values():
		if e.owner == pid and e.type == type and e.state == Ent.READY and not e.is_unit:
			return true
	return false

## Money, energy and technology; used by the build menu and by command().
func can_afford(pid: int, type: String) -> String:
	var d := Defs.of(type)
	var p := players[pid]
	for r: String in d.get("requires", []):
		if not has_ready(pid, r):
			return "err_tech"
	if Defs.ups.has(type):
		if p.ups.has(type):
			return "err_done"
		for e: Ent in ents.values():
			if e.owner == pid and e.queue.has(type):
				return "err_doing"
	if p.iron < d.iron:
		return "err_iron"
	if p.ice < d.ice:
		return "err_ice"
	var need := 0 if Defs.ups.has(type) else (int(d.energy) if Defs.units.has(type) else -int(d.energy))
	if need > 0 and p.used + need > p.cap:
		return "err_energy"
	return ""

func _pay(pid: int, type: String, k := -1.0) -> void:
	var d := Defs.of(type)
	players[pid].iron += d.iron * k
	players[pid].ice += d.ice * k

func _c_build(pid: int, c: Dictionary) -> String:
	var f := Defs.faction(players[pid].faction)
	if not f.builds.has(c.type):
		return "err_no"
	var why := can_afford(pid, c.type)
	if why == "":
		why = can_place(pid, c.type, Vector2i(c.x, c.y))
	if why != "":
		return why
	if Defs.buildings[c.type].get("tunnel", false):
		var n := 0
		for e: Ent in ents.values():
			if e.owner == pid and e.type == c.type:
				n += 1
		if n >= Defs.rules.tunnel.max:
			return "err_tunnels"
	if f.build_mode == "drop":
		_pay(pid, c.type)
		var b := _add_building(pid, c.type, Vector2i(c.x, c.y), Ent.DROP)
		b.t = b.def.time
		_emit("drop", {"id": b.id, "owner": pid, "pos": b.pos})
		return ""
	var u := _builder(pid, c.get("ids", []), Vector2(c.x, c.y))
	if u == null:
		return "err_worker"
	_pay(pid, c.type)
	var b := _add_building(pid, c.type, Vector2i(c.x, c.y), Ent.PLAN)
	_dig(u, b)
	return ""

func _builder(pid: int, ids: Array, p: Vector2) -> Ent:
	var best: Ent = null
	var bd := INF
	for pass_ in 2:
		for e: Ent in (_mine_units(pid, ids) if pass_ == 0 else ents.values()):
			if e.owner != pid or not e.worker() or e.inside or (pass_ == 1 and e.ord == Ent.BUILD):
				continue
			var d := e.pos.distance_to(p) + (6.0 if e.carry > 0 else 0.0)
			if d < bd:
				bd = d
				best = e
		if best != null:
			break
	return best

func _dig(u: Ent, b: Ent) -> void:
	var job := u.rid if u.rid >= 0 else u.job
	_clear(u)
	u.job = job
	u.ord = Ent.BUILD
	u.tid = b.id
	_go(u, _beside(b, u.pos), _beside(b, u.pos))

func _c_resume(pid: int, c: Dictionary) -> String:
	var b := ent(c.b)
	if b == null or b.owner != pid or not (b.state == Ent.PLAN or b.state == Ent.DIG):
		return "err_no"
	var u := _builder(pid, c.ids, b.pos)
	if u == null:
		return "err_worker"
	_dig(u, b)
	return ""

func _c_cancel(pid: int, c: Dictionary) -> String:
	var b := ent(c.b)
	if b == null or b.is_unit or b.owner != pid or b.state == Ent.READY or b.state == Ent.DEPLOY:
		return "err_no"
	_pay(pid, b.type, 1.0 if b.state == Ent.PLAN else float(Defs.rules.cancel_refund))
	b.hp = 0.0
	return ""

func _c_train(pid: int, c: Dictionary) -> String:
	var b := ent(c.b)
	if b == null or b.owner != pid or b.state != Ent.READY or not (b.def.get("makes", []).has(c.u) or b.def.get("research", []).has(c.u)):
		return "err_no"
	if b.queue.size() >= Defs.rules.queue_max:
		return "err_queue"
	var why := can_afford(pid, c.u)
	if why != "":
		return why
	_pay(pid, c.u)
	b.queue.append(c.u)
	_energy()
	return ""

func _c_untrain(pid: int, c: Dictionary) -> String:
	var b := ent(c.b)
	if b == null or b.owner != pid or b.queue.is_empty():
		return "err_no"
	var u: String = b.queue.pop_back()
	_pay(pid, u, 1.0)
	if b.queue.is_empty():
		b.qt = 0.0
	_energy()
	return ""

func _c_tunnel(pid: int, c: Dictionary) -> String:
	var b := ent(c.b)
	if b == null or b.owner != pid or not b.def.get("tunnel", false) or b.state != Ent.READY:
		return "err_no"
	var us := _mine_units(pid, c.ids)
	for u in us:
		_clear(u)
		var way: Ent = tunnel_entry(u.pos, b) if not u.air() and (not u.has_tag("big") or fx(pid, "wide") > 0.0) else null
		if way == null:
			u.ord = Ent.MOVE
			_go(u, _beside(b, u.pos), _beside(b, u.pos))
		else:
			u.ord = Ent.TUNNEL
			u.tid = b.id
			u.rid = -1
			u.job = way.id
			_go(u, _beside(way, u.pos), _beside(way, u.pos))
	return ""

## The entrance that brings a unit to this exit sooner than walking, or null.
func tunnel_entry(p: Vector2, exit: Ent) -> Ent:
	var best: Ent = null
	var bd := p.distance_to(exit.pos)
	for e: Ent in ents.values():
		if e.owner == exit.owner and e.id != exit.id and e.state == Ent.READY and not e.is_unit and e.def.get("tunnel", false):
			var d := p.distance_to(e.pos) + e.pos.distance_to(exit.pos) * float(Defs.rules.tunnel.time_factor)
			if d < bd:
				bd = d
				best = e
	return best

## Infantry gets into a carrier or a bunker.
func _c_board(pid: int, c: Dictionary) -> String:
	var b := ent(c.t)
	if b == null or b.owner != pid or not b.def.has("cargo") or not b.ready() or b.inside:
		return "err_no"
	var room: int = int(b.def.cargo) - b.load.size()
	var n := 0
	for u in _mine_units(pid, c.ids):
		if not u.infantry() or u.id == b.id:
			continue
		if n >= room:
			break
		n += 1
		_clear(u)
		u.ord = Ent.BOARD
		u.tid = b.id
	return "" if n > 0 else ("err_full" if room <= 0 else "err_infantry")

func _c_unload(pid: int, c: Dictionary) -> String:
	var n := 0
	for i: int in c.ids:
		var b := ent(i)
		if b != null and b.owner == pid and not b.load.is_empty():
			_let_out(b, 1.0)
			n += 1
	return "" if n > 0 else "err_empty"

func _let_out(b: Ent, health: float) -> void:
	var k := 0
	for i: int in b.load:
		var u := ent(i)
		if u == null:
			continue
		u.inside = false
		u.pos = _free_near(b.pos + Vector2.from_angle(k * 0.9) * (b.radius + 0.8)) if b.is_unit else _beside(b, b.pos + Vector2.from_angle(k * 1.57) * 4.0)
		u.hp = maxf(u.hp * health, 1.0)
		_clear(u)
		k += 1
	b.load = []
	if k > 0:
		_emit("unload", {"pos": b.pos, "owner": b.owner, "seen": b.seen})

## The nearest of the chosen miners goes and hides a mine.
func _c_lay(pid: int, c: Dictionary) -> String:
	var p := _free_near(Vector2(clampf(c.x, 1, N - 1.01), clampf(c.y, 1, N - 1.01)))
	var best: Ent = null
	var full := false
	for u in _mine_units(pid, c.ids):
		if not u.def.has("mines"):
			continue
		if mines.filter(func(m: Dictionary) -> bool: return m.by == u.id).size() >= int(u.def.mines):
			full = true
			continue
		if best == null or u.pos.distance_to(p) + (50.0 if u.ord == Ent.LAY else 0.0) < best.pos.distance_to(p) + (50.0 if best.ord == Ent.LAY else 0.0):
			best = u
	if best == null:
		return "err_mines" if full else "err_no"
	if players[pid].iron < Defs.rules.mine.iron:
		return "err_iron"
	_clear(best)
	best.ord = Ent.LAY
	_go(best, p, p)
	return ""

func _laying(u: Ent) -> void:
	if not _walk(u):
		return
	if players[u.owner].iron >= Defs.rules.mine.iron:
		players[u.owner].iron -= Defs.rules.mine.iron
		mines.append({"id": next_id, "pos": u.pos, "owner": u.owner, "by": u.id, "t": time + float(Defs.rules.mine.arm)})
		next_id += 1
		_emit("mine", {"pos": u.pos, "owner": u.owner, "seen": 1 << u.owner})
	_clear(u)

## Troops from the orbit to any explored place.
func can_orbital(pid: int) -> String:
	var r: Dictionary = Defs.rules.orbital
	var p := players[pid]
	if time < p.drop_at:
		return "err_wait"
	if p.iron < r.iron:
		return "err_iron"
	if p.ice < r.ice:
		return "err_ice"
	var need := 0
	for u: String in r.units:
		need += int(Defs.units[u].energy) * int(r.units[u])
	if p.used + need > p.cap:
		return "err_energy"
	return ""

func _c_orbital(pid: int, c: Dictionary) -> String:
	var b := ent(c.b)
	if b == null or b.owner != pid or not b.def.get("beacon", false) or b.state != Ent.READY:
		return "err_no"
	var why := can_orbital(pid)
	if why != "":
		return why
	var at := Vector2(clampf(c.x, 2, N - 2), clampf(c.y, 2, N - 2))
	if exp[pid][int(at.y) * N + int(at.x)] == 0:
		return "err_dark"
	at = _free_near(at)
	var r: Dictionary = Defs.rules.orbital
	players[pid].iron -= r.iron
	players[pid].ice -= r.ice
	players[pid].drop_at = time + float(r.gap) - fx(pid, "drop")
	drops.append({"owner": pid, "pos": at, "t": time + float(r.warn)})
	return ""

# ---------------------------------------------------------------- buildings

func _building(b: Ent) -> void:
	if b.hp <= 0.0:
		return
	match b.state:
		Ent.DROP:
			b.t -= DT
			if b.t <= 0.0:
				if can_land(b):
					b.state = Ent.DEPLOY
					b.t = Defs.rules.drop.deploy_seconds
					b.hp = b.max_hp
					_set_solid(b, true)
					_emit("land", {"id": b.id, "pos": b.pos, "owner": b.owner, "size": b.def.size})
				else:                                        # somebody dug in there meanwhile
					_pay(b.owner, b.type, 1.0)
					b.hp = 0.0
			return
		Ent.DEPLOY:
			b.t -= DT
			if b.t <= 0.0:
				_finish(b)
			return
		Ent.READY:
			pass
		_:
			return
	var low := low_energy(b.owner)
	if not b.queue.is_empty():
		var u: String = b.queue[0]
		b.qt += DT * (float(Defs.rules.low_energy_speed) if low else 1.0)
		if b.qt >= time_of(b.owner, u):
			b.qt = 0.0
			b.queue.pop_front()
			if Defs.ups.has(u):
				_learned(b, u)
			else:
				_born(b, u)
	if b.armed() and (not low or b.def.energy >= 0) and (not b.def.has("cargo") or not b.load.is_empty()):
		_shoot_from_place(b)

## Seconds to make a unit or to find out something.
func time_of(pid: int, type: String) -> float:
	var t: float = Defs.of(type).time
	if Defs.units.has(type) and Defs.units[type].tags.has("infantry"):
		t *= 1.0 - fx(pid, "quick:infantry")
	return t

func _learned(b: Ent, id: String) -> void:
	var p := players[b.owner]
	p.ups[id] = true
	for k: String in Defs.ups[id].fx:
		var v: float = Defs.ups[id].fx[k]
		p.fx[k] = p.fx.get(k, 0.0) + v
		if k.begins_with("hp:"):                              # what stands already gets stronger too
			for e: Ent in ents.values():
				if e.owner == b.owner and e.type == k.substr(3):
					e.hp += e.max_hp * v
					e.max_hp *= 1.0 + v
	_emit("learned", {"owner": b.owner, "type": id, "pos": b.pos})

func can_land(b: Ent) -> bool:
	var s := int(b.def.size)
	for y in range(b.cell.y, b.cell.y + s):
		for x in range(b.cell.x, b.cell.x + s):
			if blocked(x, y):
				return false
	return true

func _finish(b: Ent) -> void:
	b.state = Ent.READY
	b.hp = maxf(b.hp, 1.0)
	_emit("built", {"id": b.id, "type": b.type, "pos": b.pos, "owner": b.owner})

func _born(b: Ent, type: String) -> void:
	var to := b.rally if b.rally_on else b.pos + (Vector2(N, N) * 0.5 - b.pos).normalized() * 6.0
	var u := _add_unit(b.owner, type, _beside(b, to))
	players[b.owner].made = players[b.owner].get("made", 0) + 1
	_emit("born", {"id": u.id, "type": type, "pos": u.pos, "owner": u.owner})
	if u.worker():
		var r := b.rally_rid if b.rally_on else auto_field(b.owner, b.pos)
		if r >= 0 and res[r].amount > 0:
			_mine(u, r)
			return
	if b.rally_on:
		u.ord = Ent.AMOVE if u.fighter() else Ent.MOVE
		_go(u, _free_near(b.rally), _free_near(b.rally + Vector2(rng.randf_range(-1.6, 1.6), rng.randf_range(-1.6, 1.6))))

## A field for a worker without orders: twice as many hands on iron as on ice, equally many for the thirsty Alliance.
func auto_field(pid: int, p: Vector2) -> int:
	var best := -1
	var bs := INF
	var ally: bool = players[pid].faction == "ally"
	for i in near_fields(p, 13.0):
		if res[i].n >= Defs.rules.mining.slots:
			continue
		var s: float = res[i].n * ((1.15 if ally else 1.0) if res[i].type == "iron" else (1.0 if ally else 1.4)) + res[i].pos.distance_to(p) * 0.05
		if s < bs:
			bs = s
			best = i
	return best

func _shoot_from_place(b: Ent) -> void:
	b.cd -= DT
	var t := ent(b.foe)
	if t == null or not _can_hit(b, t) or t.dist_to(b.pos) > range_of(b) + b.radius:
		b.foe = 0
		if tick % 3 == b.id % 3:
			t = _pick(b, range_of(b) + b.radius)
			b.foe = t.id if t != null else 0
		else:
			t = null
	if t != null:
		b.face = (t.pos - b.pos).angle()
		if b.cd <= 0.0:
			_fire(b, t)

# ---------------------------------------------------------------- units

func _unit(u: Ent) -> void:
	if u.inside:
		if u.ord == Ent.CARGO:
			var c := ent(u.tid)
			if c == null:
				u.inside = false
				_clear(u)
			else:
				u.pos = c.pos
			return
		_in_tunnel(u)
		return
	u.cd -= DT
	var was := u.pos
	u.moving = false
	match u.ord:
		Ent.IDLE: _idle(u)
		Ent.MOVE:
			if _walk(u):
				_clear(u)
		Ent.AMOVE:
			if not _fight(u, true) and _walk(u):
				_clear(u)
		Ent.ATTACK: _attack(u)
		Ent.MINE: _mining(u)
		Ent.BUILD: _building_work(u)
		Ent.TUNNEL: _to_tunnel(u)
		Ent.BOARD: _boarding(u)
		Ent.STUDY: _studying(u)
		Ent.LAY: _laying(u)
	if u.def.has("heal") and tick % 5 == u.id % 5:
		_heal(u)
	if u.pos.distance_squared_to(was) > 0.0004:
		u.still = 0.0
	else:
		u.still += DT

func _boarding(u: Ent) -> void:
	var b := ent(u.tid)
	if b == null or b.hp <= 0.0 or b.load.size() >= int(b.def.cargo):
		_clear(u)
		return
	if b.dist_to(u.pos) - u.radius <= (1.0 if b.is_unit else 0.8):
		_clear(u)
		u.ord = Ent.CARGO
		u.tid = b.id
		u.inside = true
		b.load.append(u.id)
		_emit("board", {"pos": b.pos, "owner": b.owner, "seen": b.seen})
		return
	var to := _free_near(b.pos) if b.is_unit else _beside(b, u.pos)
	if u.goal.distance_to(to) > 1.0 or (u.path.is_empty() and not u.want_path):
		_go(u, to, to)
	_walk(u)

## A scientist treats the most wounded one near by.
func _heal(u: Ent) -> void:
	var worst: Ent = null
	for o in around(u.pos, u.def.range):
		if o.owner == u.owner and o.infantry() and o.hp < o.max_hp and o != u and (worst == null or o.hp / o.max_hp < worst.hp / worst.max_hp):
			worst = o
	if worst != null:
		worst.hp = minf(worst.hp + float(u.def.heal) * 0.5, worst.max_hp)
		_emit("heal", {"from": u.pos, "pos": worst.pos, "owner": u.owner, "seen": u.seen})

## Eight seconds near a foreign machine or soldier, and the whole army hits that kind harder.
func _studying(u: Ent) -> void:
	var t := ent(u.tid)
	if t == null or t.hp <= 0.0 or not (t.seen & (1 << u.owner)) or players[u.owner].studied.has(t.type):
		_clear(u)
		return
	var r: Dictionary = Defs.rules.study
	if u.pos.distance_to(t.pos) > float(r.range) + t.radius:
		u.mt = maxf(u.mt - DT, 0.0)
		_go_to(u, _free_near(t.pos))
		return
	u.path.clear()
	u.face = (t.pos - u.pos).angle()
	u.mt += DT
	if u.mt >= r.seconds:
		players[u.owner].studied[t.type] = true
		_emit("studied", {"owner": u.owner, "type": t.type, "pos": t.pos})
		_clear(u)

func _idle(u: Ent) -> void:
	if not u.fighter():
		return
	if _fight(u, false):
		return
	if u.pos.distance_to(u.anchor) > 1.5:                   # back to the post after a chase
		if u.path.is_empty() and not u.want_path:
			_go(u, u.anchor, u.anchor)
		if _walk(u):
			u.path.clear()
			u.anchor = u.pos

## Chooses a target by itself, comes closer and shoots. False when there is nobody to fight.
func _fight(u: Ent, on_move: bool) -> bool:
	var t := ent(u.foe)
	if t != null and (not _can_hit(u, t) or t.pos.distance_to(u.anchor) > Defs.rules.combat.leash + range_of(u) + t.radius or t.dist_to(u.pos) - u.radius < u.def.get("min_range", 0.0)):
		t = null
	if t != null and tick % 10 == u.id % 10 and not _gets_to(u, t):  # it has gone where there is no way to
		t = null
	if t == null or (tick % 10 == u.id % 10 and not t.fighter()):
		if t == null:
			if u.foe != 0:
				u.foe = 0
				u.path.clear()
				if on_move:                                 # and goes on to where it was sent
					_go(u, u.dest, u.place)
			if on_move:
				u.anchor = u.pos
		if tick % 3 == u.id % 3:
			var better := _pick(u, maxf(minf(u.def.sight, range_of(u) + 3.0), range_of(u)))
			if better != null and better != t:
				t = better
				u.foe = t.id
				u.path.clear()
	if t == null:
		return false
	_engage(u, t)
	return true

func _attack(u: Ent) -> void:
	var t := ent(u.tid)
	if t == null or not _can_hit(u, t):
		var amove := t == null or t.hp <= 0.0
		var p := u.pos
		_clear(u)
		if amove:
			u.anchor = p
		return
	_engage(u, t)

func _engage(u: Ent, t: Ent) -> void:
	var gap := t.dist_to(u.pos) - u.radius
	if gap <= range_of(u):
		u.path.clear()
		u.want_path = false
		u.face = rotate_toward(u.face, (t.pos - u.pos).angle(), 1.2)
		if u.cd <= 0.0 and gap >= u.def.get("min_range", 0.0):
			_fire(u, t)
		return
	# come closer; the way is refreshed when the target has moved
	var to := t.pos if t.is_unit else _beside(t, u.pos)
	if u.path.is_empty() or (tick - u.path_at > 8 and u.goal.distance_to(to) > 1.5):
		u.goal = to
		u.slot = to
		_ask_path(u)
	_walk(u)

func _can_hit(a: Ent, t: Ent) -> bool:
	return t.hp > 0.0 and t.owner != a.owner and t.solid() and (t.seen & (1 << a.owner)) != 0 and _reaches(a, t)

func _reaches(a: Ent, t: Ent) -> bool:
	var h: String = a.def.get("hits", "")
	return h == "" or (h == "air") == t.air()

func _pick(a: Ent, r: float) -> Ent:
	var best: Ent = null
	var bs := INF
	var near: float = a.def.get("min_range", 0.0)
	for t in around(a.pos, r + (a.radius if a.is_unit else 0.0)):
		if t.owner == a.owner or not _can_hit(a, t) or t.def.get("shield", false):     # (only missions of the campaign have shields)
			continue
		var s := t.dist_to(a.pos)
		if s - (a.radius if a.is_unit else 0.0) < near:          # measured as in _engage, or it would aim and never shoot
			continue
		if t.is_unit:
			s += 0.0 if t.fighter() else 4.0
		else:
			s += 1.0 if t.armed() else (14.0 if not t.def.get("wall", false) else 22.0)
		if a.is_unit and t.pos.distance_to(a.anchor) > Defs.rules.combat.leash + range_of(a) + t.radius:
			continue
		if s < bs and (not a.is_unit or _gets_to(a, t)):
			bs = s
			best = t
	return best

## Can it come within range without a long way round? Else an enemy behind a rock, or a flyer above it, would hold
## the whole army for as long as it is in sight, whatever the player orders.
func _gets_to(u: Ent, t: Ent) -> bool:
	var need := t.dist_to(u.pos) - u.radius - range_of(u)
	if need <= 0.0 or u.air():
		return true
	var to := t.pos if t.is_unit else _beside(t, u.pos)
	if clear_line(u.pos, to):
		return true
	var key := Vector4i(int(u.pos.x) / 3, int(u.pos.y) / 3, t.id, int(range_of(u) * 4.0))
	if _far.has(key) and tick - int(_far[key][0]) < FAR_TICKS:
		return _far[key][1]
	var ok := false
	var left: float = need + Defs.rules.combat.leash
	var at := u.pos
	for p in _find(u.pos, to):
		var l := at.distance_to(p)
		for i in range(1, int(l) + 2):                         # cell by cell: from where can it shoot
			var w := minf(float(i), l)
			if w <= left and t.dist_to(at.move_toward(p, w)) - u.radius <= range_of(u) - 0.1:
				ok = true
				break
		left -= l
		at = p
		if ok or left <= 0.0:
			break
	_far[key] = [tick, ok]
	return ok

func _fire(a: Ent, t: Ent) -> void:
	a.cd = a.def.cooldown
	a.shot_at = time
	var dmg: float = a.def.dps * a.def.cooldown * (1.0 + fx(a.owner, "dmg"))
	if not a.is_unit and a.def.has("cargo"):
		dmg *= a.load.size()
	if players[a.owner].studied.has(t.type):
		dmg *= 1.0 + float(Defs.rules.study.bonus)
	var bonus: Dictionary = a.def.get("bonus", {})
	for tag: String in bonus:
		if t.has_tag(tag) or tag == "building" and not t.is_unit:
			dmg *= bonus[tag]
	if a.def.has("splash"):
		for o in around(t.pos, a.def.splash):
			if o != t and o.owner != a.owner and o.air() == t.air():
				_hurt(a.owner, o, dmg * float(Defs.rules.splash_share), a)
	_emit("shot", {"a": a.id, "type": a.type, "from": a.pos, "to": t.pos, "t": t.id, "seen": a.seen | t.seen, "owner": a.owner})
	_hurt(a.owner, t, dmg, a)

func _hurt(by: int, t: Ent, dmg: float, a: Ent) -> void:
	if t.hp <= 0.0:
		return
	t.hp -= dmg * (1.0 - fx(t.owner, "armor"))
	var p := players[t.owner]
	if time - p.hit_at > 8.0:
		_emit("alarm", {"owner": t.owner, "pos": t.pos, "base": not t.is_unit or t.worker()})
	p.hit_at = time
	if t.hp <= 0.0:
		players[by].killed += 1
		return
	if a == null:
		return
	# neighbours that stand idle come to help, if they see the shooter
	if tick % 3 == t.id % 3 or t.foe == 0:
		for f in around(t.pos, Defs.rules.combat.help_radius):
			if f.owner == t.owner and f.is_unit and f.ord == Ent.IDLE and f.foe == 0 and f.fighter() and _can_hit(f, a):
				if a.pos.distance_to(f.anchor) <= Defs.rules.combat.leash + range_of(f) + a.radius and _gets_to(f, a):
					f.foe = a.id

# ---- digging

func _building_work(u: Ent) -> void:
	var b := ent(u.tid)
	if b == null or b.hp <= 0.0 or b.state == Ent.READY:
		_back_to_job(u)
		return
	if b.dist_to(u.pos) - u.radius > Defs.rules.build.worker_reach:
		if _walk(u) and b.dist_to(u.pos) - u.radius > Defs.rules.build.worker_reach:
			_go(u, _beside(b, u.pos), _beside(b, u.pos))
		return
	u.path.clear()
	u.face = (b.pos - u.pos).angle()
	if b.state == Ent.PLAN:
		if not can_land(b):
			_pay(b.owner, b.type, 1.0)
			b.hp = 0.0
			return
		b.state = Ent.DIG
		_set_solid(b, true)
		_emit("dig", {"id": b.id, "pos": b.pos, "owner": b.owner, "seen": b.seen})
	b.t += DT
	b.hp = minf(b.hp + b.max_hp * 0.9 * DT / b.def.time, b.max_hp)
	if b.t >= b.def.time:
		_finish(b)
		for n in _plans(u):                                      # the next one of a row, a wall for example
			var job := u.job
			_dig(u, n)
			u.job = job
			return
		_back_to_job(u)

## The nearest ordered building that nobody goes to.
func _plans(u: Ent) -> Array[Ent]:
	var best: Array[Ent] = []
	for b: Ent in ents.values():
		if b.is_unit or b.owner != u.owner or b.state != Ent.PLAN or b.hp <= 0.0 or b.pos.distance_to(u.pos) > 16.0:
			continue
		if best.is_empty() or b.pos.distance_to(u.pos) < best[0].pos.distance_to(u.pos):
			var taken := false
			for w: Ent in ents.values():
				if w.is_unit and w.ord == Ent.BUILD and w.tid == b.id and w != u:
					taken = true
					break
			if not taken:
				best = [b]
	return best

func _back_to_job(u: Ent) -> void:
	var r := u.job
	_clear(u)
	if r >= 0 and res[r].amount > 0:
		_mine(u, r)
	elif u.worker():
		r = auto_field(u.owner, u.pos)
		if r >= 0:
			_mine(u, r)

# ---- mining

func _mining(u: Ent) -> void:
	if u.rid < 0:
		_clear(u)
		return
	var f := res[u.rid]
	if u.mstate == 2:
		var d := _depot(u)
		if d == null:
			return
		if d.dist_to(u.pos) - u.radius <= 0.7:
			var p := players[u.owner]
			p[u.ckind] += u.carry * float(p.income)
			p.mined += u.carry * float(p.income)
			u.carry = 0
			u.mstate = 0
			u.path.clear()
		else:
			_go_to(u, _beside(d, u.pos))
		return
	if f.amount <= DRY and u.mstate == 0:                         # an old vein still gives crumbs, a fresh one near is better
		var o := _other_field(f.pos, f.type)
		if o >= 0:
			_mine(u, o)
			return
	if u.mstate == 0:
		var spot: Vector2 = f.pos + Vector2.from_angle(u.id * 2.4) * 1.5
		if u.pos.distance_to(f.pos) < 2.1:
			u.mstate = 1
			u.mt = 0.0
			u.path.clear()
		else:
			_go_to(u, spot)
	else:
		u.face = (f.pos - u.pos).angle()
		u.mt += DT
		if u.mt >= Defs.rules.mining.seconds:
			u.carry = mini(int(Defs.rules.mining.load) + int(fx(u.owner, "load")), int(f.amount))
			u.ckind = f.type
			var had: float = f.amount
			f.amount = maxf(had - u.carry, DRY)
			u.mstate = 2
			if f.amount <= DRY and had > DRY:
				_emit("empty", {"r": u.rid})

func _go_to(u: Ent, p: Vector2) -> void:
	if u.goal.distance_to(p) > 1.0 or (u.path.is_empty() and not u.want_path):
		_go(u, p, p)
	_walk(u)

func _depot(u: Ent) -> Ent:
	var best: Ent = null
	var bd := INF
	for e: Ent in ents.values():
		if not e.is_unit and e.owner == u.owner and e.state == Ent.READY and e.def.get("depot", false):
			var d := e.dist_to(u.pos)
			if d < bd:
				bd = d
				best = e
	return best

# ---- tunnels

func _to_tunnel(u: Ent) -> void:
	var exit := ent(u.tid)
	var way := ent(u.job)
	if exit == null or way == null:
		_clear(u)
		return
	if way.dist_to(u.pos) - u.radius <= 0.8:
		u.inside = true
		u.path.clear()
		u.want_path = false
		var span := way.pos.distance_to(exit.pos) / speed_of(u) * float(Defs.rules.tunnel.time_factor)
		u.out_at = maxf(time + span, exit.gate + float(Defs.rules.tunnel.load_gap))
		exit.gate = u.out_at
		_emit("tunnel", {"pos": way.pos, "seen": u.seen})
	elif _walk(u):
		_go(u, _beside(way, u.pos), _beside(way, u.pos))

func _in_tunnel(u: Ent) -> void:
	if time < u.out_at:
		return
	var exit := ent(u.tid)
	var at := u.pos
	if exit != null:
		at = _beside(exit, exit.pos + Vector2.from_angle(u.id * 2.4) * 4.0)
	else:                                                       # the exit is destroyed: come out of the nearest one left
		var bd := INF
		for e: Ent in ents.values():
			if e.owner == u.owner and not e.is_unit and e.def.get("tunnel", false) and e.state == Ent.READY and e.pos.distance_to(u.pos) < bd:
				bd = e.pos.distance_to(u.pos)
				at = _beside(e, e.pos + Vector2.from_angle(u.id * 2.4) * 4.0)
	u.pos = at
	u.inside = false
	_clear(u)
	_emit("tunnel", {"pos": at, "seen": 1 << u.owner})

# ---------------------------------------------------------------- ways

## The free cell next to a building that is nearest to p.
func _beside(b: Ent, p: Vector2) -> Vector2:
	var best := b.pos
	var bd := INF
	var s := int(b.def.size)
	for ring in range(1, 5):
		for y in range(b.cell.y - ring, b.cell.y + s + ring):
			for x in range(b.cell.x - ring, b.cell.x + s + ring):
				if x > b.cell.x - ring and x < b.cell.x + s + ring - 1 and y > b.cell.y - ring and y < b.cell.y + s + ring - 1:
					continue
				if blocked(x, y):
					continue
				var q := Vector2(x + 0.5, y + 0.5)
				var d := q.distance_squared_to(p)
				if d < bd:
					bd = d
					best = q
		if bd < INF:
			break
	return best

func _free_near(p: Vector2) -> Vector2:
	if not blocked_at(p):
		return p
	var c := Vector2i(p.floor())
	for ring in range(1, 30):
		var best := p
		var bd := INF
		for y in range(-ring, ring + 1):
			for x in range(-ring, ring + 1):
				if maxi(absi(x), absi(y)) != ring or blocked(c.x + x, c.y + y):
					continue
				var q := Vector2(c.x + x + 0.5, c.y + y + 0.5)
				if q.distance_squared_to(p) < bd:
					bd = q.distance_squared_to(p)
					best = q
		if bd < INF:
			return best
	return p

## Nothing solid between two points for a body 0.7 cells wide.
func clear_line(a: Vector2, b: Vector2) -> bool:
	var d := b - a
	var l := d.length()
	if l < 0.01:
		return true
	var n := int(l * 2.0) + 1
	var st := d / n
	var side := Vector2(-d.y, d.x) / l * 0.35
	for i in range(1, n + 1):
		var p := a + st * i
		if blocked_at(p + side) or blocked_at(p - side):
			return false
	return true

func _paths() -> void:
	var n := 0
	while n < PATHS_PER_TICK and not _path_queue.is_empty():
		var u := ent(_path_queue.pop_front())
		if u == null or not u.want_path or u.inside:
			continue
		u.want_path = false
		u.path_at = tick
		u.pi = 0
		if u.air() or clear_line(u.pos, u.slot):
			u.path = PackedVector2Array([u.slot])
			continue
		# neighbours with the same goal share one way
		var key := Vector4i(int(u.pos.x) / 5, int(u.pos.y) / 5, int(u.goal.x), int(u.goal.y))
		var way: PackedVector2Array = _path_cache.get(key, PackedVector2Array())
		if way.is_empty() or not clear_line(u.pos, way[0]):
			way = _find(u.pos, u.goal)
			_path_cache[key] = way
			n += 1
		u.path = way.duplicate()
		if u.path.is_empty():
			u.path = PackedVector2Array([u.slot])
		elif u.slot != u.goal and clear_line(u.path[-1], u.slot):
			u.path.append(u.slot)

func _find(a: Vector2, b: Vector2) -> PackedVector2Array:
	var from := Vector2i(_free_near(a).floor())
	var to := Vector2i(_free_near(b).floor())
	var raw := astar.get_point_path(from, to, true)
	var out := PackedVector2Array()
	if raw.is_empty():
		return out
	raw[-1] = b if not blocked_at(b) and raw[-1].distance_to(b) < 1.5 else raw[-1]
	var at := a
	var i := 0
	while i < raw.size() - 1:                                # pull the string tight
		var j := mini(i + 1, raw.size() - 1)
		var stride := 8
		while stride > 0:
			while j + stride < raw.size() and clear_line(at, raw[j + stride]):
				j += stride
			stride /= 2
		out.append(raw[j])
		at = raw[j]
		i = j
	if out.is_empty():
		out.append(raw[-1])
	return out

## One tick of the way. True when it is over.
func _walk(u: Ent) -> bool:
	var to := u.slot
	if u.path.is_empty():
		if u.want_path:
			if not u.air() and not clear_line(u.pos, u.pos + (u.slot - u.pos).limit_length(2.0)):
				return false                                       # waits a tick or two for the way
		else:
			_ask_path(u)
			return false
	else:
		if u.pi < u.path.size() - 1 and (u.pos.distance_to(u.path[u.pi]) < 0.6 or (tick + u.id) % 3 == 0 and clear_line(u.pos, u.path[u.pi + 1])):
			u.pi += 1
		to = u.path[u.pi]
	var d := to - u.pos
	var l := d.length()
	var last := u.path.is_empty() or u.pi >= u.path.size() - 1
	if last and l < 0.15:
		return true
	var stepl := minf(speed_of(u) * DT, l)
	var gone := u.pos.distance_to(u.last)                   # with what the neighbours have pushed back
	u.last = u.pos
	u.moving = true
	if l > 0.001:
		_shift(u, d / l * stepl)
		u.face = rotate_toward(u.face, d.angle(), 0.9)
	# stands against a crowd or a corner
	if gone < stepl * 0.35:
		u.stuck += DT
	else:
		u.stuck = maxf(u.stuck - DT * 0.5, 0.0)
	if u.stuck > 0.6:
		u.stuck = 0.0
		u.tries += 1
		if last and l < 2.5 or u.tries > 6:
			return true
		_ask_path(u)
	return false

func _shift(u: Ent, d: Vector2) -> void:
	var p := u.pos + d
	if u.air():
		u.pos = p.clamp(Vector2.ONE, Vector2.ONE * (N - 1.01))
	elif not blocked_at(p):
		u.pos = p
	elif blocked_at(u.pos):                                 # a building has landed on it
		u.pos = u.pos.move_toward(_free_near(u.pos), 0.5)
	elif not blocked_at(Vector2(p.x, u.pos.y)):
		u.pos.x = p.x
	elif not blocked_at(Vector2(u.pos.x, p.y)):
		u.pos.y = p.y

func _push_apart() -> void:
	_rehash()
	var near := {}                                          # own small cells of 2: only real neighbours are compared
	var walkers: Array[Ent] = []
	for u: Ent in ents.values():
		if not u.is_unit or u.inside or u.hp <= 0.0:
			continue
		walkers.append(u)
		if u.solid():
			var k := (int(u.pos.y) >> 1) * 1024 + (int(u.pos.x) >> 1) + (1 << 22 if u.air() else 0)
			if near.has(k): near[k].append(u)
			else: near[k] = [u]
	for u: Ent in walkers:
		if not u.air() and blocked_at(u.pos):
			u.pos = u.pos.move_toward(_free_near(u.pos), 0.6)
			continue
		var push := Vector2.ZERO
		var k0 := (int(u.pos.y) >> 1) * 1024 + (int(u.pos.x) >> 1) + (1 << 22 if u.air() else 0)
		var ur := u.radius
		for ky: int in [-1024, 0, 1024]:
			for kx: int in [-1, 0, 1]:
				if not near.has(k0 + ky + kx):
					continue
				for o: Ent in near[k0 + ky + kx]:
					if o == u:
						continue
					var r := ur + o.radius
					var d := u.pos - o.pos
					var l2 := d.length_squared()
					if l2 >= r * r:
						continue
					if u.ord == Ent.MINE and o.ord == Ent.MINE and o.owner == u.owner:
						continue                                  # miners pass through each other
					var l := sqrt(l2)
					if l < 0.01:
						d = Vector2.from_angle(u.id * 2.4)
						l = 0.01
					else:
						d /= l
					var w := 0.5
					if u.moving != o.moving:                    # who stands gives way to who walks, but not in a fight
						w = 0.25 if u.moving else 0.75
						if time - u.shot_at < 1.5 and not u.moving:
							w = 0.2
					push += d * (r - l) * w
					if u.moving and not o.moving:
						push += Vector2(-d.y, d.x) * (r - l) * 0.5  # and flows around
		if push != Vector2.ZERO:
			_shift(u, push.limit_length(0.35))

# ---------------------------------------------------------------- fog

static func _stamp(r: int) -> Array:
	if not _stamps.has(r):
		var s := r * 2 + 1
		var src := Image.create(s, s, false, Image.FORMAT_L8)
		src.fill(Color.WHITE)
		var mask := Image.create(s, s, false, Image.FORMAT_LA8)
		for y in s:
			for x in s:
				mask.set_pixel(x, y, Color(1, 1, 1, 1.0 if Vector2(x - r, y - r).length() <= r + 0.3 else 0.0))
		_stamps[r] = [src, mask, Rect2i(0, 0, s, s)]
	return _stamps[r]

## How far it sees now: dust blinds units, relays go silent in a storm and next to an enemy jammer.
func sight_of(e: Ent) -> int:
	if not e.ready():
		return 3
	var r: float = e.def.sight
	if e.is_unit:
		if storm():
			if e.def.faction != "col":
				r *= Defs.rules.storm.sight
			elif fx(e.owner, "storm") == 0.0:
				r *= Defs.rules.storm.sight_col
	elif e.def.get("relay", false) and (storm() or low_energy(e.owner) or jammed(e)):
		r = Defs.rules.storm.relay_sight
	return int(r)

func jammed(e: Ent) -> bool:
	for j: Ent in ents.values():
		if not j.is_unit and j.owner != e.owner and j.def.has("jam") and j.state == Ent.READY and not low_energy(j.owner) and j.pos.distance_to(e.pos) < j.def.jam:
			return true
	return false

func _see(pid: int) -> void:
	if players[pid].faction == "":
		return
	_look(pid)
	_spot(pid)

func _look(pid: int) -> void:
	var f := fog[pid]
	f.fill(Color.BLACK)
	for e: Ent in ents.values():
		if e.owner != pid or not e.solid():
			continue
		var r := sight_of(e)
		var s := _stamp(r)
		var at := Vector2i(int(e.pos.x) - r, int(e.pos.y) - r)
		f.blit_rect_mask(s[0], s[1], s[2], at)
		known[pid].blit_rect_mask(s[0], s[1], s[2], at)
	vis[pid] = f.get_data()
	exp[pid] = known[pid].get_data()

func _spot(pid: int) -> void:
	var bit := 1 << pid
	var mem := memory[pid]
	for e: Ent in ents.values():
		if e.owner == pid:
			continue
		var ok: bool = e.solid() and _notices(pid, e)
		e.seen = e.seen | bit if ok else e.seen & ~bit
		if ok and not e.is_unit:
			mem[e.id] = {"type": e.type, "pos": e.pos, "owner": e.owner}
	for id: int in mem.keys():
		if not ents.has(id) and vis[pid][int(mem[id].pos.y) * N + int(mem[id].pos.x)]:
			mem.erase(id)

func _notices(pid: int, e: Ent) -> bool:
	if players[e.owner].bare:                              # no workers and nothing that makes them: seen by all
		return true
	if vis[pid][int(e.pos.y) * N + int(e.pos.x)] == 0:
		return false
	var need := 0.0
	if not e.is_unit and e.def.get("hidden", false):
		need = Defs.rules.hidden_building_seen_within
	elif hidden(e):
		need = Defs.rules.stealth.seen_within
	else:
		return true
	if time - e.shot_at < Defs.rules.stealth.reveal_after_shot:
		return true
	for o in around(e.pos, maxf(need, 5.0) + e.radius):
		if o.owner != pid or not o.ready():
			continue
		var d := e.dist_to(o.pos)
		if d <= need or (e.is_unit and d <= o.def.get("detect", 0.0) + o.radius):
			return true
	return false

func hidden(e: Ent) -> bool:
	return e.is_unit and e.def.get("stealth", false) and e.still >= Defs.rules.stealth.still_seconds and time - e.shot_at >= Defs.rules.stealth.reveal_after_shot
