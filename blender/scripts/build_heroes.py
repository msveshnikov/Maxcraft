"""Raw Tripo busts of the campaign -> assets/models/heroes/<name>.glb: blender -b --factory-startup -P blender/scripts/build_heroes.py [-- name ...]
Looks along +Z of Godot, stands on the origin, 1.0 high, 14000 triangles, one 1024 px texture. Pictures: renders/models/hero_<name>_*.png
The lips are cut along LIPS, behind them are a mouth and teeth. The colour of a vertex tells shaders/jaw.gdshaderinc how it moves:
red with the lower jaw, green with the upper lip, blue with the corners of the mouth. UV.x < -0.5: teeth (UV.y 0) or the inside (UV.y 1).
On a server without a screen: xvfb-run -a blender ..."""
import bpy, bmesh, sys, os, math
from mathutils import Matrix, Vector
ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")); os.chdir(ROOT)
TRIS, TEX = 14000, 1024
# The line between the lips, from the left of the picture to the right: x and height of points; "chin": its height; "teeth": 0 without them
LIPS = {
    "nora": {"line": [(-.0564, .568), (-.028, .566), (-.010, .565), (.011, .5665), (.032, .5686), (.059, .572)], "chin": .48},
    "stepan": {"rings": [(0.010, -0.0015), (0.022, 0.0), (0.045, 0.02), (0.07, 0.0)], "line": [(-.054, .596), (-.036, .6016), (-.015, .6016), (0, .602), (.018, .6013), (.039, .5995), (.0585, .5914)], "chin": .47},
    "gromov": {"line": [(-.043, .5688), (-.02, .5686), (0, .5686), (.022, .5686), (.043, .5687)], "chin": .47},
    "iris": {"line": [(-.061, .486), (-.04, .487), (-.016, .4894), (0, .487), (.017, .490), (.038, .4876), (.059, .4855)], "chin": .39},
    "vance": {"line": [(-.042, .5905), (-.024, .5884), (0, .588), (.021, .5914), (.045, .5965), (.069, .601)], "chin": .49},
    "leya": {"line": [(-.058, .611), (-.040, .6092), (-.019, .6074), (-.001, .6062), (.020, .6116), (.0396, .6185)], "chin": .531},
    "seven": {"line": [(-.0705, .5828), (-.060, .5777), (-.030, .5729), (0, .5699), (.030, .5714), (.060, .5735), (.075, .5795)], "chin": .474},
    "prime": {"line": [(-.0648, .5278), (-.0378, .5335), (-.020, .5338), (0, .5305), (.019, .5341), (.040, .532), (.0657, .5284)], "chin": .437, "teeth": 0},
    "salim": {"line": [(-.040, .6176), (-.019, .6155), (.002, .6164), (.020, .6161), (.041, .6179), (.0666, .6227)], "chin": .525},
    "lindt": {"line": [(-.048, .5572), (-.030, .5596), (-.015, .5608), (0, .5596), (.015, .5617), (.030, .5602), (.0465, .5569)], "chin": .475},
}
args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
os.makedirs("assets/models/heroes", exist_ok=True); os.makedirs("renders/models", exist_ok=True)
def smooth(a, b, x):
    x = max(0.0, min(1.0, (x - a) / (b - a))); return x * x * (3 - 2 * x)

