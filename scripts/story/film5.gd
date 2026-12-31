extends Film
## Scenes of campaign 5, "Independence", and its three endings.

const COLD := Color(0.62, 0.52, 0.34)                 # inspector Lindt: the light of an office

func _post(p: Vector2) -> void:
	S("tax", p, 1.0, 20)

func f_21a() -> void:
	var c := Vector2(96, 72)
	shot(["m21_a1"], [c, 9.0, 16, 5, 44, 40], [c, 9.0, 0, 5, 33, 40], ["day", -26, 190], func() -> void:
		_title.text = tr("camp_5")
		holo("lindt", c, 2.0, 15.0, COLD)
		for k in 16: U("corp", "robot", c + Vector2(-15 + k * 2, 9), 270))
	var h := Vector2(97, 43)
	shot(["m21_a2", "m21_a3"], [h, 1.4, 34, 8, 13, 38], [h, 1.3, 16, 7, 9, 38], ["day", -24, 140], func() -> void:
		_post(h + Vector2(2.4, -1.6))
		U("col", "worker", h + Vector2(-1.4, 1.0), 330)
		holo("lindt", h + Vector2(2.2, 1.2), 0.1, 2.2, COLD)
		friends("col"))
	shot(["m21_a4", "m21_a5"], [h, 1.4, -34, 9, 15, 38], [h, 1.4, -12, 7, 10, 38], ["dusk", -13, 160], func() -> void:
		_post(h + Vector2(-2.6, -2.0))
		U("ally", "infantry", h + Vector2(1.0, 0.8), 100)
		for k in 7: U("ally", "worker" if k % 2 else "infantry", h + Vector2(-0.4 + k * 1.3, -2.6), 180)
		friends("ally"))

func f_21z() -> void:
	var c := Vector2(96, 72)
	shot(["m21_z1"], [c, 9.0, 10, 5, 38, 40], [c, 9.0, -4, 5, 28, 40], ["dark", -10, 170], func() -> void: holo("lindt", c, 2.0, 15.0, COLD))
	var h := Vector2(97, 43)
	shot(["m21_z2"], [h, 1.5, 30, 8, 13, 38], [h, 1.4, 10, 6, 8, 38], ["dusk", -9, 160], func() -> void:
		U("ally", "infantry", h + Vector2(0, 0.6), 90)
		block("ally", "tank", h + Vector2(0, -5), 2, 2, Vector2(6, 4), 90)
		friends("ally"), {"min": 5.0, "tick": func(_t: float, dt: float) -> void: smoke(h + Vector2(8, -9), dt)})

func f_22a() -> void:
	var v := Vector2(70, 118)
	shot(["m22_a1"], [v, 2.0, 40, 16, 28, 40], [v, 1.6, 18, 11, 19, 40], ["dusk", -10, 150], func() -> void:
		_village(v)
		for k in 9: U("corp", "robot", v + Vector2(-9 + k * 2.2, 10.5), 270, 30.0)
		for k in 5: U("col", "militia", v + Vector2(-3 + k * 1.6, 5.4), 90, 30.0)
		for k in 6: at(0.8 + k * 1.1, func() -> void: bang(v + Vector2(-6 + (k * 5) % 13, 1 + k % 3 * 2), 1.1)), {"tick": func(_t: float, dt: float) -> void: smoke(v + Vector2(-5, 3), dt)})
	shot(["m22_a2"], [Vector2(96, 96), 9.0, 12, 5, 38, 40], [Vector2(96, 96), 9.0, 0, 5, 30, 40], ["dark", -10, 170], func() -> void: holo("lindt", Vector2(96, 96), 2.0, 15.0, COLD))
	var r := Vector2(130, 100)
	shot(["m22_a3"], [r, 1.6, 34, 8, 15, 38], [r, 1.5, 18, 7, 10, 38], ["dark", -12, 150], func() -> void:
		S("corp_assembly", r + Vector2(0, -5))
		U("corp", "robot", r + Vector2(0, 1.4), 90)
		for k in 5: U("corp", "robot", r + Vector2(-6 + k * 3, -1.4), 90)
		friends("corp")
		for k in 5: at(0.5 + k * 1.1, func() -> void: bang(r + Vector2(-8 + (k * 7) % 17, -6 + k % 2 * 3), 1.4)))
	var h := Vector2(42, 121)
	shot(["m22_a4", "m22_a5", "m22_a6"], [h, 1.4, 40, 9, 15, 38], [h, 1.2, 16, 7, 9, 38], ["dusk", -10, 150], func() -> void:
		U("col", "sniper", h + Vector2(-0.8, 1.0), 20)
		U("col", "worker", h + Vector2(1.2, 1.2), 180)
		for k in 6: U("col", "militia", h + Vector2(-5 + k * 2, -2.0), 60)
		U("col", "buggy", h + Vector2(5.0, 0.4), 30)
		friends("col"))

