# Balança do mercador, modelada por código. Rodar:
#   blender -b -P balanca.py -- <pasta de saída>
# Gera uma imagem por peça (mesma câmera, fundo transparente) e as posições dos ganchos.
import bpy, bmesh, math, json, sys
from mathutils import Vector, Euler
from bpy_extras.object_utils import world_to_camera_view

out = sys.argv[sys.argv.index("--") + 1]
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene

PIVOT_Z = 3.35
ARM = 2.4 # meia largura do travessão
HOOK = Vector((ARM, 0, PIVOT_Z + 0.04)) # ponto onde a corrente prende
CHAIN = 2.5
PAN_R = 1.12
PAN_Z = HOOK.z - CHAIN - 0.05 # altura da borda do prato


def brass(name, tarnish=0.5):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    bsdf = nodes["Principled BSDF"]
    coord = nodes.new("ShaderNodeTexCoord")
    noise = nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = 3.0
    noise.inputs["Detail"].default_value = 4.0
    links.new(coord.outputs["Object"], noise.inputs["Vector"])
    ramp = nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.3
    ramp.color_ramp.elements[0].color = (0.55, 0.36, 0.11, 1)
    ramp.color_ramp.elements[1].position = 0.75
    ramp.color_ramp.elements[1].color = (0.9, 0.66, 0.24, 1)
    links.new(noise.outputs["Fac"], ramp.inputs["Fac"])
    links.new(ramp.outputs["Color"], bsdf.inputs["Base Color"])
    rough = nodes.new("ShaderNodeMapRange")
    rough.inputs["To Min"].default_value = 0.34
    rough.inputs["To Max"].default_value = 0.16
    links.new(noise.outputs["Fac"], rough.inputs["Value"])
    links.new(rough.outputs["Result"], bsdf.inputs["Roughness"])
    bsdf.inputs["Metallic"].default_value = 1.0
    fine = nodes.new("ShaderNodeTexNoise")
    fine.inputs["Scale"].default_value = 140.0
    links.new(coord.outputs["Object"], fine.inputs["Vector"])
    bump = nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = 0.04
    links.new(fine.outputs["Fac"], bump.inputs["Height"])
    links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


BRASS = brass("latao")
groups = {"base": [], "beam": [], "pan_l": [], "pan_r": [], "chain": [], "chain_all": []}


def put(obj, group, smooth=True):
    obj.data.materials.append(BRASS)
    if smooth and hasattr(obj.data, "shade_smooth"):
        obj.data.shade_smooth()
    groups[group].append(obj)
    return obj


def lathe(name, profile, group, at=(0, 0, 0), steps=72):
    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()
    verts = [bm.verts.new((r, 0, z)) for r, z in profile]
    for a, b in zip(verts, verts[1:]):
        bm.edges.new((a, b))
    bmesh.ops.spin(bm, geom=bm.verts[:] + bm.edges[:], cent=(0, 0, 0), axis=(0, 0, 1), angle=math.tau, steps=steps, use_duplicate=False)
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=1e-4)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    obj.location = at
    scene.collection.objects.link(obj)
    return put(obj, group)


def torus(name, major, minor, at, rotation, group, scale=(1, 1, 1)):
    bpy.ops.mesh.primitive_torus_add(major_radius=major, minor_radius=minor, major_segments=40, minor_segments=12, location=at, rotation=rotation)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = scale
    return put(obj, group)


def sphere(name, radius, at, group, scale=(1, 1, 1)):
    bpy.ops.mesh.primitive_uv_sphere_add(radius=radius, segments=40, ring_count=20, location=at)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = scale
    return put(obj, group)


# ---- pé e coluna ----
lathe("pe", [
    (0, 0), (1.32, 0), (1.36, 0.07), (1.3, 0.14), (1.18, 0.18), (1.22, 0.24), (1.12, 0.3), (0.96, 0.4),
    (0.8, 0.55), (0.62, 0.72), (0.5, 0.86), (0.36, 0.96), (0.4, 1.02), (0.3, 1.1), (0.2, 1.18),
    (0.3, 1.3), (0.34, 1.42), (0.24, 1.54), (0.16, 1.64), (0.16, 2.3), (0.23, 2.38), (0.27, 2.46),
    (0.19, 2.56), (0.14, 2.66), (0.14, 3.0), (0.2, 3.08), (0.26, 3.18), (0.2, 3.26), (0.0, 3.3),
], "base")
for z in (1.9, 2.05):
    torus("anel%.2f" % z, 0.17, 0.035, (0, 0, z), (0, 0, 0), "base")
