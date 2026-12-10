# Archive of the Damned

Roguelike deckbuilder em Godot 4, 2D ilustrado visto de cima, com cartas que se comportam como objetos 3D. Referências de ritmo: Slay the Spire, Balatro e Inscryption.

## Ideia principal
Você acorda numa mesa sem se lembrar de nada. Uma mão misteriosa propõe um jogo de cartas, em que cada carta é uma
lembrança que virou monstro e o seu baralho é tudo o que ainda resta na sua memória.

A história além disso ainda será escrita.

## Combate
- Três gavetas (colunas) por lado.
- **Deck = memórias = vida.** Dano em gaveta vazia apaga cartas do topo do deck. Sem cartas no deck, perde.
- **Foco:** +1 por turno, no máximo 2 (as duas velas). Arquivar uma carta da mão dá +1; com o foco cheio o jogo pede confirmação.
- Cada carta é uma **lembrança**, com uma habilidade própria. Não há ciclo de vantagem.
- **Lacunas** (custo 0, ataque 0, vida 1): os buracos na memória. Bloqueiam ou são arquivadas por foco.
- Deck inicial: 5 lembranças e 15 Lacunas. Cada lembrança recuperada substitui uma Lacuna.
- A mão inicial vem com pelo menos 2 lembranças.
- Derrubar uma Lacuna não faz a carta evoluir.
- Criatura recém-invocada só ataca no próximo turno do dono. Não há contra-ataque.
- O dano que sobra ao derrubar uma criatura se perde: só ataque em gaveta vazia (ou habilidade) apaga cartas.
- Evolui (fica Nítida) após 2 turnos do dono ou ao derrubar uma memória.
- Mão inicial de 4, deck de 20, compra 1 por turno.
- Mão de no máximo 5. A compra é um clique no monte e é obrigatória quando há espaço; com a mão cheia, a carta fica no baralho.

## Menu e salvamento
O jogo abre na tela de título: fichas de arquivo (Continuar, Nova run, Tutorial, Ajustes, Créditos, Sair). Todos os menus
aceitam setas e Enter; Esc fecha. A ficha de ajustes permite abandonar a run. A run é gravada em `user://run.save` ao
vencer uma sala, ao comprar na loja e quando a carta do Quill rasga. Fechar no meio de um duelo volta para o mapa.

## Rivais
| Rival | Regra |
|---|---|
| O Porteiro | A Gaveta III fica trancada para os dois. |
| O Colecionador | As lembranças que ele derruba vão para o fundo do monte dele. |
| O Afogado (último) | A cada 3 turnos dele, você esquece 2 cartas. |

## Mapa
O tutorial leva ao mapa, que desce do alto: 6 fileiras de salas e o último rival. Três caminhos que se cruzam, sempre os mesmos
para a mesma semente. Salas: **Combate**, **Combate difícil** (rival mais forte), **Lembrança** (escolha 1 de 3 monstros; o
escolhido substitui um Husk) e **Último rival**. Vencer um combate também oferece 3 monstros. Derrota permite tentar a mesma
sala de novo ou recomeçar com um mapa novo.

## Vozes
Seis vozes de murmúrio: a 0 é a do tutorial (grave, sempre igual) e de 1 a 5 são as dos rivais; cada sala sorteia a sua.

## Monstros
Cada monstro carrega uma emoção, mostrada na cor da carta. Os nomes são em inglês; o resto do texto é em português.

| Monstro | id | Emoção | Custo | ATQ/Vida | Habilidade |
|---|---|---|---|---|---|
| Wick (inicial) | wick | saudade | 1 | 1/3 | Calor: cura os outros em 1 |
| Rust (inicial) | rust | euforia | 2 | 2/2, sharp 3/3 | Embalo: ataca na hora |
| Slump (inicial) | slump | luto | 2 | 1/4, sharp 2/6 | Peso: sofre 1 de dano a menos |
| Maw (inicial) | maw | raiva | 2 | 3/2, sharp 4/4 | Estrondo: 1 de dano à frente |
| Creak (inicial) | creak | ansiedade | 2 | 2/2 | Eco: compra 1 carta |
| Lurk | lurk | medo | 1 | 2/1, sharp 3/3 | Vulto: +1 em gaveta vazia |
| Shriek | shriek | desespero | 1 | 2/1 | Susto: o rival esquece 1 |
| Drip | drip | melancolia | 2 | 2/4 | Garoa: apaga 1 por turno |
| Husk (lacuna) | husk | vazio | 0 | 0/1 | nenhuma |

Por enquanto o retrato é um ponto de interrogação. Ilustrações finais: salvar em `art/cartas/<id>.png`, proporção quase quadrada (232x190); entram no lugar do ponto de interrogação.

## Tutorial
1. O jogador acorda confuso; uma mão misteriosa dá um tapa na mesa: "Ei! Acorda!"
2. Ele escolhe entre "O que aconteceu?" e "Onde eu estou?".
3. "Ah, nossa, você faz muitas perguntas... Antes de eu responder, vamos jogar um jogo."
4. O tabuleiro aparece e a mão libera as ações aos poucos: jogar, encerrar o turno, arquivar um Husk,
   bloquear, evoluir e, por fim, jogar livre.

## Plano
- [x] Duelo contra IA, combate animado
- [x] Mão do adversário com ossos (`art/maos/npc.png`); o jogador não tem mão na tela
- [x] Montes empilhados e tutorial
- [x] Cartas em papel desenhadas por código, inclinação 3D, foil e queima ao arquivar
- [x] Menu de ajustes
- [ ] Ilustrações dos monstros
- [ ] Nova história
- [ ] Mapa da run e recompensas

## Ideias anotadas

Feitas:
- **3. Golpes com peso:** pausa no impacto, tremor (respeita o ajuste), rasgo no papel e carta derrubada queimando em cinzas.
- **4. A mão reage:** comentários quando você perde um monstro, evolui um ou fica com 5 cartas no monte (fora do tutorial).

Para mais tarde:
- **5. Mapa entre combates:** escolher o caminho, com eventos (recuperar uma lembrança, melhorar uma, apagar um Husk). (feito: Combate, Combate difícil, Lembrança e Último rival; sem eventos nem loja)
- **6. Objetos na mesa:** itens com efeito permanente (uma vela extra, um relógio que adia um ataque).
- **7. Rivais com regra própria:** por exemplo, uma gaveta trancada. Ver também o Rival I, fácil demais.
- **8. Fragmentos:** cada lembrança recuperada revela uma frase do passado; o jogador monta a história.
- **9. Ambiente:** luz de lampião com bordas escuras, poeira no ar e som de fundo.
- **10. Arte dos monstros:** trocar os "?" pelas ilustrações.
