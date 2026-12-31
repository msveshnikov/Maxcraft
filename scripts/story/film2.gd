extends Film
## Scenes of campaign 2, "The Last Flight".

const RED := Color(1.0, 0.28, 0.2)

func f_6a() -> void:
	var c := Vector2(104, 46)
	shot(["m6_a1"], [c, 9.0, 20, 5, 44, 40], [c, 9.0, 6, 5, 34, 40], ["ad", -8, 200], func() -> void:
		_title.text = tr("camp_2")
		holo("vance", c, 2.0, 15.0)
		_crowd(c + Vector2(0, 9), 40, 10, 270))
	shot(["m6_a2"], [c + Vector2(2, 5), 1.6, 30, 7, 13, 38], [c + Vector2(2, 5), 1.4, 18, 7, 9, 38], ["dusk", -16, 130], func() -> void:
		S("ship", c, 1.0, 20)
		U("ally", "scientist", c + Vector2(2, 5.4), 70))
	shot(["m6_a3"], [c, 2.0, -20, 4, 24, 42], [c, 7.0, 14, 5, 27, 42], ["dusk", -16, 130], func() -> void:
		S("ship", c, 1.0, 20)
		U("ally", "scientist", c + Vector2(2, 5.4), 70)
		B("ally", "depot", c + Vector2(-9, -3)), {"tick": func(_t: float, dt: float) -> void: smoke(c + Vector2(1.5, 0.5), dt, Color(0.85, 0.82, 0.8, 0.35), 0.7)})
	shot(["m6_a4"], [c + Vector2(-6, 6), 2.0, 60, 16, 26, 40], [c + Vector2(-14, 14), 2.0, 40, 24, 44, 40], ["dusk", -16, 130], func() -> void:
		S("ship", c, 1.0, 20)
		_queue(c, 70))
	shot(["m6_a5", "m6_a6"], [c + Vector2(1, 6), 1.2, 24, 8, 11, 38], [c + Vector2(1, 6), 1.2, 8, 8, 9, 38], ["dusk", -16, 130], func() -> void:
		S("ship", c, 1.0, 20)
		U("ally", "scientist", c + Vector2(0.0, 6.0), 0)
		U("ally", "infantry", c + Vector2(2.1, 6.2), 180)
		U("ally", "infantry", c + Vector2(6, 3.5), 60)
		_queue(c + Vector2(-2, 0), 30))

func f_6z() -> void:
	var c := Vector2(104, 46)
	shot(["m6_z1"], [c, 5.0, 40, 8, 26, 40], [c, 5.0, 24, 9, 22, 40], ["dusk", -14, 150], func() -> void:
		S("ship", c, 1.0, 20)
		U("ally", "scientist", c + Vector2(2, 5.4), 70)
		_queue(c, 36), {"tick": func(_t: float, dt: float) -> void: smoke(c + Vector2(-1.5, 0.5), dt, Color(0.85, 0.9, 1.0, 0.4), 0.9)})
	shot(["m6_z2"], [Vector2(100, 96), 3.0, 10, 24, 60, 40], [Vector2(100, 90), 3.0, -8, 16, 44, 40], ["dust", -18, 120], func() -> void:
		for k in 4: U("corp", "robot", Vector2(96 + k * 2.4, 92), 270)
		U("corp", "mech", Vector2(104, 95), 270))
	shot(["m6_z3", "m6_z4", "m6_z5"], [c + Vector2(-5, 9), 1.0, 10, 7, 10, 38], [c + Vector2(-5, 9), 1.0, -4, 7, 8, 38], ["dusk", -14, 150], func() -> void:
		S("ship", c, 1.0, 20)
		U("col", "sniper", c + Vector2(-6.1, 9), 0)
		U("ally", "scientist", c + Vector2(-4.0, 9.1), 180)
		U("col", "buggy", c + Vector2(-9.5, 7.6), 40)
		U("col", "worker", c + Vector2(-8.6, 9.6), 0)
		friends("col"))

func _tankers(p: Vector2, n: int, d: Vector2) -> void:
	var o := []
	for k in n: o.append(U("ally", "apc", p - d.normalized() * k * 4.2, rad_to_deg(d.angle())))
	march(o, d)