func _council(c: Vector2) -> void:
	S("col_mine", c + Vector2(0, -6))
	U("ally", "infantry", c + Vector2(-2.2, 0.0), 10)
	U("col", "sniper", c + Vector2(2.2, 0.0), 170)
	U("col", "worker", c + Vector2(3.6, 1.2), 185)
	U("corp", "robot", c + Vector2(-3.8, 1.0), 0)
	holo("iris", c + Vector2(0, -1.2), 0.1, 2.0, Color(0.6, 0.85, 1.0))
	friends("col")

func f_22z() -> void:
	var c := Vector2(96, 47)
	shot(["m22_z1", "m22_z2"], [c, 1.4, 34, 11, 14, 38], [c, 1.3, 12, 8, 10, 38], ["dusk", -10, 150], func() -> void: _council(c))
	shot(["m22_z3", "m22_z4"], [c + Vector2(1.5, 0), 1.3, -20, 7, 10, 38], [c + Vector2(1.5, 0), 1.3, -6, 6, 8, 38], ["dusk", -8, 160], func() -> void: _council(c))

func f_23a() -> void:
	var l := Vector2(66, 64)
	shot(["m23_a1"], [l, 4.0, 44, 9, 30, 42], [l, 4.0, 22, 7, 20, 42], ["ice", -12, 150], func() -> void:
		S("corp_beacon", l, 1.4)
		for k in 6: U("corp", "robot", l + Vector2(-5 + k * 2, 6), 90)
		for k in 3: at(1.0 + k * 1.6, func() -> void: s._emit("land", {"id": 0, "pos": l + Vector2(-9 + k * 9, 9), "owner": P.corp, "size": 4, "troops": true})))
	shot(["m23_a2"], [l, 9.0, 10, 5, 38, 40], [l, 9.0, -2, 5, 29, 40], ["ice", -12, 170], func() -> void: holo("lindt", l, 2.0, 14.0, COLD))
	var c := Vector2(96, 47)
	shot(["m23_a3", "m23_a4", "m23_a5"], [c, 1.5, 36, 9, 16, 38], [c, 1.4, 14, 7, 10, 38], ["ice", -14, 150], func() -> void:
		B("corp", "hq", c + Vector2(0, -8))
		U("corp", "robot", c + Vector2(-1.8, 1.0), 0)
		holo("iris", c + Vector2(1.4, 0.6), 0.1, 2.3, Color(0.6, 0.85, 1.0))
		for k in 8: U("corp", "robot", c + Vector2(-8 + k * 2.3, -2.6), 90)
		friends("corp"))

func f_23z() -> void:
	var l := Vector2(66, 64)
	shot(["m23_z1"], [l, 2.4, 34, 8, 22, 40], [l, 2.4, 16, 7, 16, 40], ["dark", -10, 150], func() -> void:
		var x := B("corp", "beacon", l)
		at(1.2, func() -> void:
			bang(l, 2.4)
			s._set_solid(x, false)
			s.ents.erase(x.id)), {"min": 5.0, "tick": func(t_: float, dt: float) -> void: if t_ > 1.2: smoke(l, dt, Color(0.06, 0.05, 0.06, 0.5), 1.6)})
	var g := Vector2(96, 72)
	shot(["m23_z2", "m23_z3"], [g, 2.6, 40, 12, 30, 40], [g + Vector2(0, 4), 2.0, 20, 9, 20, 40], ["dark", -10, 150], func() -> void:
		march(block("corp", "robot", g, 30, 6, Vector2(2.4, -2.6), 90) + [U("corp", "mech", g + Vector2(-10, 1), 90), U("corp", "mech", g + Vector2(10, 1), 90)], Vector2(0, 14)))

