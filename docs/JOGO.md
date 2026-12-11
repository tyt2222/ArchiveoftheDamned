# Archive of the Damned

Roguelike deckbuilder em Godot 4, 2D ilustrado visto de cima, com cartas que se comportam como objetos 3D. Referências de ritmo: Slay the Spire, Balatro e Inscryption.

## Ideia principal
Você acorda numa mesa sem se lembrar de nada. Uma mão misteriosa propõe um jogo de cartas, em que cada carta é uma
lembrança que virou monstro e o seu baralho é tudo o que ainda resta na sua memória.

A história além disso ainda será escrita.

## Combate
- Três gavetas por lado. A gaveta só diz onde a carta fica: quem ataca escolhe o alvo.
- **Deck = memórias = vida.** Ataque direto apaga cartas do topo do deck. Sem cartas no deck, perde.
- **Turno:** compra, fase principal (baixar, virar, mudar posição), batalha e fim. O primeiro ataque encerra a fase principal.
- **Baixar:** em **ataque** (aberta, as habilidades de entrada disparam) ou **virada** (de costas, em defesa, nada dispara).
- **Virar:** a partir do turno seguinte. A carta fica em ataque e as habilidades de entrada disparam.
- **Mudar posição** (ataque ou defesa): uma vez por turno, nunca no turno em que entrou nem depois de atacar.
- **Controles:** segure a sua carta e arraste até o alvo para atacar; clique nela e aperte **Virar** para defender, voltar ao ataque ou revelar.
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
- Deck inicial: 5 lembranças e 15 Lacunas. Cada lembrança recuperada substitui uma Lacuna.
- A mão inicial vem com pelo menos 2 lembranças.
- Derrubar uma Lacuna não faz a carta evoluir.
- Criatura recém-invocada só ataca no próximo turno do dono.
- Evolui (fica Nítida) após 2 turnos do dono ou ao derrubar uma memória.
- Mão inicial de 4, deck de 20, compra 1 por turno.
- Mão de no máximo 5. A compra é um clique no monte e é obrigatória quando há espaço; com a mão cheia, a carta fica no baralho.

## Menu e salvamento
O jogo abre na tela de título: fichas de arquivo (Continuar, Nova run, Tutorial, Ajustes, Créditos, Sair). Todos os menus
aceitam setas e Enter; Esc fecha. A ficha de ajustes permite abandonar a run. A run é gravada em `user://run.save` ao
vencer uma sala, ao comprar na loja e quando a carta do Quill rasga. Fechar no meio de um duelo volta para o mapa.

## Rivais
| Rival | Regra | Jeito da mão |
|---|---|---|
| O Menino | nenhuma | Não para quieta: dedos soltos, pulinhos, bate a carta na mesa. |
| O Gatuno | As lembranças que ele derruba vão para o fundo do monte dele. De vez em quando a mão tenta furtar uma carta sua da mesa: clique nela para dar um tapa. | Rápida; rola os dedos em onda e escorrega para o seu lado. |
| O Faminto | nenhuma | Treme, fecha em garra, avança depressa e demora para soltar. |
| O Desenterrado | A Gaveta III fica trancada para os dois. | Anda aos trancos, um dedo pende, outros se contraem; tapa pesado. |
| A Nobre (última) | No primeiro turno ela abre a Sala do Tesouro, um terreno que não pode ser trocado. A cada 3 turnos dela, uma carta sua vira ouro: não faz nada e cai com um golpe. Vencida, ela oferece duas gemas e você fica com uma (por enquanto só enfeita a mesa). | Lenta e precisa, mínimo erguido, pousa a carta sem bater. |

Cada rival tem falas e voz próprias (`data/enemies/<id>.tres`) e uma mão (`data/hands/<id>.tres`: arte, juntas e
movimento). Para uma mão nova: JPEG em fundo preto em `art/maos/fonte/`, rodar `python tools/maos/recortar_maos.py`.

## Mapa
O tutorial leva ao mapa, que desce do alto: 6 fileiras de salas e o último rival. Três caminhos que se cruzam, sempre os mesmos
para a mesma semente. Salas: **Combate**, **Combate difícil** (rival mais forte), **Lembrança** (escolha 1 de 3 cartas; a
escolhida substitui um Husk), **Mercador** e **Último rival**. Vencer um combate também oferece 3 cartas. Derrota permite tentar a mesma
sala de novo ou recomeçar com um mapa novo.

**Mercador:** vende 3 cartas por fragmentos; a comprada substitui um Husk. Você começa com 3 fragmentos e ganha 2 por
combate (4 no difícil). Cartas fortes custam mais; um terreno custa 2.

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
3. "Ah, nossa, você faz muitas perguntas... Antes de eu responder, vamos jogar um jogo."
4. O tabuleiro aparece e a mão libera as ações aos poucos: baixar em ataque, encerrar o turno, arquivar um Husk,
   baixar virada, mudar de posição, atacar uma carta, atacar o monte e, por fim, jogar livre.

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
