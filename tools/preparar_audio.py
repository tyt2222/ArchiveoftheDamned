# Aparar, nivelar e converter os sons baixados para audio/<som>_<n>.ogg.
# Uso: python tools/preparar_audio.py <pasta com os pacotes baixados> <pasta audio do projeto>
import subprocess, sys, re, os

src, dst = sys.argv[1], sys.argv[2]
FADE = 0.03

# som -> (duração máxima em segundos, arquivos)
CAS = "cassino/Audio/"
RPG = "rpg/OGG/"
WOOD = "madeira/"
SOUNDS = {
    "passar": (0.22, [CAS + "card-slide-%d.ogg" % i for i in (1, 2, 3, 4)]),
    "pegar": (0.35, [CAS + "card-slide-%d.ogg" % i for i in (5, 6, 7, 8)]),
    "baixar": (0.30, [CAS + "card-place-%d.ogg" % i for i in (1, 2, 3, 4)]),
    "comprar": (0.38, [CAS + "card-shove-%d.ogg" % i for i in (1, 2, 3, 4)]),
    "virar": (0.34, [RPG + "bookFlip2.ogg", RPG + "bookFlip3.ogg"]),
    "livro_abre": (0.2, [RPG + "bookOpen.ogg"]),
    "livro_folhas": (0.8, [RPG + "bookFlip1.ogg"]),
    "livro_fecha": (0.3, [RPG + "bookClose.ogg"]),
    "livro_pousa": (0.36, [RPG + "bookPlace%d.ogg" % i for i in (1, 2, 3)]),
    "negado": (0.35, [WOOD + "wood_close_01.ogg", WOOD + "wood_close_02.ogg"]),
    "carimbo": (0.34, [RPG + "bookPlace%d.ogg" % i for i in (1, 2, 3)]),
    # Cada arquivo de impacto é uma montagem de 5 golpes a cada 1 s; recorta um a um.
    "golpe": (0.40, [("impacto/punch.ogg", s) for s in (0.47, 1.47, 2.47, 3.47, 4.47)] + [("impacto/impact.ogg", s) for s in (0.47, 1.47)]),
    "ataque": (0.2, ["swish/swishes/swish-%d.wav" % i for i in (3, 4, 5, 8)]),
    "tapa": (0.5, [WOOD + "wood_slam_0%d.ogg" % i for i in (1, 2, 3, 4)]),
    "queimar": (1.1, ["fogo/fire-1.ogg", "papel/paper_crushed_-_1.mp3"]),
    "apagar": (0.5, ["papel/paper_ripped_-_1.mp3", "papel/paper_sound_-_1.mp3"]),
    "nitida": (0.4, [WOOD + "metal_hit_01.ogg", WOOD + "metal_hit_05.ogg"]),
    "caco": (0.26, [CAS + "chips-collide-%d.ogg" % i for i in (1, 2, 3, 4)]),
    "recolher": (0.4, [CAS + "chips-stack-1.ogg", CAS + "chips-stack-3.ogg", RPG + "handleCoins2.ogg"]),
    "balanca": (0.5, [RPG + "creak3.ogg", WOOD + "metal_spring_02.ogg"]),
    "mesa": (0.3, [WOOD + "wood_hit_0%d.ogg" % i for i in (5, 6, 7)]),
}


def run(*args):
    return subprocess.run(args, capture_output=True, text=True)


def convert(inp, out, limit, loud=None, start=None):
    cut = "atrim=start=%.3f,asetpts=PTS-STARTPTS," % start if start is not None else ""
    trim = cut + "silenceremove=start_periods=1:start_threshold=-45dB,areverse,silenceremove=start_periods=1:start_threshold=-45dB,areverse"
    chain = trim + (",atrim=0:%.3f,afade=t=out:st=%.3f:d=%.3f" % (limit, max(limit - FADE, 0), FADE) if limit else "")
    probe = run("ffmpeg", "-i", inp, "-af", chain + ",volumedetect", "-f", "null", "-")
    match = re.search(r"max_volume: (-?[\d.]+) dB", probe.stderr)
    gain = (-3.0 - float(match.group(1))) if match else 0.0
    if loud is not None:
        gain = 0.0
    filters = chain + (",volume=%.2fdB" % gain)
    if loud is not None:
        filters = chain + (",loudnorm=I=%d:TP=-2:LRA=11" % loud)
    run("ffmpeg", "-y", "-i", inp, "-af", filters, "-ac", "1", "-ar", "44100", "-c:a", "libvorbis", "-q:a", "4", out)


for name, (limit, files) in SOUNDS.items():
    for index, file in enumerate(files, 1):
        out = "%s/%s_%d.ogg" % (dst, name, index)
        path, start = file if isinstance(file, tuple) else (file, None)
        convert(os.path.join(src, path), out, limit, start=start)
        print(name, index, round(os.path.getsize(out) / 1024), "KB")

# Carta destruída: batida grave, o papel rasgando e o fogo que a consome, mixados dos sons acima.
def destroyed(hit, rip, out):
    graph = ("[0]lowpass=f=2200[hit];"
             "[1]highpass=f=180,lowpass=f=3800,adelay=25,volume=0.5[rip];"
             "[2]atrim=0:0.75,lowpass=f=4500,afade=t=in:d=0.1,afade=t=out:st=0.35:d=0.4,adelay=90,volume=0.8[fire];"
             "[hit][rip][fire]amix=inputs=3:duration=longest:normalize=0")
    files = ["-i", "%s/%s.ogg" % (dst, hit), "-i", "%s/%s.ogg" % (dst, rip), "-i", "%s/queimar_1.ogg" % dst]
    probe = run("ffmpeg", *files, "-filter_complex", graph + ",volumedetect", "-f", "null", "-")
    gain = -4.0 - float(re.search(r"max_volume: (-?[\d.]+) dB", probe.stderr).group(1))
    run("ffmpeg", "-y", *files, "-filter_complex", graph + ",volume=%.2fdB" % gain, "-ac", "1", "-ar", "44100", "-c:a", "libvorbis", "-q:a", "4", out)


for index, (hit, rip) in enumerate([("golpe_2", "apagar_1"), ("golpe_3", "apagar_2"), ("golpe_5", "apagar_1")], 1):
    destroyed(hit, rip, "%s/derrubar_%d.ogg" % (dst, index))


# Música e ambiente: em loop, nivelados para o mesmo volume.
def loop(inp, out, fade, loud):
    length = float(run("ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", inp).stdout)
    graph = ("[0]atrim=%.3f:%.3f,asetpts=PTS-STARTPTS[body];[0]atrim=%.3f:%.3f,asetpts=PTS-STARTPTS[tail];"
             "[0]atrim=0:%.3f,asetpts=PTS-STARTPTS[head];[tail][head]acrossfade=d=%.3f[join];[body][join]concat=n=2:v=0:a=1,loudnorm=I=%d:TP=-2:LRA=11") % (
        fade, length - fade, length - fade, length, fade, fade, loud)
    run("ffmpeg", "-y", "-i", inp, "-filter_complex", graph, "-ac", "2", "-ar", "44100", "-c:a", "libvorbis", "-q:a", "3", out)
    print(os.path.basename(out), round(os.path.getsize(out) / 1024), "KB")


loop(src + "/horror01/Ambient Horror Track 01/ambient_horror_track01.ogg", dst + "/musica_calma.ogg", 1.5, -23)
loop(src + "/horrorloop/horror_loop.mp3", dst + "/musica_batalha.ogg", 2.0, -23)
