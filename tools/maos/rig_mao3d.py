"""Monta um esqueleto na mão do modelo e calcula os pesos. Uso:
blender --background --python tools/maos/rig_mao3d.py -- tools/maos/fonte/faminto3d.fbx art/maos/faminto3d/faminto.glb art/maos/fonte/faminto3d.blend [art/maos/faminto3d/juntas.json]

As juntas vêm do JSON (editado no editor de ossos, tools/maos/editor_mao.gd). Sem o arquivo, o script mede
posições iniciais na malha e grava o JSON."""
import json
import os
import sys
import bpy
import numpy as np
from mathutils import Vector

args = sys.argv[sys.argv.index("--") + 1:]
src, out_glb, out_blend = args[:3]
out_json = args[3] if len(args) > 3 else os.path.join(os.path.dirname(out_glb), "juntas.json")
bpy.ops.wm.read_factory_settings(use_empty=True)
if src.lower().endswith(".glb"):
    bpy.ops.import_scene.gltf(filepath=src)
    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    mesh = next((o for o in meshes if o.name.endswith("part_0")), meshes[0])
    # Um modelo em partes (a parte 0 é a mão e as outras são as unhas) vira uma malha só, com as unhas num material "unha".
    nails_from_model = len(meshes) > 1
    if nails_from_model:
        nail_material = None
        for o in meshes:
            if o != mesh:
                if nail_material is None:
                    nail_material = o.data.materials[0]
                    nail_material.name = "unha"
                o.data.materials.clear()
                o.data.materials.append(nail_material)
        bpy.ops.object.select_all(action="DESELECT")
        for o in meshes:
            o.select_set(True)
        bpy.context.view_layer.objects.active = mesh
        bpy.ops.object.join()
    world = mesh.matrix_world.copy()
    mesh.parent = None
    mesh.matrix_world = world
    for o in [o for o in bpy.data.objects if o.type == "EMPTY"]:
        bpy.data.objects.remove(o)
    bpy.ops.object.select_all(action="DESELECT")
    mesh.select_set(True)
    bpy.context.view_layer.objects.active = mesh
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
else:
    nails_from_model = False
    bpy.ops.import_scene.fbx(filepath=src)
    mesh = [o for o in bpy.data.objects if o.type == "MESH"][0]
mesh.name = "Mao"
verts = np.array([mesh.matrix_world @ v.co for v in mesh.data.vertices])
center = verts.mean(0)
_, _, basis = np.linalg.svd(verts - center, full_matrices=False)
A, B, N = (Vector(basis[i]) for i in range(3))  # eixo do braço, largura, espessura (a palma)
C = Vector(center)
T = (verts - center) @ np.array(A)
D = (verts - center) @ np.array(N)
W = (verts - center) @ np.array(B)


def at(t, w):
    """Ponto no meio da espessura do modelo para a posição (t, w) da planta da mão."""
    near = ((T - t) ** 2 + (W - w) ** 2) < 0.03 ** 2
    d = D[near].mean() if near.any() else 0.0
    return C + A * t + B * w + N * d


# Pontos medidos na planta da mão (eixos: t ao longo do braço, w na largura).
FINGERS = {
    "indicador": ((-0.0975, -0.050), (-0.245, -0.0725)),
    "medio": ((-0.105, 0.015), (-0.2675, 0.0075)),
    "anelar": ((-0.095, 0.065), (-0.2325, 0.0825)),
    "minimo": ((-0.0575, 0.1025), (-0.1625, 0.135)),
}
THUMB = [(0.025, -0.100), (-0.030, -0.140), (-0.075, -0.165), (-0.1025, -0.1875)]
# Onde caem as duas juntas de cada dedo (fração do comprimento, da base à ponta), medidas nas dobras
# da malha: o dedo é desenhado com um vinco em cada junta, onde a densidade de vértices cai.
SMOOTH_PASSES = 3  # quantas vezes os pesos são misturados com os dos vizinhos
GEM_SATURATION, GEM_NOT_HUE = 0.45, (15.0, 70.0)  # joia = cor vívida cujo matiz não é de ouro nem de pele
WEB_RADIUS, WEB_PASSES = 0.09, 12  # área da base do polegar e quantas passadas extras de suavização ela recebe
THUMB_PALM, THUMB_ACROSS = 0.5, 0.85  # quanto o polegar fecha rumo à palma e rumo aos outros dedos
GOLD_SATURATION, GOLD_VALUE, GOLD_HUE = 0.3, 0.35, (26.0, 48.0)  # ouro: amarelado, mais claro e menos vermelho que o couro e a pele
SILVER_SATURATION, SILVER_VALUE = 0.25, 0.35  # prata: cinza claro, quase sem cor
METAL_SHARE = 0.3  # fração dos vértices de uma peça solta que decide se ela inteira é de metal
SPLITS = {"indicador": (0.50, 0.77), "medio": (0.46, 0.74), "anelar": (0.43, 0.755), "minimo": (0.41, 0.73)}



