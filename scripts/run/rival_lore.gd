class_name RivalLore
extends RefCounted

# A página de cada rival no livro. Quem escreve o livro é o Quill, e quem ele diz que eles são nem sempre é verdade.
# O jogador rabisca a margem e anota o que cada rival conta no duelo: as anotações são de agora; os rabiscos, das outras tentativas.
# Ver docs/LORE.md. O nível é o mais alto que o jogador já abriu. Até o 3 nada acusa o Quill: a desconfiança começa no 4,
# quando ele deixa de dar o bilhete.
const ORDER := ["generico", "gatuno", "desenterrado", "faminto", "marionetista", "menino", "nobre"]
# tells: [nível, o que ele conta num duelo, e às vezes o que o Quill responde no livro].
const PAGES := {
	"generico": {
		"name": "Os Estranhos",
		"who": "Gente que esqueceu quem é. São muitos, e nenhum sabe o próprio nome. Vença-os, e eles voltam a ser alguém.",
		"scribble": [4, "não pergunte o nome deles. dói"],
		"tells": [
			[1, "Eu era padeiro. Antes de vir para cá."],
			[2, "Descemos todos na mesma noite."],
			[4, "A ordem era não deixar ninguém passar."],
			[5, "Só um guarda pode sentar a esta mesa."],
			[6, "Apagaram o meu nome. Eu deixei."],
		],
	},
	"gatuno": {
		"name": "O Gatuno",
		"who": "Roubou tanto que acabou perdendo o próprio nome. Não acredite em nada do que ele disser.",
		"scribble": [6, "ele me avisou"],
		"tells": [
			[1, "Eu já fui aplaudido, sabia? Uma vez."],
			[3, "Roubei as lembranças da cidade. A pedido dela."],
			[5, "Ele te deu o livro, não deu? Ele sempre dá.", "Mente."],
			[7, "Roubo as suas cartas para você não chegar ao fim."],
		],
	},
	"desenterrado": {
		"name": "O Desenterrado",
		"who": "Foi enterrado por engano, e ninguém voltou para buscar. Só quer descansar. Deixe-o descansar.",
		"scribble": [6, "não foi engano. ele pediu"],
		"tells": [
			[2, "...pediram uma cova... bem funda."],
			[3, "...fui eu... que cavei este lugar."],
			[4, "...não tem mais bilhete... você já gastou todos."],
			[5, "...não era uma cova... era um esconderijo."],
			[7, "...são oito gavetas... a sua está aberta."],
		],
	},
	"faminto": {
		"name": "O Faminto",
		"who": "Perdeu as próprias lembranças e agora come as dos outros. Vença-o, ou ele come as suas.",
		"scribble": [7, "ele come para nada escapar daqui"],
		"tells": [
			[1, "Eu tinha um restaurante. Vinha a cidade toda."],
			[2, "Alguém me chamava para jantar. Quem era?"],
			[4, "Me davam lembranças para comer. Eu comia todas."],
			[7, "Se eu parar de comer, ele escapa."],
		],
	},
	"marionetista": {
		"name": "O Marionetista",
		"who": "Um artista vaidoso. Puxa os fios de todo mundo e depois pergunta quem foi.",
		"scribble": [6, "siga os fios. quem está puxando?"],
		"tells": [
			[1, "Eu tinha um teatrinho na praça."],
			[3, "Não batam palmas. Foi tudo culpa minha."],
			[4, "Achei no baú um boneco que eu não fiz."],
			[5, "Logo a cidade toda sabia o nome do boneco."],
			[6, "Esses fios não são meus.", "São, sim."],
		],
	},
	"menino": {
		"name": "O Menino",
		"who": "Criança perdida. Não sabe onde está. Vença-o, e ele descansa.",
		"scribble": [4, "não é verdade. ele está esperando"],
		"tells": [
			[1, "Eu desci sozinho. Ninguém me chamou."],
			[3, "A dona da cidade disse para eu esperar aqui."],
			[4, "Essa cadeira estava vazia. Aí eu sentei."],
			[5, "A gente já jogou isso. Você não lembra?"],
			[7, "Eu estava esperando alguém. Era alto assim, igual você."],
		],
	},
	"nobre": {
		"name": "A Nobre",
		"who": "Juntou tudo o que era dos outros e trancou. É por causa dela que ninguém sai daqui.",
		"scribble": [7, "ainda bem que ninguém sai"],
		"tells": [
			[1, "A cidade lá em cima era minha."],
			[3, "Fui eu que escolhi os guardas."],
			[5, "Combinamos esquecer ele. Era o único jeito."],
			[6, "Alguém precisava se lembrar dele. Fui eu."],
			[7, "Você também era guarda. Ao meu lado."],
			[8, "Eu apaguei o seu nome. Você me pediu.", "Não importa mais."],
		],
	},
}


static func id_of(enemy: EnemyData) -> String:
	return enemy.resource_path.get_file().get_basename()


# O que está rabiscado na margem, ou "" se ainda não há nada.
static func scribble(id: String) -> String:
	var note: Array = PAGES[id]["scribble"]
	return note[1] if AshBank.top_level() >= note[0] else ""


# O que este rival já contou em algum duelo.
static func heard(id: String) -> Array:
	return (PAGES[id].get("tells", []) as Array).map(func(tell: Array) -> String: return tell[1]).filter(Collection.has_heard)


# O que o Quill responde no livro a uma dessas falas, ou "".
static func answer(id: String, line: String) -> String:
	for tell: Array in PAGES[id]["tells"]:
		if tell[1] == line and tell.size() > 2:
			return tell[2]
	return ""


# A próxima coisa que ele tem para contar, ou "".
static func next_tell(id: String) -> String:
	for tell: Array in PAGES.get(id, {}).get("tells", []):
		if AshBank.top_level() >= tell[0] and not Collection.has_heard(tell[1]):
			return tell[1]
	return ""


# Há algo escrito na página dele que o jogador ainda não leu?
static func has_news(id: String) -> bool:
	return Collection.has_rival(id) and _written(id) > Collection.read_of(id)


# A primeira folha do livro, em que o Quill explica como ele funciona, já foi vista?
static func met_book() -> bool:
	return Collection.read_of("livro") > 0


# Há alguma coisa para ler no livro?
static func anything_new() -> bool:
	return not met_book() or news() != ""


# O primeiro rival com novidade, ou "".
static func news() -> String:
	for id: String in ORDER:
		if has_news(id):
			return id
	return ""


static func mark_read(id: String) -> void:
	if has_news(id):
		Collection.read(id, _written(id))


static func _written(id: String) -> int:
	return heard(id).size() + (1 if scribble(id) != "" else 0)
