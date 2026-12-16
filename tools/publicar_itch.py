"""Gera os executáveis do jogo e envia cada um ao itch.io com o butler.

Uso (de qualquer pasta):
    python tools/publicar_itch.py --target USUARIO/the-archive
    python tools/publicar_itch.py --target USUARIO/the-archive --so-linux
    python tools/publicar_itch.py --sem-enviar        # só gera, para conferir os pacotes

O alvo também pode vir da variável ITCH_TARGET, para não ficar escrito no repositório.
Antes do primeiro envio: `butler login` (uma vez) ou a variável BUTLER_API_KEY.

A versão enviada é a de application/config/version em project.godot, e cada plataforma vai
para o seu canal (windows e linux). O butler só manda o que mudou entre uma versão e outra.
"""
import argparse
import os
import re
import shutil
import subprocess
import sys
from pathlib import Path

PROJETO = Path(__file__).resolve().parent.parent
SAIDA = PROJETO / "build" / "itch"
PLATAFORMAS = {
	# canal: (preset do Godot, arquivo gerado)
	"windows": ("Windows", "TheArchive.exe"),
	"linux": ("Linux", "TheArchive.x86_64"),
	"web": ("Web", "index.html"), # só o tutorial roda no navegador
}


def achar(nome_env: str, candidatos: list[Path], comando: str) -> str:
	if os.environ.get(nome_env):
		return os.environ[nome_env]
	for caminho in candidatos:
		if caminho.exists():
			return str(caminho)
	achado = shutil.which(comando)
	if achado:
		return achado
	sys.exit(f"Não achei o {comando}. Aponte o caminho na variável {nome_env}.")


def versao() -> str:
	texto = (PROJETO / "project.godot").read_text(encoding="utf-8")
	achado = re.search(r'^config/version="([^"]+)"', texto, re.M)
	if not achado:
		sys.exit("project.godot não tem application/config/version.")
	return achado.group(1)


def gerar(godot: str, canal: str) -> Path:
	preset, arquivo = PLATAFORMAS[canal]
	pasta = SAIDA / canal
	if pasta.exists():
		shutil.rmtree(pasta)
	pasta.mkdir(parents=True)
	destino = pasta / arquivo
	print(f"\n== Exportando {preset} ==", flush=True)
	subprocess.run([godot, "--headless", "--path", str(PROJETO), "--export-release", preset, str(destino)], check=True)
	if not destino.exists() or sum(f.stat().st_size for f in pasta.iterdir()) < 10_000_000:
		sys.exit(f"A exportação de {preset} não gerou {arquivo} direito.")
	print(f"{arquivo}: {destino.stat().st_size / 1e6:.0f} MB")
	return pasta


def main() -> None:
	ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
	ap.add_argument("--target", default=os.environ.get("ITCH_TARGET"), help="usuario/pagina, como no endereço do itch.io")
	ap.add_argument("--sem-enviar", action="store_true", help="só gera os pacotes")
	ap.add_argument("--so-windows", action="store_true")
	ap.add_argument("--so-linux", action="store_true")
	ap.add_argument("--so-web", action="store_true")
	ap.add_argument("--versao", default=None, help="troca a versão enviada")
	args = ap.parse_args()
	if not args.sem_enviar and not args.target:
		sys.exit("Faltou o alvo: use --target USUARIO/pagina ou a variável ITCH_TARGET.")

	canais = [c for c in PLATAFORMAS if not (args.so_windows and c != "windows") and not (args.so_linux and c != "linux") and not (args.so_web and c != "web")]
	godot = achar("GODOT", [PROJETO.parent / "Godot_v4.7.2-stable_win64.exe"], "godot")
	numero = args.versao or versao()
	print(f"Versão {numero}; canais: {', '.join(canais)}")

	pastas = {canal: gerar(godot, canal) for canal in canais}
	if args.sem_enviar:
		print(f"\nPacotes prontos em {SAIDA}")
		return

	butler = achar("BUTLER", [Path(os.environ.get("LOCALAPPDATA", "")) / "butler" / "butler.exe"], "butler")
	for canal, pasta in pastas.items():
		print(f"\n== Enviando {canal} ==", flush=True)
		subprocess.run([butler, "push", "--fix-permissions", "--userversion", numero, str(pasta), f"{args.target}:{canal}"], check=True)
	print("\nPronto. O itch.io leva alguns minutos para processar os canais.")


if __name__ == "__main__":
	main()
