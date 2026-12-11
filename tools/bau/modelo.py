"""Monta o baú no Blender e exporta art/bau/bau.glb.

Rodar na pasta do projeto, depois de texturas.py:
  blender --background --factory-startup --python tools/bau/modelo.py

Como um baú de verdade: fundo e quatro paredes de tábuas com espessura, oco por dentro, e uma
tampa que também é uma caixa rasa. A frente olha para -Y e a dobradiça fica atrás.
O jogo gira a peça "Tampa" para abrir. Também salva art/bau/fonte/bau.blend, com a tampa
abrindo entre os quadros 1 e 30, e duas imagens de conferência, se receber um caminho:
  blender ... --python tools/bau/modelo.py -- <pasta das imagens>
"""
import math
import random
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / "art/bau/fonte"
rng = random.Random(7)

W, D, H = 3.0, 2.0, 1.15   # corpo: largura, fundo, altura
T = 0.12                   # espessura das tábuas
GAP = 0.012                # fresta entre tábuas
LID_W, LID_D, LID_H = W + 0.08, D + 0.08, 0.5
STRAP_W, STRAP_T, STRAP_X = 0.34, 0.035, 0.86
WOOD_SCALE = 2.0           # unidades por repetição da textura


# ---- materiais ----


def linear(rgb):
    def one(c):
        c /= 255.0
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
    return tuple(one(c) for c in rgb) + (1.0,)


def material(name, color=(255, 255, 255), rough=0.8, metal=0.0, picture=None, normal=None, strength=1.0):
    made = bpy.data.materials.new(name)
    made.use_nodes = True
    tree = made.node_tree
    shader = next(n for n in tree.nodes if n.type == "BSDF_PRINCIPLED")
    shader.inputs["Base Color"].default_value = linear(color)
    shader.inputs["Roughness"].default_value = rough
    shader.inputs["Metallic"].default_value = metal
    if picture:
        image = tree.nodes.new("ShaderNodeTexImage")
        image.image = bpy.data.images.load(str(SOURCE / picture))
        tree.links.new(image.outputs["Color"], shader.inputs["Base Color"])
    if normal:
        image = tree.nodes.new("ShaderNodeTexImage")
        image.image = bpy.data.images.load(str(SOURCE / normal))
        image.image.colorspace_settings.name = "Non-Color"
        bend = tree.nodes.new("ShaderNodeNormalMap")
        bend.inputs["Strength"].default_value = strength
        tree.links.new(image.outputs["Color"], bend.inputs["Color"])
        tree.links.new(bend.outputs["Normal"], shader.inputs["Normal"])
    return made


# ---- peças ----


def link(name, mesh, at, parent):
    thing = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(thing)
    thing.location = at
    thing.parent = parent
    return thing


def board(name, size, at, outer, inner=None, toward=None, parent=None, bevel=0.012,
          tilt=(0.0, 0.0, 0.0), uv_shift=(0.0, 0.0), strap=False):
    """Uma tábua (ou chapa) de cantos chanfrados.

    O UV vem da posição, projetado pelo eixo da face, para o veio seguir de uma peça à outra.
    Com `inner` e `toward`, as faces viradas para `toward` (o meio do baú) usam `inner`.
    """
    work = bmesh.new()
    bmesh.ops.create_cube(work, size=1.0)
    for v in work.verts:
        v.co = Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2]))
    if bevel > 0:
        bmesh.ops.bevel(work, geom=list(work.edges), offset=bevel, segments=2, profile=0.5, affect="EDGES")
    work.normal_update()
    layer = work.loops.layers.uv.new("UVMap")
    centre = Vector(at)
    for face in work.faces:
        n = face.normal
        if inner is not None and toward is not None:
            middle = face.calc_center_median() + centre
            if n.dot(Vector(toward) - middle) > 0.02 and max(abs(n.x), abs(n.y), abs(n.z)) > 0.9:
                face.material_index = 1
        for loop in face.loops:
            c = loop.vert.co + centre
            if strap:
                along = loop.vert.co.z if abs(n.y) > 0.5 or abs(n.x) > 0.5 else loop.vert.co.y
                loop[layer].uv = (loop.vert.co.x / size[0] + 0.5, along / 0.9)
                continue
            if abs(n.z) >= abs(n.x) and abs(n.z) >= abs(n.y):
                uv = (c.x, c.y)
            elif abs(n.y) >= abs(n.x):
                uv = (c.x, c.z)
            else:
                uv = (c.y, c.z)
            loop[layer].uv = (uv[0] / WOOD_SCALE + uv_shift[0], uv[1] / WOOD_SCALE + uv_shift[1])
    mesh = bpy.data.meshes.new(name)
    work.to_mesh(mesh)
    work.free()
    mesh.materials.append(outer)
    if inner is not None:
        mesh.materials.append(inner)
    thing = link(name, mesh, at, parent)
    thing.rotation_euler = tilt
    return thing


