class_name Story
## Five campaigns of five missions, 1..25 in a row: heroes and their lines (data/story.json), numbers of the missions (data/campaign.json), what has been passed.

const CAMPS := 5
const LAST := 25
const ROUTES := ["col", "ally", "corp"]                    # whom to believe in the last mission
const CHOICE := [5, 25]                                    # missions that ask it, with three endings

static var cast := {}
static var lines := {}
static var missions: Array = []
static var _mouths := {}

static func load_all() -> void:
	if not cast.is_empty(): return
	Defs.load_all()
	var d: Dictionary = Defs.read_json("res://data/story.json")
	cast = d.cast
	lines = d.lines
	d = Defs.read_json("res://data/campaign.json")
	missions = d.missions
	for l: String in d.levels:
		Defs.bot.levels[l] = d.levels[l]

static func mission(n: int) -> Dictionary:
	load_all()
	return missions[n - 1]

static func side(n: int, route: String) -> String: return mission(n).get("side", route)
static func who(id: String) -> String: return lines[id].who
static func text(id: String) -> String: return lines[id].ru if App.lang == "ru" else lines[id].en
static func name_of(hero: String) -> String: return cast[hero].ru if App.lang == "ru" else cast[hero].en

static func voice(id: String) -> AudioStream:
	var p := "res://assets/audio/story/%s/%s.ogg" % ["ru" if App.lang == "ru" else "en", id]
	return load(p) if ResourceLoader.exists(p) else null

static func mouth(id: String) -> String:
	if _mouths.is_empty(): _mouths = Defs.read_json("res://data/mouth.json")
	return _mouths["ru" if App.lang == "ru" else "en"].get(id, "")

## Lines whose names begin so, in their order.
static func some(prefix: String) -> Array:
	load_all()
	return lines.keys().filter(func(k: String) -> bool: return k.begins_with(prefix) and k.substr(prefix.length()).is_valid_int())

## The campaign of a mission, 1..5, and its place there, 1..5.
static func camp(n: int) -> int: return (n - 1) / 5 + 1
static func place(n: int) -> int: return (n - 1) % 5 + 1
static func done(c: int) -> int: return App.story_done[c - 1]

## Missions that may be played: every campaign from its beginning, all that have been passed and the next one.
static func open(n: int) -> bool: return place(n) <= done(camp(n)) + 1

## What to offer: the campaign that was played last, else the first one that is not over.
static func next() -> int:
	var c := int(App.last.get("camp", 0))
	if c == 0 or done(c) >= 5:
		for k in range(1, CAMPS + 1):
			if done(k) < 5:
				c = k
				break
	return (maxi(c, 1) - 1) * 5 + mini(done(maxi(c, 1)) + 1, 5)

## The endings of a mission that have been seen; those of the first campaign are kept without its number.
static func _end(n: int, route: String) -> String: return route if n == 5 else str(n) + route
static func ends(n: int) -> int: return ROUTES.filter(func(r: String) -> bool: return App.story_ends.has(_end(n, r))).size()

static func passed(n: int, route: String) -> void:
	App.story_done[camp(n) - 1] = maxi(done(camp(n)), place(n))
	if CHOICE.has(n) and not App.story_ends.has(_end(n, route)): App.story_ends.append(_end(n, route))
	App.save_settings()