func f_7a() -> void:
	var g := Vector2(96, 96)
	shot(["m7_a1"], [g, 1.6, 30, 13, 26, 40], [g + Vector2(-1, 5), 1.4, 14, 9, 18, 40], ["dusk", -12, 140], func() -> void: _tankers(g + Vector2(0, -3), 6, Vector2(0, 16)))
	shot(["m7_a2"], [g + Vector2(0, 16), 8.0, 10, 5, 38, 40], [g + Vector2(0, 16), 8.0, -4, 5, 30, 40], ["dust", -18, 160], func() -> void:
		holo("vance", g + Vector2(0, 14), 2.0, 13.0)
		for k in 7: U("corp", "robot", g + Vector2(-6 + k * 2, 21), 90))
	var h := Vector2(46, 122)
	shot(["m7_a3", "m7_a4"], [h, 1.2, 40, 9, 13, 38], [h, 1.0, 24, 8, 9.5, 38], ["dusk", -14, 130], func() -> void:
		B("col", "hq", h + Vector2(-6, -7))
		U("ally", "scientist", h + Vector2(-1.3, 0), 20)
		U("col", "sniper", h + Vector2(1.2, 0.3), 180)
		U("col", "worker", h + Vector2(0.4, -1.6), 90)
		friends("col"))
	shot(["m7_a5"], [Vector2(105, 91), 1.6, 220, 12, 20, 40], [Vector2(104, 92), 1.4, 204, 10, 15, 40], ["dust", -16, 40], func() -> void:
		B("corp", "turret", Vector2(108, 89))
		for k in 5: U("corp", "robot", Vector2(101 + k * 1.8, 92 + k % 2), 90)
		U("corp", "exo", Vector2(104, 95), 90))

func f_7z() -> void:
	var c := Vector2(104, 46)
	shot(["m7_z1", "m7_z2"], [c, 6.0, 30, 5, 24, 42], [c, 5.0, 14, 5, 19, 42], ["dark", -14, 130], func() -> void:
		S("ship", c, 1.0, 20)
		for k in 3: U("ally", "apc", c + Vector2(-7, -3 + k * 3.4), 0)
		U("ally", "scientist", c + Vector2(1.6, 5.4), 0)
		U("col", "sniper", c + Vector2(3.4, 5.6), 180)
		friends("ally"))
	shot(["m7_z3"], [c + Vector2(3, 5), 1.2, 50, 8, 12, 38], [c + Vector2(2, 4), 1.4, 36, 7, 8, 38], ["dust", -8, 100], func() -> void:
		S("ship", c, 1.0, 20)
		U("col", "worker", c + Vector2(2.2, 4.8), 240)
		U("col", "sniper", c + Vector2(4.2, 5.6), 220))
	shot(["m7_z4"], [c, 9.0, 12, 5, 42, 40], [c, 9.0, 0, 5, 32, 40], ["ad", -7, 200], func() -> void:
		holo("vance", c, 2.0, 15.0)
		_crowd(c + Vector2(0, 10), 24, 8, 270))

func f_8a() -> void:
	var j := Vector2(150, 124)
	var term := func() -> void:
		B("corp", "hangar", j)
		B("corp", "solar", j + Vector2(8, 3))
		B("corp", "turret", j + Vector2(-5, 5))
		B("corp", "turret", j + Vector2(5, 6))
		for k in 5: U("corp", "robot", j + Vector2(-3 + k * 1.7, 7.5), 90)
	shot(["m8_a1"], [j, 7.0, 14, 6, 36, 40], [j, 7.0, 2, 6, 28, 40], ["dark", -12, 150], func() -> void:
		term.call()
		holo("vance", j + Vector2(0, 0), 4.6, 11.0))
	shot(["m8_a2", "m8_a3"], [j + Vector2(0, 9.6), 1.3, -30, 8, 11, 38], [j + Vector2(0, 9.6), 1.3, -14, 7, 8, 38], ["dark", -12, 150], func() -> void:
		term.call()
		U("ally", "scientist", j + Vector2(0.4, 9.9), 100)
		friends("corp"))
	shot(["m8_a4"], [j, 2.0, 50, 26, 44, 40], [j, 2.0, 30, 20, 30, 40], ["dark", -12, 150], func() -> void:
		term.call()
		U("corp", "mech", j + Vector2(-9, 8), 90))
	var h := Vector2(38, 62)
	shot(["m8_a5", "m8_a6"], [h, 1.2, 40, 9, 12, 38], [h, 1.0, 24, 8, 9, 38], ["dusk", -10, 140], func() -> void:
		U("col", "sniper", h + Vector2(-1.2, 0), 0)
		U("ally", "infantry", h + Vector2(1.1, 0.2), 180)
		for k in 3: U("col", "sniper", h + Vector2(-4.5 + k * 1.5, -2.4), 60)
		for k in 5: U("col", "militia", h + Vector2(-3 + k * 1.5, -4), 70)
		U("ally", "scientist", h + Vector2(3.4, -1.6), 160)
		friends("col"))

