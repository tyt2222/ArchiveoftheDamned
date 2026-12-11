"""Monta o livro no Blender e exporta art/livro/livro.glb.

Rodar na pasta do projeto, depois de texturas.py:
  blender --background --factory-startup --python tools/livro/modelo.py

O livro está deitado: X é a largura (a lombada em X=0), Y a altura da página e Z a espessura.
O jogo move as peças pelo nome: Capa, Lombada e PaginasEsq.
"""
import math
from pathlib import Path

import bpy
import bmesh

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / "art/livro/fonte"

COVER_W, COVER_H, COVER_T = 5.5, 6.7, 0.14
PAGE_W, PAGE_H, PAGE_BASE = 5.3, 6.3, 0.14
HINGE_Z = 0.74  # meio da capa da frente, fechada


def linear(rgb):
    def one(c):
        c /= 255.0
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
    return tuple(one(c) for c in rgb) + (1.0,)


def material(name, color=(255, 255, 255), rough=0.8, metal=0.0, picture=None, normal=None):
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
        tree.links.new(image.outputs["Color"], bend.inputs["Color"])
        tree.links.new(bend.outputs["Normal"], shader.inputs["Normal"])
    return made


def add(name, mesh, at=(0, 0, 0), parent=None):
    thing = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(thing)
    thing.location = at
    if parent:
        thing.parent = parent
    return thing


def slab(name, x0, x1, y0, y1, z0, z1, bevel, outside, at=(0, 0, 0), parent=None, inside=None):
    """Uma placa de cantos arredondados, com o couro projetado por cima."""
    work = bmesh.new()
    bmesh.ops.create_cube(work, size=1.0)
    for v in work.verts:
        v.co.x = x1 if v.co.x > 0 else x0
        v.co.y = y1 if v.co.y > 0 else y0
        v.co.z = z1 if v.co.z > 0 else z0
    bmesh.ops.bevel(work, geom=list(work.edges), offset=bevel, segments=4, profile=0.5, affect="EDGES")
    work.normal_update()
    layer = work.loops.layers.uv.new("UVMap")
    for face in work.faces:
        if inside is not None and face.normal.z < -0.9:
            face.material_index = 1
        for loop in face.loops:
            loop[layer].uv = ((loop.vert.co.x - x0) / COVER_W, (loop.vert.co.y - y0) / COVER_H)
    mesh = bpy.data.meshes.new(name)
    work.to_mesh(mesh)
    work.free()
    mesh.materials.append(outside)
    if inside is not None:
        mesh.materials.append(inside)
    return add(name, mesh, at, parent)


def page_top(u):
    """Altura da folha de cima: afunda na lombada, incha e desce até a beirada."""
    return 0.60 - 0.22 * math.exp(-u / 0.06) + 0.07 * math.exp(-((u - 0.2) / 0.18) ** 2) - 0.03 * u


def pages(name, side, paper, edge):
    """O bloco de folhas de um lado. side = 1 à direita da lombada, -1 à esquerda."""
    steps = 48
    points, faces, uvs, kinds = [], [], [], []
    for i in range(steps + 1):
        u = i / steps
        x = side * (0.02 + u * (PAGE_W - 0.02))
        # A beirada de fora recua um pouco, como um maço de folhas folheado.
        top = page_top(u) - PAGE_BASE
        points += [(x, -PAGE_H / 2, top), (x, PAGE_H / 2, top), (x, -PAGE_H / 2, 0.0), (x, PAGE_H / 2, 0.0)]

    def quad(corners, coords, kind):
        if side < 0:
            corners, coords = corners[::-1], coords[::-1]
        faces.append(corners)
        uvs.append(coords)
        kinds.append(kind)

    for i in range(steps):
        a, b = i * 4, (i + 1) * 4
        u0, u1 = i / steps, (i + 1) / steps
        h0, h1 = page_top(u0) - PAGE_BASE, page_top(u1) - PAGE_BASE
        quad([a, b, b + 1, a + 1], [(u0, 0), (u1, 0), (u1, 1), (u0, 1)], 0)
        quad([a + 2, b + 2, b, a], [(u0 * 4, 0), (u1 * 4, 0), (u1 * 4, h1 * 2), (u0 * 4, h0 * 2)], 1)
        quad([b + 3, a + 3, a + 1, b + 1], [(u1 * 4, 0), (u0 * 4, 0), (u0 * 4, h0 * 2), (u1 * 4, h1 * 2)], 1)
    end = steps * 4
    h = page_top(1.0) - PAGE_BASE
    quad([end + 2, end + 3, end + 1, end], [(0, 0), (4, 0), (4, h * 2), (0, h * 2)], 1)

    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(points, [], faces)
    mesh.materials.append(paper)
    mesh.materials.append(edge)
    layer = mesh.uv_layers.new(name="UVMap")
    for polygon, coords, kind in zip(mesh.polygons, uvs, kinds):
        polygon.material_index = kind
        polygon.use_smooth = kind == 0
        for loop, uv in zip(polygon.loop_indices, coords):
            layer.data[loop].uv = uv
    return add(name, mesh, (0, 0, PAGE_BASE))


