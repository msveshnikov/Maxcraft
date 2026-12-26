extends Node
## Switches between the menu and a match.

var _now: Node

func _ready() -> void:
	get_tree().set_auto_accept_quit(true)
	if App.args.has("autotest"):
		add_child(load("res://tests/autotest.gd").new())
		return
	if App.args.has("play"):                         # --play=corp --level=hard
		battle(App.args.play if App.args.play != "1" else "corp", App.args.get("level", "normal"), int(App.args.get("seed", "0")))
	else:
		menu()

func _swap(n: Node) -> void:
	if _now != null:
		_now.queue_free()
	_now = n
	add_child(n)

func menu() -> void:
	Sfx.ambient(true)
	Sfx.music("menu")
	var m := Menu.new()
	m.play.connect(func(f: String, l: String) -> void: battle(f, l))
	m.go_on.connect(func() -> void:
		var d := App.load_match()
		if d.is_empty():
			App.drop_match()
			menu()
			return
		_wire(Battle.new()).resume(d))
	_swap(m)

func battle(faction: String, level: String, seed_ := 0) -> Battle:
	var b := _wire(Battle.new())
	b.start(faction, level, seed_)
	return b

func _wire(b: Battle) -> Battle:
	_swap(b)
	b.finished.connect(func() -> void: battle(App.last.faction, App.last.level))
	b.quit.connect(func() -> void:
		b.autosave()
		menu())
	return b

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and _now is Battle:
		var b := _now as Battle
		if b.placing != "": b.stop_placing()
		else: b.hud.pause(not b.paused)
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		get_tree().quit()
