class_name Terrain extends Node3D
## The ground, the rocks, ore, ice and warm points of a map, all from assets/levels/<map>.json.

const CHUNK := 24

var N := 0
var heights := PackedFloat32Array()
var mats: Array[ShaderMaterial] = []             # everything that is darkened by the fog
var fog_a: ImageTexture
var fog_b: ImageTexture
var fog_known: ImageTexture
var fog_k := 1.0
var _now: Image
var fields: Array[Node3D] = []
var style := {}                                  # own tiles and colours of a map that is not red

static func _v3(a: Array) -> Vector3: return Vector3(a[0], a[1], a[2])

static func model_mesh(name: String) -> Mesh:
	var path := "res://assets/models/%s.glb" % name
	if not ResourceLoader.exists(path):
		return null
	var n: Node = (load(path) as PackedScene).instantiate()
	var m: MeshInstance3D = n if n is MeshInstance3D else n.find_children("*", "MeshInstance3D", true, false)[0]
	var mesh := m.mesh
	n.free()
	return mesh

static func model_tex(mesh: Mesh) -> Texture2D:
	var m := mesh.surface_get_material(0) as BaseMaterial3D
	return m.albedo_texture if m != null else null

func setup(map: Dictionary, sim: Sim) -> void:
	N = int(map.size)
	style = map.get("look", {})
	heights.resize(map.heights.size())
	for i in heights.size():
		heights[i] = map.heights[i] * 0.01
	_now = Image.create(N, N, false, Image.FORMAT_L8)
	fog_a = ImageTexture.create_from_image(_now)
	fog_b = ImageTexture.create_from_image(_now)
	fog_known = ImageTexture.create_from_image(_now)
	_ground(map)
	_props(map)
	_fields(sim)
	_vents(map)

func h(p: Vector2) -> float:
	var x := clampf(p.x, 0.0, N - 0.001)
	var y := clampf(p.y, 0.0, N - 0.001)
	var i := int(x)
	var j := int(y)
	var fx := x - i
	var fy := y - j
	var w := N + 1
	return lerpf(lerpf(heights[j * w + i], heights[j * w + i + 1], fx), lerpf(heights[(j + 1) * w + i], heights[(j + 1) * w + i + 1], fx), fy)

func at(p: Vector2, up := 0.0) -> Vector3:
	return Vector3(p.x, h(p) + up, p.y)

func fog_mat(m: ShaderMaterial) -> ShaderMaterial:
	m.set_shader_parameter("fog_a", fog_a)
	m.set_shader_parameter("fog_b", fog_b)
	m.set_shader_parameter("fog_known", fog_known)
	m.set_shader_parameter("size", float(N))
	mats.append(m)
	return m

func _ground(map: Dictionary) -> void:
	var mat := fog_mat(ShaderMaterial.new())
	mat.shader = load("res://shaders/ground.gdshader")
	mat.set_shader_parameter("splat", load("res://assets/textures/%s_splat.png" % map.name))
	mat.set_shader_parameter("tint", load("res://assets/textures/%s_tint.jpg" % map.name))
	for t in ["soil", "sand", "clay", "basalt", "frost", "cliff"]:
		var own_ := "res://assets/textures/g_%s_%s.jpg" % [style.get("tiles", ""), t]
		mat.set_shader_parameter("t_" + t, load(own_ if ResourceLoader.exists(own_) else "res://assets/textures/g_%s.jpg" % t))
	for k in ["mood", "stone"]:
		if style.has(k):
			mat.set_shader_parameter(k, _v3(style[k]))
	if style.get("molten", false):
		mat.set_shader_parameter("molten", true)
		mat.set_shader_parameter("t_lava", load("res://assets/textures/g_%s_lava.jpg" % style.tiles))
	var w := N + 1
	for cy in range(0, N, CHUNK):
		for cx in range(0, N, CHUNK):
			var v := PackedVector3Array()
			var n := PackedVector3Array()
			var idx := PackedInt32Array()
			for y in range(cy, cy + CHUNK + 1):
				for x in range(cx, cx + CHUNK + 1):
					v.append(Vector3(x, heights[y * w + x], y))
					var l := heights[y * w + maxi(x - 1, 0)]
					var r := heights[y * w + mini(x + 1, N)]
					var u := heights[maxi(y - 1, 0) * w + x]
					var d := heights[mini(y + 1, N) * w + x]
					n.append(Vector3(l - r, 2.0, u - d).normalized())
			for y in CHUNK:
				for x in CHUNK:
					var a := y * (CHUNK + 1) + x
					idx.append_array([a, a + 1, a + CHUNK + 1, a + 1, a + CHUNK + 2, a + CHUNK + 1])
			var arr := []
			arr.resize(Mesh.ARRAY_MAX)
			arr[Mesh.ARRAY_VERTEX] = v
			arr[Mesh.ARRAY_NORMAL] = n
			arr[Mesh.ARRAY_INDEX] = idx
			var mesh := ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			mesh.surface_set_material(0, mat)
			var mi := MeshInstance3D.new()
			mi.mesh = mesh
			add_child(mi)

