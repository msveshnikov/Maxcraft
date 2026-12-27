extends Node
## Switches between the menu and a match.

var _now: Node
var _again := Callable()

func _ready() -> void:
	get_tree().set_auto_accept_quit(true)
	Net.begun.connect(_net_match)
	if App.args.has("trailer"):
		add_child(load("res://tests/trailer.gd").new())
		return
	if App.args.has("autotest"):
		add_child(load("res://tests/autotest.gd").new())
		return
	if App.args.has("play"):                         # --play=corp --level=hard
		battle(App.args.play if App.args.play != "1" else "corp", App.args.get("level", "normal"), int(App.args.get("seed", "0")))
		return
	if Warm.needed():
		var w := Warm.new()
		_swap(w)
		await w.done
	menu()
	var code: String = App.args.get("room", "")      # a link to a room
	if OS.has_feature("web"):
		var q: Variant = JavaScriptBridge.eval("new URLSearchParams(location.search).get('room') || ''", true)
		if q is String and q.is_valid_int(): code = q
	if code != "":
		(_now as Menu).enter(code)

func _swap(n: Node) -> void:
	if _now != null:
		_now.queue_free()
	_now = n
	add_child(n)

func menu() -> Menu:
	Sfx.ambient(true)
	Sfx.music("menu")
	var m := Menu.new()
	m.play.connect(func(f: String, foes: Dictionary) -> void: battle(f, foes.values()[0], 0, foes))
	m.go_on.connect(func() -> void:
		var d := App.load_match()
		if d.is_empty():
			App.drop_match()
			menu()
			return
		_again = func() -> void: battle(App.last.faction, App.last.level)
		_wire(Battle.new()).resume(d))
	_swap(m)
	return m

func battle(faction: String, level: String, seed_ := 0, foes := {}) -> Battle:
	_again = func() -> void: battle(faction, level, 0, foes)
	var b := _wire(Battle.new())
	b.start(faction, level, seed_, foes)
	return b

func _net_match(cfg: Dictionary, snap: Dictionary) -> void:
	_again = func() -> void:
		Net.to_lobby()
		menu().room()
	_wire(Battle.new()).start_net(cfg, snap)

func _wire(b: Battle) -> Battle:
	_swap(b)
	b.finished.connect(func() -> void: _again.call())
	b.quit.connect(func() -> void:
		b.autosave()
		if b.net: Net.leave()
		menu())
	return b

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and _now is Battle:
		var b := _now as Battle
		if b.placing != "": b.stop_placing()
		elif b.aim != "": b.aim = ""
		else: b.hud.pause(not b.paused)
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST and _now is Menu and (_now as Menu)._now != "first":
		Net.leave()
		(_now as Menu).first()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		get_tree().quit()
