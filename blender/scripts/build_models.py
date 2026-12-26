"""Raw Tripo GLBs -> game models: blender -b --factory-startup -P blender/scripts/build_models.py [-- name ...]
Turned to face -Y (Godot +Z), base centre in the origin, scaled to the size from data/*.json, triangles inside the budget
of the GDD, one 512 px texture. Writes assets/models/<name>.glb and renders/models/<name>.png (three-quarter, front, top)."""
import bpy, bmesh, sys, os, json, math
from mathutils import Matrix, Vector
ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")); os.chdir(ROOT)
units, blds = json.load(open("data/units.json")), json.load(open("data/buildings.json"))
extra = json.load(open("blender/tripo/models.json")) if os.path.exists("blender/tripo/models.json") else {}
args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
names = args or [f[:-4] for f in sorted(os.listdir("blender/tripo/raw")) if f.endswith(".glb")]
os.makedirs("renders/models", exist_ok=True)

def repair(name, me, k):
    """Small faults of single models. Godot axes: x, y up, z forward; k: cells in one unit of the mesh."""
    bm = bmesh.new(); bm.from_mesh(me); pos = lambda v: (v.co.x * k, v.co.z * k, -v.co.y * k)
    if name == "ally_turret":                                 # one barrel is torn: it becomes the mirror of the other
        gun = lambda f, s: all(s * pos(v)[0] > 0.12 and pos(v)[1] > 1.15 and pos(v)[2] > 0.04 for v in f.verts)
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if gun(f, -1)], context="FACES")
        new = bmesh.ops.duplicate(bm, geom=[f for f in bm.faces if gun(f, 1)])["geom"]
        for v in new:
            if isinstance(v, bmesh.types.BMVert): v.co.x = -0.05 / k - v.co.x
        bmesh.ops.reverse_faces(bm, faces=[f for f in new if isinstance(f, bmesh.types.BMFace)])
    if name == "corp_drone":                                  # the barrels hang in the air: pulled into the pods
        for v in bm.verts:
            p = pos(v)
            if abs(p[0]) > 0.45 and p[1] > 0.55 and 0.12 < p[2] < 0.32: v.co.y = 0.02 / k
    if name == "ally_dome": glass(me, bm, pos, k)
    bm.to_mesh(me); bm.free()

def glass(me, bm, pos, k):
    """The panes of the generated dome are torn: a clean geodesic one in their place. Colours are taken from the texture of the model."""
    import numpy as np
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if all(math.hypot(pos(v)[0], pos(v)[2]) < 1.5 and pos(v)[1] > 0.79 for v in f.verts)], context="FACES")
    img = next(n.image for n in me.materials[0].node_tree.nodes if n.type == "TEX_IMAGE"); w, h = img.size
    px = np.array(img.pixels[:]).reshape(h, w, 4)[:, :, :3]; q = px[4::8, 4::8]
    flat = sum(np.abs(px[4 + a::8, 4 + b::8][:q.shape[0], :q.shape[1]] - q).sum(2) for a, b in ((-4, 0), (3, 0), (0, -4), (0, 3)))
    def texel(c):                                             # the place in the texture that is nearest to a colour
        y, x = np.unravel_index(np.argmin(np.abs(q - np.array(c)).sum(2) + flat), q.shape[:2]); return Vector(((x * 8 + 4.5) / w, (y * 8 + 4.5) / h))
    cols = {n: texel(c) for n, c in {"a": (.52, .66, .74), "b": (.44, .58, .67), "c": (.62, .74, .80), "warm": (.86, .55, .28), "bar": (.22, .26, .28)}.items()}
    ball = bmesh.new(); bmesh.ops.create_icosphere(ball, subdivisions=3, radius=1.0)
    bmesh.ops.bisect_plane(ball, geom=ball.verts[:] + ball.edges[:] + ball.faces[:], plane_co=(0, 0, 0), plane_no=(0, 0, 1), clear_inner=True)
    bmesh.ops.dissolve_degenerate(ball, dist=0.02, edges=ball.edges[:])
    uv = bm.loops.layers.uv.active; at = lambda c: Vector((c.x * 1.47 / k, (c.y * 1.47) / k, (0.78 + c.z * 1.3) / k))
    for i, f in enumerate(ball.faces):
        c = f.calc_center_median(); out = [v.co.copy() for v in f.verts]; inn = [c + (p - c) * 0.80 - c * 0.012 for p in out]
        kind = "warm" if c.z < 0.42 and (i * 7) % 5 < 2 else "abc"[(i * 5) % 3]; n = len(out)
        faces = [([bm.verts.new(at(p)) for p in inn], kind)] + [([bm.verts.new(at(p)) for p in (out[j], out[(j + 1) % n], inn[(j + 1) % n], inn[j])], "bar") for j in range(n)]
        for vs, col in faces:
            g = bm.faces.new(vs); g.smooth = False
            for l in g.loops: l[uv].uv = cols[col]
    ball.free()

