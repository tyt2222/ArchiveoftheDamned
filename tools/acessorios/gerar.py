# Gera os anéis da mão (formato de aliança larga e reta, bordas chanfradas), com textura própria de metal escovado e
# riscado, e uma folha de amostras.
# blender --background --python tools/acessorios/gerar.py -- art/acessorios folha.png
# Medidas na escala do modelo das mãos (dedo médio ~0.2). Eixo Z = eixo do dedo, topo do anel = +Y.
import os, sys, math, random
import bmesh, bpy, numpy as np

out_dir, sheet = [os.path.abspath(a) for a in sys.argv[sys.argv.index("--") + 1:][:2]]
os.makedirs(out_dir, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)

# nome, material, cor base (0-1), largura, espessura, escurecimento nos riscos, riscos, tem pedra
RINGS = [
    ("anel_prata", "prata", (0.74, 0.75, 0.78), 0.0125, 0.0034, 0.30, 70, None),
    ("anel_ouro", "ouro", (0.90, 0.68, 0.22), 0.0095, 0.0030, 0.35, 50, None),
    ("anel_prata_velha", "prata", (0.52, 0.53, 0.57), 0.0075, 0.0030, 0.45, 110, (0.78, 0.06, 0.08)),
]
W, H = 1024, 256  # a textura dá a volta no anel (W) e percorre o perfil (H)


def stretch(small, height, width):
    """Amplia um ruído pequeno para (height, width) com interpolação linear, as bordas se emendando na volta."""
    sh, sw = small.shape
    ys = np.linspace(0, sh - 1, height)
    xs = np.linspace(0, sw, width, endpoint=False)
    rows = np.array([np.interp(ys, np.arange(sh), small[:, i]) for i in range(sw)]).T  # (height, sw)
    wrapped = np.concatenate([rows, rows[:, :1]], axis=1)
    return np.array([np.interp(xs, np.arange(sw + 1), wrapped[r]) for r in range(height)])


def texture(name, base, dark, scratches, seed):
    rng = np.random.default_rng(seed)
    random.seed(seed)
    # Escovado: ruído esticado ao longo da volta do anel, mais ruído fino de grão e manchas largas.
    streak = stretch(rng.random((H, 24)), H, W)
    broad = stretch(rng.random((6, 12)), H, W)
    grain = rng.random((H, W))
    shade = 0.76 + 0.14 * streak + 0.10 * broad + 0.05 * grain
    arr = np.array(base)[None, None, :] * shade[..., None]
    # Riscos finos, claros e escuros, em direções soltas.
    for _ in range(scratches):
        x, y = random.uniform(0, W), random.uniform(0, H)
        length, angle = random.uniform(20, 160), random.gauss(0, 0.5)
        steps = int(length)
        xs = ((x + np.arange(steps) * math.cos(angle)) % W).astype(int)
        ys = np.clip((y + np.arange(steps) * math.sin(angle)), 0, H - 1).astype(int)
        if random.random() < 0.6:
            arr[ys, xs] = arr[ys, xs] * 0.7 + 0.3
        else:
            arr[ys, xs] *= 1.0 - dark * 0.6
    # Desgaste nas quinas do perfil (eixo v) e manchas escuras.
    v = np.linspace(0, 1, H)[:, None]
    wear = np.clip(1.0 - np.minimum.reduce([abs(v - c) for c in (0.0, 0.16, 0.5, 0.84, 1.0)]) / 0.025, 0, 1)
    arr = arr + wear[..., None] * 0.10
    blot = stretch(rng.random((8, 16)), H, W)
    arr = arr * (1.0 - dark * 0.9 * np.clip(blot - 0.55, 0, 1)[..., None])
    path = os.path.join(out_dir, "textura_" + name + ".png")
    img = bpy.data.images.new("tmp_" + name, W, H, alpha=False)
    rgba = np.concatenate([np.clip(arr, 0, 1), np.ones((H, W, 1))], axis=2)
    img.pixels.foreach_set(np.ascontiguousarray(rgba[::-1]).astype(np.float32).ravel())  # a imagem do Blender começa de baixo
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()
    return path


