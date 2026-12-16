# Archive of the Damned

Roguelike deckbuilder em Godot 4, 2D ilustrado visto de cima, com cartas que se comportam como objetos 3D. Referências de ritmo: Slay the Spire, Balatro e Inscryption.

## Ideia principal
Você acorda numa mesa sem se lembrar de nada. Uma mão misteriosa propõe um jogo de cartas, em que cada carta é uma
lembrança que virou monstro e o seu baralho é tudo o que ainda resta na sua memória.

A história além disso ainda será escrita.

## Combate
- Três gavetas por lado. A gaveta só diz onde a carta fica: quem ataca escolhe o alvo.
- **O duelo acaba quando um lado fica sem monte e sem nenhuma lembrança na mão ou na mesa:** só husks sobrando não bastam. Sem monte, uma lembrança da mão ou da mesa (ao acaso) vira husk no começo de cada turno do lado. Ataque direto e o dano que sobra de uma carta derrubada apagam cartas do monte. O esquecimento é sorteado e prefere as Lacunas (peso 4 contra 1 das lembranças), então o dano gasta Husks antes de lembranças. Se os dois lados ficam só com husks ao mesmo tempo, vence quem atacou. Depois do 20º turno de um lado, o cansaço apaga uma carta dele por turno do monte, para nenhum duelo durar para sempre.
- **Turno:** compra, fase principal (baixar, virar, mudar posição), batalha e fim. O primeiro ataque encerra a fase principal.
- **Baixar:** em **ataque** (aberta, as habilidades de entrada disparam) ou **virada** (de costas, em defesa, nada dispara).
- **Virar:** a partir do turno seguinte. A carta fica em ataque e as habilidades de entrada disparam.
- **Mudar posição** (ataque ou defesa): uma vez por turno, nunca no turno em que entrou nem depois de atacar.
- **Controles:** segure a sua carta e arraste até o alvo para atacar; clique nela para **Pôr em defesa**, **Pôr em ataque** ou **Revelar**.
- **Atacar:** cada criatura em ataque, uma vez por turno.
  - Alvo em ataque: os dois se ferem. O dano que passa ao derrubar apaga cartas do dono.
  - Alvo em defesa: sem revide e nada passa.
  - Alvo virado: é revelado (habilidades disparam) e depois apanha como em defesa.
  - Ataque direto: só quando o rival não tem nenhuma carta na mesa.
- Uma carta virada não amadurece nem age enquanto não for revelada.
- **Terreno:** um único espaço, à direita da mesa, e ele vale para os dois lados. Custa 1 de foco, entra aberto, não ataca nem é atacado. Quem baixar um novo tira o que estava lá.
- **Foco:** +1 por turno, no máximo 2 (as duas velas). Arquivar uma carta da mão dá +1; com o foco cheio o jogo pede confirmação.
- Cada carta é uma **lembrança**, com uma habilidade própria. Não há ciclo de vantagem.
- **Lacunas** (custo 0, ataque 0, vida 1): os buracos na memória. Bloqueiam ou são arquivadas por foco.
- Deck inicial: 5 lembranças em duas cópias cada (10 cartas) e 10 Lacunas. Cada lembrança recuperada substitui uma Lacuna.
- A mão inicial vem com pelo menos 2 lembranças.
- Derrubar uma Lacuna não faz a carta evoluir.
- Criatura recém-invocada só ataca no próximo turno do dono.
- Evolui (fica Nítida) após 2 turnos do dono ou ao derrubar uma memória.
- Mão inicial de 4, deck de 20, compra 1 por turno.
- Mão de no máximo 5. A compra é um clique no monte e é obrigatória quando há espaço; com a mão cheia, a carta fica no baralho.

## Menu e salvamento
O jogo abre na tela de título: fichas de arquivo (Continuar, Nova run, Tutorial, Ajustes, Créditos, Sair). Todos os menus
aceitam setas e Enter; Esc fecha. A ficha de ajustes permite abandonar a run, trocar as teclas (Controles), mudar o tamanho do texto, o alto contraste e escrever o nome da emoção nas cartas (Acessibilidade), e ver as conquistas.

**Controle:** o analógico esquerdo move o cursor (o direito, mais devagar), A clica, X é o clique direito, B volta, Start abre os ajustes e o direcional anda pelos menus (`scripts/ui/gamepad_cursor.gd`). **Conquistas:** `scripts/run/achievements.gd`, gravadas em `user://conquistas.cfg`: uma por rival derrotado, uma para os Estranhos e duas reservadas para os finais (`Achievements.unlock("final_pena")` etc.). Se a extensão GodotSteam estiver presente, o mesmo id é enviado à Steam; nuvem e página de loja dependem da conta do Steamworks e ficam fora do jogo. A run é gravada em `user://run.save` ao
vencer uma sala, ao comprar na loja e quando a carta do Quill rasga. Fechar no meio de um duelo volta para o mapa.

