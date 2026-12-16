# Mãos 3D

Cada rival pode ter uma mão 3D no lugar da arte 2D. O `HandProfile` do rival ganha o campo `model` (o `.glb`) e o
`joints_3d` (o `juntas.json`); com `model` preenchido, o duelo usa a `HandRig3D` (`scenes/hand/hand_rig_3d.gd`).

## Modelo
- Mão direita, aberta, dedos levemente separados, antebraço inteiro até perto do cotovelo, malha única com textura.
- Fica em `tools/maos/fonte/<nome>3d.fbx` (a pasta tem `.gdignore`, o Godot não importa).

## Passo a passo
1. Rodar o rig, que mede posições iniciais e grava `art/maos/<nome>3d/juntas.json`:
   `blender --background --python tools/maos/rig_mao3d.py -- tools/maos/fonte/<nome>3d.fbx art/maos/<nome>3d/<nome>.glb art/maos/fonte/<nome>3d.blend`
2. Ajustar as juntas arrastando as bolinhas: `Godot --path magnum_opus -s res://tools/maos/editor_mao.gd -- <nome>`.
   S salva, R recalcula os pesos no Blender e recarrega, Tab alterna para o modo teste (teclas 1 a 4: poses).
3. Conferir o ponto ciano ("dorso"): a linha dele para o pulso mostra para onde o dorso olha; se a mão aparecer
   de costas no duelo, passar o ponto para o outro lado da palma.
4. Apontar `model` e `joints_3d` no `.tres` da mão (ver `data/hands/faminto.tres`).

Os ajustes do rig (suavização, eixo do polegar, ângulos de dobra) ficam no começo de `rig_mao3d.py` e `hand_rig_3d.gd`.

## Mão de boneco articulado
Com um arquivo `pecas_de_boneco.txt` (pode ser vazio) ao lado do `.glb`, o rig trata cada dedo como uma fila de peças rígidas
(bolinha do nó, tubo, bolinha, tubo, bolinha, ponta): as três juntas do dedo vão para o centro das bolinhas e cada peça fica
presa inteira ao osso certo, então o dedo só gira em volta delas e nada se deforma. Ver `art/maos/marionetista3d/`.

### Fios
`Godot --path magnum_opus -s res://tools/maos/editor_fios.gd -- marionetista`: clique no modelo onde cada fio se prende (Delete apaga o ponto selecionado, S salva). Grava `fios.json` ao lado das juntas; com `strings = true` no `HandProfile`, o jogo desenha cada fio como um objeto 3D (`scenes/hand/hand_strings_3d.gd`) até fora do quadro.
