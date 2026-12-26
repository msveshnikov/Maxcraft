"""Bricks for the procedural models: every brick is a small mesh with one paint, the whole thing is baked into one 512 texture.
The model stands on z = 0 and looks along -Y (Godot +Z), sizes are cells of the map."""
import bpy, bmesh, math, random, os
from mathutils import Matrix, Vector, Euler, noise
PAINT = {                                   # colour, panel lines (cells between them, 0 none), wear of the edges
    "green": ((.150, .215, .115), .55, .5), "green2": ((.075, .115, .062), .0, .4), "orange": ((.80, .235, .030), .0, .5), "steel": ((.105, .110, .115), .0, .6),
    "light": ((.34, .35, .34), .5, .5), "black": ((.022, .023, .026), .0, .25), "concrete": ((.30, .285, .25), .9, .5), "sand": ((.46, .33, .19), .0, .3),
    "white": ((.66, .62, .56), .6, .25), "blue": ((.055, .20, .56), .0, .35), "yellow": ((.80, .47, .045), .0, .5), "cell": ((.022, .065, .26), .22, .1),
    "rust": ((.36, .105, .035), .5, .7), "metal": ((.20, .165, .145), .0, .7), "cloth": ((.62, .125, .035), .0, .1), "tan": ((.44, .315, .185), .0, .2), "dirt": ((.27, .125, .070), .0, .0), "wood": ((.30, .165, .080), .16, .3),
    "skin": ((.50, .27, .17), .0, .0), "coat": ((.72, .72, .70), .0, .1), "ice": ((.36, .62, .80), .0, .3),
    "cyan": ((.10, .80, 1.0), -1, 0), "amber": ((1.0, .55, .10), -1, 0), "red": ((1.0, .10, .04), -1, 0), "glass": ((.05, .22, .34), .0, .1), "lamp": ((1.0, .80, .38), -1, 0),
}
parts, stack, mats = [], [Matrix.Identity(4)], {}

class at:                                   # with at(x, y, z, rz): the bricks inside are moved and turned
    def __init__(s, x=0, y=0, z=0, rz=0, rx=0, ry=0, k=1, m=None): s.m = m or Matrix.Translation((x, y, z)) @ Euler((math.radians(rx), math.radians(ry), math.radians(rz))).to_matrix().to_4x4() @ Matrix.Scale(k, 4)
    def __enter__(s): stack.append(stack[-1] @ s.m)
    def __exit__(s, *a): stack.pop()

def aim(a, b):                              # local -Y runs from a to b
    d = Vector(b) - Vector(a); return at(m=Matrix.Translation(a) @ d.to_track_quat("-Y", "Z").to_matrix().to_4x4()), d.length

def _put(bm, paint, c=(0, 0, 0), rot=(0, 0, 0), bevel=0.0, smooth=False):
    if bevel > 0:
        es = [e for e in bm.edges if len(e.link_faces) == 2 and e.calc_face_angle(0) > .5]
        bmesh.ops.bevel(bm, geom=es, offset=bevel, segments=1, affect="EDGES", clamp_overlap=True)
    me = bpy.data.meshes.new("p"); bm.to_mesh(me); bm.free()
    for p in me.polygons: p.use_smooth = smooth
    me.transform(stack[-1] @ Matrix.Translation(c) @ Euler([math.radians(a) for a in rot]).to_matrix().to_4x4())
    if stack[-1].determinant() < 0: me.flip_normals()
    ob = bpy.data.objects.new("p", me); bpy.context.scene.collection.objects.link(ob); me.materials.append(_mat(paint)); parts.append(ob)

def box(p, c, s, b=.03, rot=(0, 0, 0), top=(1, 1), shift=(0, 0)):
    """c: centre, s: size, top: how wide the upper side is, shift: where it moves"""
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1)
    for v in bm.verts:
        up = v.co.z > 0
        v.co = Vector((v.co.x * s[0] * (top[0] if up else 1) + (shift[0] if up else 0), v.co.y * s[1] * (top[1] if up else 1) + (shift[1] if up else 0), v.co.z * s[2]))
    _put(bm, p, c, rot, min(b, min(s) * .3))

