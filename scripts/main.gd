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
	if App.args.has("storytest"):
		add_child(load("res://tests/story.gd").new())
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
		if d.has("story"): _again = func() -> void: mission(d.story.n, d.story.route)
		_wire(Battle.new()).resume(d))
	m.story.connect(func(n: int) -> void: story(n))
	_swap(m)
	return m

# ---------------------------------------------------------------- the campaign

## A mission from its beginning: the scene, then the match. The last one asks whom to believe.
func story(n: int) -> void:
	Story.load_all()
	App.last.camp = Story.camp(n)
	App.save_settings()
	var f := await _film("%da" % n, tr("story_n") % [Story.place(n), tr("story_%d" % n)])
	f.done.connect(func() -> void: mission(n, "col"))
	f.chosen.connect(func(r: String) -> void: mission(n, r))

func mission(n: int, route: String) -> void:
	await _curtain(tr("story_n") % [Story.place(n), tr("story_%d" % n)])
	_again = func() -> void: mission(n, route)
	Mission.begin(_wire(Battle.new()), n, route)
	_raise()

func _won(n: int, route: String) -> void:
	var last := Story.place(n) == 5
	var f := await _film(str(n) + route if Story.CHOICE.has(n) else "%dz" % n, tr("story_end") if last else "")
	f.done.connect(func() -> void: menu().campaign(n if last else n + 1))

func _film(key: String, title: String) -> Film:
	await _curtain(title)
	Sfx.ambient(true)
	var f := Film.make(key)
	_swap(f)
	f.play(key)
	_raise()
	return f

var _cloth: CanvasLayer
## Black with the name of the mission while the map is being built.
func _curtain(title: String) -> void:
	if _cloth != null: _cloth.queue_free()
	_cloth = CanvasLayer.new()
	_cloth.layer = 90
	add_child(_cloth)
	var c := ColorRect.new()
	c.color = Color(0.03, 0.012, 0.008)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_cloth.add_child(c)
	var l := Style.label(title, 44, Style.ORANGE, Style.head())
	l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	c.add_child(l)
	for i in 2: await get_tree().process_frame

func _raise() -> void:
	var c := _cloth
	_cloth = null
	var w := create_tween()
	w.tween_interval(0.15)
	w.tween_property(c.get_child(0), "modulate:a", 0.0, 0.5)
	w.tween_callback(c.queue_free)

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
	b.passed.connect(func() -> void: _won(b.story.n, b.story.route))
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
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST and _now is Film:
		menu()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		get_tree().quit()
