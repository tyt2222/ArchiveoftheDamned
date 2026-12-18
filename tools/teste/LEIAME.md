# Lançadores de teste manual

Scripts para ver uma coisa específica no jogo sem passar pelo mapa. Rodam com `-s`, na pasta do projeto:

```
godot --path . -s res://tools/teste/abrir_duelo_generico.gd
```

| Script | O que faz |
|---|---|
| `abrir_duelo_generico.gd` | Abre um duelo contra "Um Estranho", com a mão forçada (tom de pele e anéis). Usa um save à parte (`user://teste_generico3d.save`) |
| `folha_tons.gd` | Desenha a mão genérica em cada um dos tons de pele e grava `tom_N.png` na pasta de dados do usuário (`user://`) |
| `mao_com_aneis.gd` | Desenha a mão genérica com dois anéis e grava `mao_com_aneis.png` em `user://` |
| `reliquias.gd` | Testa as relíquias: 1 duelo em que o rival entrega uma, 2 baú, 3 mapa; R sorteia outras, N tira todas, D e S tiram dedos, F5 recomeça |
| `livro.gd` | Abre o menu com o livro aberto e quase tudo descoberto, em arquivos à parte; F5 recomeça |
| `historia.gd` | Duelo contra um rival especial quase ferido (teclas 1 a 7): um golpe e ele conta o que sabe; a mesma tecla de novo traz a fala seguinte. L abre o menu, para ler o livro; N, o menu de quem nunca jogou; V, a volta do tutorial; F5 recomeça. Com `-- novo`, começa pelo N; com `-- tudo`, pelo menu com todas as falas no livro |
| `ouro_cansaco.gd` | 1: duelo contra a Nobre com uma carta sua já de ouro; Encerrar turno faz a sala dourar outra e quebrar a antiga. 2: duelo no turno 15; Encerrar turno mostra o cansaço e o aviso dele. F5 recomeça |
| `loja.gd` | Abre o menu com 300 cinzas e os 8 níveis abertos, em arquivos à parte; F5 recomeça. Com `-- foto`, grava as telas em `user://` e fecha |