func f_24a() -> void:
	var c := Vector2(96, 114)
	shot(["m24_a1"], [Vector2(96, 118), 1.6, 160, 16, 28, 40], [Vector2(96, 112), 1.4, 176, 11, 19, 40], ["dusk", -13, 60], func() -> void: march(_crowd(Vector2(96, 113), 48, 4, 270), Vector2(0, -22)))
	shot(["m24_a2", "m24_a3", "m24_a4"], [c, 1.6, 34, 10, 16, 38], [c, 1.3, 12, 8, 10, 38], ["dusk", -10, 150], func() -> void:
		B("ally", "bunker", c + Vector2(-6, -3))
		B("ally", "bunker", c + Vector2(6, -3))
		U("ally", "infantry", c + Vector2(-1.0, 1.0), 10)
		U("col", "sniper", c + Vector2(1.2, 1.2), 185)
		for k in 6: U("ally", "infantry", c + Vector2(-3.4 + k * 1.4, -3.4), 90)
		friends("ally"))
	shot(["m24_a5"], [c, 9.0, 8, 5, 38, 40], [c, 9.0, -4, 5, 28, 40], ["dark", -10, 170], func() -> void: holo("lindt", c, 2.0, 14.0, COLD))

func f_24z() -> void:
	var c := Vector2(96, 62)
	shot(["m24_z1", "m24_z2", "m24_z3", "m24_z4"], [c, 1.8, 36, 11, 18, 38], [c, 1.2, 8, 7, 8.5, 38], ["dusk", -8, 160], func() -> void:
		B("ally", "bunker", c + Vector2(-5, -4)).hp = 200.0
		U("ally", "infantry", c + Vector2(-1.0, 1.0), 10)
		U("col", "sniper", c + Vector2(1.1, 1.2), 185)
		for k in 4: U("ally", "infantry", c + Vector2(3.5 + k * 1.5, -2.2), 100)
		for k in 3: U("corp", "robot", c + Vector2(-9 + k * 2.2, 0), 60)
		friends("ally"), {"min": 9.0, "tick": func(_t: float, dt: float) -> void:
			smoke(c + Vector2(-5, -4), dt)
			smoke(c + Vector2(9, -8), dt)})

func _fort(c: Vector2) -> void:
	B("corp", "hq", c)
	for p: Vector2 in [Vector2(0, -16), Vector2(-15, 10), Vector2(15, 10)]: B("corp", "reactor", c + p)
	for k in 8: U("corp", "robot", c + Vector2(-8 + k * 2.2, 9), 90)
	U("corp", "mech", c + Vector2(-6, 12), 90)
	U("corp", "mech", c + Vector2(6, 12), 90)
	var m := MeshInstance3D.new()
	var q := SphereMesh.new()
	q.radius = 5.6
	q.height = 11.2
	m.mesh = q
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/dome.gdshader")
	m.material_override = mat
	m.position = b.ground.at(c)
	b.world.add_child(m)
	_things.append(m)

func f_25a() -> void:
	var c := Vector2(96, 96)
	shot(["m25_a1"], [c, 4.0, 40, 11, 50, 42], [c, 3.6, 16, 8, 30, 42], ["dark", -12, 150], func() -> void: _fort(c))
	shot(["m25_a2"], [c, 11.0, 14, 5, 44, 40], [c, 11.0, 2, 5, 34, 40], ["dark", -12, 150], func() -> void:
		_fort(c)
		holo("lindt", c + Vector2(0, 2), 5.6, 13.0, COLD))
	var h := Vector2(97, 43)
	shot(["m25_a3", "m25_a4"], [h, 1.4, 34, 9, 14, 38], [h, 1.3, 12, 7, 9, 38], ["dusk", -10, 150], func() -> void:
		U("col", "sniper", h + Vector2(-1.2, 0.8), 0)
		U("ally", "infantry", h + Vector2(1.2, 0.9), 180)
		for k in 9: U(["col", "ally", "corp"][k % 3], ["militia", "infantry", "robot"][k % 3], h + Vector2(-8 + k * 2, -2.8), 90)
		friends("col"))
	shot(["m25_a5"], [h, 7.5, 8, 5, 34, 40], [h, 7.5, -6, 5, 28, 40], ["ad", -7, 190], func() -> void:
		holo("iris", h, 2.6, 10.0, Color(0.16, 0.38, 0.75))
		for k in 24: U(["col", "ally", "corp"][k % 3], ["militia", "infantry", "robot"][k % 3], h + Vector2(-11 + (k % 12) * 2, 7 + k / 12 * 2.0), 270)
		friends("col"), {"choice": true})