def cyl(p, c, r, h, n=12, r2=None, rot=(0, 0, 0), b=.0):
    bm = bmesh.new(); bmesh.ops.create_cone(bm, cap_ends=True, segments=n, radius1=r, radius2=r if r2 is None else max(r2, .001), depth=h)
    if n in (4, 8): bmesh.ops.rotate(bm, verts=bm.verts, matrix=Matrix.Rotation(math.pi / n, 3, "Z"))
    _put(bm, p, c, rot, b, smooth=n > 9)
    if n > 9:
        me = parts[-1].data; me.set_sharp_from_angle(angle=.7)

def ball(p, c, r, k=(1, 1, 1), half=False, seg=14, rough=0.0, seed=0):
    bm = bmesh.new(); bmesh.ops.create_uvsphere(bm, u_segments=seg, v_segments=max(seg // 2, 4) * (1 if not half else 1), radius=r)
    if half: bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0, 0), plane_no=(0, 0, -1), clear_outer=True)
    for v in bm.verts:
        if rough: v.co *= 1 + rough * noise.noise(v.co * (2.2 / r) + Vector((seed, 0, 0)))
        v.co = Vector((v.co.x * k[0], v.co.y * k[1], v.co.z * k[2]))
    _put(bm, p, c, smooth=not rough)

