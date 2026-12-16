# Gera as relíquias da mão em três versões cada (a, b, c), com relevo e texturas próprias (cor, aspereza, metal e relevo fino).
# blender --background --python tools/acessorios/gerar_reliquias.py -- <pasta de saída> [filtro]
# Mesma escala de gerar.py. Eixo Z = eixo do dedo ou do braço, topo da peça = +Y. As peças de pulso são ovais, na medida da
# mão genérica.
import json, math, os, sys
import bpy, numpy as np

args = sys.argv[sys.argv.index("--") + 1:]
out_dir, only = os.path.abspath(args[0]), args[1] if len(args) > 1 else ""
os.makedirs(out_dir, exist_ok=True)
TAU = math.tau
FINGER = 0.0172  # raio de dentro de um anel
WRIST = (0.0660, 0.0435)  # meias medidas do pulso
UP = np.array([0.0, 1.0, 0.0])


# ---- ruído e texturas ----


def noise(h, w, scale, seed, beta=2.6, squash=(1.0, 1.0)):
    """Ruído de 0 a 1 que emenda nas quatro bordas. `scale` é o tamanho das manchas em pixels."""
    rng = np.random.default_rng(seed)
    fy = np.fft.fftfreq(h)[:, None] * squash[1]
    fx = np.fft.rfftfreq(w)[None, :] * squash[0]
    f = np.sqrt(fx ** 2 + fy ** 2)
    amp = 1.0 / (1.0 + (f * scale) ** 2) ** (beta / 2)
    amp[0, 0] = 0
    out = np.fft.irfft2(np.fft.rfft2(rng.standard_normal((h, w))) * amp, s=(h, w))
    return np.clip(0.5 + out / (out.std() * 5.0), 0, 1)


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    return np.asarray(a) * (1 - t[..., None]) + np.asarray(b) * t[..., None]


def dents(h, w, count, seed):
    """Marcas de martelo: cada ponto afunda em volta do centro mais próximo, com quinas entre elas."""
    rng = np.random.default_rng(seed)
    yy, xx = np.mgrid[0:h, 0:w]
    best = np.full((h, w), 1e9)
    for x, y in zip(rng.random(count) * w, rng.random(count) * h):
        dx = np.abs(xx - x)
        dy = np.abs(yy - y)
        best = np.minimum(best, np.minimum(dx, w - dx) ** 2 + np.minimum(dy, h - dy) ** 2)
    return np.clip(best / np.percentile(best, 97), 0, 1.2) / 1.2


def image(name, rgb, data):
    if 1024 <= rgb.shape[1] < 4096:  # no jogo a peça é pequena: meia resolução sobra
        rgb = (rgb[::2, ::2] + rgb[1::2, ::2] + rgb[::2, 1::2] + rgb[1::2, 1::2]) / 4
    h, w = rgb.shape[:2]
    img = bpy.data.images.new(name, w, h, alpha=False, is_data=data)
    rgba = np.concatenate([np.clip(rgb, 0, 1), np.ones((h, w, 1))], axis=2)
    img.pixels.foreach_set(np.ascontiguousarray(rgba).astype(np.float32).ravel())
    img.pack()
    return img


def material(name, albedo, rough, metal, height, bump):
    h, w = height.shape
    dx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * bump
    dy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * bump
    n = np.stack([-dx, -dy, np.ones((h, w))], 2)
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    one = np.ones((h, w))
    orm = np.stack([one, one * rough, one * metal], 2)
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes["Principled BSDF"]

    def tex(suffix, arr, data):
        node = nt.nodes.new("ShaderNodeTexImage")
        node.image = image(name + suffix, arr, data)
        return node.outputs["Color"]
    nt.links.new(tex("_cor", albedo, False), bsdf.inputs["Base Color"])
    split = nt.nodes.new("ShaderNodeSeparateColor")
    nt.links.new(tex("_orm", orm, True), split.inputs["Color"])
    nt.links.new(split.outputs["Green"], bsdf.inputs["Roughness"])
    nt.links.new(split.outputs["Blue"], bsdf.inputs["Metallic"])
    nm = nt.nodes.new("ShaderNodeNormalMap")
    nt.links.new(tex("_relevo", n * 0.5 + 0.5, True), nm.inputs["Color"])
    nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
    return m


def copper(name, seed, relief, green=0.0, dark=0.6, size=(256, 1024)):
    h, w = size
    grain = noise(h, w, 3, seed + 1, 1.2, (0.25, 1.0))
    blot = noise(h, w, 90, seed + 2)
    low = 1 - relief
    tone = mix((0.80, 0.42, 0.25), (0.90, 0.56, 0.38), step(0.35, 0.7, grain))
    worn = np.clip(step(0.45, 0.95, low) * dark + step(0.5, 0.75, blot) * dark * 0.6, 0, 1)
    tone = mix(tone, (0.30, 0.13, 0.08), worn)
    moss = np.zeros((h, w))
    if green > 0:
        moss = step(1.0 - green, 1.18 - green, low * 0.55 + noise(h, w, 45, seed + 3) * 0.7)
    tone = mix(tone, mix((0.17, 0.32, 0.28), (0.36, 0.50, 0.43), noise(h, w, 14, seed + 4)), moss * 0.92)
    bumps = relief * 0.7 + grain * 0.03 + moss * noise(h, w, 4, seed + 5) * 0.25
    return material(name, tone, 0.26 + 0.25 * worn + 0.5 * moss, 1.0 - 0.9 * moss, bumps, 5.0)


def rust(name, seed, relief, amount, size=(256, 1024)):
    h, w = size
    fine, mid, big = noise(h, w, 4, seed + 1, 1.5), noise(h, w, 22, seed + 2), noise(h, w, 110, seed + 3)
    mask = step(0.95 - amount, 1.12 - amount, mid * 0.45 + big * 0.5 + fine * 0.25 + (1 - relief) * 0.15)
    iron = mix((0.30, 0.29, 0.29), (0.47, 0.45, 0.44), fine)
    scab = mix((0.17, 0.085, 0.06), (0.34, 0.175, 0.10), step(0.3, 0.65, mid))
    scab = mix(scab, (0.47, 0.27, 0.15), step(0.6, 0.8, fine) * 0.6)
    scab = mix(scab, (0.10, 0.06, 0.05), step(0.62, 0.8, noise(h, w, 10, seed + 4)) * 0.8)
    crust = mask * (0.35 + 0.65 * noise(h, w, 7, seed + 5, 1.6))
    return material(name, mix(iron, scab, mask), 0.42 + 0.5 * mask, 0.95 * (1 - mask), relief * 0.4 + crust * 0.5 + fine * 0.05, 5.0)


