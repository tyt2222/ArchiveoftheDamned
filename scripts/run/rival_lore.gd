class_name RivalLore
extends RefCounted

# A página de cada rival no livro. Quem escreve o livro é o Quill: o "como vencer" é sempre verdade, e quem eles são, não.
# Alguém rabisca a margem com outra letra, e o que um rival conta no duelo também fica anotado com ela.
# Ver docs/LORE.md. O nível é o mais alto que o jogador já abriu.
const ORDER := ["generico", "gatuno", "desenterrado", "faminto", "marionetista", "menino", "nobre"]
const PAGES := {
	"generico": {
		"name": "Os Estranhos",
		"who": "Gente que se esqueceu de si. São muitos e nenhum diz o próprio nome. Vença-os, e eles voltam a ser alguém.",
		"how": "Eles não têm regra própria. Esqueça a mão e olhe só para as cartas.",
		"scribble": [1, "não pergunta o nome. dói neles"],
	},
	"gatuno": {
		"name": "O Gatuno",
		"who": "Roubou tanto que um dia levaram o nome dele. Não acredite em nada do que ele disser.",
		"how": "Quando a mão dele vier buscar uma carta da mesa, dê um tapa: clique nela. O que ele derruba vai para o monte dele.",
		"scribble": [3, "ele me avisou"],
		"tells": [[2, "Ele te deu o livro, não deu? Ele sempre dá."], [3, "Eu já fui aplaudido, sabia? Uma vez."]],
		"answer": "Mente.",
	},
	"desenterrado": {
		"name": "O Desenterrado",
		"who": "Foi enterrado por engano, e ninguém voltou para buscar. Só quer descansar. Deixe-o descansar.",
		"how": "A Gaveta III fica trancada para os dois, e ele quase não sai da defesa. Com três dedos, ela se abre só para ele.",
		"scribble": [4, "não foi engano. ele pediu"],
		"tells": [[4, "...fui eu... que cavei."]],
	},
	"faminto": {
		"name": "O Faminto",
		"who": "Perdeu as próprias lembranças e agora come as dos outros. Vença-o, ou ele come as suas.",
		"how": "Ele ataca a sua mão sempre que pode. Com três dedos, cada carta sua que ele destrói o cura: não deixe nenhuma fraca na frente dele.",
		"scribble": [5, "ele come para que nada saia daqui"],
		"tells": [[5, "Alguém me chamava para jantar. Quem me chamava?"]],
	},
	"marionetista": {
		"name": "O Marionetista",
		"who": "Um artista vaidoso. Puxa os fios de todo mundo e depois pergunta quem foi.",
		"how": "O fio só desce em carta aberta, e sempre na de maior ataque. Deixe a sua melhor de costas até a hora de usá-la.",
		"scribble": [6, "olha até onde vão os fios"],
		"tells": [[6, "Senhoras e senhores... não. Não batam palmas."]],
	},
	"menino": {
		"name": "O Menino",
		"who": "Criança perdida. Não sabe onde está. Vença-o, e ele descansa.",
		"how": "Ele joga por impulso e nunca esconde uma carta. Com três dedos vem a birra, que fere uma carta sua por turno: acabe logo.",
		"scribble": [2, "não é verdade. ele está esperando"],
		"tells": [[7, "Eu estava esperando alguém. Era alto assim, igual você."]],
	},
	"nobre": {
		"name": "A Nobre",
		"who": "Juntou tudo o que era dos outros e trancou. É por causa dela que ninguém sai daqui.",
		"how": "Na sala dela, uma carta sua vira ouro de tempos em tempos. Só cabe uma estátua por vez: enquanto ela estiver na mesa, as outras estão a salvo.",
		"scribble": [7, "ainda bem"],
		"tells": [[8, "Fui eu que raspei o seu nome. Você me pediu."]],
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
