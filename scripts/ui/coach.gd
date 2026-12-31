class_name Coach extends PanelContainer
## The next step for a person who plays the first time: what to do now, which button it is (it blinks), and a tap on the
## panel does it. It looks only at the state of the match, so it never gets out of step with the player.

const PLAN := {
	"corp": {"make": "corp_assembly", "energy": "corp_solar", "unit": "corp_robot", "first": 10, "next": 14, "go": "corp_exo"},
	"ally": {"make": "ally_barracks", "energy": "ally_reactor", "unit": "ally_infantry", "first": 20, "next": 26, "go": "ally_infantry"},
	"col": {"make": "col_den", "energy": "col_borehole", "unit": "col_militia", "far": "col_sniper", "first": 15, "next": 22, "go": "col_sniper"},
}
const WORKERS := 9

var b: Battle
var hud: Hud
var sent := false                       # the squad has already gone to the enemy
var _pic: TextureRect
var _title: Label
var _text: Label
var _target: Btn
var _do := Callable()
var _key := ""
var _ping := 0.0
var _down := false

func setup(battle: Battle, h: Hud) -> void:
	b = battle
	hud = h
	var st := Style.panel(0.92)
	st.border_color = Color(1.0, 0.72, 0.3)
	st.set_border_width_all(3)
	st.set_content_margin_all(int(hud.F * 0.5))
	add_theme_stylebox_override("panel", st)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", int(hud.F * 0.5))
	add_child(row)
	_pic = TextureRect.new()
	_pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_pic.custom_minimum_size = Vector2.ONE * hud.B * 0.8
	_pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_pic)
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 1)
	row.add_child(v)
	_title = Style.label("", int(hud.F * 1.02), Color(1.0, 0.8, 0.42), Style.head())
	_text = Style.label("", int(hud.F * 0.88))
	for l: Label in [_title, _text]:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(l)

func fit(w: float) -> void:
	for l: Label in [_title, _text]:
		l.custom_minimum_size.x = w - hud.B * 0.8 - hud.F * 1.6
	reset_size()

func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouse and ev.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if not (ev is InputEventScreenTouch or ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT):
		return
	accept_event()
	if ev.pressed:
		_down = true
	elif _down:                                              # works on release, a finger that slid away does nothing
		_down = false
		if Rect2(Vector2.ZERO, size).has_point(ev.position):
			Sfx.play("click", 0.5, 0.02)
			if _do.is_valid():
				_do.call()
				refresh()

func _show(key: String, pic: String, title: String, text: String, target: Btn = null, action := Callable()) -> void:
	visible = true
	_do = action
	if _target != target:
		if is_instance_valid(_target):
			_target.pulse = false
			_target.queue_redraw()
		_target = target
	if target != null:
		target.pulse = true
	if _key != key:
		_key = key
		_pic.texture = Hud.pic(pic)
	if _title.text != title or _text.text != text:
		_title.text = title
		_text.text = text
		reset_size()

func off() -> void:
	visible = false
	_do = Callable()
	if is_instance_valid(_target):
		_target.pulse = false
		_target.queue_redraw()
	_target = null

func frame(dt: float) -> void:
	if is_instance_valid(_target):
		_target.queue_redraw()
	_ping -= dt

