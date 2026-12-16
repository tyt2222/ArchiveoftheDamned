# Créditos de áudio

Todos os sons e trilhas abaixo são de domínio público (CC0). Não exigem crédito; ficam listados para referência.
Foram apenas aparados, nivelados e convertidos para .ogg (ver `tools/preparar_audio.py`).
A carta destruída (derrubar) é uma mistura dos sons de golpe, papel rasgando e fogo.

- Cartas (passar, pegar, baixar, comprar, caco, recolher): Kenney, "Casino Audio" — https://opengameart.org/content/54-casino-sound-effects-cards-dice-chips
- Livro e golpe de carimbo (livro_abre, livro_folhas, livro_fecha, livro_pousa, virar, carimbo, balança, recolher): Kenney, "RPG Audio" — https://opengameart.org/content/50-rpg-sound-effects
- Madeira e metal (golpe, tapa, negado, nitida, balanca, mesa): rubberduck, "100 CC0 metal and wood SFX" — https://opengameart.org/content/100-cc0-metal-and-wood-sfx
- Papel (apagar, queimar): Luckius, "Various Paper Sound Effects" — https://opengameart.org/content/various-paper-sound-effects
- Fogo (queimar): AntumDeluge, "Fire Crackling" — https://opengameart.org/node/16327
- Golpes (golpe): qubodup, "Punch" e "Impact" — https://opengameart.org/content/punch e https://opengameart.org/content/impact
- Ataque (ataque): "Swishes Sound Pack" — https://opengameart.org/content/swishes-sound-pack
- Pena escrevendo no livro (pena): marcoman89, "Quill pen writing on hard paper various speed" — https://freesound.org/people/marcoman89/sounds/194905/
- Vitória (vitoria): feito para o jogo com `tools/gerar_som_vitoria.py`
- Trilha calma (musica_calma.ogg): CleytonKauffman, "Ambient Horror Track 01" — https://opengameart.org/content/ambient-horror-track-01
- Trilha da batalha (musica_batalha.ogg): TinyWorlds, "Horror Loop" — https://opengameart.org/content/horror-loop

- Gotas na água (pingo): rubberduck, "40 CC0 water / splash / slime SFX" — https://opengameart.org/content/40-cc0-water-splash-slime-sfx
- Jardim (jardim, ambiente_jardim): "Birds and Wind - Ambient" — https://opengameart.org/content/birds-and-wind-ambient-birds-wind-and-synth
- Carta curada pelo Jardim (florescer): o mesmo som de nitida.
- Porão, som de fundo (ambiente_porao): JaggedStone, "Loopable Dungeon Ambience" — https://opengameart.org/content/loopable-dungeon-ambience
- Porão entrando e golpe abafado (porao, abrigo): os sons de tapa e golpe, mais graves e com eco.

Os sons de água e fogo (agua, fogo, labareda, ambiente_agua, ambiente_fogo) foram gerados para o jogo por `tools/gerar_sons_terrenos.py`.

`derrota` continua gerados por código (ver `scripts/audio/sfx.gd`).

Os efeitos com pico acima de -1 dBFS (golpes, ataques, tiros, carimbos e outros) passaram por um limitador e ganharam entrada e saída suaves de poucos milissegundos, para não estourarem nem estalarem ao tocar juntos.
- Trilhas do menu, do tutorial e dos outros rivais (musica_menu, musica_quill, musica_estranho, musica_menino, musica_gatuno, musica_faminto, musica_desenterrado, musica_nobre, musica_marionetista e as camadas `_tensao`): compostas para o jogo com `tools/gerar_musicas.py`, tocadas com notas gravadas destas bibliotecas, todas CC0:
  - Versilian Community Sample Library (VCSL): cravo, harpa, marimba, glockenspiel, sinos tubulares, bumbo, tambor, prato e blocos de madeira — https://github.com/sgossner/VCSL
  - Versilian Studios, "VS Chamber Orchestra: Community Edition" (VSCO 2 CE): piano, violino, violinos, violas, violoncelos, contrabaixo, flauta, clarinete, fagote, trompa, trombone e tuba — https://github.com/sgossner/VSCO-2-CE
