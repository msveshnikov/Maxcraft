class_name Hud extends CanvasLayer
## Everything over the battlefield. Sizes come from B, the side of a big button: at least 48 dp under a finger.

var b: Battle
var root: Control
var minimap: Minimap
var B := 88.0
var F := 20                                  # size of the normal text

var _top: Control
var _nums := {}
var _panel: PanelContainer
var _row: HBoxContainer
var _cmd: Dictionary = {}
var _groups: Array[Btn] = []
var _grid: GridContainer
var _group_box: BoxContainer
var _msg: Label
var _msg_t := 0.0
var _build_open := false
var _place_ok: Btn
var _place_no: Btn
var _place_text: Label
var _over: Control                          # pause, help, result
var _box_view: Control
var _hold := []
var _refresh_in := 0.0
var _cards: Array = []                      # [button, unit or building type]
var _queue: Btn
var _title: Label
var _info: Label
var coach: Coach
var _calm: Label
var _was_calm := false
var _actions := {}                          # buttons of the chosen thing: board, mine, troops
var _sides: Label                           # for the one who watches
var _cols := 7

func setup(battle: Battle) -> void:
	b = battle
	layer = 5
	_sizes()
	root = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_box_view = Control.new()
	_box_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_box_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box_view.draw.connect(_draw_box)
	root.add_child(_box_view)
	_make_top()
	minimap = Minimap.new()
	root.add_child(minimap)
	minimap.setup(b)
	_make_commands()
	_make_panel()
	_msg = Style.label("", int(F * 1.25), Style.TEXT, Style.head())
	_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(_msg)
	_calm = Style.label("", int(F * 1.0), Color(0.72, 0.93, 0.75))
	_calm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(_calm)
	_sides = Style.label("", int(F * 1.05), Style.TEXT)
	root.add_child(_sides)
	coach = Coach.new()
	root.add_child(coach)
	coach.setup(b, self)
	root.resized.connect(_layout)
	coach.resized.connect(_place_groups)
	coach.visibility_changed.connect(_place_groups)
	coach.visibility_changed.connect(func() -> void:
		if b.story != null: _layout())
	_layout()
	refresh()
	if b.watch: _watching()
	if not App.seen_help and not App.args.has("autotest") and not b.net and not b.watch:
		help()

func _sizes() -> void:
	if not App.touch:
		B = 62.0
		F = 15
		return
	B = float(App.args.get("b", "88"))               # --b=100: the biggest buttons, for the tests
	if OS.has_feature("mobile"):
		var px := DisplayServer.screen_get_dpi() / 160.0 * 48.0
		var unit := DisplayServer.window_get_size().y / 720.0
		B = clampf(px / maxf(unit, 0.1), 80.0, 100.0)
	F = int(B * 0.23)

func _safe() -> Vector2:                     # left and right cutouts of the phone, in points of the interface
	if not OS.has_feature("mobile"):
		return Vector2.ZERO
	var r := DisplayServer.get_display_safe_area()
	var w := DisplayServer.window_get_size()
	var k := get_viewport().get_visible_rect().size.y / float(w.y)
	return Vector2(maxf(r.position.x, 0), maxf(w.x - r.end.x, 0)).min(Vector2(120, 120)) * k

## From the edge to the buttons in the corners: phones have round corners and would cut them.
func _edge() -> float:
	return maxf(B * 0.12, 28.0 if App.touch else 0.0)

func _make_top() -> void:
	var p := PanelContainer.new()
	var st := Style.panel(0.8)
	st.content_margin_left = F
	st.content_margin_right = F
	st.content_margin_top = 4
	st.content_margin_bottom = 4
	p.add_theme_stylebox_override("panel", st)
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", int(F * 0.45))
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(h)
	for r: Array in [["iron", Style.IRON], ["ice", Style.ICE], ["energy", Style.ENERGY]]:
		var i := TextureRect.new()
		i.texture = Style.icon(r[0])
		i.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		i.custom_minimum_size = Vector2.ONE * F * 1.7
		i.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		i.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(i)
		var l := Style.label("0", int(F * 1.3), r[1], Style.head())
		l.custom_minimum_size.x = F * (5.6 if r[0] == "energy" else 3.6)
		h.add_child(l)
		_nums[r[0]] = l
	var t := Style.label("0:00", F, Style.DIM)
	t.custom_minimum_size.x = F * 3
	h.add_child(t)
	_nums.time = t
	_top = p
	root.add_child(p)
	_cmd.menu = Btn.make("", Style.icon("menu"), Vector2(B, B * 0.92), func() -> void: pause(true))
	root.add_child(_cmd.menu)

