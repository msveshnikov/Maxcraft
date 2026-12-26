class_name Ent extends RefCounted
## A unit or a building. Only plain data: everything listed in FIELDS goes into a snapshot.

enum { IDLE, MOVE, AMOVE, ATTACK, MINE, BUILD, TUNNEL, BOARD, CARGO, STUDY, LAY }          # orders of units
enum { PLAN, DROP, DEPLOY, DIG, READY }                          # states of buildings

const FIELDS: Array[StringName] = [&"id", &"owner", &"type", &"pos", &"hp", &"face", &"seen", &"foe", &"cd", &"shot_at",
	&"ord", &"goal", &"slot", &"dest", &"place", &"last", &"tid", &"rid", &"job", &"path", &"pi", &"want_path", &"path_at", &"anchor", &"carry", &"ckind", &"mstate", &"mt",
	&"still", &"stuck", &"tries", &"inside", &"out_at", &"moving",
	&"cell", &"state", &"t", &"queue", &"qt", &"rally", &"rally_on", &"rally_rid", &"gate", &"max_hp", &"load", &"cold"]

var id := 0
var owner := 0
var type := ""
var def: Dictionary
var is_unit := true
var pos := Vector2.ZERO
var hp := 1.0
var max_hp := 1.0
var radius := 0.4            # for buildings: half of the side
var face := 0.0
var seen := 0                # bit p: player p sees it now
var foe := 0                 # target chosen by itself
var cd := 0.0
var shot_at := -99.0

# units
var ord := IDLE
var goal := Vector2.ZERO     # common goal of the group
var slot := Vector2.ZERO     # own place around the goal
var dest := Vector2.ZERO     # goal and place of the order itself: goal and slot are changed by a fight on the way
var place := Vector2.ZERO
var last := Vector2.ZERO     # where it was a step ago
var tid := 0                 # ordered target, building to dig or tunnel exit
var rid := -1                # resource field
var job := -1                # field to return to after digging
var path := PackedVector2Array()
var pi := 0
var want_path := false
var path_at := -99
var anchor := Vector2.ZERO
var carry := 0
var ckind := ""
var mstate := 0              # 0 to the field, 1 mining, 2 to the depot
var mt := 0.0
var still := 0.0
var stuck := 0.0
var tries := 0
var inside := false          # in a tunnel
var out_at := 0.0
var moving := false
var cold := false            # infantry far from any heat
var load: Array = []         # who rides inside, ids

# buildings
var cell := Vector2i.ZERO
var state := READY
var t := 0.0
var queue: Array = []
var qt := 0.0
var rally := Vector2.ZERO
var rally_on := false
var rally_rid := -1
var gate := 0.0              # tunnel: when the next unit may come out

func setup(p_type: String) -> Ent:
	type = p_type
	def = Defs.of(type)
	is_unit = Defs.units.has(type)
	max_hp = def.hp
	radius = def.radius if is_unit else def.size * 0.5
	return self

func save() -> Dictionary:
	var d := {}
	for f in FIELDS:
		var v: Variant = get(f)
		d[f] = v.duplicate() if v is Array else v
	return d

static func load_from(d: Dictionary) -> Ent:
	var e := Ent.new().setup(d.type)
	for f in FIELDS:
		var v: Variant = d[f]
		e.set(f, v.duplicate() if v is Array else v)
	return e

func has_tag(t_: String) -> bool:
	return is_unit and def.tags.has(t_)

func air() -> bool:
	return is_unit and def.get("air", false)

func infantry() -> bool:
	return is_unit and def.tags.has("infantry")

func worker() -> bool:
	return is_unit and def.tags.has("worker")

func armed() -> bool:
	return def.get("dps", 0) > 0

## Fights on its own. Workers of the colonists can hit, but only when told to.
func fighter() -> bool:
	return armed() and not worker()

func ready() -> bool:
	return is_unit or state == READY

## Stands on the ground: can be seen, shot at and bumped into.
func solid() -> bool:
	return not inside if is_unit else state >= DEPLOY

func dist_to(p: Vector2) -> float:                       # from the edge
	if is_unit:
		return maxf(pos.distance_to(p) - radius, 0.0)
	return Vector2(maxf(absf(p.x - pos.x) - radius, 0.0), maxf(absf(p.y - pos.y) - radius, 0.0)).length()