def metal(name, seed, relief, light, shade, rough=0.28, dark=0.6, size=(256, 1024)):
    h, w = size
    grain, blot = noise(h, w, 3, seed + 1, 1.2, (0.2, 1.0)), noise(h, w, 80, seed + 2)
    worn = np.clip(step(0.4, 0.95, 1 - relief) * dark + step(0.52, 0.8, blot) * dark * 0.6, 0, 1)
    tone = mix(np.asarray(light)[None, None, :] * (0.88 + 0.2 * grain[..., None]), shade, worn)
    return material(name, tone, rough + 0.3 * worn + 0.08 * grain, 1.0, relief * 0.8 + grain * 0.025, 5.0)


def cloth(name, seed, light, shade, threads=(260, 60), dirt=0.3, size=(256, 1024), sheen=0.9):
    h, w = size
    yy, xx = np.mgrid[0:h, 0:w]
    a, b = np.sin(xx / w * TAU * threads[0] / 2), np.sin(yy / h * TAU * threads[1] / 2)
    weave = 0.5 + 0.25 * (a * np.sign(b) + b * np.sign(a))
    slub = noise(h, w, 5, seed + 1, 1.3, (0.12, 1.0))
    fold = noise(h, w, 60, seed + 2, 2.2, (0.4, 1.5))
    tone = mix(shade, light, np.clip(0.2 + 0.45 * weave + 0.5 * slub + 0.5 * (fold - 0.5), 0, 1))
    tone = mix(tone, np.asarray(shade) * 0.55, step(0.5, 0.8, noise(h, w, 120, seed + 3)) * dirt)
    return material(name, tone, sheen, 0.0, weave * 0.5 + slub * 0.35 + fold * 1.2, 2.2)


# ---- formas ----


def mesh(name, pts, uvs, close_u, close_v, mat, caps=False):
    """Malha de uma grade (n, m, 3); `uvs` tem (n + close_u, m + close_v, 2) para a textura dar a volta sem emenda."""
    n, m = pts.shape[:2]
    faces, coords = [], []
    for i in range(n if close_u else n - 1):
        for j in range(m if close_v else m - 1):
            i2, j2 = (i + 1) % n, (j + 1) % m
            faces.append((i * m + j, i2 * m + j, i2 * m + j2, i * m + j2))
            coords += [uvs[i, j], uvs[i + 1, j], uvs[i + 1, j + 1], uvs[i, j + 1]]
    if caps:
        for i, order in ((0, 1), (n - 1, -1)):
            faces.append(tuple([i * m + j for j in range(m)][::order]))
            coords += [uvs[i, j] for j in range(m)][::order]
    me = bpy.data.meshes.new(name)
    me.from_pydata(pts.reshape(-1, 3).tolist(), [], faces)
    layer = me.uv_layers.new(name="UVMap")
    layer.data.foreach_set("uv", np.asarray(coords, np.float32).ravel())
    me.materials.append(mat)
    obj = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(obj)
    for p in me.polygons:
        p.use_smooth = len(p.vertices) == 4
    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.normals_make_consistent(inside=False)
    bpy.ops.object.mode_set(mode="OBJECT")
    return obj


def section(expo, count, aspect):
    """Contorno de uma fita (superelipse) de lado 1, começando no meio da face de dentro. `aspect` é a espessura sobre a
    largura: os pontos se espalham por igual na fita de verdade."""
    t = np.linspace(-math.pi / 2, 1.5 * math.pi, 2001)
    x = np.sign(np.cos(t)) * np.abs(np.cos(t)) ** (2 / expo)
    y = np.sign(np.sin(t)) * np.abs(np.sin(t)) ** (2 / expo)
    run = np.concatenate([[0], np.cumsum(np.hypot(np.diff(x), np.diff(y) * aspect))])
    at = np.linspace(0, run[-1], count, endpoint=False)
    return np.interp(at, run, x), np.interp(at, run, y)


def unit(v):
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-12)


def lookup(height, u, v):
    h, w = height.shape
    return height[(np.asarray(v) * h).astype(int) % h, (np.asarray(u) * w).astype(int) % w]


def sweep(name, path, normals, half_w, half_t, mat, expo=4.0, sides=40, closed=True, relief=None, depth=0.0, repeat=1.0):
    """Uma fita de seção arredondada ao longo de um caminho; `normals` aponta para fora."""
    n = len(path)
    tan = unit(np.roll(path, -1, 0) - np.roll(path, 1, 0)) if closed else unit(np.gradient(path, axis=0))
    nor = unit(normals - tan * (normals * tan).sum(1, keepdims=True))
    side = np.cross(tan, nor)
    sx, sy = section(expo, sides, float(np.clip(np.max(half_t) / np.max(half_w), 0.12, 1)))
    hw, ht = np.broadcast_to(half_w, n)[:, None], np.broadcast_to(half_t, n)[:, None]
    pts = path[:, None, :] + side[:, None, :] * (hw * sx)[..., None] + nor[:, None, :] * (ht * sy)[..., None]
    us = np.linspace(0, repeat, n + 1) if closed else np.linspace(0, repeat, n)
    uv = np.stack(np.meshgrid(us, np.linspace(0, 1, sides + 1), indexing="ij"), 2)
    if relief is not None:
        out = np.clip(sy, 0, 1)[None, :, None] ** 0.5
        pts = pts + nor[:, None, :] * out * (lookup(relief, uv[:n, :sides, 0], uv[:n, :sides, 1]) - 0.5)[..., None] * depth
    return mesh(name, pts, uv, closed, True, mat, caps=not closed)