func _make_commands() -> void:
	_grid = GridContainer.new()
	_grid.columns = 2
	_grid.add_theme_constant_override("h_separation", int(B * 0.08))
	_grid.add_theme_constant_override("v_separation", int(B * 0.08))
	_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_grid)
	for c: Array in [["build", "btn_build", toggle_build], ["train", "btn_train", b.select_maker], ["worker", "btn_idle", b.select_idle], ["army", "btn_army", b.select_army], ["attack", "btn_attack", b.toggle_amove],
			["deselect", "btn_deselect", func() -> void: b.select([])], ["stop", "btn_stop", b.stop_units], ["help", "help", help]]:
		var pic := Style.icon(c[0]) if c[0] != "train" else pic(Coach.PLAN[b.view.me().faction].unit)
		var x := Btn.make(tr(c[1]), pic, Vector2(B * 1.12, B), c[2])
		x.font_size = int(F * 0.78)
		_cmd[c[0]] = x
		_grid.add_child(x)
	_group_box = VBoxContainer.new() if App.touch else HBoxContainer.new()
	_group_box.add_theme_constant_override("separation", int(B * 0.07))
	_group_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_group_box)
	for i in range(1, 5):
		var g := Btn.make(str(i), null, Vector2(B * 0.95, B * 0.9) if App.touch else Vector2(B * 0.83, B * 0.62), b.group_take.bind(i))
		g.font_size = int(F * 1.3)
		g.can_hold = true
		g.held.connect(b.group_save.bind(i))
		_groups.append(g)
		_group_box.add_child(g)
	_place_ok = Btn.make(tr("btn_place"), Style.icon("check"), Vector2(B * 1.75, B * 1.45), b.confirm_place)
	_place_ok.primary = true
	_place_ok.font_size = F
	_place_no = Btn.make(tr("btn_cancel"), Style.icon("cross"), Vector2(B * 1.75, B * 1.1), b.stop_placing)
	_place_no.font_size = F
	root.add_child(_place_ok)
	root.add_child(_place_no)

func _make_panel() -> void:
	_panel = PanelContainer.new()
	var st := Style.panel()
	st.set_content_margin_all(int(B * 0.1))
	_panel.add_theme_stylebox_override("panel", st)
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(_panel)
	_row = HBoxContainer.new()
	_row.add_theme_constant_override("separation", int(B * 0.09))
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(_row)

func _layout() -> void:
	var w := root.size
	var s := _safe()
	var m := B * 0.12
	var e := _edge()
	var left := maxf(s.x + m, e)
	var right := w.x - maxf(s.y + m, e)
	_top.reset_size()
	_top.position = Vector2((w.x - _top.size.x) / 2, m * 0.6)
	_cmd.menu.position = Vector2(right - B, e)
	var mm := 226.0 if App.touch else 216.0
	minimap.size = Vector2(mm, mm)
	minimap.position = Vector2(left, w.y - e - mm)
	_grid.reset_size()
	_grid.position = Vector2(right, w.y - e) - _grid.get_combined_minimum_size()
	_place_ok.position = Vector2(right - _place_ok.size.x, w.y - e - _place_ok.size.y)
	_place_no.position = _place_ok.position - Vector2(0, _place_no.size.y + m)
	_calm.size = Vector2(w.x * 0.5, F * 1.4)
	_calm.position = Vector2(w.x * 0.25, _top.position.y + _top.size.y + F * 0.2)
	_sides.position = Vector2(left, e)
	coach.position = Vector2(maxf(left, 48.0 if App.touch else 0.0), m)      # further from the side, so it may stay high
	coach.fit(clampf(_top.position.x - coach.position.x - m, B * 3.6, B * 5.2))
	_place_groups()
	var from := coach.position.x + coach.get_combined_minimum_size().x + m
	_msg.position = Vector2(from, _calm.position.y + F * 1.6)
	_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_msg.size = Vector2(_cmd.menu.position.x - m - from, F * 2)
	if b.story != null and b.story.talk != null: _place_story(from)
	_place_panel()