# O garfo no topo, por onde o travessão passa.
torus("garfo", 0.3, 0.05, (0, 0, PIVOT_Z + 0.28), (math.pi / 2, 0, 0), "base")
lathe("ponta", [(0, PIVOT_Z + 0.55), (0.1, PIVOT_Z + 0.55), (0.12, PIVOT_Z + 0.62), (0.05, PIVOT_Z + 0.75), (0, PIVOT_Z + 0.82)], "base")

# ---- travessão ----
curve = bpy.data.curves.new("travessao", "CURVE")
curve.dimensions = "3D"
curve.bevel_depth = 0.1
curve.bevel_resolution = 6
curve.use_fill_caps = True
spline = curve.splines.new("BEZIER")
xs = [-ARM, -1.6, -0.7, 0.0, 0.7, 1.6, ARM]
spline.bezier_points.add(len(xs) - 1)
for point, x in zip(spline.bezier_points, xs):
    t = abs(x) / ARM
    point.co = (x, 0, PIVOT_Z + 0.16 * t ** 2.4)
    point.handle_left_type = point.handle_right_type = "AUTO"
    point.radius = 1.8 - 0.85 * t
obj = bpy.data.objects.new("travessao", curve)
scene.collection.objects.link(obj)
put(obj, "beam", smooth=False)
sphere("eixo", 0.2, (0, 0, PIVOT_Z), "beam")
for x in (-1.1, 1.1, -1.75, 1.75):
    sphere("conta", 0.075, (x, 0, PIVOT_Z + 0.16 * (abs(x) / ARM) ** 2.4), "beam")
for side in (-1, 1):
    torus("gancho", 0.1, 0.028, (side * ARM, 0, HOOK.z + 0.03), (math.pi / 2, 0, 0), "beam")
    sphere("ponta", 0.09, (side * ARM, 0, PIVOT_Z + 0.16), "beam")

# ---- pratos ----
pan_profile = [(0, -0.36), (0.5, -0.34), (0.85, -0.26), (1.05, -0.08), (PAN_R, 0.04), (PAN_R - 0.04, 0.09), (PAN_R - 0.1, 0.01),
               (0.8, -0.17), (0.4, -0.26), (0, -0.29)]
LUGS = []
for side, group in ((-1, "pan_l"), (1, "pan_r")):
    center = Vector((side * ARM, 0, PAN_Z))
    lathe(group, pan_profile, group, at=tuple(center))
    for k in range(3):
        angle = math.radians(90 + 120 * k)
        spot = center + Vector((math.cos(angle) * PAN_R, math.sin(angle) * PAN_R, 0.07))
        torus("argola", 0.065, 0.02, tuple(spot), (math.pi / 2, 0, angle), group)
        LUGS.append((side, spot))

# ---- correntes ----
link_mesh = None


def make_chain(start, end, group):
    global link_mesh
    direction = end - start
    count = max(int(direction.length / 0.115), 2)
    quat = direction.normalized().to_track_quat("Z", "Y")
    for i in range(count):
        spot = start + direction * ((i + 0.5) / count)
        bpy.ops.mesh.primitive_torus_add(major_radius=0.055, minor_radius=0.017, major_segments=24, minor_segments=8, location=spot)
        link = bpy.context.active_object
        link.scale = (1.0, 0.7, 1.5)
        link.rotation_mode = "QUATERNION"
        link.rotation_quaternion = quat @ Euler((math.pi / 2, 0, (math.pi / 2) * (i % 2)), "XYZ").to_quaternion()
        put(link, group)


for side, spot in LUGS:
    make_chain(Vector((side * ARM, 0, HOOK.z)), spot, "chain_all")
make_chain(Vector((0, 0, 0)), Vector((0, 0, 1.4)), "chain")

# ---- luz, câmera, mundo ----
scene.render.engine = "CYCLES"
scene.cycles.device = "CPU"
scene.cycles.samples = 72
scene.cycles.use_denoising = True
scene.render.film_transparent = True
scene.view_settings.view_transform = "Standard"
scene.render.image_settings.file_format = "PNG"
scene.render.image_settings.color_mode = "RGBA"
RES = (1640, 1000)
scene.render.resolution_x, scene.render.resolution_y = RES
scene.render.resolution_percentage = 100