def oval(a, b, count, start=0.0, turns=1.0, closed=True):
    """Volta oval a passos iguais, a partir do topo (+Y). Devolve o caminho, a direção para fora e a fração da volta."""
    t = np.linspace(0, TAU, 4001)
    run = np.concatenate([[0], np.cumsum(np.hypot(a * np.diff(np.sin(t)), b * np.diff(np.cos(t))))])
    at = start + np.linspace(0, turns, count, endpoint=not closed)
    ang = np.interp(at % 1.0 * run[-1], run, t)
    path = np.stack([a * np.sin(ang), b * np.cos(ang), np.zeros(count)], 1)
    return path, unit(np.stack([np.sin(ang) / a, np.cos(ang) / b, np.zeros(count)], 1)), at


def band(name, width, thick, mat, relief=None, depth=0.0, expo=4.0, wobble=0.0, seed=0):
    path, nor, _ = oval(FINGER + thick / 2, FINGER + thick / 2, 256)
    path[:, 2] += (noise(4, 256, 40, seed)[0] - 0.5) * wobble
    hw = width / 2 * (1 + (noise(4, 256, 24, seed + 1)[0] - 0.5) * wobble * 260)
    return sweep(name, path, nor, hw, thick / 2, mat, expo, 48, True, relief, depth)


def wire(name, path, radius, mat, sides=14, closed=True, repeat=1.0):
    ref = np.tile(UP * 0.31 + np.array([0.11, 0, 0.94]), (len(path), 1))
    return sweep(name, path, ref, radius, radius, mat, 2.0, sides, closed, repeat=repeat)


def lathe(name, profile, mat, around=128, relief=None, depth=0.0, matrix=None, at=(0, 0, 0), span=1.0):
    """Gira um perfil (raio, altura) em volta de Z."""
    prof = np.asarray(profile, float)
    run = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(prof, axis=0).T))])
    count = 72
    s = np.linspace(0, run[-1], count)
    r, z = np.interp(s, run, prof[:, 0]), np.interp(s, run, prof[:, 1])
    t = np.arange(around) / around * TAU
    uv = np.stack(np.meshgrid(np.linspace(0, 1, around + 1), np.linspace(0, span, count), indexing="ij"), 2)
    d = np.zeros((around, count))
    if relief is not None:
        d = (lookup(relief, uv[:around, :, 0], uv[:around, :, 1] * 0.999) - 0.5) * depth
    dr, dz = np.gradient(r), np.gradient(z)
    ln = np.hypot(dr, dz)
    rr, zz = np.maximum(r + d * dz / ln, 1e-5), z - d * dr / ln
    pts = np.stack([rr * np.cos(t)[:, None], rr * np.sin(t)[:, None], zz], 2)
    if matrix is not None:
        pts = pts @ np.asarray(matrix, float).T
    return mesh(name, pts + np.asarray(at), uv, True, False, mat)


def blob(name, size, mat, at=(0, 0, 0), expo=2.0, relief=None, depth=0.0):
    """Elipsoide, ou caixa de cantos redondos com expoente maior."""
    u, v = np.linspace(0, TAU, 72, endpoint=False), np.linspace(-math.pi / 2 + 0.01, math.pi / 2 - 0.01, 36)
    p = lambda c: np.sign(c) * np.abs(c) ** (2 / expo)
    uu, vv = np.meshgrid(u, v, indexing="ij")
    pts = np.stack([p(np.cos(vv)) * p(np.cos(uu)), p(np.cos(vv)) * p(np.sin(uu)), p(np.sin(vv))], 2)
    uv = np.stack(np.meshgrid(np.linspace(0, 1, 73), np.linspace(0, 1, 36), indexing="ij"), 2)
    if relief is not None:
        pts = pts * (1 + (lookup(relief, uv[:72, :, 0], uv[:72, :, 1] * 0.999) - 0.5) * depth)[..., None]
    return mesh(name, pts * np.asarray(size) + np.asarray(at), uv, True, False, mat)


TO_Y = [[1, 0, 0], [0, 0, 1], [0, -1, 0]]  # leva o eixo Z do torno para o topo (+Y)
FLAT = np.full((256, 1024), 0.6)
SMALL = (64, 256)  # textura dos fios e elos, finos demais para a grande


# ---- anéis ----


def cobre_a():  # aliança batida a martelo
    d = dents(256, 1024, 130, 3)
    return [band("aro", 0.0105, 0.0034, copper("cobre", 10, d, 0.0, 0.75), d, 0.0011, 3.6)]


def cobre_b():  # dois fios torcidos
    t = np.linspace(0, TAU, 420, endpoint=False)
    m = copper("cobre", 20, noise(*SMALL, 26, 8), 0.0, 0.5, SMALL)
    parts = []
    for phase in (0, math.pi):
        a = t * 13 + phase
        r = FINGER + 0.0036 + 0.00175 * np.cos(a)
        parts.append(wire("fio", np.stack([r * np.sin(t), r * np.cos(t), 0.00175 * np.sin(a)], 1), 0.0019, m, 16, True, 8))
    return parts


def cobre_c():  # faixa com dois sulcos, tomada pelo azinhavre
    v = np.linspace(0, 1, 256, endpoint=False)[:, None]
    groove = sum(np.exp(-((v - c) / 0.014) ** 2) for c in (0.40, 0.60))
    d = np.clip(0.75 - groove * 0.7 + (noise(256, 1024, 26, 31) - 0.5) * 0.5, 0, 1)
    return [band("aro", 0.0125, 0.0030, copper("cobre", 30, d, 0.44, 0.6), d, 0.0011, 4.5)]


def ferro_a():  # aro forjado e grosso, comido de ferrugem
    d = np.clip(dents(256, 1024, 46, 41) * 0.5 + noise(256, 1024, 16, 42) * 0.7, 0, 1)
    return [band("aro", 0.0110, 0.0042, rust("ferro", 40, d, 0.52), d, 0.0020, 3.2, 0.0008, 5)]