## The buttons of the groups stand over the map; on a phone the hint above them grows and shrinks, so they do too.
func _place_groups() -> void:
	var m := B * 0.12
	if App.touch:
		var top := coach.position.y + (coach.size.y if coach.visible else 0.0)
		for g in _groups:
			g.custom_minimum_size.y = minf(B * 0.9, (minimap.position.y - m * 1.5 - top) / 4 - B * 0.06)
	_group_box.reset_size()
	_group_box.position = Vector2(minimap.position.x, minimap.position.y - m - _group_box.get_combined_minimum_size().y)

## The window of the radio in the middle on top, the goals under the button of the menu, the messages below the radio.
func _place_story(from: float) -> void:
	place_goals()
	var m := B * 0.12
	var to: float = b.story.goals.position.x - m
	if not coach.visible: from = root.size.x - to
	var t := b.story.talk
	t.size = Vector2(minf(to - from, F * 34.0), F * 6.6)
	t.position = Vector2((from + to - t.size.x) / 2, _calm.position.y + F * 1.5)
	_msg.position = Vector2(from, t.position.y + t.size.y + F * 0.3)
	_msg.size.x = to - from

func place_goals() -> void:
	var g := b.story.goals
	g.reset_size()
	g.position = Vector2(_cmd.menu.position.x + _cmd.menu.size.x - g.size.x, _cmd.menu.position.y + _cmd.menu.size.y + B * 0.12)

func _place_panel() -> void:
	_panel.reset_size()
	var w := root.size
	var left := minimap.position.x + minimap.size.x
	var right := _grid.position.x if b.placing == "" else _place_ok.position.x
	_panel.position = Vector2(maxf((left + right - _panel.size.x) / 2, left + 4), w.y - B * 0.12 - _panel.size.y)

# ---------------------------------------------------------------- the panel at the bottom

func card_of(type: String) -> Btn:
	for c: Array in _cards:
		if c[1] == type and is_instance_valid(c[0]): return c[0]
	return null

## The picture of a unit, a building or an upgrade.
static func pic(type: String) -> Texture2D:
	return load("res://assets/ui/up_%s.png" % Defs.ups[type].icon if Defs.ups.has(type) else "res://assets/ui/icons/%s.png" % type)

## A place for many cards: rows of up to n.
func _cards_box(n: int) -> GridContainer:
	var g := GridContainer.new()
	g.columns = n
	g.add_theme_constant_override("h_separation", int(B * 0.07))
	g.add_theme_constant_override("v_separation", int(B * 0.07))
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_row.add_child(g)
	return g

func _room() -> float:                       # between the map and the buttons
	return _grid.position.x - minimap.position.x - minimap.size.x - B * 0.3

func close_build() -> void:
	_build_open = false

func toggle_build() -> void:
	_build_open = not _build_open
	if b.placing != "":
		b.stop_placing()
	refresh()

func refresh() -> void:
	if _row == null:
		return
	for c in _row.get_children():
		_row.remove_child(c)
		c.queue_free()
	_cards = []
	_queue = null
	_info = null
	_actions = {}
	var placing := b.placing != ""
	_place_ok.visible = placing
	_place_no.visible = placing
	_grid.visible = not placing and not b.view.all
	_group_box.visible = not b.view.all
	_cmd.attack.on = b.amove
	_cmd.build.on = _build_open
	for k: String in ["attack", "build"]:
		_cmd[k].queue_redraw()
	var es := b.ents(b.sel)
	_panel.visible = true
	if placing:
		_icon(b.placing)
		var v := _texts(tr(b.placing), "")
		_place_text = v
	elif _build_open:
		var all: Array = Defs.faction(b.view.me().faction).builds
		var w := B * 1.28
		var cols := clampi(int((_room() - B * 0.2) / (w + B * 0.07)), 4, 9)
		if all.size() > cols: cols = maxi(cols, ceili(all.size() / 2.0))
		w = minf(w, (_room() - B * 0.2) / cols - B * 0.07)
		var g := _cards_box(cols)
		for type: String in all:
			_card(type, func() -> void: b.begin_place(type), g, w, B * (1.75 if all.size() <= cols else 1.5))
	elif b.aim != "":
		_icon("col_miner" if b.aim == "lay" else "corp_beacon")
		_texts(tr("aim_" + b.aim), tr("aim_%s_note" % b.aim))
		_row.add_child(_small("btn_cancel", "cross", func() -> void: b.aim = ""))
	elif es.is_empty():
		_panel.visible = false
	elif es.size() == 1:
		_one(es[0])
	else:
		var n := {}
		for e in es:
			n[e.type] = n.get(e.type, []) + [e.id]
		for t: String in n:
			var x := Btn.make(tr(t), pic(t), Vector2(B * (1.05 if n.size() < 7 else 0.86), B * 1.25), func() -> void: b.select(n[t]))
			x.badge = str(n[t].size())
			x.font_size = int(F * 0.75)
			_row.add_child(x)
		_acts(es)
	_state()
	_place_panel()