func f_8z() -> void:
	var h := Vector2(41, 120)
	var all := func() -> void:
		B("col", "tunnel", h + Vector2(-1, -5))
		U("ally", "scientist", h + Vector2(-0.9, 0), 0)
		U("col", "sniper", h + Vector2(1.2, 0.2), 180)
		U("col", "worker", h + Vector2(2.4, 1.4), 200)
		for k in 6: U("col", "militia", h + Vector2(-5 + k * 1.9, -2.8), 90)
		friends("col")
	shot(["m8_z1"], [h, 1.4, 50, 12, 18, 38], [h, 1.0, 34, 9, 11, 38], ["dusk", -9, 140], all)
	shot(["m8_z2", "m8_z3", "m8_z4"], [h, 1.0, 14, 7, 9, 38], [h, 1.0, 2, 7, 7.5, 38], ["dusk", -9, 140], all)

func f_9a() -> void:
	var c := Vector2(96, 47)
	shot(["m9_a1"], [c + Vector2(-16, 16), 2.0, 44, 26, 52, 42], [c + Vector2(-8, 8), 3.0, 30, 15, 36, 42], ["ice", -14, 140], func() -> void:
		S("ship", c, 1.0, 20)
		_queue(c, 80))
	shot(["m9_a2"], [c, 8.0, 10, 5, 34, 40], [c, 8.0, -2, 5, 27, 40], ["ice", -14, 160], func() -> void:
		S("ship", c + Vector2(-9, -4), 1.0, 20)
		holo("iris", c + Vector2(2, 0), 2.0, 12.0, Color(0.6, 0.85, 1.0))
		_crowd(c + Vector2(0, 9), 24, 8, 270))
	shot(["m9_a3", "m9_a4"], [c + Vector2(3, 5), 1.5, 26, 6, 11, 38], [c + Vector2(3, 5), 1.5, 14, 6, 9, 38], ["ice", -12, 150], func() -> void:
		S("ship", c, 1.0, 20)
		U("ally", "scientist", c + Vector2(4.2, 5.6), 170)
		holo("iris", c + Vector2(2.0, 5.2), 0.15, 2.3, Color(0.6, 0.85, 1.0))
		friends("corp"))
	var q := Vector2(62, 70)
	shot(["m9_a5"], [q, 1.6, 40, 14, 24, 40], [q, 1.4, 22, 10, 17, 40], ["ice", -10, 130], func() -> void:
		march(block("ally", "infantry", q, 12, 6, Vector2(1.6, 1.6), 330) + [U("ally", "apc", q + Vector2(-7, 3), 330)] + _crowd(q + Vector2(1, 5), 12, 6, 330), Vector2(12, -7)))
	shot(["m9_a6"], [c, 4.0, 30, 7, 26, 40], [c, 4.0, 14, 7, 20, 40], ["ice", -8, 150], func() -> void:
		S("ship", c, 1.0, 20)
		B("corp", "solar", c + Vector2(-8, 1))
		B("corp", "solar", c + Vector2(-8, 5))
		B("corp", "reactor", c + Vector2(9, 0)), {"tick": func(_t: float, dt: float) -> void: smoke(c, dt, Color(0.92, 0.92, 1.0, 0.4), 1.4)})

func f_9z() -> void:
	var c := Vector2(96, 47)
	shot(["m9_z1"], [c, 4.0, 30, 6, 22, 40], [c, 4.0, 16, 6, 18, 40], ["ice", -10, 150], func() -> void:
		S("ship", c, 1.0, 20)
		_queue(c, 24), {"tick": func(_t: float, dt: float) -> void: smoke(c, dt, Color(1.0, 0.85, 0.7, 0.45), 1.6)})
	shot(["m9_z2", "m9_z3"], [c + Vector2(2, 5), 1.6, 52, 5, 11, 40], [c + Vector2(2, 5), 2.4, 38, 4, 9, 46], ["dark", -10, 150], func() -> void:
		S("ship", c, 1.0, 20)
		U("ally", "infantry", c + Vector2(1.0, 5.6), 20)
		U("ally", "scientist", c + Vector2(3.1, 5.8), 200)
		friends("ally"))