def from_gl(p):
    return Vector((p[0], -p[2], p[1]))  # glTF (y para cima) para o Blender (z para cima)


def to_gl(v):
    return [round(v.x, 5), round(v.z, 5), round(-v.y, 5)]


def line(base, tip):
    return [at(base[0] + (tip[0] - base[0]) * s, base[1] + (tip[1] - base[1]) * s) for s in (0.0, *SPLITS[name], 1.0)]


pts = {"cotovelo": at(0.75, 0.0), "pulso": at(0.14, 0.0), "nos": at(-0.07, 0.0)}
for name, (base, tip) in FINGERS.items():
    pts[name] = line(base, tip)
pts["polegar"] = [at(t, w) for t, w in THUMB]
# Ponto sobre o dorso da mão: a direção até ele diz para onde o dorso olha (o sinal pode precisar de conferência).
pts["dorso"] = (pts["pulso"] + pts["nos"]) * 0.5 + N * 0.1
if os.path.exists(out_json):
    with open(out_json) as f:
        saved = json.load(f)
    for key, value in saved.items():
        pts[key] = [from_gl(q) for q in value] if isinstance(value[0], list) else from_gl(value)
    if len(pts["polegar"]) == 3:  # JSON antigo, sem o osso da base do polegar (o metacarpo)
        pts["polegar"].insert(0, at(*THUMB[0]))
# Boneco articulado (pecas_de_boneco.txt ao lado do .glb): cada dedo é uma fila de peças rígidas, na ordem: bolinha do nó,
# tubo, bolinha, tubo, bolinha, ponta. As três juntas do dedo vão para o centro das três bolinhas, e cada peça fica presa
# inteira ao osso certo (nó e primeiro tubo no 1º, bolinha e tubo do meio no 2º, bolinha e ponta no 3º): o dedo só gira
# em volta das bolinhas, nada se deforma.
puppet_bones = []  # (centro da peça, osso)
puppet_mode = os.path.exists(os.path.join(os.path.dirname(out_glb), "pecas_de_boneco.txt"))
if puppet_mode:
    _, ids = np.unique(np.round(verts * 1e5).astype(np.int64), axis=0, return_inverse=True)
    ids = ids.reshape(-1)
    link = list(range(int(ids.max()) + 1))

    def find(a):
        while link[a] != a:
            link[a] = link[link[a]]
            a = link[a]
        return a

    for e in mesh.data.edges:
        link[find(ids[e.vertices[0]])] = find(ids[e.vertices[1]])
    group = np.array([find(i) for i in ids])
    sizes = np.bincount(group, minlength=len(link))
    parts = {g: verts[group == g].mean(0) for g in np.unique(group) if 40 <= sizes[g] <= 260}
    for name in FINGERS:
        chain = [np.array(q) for q in pts[name]]
        row = []
        for g, c in parts.items():
            nearest = None
            for k in range(3):
                seg = chain[k + 1] - chain[k]
                s = float(np.clip((c - chain[k]) @ seg / (seg @ seg), 0.0, 1.0))
                d = float(np.linalg.norm(c - (chain[k] + s * seg)))
                if nearest is None or d < nearest[0]:
                    nearest = (d, k + s)
            if nearest[0] < 0.032 and (nearest[1] > 0.0 or float(np.linalg.norm(c - chain[0])) < 0.032):
                row.append((nearest[1], g))
        row.sort()
        print("DEDO", name, [(round(a, 2), int(sizes[g])) for a, g in row])
        # Juntas: a bolinha maior perto da 1ª e da 2ª dobra (a do nó, na palma, é a primeira peça da fila).
        for joint, (low, high) in ((1, (0.9, 1.3)), (2, (1.85, 2.2))):
            candidates = [(sizes[g], g) for a, g in row if low <= a < high]
            if candidates:
                pts[name][joint] = Vector(parts[max(candidates)[1]])
            else:
                print("AVISO", name, "sem bolinha na junta", joint, "- fica onde está")
        if row:
            pts[name][0] = Vector(parts[row[0][1]])
        for a, g in row:
            puppet_bones.append((parts[g], name + ("_1" if a < 0.9 else "_2" if a < 1.9 else "_3")))