func _icon(type: String) -> void:
	var i := TextureRect.new()
	i.texture = pic(type)
	i.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	i.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	i.custom_minimum_size = Vector2.ONE * B * 1.2
	i.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_row.add_child(i)

func _small(key: String, icon: String, cb: Callable) -> Btn:
	var x := Btn.make(tr(key), Style.icon(icon), Vector2(B * 1.05, B * 1.32), cb)
	x.font_size = int(F * 0.78)
	return x

func _texts(title: String, info: String, wide := 2.9) -> Label:
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title = Style.label(title, int(F * 1.15), Style.TEXT, Style.head())
	v.add_child(_title)
	var l := Style.label(info, int(F * 0.92), Style.DIM)
	l.custom_minimum_size.x = B * wide
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(l)
	_row.add_child(v)
	return l

## What the chosen units can do besides going and shooting.
func _acts(es: Array[Ent]) -> void:
	if b.view.all or es.any(func(e: Ent) -> bool: return e.owner != b.me):
		return
	if es.any(func(e: Ent) -> bool: return e.def.has("mines")):
		_actions.lay = _small("btn_lay", "mine", b.toggle_aim.bind("lay"))
	if es.any(func(e: Ent) -> bool: return e.def.has("cargo")):
		_actions.unload = _small("btn_unload", "unload", b.unload)
	if es.size() == 1 and es[0].def.get("beacon", false) and es[0].state == Ent.READY:
		_actions.orbital = _small("btn_orbital", "orbital", b.toggle_aim.bind("orbital"))
		_actions.orbital.primary = true
	for k: String in _actions:
		_row.add_child(_actions[k])

## What can be studied in a laboratory now: the second step appears after the first.
func _studies(e: Ent) -> Array:
	var p := b.view.me()
	return e.def.get("research", []).filter(func(u: String) -> bool: return not p.ups.has(u) and Defs.ups[u].get("requires", []).all(func(r: String) -> bool: return not Defs.ups.has(r) or p.ups.has(r)))

func _one(e: Ent) -> void:
	var goods: Array = e.def.get("makes", []) + _studies(e) if e.owner == b.me and e.state == Ent.READY and not b.view.all else []
	var many := goods.size() > 3
	if not many: _icon(e.type)
	_info = _texts(tr(e.type if b.story == null else str(b.story.st.names.get(e.id, e.type))), "", 1.75 if many else 2.9)
	if e.owner != b.me or b.view.all:
		return
	if goods.size() > 0:
		var cols := goods.size() if goods.size() < 5 else ceili(goods.size() / 2.0)
		var g := _cards_box(cols)
		var w := minf(B * 1.28, (_room() - B * (3.4 if many else 5.6)) / cols - B * 0.07) if goods.size() > 2 else B * 1.28
		for u: String in goods:
			_card(u, func() -> void:
				if b.order({"c": "train", "b": e.id, "u": u}): _state(), g, w)
		_queue = Btn.make("", null, Vector2(B * 1.05, B * 1.32), func() -> void:
			if b.order({"c": "untrain", "b": e.id}): _state())
		_queue.font_size = int(F * 0.75)
		_row.add_child(_queue)
	elif not e.is_unit and e.state in [Ent.DROP, Ent.PLAN, Ent.DIG]:
		var x := Btn.make(tr("btn_cancel"), Style.icon("cross"), Vector2(B * 1.05, B * 1.2), func() -> void: b.order({"c": "cancel", "b": e.id}))
		x.font_size = int(F * 0.8)
		_row.add_child(x)
	_acts([e] as Array[Ent])

func _card(type: String, cb: Callable, to: Container = null, w := 0.0, h := 0.0) -> void:
	var x := Btn.make(tr(type), pic(type), Vector2(w if w > 0.0 else B * 1.28, h if h > 0.0 else B * (1.75 if Defs.buildings.has(type) else 1.55)), cb)
	x.font_size = int(F * 0.8)
	if Defs.buildings.has(type):
		x.note = tr("note_" + type)
	elif Defs.ups.has(type):
		x.note = tr("note_" + str(Defs.ups[type].icon))
	(to if to != null else _row).add_child(x)
	_cards.append([x, type])