world = bpy.data.worlds.new("mundo")
scene.world = world
world.use_nodes = True
wn = world.node_tree.nodes
wl = world.node_tree.links
coord = wn.new("ShaderNodeTexCoord")
sep = wn.new("ShaderNodeSeparateXYZ")
ramp = wn.new("ShaderNodeValToRGB")
ramp.color_ramp.elements[0].position = 0.3
ramp.color_ramp.elements[0].color = (0.16, 0.1, 0.07, 1)
ramp.color_ramp.elements[1].position = 0.9
ramp.color_ramp.elements[1].color = (1.0, 0.82, 0.55, 1)
mapper = wn.new("ShaderNodeMapRange")
mapper.inputs["From Min"].default_value = -1.0
mapper.inputs["From Max"].default_value = 1.0
wl.new(coord.outputs["Generated"], sep.inputs["Vector"])
wl.new(sep.outputs["Z"], mapper.inputs["Value"])
wl.new(mapper.outputs["Result"], ramp.inputs["Fac"])
wl.new(ramp.outputs["Color"], wn["Background"].inputs["Color"])
wn["Background"].inputs["Strength"].default_value = 1.1


def light(name, kind, at, energy, color, size):
    data = bpy.data.lights.new(name, kind)
    data.energy = energy
    data.color = color
    if kind == "AREA":
        data.size = size
    obj = bpy.data.objects.new(name, data)
    obj.location = at
    scene.collection.objects.link(obj)
    direction = Vector((0, 0, 2.2)) - Vector(at)
    obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()


light("chave", "AREA", (-6, -7, 9), 520, (1.0, 0.72, 0.4), 5)
light("recorte", "AREA", (6, 5, 6), 380, (0.55, 0.62, 0.9), 4)
light("frente", "AREA", (3, -9, 3), 140, (1.0, 0.8, 0.55), 6)

camera_data = bpy.data.cameras.new("camera")
camera_data.type = "ORTHO"
camera_data.ortho_scale = 8.2
camera = bpy.data.objects.new("camera", camera_data)
scene.collection.objects.link(camera)
scene.camera = camera
ELEVATION = math.radians(46)
target = Vector((0, 0, 1.75))
camera.location = target + Vector((0, -math.cos(ELEVATION), math.sin(ELEVATION))) * 30
camera.rotation_euler = (target - camera.location).to_track_quat("-Z", "Y").to_euler()


bpy.context.view_layer.update() # a câmera precisa estar posicionada antes de projetar pontos


def pixel(point):
    view = world_to_camera_view(scene, camera, Vector(point))
    return [round(view.x * RES[0], 1), round((1.0 - view.y) * RES[1], 1)]


meta = {
    "px_por_unidade": RES[0] / camera_data.ortho_scale,
    "eixo": pixel((0, 0, PIVOT_Z)),
    "gancho_esq": pixel((-ARM, 0, HOOK.z)),
    "gancho_dir": pixel((ARM, 0, HOOK.z)),
    "prato_esq": pixel((-ARM, 0, PAN_Z)),
    "prato_dir": pixel((ARM, 0, PAN_Z)),
    "argolas_esq": [pixel(p) for s, p in LUGS if s < 0],
    "argolas_dir": [pixel(p) for s, p in LUGS if s > 0],
    "corrente_topo": pixel((0, 0, 1.4)),
    "corrente_base": pixel((0, 0, 0)),
}
with open(out + "/balanca_meta.json", "w") as handle:
    json.dump(meta, handle, indent=1)

passes = {
    "base": ["base"], "braco": ["beam"], "prato_esq": ["pan_l"], "prato_dir": ["pan_r"],
    "corrente": ["chain"], "tudo": ["base", "beam", "pan_l", "pan_r", "chain_all"],
}
every = [o for group in groups.values() for o in group]
only = sys.argv[sys.argv.index("--") + 2:] # opcional: só estas peças
if only:
    passes = {k: v for k, v in passes.items() if k in only}
for name, shown in passes.items():
    visible = {o for g in shown for o in groups[g]}
    for obj in every:
        obj.hide_render = obj not in visible
    scene.render.filepath = "%s/p_%s.png" % (out, name)
    bpy.ops.render.render(write_still=True)
    print("renderizado", name)
for obj in every:
    obj.hide_render = False
bpy.ops.wm.save_as_mainfile(filepath=out + "/balanca.blend")