## Called several times a second.
func refresh() -> void:
	if not App.coach or b.sim.winner >= 0 or b.story != null and b.story.n > 1:
		off()
		return
	var p := b.view.me()
	var plan: Dictionary = PLAN[p.faction]
	var maker: Ent = null
	var ready: Array[Ent] = []
	var power := 0
	var coming := false
	var squad: Array[int] = []
	var queued := 0
	var makers := 0
	var far := 0
	var home := Vector2(p.start[0], p.start[1])
	var hq: Ent = null
	var hands := 0                                       # workers, with the ordered ones
	var idle: Array[int] = []                            # far from home and nothing to do there
	for e in b.view.mine():
		if e.is_unit:
			if e.worker():
				hands += 1
			else:
				if e.pos.distance_to(home) > 32.0 or e.inside:
					sent = true                            # on the way or fighting: the next squad is gathered at home
					if e.ord == Ent.IDLE and e.foe == 0 and not e.inside: idle.append(e.id)
				else:
					squad.append(e.id)
					if e.type == plan.get("far", ""): far += 1
			continue
		if e.def.get("depot", false) and e.def.has("makes"):
			hands += e.queue.size()
			if e.state == Ent.READY: hq = e
		if e.def.has("makes") and e.def.makes.has(plan.unit):
			queued += e.queue.size()
			far += e.queue.count(plan.get("far", ""))
			makers += 1
			if maker == null or e.state == Ent.READY: maker = e
			if e.state == Ent.READY: ready.append(e)
		if e.type == plan.energy:
			power += 1
			if e.state != Ent.READY: coming = true
	if hq == null:
		off()
		return
	var need: int = plan.next if sent else plan.first
	var unit: String = plan.unit
	if plan.has("far") and squad.size() + queued >= 6 and far * 3 < squad.size() + queued and b.view.can_afford(plan.far) == "":
		unit = plan.far                                    # snipers reach farther than turrets
	if maker == null:
		_build(plan.make, tr("coach_make") % tr(plan.make), tr("coach_make_why"))
	elif power == 0:
		_build(plan.energy, tr("coach_energy") % tr(plan.energy), tr("coach_energy_why_" + str(p.faction)))
	elif hands < 5 and _hire(hq, hands):
		pass
	elif p.iron > 220 and p.ice < 60 and int(Defs.units[plan.unit].ice) > 0 and _to_ice(hq):
		pass
	elif idle.size() >= 4 and b.enemy_guess().size() > 0:
		_attack(idle + squad, true)
	elif ready.is_empty() and hands < WORKERS and _hire(hq, hands):
		pass
	elif ready.is_empty():
		_show("wait", maker.type, tr("coach_wait") % [tr(maker.type), int(maxf(World.progress(maker), 0.0) * 100)], tr("coach_wait_why"), null, func() -> void: b.go_to(maker.pos))
	elif p.used + int(Defs.units[plan.unit].energy) > p.cap and not coming and p.cap < Defs.rules.energy_max:
		_build(plan.energy, tr("coach_more_energy"), tr("coach_more_energy_why") % [p.used, p.cap, tr(plan.energy)])
	elif makers < 3 and p.iron > (260 if sent or plan.first < 12 else 100) + int(Defs.buildings[plan.make].iron):
		_build(plan.make, tr("coach_second") % tr(plan.make), tr("coach_second_why"))
	elif squad.size() + queued < need:
		_train(ready, unit, squad.size() + queued, need)
	elif squad.size() < need and hands < WORKERS and _hire(hq, hands):
		pass
	elif squad.size() < need:
		_show("born", plan.unit, tr("coach_born") % [squad.size(), need], tr("coach_born_why"))
	else:
		_attack(squad)

func _build(type: String, title: String, why: String) -> void:
	if b.placing == type:
		_show("place" + type, type, tr("coach_place"), tr("coach_place_why_heat" if Defs.buildings[type].get("thermal", false) else "coach_place_why"), hud._place_ok, b.confirm_place)
		return
	var d: Dictionary = Defs.buildings[type]
	var p := b.view.me()
	if p.iron < d.iron or p.ice < d.ice:
		_show("save" + type, type, title, tr("coach_save") % [int(p.iron), int(d.iron)] if p.iron < d.iron else tr("coach_save_ice") % [int(p.ice), int(d.ice)])
		return
	var card := hud.card_of(type)
	_show("build" + type, type, title, why, card if card != null else hud._cmd.build, func() -> void:
		if hud._build_open: b.begin_place(type)
		else: hud.toggle_build())