def planks(name, size, at, count, axis, outer, inner, toward, parent=None):
    """Uma parede feita de `count` tábuas empilhadas ao longo de `axis` (0=x, 2=z)."""
    span = size[axis]
    each = (span - GAP * (count - 1)) / count
    start = at[axis] - span / 2 + each / 2
    for i in range(count):
        piece = list(size)
        piece[axis] = each
        spot = list(at)
        spot[axis] = start + i * (each + GAP)
        # Feito à mão: cada tábua um pouco fora do prumo e com seu próprio pedaço do veio.
        for k in range(3):
            if k != axis and size[k] == min(size):
                spot[k] += rng.uniform(-0.004, 0.004)
        board(f"{name}{i}", piece, spot, outer, inner, toward, parent, bevel=0.014,
              tilt=(rng.uniform(-0.004, 0.004), 0.0, rng.uniform(-0.003, 0.003)),
              uv_shift=(rng.uniform(0, 1), rng.uniform(0, 1)))


def dome(at, radius, look, parent=None, facing="-y", flat=0.55):
    """Rebite de cabeça redonda, meio afundado na peça."""
    bpy.ops.mesh.primitive_uv_sphere_add(radius=radius, segments=18, ring_count=9)
    ball = bpy.context.object
    ball.data.materials.append(look)
    axis = {"x": 0, "-x": 0, "y": 1, "-y": 1, "z": 2}[facing]
    scale = [1.0, 1.0, 1.0]
    scale[axis] = flat
    ball.scale = scale
    ball.location = at
    ball.parent = parent
    for p in ball.data.polygons:
        p.use_smooth = True
    return ball


def disc(at, radius, depth, look, parent=None, facing="-y", sides=28):
    bpy.ops.mesh.primitive_cylinder_add(radius=radius, depth=depth, vertices=sides)
    piece = bpy.context.object
    piece.data.materials.append(look)
    if facing in ("y", "-y"):
        piece.rotation_euler = (math.pi / 2, 0, 0)
    elif facing in ("x", "-x"):
        piece.rotation_euler = (0, math.pi / 2, 0)
    piece.location = at
    piece.parent = parent
    bevel = piece.modifiers.new("chanfro", "BEVEL")
    bevel.width = min(0.01, depth * 0.3)
    bevel.segments = 2
    for p in piece.data.polygons:
        p.use_smooth = True
    return piece


def tube(name, points, radius, look, parent=None):
    """Uma barra curva (alça): uma curva com espessura, virada malha."""
    curve = bpy.data.curves.new(name, "CURVE")
    curve.dimensions = "3D"
    curve.bevel_depth = radius
    curve.bevel_resolution = 4
    spline = curve.splines.new("BEZIER")
    spline.bezier_points.add(len(points) - 1)
    for point, spot in zip(spline.bezier_points, points):
        point.co = spot
        point.handle_left_type = "AUTO"
        point.handle_right_type = "AUTO"
    thing = bpy.data.objects.new(name, curve)
    bpy.context.collection.objects.link(thing)
    thing.parent = parent
    curve.materials.append(look)
    bpy.ops.object.select_all(action="DESELECT")
    thing.select_set(True)
    bpy.context.view_layer.objects.active = thing
    bpy.ops.object.convert(target="MESH")
    return bpy.context.object


# ---- montagem ----


bpy.ops.wm.read_factory_settings(use_empty=True)

wood = material("madeira", rough=0.74, picture="madeira.png", normal="madeira_normal.png", strength=0.8)
inside = material("interior", rough=0.88, picture="madeira_escura.png", normal="madeira_normal.png", strength=0.6)
leather = material("couro", rough=0.58, picture="couro.png")
brass = material("latao", color=(196, 152, 72), rough=0.32, metal=0.85)
old_brass = material("latao_velho", color=(118, 92, 50), rough=0.48, metal=0.8)

body = bpy.data.objects.new("Corpo", None)
bpy.context.collection.objects.link(body)
middle = (0.0, 0.0, H * 0.55)

# Fundo e paredes: a frente e o fundo cobrem as pontas das laterais.
board("Fundo", (W, D, T), (0, 0, T / 2), wood, inside, middle, body, bevel=0.016)
for side, name in ((-1, "Frente"), (1, "Tras")):
    planks(name, (W, T, H - T), (0, side * (D / 2 - T / 2), T + (H - T) / 2), 4, 2, wood, inside, middle, body)
for side, name in ((-1, "LadoEsq"), (1, "LadoDir")):
    planks(name, (T, D - 2 * T, H - T), (side * (W / 2 - T / 2), 0, T + (H - T) / 2), 4, 2, wood, inside, middle, body)

