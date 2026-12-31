extends Film
## Scenes of campaign 3, "The Union".

const RED := Color(1.0, 0.22, 0.16)

func _works(c: Vector2) -> void:
	B("corp", "assembly", c)
	B("corp", "hangar", c + Vector2(9, -2))
	B("corp", "depot", c + Vector2(-8, 1))
	B("corp", "solar", c + Vector2(-7, -5))

func f_11a() -> void:
	var c := Vector2(97, 40)
	shot(["m11_a1", "m11_a2"], [c + Vector2(1, 5), 1.4, 34, 7, 12, 38], [c + Vector2(1, 5), 1.3, 16, 6, 7.5, 38], ["dusk", -14, 140], func() -> void:
		_title.text = tr("camp_3")
		_works(c)
		U("corp", "robot", c + Vector2(1, 5.2), 75)
		for k in 6: U("corp", "robot", c + Vector2(-6 + k * 2.6, 0.8 + 1.0), 90)
		friends("corp"))
	shot(["m11_a3", "m11_a4"], [c, 9.0, 14, 5, 42, 40], [c, 9.0, -2, 5, 31, 40], ["dark", -10, 160], func() -> void:
		holo("prime", c, 2.0, 15.0, RED)
		for k in 24: U("corp", "robot", c + Vector2(-11 + k % 12 * 2, 9 + k / 12 * 2.2), 270))
	shot(["m11_a5"], [Vector2(32, 90), 1.4, 40, 10, 15, 38], [Vector2(32, 90), 1.2, 22, 8, 10, 38], ["dark", -14, 140], func() -> void:
		var q := Vector2(32, 90)
		for k in 4: U("corp", "robot", q + Vector2.from_angle(TAU * k / 4.0 + 0.5) * 2.0, rad_to_deg(TAU * k / 4.0 + 0.5) + 180)
		S("corp_depot", q + Vector2(-5, -5)))
	shot(["m11_a6"], [c, 9.0, -2, 5, 24, 40], [c, 9.4, -6, 5, 19, 40], ["dark", -10, 160], func() -> void: holo("prime", c, 2.0, 15.0, RED))

func f_11z() -> void:
	var c := Vector2(97, 40)
	var all := func() -> void:
		B("corp", "turret", c + Vector2(-7, 0))
		B("corp", "turret", c + Vector2(7, 0))
		U("corp", "robot", c + Vector2(0, 5.4), 90)
		for k in 19: U("corp", "robot", c + Vector2(-8 + (k % 7) * 2.6 + (k / 7) * 0.7, 2.6 - (k / 7) * 2.3), 90)
		friends("corp")
	shot(["m11_z1"], [c + Vector2(0, 3), 2.0, 30, 14, 24, 40], [c + Vector2(0, 4), 1.4, 12, 9, 15, 40], ["dusk", -8, 150], all)
	shot(["m11_z2"], [c + Vector2(0, 5), 1.4, 8, 6, 10, 38], [c + Vector2(0, 5.4), 1.5, -4, 5, 6.5, 38], ["ad", -8, 160], all)

func f_12a() -> void:
	var c := Vector2(96, 34)
	shot(["m12_a1", "m12_a2", "m12_a3"], [c, 7.0, 34, 8, 44, 40], [c, 6.0, 12, 7, 30, 40], ["dark", -12, 150], func() -> void:
		_works(c)
		holo("prime", c + Vector2(0, -2), 5.0, 11.0, RED)
		march(block("corp", "robot", c + Vector2(-14, 8), 16, 8, Vector2(2.2, 2.4), 0), Vector2(26, 0))
		friends("corp"), {"tick": func(_t: float, dt: float) -> void:
			smoke(c + Vector2(9, -2), dt, Color(0.08, 0.07, 0.08, 0.5), 1.6)
			smoke(c + Vector2(-8, 1), dt, Color(0.08, 0.07, 0.08, 0.5), 1.3)})
	shot(["m12_a4"], [c + Vector2(0, 5.5), 1.4, -20, 7, 12, 38], [c + Vector2(0, 5.5), 1.3, -6, 6, 8, 38], ["dusk", -14, 150], func() -> void:
		_works(c)
		for k in 5: U("corp", "robot", c + Vector2(-4 + k * 2, 5.4 + absf(k - 2) * 0.5), 90)
		friends("corp"))
	shot(["m12_a5"], [Vector2(70, 56), 2.0, 40, 16, 30, 40], [Vector2(70, 56), 2.0, 22, 13, 22, 40], ["dust", -18, 140], func() -> void:
		B("corp", "assembly", Vector2(70, 53))
		B("corp", "turret", Vector2(75, 56))
		for k in 5: U("corp", "robot", Vector2(66 + k * 2, 59), 90))

