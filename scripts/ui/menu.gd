class_name Menu extends Control
## First screen: a match with bots, over the network, three bots to watch, continue, settings, exit.

signal play(faction: String, foes: Dictionary)          # foes: side -> level of the bot; faction "": only watch
signal go_on
signal story(n: int)                                     # a mission of the campaign

const PICS := {"corp": ["corp_robot", "corp_mech", "corp_drone"], "ally": ["ally_infantry", "ally_tank", "ally_lander"], "col": ["col_sniper", "col_buggy", "col_harvester"]}
const LINK := "https://maxims.top/maxcraft/?room="

var _page: Control
var _now := ""                                           # the page that is open
var _sides := {}                                         # as Net.lobby
var _code := ""
var _name: LineEdit

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := TextureRect.new()
	bg.texture = load("res://assets/ui/menu_bg.jpg")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	add_child(bg)
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(0.09, 0.03, 0.015, 0.94), Color(0.09, 0.03, 0.015, 0.55), Color(0.09, 0.03, 0.015, 0.1)])
	g.offsets = PackedFloat32Array([0.0, 0.42, 1.0])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	var shade := TextureRect.new()
	shade.texture = gt
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	add_child(shade)
	Net.changed.connect(_net_changed)
	Net.failed.connect(_net_failed)
	first()

func _new_page(name_ := "", margin := 34) -> VBoxContainer:
	_now = name_
	_name = null
	if _page != null:
		_page.queue_free()
	_page = MarginContainer.new()
	_page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for m in ["left", "right"]:
		_page.add_theme_constant_override("margin_" + m, 70)
	for m in ["top", "bottom"]:
		_page.add_theme_constant_override("margin_" + m, margin)
	add_child(_page)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	_page.add_child(v)
	return v

func _title(v: VBoxContainer, size_: int) -> void:
	v.add_child(Style.label("MAXCRAFT", size_, Color(1.0, 0.62, 0.28), Style.head()))
	v.add_child(Style.label(tr("subtitle"), int(size_ * 0.36), Style.TEXT, Style.head()))

func first() -> void:
	var v := _new_page("first", 20)
	v.add_theme_constant_override("separation", 10)
	var saved := App.has_match()
	_title(v, 62 if saved else 84)
	var all: Array[Btn] = []
	if saved: all.append(Hud.big("continue", "play", func() -> void: go_on.emit(), true))
	all.append(Hud.big("story_menu", "orbital" if saved else "play", campaign, not saved))
	all.append(Hud.big("play_bot", "army", choose))
	all.append(Hud.big("play_net", "net", online))
	all.append(Hud.big("play_watch", "eye", func() -> void: play.emit("", {"corp": "normal", "ally": "normal", "col": "normal"})))
	for x in all:
		if saved: x.custom_minimum_size.y = 74
		v.add_child(_left(x))
	var r := _row(v, 10)
	r.add_child(Hud.big("settings", "gear", settings, false, 420.0 if OS.has_feature("web") else 238.0))
	if not OS.has_feature("web"): r.add_child(Hud.big("exit", "exit", func() -> void: get_tree().quit(), false, 172))
	if saved:
		for x: Btn in r.get_children(): x.custom_minimum_size.y = 74
	v.add_child(Style.label(tr("version") % ProjectSettings.get_setting("application/config/version"), 17, Style.DIM))

func _left(b: Control) -> Control:
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	return b

func settings() -> void:
	var v := _new_page()
	var p := PanelContainer.new()
	var st := Style.panel(0.94)
	st.set_content_margin_all(26)
	p.add_theme_stylebox_override("panel", st)
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(p)
	var c := VBoxContainer.new()
	c.add_theme_constant_override("separation", 12)
	p.add_child(c)
	c.add_child(Style.label(tr("settings"), 38, Style.TEXT, Style.head()))
	SettingsBox.fill(c, first)

func _row(v: Container, gap := 12) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", gap)
	v.add_child(h)
	return h

# ---------------------------------------------------------------- the campaign

var _mission := 0