with open(out_json, "w") as f:
    json.dump({k: ([to_gl(q) for q in v] if isinstance(v, list) else to_gl(v)) for k, v in pts.items()}, f, indent=1)

# O dedo fecha para o lado oposto ao dorso. O sentido do eixo N da malha é arbitrário, então a direção do dorso vem das juntas.
DORSUM = (pts["dorso"] - (pts["pulso"] + pts["nos"]) * 0.5).normalized()

bpy.ops.object.armature_add(enter_editmode=True)
arm_obj = bpy.context.object
arm_obj.name = "EsqueletoMao"
arm = arm_obj.data
arm.name = "EsqueletoMao"
bones = arm.edit_bones
bones.remove(bones[0])


def bone(name, head, tail, parent=None, connect=False, roll=None):
    b = bones.new(name)
    b.head, b.tail = head, tail
    b.align_roll(DORSUM if roll is None else roll)  # o eixo X do osso fica na largura: girar em X fecha o dedo para a palma
    if parent:
        b.parent = bones[parent]
        b.use_connect = connect
    return b


bone("antebraco", pts["cotovelo"], pts["pulso"])
bone("mao", pts["pulso"], pts["nos"], "antebraco", True)
def hinge_roll(name, k):
    """Boneco: todas as dobras do dedo giram no mesmo eixo (largura do dedo), mesmo que um osso aponte meio de lado."""
    p = pts[name]
    along = (p[3] - p[0]).normalized()
    hinge = along.cross(DORSUM).normalized()
    d = (p[k + 1] - p[k]).normalized()
    side = (hinge - hinge.dot(d) * d).normalized()
    return side.cross(d)


for name in FINGERS:
    p = pts[name]
    bone(f"{name}_1", p[0], p[1], "mao", roll=hinge_roll(name, 0) if puppet_mode else None)
    bone(f"{name}_2", p[1], p[2], f"{name}_1", True, roll=hinge_roll(name, 1) if puppet_mode else None)
    bone(f"{name}_3", p[2], p[3], f"{name}_2", True, roll=hinge_roll(name, 2) if puppet_mode else None)
tp = pts["polegar"]
# O polegar fica de lado: ele fecha na diagonal, em direção à palma e aos outros dedos, e não reto para baixo.
across = (pts["nos"] - tp[0]).normalized()
thumb_roll = DORSUM * THUMB_PALM - across * THUMB_ACROSS
bone("polegar_1", tp[0], tp[1], "mao", roll=thumb_roll)
bone("polegar_2", tp[1], tp[2], "polegar_1", True, roll=thumb_roll)
bone("polegar_3", tp[2], tp[3], "polegar_2", True, roll=thumb_roll)
bpy.ops.object.mode_set(mode="OBJECT")

# Pesos: cada dedo só puxa o que está perto do seu próprio eixo, e a palma fica com o resto.
# (A difusão de calor do Blender falha nesta malha: a ponta de um dedo saía presa a outro.)
bpy.ops.object.select_all(action="DESELECT")
mesh.select_set(True)
arm_obj.select_set(True)
bpy.context.view_layer.objects.active = arm_obj
bpy.ops.object.parent_set(type="ARMATURE_NAME")


def smooth(a, b, x):
    k = np.clip((x - a) / (b - a), 0.0, 1.0)
    return k * k * (3.0 - 2.0 * k)


