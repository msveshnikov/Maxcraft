class_name Defs
## Numbers from data/*.json. Nothing here depends on graphics.

static var units: Dictionary
static var buildings: Dictionary
static var ups: Dictionary                      # upgrades
static var rules: Dictionary
static var bot: Dictionary
static var maps := {}

static func read_json(path: String) -> Variant:
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	assert(v != null, "bad json: " + path)
	return v

static func load_all() -> void:
	if not units.is_empty():
		return
	units = read_json("res://data/units.json")
	buildings = read_json("res://data/buildings.json")
	ups = read_json("res://data/upgrades.json")
	rules = read_json("res://data/rules.json")
	bot = read_json("res://data/bot.json")

static func map(name: String) -> Dictionary:
	if not maps.has(name):
		maps[name] = read_json("res://assets/levels/%s.json" % name)
	return maps[name]

static func of(type: String) -> Dictionary:
	return units[type] if units.has(type) else (buildings[type] if buildings.has(type) else ups[type])

static func faction(f: String) -> Dictionary:
	return rules.factions[f]