## Five missions in a row, each with its map and the hero of the side; below is what it is about.
func campaign(n := 0) -> void:
	Story.load_all()
	_mission = n if n > 0 else Story.next()
	var camp := Story.camp(_mission)
	var v := _new_page("campaign", 16)
	var tabs := _row(v, 14)
	for c in range(1, Story.CAMPS + 1):
		var t := Btn.make(tr("camp_%d" % c), Style.icon("check") if Story.done(c) >= 5 else null, Vector2(214, 64), func() -> void: campaign((c - 1) * 5 + mini(Story.done(c) + 1, 5)))
		t.on = c == camp
		t.wide = Story.done(c) >= 5
		t.font_size = 19
		tabs.add_child(t)
	_plate(v, tr("camp_%d_note" % camp), 18)
	var h := _row(v, 14)
	for k in range(camp * 5 - 4, camp * 5 + 1):
		var free := Story.open(k)
		var x := Btn.make("", null, Vector2(214, 286), func() -> void:
			if free: campaign(k)
			else: Sfx.play("error", 0.5))
		x.on = k == _mission
		x.weak = not free
		var i := TextureRect.new()
		i.texture = load("res://assets/textures/%s_mini.jpg" % Story.mission(k).map)
		i.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		i.position = Vector2(12, 12)
		i.size = Vector2(190, 190)
		i.mouse_filter = Control.MOUSE_FILTER_IGNORE
		i.modulate = Color(1, 1, 1, 1.0 if free else 0.25)
		x.add_child(i)
		var f := TextureRect.new()
		f.texture = load("res://assets/ui/hero_%s.png" % Story.mission(k).who)
		f.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		f.position = Vector2(72, 72)
		f.size = Vector2(130, 130)
		f.mouse_filter = Control.MOUSE_FILTER_IGNORE
		f.modulate = Color(1, 1, 1) if free else Color(0, 0, 0, 0.7)
		x.add_child(f)
		var l := Style.label("%d. %s" % [Story.place(k), tr("story_%d" % k)] if free else str(Story.place(k)), 20, Style.TEXT if free else Style.DIM, Style.head())
		l.position = Vector2(14, 208)
		l.size = Vector2(188, 70)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		x.add_child(l)
		if Story.place(k) <= Story.done(camp):
			var c := TextureRect.new()
			c.texture = Style.icon("check")
			c.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			c.position = Vector2(16, 16)
			c.size = Vector2(40, 40)
			c.mouse_filter = Control.MOUSE_FILTER_IGNORE
			x.add_child(c)
		h.add_child(x)
	var more := "  " + tr("story_ends") % Story.ends(_mission) if Story.CHOICE.has(_mission) and Story.ends(_mission) > 0 else ""
	_plate(v, tr("story_%d_note" % _mission) + more, 20, 80.0)
	var r := _row(v)
	r.add_child(Hud.big("back", "cross", first, false, 230))
	r.add_child(Hud.big("start", "play", func() -> void: story.emit(_mission), true, 440))

## Words over the bright picture need something dark below them.
func _plate(v: Container, text: String, size_: int, high := 0.0) -> void:
	var p := PanelContainer.new()
	var st := Style.panel(0.82)
	st.set_content_margin_all(12)
	p.add_theme_stylebox_override("panel", st)
	p.custom_minimum_size = Vector2(214 * 5 + 14 * 4, high)         # (as high for one row as for two: nothing jumps)
	p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	v.add_child(p)
	var l := Style.label(text, size_, Style.TEXT)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	p.add_child(l)

# ---------------------------------------------------------------- with bots

func choose() -> void:
	if _sides.is_empty():
		_sides = App.last.get("sides", {}).duplicate(true)
		if _sides.size() != 3 or not _sides.values().any(func(x: Dictionary) -> bool: return x.kind == "human"):
			_sides = {"corp": {"kind": "human"}, "ally": {"kind": "none"}, "col": {"kind": "bot", "level": "easy"}}
	var v := _new_page("choose")
	v.add_child(Style.label(tr("choose_side"), 32, Style.TEXT, Style.head()))
	_side_cards(v, _sides, "", func(s: String) -> void:
		for o: String in _sides:
			if _sides[o].kind == "human" and o != s:
				_sides[o] = _sides[s] if _sides[s].kind == "bot" else {"kind": "bot", "level": App.last.get("level", "easy")}
				_sides[s] = {"kind": "human"}
				break
		choose(), func(s: String) -> void:
			_sides[s] = Net.next_bot(_sides[s])
			choose())
	v.add_child(Style.label(tr("choose_note"), 19, Style.TEXT))
	var r := _row(v)
	r.add_child(Hud.big("back", "cross", first, false, 230))
	r.add_child(_map_button(App.map_name(), func() -> void:
		App.last.map = App.MAPS[(App.MAPS.find(App.map_name()) + 1) % App.MAPS.size()]
		choose()))
	var go := Hud.big("start", "play", _start, true, 440)
	go.weak = not _sides.values().any(func(x: Dictionary) -> bool: return x.kind == "bot")
	r.add_child(go)