func f_10a() -> void:
	var l := Vector2(61, 64)
	shot(["m10_a1"], [l, 5.0, 50, 6, 30, 42], [l, 4.0, 32, 7, 20, 42], ["dark", -12, 140], func() -> void:
		B("corp", "beacon", l)
		B("corp", "turret", l + Vector2(-4, 4))
		B("corp", "turret", l + Vector2(5, 3))
		for k in 5: U("corp", "robot", l + Vector2(-4 + k * 2, 6), 90))
	var c := Vector2(97, 40)
	shot(["m10_a2"], [c, 9.0, 12, 5, 40, 40], [c, 9.0, 0, 5, 31, 40], ["ad", -7, 200], func() -> void:
		holo("vance", c, 2.0, 14.0)
		_crowd(c + Vector2(0, 9), 24, 8, 270))
	shot(["m10_a3", "m10_a4", "m10_a5"], [c + Vector2(2, 6), 1.4, 30, 8, 13, 38], [c + Vector2(2, 6), 1.2, 12, 7, 9.5, 38], ["dusk", -13, 140], func() -> void:
		S("ship", c, 1.0, 20)
		U("ally", "infantry", c + Vector2(1.0, 6.3), 10)
		U("ally", "scientist", c + Vector2(3.0, 6.5), 190)
		block("ally", "tank", c + Vector2(11, 2), 2, 1, Vector2(4, 4.4), 60)
		friends("ally"), {"tick": func(_t: float, dt: float) -> void: smoke(c, dt, Color(1.0, 0.85, 0.7, 0.4), 1.2)})

func f_10z() -> void:
	var c := Vector2(97, 40)
	var g := c + Vector2(6, 12)
	var folk := func() -> void:
		U("col", "sniper", g + Vector2(-1.8, 0), 250)
		U("col", "worker", g + Vector2(-0.3, 0.3), 250)
		U("ally", "infantry", g + Vector2(1.2, 0.0), 250)
		U("ally", "scientist", g + Vector2(2.6, 0.4), 250)
		_crowd(g + Vector2(9, 3), 24, 6, 230)
		friends("col")
	shot(["m10_z1", "m10_z2", "m10_z3"], [g, 1.0, -14, 7, 10, 38], [g + Vector2(0.5, 0), 1.0, 6, 7, 8.5, 38], ["dusk", -16, 60], folk)
	shot(["m10_z4"], [g + Vector2(1.8, 0), 1.1, 26, 6, 9, 38], [g + Vector2(1.8, 0), 1.2, 16, 6, 7, 38], ["dusk", -16, 60], folk)
	var fly := {"x": null}
	shot(["m10_z5", "m10_z6"], [c, 4.0, 24, 3, 34, 42], [c, 19.0, 10, 2, 44, 42], ["dusk", -8, 160], func() -> void:
		fly.x = S("ship", c, 1.0, 20)
		_crowd(c + Vector2(2, 15), 30, 10, 270)
		Sfx.play("boom", 0.7), {"min": 8.0, "tick": func(t_: float, dt: float) -> void:
			var up := maxf(t_ - 1.4, 0.0)
			fly.x.position.y = b.ground.h(c) + up * up * 0.55
			shake = maxf(shake, 0.45 * clampf(1.4 - up * 0.12, 0.0, 1.0))
			jet(fly.x.position + Vector3(0, 0.3, 0), dt, 1.5)})
	shot(["m10_z7"], [c, 6.0, 40, 5, 26, 42], [c, 4.0, 24, 6, 20, 42], ["day", -30, 130], func() -> void:
		fly.x = S("ship", c, 1.0, 20)
		_crowd(c + Vector2(-7, 6), 10, 5, 300), {"tick": func(t_: float, dt: float) -> void:
			var up := maxf(4.0 - t_, 0.0)
			fly.x.position.y = b.ground.h(c) + up * up * 1.1
			if up > 0.0: jet(fly.x.position, dt, 1.2)
			elif t_ < 6.0: smoke(c, dt, Color(0.7, 0.5, 0.4, 0.5), 2.0)})
	shot(["m10_z8"], [c + Vector2(1, 7), 1.1, 18, 7, 10, 38], [c + Vector2(1, 7), 1.0, 4, 7, 8, 38], ["dusk", -10, 160], func() -> void:
		S("ship", c, 1.0, 20)
		U("col", "worker", c + Vector2(0.4, 7.2), 60)
		U("col", "sniper", c + Vector2(2.0, 7.4), 130)
		friends("col"), {"min": 5.5})