def prism(p, prof, w, x=0, b=.03, w2=None):
    """a side view [(y, z) ...] made w wide; w2: the width at the top"""
    bm = bmesh.new(); zs = [z for _, z in prof]; lo, hi = min(zs), max(zs); wd = lambda z: w if w2 is None else w + (w2 - w) * (z - lo) / (hi - lo)
    a = [bm.verts.new((x - wd(z) / 2, y, z)) for y, z in prof]; c = [bm.verts.new((x + wd(z) / 2, y, z)) for y, z in prof]; n = len(prof)
    bm.faces.new(a); bm.faces.new(c[::-1])
    for i in range(n): bm.faces.new((a[(i + 1) % n], a[i], c[i], c[(i + 1) % n]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); _put(bm, p, bevel=b)

def tube(p, pts, r, n=6):
    pts = [Vector(q) for q in pts]
    for a, b in zip(pts, pts[1:]):
        d = b - a; q = d.to_track_quat("Z", "Y").to_euler(); cyl(p, (a + b) / 2, r, d.length + r * .6, n, rot=[math.degrees(v) for v in q])

def both(f):                                # the left side and its mirror
    f(1)
    with at(m=Matrix.Scale(-1, 4, (1, 0, 0))): f(-1)

def ring(n, r, f, start=0):                 # f() n times around, each looks outward along -Y
    for i in range(n):
        with at(rz=start + 360 * i / n):
            with at(0, -r): f(i)

# ---------------------------------------------------------------- the paint

def _mat(name):
    if name in mats: return mats[name]
    col, lines, wear = PAINT[name]; m = bpy.data.materials.new(name); m.use_nodes = True; t = m.node_tree; N = t.nodes; L = t.links; N.clear()
    def node(k, **kw):
        n = N.new(k); [setattr(n, a, v) for a, v in kw.items()]; return n
    def math_(op, a, b=None, c=None):
        n = node("ShaderNodeMath", operation=op, use_clamp=False)
        for i, v in enumerate((a, b, c)):
            if v is None: continue
            if isinstance(v, (int, float)): n.inputs[i].default_value = v
            else: L.new(v, n.inputs[i])
        return n.outputs[0]
    out = node("ShaderNodeOutputMaterial"); em = node("ShaderNodeEmission"); L.new(em.outputs[0], out.inputs[0]); img = node("ShaderNodeTexImage", name="BAKE"); mats[name] = m
    if lines < 0: em.inputs[0].default_value = (*col, 1); return m
    geo = node("ShaderNodeNewGeometry"); sep = node("ShaderNodeSeparateXYZ"); L.new(geo.outputs["Normal"], sep.inputs[0]); pos = node("ShaderNodeSeparateXYZ"); L.new(geo.outputs["Position"], pos.inputs[0])
    ao = node("ShaderNodeAmbientOcclusion", samples=8); ao.inputs["Distance"].default_value = .55
    k = math_("POWER", ao.outputs["AO"], 1.25); k = math_("MULTIPLY_ADD", k, .82, .18)
    k = math_("MULTIPLY", k, math_("MULTIPLY_ADD", sep.outputs[2], .20, .92))                                    # light from above
    k = math_("MULTIPLY", k, math_("MULTIPLY_ADD", sep.outputs[0], -.07, 1.0))
    big = node("ShaderNodeTexNoise"); big.inputs["Scale"].default_value = 1.7; big.inputs["Detail"].default_value = 5; L.new(geo.outputs["Position"], big.inputs["Vector"])
    k = math_("MULTIPLY", k, math_("MULTIPLY_ADD", big.outputs[0], .7, .66))
    if lines > 0:                                                                                               # joints of the plates
        lo = None
        for i in range(3):
            f = math_("FRACT", math_("DIVIDE", math_("ADD", pos.outputs[i], 50.13 + i * .07), lines)); d = math_("MULTIPLY", math_("ABSOLUTE", math_("SUBTRACT", f, .5)), lines)
            flat = math_("GREATER_THAN", math_("ABSOLUTE", sep.outputs[i]), .8); d = math_("ADD", d, flat); lo = d if lo is None else math_("MINIMUM", lo, d)
        k = math_("MULTIPLY", k, math_("MULTIPLY_ADD", math_("LESS_THAN", lo, .013), -.42, 1.0))
    base = node("ShaderNodeRGB"); base.outputs[0].default_value = (*col, 1); mix = node("ShaderNodeVectorMath", operation="SCALE"); L.new(base.outputs[0], mix.inputs[0]); L.new(k, mix.inputs["Scale"]); res = mix.outputs[0]
    if wear > 0:                                                                                                # bright worn edges
        bev = node("ShaderNodeBevel", samples=8); bev.inputs["Radius"].default_value = .035; dot = node("ShaderNodeVectorMath", operation="DOT_PRODUCT"); L.new(bev.outputs[0], dot.inputs[0]); L.new(geo.outputs["Normal"], dot.inputs[1])
        e = math_("MULTIPLY", math_("SMOOTH_MIN", math_("MULTIPLY", math_("SUBTRACT", 1.0, dot.outputs["Value"]), 9.0), 1.0, .1), math_("MULTIPLY", math_("GREATER_THAN", ao.outputs["AO"], .55), wear))
        mx = node("ShaderNodeMix", data_type="RGBA"); L.new(e, mx.inputs["Factor"]); L.new(res, mx.inputs["A"]); mx.inputs["B"].default_value = (*[min(1, c * 1.9 + .10) for c in col], 1); res = mx.outputs["Result"]
    dust = math_("MULTIPLY", math_("SUBTRACT", 1.0, math_("SMOOTHSTEP" if False else "MINIMUM", math_("DIVIDE", pos.outputs[2], .55), 1.0)), math_("MULTIPLY", big.outputs[0], .85))      # red dust below
    mx = node("ShaderNodeMix", data_type="RGBA"); L.new(dust, mx.inputs["Factor"]); L.new(res, mx.inputs["A"]); mx.inputs["B"].default_value = (.34, .135, .068, 1); L.new(mx.outputs["Result"], em.inputs[0])
    return m

def clear():
    bpy.ops.wm.read_factory_settings(use_empty=True); parts.clear(); mats.clear(); del stack[1:]; random.seed(7)

def bake(name, size=512, dusty=True):
    bpy.ops.object.select_all(action="DESELECT")
    for o in parts: o.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]; bpy.ops.object.join(); ob = bpy.context.view_layer.objects.active; ob.name = ob.data.name = name
    tri = ob.modifiers.new("t", "TRIANGULATE"); bpy.ops.object.modifier_apply(modifier=tri.name)
    low = [p.index for p in ob.data.polygons if p.center.z < .02 and p.normal.z < -.9]                          # nobody sees the bottom
    bm = bmesh.new(); bm.from_mesh(ob.data); bm.faces.ensure_lookup_table(); bmesh.ops.delete(bm, geom=[bm.faces[i] for i in low], context="FACES"); bm.to_mesh(ob.data); bm.free()
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=.003, area_weight=.3); bpy.ops.object.mode_set(mode="OBJECT")
    img = bpy.data.images.new(name + "_model_basecolor", size, size)
    for m in ob.data.materials: m.node_tree.nodes["BAKE"].image = img; m.node_tree.nodes.active = m.node_tree.nodes["BAKE"]
    sc = bpy.context.scene; sc.render.engine = "CYCLES"; sc.cycles.device = "CPU"; sc.cycles.samples = 12; sc.render.threads_mode = "FIXED"; sc.render.threads = 5; sc.view_settings.view_transform = "Standard"
    if sc.world is None: sc.world = bpy.data.worlds.new("w")
    bpy.ops.object.bake(type="EMIT", margin=6)
    m = bpy.data.materials.new(name); m.use_nodes = True; b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED"); t = m.node_tree.nodes.new("ShaderNodeTexImage"); t.image = img; m.node_tree.links.new(t.outputs[0], b.inputs["Base Color"]); b.inputs["Roughness"].default_value = .75
    img.pack(); ob.data.materials.clear(); ob.data.materials.append(m)
    for p in ob.data.polygons: p.material_index = 0
    return ob

