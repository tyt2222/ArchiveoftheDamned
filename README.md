# The Archive

Roguelike deckbuilder em Godot 4. Você acorda numa mesa sem se lembrar de nada; cada carta é uma
lembrança que virou monstro, e o seu baralho é tudo o que ainda resta na sua memória.

## O que tem no jogo

- Duelos em três gavetas por lado, com cartas em ataque, defesa ou viradas para baixo.
- O duelo acaba quando um lado fica sem cartas no monte e na mesa (a mão não conta); golpes no monte apagam cartas, de preferência as Lacunas.
- 14 monstros, 4 terrenos e as Lacunas, os buracos na memória.
- Um terreno por vez na mesa, valendo para os dois lados.
- Cinco rivais, cada um com mão, voz e, alguns, uma regra própria.
- Um mapa de salas com combates, lembranças e mercador.
- Tutorial e salvamento automático da run.
- Cinco idiomas: português, inglês, espanhol, russo e chinês simplificado.

## Como jogar

| Ação | Controle |
|---|---|
| Comprar | clique no monte |
| Baixar uma carta | arraste da mão até uma gaveta e escolha ataque ou virada |
| Baixar um terreno | arraste até o espaço **Terreno** |
| Arquivar (+1 de foco) | arraste a carta até **Arquivar** |
| Atacar | segure a sua carta e arraste até o alvo |
| Virar ou defender | clique na sua carta e aperte **Virar** |

As regras completas estão em [docs/JOGO.md](docs/JOGO.md).

## Rodar

Com o Godot 4.7, dentro desta pasta:

```
godot --path .
```

## Estrutura

| Pasta | O que tem |
|---|---|
| `scenes/battle/` | O duelo (`battle.gd`) e, em `parts/`, as partes dele: mão do rival, lupa, terreno, animações das habilidades e nome do rival. Em `terrains/`, `vfx/` e `ui/`, os terrenos, os efeitos visuais e os elementos de interface do duelo |
| `scenes/hand/` | As mãos (2D e 3D); os shaders delas ficam em `shaders/` |
| `scripts/battle/` | As regras do duelo, sem nada visual (é o que os testes cobrem) |
| `scripts/data/` | Os recursos: cartas, inimigos, mãos; `effects/` tem uma habilidade por arquivo |
| `scripts/table/` | A mesa em 3D vista de cima, a luz e o visual final |
| `data/` | Cartas, inimigos e mãos (`.tres`) |
| `art/maos/` | `2d/` tem as mãos em imagem; `<nome>3d/` tem o modelo, as juntas e os anéis de cada mão 3D; `fonte/` guarda os modelos de origem (fora do jogo e do exe) |
| `tools/` | Scripts de apoio (Blender, Python) e editores; `tools/teste/` tem os lançadores de teste manual |

## Testes

Regras do combate (termina com `OK`):

```
godot --headless --path . -s res://tests/test_battle.gd
```

Equilíbrio: o computador joga dos dois lados centenas de vezes e mostra a taxa de vitória contra cada
rival. Com `-- cartas`, mede também cada carta (leva alguns minutos).

```
godot --headless --path . -s res://tests/sim_balance.gd -- cartas
```

## Gerar o `.exe` para Windows

Precisa dos modelos de exportação do Godot (no editor: **Editor > Gerenciar modelos de exportação**).

```
mkdir build
godot --headless --path . --export-release Windows build/TheArchive.exe
```

Para mandar a alguém, compacte o `.exe` em um `.zip`.

## Gerar para Linux

Usa o modelo de exportação `linux_release.x86_64`, do mesmo pacote do Windows. Dá para gerar a partir do Windows:

```
mkdir build/linux
godot --headless --path . --export-release Linux build/linux/TheArchive.x86_64
```

O Windows não guarda a permissão de execução. No Linux, antes de abrir: `chmod +x TheArchive.x86_64`.

## Publicar no itch.io
`tools/publicar_itch.py` gera o Windows e o Linux e envia cada um ao seu canal com o [butler](https://itch.io/docs/butler/), que só manda o que mudou:

```
python tools/publicar_itch.py --target USUARIO/the-archive
```

A versão enviada é a de `application/config/version` em `project.godot`: suba esse número antes de publicar. Antes do primeiro envio, rode `butler login` uma vez (ou defina `BUTLER_API_KEY`). `--sem-enviar` só gera os pacotes em `build/itch/`, e `--so-windows` e `--so-linux` limitam a uma plataforma. O alvo também pode vir da variável `ITCH_TARGET`.

## Desempenho

Ajustes > Qualidade: Automática, Alta, Média ou Baixa (`scripts/ui/quality.gd`). Para medir cada tela, sem V-Sync:

```
godot --audio-driver Dummy --path . -s res://tools/medir.gd -- qualidade=baixa mapa duelo
```

## Pastas

| Pasta | Conteúdo |
|---|---|
| `scripts/battle/` | regras do combate e o adversário controlado pelo computador |
| `scripts/data/` | o formato de cartas, rivais e habilidades |
| `scripts/run/` | mapa, recompensas, mercador e salvamento |
| `scenes/` | telas: menu, tutorial, mapa, batalha e mercador |
| `data/` | cartas, rivais e mãos, um arquivo `.tres` cada |
| `art/`, `audio/` | imagens, fontes e sons |
| `translations/` | os textos em cada idioma |
| `tools/` | scripts que preparam arte e áudio |
| `tests/` | testes e simulador de equilíbrio |

## Adicionar conteúdo

- **Carta:** crie `data/cards/<id>.tres` a partir de uma parecida e inclua o id em `REWARDS`, em
  `scripts/run/run_state.gd`. A cor da emoção e o símbolo ficam em `scenes/card/card_face.gd`.
- **Habilidade:** um script novo em `scripts/data/` que estende `Effect`.
- **Texto novo:** escreva em português no código (com `Idioma.t("...")` se for desenhado à mão ou tiver
  `%d`/`%s`) e acrescente uma linha em `translations/textos.csv`. Se usar um ideograma novo, rode
  `tools/preparar_fontes.py`. Para trocar a redação em português sem mexer no código, preencha a coluna
  `pt` dessa linha: ela vale no lugar do texto do código (vazia, vale o próprio texto).
- **Ilustração de carta:** `art/cartas/<id>.png`, proporção 232x190.
- **Mão de rival:** JPEG em fundo preto em `art/maos/fonte/` e `python tools/maos/recortar_maos.py`
  (precisa do Pillow).

## Mais

- Regras e plano: [docs/JOGO.md](docs/JOGO.md)
- História: [docs/LORE.md](docs/LORE.md)
- Créditos de áudio: [audio/LICENCAS.md](audio/LICENCAS.md)
- Licenças das fontes: `art/fontes/LICENCA_*.txt`
- Créditos das texturas: [art/fundo/rivais/FONTE.txt](art/fundo/rivais/FONTE.txt)