for name in names:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=f"blender/tripo/raw/{name}.glb")
    obs = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    for o in list(bpy.context.scene.objects):
        if o.type != "MESH": continue
        m = o.matrix_world.copy(); o.parent = None; o.matrix_world = m
    bpy.ops.object.select_all(action="DESELECT")
    for o in obs: o.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]
    if len(obs) > 1: bpy.ops.object.join()
    ob = bpy.context.view_layer.objects.active; bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    for o in list(bpy.context.scene.objects):
        if o != ob: bpy.data.objects.remove(o)
    x = extra.get(name, {}); d = units.get(name) or blds.get(name) or x
    raw = sum(len(p.vertices) - 2 for p in ob.data.polygons)
    ob.data.transform(Matrix.Rotation(math.radians(x.get("turn", -90)), 4, "Z"))           # Tripo looks along +X
    if "tilt" in x: ob.data.transform(Matrix.Rotation(math.radians(x["tilt"][1]), 4, "Y") @ Matrix.Rotation(math.radians(x["tilt"][0]), 4, "X"))
    limit = x.get("tris", 1500 if name in units else 4000)
    if raw > limit * 1.05:
        mod = ob.modifiers.new("d", "DECIMATE"); mod.ratio = limit / raw; mod.use_collapse_triangulate = True
        bpy.ops.object.modifier_apply(modifier="d")
    v = [p.co for p in ob.data.vertices]
    lo = Vector([min(p[i] for p in v) for i in range(3)]); hi = Vector([max(p[i] for p in v) for i in range(3)]); size = hi - lo
    if name in blds: k = d["size"] * x.get("fill", 1.0) / max(size.x, size.y)                # buildings fill their cells
    elif "wide" in x: k = x["wide"] / max(size.x, size.y)
    elif "wide" in d: k = d["wide"] / max(size.x, size.y)                                   # things of the map: by the ground they take
    else: k = x.get("high", d["model_h"]) / size.z
    ob.data.transform(Matrix.Scale(k, 4) @ Matrix.Translation(-Vector(((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, lo.z))))
    repair(name, ob.data, 1 / x.get("fill", 1.0))
    ob.data.transform(Matrix.Translation(Vector((0, -x.get("ahead", 0.0), 0))))             # so that a turret turns round its own axis
    ob.name = ob.data.name = name
    for m in ob.data.materials:
        for n in m.node_tree.nodes:
            if n.type == "TEX_IMAGE" and n.image and max(n.image.size) > 512: n.image.scale(512, 512)
        b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")               # one texture: colour only
        for inp in ("Metallic", "Roughness", "Normal"):
            for l in list(b.inputs[inp].links): m.node_tree.links.remove(l)
        b.inputs["Metallic"].default_value = 0.0; b.inputs["Roughness"].default_value = 0.75
    tris = sum(len(p.vertices) - 2 for p in ob.data.polygons)
    os.makedirs("assets/models", exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=f"assets/models/{name}.glb", export_format="GLB", export_image_format="JPEG", export_image_quality=92, export_materials="EXPORT")
    # previews
    sc = bpy.context.scene; sc.render.engine = "BLENDER_WORKBENCH"; sc.display.shading.light = "STUDIO"; sc.display.shading.color_type = "TEXTURE"
    sc.render.resolution_x = sc.render.resolution_y = 360; sc.view_settings.view_transform = "Standard"
    s2 = max(size) * k; mid = Vector((0, 0, size.z * k / 2)); cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); sc.collection.objects.link(cam); sc.camera = cam
    cam.data.type = "ORTHO"; cam.data.ortho_scale = s2 * 1.35; cam.data.clip_end = 500
    for i, dr in enumerate([Vector((-.7, -1, .9)), Vector((0, -1, 0.05)), Vector((0, -.01, 1))]):
        cam.location = mid + dr.normalized() * 60; cam.rotation_euler = (mid - cam.location).to_track_quat("-Z", "Y").to_euler()
        sc.render.filepath = os.path.join(ROOT, f"renders/models/{name}_{i}.png"); bpy.ops.render.render(write_still=True)
    if name.startswith("map_"): print("MODEL", name, tris, "tris"); continue
    # picture for the buttons
    sc.render.film_transparent = True; sc.render.resolution_x = sc.render.resolution_y = 192; sc.render.image_settings.color_mode = "RGBA"
    sc.display.shading.show_cavity = True; sc.view_settings.exposure = 1.9 if name.startswith("ally_") else 1.6 if name.startswith("col_") and name in units else 1.0; cam.data.ortho_scale = max(size.z * k * 1.12 + max(size.x, size.y) * k * .35, max(size.x, size.y) * k * 1.42)
    dr = Vector((-.55, -1, .62)); cam.location = mid + dr.normalized() * 60; cam.rotation_euler = (mid - cam.location).to_track_quat("-Z", "Y").to_euler()
    os.makedirs("assets/ui/icons", exist_ok=True); sc.render.filepath = os.path.join(ROOT, f"assets/ui/icons/{name}.png"); bpy.ops.render.render(write_still=True)
    print(f"MODEL {name} raw {raw} -> {tris} tris, size {size.x*k:.2f} x {size.y*k:.2f} x {size.z*k:.2f}, file {os.path.getsize(f'assets/models/{name}.glb')//1024} KB")
print("DONE")
