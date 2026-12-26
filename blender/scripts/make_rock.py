"""Faceted boulder of the map: blender -b --factory-startup -P blender/scripts/make_rock.py -> assets/models/map_rock.glb"""
import bpy, bmesh, os, numpy as np, random
from mathutils import Vector
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")); random.seed(4); rng = np.random.default_rng(4)
bpy.ops.wm.read_factory_settings(use_empty=True)
bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=3, radius=1)
for i in range(17):                                                                  # flat cuts make a stone of a ball
    n = Vector((random.uniform(-1, 1), random.uniform(-1, 1), random.uniform(-.25, 1))).normalized(); d = random.uniform(.68, .9)
    r = bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=n * d, plane_no=n, clear_outer=True)
    bmesh.ops.contextual_create(bm, geom=[e for e in r["geom_cut"] if isinstance(e, bmesh.types.BMEdge)])
bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0, -.35), plane_no=(0, 0, -1), clear_outer=True)
bmesh.ops.dissolve_limit(bm, angle_limit=.16, verts=bm.verts[:], edges=bm.edges[:]); bmesh.ops.triangulate(bm, faces=bm.faces[:])
for v in bm.verts: v.co.x *= 1.15; v.co.z = (v.co.z + .35) * .95
me = bpy.data.meshes.new("map_rock"); bm.to_mesh(me); ob = bpy.data.objects.new("map_rock", me); bpy.context.scene.collection.objects.link(ob)
bpy.context.view_layer.objects.active = ob; ob.select_set(True); bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.uv.smart_project(angle_limit=.9, island_margin=.02); bpy.ops.object.mode_set(mode="OBJECT")
S = 256; ys, xs = np.mgrid[0:S, 0:S]; col = np.zeros((S, S, 3), np.float32); col[:] = (.30, .15, .115); L = Vector((-.4, -.5, .8)).normalized()
def noise(n):
    g = rng.random((n + 1, n + 1)); f = np.linspace(0, n, S, endpoint=False); i = f.astype(int); t = f - i; t = t * t * (3 - 2 * t)
    a = g[i][:, i] * (1 - t) + g[i][:, i + 1] * t; b = g[i + 1][:, i] * (1 - t) + g[i + 1][:, i + 1] * t; return a * (1 - t[:, None]) + b * t[:, None]
nz = noise(8) * .4 + noise(24) * .35 + noise(70) * .25
for p in me.polygons:                                                                # each face: own tone, dust on the top, light edge
    uv = np.array([me.uv_layers[0].data[i].uv for i in p.loop_indices]) * S; e = []
    for i in range(3):
        a, b = uv[i], uv[(i + 1) % 3]; t = b - a; l = np.hypot(*t) + 1e-6; e.append(((xs - a[0]) * t[1] - (ys - a[1]) * t[0]) / l)
    e = np.array(e); e = e if e.sum(0)[tuple(np.clip(uv.mean(0)[::-1].astype(int), 0, S - 1))] > 0 else -e; d = e.min(0); m = d > -2
    n = p.normal; up = max(n.z, 0); base = np.array((.27, .13, .10)) * (.75 + .5 * max(n.dot(L), 0)) + np.array((.33, .13, .06)) * up ** 1.5 * .8
    c = base[None, None] * (.72 + .56 * nz[..., None]) + np.clip(1 - np.abs(d) / 1.6, 0, 1)[..., None] * .05; col[m] = c[m]
im = bpy.data.images.new("rock", S, S); im.pixels = np.dstack([np.clip(col, 0, 1) ** .8, np.ones((S, S))]).astype(np.float32).ravel(); im.pack()
mat = bpy.data.materials.new("rock"); mat.use_nodes = True; t = mat.node_tree.nodes.new("ShaderNodeTexImage"); t.image = im
b = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED"); mat.node_tree.links.new(t.outputs[0], b.inputs["Base Color"]); b.inputs["Roughness"].default_value = 1; me.materials.append(mat)
bpy.ops.export_scene.gltf(filepath="assets/models/map_rock.glb", export_format="GLB", export_image_format="JPEG", use_selection=True); print("ROCK", len(me.polygons), "tris", tuple(round(x, 2) for x in ob.dimensions))
sc = bpy.context.scene; sc.render.engine = "BLENDER_WORKBENCH"; sc.display.shading.color_type = "TEXTURE"; sc.render.resolution_x = sc.render.resolution_y = 360
cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); sc.collection.objects.link(cam); sc.camera = cam; cam.data.type = "ORTHO"; cam.data.ortho_scale = 3; dr = Vector((-.7, -1, .9)).normalized()
cam.location = dr * 20 + Vector((0, 0, .5)); cam.rotation_euler = (-dr).to_track_quat("-Z", "Y").to_euler(); sc.render.filepath = os.path.abspath("renders/models/map_rock_0.png"); bpy.ops.render.render(write_still=True)
