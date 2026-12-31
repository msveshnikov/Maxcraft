"""Things of the campaign from Tripo: blender -b --factory-startup -P blender/scripts/build_props.py -- [name ...]
blender/tripo/props/<name>.glb (unpacked from meshopt, RAW=folder) -> assets/models/story/<name>.glb. Pictures: renders/models/prop_<name>.png"""
import bpy, math, os, sys
from mathutils import Matrix, Vector
ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")); os.chdir(ROOT)
PROPS = {"ship": ("z", 11.0, 9000), "mars3": ("x", 4.2, 6000), "tax": ("x", 3.3, 5000)}       # which side is given, its length in cells, triangles
TEX = 1024
args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
os.makedirs("assets/models/story", exist_ok=True)
for name in args or PROPS:
    side, long, tris = PROPS[name]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=f"{os.environ.get('RAW', 'blender/tripo/props')}/{name}.glb")
    obs = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    for o in obs: m = o.matrix_world.copy(); o.parent = None; o.matrix_world = m
    for o in obs: o.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]
    if len(obs) > 1: bpy.ops.object.join()
    ob = bpy.context.view_layer.objects.active; bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    for o in list(bpy.context.scene.objects):
        if o != ob: bpy.data.objects.remove(o)
    ob.data.transform(Matrix.Rotation(math.radians(-90), 4, "Z"))
    raw = sum(len(p.vertices) - 2 for p in ob.data.polygons)
    mod = ob.modifiers.new("w", "WELD"); mod.merge_threshold = 0.00001; bpy.ops.object.modifier_apply(modifier="w")
    mod = ob.modifiers.new("d", "DECIMATE"); mod.ratio = min(1.0, tris / raw); mod.use_collapse_triangulate = True; bpy.ops.object.modifier_apply(modifier="d")
    v = [p.co for p in ob.data.vertices]; lo = Vector([min(p[i] for p in v) for i in range(3)]); hi = Vector([max(p[i] for p in v) for i in range(3)]); d = hi - lo
    ob.data.transform(Matrix.Scale(long / (d.z if side == "z" else max(d.x, d.y)), 4) @ Matrix.Translation(-Vector(((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, lo.z))))
    for p in ob.data.polygons: p.use_smooth = True
    mod = ob.modifiers.new("s", "EDGE_SPLIT"); mod.split_angle = math.radians(40); bpy.ops.object.modifier_apply(modifier="s")
    ob.name = ob.data.name = name
    for m in ob.data.materials:
        for n in m.node_tree.nodes:
            if n.type == "TEX_IMAGE" and n.image and max(n.image.size) > TEX: n.image.scale(TEX, TEX)
        b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
        for i in ("Metallic", "Roughness", "Normal"):
            for l in list(b.inputs[i].links): m.node_tree.links.remove(l)
        b.inputs["Metallic"].default_value = 0.0; b.inputs["Roughness"].default_value = 0.7
    bpy.ops.export_scene.gltf(filepath=f"assets/models/story/{name}.glb", export_format="GLB", export_image_format="JPEG", export_image_quality=88)
    sc = bpy.context.scene; sc.render.engine = "BLENDER_WORKBENCH"; sc.display.shading.light = "STUDIO"; sc.display.shading.color_type = "TEXTURE"
    sc.render.resolution_x = sc.render.resolution_y = 600; sc.view_settings.view_transform = "Standard"; cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); sc.collection.objects.link(cam); sc.camera = cam
    h = max(ob.dimensions); mid = Vector((0, 0, ob.dimensions.z / 2)); cam.location = mid + Vector((0.5, -1, 0.45)).normalized() * h * 2.4; cam.rotation_euler = (mid - cam.location).to_track_quat("-Z", "Y").to_euler()
    sc.render.filepath = os.path.join(ROOT, f"renders/models/prop_{name}.png"); bpy.ops.render.render(write_still=True)
    print("PROP", name, raw, "->", len(ob.data.polygons), [round(x, 1) for x in ob.dimensions], os.path.getsize(f"assets/models/story/{name}.glb") // 1024, "KB")
