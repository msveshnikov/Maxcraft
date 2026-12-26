class_name Warm extends CanvasLayer
## The first start in a browser or on a phone: shaders are compiled one by one behind a bar. Without it the first match
## stood still for up to 20 seconds, and a room gave the role of the host to somebody else meanwhile.

signal done

const FILE := "user://warm.txt"

static func needed() -> bool:
	if App.args.has("warm"):
		return true
	return (OS.has_feature("web") or OS.has_feature("mobile")) and (not FileAccess.file_exists(FILE) or FileAccess.get_file_as_string(FILE) != _version())

static func _version() -> String:
	return str(ProjectSettings.get_setting("application/config/version")) + " %d" % App.quality

func _ready() -> void:
	layer = 100
	var back := ColorRect.new()
	back.color = Color(0.09, 0.045, 0.03)
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	var mid := CenterContainer.new()
	mid.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(mid)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	mid.add_child(v)
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(420, 18)
	bar.show_percentage = false
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.95, 0.5, 0.15)
	fill.set_corner_radius_all(6)
	bar.add_theme_stylebox_override("fill", fill)
	for l: Label in [Style.label(tr("warm_title"), 26, Color(1.0, 0.8, 0.42), Style.head()), Style.label(tr("warm_note"), 18)]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
	v.add_child(bar)
	_run(bar)

func _run(bar: ProgressBar) -> void:
	await _drawn()                                              # the bar is on the screen before anything heavy
	var b := Battle.new()
	add_child(b)
	b.start("", "easy", 1, {"corp": "easy", "ally": "easy", "col": "easy"})
	b.process_mode = Node.PROCESS_MODE_DISABLED
	b.hud.visible = false
	var groups := {}
	for g: GeometryInstance3D in b.find_children("*", "GeometryInstance3D", true, false):
		g.visible = false
		var key := g.get_class()
		var mesh: Mesh = null
		if g is MultiMeshInstance3D:
			mesh = g.multimesh.mesh
			if g.multimesh.instance_count > 0 and g.multimesh.visible_instance_count == 0: g.multimesh.visible_instance_count = 1
		elif g is MeshInstance3D:
			mesh = g.mesh
		var m: Material = g.material_override
		if m == null and mesh != null and mesh.get_surface_count() > 0:
			m = g.get_active_material(0) if g is MeshInstance3D else mesh.surface_get_material(0)
		key += str(m.shader.resource_path) if m is ShaderMaterial and m.shader != null else (m.get_class() if m != null else "")
		groups.get_or_add(key, []).append(g)
	var i := 0
	for key: String in groups:
		for g: GeometryInstance3D in groups[key]: g.visible = true
		i += 1
		bar.value = 100.0 * i / groups.size()
		await _drawn()
	b.queue_free()
	FileAccess.open(FILE, FileAccess.WRITE).store_string(_version())
	done.emit()

func _drawn() -> void:
	for i in 2: await get_tree().process_frame