def ferro_b():  # prego dobrado em volta do dedo
    d = noise(256, 1024, 18, 51)
    m = rust("ferro", 50, d, 0.46)
    n = 300
    t = np.linspace(-0.07, 1.10, n)
    thick = 0.0024 * np.clip((1.10 - t) / 0.22, 0.04, 1) ** 0.8
    r = FINGER + 0.0026
    a = t * TAU
    path = np.stack([r * np.sin(a), r * np.cos(a), -0.0035 + 0.0075 * t], 1)
    nor = np.stack([np.sin(a), np.cos(a), np.zeros(n)], 1)
    tan = unit(path[0] - path[1])
    matrix = np.stack([nor[0], np.cross(nor[0], tan), tan], 1)
    head = [(0, -0.0004), (0.0042, -0.0004), (0.0052, 0.0002), (0.0052, 0.0012), (0.0042, 0.0019), (0, 0.0023)]
    return [
        sweep("prego", path, nor, thick, thick, m, 5.0, 28, False, d, 0.0007),
        lathe("cabeca", head, m, 48, d, 0.0007, matrix, path[0]),
    ]


def ferro_c():  # chapa fina, roída nas bordas e partida
    d = noise(256, 1024, 26, 61)
    n = 420
    path, nor, _ = oval(FINGER + 0.0013, FINGER + 0.0013, n, 0.09, 0.955, False)
    bite = noise(4, n, 14, 63, 4.5)
    ends = np.minimum(np.arange(n), np.arange(n)[::-1]) / 14.0
    hw = 0.0062 * (0.62 + 0.62 * bite[0]) * np.clip(0.45 + ends, 0, 1)
    path[:, 2] += np.linspace(-0.0012, 0.0012, n) + (bite[2] - 0.5) * 0.004
    return [sweep("chapa", path, nor, hw, 0.0012, rust("ferro", 60, d, 0.55), 4.0, 44, False, d, 0.0010)]


def pits(around, rows, start, stop, size, seed, loose=0.0):
    """Covinhas de dedal em fileiras desencontradas, entre as alturas start e stop do perfil."""
    rng = np.random.default_rng(seed)
    yy, xx = np.mgrid[0:256, 0:1024]
    d = np.ones((256, 1024))
    for k in range(rows):
        v = (start + (stop - start) * k / (rows - 1)) * 256
        for i in range(around):
            u = ((i + 0.5 * (k % 2)) / around + rng.normal(0, loose)) % 1 * 1024
            dx = np.abs(xx[0] - u)
            dx = np.minimum(dx, 1024 - dx)
            q = (dx[None, :] / size) ** 2 + ((yy[:, :1] - v) / (size * 0.42)) ** 2
            d = np.minimum(d, np.clip(q, 0, 1))
    return d


def thimble(mat, d, depth, open_top, flare=0.0012):
    out = [(0.0178, 0.0), (0.0178 + flare, 0.0006), (0.0178 + flare, 0.0022), (0.0174, 0.0030), (0.0168, 0.012), (0.0157, 0.022)]
    if open_top:
        out += [(0.0150, 0.0265), (0.0143, 0.0272)]
        inner = [(0.0143, 0.0272), (0.0146, 0.022), (0.0156, 0.012), (0.0168, 0.0)]
    else:
        out += [(0.0150 * math.cos(a), 0.0245 + 0.0105 * math.sin(a)) for a in np.linspace(0.05, math.pi / 2, 12)]
        inner = [(0.0001, 0.0335), (0.0120, 0.030), (0.0146, 0.022), (0.0156, 0.012), (0.0168, 0.0)]
    return [lathe("dedal", out, mat, 160, d, depth), lathe("dentro", inner + [(0.0178, 0.0)], mat, 96, span=0.18)]  # só o trecho liso da textura


def dedal_a():  # prata
    d = pits(26, 13, 0.26, 0.97, 15, 1)
    return thimble(metal("prata_dedal", 70, d, (0.80, 0.80, 0.82), (0.16, 0.15, 0.16), 0.24, 0.5), d, 0.0007, False)


def dedal_b():  # latão, aberto na ponta, como o dos alfaiates
    d = pits(22, 9, 0.28, 0.86, 18, 2)
    return thimble(metal("latao", 80, d, (0.83, 0.64, 0.30), (0.24, 0.14, 0.05), 0.28, 0.5), d, 0.0007, True, 0.0018)


def dedal_c():  # ferro velho e amassado
    d = np.clip(pits(20, 9, 0.28, 0.95, 18, 3, 0.004) * 0.7 + noise(256, 1024, 50, 91) * 0.5, 0, 1.2) / 1.2
    return thimble(rust("ferro", 90, d, 0.40), d, 0.0011, False, 0.0008)


# ---- fitas ----


def tail(name, mat, points, width, twist=0.0):
    """Ponta solta de pano: uma curva suave por `points`, deitada, terminando em bico."""
    count = 90
    p = np.asarray(points, float)
    s = np.linspace(0, 1, count)
    path = np.stack([np.interp(s, np.linspace(0, 1, len(p)), p[:, k]) for k in range(3)], 1)
    for _ in range(60):
        path[1:-1] = (path[:-2] + 2 * path[1:-1] + path[2:]) / 4
    nor = np.tile(UP, (count, 1)) + np.stack([np.sin(s * TAU * 0.8 + twist) * 0.45, np.zeros(count), np.cos(s * TAU * 0.6) * 0.2], 1)
    w = width / 2 * np.clip(0.45 + s * 4, 0, 1) * np.clip((1 - s) / 0.10 + 0.08, 0, 1)
    return sweep(name, path, nor, w, 0.0007, mat, 4.0, 20, False, repeat=0.5)


