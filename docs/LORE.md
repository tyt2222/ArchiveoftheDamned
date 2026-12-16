# Lore — The Archive (rascunho)

## O lugar
O Arquivo fica embaixo do mundo, numa mesa sem fim. Tudo o que alguém esquece vem parar aqui.
A lembrança não morre: apodrece, ganha dentes e vira monstro. Cada carta é uma lembrança largada.

## A Mão
Ninguém sabe o nome dela. Joga com todos que chegam e limpa a mesa quando o jogo acaba.
Fala como quem já viu tudo e nunca responde de verdade.
Segredo (a revelar aos poucos): a Mão foi a primeira Guia. Guiou tantos que esqueceu o próprio rosto,
depois o corpo. Sobrou o gesto de jogar.

## O Guia (o jogador)
Acorda sem nome. Só quem já perdeu tudo anda entre os esquecidos sem se perder, por isso a Mão o escolhe.
O trabalho: ir buscar os esquecidos que chegam perdidos e trazê-los de volta antes que virem só mais um monstro.
- A mão do Guia é a vida dele: cada dedo que se fecha é um pouco do que ele ainda segura. Fechada, não sobra nada para lembrar.
- Husk é um buraco onde havia uma lembrança. O último buraco engole o Guia.
- Vencer um rival devolve a ele uma lembrança, e o Guia fica com um pedaço dela.

## Os rivais
Cada rival é alguém que chegou, se perdeu e passou a se defender do único jeito que sobrou: o jogo.
O Menino, o Gatuno, o Faminto e o Desenterrado aparecem pelo caminho. A Nobre, no fim do mapa, é a mais funda.

## Perguntas em aberto (para decidir)
- Quem é a Nobre, a última rival? Pista já dada: "Quem sabe é você mesmo."
- O Guia aceita virar a próxima Mão no final, ou recusa?
- As lembranças que o Guia recupera são dele ou dos rivais? (cada carta nova poderia mostrar uma cena)
- O que acontece com quem vence todos: sai do Arquivo, ou fica guiando?

## Tom
Sombrio e silencioso. Pouca explicação, frases curtas, nada de heroísmo.
Perder é esquecer, e esquecer dói mais do que morrer.

## Quill e o bilhete
O nome da Mão é **Quill** (pena de escrever), revelado no fim do tutorial. Ele entrega ao Guia um bilhete dobrado, lacrado com cera e com o nome "Quill":
"Se ela ainda estiver com você no fim, vamos nos encontrar."
- O bilhete fica solto na mesa (e as velas também): o jogador pode arrastá-las.
- Quando a mão do Guia se fecha, o bilhete vai ao meio da tela e rasga, e dois dedos se abrem de novo. Só acontece uma vez. O jogo nunca explica isso: o jogador descobre.
- Rasgada, ela não volta nunca (`RunState.quill_torn`). Finais futuros devem checar esse marcador:
  quem rasgou o bilhete perde a chance de reencontrar o Quill.
- Pular o tutorial vai direto à despedida: o bilhete é entregue do mesmo jeito.
