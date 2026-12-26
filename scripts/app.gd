extends Node
## Settings, saved match, command line. Autoload "App".

signal settings_changed

const SETTINGS := "user://settings.cfg"
const SAVE := "user://match.sav"

var lang := ""
var vol_sfx := 0.8
var vol_amb := 0.5
var vol_voice := 0.75
var vol_music := 0.5
var quality := 2                                  # 0 low, 1 medium, 2 high
var seen_help := false
var coach := true                                 # shows the next step
var last := {"faction": "corp", "level": "easy"}
var args := {}
var player_name := ""
var uid := ""                                       # of this installation: the room gives the seat back by it
var touch := false                                # big buttons and finger gestures

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	touch = args.has("touch") or OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")
	quality = 1 if touch else 2
	if not args.has("clean"):
		_load()
	if uid == "":
		randomize()
		uid = Crypto.new().generate_random_bytes(12).hex_encode()
		save_settings()
	if lang == "":
		lang = "ru" if OS.get_locale_language() in ["ru", "uk", "be", "kk"] else "en"
	if args.has("lang"):
		lang = args.lang
	apply()

const MAPS := ["canyons", "mariner", "sea"]

func map_name() -> String:
	var m: String = args.get("map", last.get("map", "canyons"))
	return m if m in MAPS else "canyons"

func _load() -> void:
	var c := ConfigFile.new()
	if c.load(SETTINGS) != OK:
		return
	lang = c.get_value("s", "lang", lang)
	vol_sfx = c.get_value("s", "sfx", vol_sfx)
	vol_amb = c.get_value("s", "amb", vol_amb)
	vol_voice = c.get_value("s", "voice", vol_voice)
	vol_music = c.get_value("s", "music", vol_music)
	quality = c.get_value("s", "quality", quality)
	seen_help = c.get_value("s", "help", false)
	last = c.get_value("s", "last", last)
	coach = c.get_value("s", "coach", true)
	player_name = c.get_value("s", "name", "")
	uid = c.get_value("s", "uid", "")

## The models of the second stage are made by blender/scripts/make_models.py and are darker than the bought ones.
func made_here(type: String) -> bool:
	return type.begins_with("ally_") or type in ["corp_scout", "corp_drone", "corp_mech", "corp_reactor", "corp_hangar", "corp_server", "corp_mechyard", "corp_dish", "corp_beacon",
		"col_miner", "col_harvester", "col_glider", "col_mine", "col_gliderpad", "col_hall", "col_bigdrill", "col_turret", "col_jammer"]

func save_settings() -> void:
	if args.has("clean"):
		return
	var c := ConfigFile.new()
	for kv in [["lang", lang], ["sfx", vol_sfx], ["amb", vol_amb], ["voice", vol_voice], ["music", vol_music], ["quality", quality], ["help", seen_help], ["last", last], ["coach", coach], ["name", player_name], ["uid", uid]]:
		c.set_value("s", kv[0], kv[1])
	c.save(SETTINGS)

func apply() -> void:
	TranslationServer.set_locale(lang)
	set_msaa(get_viewport())
	get_viewport().scaling_3d_scale = [0.65, 0.8, 1.0][quality] if touch else [0.7, 1.0, 1.0][quality]
	settings_changed.emit()

## Never on Android: godotengine/godot#124258, memory leak with MSAA and scaling_3d_scale < 1.
func set_msaa(vp: Viewport) -> void:
	vp.msaa_3d = Viewport.MSAA_DISABLED if OS.get_name() == "Android" or quality == 0 else Viewport.MSAA_2X

## Points of the interface in one dp of the phone: 48 dp is the smallest button.
func ui_scale() -> float:
	return 1.0 if touch else 0.72

func save_match(d: Dictionary) -> void:
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	if f != null:
		f.store_buffer(var_to_bytes(d).compress(FileAccess.COMPRESSION_DEFLATE))

func load_match() -> Dictionary:
	if not has_match():
		return {}
	var b := FileAccess.get_file_as_bytes(SAVE).decompress_dynamic(20000000, FileAccess.COMPRESSION_DEFLATE)
	var v: Variant = bytes_to_var(b) if b.size() > 0 else null
	return v if v is Dictionary and v.get("v", 0) == 3 else {}

func has_match() -> bool:
	return FileAccess.file_exists(SAVE)

func drop_match() -> void:
	if has_match():
		DirAccess.remove_absolute(SAVE)