## Numbers and colours that change by themselves; called several times a second.
func _state() -> void:
	var p := b.view.me()
	for c: Array in _cards:
		var d := Defs.of(c[1])
		var x: Btn = c[0]
		var cost := [[Style.icon("iron"), str(int(d.iron)), p.iron >= d.iron]]
		if d.ice > 0:
			cost.append([Style.icon("ice"), str(int(d.ice)), p.ice >= d.ice])
		var unit: bool = Defs.units.has(c[1])
		var en := int(d.get("energy", 0))
		if en != 0:
			cost.append([Style.icon("energy"), (str(en) if unit else ("+%d" % en if en > 0 else str(-en))), en > 0 and not unit or p.used + absi(en) <= p.cap])
		x.cost = cost
		x.weak = b.view.can_afford(c[1]) != ""
		x.queue_redraw()
	var es := b.ents(b.sel)
	if _info != null and es.size() == 1:
		var e := es[0]
		var t := "%s %d / %d" % [tr("hp"), ceili(e.hp), e.max_hp]
		if e.is_unit:
			if e.armed(): t += "\n" + tr("info_fight") % [roundi(e.def.dps * (1.0 + b.sim.fx(e.owner, "dmg"))), roundi(b.view.range_of(e))]
			if e.def.has("cargo"): t += "\n" + tr("info_cargo") % [e.load.size(), e.def.cargo]
			elif e.def.has("heal"): t += "\n" + tr("info_scientist")
			elif e.def.has("mines"): t += "\n" + tr("info_miner")
			elif e.type == "corp_scout": t += "\n" + tr("info_scout")
			elif e.type == "col_harvester": t += "\n" + tr("info_harvester")
			if e.cold: t += "\n" + tr("info_cold")
		elif e.state != Ent.READY:
			t = tr(["st_plan", "st_drop", "st_deploy", "st_dig", ""][e.state])
			var k := World.progress(e)
			if k >= 0.0: t += "  %d%%" % int(k * 100)
		elif int(e.def.energy) > 0:
			t += "\n%s +%d" % [tr("energy"), e.def.energy]
		elif e.def.get("tunnel", false):
			t += "\n" + tr("info_tunnel")
		elif e.def.has("cargo"):
			t += "\n" + tr("info_cargo") % [e.load.size(), e.def.cargo]
		elif e.def.get("beacon", false):
			var left: float = b.view.me().drop_at - b.view.time()
			t += "\n" + (tr("info_beacon") if left <= 0.0 else tr("info_beacon_wait") % ceili(left))
		elif tr("info_" + e.type) != "info_" + e.type:
			t += "\n" + tr("info_" + e.type)
		_info.text = t
		if _queue != null:
			_queue.icon = pic(e.queue[0]) if e.queue.size() > 0 else null
			_queue.badge = str(e.queue.size()) if e.queue.size() > 0 else ""
			_queue.text = tr("queue_empty") if e.queue.is_empty() else tr("btn_cancel")
			_queue.share = World.progress(e)
			_queue.weak = e.queue.is_empty()
			_queue.queue_redraw()

func place_state(why: String) -> void:
	if _place_text != null and is_instance_valid(_place_text):
		_place_text.text = tr(why) if why != "" else tr("place_ok")
		_place_text.add_theme_color_override("font_color", Style.RED if why != "" else Style.GREEN)
	_place_ok.weak = why != ""
	_place_ok.queue_redraw()

# ---------------------------------------------------------------- every frame