func f_12z() -> void:
	var c := Vector2(96, 34)
	shot(["m12_z1"], [c, 7.0, 10, 5, 34, 40], [c, 7.0, 0, 5, 27, 40], ["dark", -10, 150], func() -> void:
		_works(c)
		holo("prime", c + Vector2(0, -2), 5.0, 11.0, RED)
		friends("corp"))
	shot(["m12_z2", "m12_z3"], [c + Vector2(0, 6), 1.0, 24, 10, 13, 38], [c + Vector2(0, 6), 1.0, 10, 8, 9, 38], ["ad", -9, 160], func() -> void:
		_works(c)
		for k in 7: U("corp", "robot", c + Vector2(0, 6) + Vector2.from_angle(TAU * k / 7.0 + 0.2) * 3.0, rad_to_deg(TAU * k / 7.0 + 0.2) + 180)
		friends("corp"))

func f_13a() -> void:
	var h := Vector2(46, 122)
	shot(["m13_a1", "m13_a2"], [h, 1.2, 36, 8, 12, 38], [h, 1.2, 18, 7, 8.5, 38], ["dusk", -12, 140], func() -> void:
		B("col", "hq", h + Vector2(-6, -7))
		U("corp", "robot", h + Vector2(-1.8, 0), 0)
		U("col", "sniper", h + Vector2(1.0, 0.2), 180)
		U("col", "worker", h + Vector2(2.4, 1.0), 190)
		friends("col"))
	var g := Vector2(96, 96)
	shot(["m13_a3"], [g, 1.8, 30, 13, 25, 40], [g + Vector2(0, 5), 1.6, 12, 9, 17, 40], ["dark", -12, 140], func() -> void:
		var o := []
		for k in 4: o.append(U("ally", "apc", g + Vector2(0, 4 - k * 5.0), 90))
		for k in 8: o.append(U("corp", "robot", g + Vector2(-2.6 + (k % 2) * 5.2, 5 - (k / 2) * 4.6), 90))
		friends("corp")
		march(o, Vector2(0, 16)))
	shot(["m13_a4", "m13_a5"], [Vector2(96, 116), 1.4, 160, 12, 18, 40], [Vector2(96, 116), 1.2, 176, 9, 12, 40], ["dusk", -12, 30], func() -> void:
		var q := Vector2(96, 116)
		U("col", "sniper", q + Vector2(-1.5, 0), 0)
		U("corp", "robot", q + Vector2(1.3, 0.1), 180)
		for k in 6: U("col", "miner" if k % 2 else "militia", q + Vector2(-5 + k * 2, 3.2), 270)
		friends("col"))

func f_13z() -> void:
	var h := Vector2(46, 122)
	shot(["m13_z1", "m13_z2", "m13_z3"], [h, 1.6, 40, 13, 20, 40], [h, 1.2, 14, 8, 11, 38], ["dusk", -10, 140], func() -> void:
		B("col", "hq", h + Vector2(-6, -7))
		U("col", "sniper", h + Vector2(-1.2, 0.4), 30)
		U("col", "worker", h + Vector2(-2.6, 1.0), 20)
		U("corp", "robot", h + Vector2(1.6, 0.6), 170)
		for k in 14: U("corp", "robot", h + Vector2(4.4 + (k % 5) * 2.2, -2.0 + (k / 5) * 2.4), 180)
		friends("col"))

func f_14a() -> void:
	var w := Vector2(96, 98)
	shot(["m14_a1"], [w, 6.0, 26, 5, 32, 42], [w, 7.0, 8, 5, 24, 42], ["dark", -10, 150], func() -> void:
		S("corp_dish", w, 3.2, 30)
		holo("prime", w + Vector2(9, 0), 3.0, 8.0, RED)
		for k in 10: U("corp", "robot", w + Vector2(-9 + k * 2, 8), 270))
	shot(["m14_a2", "m14_a3"], [w + Vector2(0, 6), 1.6, 40, 10, 17, 40], [w + Vector2(1, 7), 1.4, 24, 8, 11, 40], ["dark", -10, 150], func() -> void:
		S("corp_dish", w, 3.2, 30)
		U("corp", "robot", w + Vector2(3.5, 8), 215)
		march([U("corp", "robot", w + Vector2(-3, 7), 0)], Vector2(12, 1.2))
		friends("corp"))
	shot(["m14_a4", "m14_a5"], [Vector2(148, 122), 1.4, -24, 9, 15, 38], [Vector2(148, 122), 1.2, -8, 7, 9.5, 38], ["ad", -10, 170], func() -> void:
		var q := Vector2(148, 122)
		U("col", "worker", q + Vector2(0, 1.2), 90)
		for k in 7: U("col", "militia" if k % 3 else "sniper", q + Vector2(-5.4 + k * 1.8, -0.8 - absf(k - 3) * 0.3), 90)
		for k in 4: U("corp", "exo", q + Vector2(-5 + k * 3.3, -4), 90)
		friends("col"))

