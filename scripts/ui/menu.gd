class_name Menu extends Control
## First screen: play with a bot, continue, settings, exit.

signal play(faction: String, level: String)
signal go_on

var _page: Control
var _faction := "corp"
var _level := "normal"

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_faction = App.last.faction
	_level = App.last.level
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
	first()

func _new_page() -> VBoxContainer:
	if _page != null:
		_page.queue_free()
	_page = MarginContainer.new()
	_page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for m in ["left", "right"]:
		_page.add_theme_constant_override("margin_" + m, 70)
	for m in ["top", "bottom"]:
		_page.add_theme_constant_override("margin_" + m, 34)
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
	var v := _new_page()
	_title(v, 96)
	var gap := Control.new()
	gap.custom_minimum_size.y = 18
	v.add_child(gap)
	var saved := App.has_match()
	if saved:
		v.add_child(_left(Hud.big("continue", "play", func() -> void: go_on.emit(), true)))
	v.add_child(_left(Hud.big("play_bot", "army" if saved else "play", choose, not saved)))
	v.add_child(_left(Hud.big("settings", "gear", settings)))
	if not OS.has_feature("web"):
		v.add_child(_left(Hud.big("exit", "exit", func() -> void: get_tree().quit())))
	v.add_child(Style.label(tr("version") % ProjectSettings.get_setting("application/config/version"), 17, Style.DIM))

func _left(b: Btn) -> Btn:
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

func choose() -> void:
	var v := _new_page()
	v.add_child(Style.label(tr("choose_side"), 34, Style.TEXT, Style.head()))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 18)
	v.add_child(h)
	for f: String in ["corp", "col"]:
		h.add_child(_side(f))
	v.add_child(Style.label(tr("choose_level"), 26, Style.TEXT, Style.head()))
	var l := HBoxContainer.new()
	l.add_theme_constant_override("separation", 12)
	v.add_child(l)
	for k: String in ["easy", "normal", "hard"]:
		var b := Btn.make(tr("lvl_" + k), null, Vector2(272, 82), func() -> void: _level = k; choose())
		b.wide = true
		b.font_size = 24
		b.sub = tr("lvl_%s_note" % k)
		b.on = _level == k
		l.add_child(b)
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 12)
	v.add_child(r)
	r.add_child(Hud.big("back", "cross", first, false, 230))
	r.add_child(Hud.big("start", "play", func() -> void:
		App.last = {"faction": _faction, "level": _level}
		App.save_settings()
		play.emit(_faction, _level), true, 440))

func _side(f: String) -> Control:
	var b := Btn.make("", null, Vector2(520, 270), func() -> void: _faction = f; choose())
	b.on = _faction == f
	var pic := HBoxContainer.new()
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.position = Vector2(12, 8)
	for t: String in (["corp_hq", "corp_robot", "corp_exo", "corp_worker"] if f == "corp" else ["col_hq", "col_militia", "col_sniper", "col_buggy"]):
		var i := TextureRect.new()
		i.texture = load("res://assets/ui/icons/%s.png" % t)
		i.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		i.custom_minimum_size = Vector2(120, 120)
		i.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pic.add_child(i)
	b.add_child(pic)
	var n := Style.label(tr("fac_" + f), 30, Style.TEXT, Style.head())
	n.position = Vector2(20, 128)
	b.add_child(n)
	var d := Style.label(tr("fac_%s_note" % f), 19, Style.TEXT)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.position = Vector2(20, 168)
	d.size = Vector2(480, 90)
	b.add_child(d)
	return b