def fita_a():  # fita larga com nó e duas pontas
    m = cloth("pano", 100, (0.46, 0.07, 0.07), (0.17, 0.02, 0.03), (220, 40), 0.35, sheen=0.62)
    folds = noise(256, 1024, 40, 101, 2.0, (0.25, 1.6))
    path, nor, at = oval(WRIST[0] + 0.0012, WRIST[1] + 0.0012, 360)
    path[:, 2] += 0.002 * np.sin(at * TAU * 2)
    pinch = 1 - 0.55 * np.exp(-(np.minimum(at, 1 - at) / 0.045) ** 2)
    top = WRIST[1] + 0.003
    return [
        sweep("volta", path, nor, 0.0115 * pinch, 0.0010, m, 5.0, 40, True, folds, 0.0032),
        blob("no", (0.0078, 0.0052, 0.0070), m, (0, top + 0.0015, 0), 2.6, noise(256, 1024, 60, 102, 2.0, (1.5, 0.4)), 0.45),
        tail("ponta1", m, [(0.002, top + 0.002, 0.002), (0.012, top + 0.003, 0.016), (0.016, top - 0.001, 0.034), (0.024, top - 0.002, 0.052)], 0.015),
        tail("ponta2", m, [(-0.002, top + 0.002, 0.002), (-0.014, top + 0.003, 0.012), (-0.024, top - 0.002, 0.026), (-0.026, top - 0.004, 0.044)], 0.015, 1.5),
    ]


def fita_b():  # cordão vermelho em várias voltas, com nozinho
    m = cloth("pano", 110, (0.50, 0.08, 0.07), (0.17, 0.02, 0.03), (60, 14), 0.3)
    parts = []
    turns, n = 4, 1600
    for strand in (0, 1):
        path, nor, _ = oval(WRIST[0] + 0.0016, WRIST[1] + 0.0016, n, 0.0, turns, False)
        s = np.linspace(0, 1, n)
        spin = s * TAU * turns * 46 + strand * math.pi
        path += nor * (0.00085 * np.cos(spin))[:, None]
        path[:, 2] += (s - 0.5) * 0.017 + 0.00085 * np.sin(spin) + 0.0012 * np.sin(s * TAU * turns * 1.31)
        parts.append(sweep("fio", path, nor, 0.0011, 0.0011, m, 2.0, 8, False, repeat=30))
    top = WRIST[1] + 0.0035
    t = np.linspace(0, TAU, 160, endpoint=False)
    knot = np.stack([np.sin(t) + 2 * np.sin(2 * t), -np.sin(3 * t), (np.cos(t) - 2 * np.cos(2 * t)) * 0.9], 1) * 0.00155
    parts.append(wire("no", knot + np.array([0, top, 0]), 0.0017, m, 10, True, 4))
    for side, reach in ((1, 0.030), (-1, 0.024)):
        s = np.linspace(0, 1, 60)
        p = np.stack([side * 0.016 * np.sin(s * 1.9), top - 0.001 - 0.002 * s, 0.002 + reach * s], 1)
        parts.append(wire("ponta", p, 0.0013 * (1 + 0.5 * step(0.86, 0.95, s)), m, 10, False, 3))
    return parts


def fita_c():  # laço
    m = cloth("pano", 120, (0.42, 0.05, 0.08), (0.15, 0.01, 0.03), (220, 40), 0.2, sheen=0.5)
    folds = noise(256, 1024, 46, 121, 2.0, (0.25, 1.6))
    path, nor, _ = oval(WRIST[0] + 0.0012, WRIST[1] + 0.0012, 360)
    top = WRIST[1] + 0.003
    parts = [sweep("volta", path, nor, 0.0085, 0.0010, m, 5.0, 36, True, folds, 0.0022)]
    for side in (1, -1):
        a = np.linspace(0, TAU, 140)
        x = (1 - np.cos(a)) / 2
        p = np.stack([side * 0.025 * x, top + 0.003 + 0.0055 * np.sin(a) * x ** 0.6 + 0.002 * x, 0.003 * x], 1)
        out = np.cross(unit(np.gradient(p, axis=0)), np.array([0, 0, 1.0]))
        parts.append(sweep("laco", p, out, 0.0028 + 0.0075 * x ** 0.8, 0.0006, m, 4.0, 22, False, folds, 0.0012, 0.6))
    parts.append(blob("no", (0.0048, 0.0050, 0.0058), m, (0, top + 0.0026, 0), 2.6, folds, 0.4))
    parts.append(tail("ponta1", m, [(0.001, top + 0.001, 0.002), (0.010, top + 0.001, 0.018), (0.013, top - 0.002, 0.032), (0.019, top - 0.003, 0.046)], 0.013))
    parts.append(tail("ponta2", m, [(-0.001, top + 0.001, 0.002), (-0.009, top + 0.001, 0.016), (-0.016, top - 0.003, 0.030), (-0.017, top - 0.004, 0.042)], 0.013, 1.5))
    return parts


# ---- correntes ----


def links(count, length, width, radius, mat, gap, tilt=0.62):
    """Elos ao longo do pulso, um deitado para cada lado."""
    path, nor, _ = oval(WRIST[0] + gap, WRIST[1] + gap, count)
    parts = []
    t = np.linspace(0, TAU, 56, endpoint=False)
    along = np.sign(np.cos(t)) * (length - width) / 2 * step(0.0, 0.35, np.abs(np.cos(t))) + np.cos(t) * width / 2
    across = np.sin(t) * width / 2
    for i in range(count):
        tan = unit(path[(i + 1) % count] - path[i - 1])
        ang = tilt if i % 2 else -tilt
        side = np.array([0, 0, 1.0]) * math.cos(ang) + nor[i] * math.sin(ang)
        parts.append(wire("elo", path[i] + along[:, None] * tan + across[:, None] * side, radius, mat, 12))
    return parts


def corrente_a():  # ferro grosso
    return links(20, 0.0262, 0.0165, 0.0026, rust("ferro", 130, noise(*SMALL, 20, 131), 0.36, SMALL), 0.0055)