back_dir = np.array((pts["dorso"] - (pts["pulso"] + pts["nos"]) * 0.5).normalized())


def chain_weights(points, radius, base_ramp, sigma=0.004):
    """Influência da cadeia sobre cada vértice e como ela se reparte entre os ossos da cadeia."""
    p = [np.array(q) for q in points]
    dist = []
    for k in range(len(p) - 1):
        a, b = p[k], p[k + 1]
        ab = b - a
        # Depois da última junta o dedo continua: a ponta da malha passa do osso, e esses vértices são do osso final.
        s = np.clip(((verts - a) @ ab) / (ab @ ab), 0.0, 3.0 if k == len(p) - 2 else 1.0)
        near = a + np.outer(s, ab)
        # O dedo é achatado: a distância pelo eixo do dorso conta pela metade, para a pele do dorso e da palma
        # (longe do osso, no meio da espessura) continuar sendo do dedo.
        offset = verts - near
        depth = offset @ back_dir
        side = offset - np.outer(depth, back_dir)
        dist.append(np.sqrt((side ** 2).sum(1) + (0.45 * depth) ** 2))
    dist = np.stack(dist, 1)
    nearest = dist.min(1)
    direction = (p[1] - p[0]) / np.linalg.norm(p[1] - p[0])
    along = (verts - p[0]) @ direction
    mask = (1.0 - smooth(radius, radius * 1.45, nearest)) * smooth(base_ramp[0], base_ramp[1], along)
    share = np.exp(-(dist - nearest[:, None]) / sigma)
    share /= share.sum(1, keepdims=True)
    return mask, share, nearest


# Os raios e as rampas valem para a mão do Faminto; as outras mãos escalam pela largura dos nós.
S = (pts["indicador"][0] - pts["minimo"][0]).length / 0.1437
chains = {}
for name in FINGERS:
    # A base do dedo gira por inteiro a partir do vinco do nó: a rampa termina antes dele, no volume do nó.
    chains[name] = (pts[name], 0.026 * S, (-0.035 * S, 0.005 * S))
chains["polegar"] = (tp, 0.042 * S, (-0.03 * S, 0.02 * S))
inside = np.zeros(len(verts))
reach = {}
for name, (cadeia, radius, ramp) in chains.items():
    mask, share, nearest = chain_weights(cadeia, radius, ramp, 0.004 * S)
    chains[name] = (cadeia, radius, ramp, mask, share)
    reach[name] = nearest
    inside = np.maximum(inside, mask)
# Cada vértice pertence ao dedo mais próximo: dedos encostados não dividem a pele entre si, e ela não estica de um para o outro.
closest = np.min(np.stack(list(reach.values()), 1), axis=1)
claim = {n: chains[n][3] * np.exp(-(reach[n] - closest) / (0.006 * S)) for n in chains}
claim_total = np.maximum(sum(claim.values()), 1e-9)
free = np.clip(1.0 - inside, 0.0, 1.0)
# O antebraço começa no pulso e vai para o cotovelo (os eixos da malha têm sentido arbitrário).
to_elbow = np.array((pts["cotovelo"] - pts["pulso"]).normalized())
forearm = smooth(-0.04 * S, 0.06 * S, (verts - np.array(pts["pulso"])) @ to_elbow)
vertex_weights = []
for i in range(len(verts)):
    row = {}
    for name, (cadeia, radius, ramp, mask, share) in chains.items():
        m = inside[i] * claim[name][i] / claim_total[i]
        if m > 0.002:
            for k in range(len(cadeia) - 1):
                if share[i, k] * m > 0.002:
                    row[f"{name}_{k + 1}"] = share[i, k] * m
    row["antebraco"] = free[i] * forearm[i]
    row["mao"] = free[i] * (1.0 - forearm[i])
    vertex_weights.append(row)
# Suaviza os pesos entre vértices vizinhos: tira os degraus nas bordas da influência de cada dedo
# (entre dedos e na base de cada um), que faziam a pele rasgar ou dobrar em quina ao fechar a mão.
names = [g.name for g in mesh.vertex_groups]
column = {n: k for k, n in enumerate(names)}
matrix = np.zeros((len(verts), len(names)))
for i, row in enumerate(vertex_weights):
    for bone_name, w in row.items():
        matrix[i, column[bone_name]] = w
