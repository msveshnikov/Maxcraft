extends Film
## Scenes of campaign 4, "Twenty Seconds".

func _dish_car(p: Vector2, face := 60.0) -> void:
	U("ally", "apc", p, face)
	S("corp_dish", p, 0.5, 40, 1.35)

func f_16a() -> void:
	var c := Vector2(97, 42)
	var dust := func(_t: float, dt: float) -> void:
		for k in 2: if randf() < dt * 14.0: b.world.puff(b.ground.at(Vector2(80 + randf() * 14, 34 + randf() * 20), 1.0 + randf() * 3.0), Vector3(9, 0.4, 1), 3.0, 1.6, 4.5, Color(0.7, 0.44, 0.3, 0.22), false)
	shot(["m16_a1", "m16_a2"], [c, 1.8, 36, 8, 15, 38], [c, 1.5, 18, 7, 9.5, 38], ["dust", -14, 150], func() -> void:
		_title.text = tr("camp_4")
		B("corp", "dish", c + Vector2(-3, -2))
		U("ally", "scientist", c + Vector2(0.4, 1.2), 160)
		friends("ally"), {"tick": dust})
	shot(["m16_a3", "m16_a4"], [c + Vector2(6, 2), 1.5, -20, 8, 12, 38], [c + Vector2(6, 2), 1.4, -4, 7, 9, 38], ["dust", -16, 150], func() -> void:
		B("ally", "hq", c + Vector2(4, -7))
		U("ally", "infantry", c + Vector2(5.0, 2), 0)
		U("ally", "scientist", c + Vector2(7.2, 2.2), 180))
	shot(["m16_a5"], [c, 9.0, 12, 5, 42, 40], [c, 9.0, -2, 5, 32, 40], ["ad", -8, 200], func() -> void: holo("vance", c, 2.0, 15.0))
	shot(["m16_a6"], [c + Vector2(4, 4), 1.4, 46, 10, 16, 38], [c + Vector2(6, 4), 1.4, 30, 8, 12, 38], ["dusk", -14, 140], func() -> void:
		B("ally", "hq", c + Vector2(0, -7))
		_dish_car(c + Vector2(4, 4), 30)
		U("ally", "scientist", c + Vector2(6.5, 5.6), 210)
		for k in 6: U("ally", "infantry", c + Vector2(-2 + (k % 3) * 1.5, 5.5 + (k / 3) * 1.5), 30)
		friends("ally"))

func f_16z() -> void:
	var c := Vector2(75, 146)
	shot(["m16_z1", "m16_z2"], [c, 0.8, 50, 14, 13, 38], [c, 0.6, 30, 10, 7.5, 38], ["dust", -12, 140], func() -> void:
		S("mars3", c, 1.0, 25, -0.9)
		U("ally", "scientist", c + Vector2(2.6, 1.2), 200)
		U("ally", "infantry", c + Vector2(-2.6, 2.0), 330)
		friends("ally"))
	shot(["m16_z3"], [c, 0.7, 26, 7, 7, 38], [c, 1.2, 6, 6, 13, 42], ["dusk", -7, 160], func() -> void:
		S("mars3", c, 1.0, 25, -0.7)
		U("ally", "scientist", c + Vector2(2.8, 0.6), 190)
		friends("ally"), {"min": 7.0})

func f_17a() -> void:
	var c := Vector2(69, 107)
	var dig := func() -> void:
		S("mars3", c, 1.0, 25, -1.9)
		for k in 7: U("col", "worker", c + Vector2.from_angle(TAU * k / 7.0) * 3.8, rad_to_deg(TAU * k / 7.0) + 180)
		U("col", "sniper", c + Vector2(5.4, 3.4), 200)
		U("ally", "scientist", c + Vector2(4.0, 4.6), 230)
		friends("col")
	shot(["m17_a1", "m17_a2", "m17_a3"], [c + Vector2(1, 1), 1.2, 44, 17, 18, 38], [c + Vector2(1, 1), 1.0, 22, 11, 12, 38], ["ice", -14, 150], dig)
	shot(["m17_a4"], [c, 8.0, 12, 5, 38, 40], [c, 8.0, 0, 5, 30, 40], ["ice", -12, 170], func() -> void:
		dig.call()
		holo("vance", c + Vector2(0, -6), 2.0, 13.0))
	var g := Vector2(84, 62)
	shot(["m17_a5"], [g, 1.8, 40, 12, 22, 40], [g, 1.6, 20, 9, 15, 40], ["ice", -10, 140], func() -> void:
		march(block("ally", "infantry", g, 15, 5, Vector2(1.7, 1.7), 100) + block("ally", "tank", g + Vector2(0, -8), 2, 2, Vector2(5, 4), 100), Vector2(-1, 7)))