def prism(name, outline, z0, z1, look, parent):
    count = len(outline)
    points = [(x, y, z0) for x, y in outline] + [(x, y, z1) for x, y in outline]
    faces = [list(range(count))[::-1], [i + count for i in range(count)]]
    for i in range(count):
        j = (i + 1) % count
        faces.append([i, j, j + count, i + count])
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(points, [], faces)
    mesh.materials.append(look)
    return add(name, mesh, parent=parent)


bpy.ops.wm.read_factory_settings(use_empty=True)

leather = material("couro", rough=0.62, picture="capa.png", normal="capa_normal.png")
lining = material("forro", color=(44, 62, 52), rough=0.85)
paper = material("papel", rough=0.95, picture="papel.png")
edge = material("beirada", rough=0.95, picture="beirada.png")
brass = material("latao", color=(204, 160, 82), rough=0.34, metal=0.7)

slab("Contracapa", -0.06, COVER_W, -COVER_H / 2, COVER_H / 2, 0.0, COVER_T, 0.05, leather)
pages("PaginasDir", 1, paper, edge)
pages("PaginasEsq", -1, paper, edge)
slab("Lombada", -0.3, 0.06, -COVER_H / 2, COVER_H / 2, 0.0, HINGE_Z + COVER_T / 2, 0.16, leather)

cover = slab("Capa", -0.06, COVER_W, -COVER_H / 2, COVER_H / 2, -COVER_T / 2, COVER_T / 2, 0.05,
             leather, at=(0, 0, HINGE_Z), inside=lining)
top = COVER_T / 2

# Cantoneiras de latão do lado que abre.
for sy in (-1, 1):
    corner = (COVER_W + 0.02, sy * (COVER_H / 2 + 0.02))
    outline = [corner, (corner[0] - 0.85, corner[1]), (corner[0] - 0.66, corner[1] - sy * 0.14),
               (corner[0] - 0.22, corner[1] - sy * 0.22), (corner[0] - 0.14, corner[1] - sy * 0.66),
               (corner[0], corner[1] - sy * 0.85)]
    if sy > 0:
        outline = outline[::-1]
    prism("Cantoneira", outline, top - 0.02, top + 0.035, brass, cover)
    for offset in ((0.18, 0.18), (0.55, 0.1), (0.1, 0.55)):
        bpy.ops.mesh.primitive_uv_sphere_add(radius=0.05, segments=12, ring_count=6)
        rivet = bpy.context.object
        rivet.scale.z = 0.6
        rivet.data.materials.append(brass)
        rivet.parent = cover
        rivet.location = (corner[0] - offset[0], corner[1] - sy * offset[1], top + 0.04)

# A letra.
letter = bpy.data.curves.new("A", "FONT")
letter.body = "A"
letter.font = bpy.data.fonts.load(str(ROOT / "art/fontes/fell.ttf"))
letter.size = 4.1
letter.align_x = "CENTER"
letter.align_y = "CENTER"
letter.extrude = 0.04
letter.bevel_depth = 0.022
letter.bevel_resolution = 3
letter.offset = 0.008
text = add("Letra", letter, (2.95, 0.0, top + 0.05), cover)
text.data.materials.append(brass)
bpy.context.view_layer.update()
bpy.ops.object.select_all(action="DESELECT")
text.select_set(True)
bpy.context.view_layer.objects.active = text
bpy.ops.object.convert(target="MESH")
# O alinhamento da fonte não centra o desenho; centra pela caixa da malha.
mesh = bpy.context.object.data
xs = [v.co.x for v in mesh.vertices]
ys = [v.co.y for v in mesh.vertices]
for v in mesh.vertices:
    v.co.x -= (min(xs) + max(xs)) / 2
    v.co.y -= (min(ys) + max(ys)) / 2

bpy.ops.wm.save_as_mainfile(filepath=str(SOURCE / "livro.blend"))
bpy.ops.export_scene.gltf(filepath=str(ROOT / "art/livro/livro.glb"), export_format="GLB",
                          export_apply=True, export_yup=True)
print("modelo ok")