def ring_mesh(name, width, thick, radius=0.0172):
    h, b = width / 2, thick * 0.22
    ri, ro = radius, radius + thick
    profile = [(ri, -h + b), (ri + b, -h), (ro - b, -h), (ro, -h + b), (ro, h - b), (ro - b, h), (ri + b, h), (ri, h - b)]
    lengths = [math.dist(profile[i], profile[(i + 1) % len(profile)]) for i in range(len(profile))]
    cum = np.concatenate([[0], np.cumsum(lengths)])
    cum /= cum[-1]
    bm = bmesh.new()
    verts = [bm.verts.new((r, 0, z)) for r, z in profile]
    edges = [bm.edges.new((verts[i], verts[(i + 1) % len(verts)])) for i in range(len(verts))]
    bmesh.ops.spin(bm, geom=verts + edges, cent=(0, 0, 0), axis=(0, 0, 1), angle=math.tau, steps=64, use_merge=True)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-6)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    uv = bm.loops.layers.uv.new("UVMap")
    for face in bm.faces:
        us = []
        for loop in face.loops:
            x, y, z = loop.vert.co
            us.append(math.atan2(y, x) / math.tau % 1.0)
        if max(us) - min(us) > 0.5:
            us = [u + 1.0 if u < 0.5 else u for u in us]
        for loop, u in zip(face.loops, us):
            r = math.hypot(loop.vert.co.x, loop.vert.co.y)
            k = min(range(len(profile)), key=lambda i: (profile[i][0] - r) ** 2 + (profile[i][1] - loop.vert.co.z) ** 2)
            loop[uv].uv = (u, cum[k])
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    return obj, ro


def metal(name, image_path, rough):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nodes = m.node_tree.nodes
    tex = nodes.new("ShaderNodeTexImage")
    tex.image = bpy.data.images.load(image_path)
    bsdf = nodes["Principled BSDF"]
    m.node_tree.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Metallic"].default_value = 0.9
    bsdf.inputs["Roughness"].default_value = rough
    return m


def smooth(obj):
    for p in obj.data.polygons:
        p.use_smooth = True


items = []
for k, (name, mat_name, color, width, thick, dark, scratches, stone) in enumerate(RINGS):
    obj, outer = ring_mesh(name, width, thick)
    path = texture(name, color, dark, scratches, 7 + k)
    obj.data.materials.append(metal(mat_name, path, 0.42))
    smooth(obj)
    parts = [obj]
    if stone:
        # Pedra baixa, engastada no meio do aro (material "gema", cor lisa).
        bpy.ops.mesh.primitive_uv_sphere_add(radius=0.0048, location=(0, outer - 0.0006, 0), segments=24, ring_count=12)
        gem = bpy.context.active_object
        gem.scale = (1.0, 0.45, 1.25)
        gm = bpy.data.materials.new("gema")
        gm.use_nodes = True
        gm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (*stone, 1)
        gm.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.15
        gem.data.materials.append(gm)
        bpy.context.view_layer.objects.active = gem
        bpy.ops.object.transform_apply(scale=True)
        bpy.ops.object.shade_smooth()
        parts.append(gem)
    root = bpy.data.objects.new(name + "_raiz", None)
    bpy.context.scene.collection.objects.link(root)
    for p in parts:
        p.parent = root
    items.append(root)
    bpy.ops.object.select_all(action="DESELECT")
    for p in parts:
        p.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(out_dir, name + ".glb"), export_format="GLB", use_selection=True, export_yup=True)

# Folha de amostras, com um céu em faixas para o metal refletir
scene = bpy.context.scene
world = bpy.data.worlds.new("w")
world.use_nodes = True
nt = world.node_tree
coord, sep, ramp, bg = nt.nodes.new("ShaderNodeTexCoord"), nt.nodes.new("ShaderNodeSeparateXYZ"), nt.nodes.new("ShaderNodeValToRGB"), nt.nodes["Background"]
nt.links.new(coord.outputs["Generated"], sep.inputs["Vector"])
nt.links.new(sep.outputs["Z"], ramp.inputs["Fac"])
nt.links.new(ramp.outputs["Color"], bg.inputs["Color"])
ramp.color_ramp.elements[0].color = (0.02, 0.02, 0.025, 1)
ramp.color_ramp.elements[1].color = (1.0, 0.95, 0.85, 1)
ramp.color_ramp.elements[1].position = 0.7
mid = ramp.color_ramp.elements.new(0.42)
mid.color = (0.6, 0.55, 0.5, 1)
bg.inputs["Strength"].default_value = 1.6
scene.world = world
scene.render.engine = "BLENDER_EEVEE"
scene.view_settings.view_transform = "Standard"
cam_data = bpy.data.cameras.new("c")
cam_data.type = "ORTHO"
cam_data.ortho_scale = 0.21
cam = bpy.data.objects.new("c", cam_data)
cam.location = (0.065, 0, 1)
scene.collection.objects.link(cam)
scene.camera = cam
light = bpy.data.lights.new("l", "AREA")
light.energy, light.size = 3.0, 0.5
lo = bpy.data.objects.new("l", light)
lo.location = (0.1, 0.4, 0.6)
lo.rotation_euler = (math.radians(30), 0, 0)
scene.collection.objects.link(lo)
for k, it in enumerate(items):
    it.location = (k * 0.065, 0, 0)
    it.rotation_euler = (math.radians(-58), math.radians(22), math.radians(-10))
scene.render.film_transparent = False
scene.render.resolution_x, scene.render.resolution_y = 1600, 520
scene.render.filepath = sheet
bpy.ops.render.render(write_still=True)
print("FOLHA", sheet)