matrix /= matrix.sum(1, keepdims=True)
# Os geradores de modelo partem a malha nas costuras da textura: o mesmo ponto vira vários vértices soltos.
# Vértices na mesma posição têm de ter o mesmo peso, senão a costura abre quando o dedo dobra.
_, same = np.unique(np.round(verts * 1e5).astype(np.int64), axis=0, return_inverse=True)
same = same.reshape(-1)
spots = int(same.max()) + 1
spot_sum = np.zeros((spots, len(names)))
np.add.at(spot_sum, same, matrix)
spot_count = np.bincount(same, minlength=spots)[:, None]
spot_matrix = spot_sum / spot_count
print("VERTICES", len(verts), "POSICOES", spots, "MAIOR DIFERENCA DE PESO NA MESMA POSICAO", round(float(np.abs(matrix - spot_matrix[same]).max()), 3))
# Os vizinhos de uma posição são os vizinhos de todos os vértices que estão nela.
neighbors = [set() for _ in range(spots)]
for e in mesh.data.edges:
    a, b = same[e.vertices[0]], same[e.vertices[1]]
    if a != b:
        neighbors[a].add(b)
        neighbors[b].add(a)
neighbors = [list(n) for n in neighbors]
# Peças soltas (anéis, joias) não são pele: ficam presas por inteiro ao osso do dedo onde estão e não dobram.
parent = list(range(spots))


def root(a):
    while parent[a] != a:
        parent[a] = parent[parent[a]]
        a = parent[a]
    return a


for a, linked in enumerate(neighbors):
    for b in linked:
        parent[root(a)] = root(b)
piece = np.array([root(a) for a in range(spots)])
piece_size = np.bincount(piece, minlength=spots)
main_piece = int(np.argmax(piece_size))
spot_position = np.zeros((spots, 3))
spot_position[same] = verts
loose = [r for r in np.unique(piece) if r != main_piece and piece_size[r] > 20]
# Com um arquivo soltas_pele.txt ao lado do .glb, as peças soltas (ossos expostos, trapos, dedos separados) deformam
# como a pele, em vez de ficarem rígidas num osso só: num modelo em que elas fazem parte da carne, rígidas elas se
# descolam ao dobrar. Se o arquivo tem um número, as peças com até tantos vértices (anéis, rebites) continuam rígidas.
skin_file = os.path.join(os.path.dirname(out_glb), "soltas_pele.txt")
skin_pieces = os.path.exists(skin_file)
rigid_limit = 0
silver_on = False  # a palavra "prata" liga o material de prata refletiva, igual ao ouro
gold_on = False  # a palavra "ouro" no arquivo liga o material de ouro refletivo (anéis, rebites)
if skin_pieces:
    words = open(skin_file).read().split()
    rigid_limit = int(words[0]) if words and words[0].isdigit() else 0
    gold_on = "ouro" in words
    silver_on = "prata" in words
for r in loose:
    if skin_pieces and piece_size[r] > rigid_limit:
        continue
    members = piece == r
    centroid = spot_position[members].mean(0)
    best = (1e9, None)
    for name, (cadeia, radius, ramp, mask, share) in chains.items():
        for k in range(len(cadeia) - 1):
            a, b = np.array(cadeia[k]), np.array(cadeia[k + 1])
            s = np.clip((centroid - a) @ (b - a) / ((b - a) @ (b - a)), 0.0, 1.0)
            d = np.linalg.norm(centroid - (a + s * (b - a)))
            if k == 0 and s < 0.2:
                continue  # no nó do dedo (antes do primeiro osso dobrar de verdade) a peça fica na palma
            if d < best[0]:
                best = (d, f"{name}_{k + 1}")
    for name, head, tail in (("antebraco", pts["cotovelo"], pts["pulso"]), ("mao", pts["pulso"], pts["nos"])):  # trapos no antebraço ou na palma não são de dedo
        a, b = np.array(head), np.array(tail)
        s = np.clip((centroid - a) @ (b - a) / ((b - a) @ (b - a)), 0.0, 1.0)
        d = np.linalg.norm(centroid - (a + s * (b - a)))
        if d < best[0]:
            best = (d, name)
    for puppet_center, puppet_bone in puppet_bones:
        if np.linalg.norm(centroid - puppet_center) < 1e-4:
            best = (0.0, puppet_bone)
    spot_matrix[members] = 0.0
    spot_matrix[members, column[best[1]]] = 1.0
    print("PECA SOLTA", int(members.sum()), "vertices ->", best[1], "dist", round(float(best[0]), 3))
