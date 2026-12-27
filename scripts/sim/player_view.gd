class_name PlayerView extends RefCounted
## What one player is allowed to know. The screen and the bot both read the match only through this filter.

var _s: Sim
var pid := 0
var bit := 0
var all := false                       # a spectator sees the whole map

func setup(sim: Sim, p: int) -> PlayerView:
	_s = sim
	pid = p
	bit = 1 << p
	return self

func time() -> float: return _s.time
func me() -> Dictionary: return _s.players[pid]
func size() -> int: return _s.N
func starts() -> Array: return _s.map.starts
func winner() -> int: return _s.winner

func sees(p: Vector2) -> bool:
	return all or _s.vis[pid][int(p.y) * _s.N + int(p.x)] != 0

func explored(p: Vector2) -> bool:
	return all or _s.exp[pid][int(p.y) * _s.N + int(p.x)] != 0

func ent(id: int) -> Ent:
	var e := _s.ent(id)
	return e if e != null and (all or e.owner == pid or e.seen & bit) else null

func mine() -> Array[Ent]:
	var out: Array[Ent] = []
	for e: Ent in _s.ents.values():
		if e.owner == pid:
			out.append(e)
	return out

func foes() -> Array[Ent]:
	var out: Array[Ent] = []
	for e: Ent in _s.ents.values():
		if e.owner != pid and e.seen & bit:
			out.append(e)
	return out

## Own things and enemies in sight: what the screen draws.
func shown() -> Array[Ent]:
	var out: Array[Ent] = []
	for e: Ent in _s.ents.values():
		if all or e.owner == pid or e.seen & bit:
			out.append(e)
	return out

func memory() -> Dictionary: return _s.memory[pid] if not all else {}

## Fields that were ever seen: [{i, type, pos, amount, n}]. The amount is known only in sight.
func fields() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in _s.res.size():
		var r := _s.res[i]
		if r.amount > 0 and explored(r.pos):
			out.append({"i": i, "type": r.type, "pos": r.pos, "amount": r.amount, "n": r.n})
	return out

func heat() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for h in _s.heat:
		if explored(h.pos):
			out.append({"pos": h.pos, "free": h.b == 0 or not (_s.ents.has(h.b) and (_s.ents[h.b].owner == pid or _s.ents[h.b].seen & bit))})
	return out

func mines() -> Array[Dictionary]:
	return _s.mines.filter(func(m: Dictionary) -> bool: return all or _s.mine_seen(pid, m))

## The way on foot between two places, for the plans of a bot. Changes nothing in the match.
func way(a: Vector2, b: Vector2) -> PackedVector2Array: return _s._find(a, b)

## How wide the free ground is here across the way d, in cells.
func width(p: Vector2, d: Vector2) -> float:
	var w := 0.0
	for side: Vector2 in [d.orthogonal(), -d.orthogonal()]:
		for k in range(1, 15):
			if _s.blocked_at(p + side * k * 0.5): break
			w += 0.5
	return w

func storm() -> bool: return _s.storm()
func storm_at() -> float: return _s.storm_at
func drops() -> Array[Dictionary]: return _s.drops.filter(func(d: Dictionary) -> bool: return d.owner == pid or sees(d.pos))
func can_orbital() -> String: return _s.can_orbital(pid)
func range_of(e: Ent) -> float: return _s.range_of(e)
func can_afford(type: String) -> String: return _s.can_afford(pid, type)
func can_place(type: String, cell: Vector2i) -> String: return _s.can_place(pid, type, cell)
func has_ready(type: String) -> bool: return _s.has_ready(pid, type)
func low_energy() -> bool: return _s.low_energy(pid)
func command(c: Dictionary) -> String: return _s.command(pid, c)