## Rivais
| Rival | Regra | Jeito da mão |
|---|---|---|
| O Menino | nenhuma | Não para quieta: dedos soltos, pulinhos, bate a carta na mesa. |
| O Gatuno | As lembranças que ele derruba vão para o fundo do monte dele. De vez em quando a mão tenta furtar uma carta sua da mesa: clique nela para dar um tapa. | Rápida; rola os dedos em onda e escorrega para o seu lado. |
| O Faminto | nenhuma | Treme, fecha em garra, avança depressa e demora para soltar. |
| O Desenterrado | A Gaveta III fica trancada para os dois. | Anda aos trancos, um dedo pende, outros se contraem; tapa pesado. |
| A Mercenária (rara: 12% das salas de duelo da terceira fileira em diante) | A cada 2 turnos dela, um tiro de 1 na sua carta aberta de maior ataque. Baralho de ataque: Fang, Jolt, Gnash, Spite. Inspirada na Little Red Riding Hooded Mercenary. | Parada, de luva escura e faixas cinza com a barra do casaco vermelha; o indicador aperta um gatilho de vez em quando. No tiro, a mão sai da tela, volta segurando um revólver, atira (clarão, fumaça, cápsula, coice) e leva a arma embora. |
| A Nobre (última) | No primeiro turno ela abre a Sala do Tesouro, um terreno que não pode ser trocado. A cada 5 turnos dela, uma carta sua vira ouro: mantém a aparência e a vida, mas não ataca nem usa a habilidade. Vencida, ela oferece duas gemas e você fica com uma (por enquanto só enfeita a mesa). | Lenta e precisa, mínimo erguido, pousa a carta sem bater. |

A mão de cada rival também baixa as cartas do seu jeito (`_hand_places` e `_settle_card` em `scenes/battle/battle.gd`, pelo `style` da mão): o Menino finge duas vezes e a carta quica; o Gatuno passa rente à mesa sem parar; o Faminto arranca para o alto e bate forte; o Desenterrado desce em dois trancos e a carta raspa e assenta torta; a Nobre ergue a carta, mostra e a deixa pousar; a Mercenária baixa em linha reta, seca.

Esquecer é um evento: a carta apagada sai do monte, a tinta borra e some até sobrar papel em branco (`forget` em `scenes/card/card.gdshader`) e o papel queima. A música acompanha o monte: quanto menos cartas, mais abafada e lenta (`scripts/audio/ambience.gd`), e um limitador no canal principal impede que muitos efeitos juntos estourem.

Cada rival tem falas e voz próprias (`data/enemies/<id>.tres`) e uma mão (`data/hands/<id>.tres`: arte, juntas e
movimento). Para uma mão nova: JPEG em fundo preto em `art/maos/fonte/`, rodar `python tools/maos/recortar_maos.py`.

### Como cada rival joga
A IA de `scripts/battle/enemy_ai.gd` tem uma base e um estilo por rival (`ai` em `data/enemies/*.tres`, ajustes em `EnemyAI.STYLES`):

| Rival | Estilo | Na prática |
|---|---|---|
| Menino | impulsivo | baixa tudo aberto, às vezes esquece de atacar e às vezes ataca sem pensar; vai muito no monte |
| Gatuno | oportunista | esconde metade das cartas e persegue as lembranças mais caras, que viram dele |
| Faminto | voraz | baixa tudo aberto, aceita qualquer troca e vai direto no monte |
| Desenterrado | muralha | fica em defesa, esconde cartas e só se levanta para um ataque que compensa, no máximo 3 por turno |
| Nobre | dona do jogo | guarda as cartas baratas até a mão encher, abre com o terreno e só ataca sem pagar nada |
| Mercenária | caçadora | baixa aberto e foca sempre a carta mais forte do adversário |

### Cartas e baralho de cada rival
Cada rival tem um baralho próprio (`data/enemies/*.tres`) com cartas exclusivas (`data/cards/`), e a IA as joga pelo `ai_value` de cada efeito (`Effect.ai_value`, usado em `EnemyAI._score` e `_spell_score`):