def mouth(ob, spec):
    """Cuts the lips, makes the mouth behind them, writes the weights. Before it: front along -Y, up along Z, 1.0 high."""
    P = spec["line"]; x0, x1 = P[0][0], P[-1][0]; mid, half = (x0 + x1) / 2, (x1 - x0) / 2; chin = spec["chin"]
    def lip(x):
        if x <= x0: return P[0][1]
        for a, b in zip(P, P[1:]):
            if x <= b[0]: return a[1] + (b[1] - a[1]) * (x - a[0]) / (b[0] - a[0])
        return P[-1][1]
    bm = bmesh.new(); bm.from_mesh(ob.data); col = bm.verts.layers.float_color.new("Color"); uv = bm.loops.layers.uv.active      # a new layer moves all vertices, so it comes first
    zm = lip(mid); front = min(v.co.y for v in bm.verts if abs(v.co.x - mid) < half * 0.5 and abs(v.co.z - zm) < 0.03)
    near = lambda f, m: any(x0 - m < v.co.x < x1 + m and abs(v.co.z - lip(v.co.x)) < 0.012 + m for v in f.verts) and f.calc_center_median().y < front + 0.075
    for r in range(3):                                             # small faces around the mouth bend softly
        e = {e for f in bm.faces if near(f, 0.02) for e in f.edges if e.calc_length() > 0.007}
        bmesh.ops.subdivide_edges(bm, edges=list(e), cuts=1); bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 3])
    def bisect(sel, co, no):
        fs = [f for f in bm.faces if sel(f)]
        bmesh.ops.bisect_plane(bm, geom=fs + list({e for f in fs for e in f.edges}) + list({v for f in fs for v in f.verts}), dist=1e-6, plane_co=co, plane_no=Vector(no).normalized())
        bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 3])
    N = 14; X = [x0 + (x1 - x0) * i / N for i in range(N + 1)]
    for x in X: bisect(lambda f: near(f, 0.004), (x, 0, 0), (1, 0, 0))
    # a narrow strip between two lines goes away with every fold inside it, then its edges close
    u_ = lambda x: min(1.0, abs((x - mid) / half)); EPS = 0.0016; H = {s: [lip(x) + s * EPS * math.sqrt(max(0.0, 1 - u_(x) ** 2)) for x in X] for s in (1, -1)}
    def edge(s, x):
        i = max(0, min(N - 1, int((x - x0) / (x1 - x0) * N + 1e-6))); return H[s][i] + (H[s][i + 1] - H[s][i]) * (x - X[i]) / (X[i + 1] - X[i])
    for s in (1, -1):
        for i in range(N):
            d = Vector((X[i + 1] - X[i], 0, H[s][i + 1] - H[s][i])); bisect(lambda f: near(f, 0.004) and X[i] < f.calc_center_median().x < X[i + 1], (X[i], 0, H[s][i]), (-d.z, 0, d.x))
    def between(f):
        c = f.calc_center_median(); return x0 < c.x < x1 and c.y < front + 0.075 and edge(-1, c.x) - 1e-6 < c.z < edge(1, c.x) + 1e-6
    gone = [f for f in bm.faces if between(f)]; bmesh.ops.delete(bm, geom=gone, context="FACES")
    on = lambda v, s: x0 - 1e-5 < v.co.x < x1 + 1e-5 and v.co.y < front + 0.075 and abs(v.co.z - edge(s, v.co.x)) < 3e-5
    rim = {s: [e for e in bm.edges if len(e.link_faces) == 1 and all(on(v, s) for v in e.verts) and (e.link_faces[0].calc_center_median().z - (e.verts[0].co.z + e.verts[1].co.z) / 2) * s > 0] for s in (1, -1)}      # edges of the upper and of the lower lip
    for s in (1, -1):
        for v in {v for e in rim[s] for v in e.verts}: v.co.z = lip(v.co.x)
    kind = {}                                                      # vertex -> its weights, for those that are not of the skin
    line = lambda x: 0.35 + 0.65 * max(0.0, 1 - u_(x) ** 2) ** 0.8
    draw = lambda x: 0.35 * u_(x) ** 3                             # the upper lip is drawn down by the corners
    for s in (1, -1):
        old = {v for e in rim[s] for v in e.verts}
        for v in old: kind[v] = (line(v.co.x) if s < 0 else draw(v.co.x), math.sqrt(max(0.0, 1 - u_(v.co.x) ** 2)) if s > 0 else 0.0)
        ring = {v: v for v in old}
        for k, (dy, dz) in enumerate(spec.get("rings", [(0.007, 0.0025), (0.016, 0.010), (0.04, 0.024), (0.065, 0.0)])):
            new = {}
            for v in old:
                t = math.sqrt(max(0.0, 1 - u_(v.co.x) ** 2)); n = bm.verts.new((mid + (v.co.x - mid) * (1 - 0.03 * k), v.co.y + dy, v.co.z + s * dz * t)); new[v] = n
                kind[n] = (0.5, 0.0) if k == 3 else (kind[v][0] * (1 - 0.08 * k), kind[v][1] * (1 - 0.2 * k))
            for e in rim[s]:
                a, b = e.verts; f = bm.faces.new((ring[a], ring[b], new[b], new[a])); f.smooth = True; f.material_index = e.link_faces[0].material_index
                src = {l.vert: l[uv].uv.copy() for l in e.link_faces[0].loops}
                for l in f.loops: l[uv].uv = (src[a] if l.vert in (ring[a], new[a]) else src[b]) if k == 0 else Vector((-1.0, 1.0))
            ring = new
    lipy = [(x, min((v.co.y for e in rim[-1] for v in e.verts if abs(v.co.x - x) < half * 0.12), default=front)) for x in X]
    def depth(x):
        for a, b in zip(lipy, lipy[1:]):
            if a[0] <= x <= b[0]: return a[1] + (b[1] - a[1]) * (x - a[0]) / max(1e-9, b[0] - a[0])
        return lipy[0][1] if x < lipy[0][0] else lipy[-1][1]
    if spec.get("teeth", 1):
        for s, top, bot, dy, w in ((1, 0.013, -0.0035, 0.013, 0.80), (-1, -0.003, -0.016, 0.0165, 0.70)):
            row = []
            for i in range(13):
                x = mid + half * w * (i / 6 - 1); z = zm + (lip(x) - zm) * 0.6; y = depth(mid) + dy + (depth(x) - depth(mid)) * 0.9 + 0.012 * (i / 6 - 1) ** 4; q = [bm.verts.new((x, y, z + h)) for h in (top, bot)]
                for v in q: kind[v] = (0.97, 0.0) if s < 0 else (0.0, 0.0)
                row.append(q)
            for i, (a, b) in enumerate(zip(row, row[1:])):
                f = bm.faces.new((a[0], a[1], b[1], b[0])); f.smooth = True
                for l in f.loops: l[uv].uv = Vector((-1.0 - (l.vert in b) - i * 2.0, 0.0))
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 3])
    for v in bm.verts:
        x, y, z = v.co; u = abs((x - mid) / half); d = z - lip(x); fr = smooth(front + 0.22, front + 0.07, y) if not v in kind else 1.0
        if v in kind: r, g = kind[v]
        elif d <= 0:
            a = line(x) if u < 1 else 0.35 * (1 - smooth(1.0, 2.0, u)); c = 1 - smooth(0.7, 2.5, u); k = smooth(0.0, 0.035, -d)
            r, g = (a + (c - a) * k) * smooth(chin - 0.05, chin + 0.005, z) * fr, 0.0
        else:
            r = 0.35 * (u ** 3 if u < 1 else 1 - smooth(1.0, 2.0, u)) * math.exp(-(d / 0.014) ** 2) * fr
            g = math.sqrt(max(0.0, 1 - u * u)) * math.exp(-(d / 0.016) ** 2) * fr
        b = math.exp(-(max(0.0, u - 0.9) / 0.5) ** 2) * math.exp(-(d / 0.026) ** 2) * fr
        v[col] = (r, g, b if v not in kind or kind[v][0] not in (0.0, 0.97) else 0.0, 1.0)
    print("MOUTH", ob.name, "gone", len(gone), "rims", len(rim[1]), len(rim[-1]), "front", round(front, 3))
    bm.to_mesh(ob.data); bm.free()
    ob.data.color_attributes.active_color = ob.data.color_attributes["Color"]