def export(ob, root, name, unit):
    os.chdir(root); os.makedirs("assets/models", exist_ok=True); os.makedirs("renders/models", exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=f"assets/models/{name}.glb", export_format="GLB", export_image_format="JPEG", export_image_quality=92, export_materials="EXPORT")
    v = [p.co for p in ob.data.vertices]; lo = Vector([min(p[i] for p in v) for i in range(3)]); hi = Vector([max(p[i] for p in v) for i in range(3)]); s = hi - lo
    sc = bpy.context.scene; sc.render.engine = "BLENDER_WORKBENCH"; sc.display.shading.light = "STUDIO"; sc.display.shading.color_type = "TEXTURE"; sc.display.shading.show_cavity = True
    sc.render.film_transparent = True; sc.render.image_settings.color_mode = "RGBA"; sc.view_settings.exposure = 1.0
    cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); sc.collection.objects.link(cam); sc.camera = cam; cam.data.type = "ORTHO"; cam.data.clip_end = 500; mid = (lo + hi) / 2; w = max(s.x, s.y)
    for path, res, dr in ((f"assets/ui/icons/{name}.png", 192, (-.55, -1, .62)), (f"renders/models/{name}_0.png", 420, (.75, -1, .8))):
        cam.data.ortho_scale = max(s.z * 1.12 + w * .35, w * 1.42); sc.render.resolution_x = sc.render.resolution_y = res
        cam.location = mid + Vector(dr).normalized() * 60; cam.rotation_euler = (mid - cam.location).to_track_quat("-Z", "Y").to_euler(); sc.render.filepath = os.path.join(root, path); bpy.ops.render.render(write_still=True)
    print(f"MODEL {name} {len(ob.data.polygons)} tris, {s.x:.2f} x {s.y:.2f} x {s.z:.2f}, {os.path.getsize(f'assets/models/{name}.glb')//1024} KB", flush=True)