## The map with its picture; a tap takes the next one.
func _map_button(name_: String, turn: Callable) -> Btn:
	var b := Btn.make(tr("map_" + name_), load("res://assets/textures/%s_mini.jpg" % name_), Vector2(400, 72), turn)
	b.wide = true
	b.font_size = 24
	return b

func _start() -> void:
	var foes := {}
	var me := ""
	for s: String in _sides:
		if _sides[s].kind == "bot": foes[s] = _sides[s].level
		elif _sides[s].kind == "human": me = s
	if foes.is_empty():
		Sfx.play("error", 0.6)
		return
	App.last = {"faction": me, "level": foes.values()[0], "sides": _sides.duplicate(true), "map": App.map_name()}
	App.save_settings()
	play.emit(me, foes)

## Three sides, each with the one who plays there. A tap on a card takes the side, the button below changes the bot.
func _side_cards(v: Container, sides: Dictionary, my_uid: String, take: Callable, turn: Callable) -> void:
	var h := _row(v, 15)
	for s: String in Net.SIDES:
		var x: Dictionary = sides[s]
		var mine: bool = x.kind == "human" and (my_uid == "" or x.uid == my_uid)
		var c := VBoxContainer.new()
		c.add_theme_constant_override("separation", 8)
		h.add_child(c)
		var b := Btn.make("", null, Vector2(370, 262), take.bind(s))
		b.on = mine
		var pic := HBoxContainer.new()
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pic.position = Vector2(8, 6)
		for t: String in PICS[s]:
			var i := TextureRect.new()
			i.texture = Hud.pic(t)
			i.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			i.custom_minimum_size = Vector2(114, 114)
			i.mouse_filter = Control.MOUSE_FILTER_IGNORE
			i.modulate.a = 0.4 if x.kind == "none" else 1.0
			pic.add_child(i)
		b.add_child(pic)
		var n := Style.label(tr("fac_" + s), 28, Style.TEXT, Style.head())
		n.position = Vector2(18, 118)
		b.add_child(n)
		var d := Style.label(tr("fac_%s_note" % s), 17, Style.TEXT)
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d.position = Vector2(18, 155)
		d.size = Vector2(336, 100)
		b.add_child(d)
		c.add_child(b)
		var who := tr("seat_you") if mine else (str(x.get("name", "")) if x.kind == "human" else (tr("seat_none") if x.kind == "none" else tr("seat_" + str(x.level))))
		var r := Btn.make(who, Style.icon("play" if x.kind == "human" else ("cross" if x.kind == "none" else "gear")), Vector2(370, 68), (func() -> void: pass) if x.kind == "human" else turn.bind(s))
		r.wide = true
		r.font_size = 22
		r.on = mine
		r.weak = x.kind == "none"
		c.add_child(r)

# ---------------------------------------------------------------- over the network

func online(why := "") -> void:
	Net.leave()
	var v := _new_page("online")
	v.add_child(Style.label(tr("play_net"), 40, Style.TEXT, Style.head()))
	var note := Style.label(tr(why) if why != "" else tr("net_note"), 21, Style.RED if why != "" else Style.DIM)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size.x = 700
	v.add_child(_left(note))
	var h := _row(v)
	var l := Style.label(tr("net_name"), 26)
	l.custom_minimum_size.x = 150
	h.add_child(l)
	if OS.has_feature("web") and App.touch:                # the phone browser has its own window for typing
		var x := Btn.make(Net.my_name if Net.my_name != "" else tr("net_name_ask"), Style.icon("gear"), Vector2(420, 72), func() -> void:
			var s: Variant = JavaScriptBridge.eval("prompt(%s, %s)" % [JSON.stringify(tr("net_name")), JSON.stringify(Net.my_name)], true)
			if s is String: _set_name(s)
			online())
		x.wide = true
		x.font_size = 26
		h.add_child(x)
	else:
		_name = LineEdit.new()
		_name.text = Net.my_name
		_name.placeholder_text = tr("net_name_ask")
		_name.max_length = 14
		_name.custom_minimum_size = Vector2(420, 72)
		_name.add_theme_font_override("font", Style.body())
		_name.add_theme_font_size_override("font_size", 28)
		_name.add_theme_color_override("font_color", Style.TEXT)
		for st in ["normal", "focus"]:
			var bx := Style.box(Color(0.10, 0.05, 0.035, 0.95), Color(1.0, 0.7, 0.35) if st == "focus" else Color(0.62, 0.30, 0.14), 2)
			bx.set_content_margin_all(14)
			_name.add_theme_stylebox_override(st, bx)
		_name.text_changed.connect(_set_name)
		_name.text_submitted.connect(func(_t: String) -> void: _name.release_focus())
		h.add_child(_name)
	v.add_child(_left(Hud.big("net_new", "build", func() -> void:
		_ready_name()
		_wait()
		Net.create(), true, 584)))
	v.add_child(_left(Hud.big("net_join", "exit", func() -> void:
		_ready_name()
		_code = ""
		pad(), false, 584)))
	v.add_child(_left(Hud.big("back", "cross", first, false, 230)))