# Na ponta de cada dedo o peso fica como está: ali não há o que suavizar e o osso certo precisa mandar.
pinned = np.zeros(spots, dtype=bool)
for name in list(FINGERS) + ["polegar"]:
    close = ((verts - np.array(pts[name][-1])) ** 2).sum(1) < 0.012 ** 2
    pinned[same[close]] = True
for _ in range(SMOOTH_PASSES):
    mean = np.array([spot_matrix[n].mean(0) if n else spot_matrix[i] for i, n in enumerate(neighbors)])
    spot_matrix = np.where(pinned[:, None], spot_matrix, 0.5 * spot_matrix + 0.5 * mean)
    spot_matrix /= spot_matrix.sum(1, keepdims=True)
# A base do polegar gira muito mais que o resto, e a pele entre ele e o indicador abria uma fresta ao fechar a mão:
# ali os pesos são suavizados bem mais, para a pele esticar em vez de rasgar.
web = np.zeros(spots, dtype=bool)
thumb_base = np.array(tp[0]) + (np.array(tp[1]) - np.array(tp[0])) * 0.5
near_base = ((verts - thumb_base) ** 2).sum(1) < (WEB_RADIUS * S) ** 2
web[same[near_base]] = True
for _ in range(WEB_PASSES):
    mean = np.array([spot_matrix[n].mean(0) if n else spot_matrix[i] for i, n in enumerate(neighbors)])
    spot_matrix = np.where(web[:, None] & ~pinned[:, None], 0.5 * spot_matrix + 0.5 * mean, spot_matrix)
    spot_matrix /= spot_matrix.sum(1, keepdims=True)
matrix = spot_matrix[same]
for i in range(len(verts)):
    for k, bone_name in enumerate(names):
        if matrix[i, k] > 0.003:
            mesh.vertex_groups[bone_name].add([i], float(matrix[i, k]), "REPLACE")

groups = {g.index: g.name for g in mesh.vertex_groups}
empty = sum(1 for v in mesh.data.vertices if not [g for g in v.groups if g.weight > 0.01])
print("OSSOS", len(arm.bones), "GRUPOS", len(groups), "VERTICES SEM PESO", empty, "DE", len(mesh.data.vertices))
for name in list(FINGERS) + ["polegar"]:
    target = pts[name][-1]
    idx = int(np.argmin(((verts - np.array(target)) ** 2).sum(1)))
    ws = sorted(((g.weight, groups[g.group]) for g in mesh.data.vertices[idx].groups), reverse=True)[:3]
    print("PONTA", name, [(n, round(w, 2)) for w, n in ws])