def corrente_b():  # prata fina com uma chave
    m = metal("prata_corrente", 140, noise(*SMALL, 30, 141), (0.80, 0.80, 0.82), (0.20, 0.19, 0.20), 0.24, 0.5, SMALL)
    k = metal("latao", 145, noise(*SMALL, 30, 146), (0.74, 0.57, 0.30), (0.22, 0.13, 0.05), 0.3, 0.5, SMALL)
    parts = links(38, 0.0136, 0.0086, 0.0013, m, 0.0028)
    top = WRIST[1] + 0.0060
    t = np.linspace(0, TAU, 72, endpoint=False)
    trefoil = 0.0062 * (1 + 0.16 * np.cos(3 * t))
    parts.append(wire("argola", np.stack([trefoil * np.sin(t), np.full(72, top), 0.0130 - trefoil * np.cos(t)], 1), 0.0015, k, 12, True, 2))
    s = np.linspace(0, 1, 40)
    stem = np.stack([np.zeros(40), top - 0.001 * s, 0.0185 + 0.026 * s], 1)
    parts.append(wire("haste", stem, 0.0015 + 0.0007 * (np.exp(-((s - 0.08) / 0.05) ** 2) + np.exp(-((s - 0.2) / 0.04) ** 2)), k, 14, False, 2))
    parts.append(blob("dente", (0.0034, 0.0011, 0.0014), k, (0.0038, top - 0.001, 0.0425), 6.0))
    parts.append(blob("dente", (0.0026, 0.0011, 0.0012), k, (0.0030, top - 0.0009, 0.0382), 6.0))
    parts.append(wire("elo", np.stack([np.zeros(72), top - 0.0012 + 0.0032 * np.cos(t), 0.0040 + 0.0052 * np.sin(t)], 1), 0.0012, m, 12))
    return parts


def corrente_c():  # com um cadeado
    m = metal("ferro_escuro", 150, noise(*SMALL, 30, 151), (0.50, 0.49, 0.50), (0.14, 0.12, 0.12), 0.34, 0.5, SMALL)
    b = metal("latao", 155, noise(256, 1024, 90, 156), (0.72, 0.53, 0.25), (0.20, 0.11, 0.05), 0.34, 0.8)
    black = metal("furo", 158, FLAT, (0.02, 0.02, 0.02), (0.01, 0.01, 0.01), 0.9, 0.0)
    parts = links(26, 0.0200, 0.0126, 0.0019, m, 0.0040)
    top = WRIST[1] + 0.0085
    s = np.linspace(0, math.pi, 50)
    arc = np.stack([0.0075 * np.cos(s), np.full(50, top), 0.0085 - 0.0085 * np.sin(s)], 1)
    leg = lambda x: np.stack([np.full(12, x), np.full(12, top), np.linspace(0.0150, 0.0088, 12)], 1)
    parts.append(wire("argola", np.concatenate([leg(0.0075), arc, leg(-0.0075)[::-1]]), 0.0019, m, 14, False, 2))
    parts.append(blob("corpo", (0.0122, 0.0046, 0.0100), b, (0, top, 0.0232), 5.0))
    parts.append(lathe("furo", [(0, 0.0004), (0.0021, 0.0004), (0.0023, 0.0)], black, 32, None, 0, TO_Y, (0, top + 0.0045, 0.0215)))
    parts.append(blob("fenda", (0.0010, 0.0005, 0.0030), black, (0, top + 0.0045, 0.0248), 4.0))
    return parts


# ---- sinetes ----


def blur(a, r):
    k = np.exp(-(np.arange(-3 * r, 3 * r + 1) / r) ** 2 / 2)
    k /= k.sum()
    for axis in (0, 1):
        a = np.apply_along_axis(lambda x: np.convolve(x, k, "same"), axis, a)
    return a


def seal(draw, size=512):
    """Gravura do sinete: desenho de -1 a 1 (x para a direita, y para cima), 0 onde a peça é cavada."""
    y, x = np.mgrid[0:size, 0:size] / size * 2 - 1
    cut = draw(x, y) | (np.abs(np.hypot(x, y) - 0.82) < 0.028)
    return 1 - np.clip(blur(cut.astype(float), 3), 0, 1)


def keyhole(x, y):
    r = np.hypot(x, y)
    rays = (np.abs((np.arctan2(x, y) / TAU * 16) % 1 - 0.5) < 0.10) & (r > 0.56) & (r < 0.72)
    return rays | (np.hypot(x, y - 0.14) < 0.19) | ((np.abs(x) < 0.09 + 0.10 * (0.14 - y)) & (y < 0.14) & (y > -0.40))


def eye(x, y):
    lid = np.maximum(np.hypot(x, y + 0.42), np.hypot(x, y - 0.42))
    far = np.hypot(x, y + 0.42)
    lash = (np.abs((np.arctan2(x, y + 0.42) / 0.26) % 1 - 0.5) < 0.12) & (far > 0.82) & (far < 1.0) & (np.abs(x) < 0.5) & (y > 0)
    r = np.hypot(x, y)
    return (np.abs(lid - 0.74) < 0.035) | (np.abs(r - 0.22) < 0.035) | (r < 0.11) | lash


def candle(x, y):
    stem = (np.abs(x) < 0.17) & (y < -0.02) & (y > -0.52)
    drip = (np.abs(x - 0.13) < 0.07) & (y < -0.02) & (y > -0.30)
    h = np.clip((y - 0.10) / 0.52, 0, 1)
    flame = (np.abs(x) < 0.17 * np.sin(h ** 0.65 * math.pi)) & (y > 0.10) & (y < 0.62)
    return (stem & ~drip) | flame | ((np.abs(y + 0.58) < 0.04) & (np.abs(x) < 0.40))


