# Mãos 3D

Cada rival pode ter uma mão 3D no lugar da arte 2D. O `HandProfile` do rival ganha o campo `model` (o `.glb`) e o
`joints_3d` (o `juntas.json`); com `model` preenchido, o duelo usa a `HandRig3D` (`scenes/hand/hand_rig_3d.gd`).

## Modelo
- Mão direita, aberta, dedos levemente separados, antebraço inteiro até perto do cotovelo, malha única com textura.
- Fica em `tools/maos/fonte/<nome>3d.fbx` (a pasta tem `.gdignore`, o Godot não importa).

## Passo a passo
1. Rodar o rig, que mede posições iniciais e grava `art/maos/<nome>3d/juntas.json`:
   `blender --background --python tools/maos/rig_faminto3d.py -- tools/maos/fonte/<nome>3d.fbx art/maos/<nome>3d/<nome>.glb art/maos/fonte/<nome>3d.blend`
2. Ajustar as juntas arrastando as bolinhas: `Godot --path magnum_opus -s res://tools/maos/editor_mao.gd -- <nome>`.
   S salva, R recalcula os pesos no Blender e recarrega, Tab alterna para o modo teste (teclas 1 a 4: poses).
3. Conferir o ponto ciano ("dorso"): a linha dele para o pulso mostra para onde o dorso olha; se a mão aparecer
   de costas no duelo, passar o ponto para o outro lado da palma.
4. Apontar `model` e `joints_3d` no `.tres` da mão (ver `data/hands/faminto.tres`).

Os ajustes do rig (suavização, eixo do polegar, ângulos de dobra) ficam no começo de `rig_faminto3d.py` e `hand_rig_3d.gd`.