func _train(ready: Array[Ent], unit: String, have: int, need: int) -> void:
	var d: Dictionary = Defs.units[unit]
	var p := b.view.me()
	var card := hud.card_of(unit)
	var title := tr("coach_train") % [have, need]
	var now := b.view.ent(b.sel[0]) if b.sel.size() == 1 else null
	if card != null and now != null and ready.any(func(e: Ent) -> bool: return e.queue.size() + 1 < now.queue.size()):
		_show("other", ready[0].type, title, tr("coach_other") % tr(ready[0].type), hud._cmd.train, b.select_maker)
	elif card != null and p.iron < d.iron:
		_show("poor", unit, title, tr("coach_save") % [int(p.iron), int(d.iron)])
	elif card != null and p.ice < d.ice:
		_show("poor", unit, title, tr("coach_save_ice") % [int(p.ice), int(d.ice)])
	elif card != null:
		_show("card", unit, title, tr("coach_card") % tr(unit), card, func() -> void: card.pressed.emit())
	else:
		_show("train", unit, title, tr("coach_train_why") % tr(ready[0].type), hud._cmd.train, b.select_maker)

## Iron lies about while there is no ice: some of the workers change the field. False: nobody to move or nowhere to go.
func _to_ice(hq: Ent) -> bool:
	var ice := -1
	for f in b.view.fields():
		if f.type == "ice" and f.pos.distance_to(hq.pos) < 13.0 and f.n < Defs.rules.mining.slots: ice = f.i
	var ids: Array[int] = []
	for e in b.view.mine():
		if e.is_unit and e.worker() and e.ord == Ent.MINE and e.rid >= 0 and b.sim.res[e.rid].type == "iron" and ids.size() < 3: ids.append(e.id)
	if ice < 0 or ids.is_empty():
		return false
	_show("ice", str(b.view.me().faction) + "_worker", tr("coach_ice"), tr("coach_ice_why"), null, func() -> void: b.order({"c": "mine", "ids": ids, "r": ice}))
	return true

## While something is being made: more workers. False: there is nothing to pay with yet.
func _hire(hq: Ent, hands: int) -> bool:
	var w := str(b.view.me().faction) + "_worker"
	if b.view.can_afford(w) != "":
		return false
	var title := tr("coach_hire") % [hands, WORKERS]
	var card := hud.card_of(w)
	if card != null:
		_show("hire", w, title, tr("coach_hire_card") % tr(w), card, func() -> void: card.pressed.emit())
	else:
		_show("base", hq.type, title, tr("coach_hire_base") % tr(hq.type), null, func() -> void:
			b.select([hq.id])
			b.go_to(hq.pos + Vector2(0, 3)))
	return true

func _attack(squad: Array[int], on := false) -> void:
	var at := b.enemy_guess()
	if _ping <= 0.0:
		_ping = 3.5
		for q in at: hud.minimap.ping(q, Color(1.0, 0.75, 0.2))
	var u := b.own_units().filter(func(e: Ent) -> bool: return not e.worker())
	var go := func() -> void:
		b.select(squad)
		b.amove = true
		if at.size() > 0:
			b.order({"c": "amove", "ids": squad, "x": at[0].x, "y": at[0].y}, at[0], Color(1, 0.35, 0.2))
			b.amove = false
			sent = true
	if on:
		_show("on", PLAN[b.view.me().faction].go, tr("coach_on"), tr("coach_on_why"), null, go)
	elif u.size() < 3:
		_show("go", PLAN[b.view.me().faction].go, tr("coach_go"), tr("coach_go_1"), hud._cmd.army, go)
	elif not b.amove:
		_show("go", PLAN[b.view.me().faction].go, tr("coach_go"), tr("coach_go_2"), hud._cmd.attack, go)
	else:
		_show("go", PLAN[b.view.me().faction].go, tr("coach_go"), tr("coach_go_3"), null, go)