| Rival | Cartas exclusivas | O que fazem |
|---|---|---|
| Menino | Caixa-surpresa, Pião, Bola | Caixa: emboscada de 2 e volta à mão ao cair; Pião troca de gaveta sozinho; Bola volta ao topo do monte ao cair |
| Gatuno | Gazua, Mão-leve, Sombra Alta | Gazua vira todas as cartas viradas; Mão-leve e Sombra Alta (ao bater direto) levam uma carta da mão rival para o fundo do monte dele |
| Faminto | Fartura, Banquete, Osso | Fartura ganha +1 de ataque a cada carta que derruba; Banquete sacrifica a mais fraca e compra 2 (a IA só o usa com uma Lacuna ou carta fraca na mesa); Osso apaga 2 cartas de quem o derruba |
| Desenterrado | Cova, Raiz, Lápide | Cova enterra quem ataca por um turno; Raiz cura as vizinhas; Lápide é parede |
| Mercenária | Contrato, Munição, Cano Curto | Contrato marca a carta mais forte (+1 de dano recebido); Munição reforça o próximo tiro; Cano Curto fura a defesa |
| Nobre | Súdito, Herdeiro, Estátua | Súdito, ao cair, dá +1 de ataque e de vida à aliada mais forte; Herdeiro evolui no turno seguinte (em Soberano); Estátua vira ouro uma carta do adversário |
| Marionetista | Marionete, Carretel | Carretel prende um fio assim que entra |

Depois de vencer um rival pela primeira vez, as cartas dele passam a aparecer nas recompensas e no mercador (`RunState.UNLOCKS`).

Metas de vitória do jogador (simulador, `tests/sim_balance.gd`, que aceita nomes de rivais depois de `--`):
Menino 80%, Gatuno 70%, Faminto 60%, Desenterrado 55%, Mercenária 50%, Nobre 45%, Marionetista 50%.

Cada rival tem a sua trilha (`music` em `data/enemies/*.tres`, `audio/musica_*.ogg`, geradas por `tools/gerar_musicas.py`); sem `music`, toca a de batalha comum. Uma trilha com `_tensao.ogg` ao lado (todas menos a da Mercenária) ganha essa camada conforme o monte do jogador acaba; sem ela, a música fica abafada. O menu e o tutorial têm as suas (`musica_menu.ogg` e `musica_quill.ogg`).

## Mapa
O tutorial leva ao mapa, que desce do alto: 6 fileiras de salas e o último rival. Três caminhos que se cruzam, sempre os mesmos
para a mesma semente. Salas: **Combate**, **Combate difícil** (rival mais forte), **Lembrança** (escolha 1 de 3 cartas; a
escolhida substitui um Husk), **Mercador** e **Último rival**. Vencer um combate também oferece 3 cartas. Derrota permite tentar a mesma
sala de novo ou recomeçar com um mapa novo.

**Estranhos:** 65% das salas de combate comum (menos a rara da Mercenária) trazem o Estranho, o NPC genérico com mão e tom de pele sorteados. Ele ganha força com a fileira (`tier`, em `RunState.empowered`). O sorteio usa outra semente: os mapas antigos não mudam.

**Mercador:** vende 3 cartas por fragmentos; a comprada substitui um Husk. Você começa com 3 fragmentos e ganha 2 por
combate (4 no difícil). Cartas fortes custam mais; um terreno custa 2.

**Tesouro:** 2 por mapa, a partir da segunda fileira. Um baú pequeno (modelo 3D em `art/bau/tripo/`, arrumado por `scenes/treasure/chest_model.gd`) chega já aberto,
com uma sombra de contato na mesa. Dentro há 4 a 7 fragmentos, uma pedra ou um terreno, sempre o mesmo para a mesma semente e sala. O terreno fica
encostado no fundo do baú (passe o mouse para vê-lo inteiro): **Levar** (substitui um Husk) ou **Passar** (ele queima). Sem Husk
para trocar, o baú traz fragmentos. Terrenos só saem dos baús e do mercador, que sempre guarda um na última prateleira.
As pedras são 3D em todo o jogo (`GemMesh`).

## Vozes
Seis vozes de murmúrio: a 0 é a do tutorial (grave, sempre igual) e de 1 a 5 são as dos rivais, uma para cada.

## Monstros
Cada monstro carrega uma emoção, mostrada na cor da carta. Os nomes são em inglês; o resto do texto é em português.