func f_17z() -> void:
	var c := Vector2(69, 107)
	shot(["m17_z1", "m17_z2"], [c, 1.2, 40, 9, 12, 38], [c, 1.1, 20, 7, 8, 38], ["ad", -9, 160], func() -> void:
		S("mars3", c, 1.0, 25)
		U("ally", "scientist", c + Vector2(2.9, 1.6), 205)
		U("col", "sniper", c + Vector2(-3.4, 1.4), 340)
		for k in 5: U("col", "worker", c + Vector2(-4 + k * 2, -4), 90)
		friends("col"))
	shot(["m17_z3"], [c, 1.2, -24, 8, 14, 38], [c, 1.0, -12, 7, 10, 38], ["dust", -14, 150], func() -> void:
		U("col", "worker", c + Vector2(0.6, 1.4), 100)
		U("col", "sniper", c + Vector2(-1.6, 1.0), 60)
		friends("col"), {"min": 3.0, "tick": func(_t: float, dt: float) -> void: smoke(c + Vector2(4, -3), dt, Color(0.75, 0.55, 0.45, 0.4), 1.8)})

func _hauler(p: Vector2, d: Vector2) -> void:
	var u := U("col", "harvester", p, rad_to_deg(d.angle()))
	var m := S("mars3", p, 0.62, 0, 1.75)
	march([u], d)
	now.car = [u, m]

func _ride(_t: float, _dt: float) -> void:
	var l: Variant = b.world.looks.get(now.car[0].id)
	if l == null: return
	now.car[1].position = b.ground.at(l.p, 1.75)
	now.car[1].rotation.y = PI / 2 - l.f

func f_18a() -> void:
	var c := Vector2(47, 82)
	shot(["m18_a1"], [c + Vector2(0, 2), 1.8, 44, 12, 22, 40], [c + Vector2(0, 6), 2.0, 26, 9, 15, 40], ["dusk", -13, 140], func() -> void:
		_hauler(c, Vector2(0, 14))
		march([U("corp", "robot", c + Vector2(-3.4, 2), 90), U("corp", "robot", c + Vector2(3.4, 2), 90), U("corp", "robot", c + Vector2(-3.4, -3), 90), U("corp", "robot", c + Vector2(3.4, -3), 90)], Vector2(0, 14))
		friends("corp"), {"tick": _ride})
	shot(["m18_a2"], [c, 8.0, 12, 5, 40, 40], [c, 8.0, 0, 5, 30, 40], ["ad", -8, 200], func() -> void: holo("vance", c, 2.0, 14.0))
	var h := Vector2(97, 43)
	shot(["m18_a3", "m18_a4", "m18_a5"], [h, 1.3, 38, 9, 14, 38], [h, 1.2, 16, 7, 9.5, 38], ["dusk", -13, 140], func() -> void:
		U("ally", "scientist", h + Vector2(-1.6, 0.4), 20)
		U("col", "sniper", h + Vector2(0.8, 0.2), 180)
		U("col", "worker", h + Vector2(2.6, 1.2), 170)
		U("col", "buggy", h + Vector2(4.6, -1.6), 150)
		U("col", "buggy", h + Vector2(-4.6, -2.4), 40)
		friends("col"))

func f_18z() -> void:
	var h := Vector2(97, 43)
	shot(["m18_z1", "m18_z2"], [h, 1.8, 36, 9, 15, 38], [h, 1.7, 16, 7, 10.5, 38], ["dusk", -10, 150], func() -> void:
		U("col", "harvester", h + Vector2(-1, -2.5), 60)
		S("mars3", h + Vector2(-1, -2.5), 0.62, 20, 1.75)
		U("ally", "scientist", h + Vector2(1.6, 1.6), 200)
		U("col", "worker", h + Vector2(-2.4, 2.2), 60)
		U("col", "buggy", h + Vector2(6, -1), 190)
		friends("col"))
	shot(["m18_z3", "m18_z4"], [h, 7.0, 10, 5, 32, 40], [h, 7.0, -2, 5, 25, 40], ["dark", -10, 160], func() -> void: holo("iris", h, 2.0, 11.0, Color(0.6, 0.85, 1.0)))

func f_19a() -> void:
	var c := Vector2(96, 95)
	shot(["m19_a1"], [c, 4.0, 40, 8, 34, 42], [c, 3.4, 18, 7, 22, 42], ["dark", -10, 150], func() -> void: S("corp_dish", c, 3.0, 30))
	var g := Vector2(151, 122)
	shot(["m19_a2"], [g, 1.7, 40, 10, 18, 40], [g, 1.5, 22, 8, 12, 40], ["dusk", -18, 60], func() -> void:
		block("ally", "infantry", g + Vector2(0, -3), 12, 6, Vector2(1.7, 1.7), 90)
		U("ally", "infantry", g + Vector2(0, 1.4), 90)
		block("ally", "tank", g + Vector2(0, -9), 2, 2, Vector2(6, 4), 90))
	var n := Vector2(42, 122)
	shot(["m19_a3"], [n, 1.5, -30, 9, 15, 40], [n, 1.3, -12, 7, 10, 40], ["dusk", -18, 30], func() -> void:
		U("col", "worker", n + Vector2(-0.6, 1.2), 90)
		U("col", "sniper", n + Vector2(1.6, 0.8), 110)
		for k in 9: U("col", "militia", n + Vector2(-6 + k * 1.5, -1.8 - (k % 2)), 90))
	var h := Vector2(97, 43)
	shot(["m19_a4", "m19_a5"], [h, 1.2, 30, 8, 12, 38], [h, 1.2, 10, 7, 8, 38], ["dark", -13, 150], func() -> void:
		S("mars3", h + Vector2(-0.6, -1.8), 0.9, 25)
		U("ally", "scientist", h + Vector2(-2.6, 1.6), 10)
		holo("iris", h + Vector2(2.6, 0.6), 0.1, 2.2, Color(0.6, 0.85, 1.0))
		friends("ally"))