func f_14z() -> void:
	var w := Vector2(96, 98)
	shot(["m14_z1"], [w + Vector2(0, 6), 1.4, 30, 8, 12, 38], [w + Vector2(0, 6), 1.4, 14, 7, 8, 38], ["ad", -9, 160], func() -> void:
		U("corp", "robot", w + Vector2(-1.6, 6), 0)
		U("corp", "robot", w + Vector2(1.6, 6.1), 180)
		for k in 6: U("corp", "robot", w + Vector2(-6 + k * 2.4, 2), 90)
		friends("corp"), {"tick": func(_t: float, dt: float) -> void: smoke(w + Vector2(5, -3), dt)})
	shot(["m14_z2", "m14_z3"], [Vector2(96, 50), 8.0, 14, 5, 36, 40], [Vector2(96, 50), 8.0, 0, 5, 28, 40], ["dark", -10, 150], func() -> void: holo("prime", Vector2(96, 50), 2.0, 13.0, RED))

func f_15a() -> void:
	var c := Vector2(66, 64)
	shot(["m15_a1", "m15_a2"], [c, 2.0, 40, 10, 24, 40], [c, 2.6, 16, 7, 15, 40], ["ice", -12, 150], func() -> void:
		B("corp", "server", c + Vector2(0, -3))
		holo("prime", c + Vector2(0, -3), 3.4, 5.0, RED)
		U("corp", "robot", c + Vector2(-1, 5), 270)
		for k in 9: U("corp", "robot", c + Vector2(-8 + k * 2, 8), 270))
	shot(["m15_a3", "m15_a4"], [c + Vector2(4, 0), 3.4, -30, 6, 17, 40], [c + Vector2(4, 0), 3.2, -14, 6, 13, 40], ["ice", -12, 150], func() -> void:
		B("corp", "server", c + Vector2(0, -3))
		holo("prime", c + Vector2(4.5, 0), 0.6, 5.0, RED)
		for k in 4: U("corp", "mech", c + Vector2(-10 + k * 6, -5), 90)
		friends("corp"))
	shot(["m15_a5"], [Vector2(96, 47), 1.3, 30, 8, 11, 38], [Vector2(96, 47), 1.3, 14, 7, 8, 38], ["ad", -10, 160], func() -> void:
		U("corp", "robot", Vector2(94.8, 47), 0)
		holo("vance", Vector2(97.6, 47.2), 0.1, 2.5)
		for k in 6: U("corp", "robot", Vector2(89 + k * 2.6, 43), 90)
		friends("corp"))
	shot(["m15_a6"], [Vector2(48, 114), 2.0, 60, 22, 36, 42], [Vector2(48, 114), 2.0, 40, 15, 24, 42], ["ice", -9, 130], func() -> void:
		B("corp", "server", Vector2(48, 114))
		for k in 3: B("corp", "turret", Vector2(42 + k * 6, 120))
		for k in 6: U("corp", "robot", Vector2(42 + k * 2.4, 123), 90)
		U("corp", "mech", Vector2(48, 126), 90))

func f_15z() -> void:
	var c := Vector2(96, 46)
	shot(["m15_z1", "m15_z2"], [c, 1.6, 30, 8, 13, 38], [c, 1.6, 12, 7, 9, 38], ["dark", -12, 150], func() -> void:
		holo("prime", c + Vector2(1.4, 0), 0.1, 2.4, RED)
		U("corp", "robot", c + Vector2(-1.8, 0.4), 0)
		for k in 8: U("corp", "robot", c + Vector2(-9 + k * 2.5, -4), 90)
		friends("corp"))
	shot(["m15_z3", "m15_z4"], [c, 1.5, 24, 8, 11, 38], [c, 1.4, 8, 7, 8, 38], ["ice", -14, 150], func() -> void:
		S("corp_server", c + Vector2(2.2, -1.2), 0.62, 0)
		holo("prime", c + Vector2(2.2, 0.8), 0.9, 1.5, Color(0.5, 0.85, 1.0))
		U("col", "worker", c + Vector2(-0.8, 0.6), 20)
		U("corp", "robot", c + Vector2(-3.0, 0.2), 20)
		friends("corp"))
	var r := Vector2(97, 45)
	shot(["m15_z5"], [r, 1.4, 205, 7, 11, 40], [r, 2.2, 190, 6, 20, 42], ["ad", -6, 20], func() -> void:
		U("corp", "robot", r, 268)
		U("col", "worker", r + Vector2(3.0, 0.4), 268)
		friends("corp"), {"min": 9.0})