func _set_name(s: String) -> void:
	Net.my_name = s.replace("<", "").replace(">", "").replace("\"", "").strip_edges().left(14)
	App.player_name = Net.my_name
	App.save_settings()

func _ready_name() -> void:
	if Net.my_name == "":
		_set_name(tr("net_player") + " " + str(randi_range(10, 99)))

func _wait() -> void:
	var v := _new_page("wait")
	v.add_child(Style.label(tr("net_wait"), 40, Style.TEXT, Style.head()))
	v.add_child(_left(Hud.big("btn_cancel", "cross", online, false, 300)))

## The code of the room, with own big digits: the keyboard of a phone would cover half of the screen.
func pad() -> void:
	var v := _new_page("pad", 16)
	v.add_child(Style.label(tr("net_code"), 32, Style.TEXT, Style.head()))
	var l := Style.label((_code + "____").left(4).replace("", " ").strip_edges(), 64, Style.ORANGE, Style.head())
	v.add_child(l)
	var g := GridContainer.new()
	g.columns = 3
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 10)
	v.add_child(_left(g))
	for d in ["1", "2", "3", "4", "5", "6", "7", "8", "9", "back", "0", "del"]:
		var x := Btn.make(d if d.length() == 1 else tr("net_del" if d == "del" else "back"), null, Vector2(168, 88), _digit.bind(d))
		x.font_size = 38 if d.length() == 1 else 24
		g.add_child(x)

func _digit(d: String) -> void:
	if d == "back":
		online()
		return
	_code = _code.left(-1) if d == "del" else _code + d
	if _code.length() >= 4:
		enter(_code)
	else:
		pad()

func enter(code: String) -> void:
	_ready_name()
	_wait()
	Net.join(code)

func _unhandled_key_input(ev: InputEvent) -> void:
	if _now == "pad" and ev is InputEventKey and ev.pressed:
		if ev.unicode >= 48 and ev.unicode <= 57: _digit(char(ev.unicode))
		elif ev.keycode == KEY_BACKSPACE: _digit("del")
		elif ev.keycode == KEY_ESCAPE: _digit("back")

func room() -> void:
	var v := _new_page("room", 18)
	v.add_theme_constant_override("separation", 10)
	var h := _row(v, 24)
	h.add_child(Style.label(tr("net_room") % Net.room, 40, Style.ORANGE, Style.head()))
	var x := Btn.make(tr("net_link"), Style.icon("net"), Vector2(330, 60), func() -> void:
		DisplayServer.clipboard_set(LINK + Net.room)
		x_copied(h))
	x.wide = true
	x.font_size = 21
	h.add_child(x)
	v.add_child(Style.label(tr("net_room_note" if Net.is_host() else "net_room_guest") + ("" if Net.online else "  " + tr("net_lost")), 19, Style.TEXT))
	if Net.lobby.size() == 3:
		_side_cards(v, Net.lobby, Net.uid, Net.tap_side, Net.turn_bot)
	var r := _row(v)
	r.add_child(Hud.big("net_leave", "cross", func() -> void:
		Net.leave()
		first(), false, 300))
	r.add_child(_map_button(Net.map, Net.turn_map))
	if Net.is_host():
		var go := Hud.big("start", "play", Net.start, true, 400)
		go.weak = not Net.can_start()
		r.add_child(go)
	else:
		r.add_child(Style.label(tr("net_playing" if Net.playing else "net_wait_start"), 26, Style.TEXT, Style.head()))

func x_copied(h: Container) -> void:
	if h.get_child_count() < 3:
		h.add_child(Style.label(tr("net_copied"), 22, Style.GREEN))

func _net_changed() -> void:
	if Net.room != "" and Net.online and _now in ["wait", "room"]:
		room()

func _net_failed(why: String) -> void:
	online(why)
