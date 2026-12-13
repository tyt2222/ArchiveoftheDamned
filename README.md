# Archive of the Damned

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
godot --headless --path . --export-release Windows build/ArchiveOfTheDamned.exe
```

Para mandar a alguém, compacte o `.exe` em um `.zip`.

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