| Monstro | id | Emoção | Custo | ATQ/Vida | Habilidade |
|---|---|---|---|---|---|
| Wick (inicial) | wick | saudade | 1 | 2/3 | Calor: cura os outros em 1 |
| Rust (inicial) | rust | euforia | 2 | 2/2, sharp 3/3 | Embalo: ataca na hora |
| Slump (inicial) | slump | luto | 2 | 1/4, sharp 2/6 | Peso: sofre 1 de dano a menos |
| Maw (inicial) | maw | raiva | 2 | 3/2, sharp 4/4 | Estrondo: 1 de dano à frente |
| Creak (inicial) | creak | ansiedade | 2 | 2/3 | Eco: compra 1 carta |
| Lurk | lurk | medo | 1 | 2/2, sharp 3/3 | Vulto: +1 no ataque direto. Emboscada: se atacado virado, 1 de dano em quem atacou (sharp 2) |
| Shriek | shriek | desespero | 1 | 2/1 | Susto: o rival esquece 1 |
| Drip | drip | melancolia | 2 | 1/3 | Garoa: apaga 1 por turno |
| Knot | knot | culpa | 1 | 1/4 | Emboscada: se atacado virado, 2 de dano em quem atacou |
| Chime | chime | alívio | 1 | 2/2 | Despedida: ao cair, o dono compra 1 |
| Gnash | gnash | inveja | 2 | 3/2 | Perfurar: o dano que sobra passa mesmo contra defesa |
| Moth | moth | vergonha | 1 | 2/2 | Embalo: ataca na hora |
| Wail | wail | pânico | 2 | 2/3 | Estrondo: 2 de dano à frente |
| Dusk | dusk | cansaço | 2 | 2/3 | Peso: sofre 1 de dano a menos. Calor: cura os outros em 1 |
| Husk (lacuna) | husk | vazio | 0 | 0/1 | nenhuma |

Por enquanto o retrato é um ponto de interrogação. Ilustrações finais: salvar em `art/cartas/<id>.png`, proporção quase quadrada (232x190); entram no lugar do ponto de interrogação.

## Magias e armadilhas
Cartas que não são criaturas e não vão para as gavetas. Custam foco como as outras. Saem das recompensas e do mercador.

- **Magia** (ex.: Rascunho, custo 1: compre 2 cartas). Arraste sobre a mesa; o efeito vem na hora e a carta se gasta.
- **Armadilha** (ex.: Pregos, custo 1: o ataque falha e quem atacou leva 2). Arraste para trás do seu monte: ela fica ali, virada ("ARMADA"), até uma carta do rival atacar. Só uma por jogador; passar o mouse mostra qual é.
- Dos dois lados, magia e armadilha vão ao centro da mesa com o nome e o efeito, esperam uns segundos (clique ou Espaço adianta) e só então agem, com a carta ainda à vista. As últimas 5 jogadas ficam na borda direita; passar o mouse mostra a carta e o que ela fez.
- A IA também usa: arma a armadilha quando você tem criaturas (uma por vez) e lança magias de compra se a mão não vai estourar; a mão do rival mostra a carta e a coloca. O simulador de equilíbrio (`tests/sim_balance.gd`) já joga com elas, e os baralhos dos rivais foram afinados com isso.

## Terrenos
Custo 1. Há um só em jogo, e o efeito vale para os dois lados.

| Terreno | id | Efeito |
|---|---|---|
| Fogueira | fogueira | todas as cartas causam 1 de dano a mais. A mesa fica em brasa e o fogo sobe a cada golpe |
| Porão | porao | todo golpe entre cartas causa 1 de dano a menos (ataque direto e habilidades não mudam). A mesa vira um porão de pedra com um lampião, que balança a cada golpe |
| Jardim | jardim | no começo de cada turno, cura 2 nas cartas de quem vai jogar. A mesa se cobre de musgo, folhas e flores |
| Goteira | goteira | a cada 3 turnos, os dois lados perdem 1 carta do monte. A mesa vira um rio |

## Tutorial
1. O jogador acorda confuso; uma mão misteriosa dá um tapa na mesa: "Ei! Acorda!"
2. Ele escolhe entre "O que aconteceu?" e "Onde eu estou?".
3. "Quer respostas? Então jogue comigo." O tabuleiro aparece e vêm três desafios curtos, com a mesa já montada
   (`scenes/tutorial/lesson.gd`) e o objetivo escrito no alto. Errou: a mesa volta ao começo; na segunda falha vem uma dica.
   - **Esvazie o baralho do rival** (guiado): jogar, atacar, o dano que sobra e o golpe direto no baralho.
   - **Sobreviva a este turno:** descartar o Husk acende a vela que falta, e o Mope de costas segura os dois ataques.
   - **Vença neste turno:** o Rust abre a defesa e o Loom acerta o baralho; na ordem trocada não dá.
4. O Quill limpa a mesa, entrega a carta dele e explica o trabalho.

