class_name SettingsBox
## Rows of the settings, used by the menu and by the pause.

static func fill(v: VBoxContainer, done: Callable) -> void:
	var g := GridContainer.new()                          # two columns: seven rows do not fit the height of a phone
	g.columns = 2
	g.add_theme_constant_override("h_separation", 28)
	g.add_theme_constant_override("v_separation", 12)
	v.add_child(g)
	_row(g, "set_lang", ["Русский", "English"], 0 if App.lang == "ru" else 1, func(i: int) -> void: App.lang = ["ru", "en"][i])
	_row(g, "set_sfx", ["0", "25", "50", "75", "100"], roundi(App.vol_sfx * 4), func(i: int) -> void: App.vol_sfx = i / 4.0)
	_row(g, "set_voice", ["0", "25", "50", "75", "100"], roundi(App.vol_voice * 4), func(i: int) -> void: App.vol_voice = i / 4.0)
	_row(g, "set_music", ["0", "25", "50", "75", "100"], roundi(App.vol_music * 4), func(i: int) -> void: App.vol_music = i / 4.0)
	_row(g, "set_amb", ["0", "25", "50", "75", "100"], roundi(App.vol_amb * 4), func(i: int) -> void: App.vol_amb = i / 4.0)
	_row(g, "set_quality", ["q_low", "q_mid", "q_high"], App.quality, func(i: int) -> void: App.quality = i)
	_row(g, "set_coach", ["on", "off"], 0 if App.coach else 1, func(i: int) -> void: App.coach = i == 0)
	v.add_child(Style.label(TranslationServer.translate("set_note"), 17, Style.DIM))
	var x := Hud.big("done", "check", func() -> void:
		App.save_settings()
		done.call(), true)
	x.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(x)

static func _row(v: Container, key: String, names: Array, now: int, cb: Callable) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	var l := Style.label(TranslationServer.translate(key), 24)
	l.custom_minimum_size.x = 140
	h.add_child(l)
	var all: Array[Btn] = []
	for i in names.size():
		var x := Btn.make(TranslationServer.translate(names[i]), null, Vector2(400.0 / names.size() - 8, 72), func() -> void:
			cb.call(i)
			App.apply()
			for j in all.size():
				all[j].on = j == i
				all[j].queue_redraw()
			Sfx.play("select", 0.6))
		x.font_size = 20
		x.on = i == now
		all.append(x)
		h.add_child(x)
	v.add_child(h)