for name in args or sorted(f[:-4] for f in os.listdir("blender/tripo/heroes") if f.endswith(".glb")):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=f"{os.environ.get('RAW', 'blender/tripo/heroes')}/{name}.glb")
    obs = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    for o in obs: m = o.matrix_world.copy(); o.parent = None; o.matrix_world = m
    bpy.ops.object.select_all(action="DESELECT")
    for o in obs: o.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]
    if len(obs) > 1: bpy.ops.object.join()
    ob = bpy.context.view_layer.objects.active; bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    for o in list(bpy.context.scene.objects):
        if o != ob: bpy.data.objects.remove(o)
    ob.data.transform(Matrix.Rotation(math.radians(-90), 4, "Z"))
    raw = sum(len(p.vertices) - 2 for p in ob.data.polygons)
    mod = ob.modifiers.new("w", "WELD"); mod.merge_threshold = 0.00001; bpy.ops.object.modifier_apply(modifier="w")
    mod = ob.modifiers.new("d", "DECIMATE"); mod.ratio = TRIS / raw; mod.use_collapse_triangulate = True; bpy.ops.object.modifier_apply(modifier="d")
    v = [p.co for p in ob.data.vertices]; lo = Vector([min(p[i] for p in v) for i in range(3)]); hi = Vector([max(p[i] for p in v) for i in range(3)])
    ob.data.transform(Matrix.Scale(1.0 / (hi.z - lo.z), 4) @ Matrix.Translation(-Vector(((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, lo.z))))
    for p in ob.data.polygons: p.use_smooth = True
    ob.name = ob.data.name = name
    if name in LIPS: mouth(ob, LIPS[name])
    for m in ob.data.materials:
        for n in m.node_tree.nodes:
            if n.type == "TEX_IMAGE" and n.image and max(n.image.size) > TEX: n.image.scale(TEX, TEX)
        b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
        for i in ("Metallic", "Roughness", "Normal"):
            for l in list(b.inputs[i].links): m.node_tree.links.remove(l)
        b.inputs["Metallic"].default_value = 0.0; b.inputs["Roughness"].default_value = 0.7
    bpy.ops.export_scene.gltf(filepath=f"assets/models/heroes/{name}.glb", export_format="GLB", export_image_format="JPEG", export_image_quality=90, export_vertex_color="NAME", export_vertex_color_name="Color")
    sc = bpy.context.scene; sc.render.engine = "BLENDER_WORKBENCH"; sc.display.shading.light = "STUDIO"; sc.display.shading.color_type = "TEXTURE"
    sc.render.resolution_x = sc.render.resolution_y = 600; sc.view_settings.view_transform = "Standard"; cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); sc.collection.objects.link(cam); sc.camera = cam
    cam.data.type = "ORTHO"; cam.data.ortho_scale = 1.0; mid = Vector((0, 0, 0.5))
    for i, d in enumerate([Vector((0, -1, 0)), Vector((1, 0, 0))]):
        cam.location = mid + d * 10; cam.rotation_euler = (mid - cam.location).to_track_quat("-Z", "Y").to_euler()
        sc.render.filepath = os.path.join(ROOT, f"renders/models/hero_{name}_{i}.png"); bpy.ops.render.render(write_still=True)
    print("HERO", name, raw, "->", len(ob.data.polygons), os.path.getsize(f"assets/models/heroes/{name}.glb") // 1024, "KB")