func f_19z() -> void:
	var c := Vector2(96, 95)
	shot(["m19_z1", "m19_z2"], [c, 3.0, 24, 6, 22, 40], [c, 3.4, 4, 5, 15, 40], ["dark", -9, 150], func() -> void:
		S("corp_dish", c, 3.0, 30)
		U("ally", "scientist", c + Vector2(1.6, 4.6), 250)
		friends("ally"), {"tick": func(_t: float, dt: float) -> void: smoke(c + Vector2(-16, -9), dt)})

func f_20a() -> void:
	var c := Vector2(96, 96)
	shot(["m20_a1"], [c, 1.6, 40, 14, 22, 40], [c, 1.3, 18, 9, 13, 40], ["dusk", -11, 150], func() -> void:
		S("mars3", c, 1.0, 25)
		U("ally", "scientist", c + Vector2(2.8, 1.6), 205)
		block("ally", "tank", c + Vector2(-1, -9), 3, 3, Vector2(5.5, 4), 90)
		friends("ally"))
	shot(["m20_a2"], [c + Vector2(4, 4), 1.5, -30, 8, 12, 38], [c + Vector2(4, 4), 1.4, -14, 7, 8.5, 38], ["dusk", -11, 170], func() -> void:
		U("ally", "infantry", c + Vector2(4, 4), 90)
		block("ally", "tank", c + Vector2(4, -1), 2, 2, Vector2(5, 4), 90)
		friends("ally"))
	shot(["m20_a3", "m20_a4"], [c, 1.3, 12, 8, 12, 38], [c + Vector2(0.6, 0), 1.2, -8, 6, 7.5, 38], ["dusk", -9, 160], func() -> void:
		S("mars3", c, 1.0, 25)
		U("ally", "scientist", c + Vector2(2.9, 1.2), 205)
		friends("ally"))

func f_20z() -> void:
	var c := Vector2(96, 96)
	var near := func(who: Array) -> void:
		S("mars3", c, 1.0, 25)
		for w: Array in who: U(w[0], w[1], c + Vector2(w[2], w[3]), w[4])
		friends("ally")
	var ring := func() -> void:
		for k in 30:
			var a := TAU * k / 30.0
			var f: String = ["ally", "col", "corp"][k / 10]
			U(f, {"ally": "infantry", "col": "militia", "corp": "robot"}[f], c + Vector2.from_angle(a) * (13.5 + (k % 2) * 1.6), rad_to_deg(a) + 180)
		friends("ally")
	shot(["m20_z1"], [c, 1.4, 30, 10, 13, 38], [c, 1.3, 12, 7, 9, 38], ["dark", -10, 150], func() -> void:
		near.call([["ally", "scientist", 2.8, 1.4, 205]])
		ring.call())
	shot(["m20_z2"], [c, 2.0, 40, 40, 38, 42], [c, 2.0, 10, 26, 30, 42], ["dusk", -10, 150], func() -> void:
		S("mars3", c, 1.0, 25)
		U("ally", "scientist", c + Vector2(2.8, 1.4), 205)
		ring.call(), {"min": 6.0})
	shot(["m20_z3", "m20_z4"], [c + Vector2(4, 0), 2.6, 206, 5, 15, 44], [c + Vector2(4, -4), 4.4, 186, 4, 24, 46], ["ad", -5, 12], func() -> void:
		S("mars3", c, 1.0, 25)
		U("ally", "scientist", c + Vector2(3.2, 1.4), 268)
		U("col", "sniper", c + Vector2(5.0, 1.6), 268)
		friends("ally"), {"min": 12.0})
	shot(["m20_z5", "m20_z6"], [c, 2.0, 200, 8, 26, 42], [c, 5.0, 178, 14, 56, 42], ["ad", -5, 12], func() -> void:
		S("mars3", c, 1.0, 25)
		U("ally", "scientist", c + Vector2(3.2, 1.4), 268)
		U("ally", "infantry", c + Vector2(-3.4, 1.6), 268)
		ring.call(), {"min": 9.0})