func frame(dt: float) -> void:
	minimap.frame(dt)
	coach.frame(dt)
	_box_view.queue_redraw()
	if _msg_t > 0.0:
		_msg_t -= dt
		_msg.modulate.a = clampf(_msg_t * 2.0, 0.0, 1.0)
	_refresh_in -= dt
	if _refresh_in > 0.0:
		return
	_refresh_in = 0.15
	var p := b.view.me()
	_nums.iron.text = str(int(p.iron))
	_nums.ice.text = str(int(p.ice))
	_nums.energy.text = "%d / %d" % [p.used, p.cap]
	_nums.energy.add_theme_color_override("font_color", Style.RED if p.used >= p.cap else Style.ENERGY)
	if b.view.all:
		_watch_text()
	_nums.time.text = "%d:%02d" % [int(b.sim.time) / 60, int(b.sim.time) % 60]
	var idle := 0
	var army := 0
	for e in b.view.mine():
		if e.is_unit and not e.worker():
			army += 1
		elif e.worker() and e.ord == Ent.IDLE and not e.inside:
			idle += 1
	_badge(_cmd.worker, idle)
	_badge(_cmd.army, army)
	var making := 0
	for e in b.view.mine():
		if not e.is_unit and e.def.has("makes") and not e.def.get("depot", false): making += e.queue.size()
	_badge(_cmd.train, making)
	var calm := b.calm()
	_calm.text = tr("calm") % [int(calm) / 60, int(calm) % 60] if calm > 0.0 and not b.view.all else ""
	var to_storm := b.view.storm_at() - b.view.time()
	if b.view.storm():
		_calm.text = tr("storm_now") % ceili(b.sim.storm_end - b.sim.time)
	elif to_storm < 20.0 and to_storm > 0.0:
		_calm.text = tr("storm_soon") % ceili(to_storm)
	if b.net and not Net.online and not b.view.all:
		_calm.text = tr("net_lost")
	if _was_calm and calm <= 0.0: say("msg_calm_over", true)
	_was_calm = calm > 0.0
	if not _over_open() and not b.view.all: coach.refresh()
	for i in 4:
		var g: Array = b.groups.get(i + 1, []).filter(func(x: int) -> bool: return b.view.ent(x) != null)
		_badge(_groups[i], g.size())
		_groups[i].weak = g.is_empty()
	if not _over_open() and (_cards.size() > 0 or _info != null):
		_state()

func _badge(x: Btn, n: int) -> void:
	var t := str(n) if n > 0 else ""
	if x.badge != t:
		x.badge = t
		x.queue_redraw()

func tell(text: String) -> void:
	say(text)

func who(i: int) -> String:
	var p: Dictionary = b.sim.players[i]
	return p.name if p.get("name", "") != "" and p.bot == "" else tr("fac_" + str(p.faction))

const NEWS := {"msg_base_attacked": "attack", "msg_storm_soon": "storm", "err_iron": "iron", "err_ice": "ice", "err_energy": "energy", "msg_empty": "empty"}

func say(key: String, bad := false) -> void:
	_msg.text = tr(key)
	_msg.add_theme_color_override("font_color", Color(1.0, 0.62, 0.45) if bad else Style.TEXT)
	_msg_t = 2.6
	if NEWS.has(key): Sfx.news(NEWS[key])

func hold_mark(p: Vector2) -> void:
	_hold = [p, Time.get_ticks_msec()]

func _draw_box() -> void:
	if b.box_on:
		_box_view.draw_rect(b.box, Color(0.4, 1.0, 0.5, 0.14))
		_box_view.draw_rect(b.box, Color(0.5, 1.0, 0.6, 0.95), false, 3.0)
	elif b._mode == "box" and not _hold.is_empty():
		_box_view.draw_arc(_hold[0], 46.0, 0, TAU, 40, Color(0.5, 1.0, 0.6, 0.95), 5.0, true)

# ---------------------------------------------------------------- windows over the game

func _over_open() -> bool:
	return _over != null

func _window(title: String, color := Style.TEXT) -> VBoxContainer:
	close()
	_over = ColorRect.new()
	_over.color = Color(0.06, 0.02, 0.01, 0.62)
	_over.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(_over)
	var c := CenterContainer.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_over.add_child(c)
	var p := PanelContainer.new()
	var st := Style.panel(0.96)
	st.set_content_margin_all(26)
	p.add_theme_stylebox_override("panel", st)
	c.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	p.add_child(v)
	var t := Style.label(title, 40, color, Style.head())
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	return v

func close() -> void:
	if _over != null:
		_over.queue_free()
		_over = null

static func big(key: String, icon: String, cb: Callable, primary := false, w := 420.0) -> Btn:
	var x := Btn.make(TranslationServer.translate(key), Style.icon(icon) if icon != "" else null, Vector2(w, 80), cb)
	x.wide = true
	x.font_size = 28
	x.primary = primary
	return x

func pause(on: bool) -> void:
	if b.sim.winner >= 0:
		return
	if b.net:                                              # stops for everybody
		Net.pause(on)
		b.paused = on
	else:
		b.paused = on
	if not on:
		close()
		return
	b.autosave()
	_pause_window(tr("pause"))