## The common end: the inspector takes off her gloves, and Mars calls the Earth.
func _tail(c: Vector2, who: Array) -> void:
	shot(["m25_z1", "m25_z2", "m25_z3"], [c, 1.4, 28, 8, 12, 38], [c, 1.3, 8, 7, 8, 38], ["ad", -8, 160], func() -> void:
		U("ally", "scientist", c + Vector2(-1.3, 0.8), 10)
		U("col", "sniper", c + Vector2(1.1, 0.9), 185)
		S("tax", c + Vector2(-4.4, -2.6), 0.9, 30)
		for k in 7: U(["col", "ally", "corp"][k % 3], ["worker", "infantry", "robot"][k % 3], c + Vector2(-2 + k * 1.7, -3.6), 90)
		friends("col"))
	shot(["m25_z4"], [c, 2.0, 200, 8, 20, 42], [c, 9.0, 178, 12, 60, 44], ["ad", -5, 10], func() -> void:
		U(who[0], who[1], c, 268)
		for k in 45:
			var f: String = ["col", "ally", "corp"][k % 3]
			U(f, {"ally": "infantry", "col": "worker", "corp": "robot"}[f], c + Vector2(-14 + (k % 15) * 2.0, 2.6 + (k / 15) * 2.0), 268)
		friends("col"), {"min": 14.0})

func f_25col() -> void:
	var h := Vector2(97, 43)
	shot(["m25_x1", "m25_x2"], [h, 1.8, 36, 11, 20, 40], [h, 1.4, 14, 8, 11, 38], ["dusk", -9, 155], func() -> void:
		B("col", "hq", h + Vector2(0, -9))
		U("col", "sniper", h + Vector2(0, 0.8), 90)
		U("col", "worker", h + Vector2(2.0, 1.4), 150)
		for k in 14: U(["col", "ally", "corp"][k % 3], ["militia", "infantry", "robot"][k % 3], h + Vector2(-7 + (k % 7) * 2.2, 5.0 + (k / 7) * 1.9), 270)
		friends("col"))
	shot(["m25_x3", "m25_x4"], [h, 1.3, 10, 7, 9, 38], [h + Vector2(0.8, 0), 1.3, -6, 6, 6.5, 38], ["dusk", -9, 155], func() -> void:
		B("col", "hq", h + Vector2(0, -9))
		U("col", "sniper", h + Vector2(-0.4, 0.8), 10)
		U("col", "worker", h + Vector2(1.7, 1.0), 170)
		friends("col"), {"min": 6.0})
	_tail(h, ["col", "sniper"])

func f_25ally() -> void:
	var c := Vector2(97, 46)
	shot(["m25_y1"], [c, 2.0, 36, 15, 30, 40], [c, 1.6, 16, 10, 18, 40], ["day", -24, 150], func() -> void:
		B("ally", "hq", c + Vector2(0, -8))
		U("ally", "infantry", c + Vector2(0, 0.6), 90)
		block("ally", "infantry", c + Vector2(-9, 1), 9, 3, Vector2(1.6, 1.6), 90)
		block("corp", "robot", c + Vector2(9, 1), 6, 3, Vector2(2.2, 2.2), 90)
		block("col", "militia", c + Vector2(0, 6), 10, 5, Vector2(1.8, 1.8), 270)
		friends("ally"))
	shot(["m25_y2", "m25_y3", "m25_y4", "m25_y5"], [c, 1.4, 22, 8, 11, 38], [c, 1.3, 2, 6, 7, 38], ["dusk", -9, 155], func() -> void:
		B("ally", "hq", c + Vector2(0, -8))
		U("ally", "infantry", c + Vector2(-0.9, 0.8), 40)
		U("col", "sniper", c + Vector2(1.2, 0.9), 180)
		friends("ally"))
	_tail(c, ["ally", "infantry"])

func f_25corp() -> void:
	var c := Vector2(96, 96)
	var all := func() -> void:
		holo("iris", c + Vector2(0, -1), 3.4, 8.0, Color(0.16, 0.38, 0.75))
		for k in 30: U(["col", "ally", "corp"][k % 3], ["militia", "infantry", "robot"][k % 3], c + Vector2(-14 + (k % 15) * 2, 8 + k / 15 * 2.0), 270)
		friends("corp")
	shot(["m25_w1", "m25_w2"], [c, 7.6, 26, 7, 34, 40], [c, 7.2, 8, 6, 25, 40], ["dusk", -9, 160], all)
	shot(["m25_w3", "m25_w4", "m25_w5"], [c, 7.2, 6, 5, 22, 40], [c, 7.4, -8, 5, 17, 40], ["ad", -7, 190], all)
	_tail(Vector2(97, 43), ["corp", "robot"])