def signet(mat_of, draw, rx, rz, expo, seed):
    d = noise(256, 1024, 110, seed)
    path, nor, at = oval(FINGER + 0.0015, FINGER + 0.0015, 256)
    near = np.exp(-(np.minimum(at, 1 - at) / 0.13) ** 2)
    path += nor * (near * 0.0010)[:, None]
    parts = [sweep("aro", path, nor, 0.0036 * (1 + 0.95 * near), 0.0014 + 0.0012 * near, mat_of("aro", d, (256, 1024)), 3.0, 40, True, d, 0.0004)]
    cut = seal(draw)
    t = np.arange(160) / 160 * TAU
    rr = np.concatenate([np.linspace(0.001, 1, 100), 1 + 0.04 * np.sin(np.linspace(0.1, math.pi, 30))])
    drop = np.concatenate([np.zeros(100), np.linspace(0.0001, 0.0040, 30)])
    power = lambda c: np.sign(c) * np.abs(c) ** (2 / expo)
    px, pz = power(np.cos(t))[:, None] * rr, power(np.sin(t))[:, None] * rr
    u, v = np.clip(px * 0.5 + 0.5, 0.002, 0.998), np.clip(pz * 0.5 + 0.5, 0.002, 0.998)
    deep = (lookup(cut, u, v) - 1) * 0.0011
    deep[:, 100:] = 0
    rim = 0.0005 * np.exp(-((rr - 0.93) / 0.05) ** 2)
    pts = np.stack([px * rx, FINGER + 0.0066 + deep + rim - drop, -pz * rz], 2)
    uv = np.stack([np.concatenate([u, u[:1]]), np.concatenate([v, v[:1]])], 2)
    parts.append(mesh("selo", pts, uv, True, False, mat_of("selo", cut, (512, 512))))
    return parts


def sinete_a():  # ouro, com o buraco de fechadura dos lacres
    return signet(lambda n, d, s: metal("ouro_" + n, 160, d, (0.92, 0.70, 0.28), (0.26, 0.14, 0.04), 0.24, 0.85, s), keyhole, 0.0112, 0.0112, 2.0, 161)


def sinete_b():  # prata escura, oval, com um olho
    return signet(lambda n, d, s: metal("prata_" + n, 170, d, (0.66, 0.66, 0.69), (0.10, 0.10, 0.11), 0.28, 0.9, s), eye, 0.0135, 0.0105, 2.0, 171)


def sinete_c():  # bronze, quase quadrado, com uma vela
    return signet(lambda n, d, s: metal("bronze_" + n, 180, d, (0.62, 0.42, 0.24), (0.14, 0.08, 0.04), 0.32, 0.9, s), candle, 0.0108, 0.0118, 4.5, 181)


# ---- ataduras ----


def gauze(at, middle, half, seed, light, shade, dirt, blood):
    """Pano da faixa inteira. Cada ponto da textura sabe onde cai no pulso (x em volta, z ao longo do braço): assim a mancha
    de sangue atravessa as voltas em vez de se repetir em cada uma."""
    h, w = 128, 4096
    s = np.interp(np.arange(w) / w, np.linspace(0, 1, len(at)), at)
    v = (np.arange(h)[:, None] + 0.5) / h
    across = np.clip((0.5 - v) / 0.223, -1, 1)
    x = np.tile(((s + 0.5) % 1.0 - 0.5) * 0.352, (h, 1))
    z = np.interp(np.arange(w) / w, np.linspace(0, 1, len(at)), middle) + across * half
    yy, xx = np.mgrid[0:h, 0:w]
    weave = 0.5 + 0.25 * np.sin(xx * TAU / 5) * np.sign(np.sin(yy * TAU / 6)) + 0.25 * np.sin(yy * TAU / 6) * np.sign(np.sin(xx * TAU / 5))
    slub = noise(h, w, 4, seed + 1, 1.3, (0.15, 1.0))
    crease = noise(h, w, 22, seed + 2, 2.2, (0.22, 1.3))
    tone = mix(shade, light, np.clip(0.30 + 0.28 * weave + 0.4 * slub + 0.9 * (crease - 0.5), 0, 1))
    cloud = noise(512, 512, 60, seed + 3)
    tone = mix(tone, np.asarray(shade) * 0.6, step(0.5, 0.85, lookup(cloud, x / 0.2, z / 0.2)) * dirt)
    wet = np.zeros((h, w))
    if blood:
        big, small = noise(512, 512, 55, seed + 4, 3.2), noise(512, 512, 12, seed + 5, 2.2)
        turn = np.floor(s - at[0])
        soak = 1 + 0.14 * np.sin(turn * 2.4 + 1)  # cada volta chupou um tanto
        field = np.full((h, w), -9.0)
        for bx, bz, size in blood:
            field = np.maximum(field, (1 - np.hypot(x - bx, (z - bz) * 1.15) / (size * soak)) * min(size / 0.012, 1.0))
        field += (lookup(big, x / 0.07, z / 0.07) - 0.5) * 0.75 + (lookup(small, x / 0.05, z / 0.05) - 0.5) * 0.14 + (weave - 0.5) * 0.10
        tone = mix(tone, np.asarray(light) * (0.86, 0.62, 0.42), step(-0.34, -0.02, field) * 0.55)  # o soro, na borda
        red = step(-0.08, 0.20, field)
        tone = mix(tone, mix((0.50, 0.075, 0.05), (0.40, 0.03, 0.025), step(0.1, 0.35, field)) * (0.82 + 0.30 * weave[..., None]), red * 0.90)
        dry = step(0.26, 0.62, field + (slub - 0.5) * 0.3)
        tone = mix(tone, np.asarray((0.17, 0.025, 0.02)) * (0.8 + 0.4 * weave[..., None]), dry * 0.88)
        wet = red * (1 - dry * 0.6)
    edge = step(0.80, 1.0, np.abs(across))
    tone = mix(tone, tone * 0.42, edge * 0.85)
    return material("gaze", tone, 0.93 - 0.38 * wet, 0.0, weave * 0.35 + slub * 0.3 + crease * 1.3 - edge * 0.5, 1.8)


def wraps(seed, light, shade, turns=7, width=0.0165, drift=0.0030, cross=0.0075, dirt=0.3, ragged=0.10, blood=()):
    """Faixa enrolada à mão: as voltas vão inclinadas, se cruzam, e a ponta some por baixo."""
    n = turns * 200
    path, nor, at = oval(WRIST[0], WRIST[1], n, 0.42, turns, False)
    s = np.linspace(0, turns, n)
    sway = np.interp(s, np.linspace(0, turns, turns * 2), np.random.default_rng(seed).normal(0, 1, turns * 2))
    for _ in range(300):
        sway[1:-1] = (sway[:-2] + 2 * sway[1:-1] + sway[2:]) / 4
    middle = (s - turns / 2) * drift + cross * np.sin(s * TAU * 1.31 + 0.6) * (0.75 + 0.25 * np.sin(s * 1.7)) + sway * 0.0015
    path[:, 2] = middle
    lift = 0.0007 + s * 0.00075
    lift -= step(turns - 0.10, turns, s) * 0.0042  # a ponta enfiada
    path = path + nor * lift[:, None]
    hw = width / 2 * (1 + ragged * 2 * (noise(4, n, 9, seed + 1, 1.8)[0] - 0.5) + 0.22 * (noise(4, n, 60, seed + 6)[1] - 0.5))
    folds = noise(128, 4096, 20, seed + 2, 2.4, (0.2, 1.3))
    return sweep("faixa", path, nor, hw, 0.00045, gauze(at, middle, width / 2, seed, light, shade, dirt, blood), 6.0, 36, False, folds, 0.0011)