# Tampa: caixa rasa que gira na dobradiça. Pela origem passa o eixo, atrás e em cima.
lid = bpy.data.objects.new("Tampa", None)
bpy.context.collection.objects.link(lid)
lid.location = (0, D / 2 + 0.04, H)
lid_middle = (0.0, -LID_D / 2, LID_H * 0.3)
skirt = LID_H - T
planks("TampaTopo", (LID_W, LID_D, T), (0, -LID_D / 2, LID_H - T / 2), 4, 1, wood, inside, lid_middle, lid)
board("TampaFrente", (LID_W, T, skirt), (0, -LID_D + T / 2, skirt / 2), wood, inside, lid_middle, lid)
board("TampaTras", (LID_W, T, skirt), (0, -T / 2, skirt / 2), wood, inside, lid_middle, lid)
for side in (-1, 1):
    board("TampaLado", (T, LID_D - 2 * T, skirt), (side * (LID_W / 2 - T / 2), -LID_D / 2, skirt / 2), wood, inside, lid_middle, lid)

# Tiras de couro: por cima da tampa, descendo pela frente e por trás; no corpo, frente e fundo.
for sx in (-STRAP_X, STRAP_X):
    board("TiraTopo", (STRAP_W, LID_D + 2 * STRAP_T, STRAP_T), (sx, -LID_D / 2, LID_H + STRAP_T / 2), leather, parent=lid, bevel=0.01, strap=True)
    board("TiraFrenteTampa", (STRAP_W, STRAP_T, LID_H), (sx, -LID_D - STRAP_T / 2, LID_H / 2), leather, parent=lid, bevel=0.01, strap=True)
    board("TiraTrasTampa", (STRAP_W, STRAP_T, LID_H), (sx, STRAP_T / 2, LID_H / 2), leather, parent=lid, bevel=0.01, strap=True)
    board("TiraFrente", (STRAP_W, STRAP_T, H - 0.02), (sx, -D / 2 - STRAP_T / 2, H / 2), leather, parent=body, bevel=0.01, strap=True)
    board("TiraTras", (STRAP_W, STRAP_T, H - 0.02), (sx, D / 2 + STRAP_T / 2, H / 2), leather, parent=body, bevel=0.01, strap=True)
    for z in (0.26, 0.58, 0.9):
        dome((sx, -D / 2 - STRAP_T, z), 0.058, brass, body)
    for y in (-0.38, -LID_D / 2, -LID_D + 0.38):
        dome((sx, y, LID_H + STRAP_T), 0.058, brass, lid, facing="z")
    dome((sx, -LID_D - STRAP_T, LID_H * 0.5), 0.058, brass, lid)

# Cantoneiras de latão: nos quatro cantos de baixo do corpo e nos de cima da tampa.
for sx in (-1, 1):
    for sy in (-1, 1):
        cx, cy = sx * (W / 2), sy * (D / 2)
        for z in (0.17,):
            board("CantoFrente", (0.34, 0.025, 0.24), (cx - sx * 0.17, cy + sy * 0.0125, z), old_brass, parent=body, bevel=0.008)
            board("CantoLado", (0.025, 0.34, 0.24), (cx + sx * 0.0125, cy - sy * 0.17, z), old_brass, parent=body, bevel=0.008)
            dome((cx - sx * 0.22, cy + sy * 0.03, z), 0.05, brass, body, facing="y")
            dome((cx + sx * 0.03, cy - sy * 0.22, z), 0.05, brass, body, facing="x")
        lx, ly = sx * (LID_W / 2), -LID_D / 2 + sy * (LID_D / 2)
        board("CantoTampaTopo", (0.4, 0.4, 0.025), (lx - sx * 0.2, ly - sy * 0.2, LID_H + 0.0125), old_brass, parent=lid, bevel=0.008)
        board("CantoTampaFrente", (0.4, 0.025, LID_H * 0.7), (lx - sx * 0.2, ly + sy * 0.0125, LID_H * 0.62), old_brass, parent=lid, bevel=0.008)
        board("CantoTampaLado", (0.025, 0.4, LID_H * 0.7), (lx + sx * 0.0125, ly - sy * 0.2, LID_H * 0.62), old_brass, parent=lid, bevel=0.008)
        dome((lx - sx * 0.2, ly - sy * 0.2, LID_H + 0.03), 0.06, brass, lid, facing="z")
        dome((lx - sx * 0.24, ly + sy * 0.03, LID_H * 0.62), 0.05, brass, lid, facing="y")
        dome((lx + sx * 0.03, ly - sy * 0.24, LID_H * 0.62), 0.05, brass, lid, facing="x")
    # Os rebites grandes da base, na frente.
    dome((sx * (W / 2 - 0.2), -D / 2 - 0.005, 0.16), 0.12, brass, body, flat=0.6)