func net_paused(who_: String) -> void:
	_pause_window(tr("pause") if who_ == "" else tr("net_paused") % who_)

func _pause_window(title: String) -> void:
	var v := _window(title)
	v.add_child(big("continue", "play", pause.bind(false), true))
	v.add_child(big("help", "help", help))
	if b.story != null: v.add_child(big("story_again", "deselect", func() -> void: b.finished.emit()))
	v.add_child(big("settings", "gear", func() -> void: SettingsBox.fill(_window(tr("settings")), pause.bind(true))))
	v.add_child(big("to_menu", "exit", func() -> void: b.quit.emit()))

func help() -> void:
	if not b.net: b.paused = true
	var v := _window(tr("help"))
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 26)
	g.add_theme_constant_override("v_separation", 5)
	v.add_child(g)
	var kind := "touch" if App.touch else "mouse"
	for i in range(1, 9):
		g.add_child(Style.label(tr("help_%s_%d_a" % [kind, i]), 21, Style.ORANGE))
		g.add_child(Style.label(tr("help_%s_%d_b" % [kind, i]), 21))
	var l := Style.label(tr("help_goal_" + str(b.view.me().faction)), 20, Style.DIM)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 820
	v.add_child(l)
	var x := big("got_it", "check", func() -> void:
		App.seen_help = true
		App.save_settings()
		if b.net and not b.paused: close()
		else: pause(false), true)
	x.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(x)

func result(won: bool) -> void:
	b.select([], false)
	_build_open = false
	coach.off()
	if won and App.coach:                                 # has learned it
		App.coach = false
		App.save_settings()
	refresh()
	await get_tree().create_timer(1.6).timeout
	var v := _window(tr("winner_is") % who(b.sim.winner) if b.watch or b.out else (tr("victory") if won else tr("defeat")), Style.GREEN if won or b.watch else Style.RED)
	if b.story != null and not won:
		var l := Style.label(tr(b.story.why), 24)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
	var p := b.view.me()
	for r: Array in [["stat_time", "%d:%02d" % [int(b.sim.time) / 60, int(b.sim.time) % 60]], ["stat_mined", str(int(p.mined))], ["stat_made", str(p.get("made", 0))], ["stat_killed", str(p.killed)], ["stat_lost", str(p.lost)]]:
		var h := HBoxContainer.new()
		var a := Style.label(tr(r[0]), 25, Style.DIM)
		a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(a)
		h.add_child(Style.label(r[1], 25))
		v.add_child(h)
	if b.story != null and won:
		v.add_child(big("story_next", "play", func() -> void: b.passed.emit(), true))
		return
	v.add_child(big("net_to_room" if b.net else "again", "play", func() -> void: b.finished.emit(), true))
	v.add_child(big("to_menu", "exit", func() -> void: b.quit.emit()))

## Lost while the others still fight: may watch or leave.
func beaten() -> void:
	coach.off()
	refresh()
	await get_tree().create_timer(1.2).timeout
	if b.sim.winner >= 0:
		return
	var v := _window(tr("defeat"), Style.RED)
	v.add_child(big("watch_on", "army", func() -> void:
		close()
		_watching(), true))
	v.add_child(big("to_menu", "exit", func() -> void: b.quit.emit()))

func _watching() -> void:
	coach.off()
	refresh()
	if b.net:
		return
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", int(B * 0.08))
	root.add_child(h)
	for k in [1, 2, 4, 8]:
		var x := Btn.make("×%d" % k, null, Vector2(B, B * 0.8), func() -> void:
			b.speed = k
			for c: Btn in h.get_children():
				c.on = c.text == "×%d" % k
				c.queue_redraw())
		x.font_size = int(F * 1.2)
		x.on = k == int(b.speed)
		h.add_child(x)
	h.position = root.size - Vector2(maxf(_safe().y + B * 0.12, _edge()), _edge()) - h.get_combined_minimum_size()

func _watch_text() -> void:
	var t := ""
	for i in 3:
		var p: Dictionary = b.sim.players[i]
		if p.faction == "": continue
		var army := 0
		var bld := 0
		for e: Ent in b.sim.ents.values():
			if e.owner == i:
				if not e.is_unit: bld += 1
				elif not e.worker(): army += 1
		t += tr("watch_line") % [who(i), army, bld, p.killed] + "\n" if p.alive else tr("watch_out") % who(i) + "\n"
	_sides.text = t