def atadura_a():  # limpa
    return [wraps(190, (0.84, 0.80, 0.71), (0.56, 0.50, 0.40), dirt=0.2)]


def atadura_b():  # com uma ferida por baixo
    spots = [(0.003, 0.001, 0.021), (-0.015, -0.006, 0.013), (0.021, 0.006, 0.010), (0.034, -0.007, 0.0035), (-0.034, 0.006, 0.003), (0.030, 0.013, 0.002), (-0.028, -0.013, 0.0022)]
    return [wraps(200, (0.80, 0.74, 0.63), (0.50, 0.43, 0.33), dirt=0.4, blood=spots)]


def atadura_c():  # velha e encardida, amarrada com um nó
    m = cloth("pano", 210, (0.50, 0.42, 0.31), (0.23, 0.18, 0.12), (220, 46), 0.3)
    top = WRIST[1] + 0.0065
    return [
        wraps(210, (0.54, 0.46, 0.34), (0.26, 0.20, 0.14), 6, 0.0160, 0.0030, 0.0080, 0.45, 0.22),
        blob("no", (0.0062, 0.0040, 0.0054), m, (0, top + 0.0005, 0), 2.6, noise(256, 1024, 60, 212, 2.2, (1.5, 0.4)), 0.4),
        tail("ponta1", m, [(0.002, top, 0.002), (0.012, top + 0.001, 0.014), (0.016, top - 0.002, 0.026), (0.022, top - 0.004, 0.038)], 0.011),
        tail("ponta2", m, [(-0.002, top, 0.002), (-0.013, top + 0.001, 0.010), (-0.021, top - 0.002, 0.020), (-0.025, top - 0.004, 0.032)], 0.011, 1.5),
    ]


# ---- o pulso de verdade ----


def wrist_shape():
    """Quanto o pulso medido (medir_pulso.gd) sai do oval, por altura e ângulo, já suavizado."""
    with open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "pulso.json"), encoding="utf-8") as f:
        rows = json.load(f)
    r = np.array([row["r"] for row in rows])
    a = (np.arange(144) + 0.5) / 144 * TAU
    extra = r - 1 / np.sqrt((np.sin(a) / WRIST[0]) ** 2 + (np.cos(a) / WRIST[1]) ** 2)
    top = extra.copy()
    for da in range(-5, 6):  # o ponto mais alto em volta, para a peça não raspar na pele depois de suavizada
        for dy in range(-2, 3):
            rolled = np.roll(extra, da, 1)
            top = np.maximum(top, rolled[np.clip(np.arange(len(rows)) + dy, 0, len(rows) - 1)])
    for _ in range(12):
        top = (np.roll(top, 1, 1) + 2 * top + np.roll(top, -1, 1)) / 4
        top = (np.vstack([top[:1], top[:-1]]) + 2 * top + np.vstack([top[1:], top[-1:]])) / 4
    return rows[0]["y"], rows[1]["y"] - rows[0]["y"], top + 0.0004


def fit_wrist(obj):
    """Empurra cada ponto da peça para fora ou para dentro conforme o pulso naquele lugar."""
    y0, dy, extra = wrist_shape()
    me = obj.data
    co = np.empty(len(me.vertices) * 3)
    me.vertices.foreach_get("co", co)
    co = co.reshape(-1, 3)
    u = (np.arctan2(co[:, 0], co[:, 1]) % TAU) / TAU * 144 - 0.5
    v = np.clip((co[:, 2] - y0) / dy, 0, len(extra) - 1.001)
    i, j = np.floor(u).astype(int), np.floor(v).astype(int)
    fu, fv = u - i, v - j
    i0, i1 = i % 144, (i + 1) % 144
    push = (extra[j, i0] * (1 - fu) + extra[j, i1] * fu) * (1 - fv) + (extra[j + 1, i0] * (1 - fu) + extra[j + 1, i1] * fu) * fv
    far = np.maximum(np.hypot(co[:, 0], co[:, 1]), 1e-6)
    co[:, :2] *= (1 + push / far)[:, None]
    me.vertices.foreach_set("co", co.ravel())
    me.update()


PIECES = {
    "anel_cobre": (cobre_a, cobre_b, cobre_c), "anel_ferro": (ferro_a, ferro_b, ferro_c),
    "dedal": (dedal_a, dedal_b, dedal_c), "fita": (fita_a, fita_b, fita_c),
    "corrente": (corrente_a, corrente_b, corrente_c), "sinete": (sinete_a, sinete_b, sinete_c),
    "atadura": (atadura_a, atadura_b, atadura_c),
}
for piece, makers in PIECES.items():
    for letter, make in zip("abc", makers):
        name = "%s_%s" % (piece, letter)
        if only not in name:
            continue
        bpy.ops.wm.read_factory_settings(use_empty=True)
        parts = make()
        bpy.ops.object.select_all(action="DESELECT")
        for part in parts:
            part.select_set(True)
        bpy.context.view_layer.objects.active = parts[0]
        if len(parts) > 1:
            bpy.ops.object.join()
        parts[0].name = name
        if piece in ("fita", "corrente", "atadura"):
            fit_wrist(parts[0])
        path = os.path.join(out_dir, name + ".glb")
        bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_yup=True)
        print("PECA", name, len(parts[0].data.polygons), os.path.getsize(path) // 1024, "KB")