func thing(name: String, glow := 0.1, bright := 1.5) -> Array:
	var mesh := model_mesh(name)
	var tex: Texture2D = null
	if mesh == null:                                    # no model yet
		var b := SphereMesh.new()
		b.radius = 0.5
		b.height = 1.0
		mesh = b
	else:
		tex = model_tex(mesh)
	var mat := fog_mat(ShaderMaterial.new())
	mat.shader = load("res://shaders/building.gdshader")
	mat.set_shader_parameter("use_fog", true)
	mat.set_shader_parameter("glow", glow)
	mat.set_shader_parameter("bright", bright)
	if tex != null:
		mat.set_shader_parameter("tex", tex)
	return [mesh, mat]

## The own light and the brightness of the things that differ from the rest.
const THINGS := {
	"rock": {"glow": 0.03, "bright": 0.62, "earth": Vector3.ONE}, "volcano": {"earth": Vector3(0.36, 0.36, 0.40), "lava": 0.9}, "frost": {"bright": 0.62},
	"rocket": {"bright": 0.75}, "dome": {"bright": 0.75}, "lander": {"bright": 0.75}, "boulder": {"bright": 0.7}, "basalt": {"bright": 0.6},
}

## Stones, cliffs and wrecks: [x, y, scale, degrees, kind].
func _props(map: Dictionary) -> void:
	var parts := {}                                     # in parts, so that the camera draws only the near ones
	for p: Array in map.props:
		var kind: String = p[4]
		var k := "%s %d %d" % [kind, int(p[0]) / 32, int(p[1]) / 32]
		if not parts.has(k):
			parts[k] = []
		parts[k].append([Vector2(p[0], p[1]), p[2], deg_to_rad(p[3])])
	var kinds := {}
	for k: String in parts:
		var kind := k.get_slice(" ", 0)
		if not kinds.has(kind):
			kinds[kind] = thing("map_" + kind, THINGS.get(kind, {}).get("glow", 0.04), THINGS.get(kind, {}).get("bright", 0.9))
		var t: Array = kinds[kind]
		t[1].set_shader_parameter("earth", _v3(style.earth) if style.has("earth") and kind != "volcano" else THINGS.get(kind, {}).get("earth", Vector3(0.62, 0.49, 0.45)))
		t[1].set_shader_parameter("grey", style.get("grey", 0.0))
		t[1].set_shader_parameter("lava", THINGS.get(kind, {}).get("lava", 0.0))
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = t[0]
		mm.instance_count = parts[k].size()
		for i in mm.instance_count:
			var p: Array = parts[k][i]
			var s: float = p[1]
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, p[2]).scaled(Vector3(s, s * 0.85, s) if kind == "rock" else Vector3.ONE * s), at(p[0], -0.12 * s)))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = t[1]
		mi.set_meta("prop", true)
		add_child(mi)

func _fields(sim: Sim) -> void:
	var t := {"iron": thing("map_iron", 0.06, 0.95), "ice": thing("map_ice", 0.22, 0.85)}
	for i in sim.res.size():
		var r := sim.res[i]
		var mi := MeshInstance3D.new()
		mi.mesh = t[r.type][0]
		mi.material_override = t[r.type][1]
		mi.position = at(r.pos)
		mi.rotation.y = i * 2.1
		add_child(mi)
		fields.append(mi)

func _vents(map: Dictionary) -> void:
	var t := thing("map_rock", 0.05, 1.2)
	var glow := fog_mat(ShaderMaterial.new())
	glow.shader = load("res://shaders/vent.gdshader")
	var plane := PlaneMesh.new()
	plane.size = Vector2(3.4, 3.4)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = t[0]
	mm.instance_count = map.thermals.size() * 7
	if style.has("earth"):
		t[1].set_shader_parameter("earth", _v3(style.earth))
		t[1].set_shader_parameter("grey", style.get("grey", 0.0))
	var k := 0
	for q: Array in map.thermals:
		var p := Vector2(q[0], q[1])
		var g := MeshInstance3D.new()
		g.mesh = plane
		g.material_override = glow
		g.position = at(p, 0.09)
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(g)
		for i in 7:
			var o := p + Vector2.from_angle(TAU * i / 7.0 + k) * (1.35 + 0.15 * sin(i * 5.0))
			var s := 0.28 + 0.12 * sin(i * 3.7 + k)
			mm.set_instance_transform(k, Transform3D(Basis(Vector3.UP, i * 2.3).scaled(Vector3(s, s * 0.8, s)), at(o, -0.03)))
			k += 1
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = t[1]
	add_child(mi)

## Changes softly from the picture before to the new one.
func set_fog(now: Image, ever: Image) -> void:
	fog_a.update(_now)
	_now = now.duplicate()
	fog_b.update(_now)
	fog_known.update(ever)
	_k(0.0)

func tick(dt: float) -> void:
	if fog_k < 1.0:
		_k(minf(fog_k + dt / 0.3, 1.0))

func _k(v: float) -> void:
	fog_k = v
	for m in mats:
		m.set_shader_parameter("fog_k", v)