# Unhas: as faces do dorso da ponta de cada dedo cuja cor na textura é a da unha (mais clara e rosada que a pele) viram um
# material à parte ("unha"), para o jogo dar a elas cor e brilho próprios. A geometria diz onde pode haver unha (último
# segmento, lado do dorso) e a textura diz onde ela termina.
NAIL_FROM, NAIL_FACING = 0.2, 0.3  # onde a unha pode começar no último segmento, e quanto a face precisa olhar para o dorso
NAIL_B, NAIL_G = 1.1, 0.97  # quanto o azul e o verde da unha passam da média da pele na textura
if mesh.material_slots and mesh.material_slots[0].material:
    base = mesh.material_slots[0].material
    image = next((n.image for n in base.node_tree.nodes if n.type == "TEX_IMAGE" and n.image), None) if base.use_nodes else None
    uv_layer = mesh.data.uv_layers.active
    if image and uv_layer and not nails_from_model and not os.path.exists(os.path.join(os.path.dirname(out_glb), "sem_unhas.txt")):
        width, height = image.size
        pixels = np.array(image.pixels[:]).reshape(height, width, 4)[:, :, :3]
        skin_average = pixels[::8, ::8].reshape(-1, 3).mean(0)
        vertex_group = {}
        for v in mesh.data.vertices:
            if v.groups:
                top = max(v.groups, key=lambda g: g.weight)
                vertex_group[v.index] = groups[top.group]
        near_tip = np.zeros(len(verts), dtype=bool)
        for finger in list(FINGERS) + ["polegar"]:
            start, tip = np.array(pts[finger][2]), np.array(pts[finger][3])
            along = tip - start
            length = np.linalg.norm(along)
            for i, group in vertex_group.items():
                if group == finger + "_3":
                    s = np.dot(verts[i] - start, along / length) / length
                    near_tip[i] = NAIL_FROM < s < 1.1 and np.dot(np.array(mesh.data.vertices[i].normal), np.array(DORSUM)) > NAIL_FACING
        nail_material = base.copy()
        nail_material.name = "unha"
        mesh.data.materials.append(nail_material)
        nail_faces = 0
        for polygon in mesh.data.polygons:
            if sum(1 for v in polygon.vertices if near_tip[v]) * 2 < len(polygon.vertices):
                continue
            us = [uv_layer.data[loop].uv for loop in polygon.loop_indices]
            u, v = sum(c[0] for c in us) / len(us), sum(c[1] for c in us) / len(us)
            x, y = min(width - 1, max(0, int(u * width))), min(height - 1, max(0, int(v * height)))
            pixel = pixels[max(0, y - 1):y + 2, max(0, x - 1):x + 2].reshape(-1, 3).mean(0)
            if pixel[2] > skin_average[2] * NAIL_B and pixel[1] > skin_average[1] * NAIL_G:
                polygon.material_index = len(mesh.data.materials) - 1
                nail_faces += 1
        # Fecha os buracos: uma face de ponta de dedo cujos vértices já são quase todos de unha também é unha.
        nail_index = len(mesh.data.materials) - 1
        for _ in range(3):
            is_nail_vertex = np.zeros(len(verts), dtype=bool)
            for polygon in mesh.data.polygons:
                if polygon.material_index == nail_index:
                    is_nail_vertex[list(polygon.vertices)] = True
            for polygon in mesh.data.polygons:
                if polygon.material_index == 0 and sum(1 for v in polygon.vertices if near_tip[v] and is_nail_vertex[v]) >= len(polygon.vertices) - 1 and any(near_tip[v] for v in polygon.vertices):
                    polygon.material_index = nail_index
                    nail_faces += 1
        print("UNHAS", nail_faces, "faces")