O resto aparece nos duelos como aviso de uma vez só (`scenes/battle/ui/first_time.gd`, visto em `user://dicas.cfg`):
comprar, carta de costas do rival, terreno, magia, armadilha, evolução, mão cheia, baralho acabando e encerrar.
"Rever dicas", em Ajustes > Acessibilidade, mostra todos de novo.

## Palavras do português
Os textos em português do código são as chaves de `translations/textos.csv`; a coluna `pt` troca o que aparece na tela.
Uma palavra para cada coisa: baralho (monte), descartar (arquivar), vela (foco), de costas (virada), destruir (derrubar),
evoluída (nítida), espaço (gaveta), jogar e comprar (baixar e puxar). As cartas têm nome do dia a dia em português.

## Plano
- [x] Duelo contra IA, combate animado
- [x] Mão do adversário com ossos, uma por rival (`art/maos/`; a do tutorial é `npc.png`); o jogador não tem mão na tela
- [x] Montes empilhados e tutorial
- [x] Cartas em papel desenhadas por código, inclinação 3D, foil e queima ao arquivar
- [x] Menu de ajustes
- [ ] Ilustrações dos monstros
- [ ] Nova história
- [x] Mapa da run, recompensas e mercador
- [x] Posições de combate, cartas viradas e terrenos

## Ideias anotadas

Feitas:
- **3. Golpes com peso:** pausa no impacto, tremor (respeita o ajuste), rasgo no papel e carta derrubada queimando em cinzas.
- **4. A mão reage:** comentários quando você perde um monstro, evolui um ou fica com 5 cartas no monte (fora do tutorial).

Para mais tarde:
- **5. Mapa entre combates:** escolher o caminho, com eventos (recuperar uma lembrança, melhorar uma, apagar um Husk). (feito: Combate, Combate difícil, Lembrança, Mercador e Último rival; sem eventos)
- **6. Objetos na mesa:** itens com efeito permanente (uma vela extra, um relógio que adia um ataque).
- **7. Rivais com regra própria:** por exemplo, uma gaveta trancada. (feito: Gatuno, Desenterrado e a Nobre)
- **8. Fragmentos:** cada lembrança recuperada revela uma frase do passado; o jogador monta a história.
- **9. Ambiente:** luz de lampião com bordas escuras, poeira no ar e som de fundo.
- **10. Arte dos monstros:** trocar os "?" pelas ilustrações.

## Pedras e modo infinito
- Vencer a Nobre dá uma pedra e abre o **modo infinito**: um mapa novo com o mesmo baralho, pedras e fragmentos (+6).
  A cada volta, as cartas dos rivais ganham +1 de vida, e +1 de ataque a cada duas voltas.
- No mapa, o montinho no canto direito abre o baralho. Arrastar uma pedra até uma lembrança a crava nela para sempre
  (uma por carta; Husks e terrenos não aceitam). A carta passa a brilhar na cor da pedra, inclusive de costas no monte.

| Pedra | Efeito |
|---|---|
| Rubi | +1 de ataque e +2 de vida |
| Safira | +4 de vida |
| Esmeralda | custa 1 vela a menos e +2 de vida |
| Ametista | +1 de ataque e +3 de vida |
| Topázio | +3 de ataque e +1 de vida |
| Diamante | +2 de ataque e +3 de vida |

## Cartas de força bruta e Elo

| Monstro | Velas | Ataque/Vida | Habilidade |
|---|---|---|---|
| Pebble | 1 | 2/4 | nenhuma |
| Clam | 1 | 0/6 | nenhuma |
| Fang | 1 | 3/1 | nenhuma |
| Bellow | 2 | 5/2 | nenhuma |
| Oaf | 2 | 2/6 | nenhuma |
| Loom | 2 | 4/4 | nenhuma |
| Mope | 2 | 1/7 | nenhuma |
| Thorn | 2 | 2/5 | Emboscada 2 |
| Murmur | 2 | 1/5 | Calor 1 |
| Jolt | 1 | 3/2 | Embalo |
| Gloom | 2 | 2/5 | Peso 1 |
| Pry | 1 | 1/3 | Eco |
| Quake | 2 | 3/4 | Estrondo 1 |
| Spite | 2 | 4/3 | Perfurar |
| Tether | 1 | 1/3 | Elo: liga-se à sua outra carta de maior ataque e cai no lugar dela (ela fica com 1 de vida) |

## O livro
No menu principal, **Livro** mostra as cartas e habilidades que o jogador já viu, em qualquer run
(guardado em `user://colecao.cfg`). As que ainda não apareceram ficam de costas.
