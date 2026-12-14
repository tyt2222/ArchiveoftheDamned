extends SceneTree

# Gera uma folha com as cartas propostas (poderes ainda não implementados), para aprovação.
# Uso (com janela, não headless): godot --path . -s res://tools/teste/previa_cartas_novas.gd -- <arquivo.png> [números das cartas propostas, ex. 1,3,13] [ids de cartas reais, ex. dusk,husk]
# O texto de cada poder é só descrição: a carta de verdade ganha o efeito depois de aprovada.

class Preview extends Effect:
	var text := ""

	func describe() -> String:
		return text


# [tipo, id, título, emoção, custo, ataque, vida, texto]; tipo: c criatura, m magia, a armadilha
const CARDS := [
	["c", "cinzeiro", "Cinzeiro", &"luto", 1, 1, 3, "Rancor: ao cair, 1 de dano em quem a derrubou"],
	["c", "hera", "Hera", &"alivio", 1, 1, 2, "Raiz: +1 de vida a cada turno seu (até 5)"],
	["c", "voraz", "Voraz", &"furia", 2, 2, 3, "Fome: +1 de ataque ao derrubar uma carta"],
	["c", "espelho", "Espelho", &"vergonha", 2, 0, 4, "Reflexo: entra com o ataque do rival mais forte"],
	["c", "mensageira", "Mensageira", &"curiosidade", 1, 1, 2, "Aviso: ao entrar, revela uma carta virada do rival"],
	["c", "ladra", "Ladra de Foco", &"inveja", 1, 1, 1, "Furto: ao entrar aberta, o rival perde 1 de foco"],
	["c", "fenix", "Fênix de Papel", &"saudade", 2, 2, 2, "Cinzas: ao cair, volta ao monte (1 vez)"],
	["c", "sombra", "Sombra Dupla", &"medo", 2, 2, 2, "Esquiva: o primeiro golpe que sofrer falha"],
	["c", "pavio", "Pavio Curto", &"raiva", 1, 3, 1, "Estouro: ao cair, 1 de dano nas cartas do rival"],
	["c", "guardiao", "Guardião", &"apego", 2, 1, 5, "Zelo: o seu monte sofre 1 de dano a menos"],
	["c", "marionete", "Marionete", &"desespero", 2, 3, 3, "Fardo: não ataca no turno seguinte a um ataque"],
	["c", "sonolenta", "Sonolenta", &"tedio", 2, 2, 3, "Sono: a carta da frente do rival não ataca no próximo turno"],
	["m", "lembranca", "Lembrança Súbita", &"vazio", 1, 0, 0, "Súbita: compre 1 carta e recupere 1 de foco"],
	["m", "calmaria", "Calmaria", &"vazio", 2, 0, 0, "Calmaria: as cartas do rival passam para defesa"],
	["m", "remendo", "Remendo", &"vazio", 1, 0, 0, "Remendo: cura 2 em todas as suas cartas"],
	["m", "esquecimento", "Esquecimento", &"vazio", 2, 0, 0, "Apagão: o rival perde 3 cartas do monte"],
	["m", "troca", "Troca Justa", &"vazio", 1, 0, 0, "Troca: descarte 2 cartas da mão e compre 2"],
	["m", "trovao", "Trovão", &"vazio", 2, 0, 0, "Trovão: 1 de dano em todas as cartas do rival"],
	["m", "reforco", "Reforço", &"vazio", 1, 0, 0, "Reforço: suas cartas ganham +1 de ataque neste turno"],
	["a", "espelho_partido", "Espelho Partido", &"vazio", 1, 0, 0, "Reflexo: o atacante leva o dano que causaria"],
	["a", "alcapao", "Alçapão", &"vazio", 1, 0, 0, "Alçapão: o atacante vai para o fundo do monte"],
	["a", "rede", "Rede", &"vazio", 2, 0, 0, "Rede: o atacante fica preso por 2 turnos"],
	["a", "divida", "Dívida", &"vazio", 1, 0, 0, "Dívida: o ataque falha e o rival perde 2 do monte"],
	["a", "eco_surdo", "Eco Surdo", &"vazio", 1, 0, 0, "Eco: o ataque falha e você compra 1 carta"],
]
const COLUMNS := 8
const GAP := 24.0
const LABEL := 40.0


func _init() -> void:
	await process_frame
	var out := "previa_cartas.png"
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		out = args[0]
	var shown: Array = [] # [CardData, legenda]
	var picks: Array = []
	if args.size() > 1 and not args[1].is_empty():
		for number in args[1].split(","):
			picks.append(int(number) - 1)
	else:
		picks = range(CARDS.size())
	for index: int in picks:
		var info: Array = CARDS[index]
		var data := CardData.new()
		data.id = StringName(info[1])
		data.title = info[2]
		data.emotion = info[3]
		data.cost = info[4]
		data.atk = info[5]
		data.hp = info[6]
		data.is_spell = info[0] == "m"
		data.is_trap = info[0] == "a"
		var effect := Preview.new()
		effect.text = info[7]
		data.effects = [effect]
		shown.append([data, "%02d · %s" % [index + 1, info[2]]])
	if args.size() > 2:
		for card_id in args[2].split(","):
			var real: CardData = load("res://data/cards/%s.tres" % card_id)
			shown.append([real, real.title])
	var columns := mini(COLUMNS, shown.size())
	var rows := ceili(shown.size() / float(columns))
	var size := Vector2(GAP + columns * (CardFace.SIZE.x + GAP), GAP + rows * (CardFace.SIZE.y + LABEL + GAP))
	var view := SubViewport.new()
	view.size = Vector2i(size)
	view.transparent_bg = false
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var back := ColorRect.new()
	back.color = Color("231a13")
	back.size = size
	view.add_child(back)
	for i in shown.size():
		var data: CardData = shown[i][0]
		var face := CardFace.new()
		face.card = data
		face.hp = data.hp
		var at := Vector2(GAP + (i % columns) * (CardFace.SIZE.x + GAP), GAP + (i / columns) * (CardFace.SIZE.y + LABEL + GAP))
		face.position = at
		view.add_child(face)
		var label := Label.new()
		label.text = shown[i][1]
		label.position = at + Vector2(0, CardFace.SIZE.y + 6)
		label.size.x = CardFace.SIZE.x
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", 24)
		view.add_child(label)
	for i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	view.get_texture().get_image().save_png(out)
	print("SALVO ", out, " ", size)
	quit()