dome((0, -D / 2 - 0.005, 0.16), 0.12, brass, body, flat=0.6)

# Alças de latão nas laterais: uma chapa e o arco pendurado nela.
for sx in (-1, 1):
    x = sx * (W / 2 + 0.0125)
    board("AlcaChapa", (0.025, 0.56, 0.2), (x, 0, H * 0.66), old_brass, parent=body, bevel=0.008)
    for y in (-0.22, 0.22):
        dome((x + sx * 0.012, y, H * 0.66), 0.045, brass, body, facing="x")
    hx = sx * (W / 2 + 0.07)
    tube("Alca", [(hx, -0.2, H * 0.62), (hx, -0.2, H * 0.4), (hx, 0.2, H * 0.4), (hx, 0.2, H * 0.62)], 0.028, old_brass, body)

# Dobradiças atrás: uma chapa no corpo, outra na tampa e o pino entre elas.
for sx in (-1.0, 1.0):
    board("DobradicaCorpo", (0.36, 0.02, 0.24), (sx * 1.0, D / 2 + 0.05, H - 0.14), old_brass, parent=body, bevel=0.006)
    board("DobradicaTampa", (0.36, 0.02, 0.22), (sx * 1.0, 0.03, 0.12), old_brass, parent=lid, bevel=0.006)
    pin = disc((sx * 1.0, 0.04, 0.0), 0.035, 0.38, old_brass, lid, facing="x", sides=14)

# Aplica os chanfros, para o glTF levar a forma final.
for thing in list(bpy.data.objects):
    if thing.type == "MESH" and thing.modifiers:
        bpy.context.view_layer.objects.active = thing
        for modifier in list(thing.modifiers):
            bpy.ops.object.modifier_apply(modifier=modifier.name)

bpy.ops.export_scene.gltf(filepath=str(ROOT / "art/bau/bau.glb"), export_format="GLB",
                          export_apply=True, export_yup=True, export_animations=False)
print("modelo ok")

# ---- conferência: palco, luz e a tampa abrindo ----

OPEN = math.radians(-105)
lid.rotation_mode = "XYZ"
lid.rotation_euler = (0, 0, 0)
lid.keyframe_insert("rotation_euler", frame=1)
lid.rotation_euler = (OPEN, 0, 0)
lid.keyframe_insert("rotation_euler", frame=30)
scene = bpy.context.scene
scene.frame_start, scene.frame_end = 1, 40

bpy.ops.mesh.primitive_plane_add(size=30, location=(0, 0, 0))
table = bpy.context.object
table.name = "MesaConferencia"
table.data.materials.append(material("mesa", color=(52, 34, 24), rough=0.8))

bpy.ops.object.camera_add(location=(6.4, -8.6, 6.2))
camera = bpy.context.object
target = Vector((0, 0.2, 1.25))
camera.rotation_euler = (target - camera.location).to_track_quat("-Z", "Y").to_euler()
camera.data.lens = 46
scene.camera = camera
bpy.ops.object.light_add(type="SUN", rotation=(math.radians(50), math.radians(-20), math.radians(-35)))
bpy.context.object.data.energy = 3.0
bpy.context.object.data.color = (1.0, 0.92, 0.8)
bpy.ops.object.light_add(type="AREA", location=(-4, -3, 5))
bpy.context.object.data.energy = 400
bpy.context.object.data.size = 4
bpy.context.object.rotation_euler = (math.radians(40), math.radians(-35), 0)
world = bpy.data.worlds.new("mundo")
world.use_nodes = True
world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.08, 0.06, 0.05, 1.0)
world.node_tree.nodes["Background"].inputs["Strength"].default_value = 1.0
scene.world = world

scene.frame_set(30)
bpy.ops.wm.save_as_mainfile(filepath=str(SOURCE / "bau.blend"))

if "--" in sys.argv:
    out = Path(sys.argv[sys.argv.index("--") + 1])
    for engine in ("BLENDER_EEVEE", "BLENDER_EEVEE_NEXT", "CYCLES"):
        try:
            scene.render.engine = engine
            break
        except TypeError:
            continue
    if scene.render.engine == "CYCLES":
        scene.cycles.samples = 48
    scene.render.resolution_x, scene.render.resolution_y = 1280, 900
    scene.view_settings.view_transform = "Standard"
    for frame, name in ((1, "bau_fechado.png"), (30, "bau_aberto.png")):
        scene.frame_set(frame)
        scene.render.filepath = str(out / name)
        bpy.ops.render.render(write_still=True)
    print("imagens ok", scene.render.engine)