# Joias: nas peças soltas, os vértices de cor vívida que não é ouro nem pele viram um material à parte ("gema"), para
# o jogo pôr um shader próprio. As faces com todos os vértices de gema trocam de material.
if loose and mesh.material_slots and mesh.material_slots[0].material:
    base = mesh.material_slots[0].material
    image = next((n.image for n in base.node_tree.nodes if n.type == "TEX_IMAGE" and n.image), None) if base.use_nodes else None
    uv_layer = mesh.data.uv_layers.active
    if image and uv_layer:
        width, height = image.size
        pixels = np.array(image.pixels[:]).reshape(height, width, 4)
        color = np.zeros((len(verts), 3))
        seen = np.zeros(len(verts))
        for loop in mesh.data.loops:
            u, v = uv_layer.data[loop.index].uv
            color[loop.vertex_index] += pixels[min(height - 1, max(0, int(v * height))), min(width - 1, max(0, int(u * width))), :3]
            seen[loop.vertex_index] += 1
        color /= np.maximum(seen, 1)[:, None]
        high, low = color.max(1), color.min(1)
        saturation = (high - low) / np.maximum(high, 1e-6)
        hue = np.zeros(len(verts))
        span = np.maximum(high - low, 1e-6)
        hue = np.where(high == color[:, 0], ((color[:, 1] - color[:, 2]) / span) % 6, np.where(high == color[:, 1], (color[:, 2] - color[:, 0]) / span + 2, (color[:, 0] - color[:, 1]) / span + 4)) * 60.0
        in_piece = np.isin(piece[same], [r for r in loose if not skin_pieces or piece_size[r] <= max(rigid_limit, 150)])  # com peças de pele, só as pequenas podem ser joia
        gem_vertex = in_piece & (saturation > GEM_SATURATION) & (high > 0.25) & ((hue < GEM_NOT_HUE[0]) | (hue > GEM_NOT_HUE[1]))
        cool = in_piece & (saturation > 0.2) & (high > 0.2) & (hue > 150.0) & (hue < 300.0)  # azul e verde nunca são ouro nem pele: pedras pequenas
        if skin_pieces:
            gem_vertex[:] = False  # num modelo de peças de pele, a cor viva é pele (ou ouro), não joia
            cool[:] = False
        gem_material = base.copy()
        gem_material.name = "gema"
        mesh.data.materials.append(gem_material)
        faces = 0
        for polygon in mesh.data.polygons:
            if sum(1 for v in polygon.vertices if gem_vertex[v]) * 2 > len(polygon.vertices) or any(cool[v] for v in polygon.vertices):
                polygon.material_index = len(mesh.data.materials) - 1
                faces += 1
        print("GEMAS", int(gem_vertex.sum()), "vertices", faces, "faces")
        # Ouro: nas peças soltas, o amarelo vívido e claro (anéis, fivelas) vira o material "ouro", que o jogo faz refletir.
        silver_vertex = np.zeros(len(verts), dtype=bool)
        gold_vertex = gold_on & in_piece & ~gem_vertex & (saturation > GOLD_SATURATION) & (high > GOLD_VALUE) & (hue > GOLD_HUE[0]) & (hue < GOLD_HUE[1])
        if silver_on:
            silver_vertex = in_piece & ~gem_vertex & ~gold_vertex & (saturation < SILVER_SATURATION) & (high > SILVER_VALUE)
        # Um anel é de um metal só: se boa parte da peça é ouro (ou prata), a peça inteira é.
        vertex_piece = piece[same]
        for r in np.unique(vertex_piece[in_piece]):
            members = vertex_piece == r
            share_gold, share_silver = gold_vertex[members].mean(), silver_vertex[members].mean()
            if share_gold > METAL_SHARE and share_gold >= share_silver:
                gold_vertex[members] = True
                silver_vertex[members] = False
            elif share_silver > METAL_SHARE:
                silver_vertex[members] = True
                gold_vertex[members] = False
        if gold_on:
            gold_material = base.copy()
            gold_material.name = "ouro"
            mesh.data.materials.append(gold_material)
            gold_faces = 0
            for polygon in mesh.data.polygons:
                if polygon.material_index == 0 and sum(1 for v in polygon.vertices if gold_vertex[v]) * 2 > len(polygon.vertices):
                    polygon.material_index = len(mesh.data.materials) - 1
                    gold_faces += 1
            print("OURO", int(gold_vertex.sum()), "vertices", gold_faces, "faces")
        if silver_on:
            silver_material = base.copy()
            silver_material.name = "prata"
            mesh.data.materials.append(silver_material)
            silver_faces = 0
            for polygon in mesh.data.polygons:
                if polygon.material_index == 0 and sum(1 for v in polygon.vertices if silver_vertex[v]) * 2 > len(polygon.vertices):
                    polygon.material_index = len(mesh.data.materials) - 1
                    silver_faces += 1
            print("PRATA", int(silver_vertex.sum()), "vertices", silver_faces, "faces")
# Pele dos dois lados: onde a malha abre uma fresta ao dobrar, aparece o lado de dentro da pele e não o fundo.
for slot in mesh.material_slots:
    if slot.material:
        slot.material.use_backface_culling = False
bpy.ops.wm.save_as_mainfile(filepath=out_blend)
bpy.ops.object.select_all(action="SELECT")
bpy.ops.export_scene.gltf(filepath=out_glb, export_format="GLB", export_skins=True, export_animations=False,
                          export_apply=False, export_yup=True)
print("EXPORTADO")
