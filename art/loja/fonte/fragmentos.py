# Cacos de vidro (Fragmentos), modelados por código. Rodar:
#   blender -b -P fragmentos.py -- <pasta de saída>
# Gera p_f0..p_f3.png, um caco por imagem, com a mesma câmera da balança.
import bpy, bmesh, math, random, sys
from mathutils import Vector

out = sys.argv[sys.argv.index("--") + 1]
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene

glass = bpy.data.materials.new("vidro")
glass.use_nodes = True
bsdf = glass.node_tree.nodes["Principled BSDF"]
bsdf.inputs["Base Color"].default_value = (0.55, 0.82, 0.86, 1)
bsdf.inputs["Roughness"].default_value = 0.015
bsdf.inputs["IOR"].default_value = 1.55
bsdf.inputs["Transmission Weight"].default_value = 1.0
bsdf.inputs["Emission Color"].default_value = (1.0, 0.6, 0.22, 1)
bsdf.inputs["Emission Strength"].default_value = 0.07


def shard(index):
    rng = random.Random(index * 97 + 5)
    count = rng.choice([5, 6, 7, 6])
    verts = []
    spike = rng.randrange(count)
    for i in range(count):
        angle = math.tau * i / count + rng.uniform(-0.25, 0.25)
        radius = rng.uniform(0.55, 0.95) * (1.9 if i == spike else 1.0)
        verts.append(Vector((math.cos(angle) * radius * 0.8, math.sin(angle) * radius, rng.uniform(-0.04, 0.04))))
    mesh = bpy.data.meshes.new("caco%d" % index)
    bm = bmesh.new()
    ring = [bm.verts.new(v) for v in verts]
    apex = bm.verts.new((rng.uniform(-0.12, 0.12), rng.uniform(-0.12, 0.12), rng.uniform(0.1, 0.2)))
    for i in range(count):
        bm.faces.new((ring[i], ring[(i + 1) % count], apex))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new("caco%d" % index, mesh)
    scene.collection.objects.link(obj)
    obj.data.materials.append(glass)
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    solid = obj.modifiers.new("espessura", "SOLIDIFY")
    solid.thickness = 0.1
    solid.offset = -1
    bevel = obj.modifiers.new("quina", "BEVEL")
    bevel.width = 0.012
    bevel.segments = 2
    bpy.ops.object.modifier_apply(modifier="espessura")
    bpy.ops.object.modifier_apply(modifier="quina")
    obj.rotation_euler = (rng.uniform(-0.2, 0.2), rng.uniform(-0.2, 0.2), rng.uniform(0, math.tau))
    return obj


shards = [shard(i) for i in range(4)]

scene.render.engine = "CYCLES"
scene.cycles.device = "CPU"
scene.cycles.samples = 96
scene.cycles.use_denoising = True
scene.cycles.transparent_max_bounces = 12
scene.render.film_transparent = True
scene.view_settings.view_transform = "Standard"
scene.render.image_settings.file_format = "PNG"
scene.render.image_settings.color_mode = "RGBA"
scene.render.resolution_x = scene.render.resolution_y = 512

world = bpy.data.worlds.new("mundo")
scene.world = world
world.use_nodes = True
wn = world.node_tree.nodes
wl = world.node_tree.links
coord = wn.new("ShaderNodeTexCoord")
sep = wn.new("ShaderNodeSeparateXYZ")
mapper = wn.new("ShaderNodeMapRange")
mapper.inputs["From Min"].default_value = -1.0
mapper.inputs["From Max"].default_value = 1.0
ramp = wn.new("ShaderNodeValToRGB")
ramp.color_ramp.elements[0].position = 0.25
ramp.color_ramp.elements[0].color = (0.03, 0.025, 0.03, 1)
ramp.color_ramp.elements[1].position = 0.9
ramp.color_ramp.elements[1].color = (0.22, 0.17, 0.14, 1)
wl.new(coord.outputs["Generated"], sep.inputs["Vector"])
wl.new(sep.outputs["Z"], mapper.inputs["Value"])
wl.new(mapper.outputs["Result"], ramp.inputs["Fac"])
wl.new(ramp.outputs["Color"], wn["Background"].inputs["Color"])
wn["Background"].inputs["Strength"].default_value = 0.9


def light(name, at, energy, color, size):
    data = bpy.data.lights.new(name, "AREA")
    data.energy = energy
    data.color = color
    data.size = size
    obj = bpy.data.objects.new(name, data)
    obj.location = at
    scene.collection.objects.link(obj)
    obj.rotation_euler = (-Vector(at)).to_track_quat("-Z", "Y").to_euler()


light("chave", (-4, -5, 7), 900, (1.0, 0.8, 0.55), 1.2)
light("recorte", (5, 4, 4), 700, (0.6, 0.8, 1.0), 1.0)
light("baixa", (0, -6, 1), 260, (1.0, 0.85, 0.7), 1.5)

cam_data = bpy.data.cameras.new("camera")
cam_data.type = "ORTHO"
cam_data.ortho_scale = 3.4
cam = bpy.data.objects.new("camera", cam_data)
scene.collection.objects.link(cam)
scene.camera = cam
elevation = math.radians(46)
cam.location = Vector((0, -math.cos(elevation), math.sin(elevation))) * 20
cam.rotation_euler = (-cam.location).to_track_quat("-Z", "Y").to_euler()

for i, obj in enumerate(shards):
    for other in shards:
        other.hide_render = other is not obj
    scene.render.filepath = "%s/p_f%d.png" % (out, i)
    bpy.ops.render.render(write_still=True)
    print("renderizado", i)
