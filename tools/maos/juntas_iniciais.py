"""Ponto de partida das juntas de uma mão nova: leva as juntas de uma mão já ajustada (o molde) para a malha nova,
alinhando os eixos principais das duas e esticando cada eixo pelo tamanho relativo. É só um chute inicial: o resto
se acerta no editor de ossos (tools/maos/editor_mao.gd). Uso:
blender --background --python tools/maos/juntas_iniciais.py -- <modelo novo (.fbx ou .glb)> <modelo do molde> <juntas do molde.json> <saida.json> [dedos=x,y,z] [dorso=x,y,z] [recorte=eixo,min,max]
As três últimas opções são em coordenadas do Blender, com o modelo como ele é importado: dedos = para onde apontam os
dedos, dorso = para onde olha o dorso da mão, recorte = só usa os vértices com a coordenada do eixo (0, 1 ou 2) entre
min e max para achar os eixos (serve para deixar de fora uma manga grossa)."""
import json
import sys
import bpy
import numpy as np

args = sys.argv[sys.argv.index("--") + 1:]
src, mold_src, mold_json, out_json = args[:4]
options = dict(a.split("=", 1) for a in args[4:])


def import_mesh(path):
    before = set(bpy.data.objects)
    if path.lower().endswith(".fbx"):
        bpy.ops.import_scene.fbx(filepath=path)
    else:
        bpy.ops.import_scene.gltf(filepath=path)
    mesh = [o for o in bpy.data.objects if o not in before and o.type == "MESH"][0]
    verts = np.array([mesh.matrix_world @ v.co for v in mesh.data.vertices])
    for o in [o for o in bpy.data.objects if o not in before]:
        bpy.data.objects.remove(o)
    return verts


def frame(verts, crop=None):
    full = verts
    if crop:
        axis, low, high = int(crop[0]), float(crop[1]), float(crop[2])
        verts = verts[(verts[:, axis] >= low) & (verts[:, axis] <= high)]
    center = verts.mean(0)
    _, _, basis = np.linalg.svd(verts - center, full_matrices=False)
    spread = ((verts - center) @ basis.T).std(0)
    return center, basis, spread, full


bpy.ops.wm.read_factory_settings(use_empty=True)
mold_c, mold_b, mold_s, mold_all = frame(import_mesh(mold_src))
new_c, new_b, new_s, new_all = frame(import_mesh(src), options["recorte"].split(",") if "recorte" in options else None)
if "dedos" in options and "dorso" in options:
    fingers = np.array([float(x) for x in options["dedos"].split(",")])
    back = np.array([float(x) for x in options["dorso"].split(",")])
    # Os eixos do molde são: do dedo para o braço, a largura e o dorso. Acha os equivalentes na malha nova.
    arm_i = int(np.argmax(np.abs(new_b @ fingers)))
    back_i = max((i for i in range(3) if i != arm_i), key=lambda i: abs(new_b[i] @ back))
    width_i = 3 - arm_i - back_i
    order = [arm_i, width_i, back_i]
    new_b, new_s = new_b[order], new_s[order]
    if new_b[0] @ fingers > 0:
        new_b[0] = -new_b[0]
    if new_b[2] @ back < 0:
        new_b[2] = -new_b[2]
    if np.linalg.det(new_b) * np.linalg.det(mold_b) < 0:
        new_b[1] = -new_b[1]
else:
    for i in range(3):  # os mesmos sentidos dos eixos do molde: as duas malhas nascem com a mão na mesma posição
        if new_b[i] @ mold_b[i] < 0:
            new_b[i] = -new_b[i]
    if np.linalg.det(new_b) * np.linalg.det(mold_b) < 0:
        new_b[2] = -new_b[2]
ratio = new_s / mold_s
anchor = None
if "dedos" in options:
    # Com manga ou corte diferente, o comprimento do braço não serve de escala: o tamanho vem da largura e da
    # espessura, e as juntas se ancoram na ponta dos dedos (a extremidade dos dedos nas duas malhas).
    ratio[0] = np.sqrt(ratio[1] * ratio[2])
    mold_tip = ((mold_all - mold_c) @ mold_b[0]).min()  # o eixo 0 aponta para o braço: a ponta dos dedos é o mínimo
    new_tip = ((new_all - new_c) @ new_b[0]).min()
    anchor = (mold_tip, new_tip)
print("ESCALAS", ratio)


def to_blender(p):
    return np.array([p[0], -p[2], p[1]])


def to_gl(v):
    return [round(float(v[0]), 5), round(float(v[2]), 5), round(float(-v[1]), 5)]


def move(p):
    local = (to_blender(p) - mold_c) @ mold_b.T
    if anchor:
        local[0] = (local[0] - anchor[0]) * ratio[0] + anchor[1]
        local[1:] = local[1:] * ratio[1:]
        return to_gl(new_c + local @ new_b)
    return to_gl(new_c + (local * ratio) @ new_b)


with open(mold_json) as f:
    data = json.load(f)
out = {k: ([move(q) for q in v] if isinstance(v[0], list) else move(v)) for k, v in data.items()}
with open(out_json, "w") as f:
    json.dump(out, f, indent=1)
print("JUNTAS INICIAIS GRAVADAS", out_json)
