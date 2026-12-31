class_name Bust extends TextureRect
## A talking head: a bust in its own small world, drawn into a picture. The lips go with the voice.

var hero := ""
var talking := false
var _vp: SubViewport
var _mesh: MeshInstance3D
var _mat: ShaderMaterial
var _t := 0.0
var _mouth := Vector2.ZERO
var _loud := 0.0
static var _noise: FastNoiseLite

func setup(px: int) -> Bust:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.transparent_bg = true
	_vp.size = Vector2i.ONE * px
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	App.set_msaa(_vp)
	add_child(_vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.6, 0.78)
	env.ambient_light_energy = 0.5
	var we := WorldEnvironment.new()
	we.environment = env
	_vp.add_child(we)
	for l: Array in [[Vector3(-28, -38, 0), Color(1.0, 0.92, 0.82), 1.5], [Vector3(-12, 150, 0), Color(1.0, 0.5, 0.22), 1.6]]:      # the lamp, and Mars from behind
		var d := DirectionalLight3D.new()
		d.rotation_degrees = l[0]
		d.light_color = l[1]
		d.light_energy = l[2]
		_vp.add_child(d)
	var cam := Camera3D.new()
	cam.fov = 24.0
	_vp.add_child(cam)
	cam.look_at_from_position(Vector3(0.0, 0.62, 2.05), Vector3(0, 0.555, 0))
	_mesh = MeshInstance3D.new()
	_vp.add_child(_mesh)
	texture = _vp.get_texture()
	return self

static func dress(m: MeshInstance3D, hero_: String, shader: String) -> ShaderMaterial:
	m.mesh = Terrain.model_mesh("heroes/" + hero_)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/%s.gdshader" % shader)
	mat.set_shader_parameter("tex", Terrain.model_tex(m.mesh))
	m.material_override = mat
	return mat

func show_hero(h: String) -> void:
	if h == hero: return
	hero = h
	_mat = dress(_mesh, h, "hero")
	_mat.set_shader_parameter("bright", {"iris": 0.9, "vance": 0.95}.get(h, 1.1))

## The mouth of a line at the moment t: x how wide open, y from "oo" to "ee". Taken from the sound itself (tools/story/mouth.py).
static func lips(id: String, t: float) -> Vector2:
	var m := Story.mouth(id)
	var k := t * 30.0
	var i := int(k)
	if t < 0.0 or i * 2 + 3 >= m.length(): return Vector2.ZERO
	var at := func(j: int) -> Vector2: return Vector2(_sign(m.unicode_at(j * 2)), _sign(m.unicode_at(j * 2 + 1)) * 2.0 - 1.0)
	return at.call(i).lerp(at.call(i + 1), k - i)

static func _sign(c: int) -> float: return (c - 48 if c < 58 else c - 87) / 35.0

## at: seconds since the beginning of the line.
func say(id: String, at: float) -> void:
	_mouth = lips(id, at)

func _process(dt: float) -> void:
	if not is_visible_in_tree():
		_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	if _mat == null: return
	if _noise == null:
		_noise = FastNoiseLite.new()
		_noise.frequency = 1.0
	_t += dt
	var k := 1.0 if talking else 0.35
	if not talking: _mouth = _mouth.lerp(Vector2.ZERO, 1.0 - exp(-dt * 14.0))
	_mat.set_shader_parameter("open", _mouth.x)
	_mat.set_shader_parameter("wide", _mouth.y)
	_loud = lerpf(_loud, _mouth.x, 1.0 - exp(-dt * 5.0))                # the head nods on loud words
	var calm := 0.4 if hero in ["iris", "prime"] else 1.0               # the machines hardly move
	_mesh.rotation = Vector3(_noise.get_noise_1d(_t * 0.9) * 0.11 * k * calm - _loud * 0.05 * calm, 0.10 + _noise.get_noise_1d(_t * 0.6 + 300.0) * 0.32 * k * calm, _noise.get_noise_1d(_t * 0.7 + 600.0) * 0.07 * k * calm)
	_mesh.position.y = sin(_t * 1.5) * 0.003
