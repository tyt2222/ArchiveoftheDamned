class_name BookPages
extends Control

# O que está escrito no livro aberto. A página da esquerda é para escolher e a da direita, para ler sobre o escolhido.
# O livro em si (o modelo, abrir, fechar, virar a folha) é do CardBook.
enum Tab { CARDS, RELICS, EFFECTS, RIVALS, INTRO }

const LEFT := Rect2(150, 66, 460, 580) # a área de escrita de cada página
const RIGHT := Rect2(678, 66, 452, 580)
const HEAD := 24.0 # a linha do alto da esquerda, com quanto já se descobriu
const COLUMNS := [4, 4, 1, 4, 1]
const ROWS := [3, 5, 12, 2, 1]
const CELLS := [Vector2(115, 164), Vector2(115, 101), Vector2(460, 41), Vector2(115, 248), Vector2.ZERO]
const CARD_SCALE := 0.345
const BIG_CARD := 0.74
const EXAMPLE := 0.27
const PIECE := 92.0
const BIG_PIECE := 250.0
const PORTRAIT := Vector2(348, 534) # a foto da mão de cada rival (tools/livro/retratos.gd)
const PEN := Color("1d4a9e") # o azul do que o jogador anota
const OLD_PEN := Color("3a66ad", 0.68) # a mesma tinta, velha: o que já estava escrito quando ele chegou
const LETTERS := 18.0 # quantas ele escreve por segundo
const SAMPLE := "assim, com a sua letra"
const NOTES := 374.0 # onde começam as linhas das anotações, na página de um rival
const NOTE_STEP := 33.0
const NOTE_ROWS := 7
const HIDDEN := &"gamemaster" # carta de teste

var tab := Tab.CARDS
var page := 0
var selected := 0 # posição na lista inteira da aba
var _sfx: Sfx
var _faces := CardFaces.new()
var _lists: Array = [[], [], [], [], [{"known": true, "name": ""}]] # por aba: [{"known": ..., ...}]
var _found := [0, 0, 0, 0, 0]
var _ink := Control.new() # os textos
var _items := Control.new() # as cartas e peças da esquerda
var _detail := Control.new() # a carta ou a peça da direita
var _views: Array = []
var _hovered := -1
var _layers := 1
var _pen := AudioStreamPlayer.new() # a pena no papel
var _writing := "" # a frase que está se escrevendo agora
var _letters := 0.0 # quantas letras dela já saíram
var _ahead: Array = [] # cartas conhecidas cujas faces ainda vão ser desenhadas, uma por quadro


func _init(sfx: Sfx) -> void:
	_sfx = sfx
	size = Vector2(1280, 720)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for part: Control in [_ink, _items, _detail]:
		part.size = size
		part.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(part)
	_ink.draw.connect(_draw_ink)
	add_child(_faces)
	_pen.bus = &"Efeitos"
	_pen.volume_db = -9.0
	add_child(_pen)
	_gather()


func _process(delta: float) -> void:
	if _writing != "":
		var before := _letters
		_letters += delta * LETTERS / maxf(Engine.time_scale, 0.01)
		if before < 0.0 and _letters >= 0.0:
			_pen.stream = load("res://audio/pena_%d.ogg" % randi_range(1, 4))
			_pen.play()
		if _letters >= Idioma.t(_writing).length():
			_pen.stop()
		if _letters > Idioma.t(_writing).length() + LETTERS * 0.8: # uma pausa, e vem a próxima
			_write_next()
		_ink.queue_redraw()
	if is_visible_in_tree() and not _ahead.is_empty():
		_faces.texture(_ahead.pop_front())


# ---- o conteúdo ----


func _gather() -> void:
	if RunState.has_run(): # quem já tem uma run salva não começa com o livro em branco
		for card in RunState.deck:
			Collection.see(card.id)
		for id: StringName in RunState.relics:
			Collection.see_relic(id)
	var cards := Collection.all_cards()
	var grown := {} # as formas evoluídas aparecem na página da própria carta, não como outra carta
	for card: CardData in cards:
		if card.evolves_to != null:
			grown[card.evolves_to.id] = true
	var effects := {}
	for card: CardData in cards:
		if grown.has(card.id) or card.id == HIDDEN:
			continue
		var known := Collection.has(card.id)
		_lists[Tab.CARDS].append({"card": card, "known": known, "name": Idioma.t(card.title)})
		for effect: Effect in card.effects:
			var key: String = effect.get_script().resource_path
			if not effects.has(key):
				var words: PackedStringArray = effect.explain().split(": ", true, 1)
				var about := words[words.size() - 1]
				effects[key] = {"known": false, "name": words[0], "text": about.substr(0, 1).to_upper() + about.substr(1), "cards": []}
				_lists[Tab.EFFECTS].append(effects[key])
			if known:
				effects[key]["known"] = true
				effects[key]["cards"].append(card)
	for id: StringName in Relics.ALL:
		_lists[Tab.RELICS].append({"id": id, "known": Collection.has_relic(id), "name": Idioma.t(Relics.title(id))})
	for id: String in RivalLore.ORDER:
		_lists[Tab.RIVALS].append({"id": id, "known": Collection.has_rival(id), "name": Idioma.t(RivalLore.PAGES[id]["name"])})
	# Primeiro o que já se descobriu, em ordem alfabética; o resto fica junto no fim. Nas cartas, criaturas antes das especiais.
	for i in _lists.size():
		(_lists[i] as Array).sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			if i == Tab.RIVALS: # estes ficam sempre na mesma ordem
				return RivalLore.ORDER.find(a["id"]) < RivalLore.ORDER.find(b["id"])
			if a["known"] != b["known"]:
				return a["known"]
			if i == Tab.CARDS and a["known"] and a["card"].is_special() != b["card"].is_special():
				return b["card"].is_special()
			if i == Tab.RELICS and Relics.tier(a["id"]) != Relics.tier(b["id"]):
				return Relics.tier(a["id"]) < Relics.tier(b["id"])
			return String(a["name"]).naturalnocasecmp_to(b["name"]) < 0)
		if i == Tab.CARDS:
			for entry: Dictionary in _lists[i]:
				if entry["known"]:
					_ahead.append(entry["card"])
		_found[i] = (_lists[i] as Array).filter(func(entry: Dictionary) -> bool: return entry["known"]).size()


func _per_page() -> int:
	return COLUMNS[tab] * ROWS[tab]


# Quantas folhas tem a parte aberta, ou outra.
func pages(of := -1) -> int:
	var which: int = tab if of < 0 else of
	return maxi(ceili((_lists[which] as Array).size() / float(COLUMNS[which] * ROWS[which])), 1)


# A página do rival que está aberta foi lida; ou a que explica o livro.
func mark_read() -> void:
	if tab == Tab.INTRO:
		Collection.read("livro", 1)
		_write_next()
	if tab == Tab.RIVALS:
		RivalLore.mark_read(RivalLore.ORDER[selected])
		_write_next()
		_ink.queue_redraw()


# O que o jogador anotou se escreve na frente dele, uma vez só. O que já estava na margem nunca se escreve: está lá.
func _write_next() -> void:
	_writing = ""
	var lines: Array = [SAMPLE] if tab == Tab.INTRO else RivalLore.heard(RivalLore.ORDER[selected])
	for line: String in lines:
		if not Collection.has_ink(line):
			Collection.ink(line)
			_writing = line
			_letters = -LETTERS * 0.5
			return


# O item escolhido, contado a partir do começo da folha.
func selected_here() -> int:
	return selected - page * _per_page()


# Abre numa aba e numa folha. `at`: o item da folha que já vem escolhido (-1 = o último).
func turn_to(new_tab: int, new_page: int, at := 0) -> void:
	tab = new_tab as Tab
	page = new_page
	var first := page * _per_page()
	var last := mini(first + _per_page(), (_lists[tab] as Array).size()) - 1
	selected = last if at < 0 else mini(first + at, last)
	_fill()


func _cell(slot: int) -> Rect2:
	var step: Vector2 = CELLS[tab]
	var columns: int = COLUMNS[tab]
	return Rect2(LEFT.position + Vector2((slot % columns) * step.x, HEAD + 14 + (slot / columns) * step.y), step)


func _fill() -> void:
	_clear(_items)
	_views.clear()
	_hovered = -1
	var first := page * _per_page()
	for slot in mini(_per_page(), (_lists[tab] as Array).size() - first):
		var entry: Dictionary = _lists[tab][first + slot]
		var view: Control = null
		match tab:
			Tab.CARDS:
				view = _card_view(entry["card"], entry["known"], CARD_SCALE, _cell(slot).get_center())
			Tab.RELICS:
				view = _picture(entry["id"], entry["known"], _cell(slot).get_center())
			Tab.RIVALS:
				view = _portrait(entry, Vector2(112, 172), _cell(slot).get_center() - Vector2(0, 18))
		if view != null:
			_items.add_child(view)
		_views.append(view)
	_show_detail()


func _show_detail() -> void:
	_writing = ""
	_pen.stop()
	_clear(_detail)
	var entry: Dictionary = _lists[tab][selected]
	match tab:
		Tab.CARDS:
			_detail.add_child(_card_view(entry["card"], entry["known"], BIG_CARD, RIGHT.position + Vector2(122, 240)))
		Tab.RELICS:
			var center := Vector2(RIGHT.get_center().x, RIGHT.position.y + 100 + BIG_PIECE / 2)
			if entry["known"]:
				var piece := RelicView.new(entry["id"], BIG_PIECE, true)
				piece.position = center - piece.size / 2
				_detail.add_child(piece)
			else:
				var shape := _picture(entry["id"], false, center)
				shape.scale = Vector2.ONE * BIG_PIECE / PIECE * 0.8
				_detail.add_child(shape)
		Tab.RIVALS:
			var hand := _portrait(entry, PORTRAIT * 0.46, RIGHT.position + Vector2(RIGHT.size.x - 78, 196))
			hand.rotation = 0.05
			_detail.add_child(hand)
		Tab.EFFECTS:
			var cards: Array = entry["cards"]
			for i in mini(cards.size(), 8):
				_detail.add_child(_card_view(cards[i], true, EXAMPLE, RIGHT.position + Vector2(56 + (i % 4) * 110, 330 + (i / 4) * 142)))
	apply_layers(_layers)
	_ink.queue_redraw()


func _clear(holder: Control) -> void:
	for child in holder.get_children():
		holder.remove_child(child)
		child.queue_free()


func _card_view(card: CardData, known: bool, grown: float, center: Vector2) -> CardSprite:
	var view := CardSprite.new(_faces.texture(card if known else null))
	view.scale = Vector2.ONE * grown
	view.position = center - CardFace.SIZE / 2
	view.set_meta("scale", grown)
	if not known:
		view.modulate = Color(0.42, 0.36, 0.3)
	elif card.id == &"tesouro":
		view.set_gold(1.0)
	return view


# A foto da peça; a que ainda não apareceu é só o vulto.
func _picture(id: StringName, known: bool, center: Vector2) -> TextureRect:
	var view := TextureRect.new()
	view.texture = load("res://art/acessorios/icones/%s.png" % id)
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.size = Vector2.ONE * PIECE
	view.pivot_offset = view.size / 2
	view.position = center - view.size / 2
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.set_meta("scale", 1.0)
	if not known:
		view.self_modulate = Color(0.0, 0.0, 0.0, 0.3)
	return view


# A mão do rival; a de quem ainda não se conhece é só o vulto.
func _portrait(entry: Dictionary, wide: Vector2, center: Vector2) -> TextureRect:
	var view := TextureRect.new()
	view.texture = load("res://art/livro/rivais/%s.png" % entry["id"])
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.size = wide
	view.pivot_offset = wide / 2
	view.position = center - wide / 2
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.set_meta("scale", 1.0)
	if not entry["known"]:
		view.self_modulate = Color(0.0, 0.0, 0.0, 0.35)
	return view


# Em que camadas o conteúdo aparece: a da tela, a do espelho, ou as duas.
func apply_layers(layers: int) -> void:
	_layers = layers
	_mark(self, layers)


func _mark(node: Node, layers: int) -> void:
	if node is SubViewport or node is CardFaces:
		return
	if node is CanvasItem:
		(node as CanvasItem).visibility_layer = layers
	for child in node.get_children(true):
		_mark(child, layers)


# ---- escolher ----


func hover(at: Vector2) -> void:
	var over := _slot_at(at)
	if over == _hovered:
		return
	_grow(_hovered, 1.0)
	_hovered = over
	_grow(_hovered, 1.08)
	if over >= 0:
		_sfx.play(&"passar", 0.15)
	_ink.queue_redraw()


func click(at: Vector2) -> void:
	var slot := _slot_at(at)
	if slot >= 0:
		_choose(page * _per_page() + slot)


func _slot_at(at: Vector2) -> int:
	for slot in _views.size():
		if _cell(slot).has_point(at):
			return slot
	return -1


func _grow(slot: int, amount: float) -> void:
	if slot < 0 or slot >= _views.size() or _views[slot] == null:
		return
	var view: Control = _views[slot]
	view.create_tween().tween_property(view, "scale", Vector2.ONE * float(view.get_meta("scale")) * amount, 0.1)


func _choose(index: int) -> void:
	if index == selected:
		return
	selected = index
	_sfx.play(&"pegar", 0.12)
	_show_detail()
	mark_read()


# As setas andam pelos itens da folha. Devolve -1 ou 1 quando a seta sai da folha pela esquerda ou pela direita.
func step(by: Vector2i) -> int:
	var columns: int = COLUMNS[tab]
	var slot := selected - page * _per_page()
	var column := slot % columns + by.x
	if column < 0 or column >= columns or (by.x > 0 and slot + 1 >= _views.size()):
		return by.x
	var goal := slot + by.x + by.y * columns
	if goal >= 0 and goal < _views.size():
		_choose(page * _per_page() + goal)
	return 0


# ---- a tinta ----


func _draw_ink() -> void:
	if (_lists[tab] as Array).is_empty():
		return
	if tab == Tab.INTRO:
		_draw_intro()
		return
	var typed := UiStyle.typed_font()
	var seen := Idioma.t("Conhecidos: %d de %d" if tab == Tab.RIVALS else "%d de %d descobertas") % [_found[tab], (_lists[tab] as Array).size()]
	_ink.draw_string(typed, LEFT.position + Vector2(0, 14), seen, HORIZONTAL_ALIGNMENT_CENTER, LEFT.size.x, 16, Color(UiStyle.INK, 0.7))
	if pages() > 1:
		_ink.draw_string(typed, Vector2(LEFT.position.x, 637), "%d / %d" % [page + 1, pages()], HORIZONTAL_ALIGNMENT_CENTER, LEFT.size.x, 17, Color(UiStyle.INK, 0.7))
	for slot in _views.size():
		_draw_cell(slot)
	var entry: Dictionary = _lists[tab][selected]
	var name: String = entry["name"] if entry["known"] else "???"
	var font := UiStyle.title_font(0.7)
	_ink.draw_string(font, RIGHT.position + Vector2(0, 40), name, HORIZONTAL_ALIGNMENT_CENTER, RIGHT.size.x, Idioma.fit(font, name, RIGHT.size.x, 38), UiStyle.INK)
	_ink.draw_line(RIGHT.position + Vector2(30, 58), RIGHT.position + Vector2(RIGHT.size.x - 30, 58), Color(UiStyle.INK, 0.6), 2.0, true)
	match tab:
		Tab.CARDS:
			_draw_card(entry)
		Tab.RELICS:
			_draw_relic(entry)
		Tab.EFFECTS:
			_draw_effect(entry)
		Tab.RIVALS:
			_draw_rival(entry)


# A primeira folha: o Quill explica o livro. É o único tutorial dele.
func _draw_intro() -> void:
	var title := UiStyle.title_font(0.7)
	var head := UiStyle.title_font(0.5)
	for page_: Array in [[LEFT, "Para você"], [RIGHT, "Como ler"]]:
		var box: Rect2 = page_[0]
		_ink.draw_string(title, box.position + Vector2(0, 40), Idioma.t(page_[1]), HORIZONTAL_ALIGNMENT_CENTER, box.size.x, 38, UiStyle.INK)
		_ink.draw_line(box.position + Vector2(30, 58), box.position + Vector2(box.size.x - 30, 58), Color(UiStyle.INK, 0.6), 2.0, true)
	_write(LEFT, 112.0, "Escrevi este livro para que você não se perca aqui embaixo. Está tudo nele: as cartas, os artefatos e quem se senta do outro lado da mesa.", 6)
	_write(LEFT, 300.0, "As páginas não vêm todas de uma vez. Cada uma se mostra quando você precisar dela.", 4)
	_ink.draw_string(title, LEFT.position + Vector2(0, 450), "Quill", HORIZONTAL_ALIGNMENT_RIGHT, LEFT.size.x - 40, 42, UiStyle.INK)
	_ink.draw_string(head, RIGHT.position + Vector2(0, 104), Idioma.t("Em preto"), HORIZONTAL_ALIGNMENT_LEFT, RIGHT.size.x, 26, UiStyle.INK)
	_write(RIGHT, 134.0, "Tudo o que está impresso fui eu que escrevi.", 2)
	_ink.draw_string(head, RIGHT.position + Vector2(0, 220), Idioma.t("Em azul"), HORIZONTAL_ALIGNMENT_LEFT, RIGHT.size.x, 26, PEN)
	_write(RIGHT, 250.0, "O que você escrever. Quando alguém contar algo importante num duelo, você anota aqui.", 3)
	var pen := UiStyle.hand_font()
	var sample := Idioma.t(SAMPLE)
	_handwrite(SAMPLE, sample, RIGHT.position + Vector2(40, 364), -0.04, RIGHT.size.x - 40, Idioma.fit(pen, sample, RIGHT.size.x - 60, UiStyle.hand_size(40)), 1)
	var tag := Idioma.t("Página nova")
	var wide := head.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x + 30.0
	UiStyle.draw_paper(_ink, Rect2(RIGHT.position + Vector2(0, 412), Vector2(wide, 34)), UiStyle.NEWS, 9, Vector2(3, 4))
	_ink.draw_string(head, RIGHT.position + Vector2(0, 436), tag, HORIZONTAL_ALIGNMENT_CENTER, wide, 21, UiStyle.INK)
	_write(RIGHT, 476.0, "Este aviso quer dizer que há algo novo para ler.", 2)
	_ink.draw_string(head, RIGHT.position + Vector2(0, 560), Idioma.t("Agora puxe a folha."), HORIZONTAL_ALIGNMENT_RIGHT, RIGHT.size.x, 24, UiStyle.WAX)


func _write(box: Rect2, down: float, text: String, lines: int) -> void:
	var font := UiStyle.text_font()
	var words := Idioma.t(text)
	_ink.draw_multiline_string(font, box.position + Vector2(0, down), words, HORIZONTAL_ALIGNMENT_LEFT, box.size.x, Idioma.fit_lines(font, words, box.size.x, 24, lines), lines, UiStyle.INK)


# O escolhido fica dentro de uma moldura vermelha; nas habilidades, o nome é que fica vermelho.
func _draw_cell(slot: int) -> void:
	var chosen := page * _per_page() + slot == selected
	var box := _cell(slot)
	if tab == Tab.EFFECTS:
		var entry: Dictionary = _lists[tab][page * _per_page() + slot]
		var tone := UiStyle.WAX if chosen else Color(UiStyle.INK, 1.0 if entry["known"] else 0.4)
		var indent := 16.0 if chosen or slot == _hovered else 8.0
		_ink.draw_string(UiStyle.title_font(0.5), box.position + Vector2(indent, 29), entry["name"] if entry["known"] else "???", HORIZONTAL_ALIGNMENT_LEFT, box.size.x - 20, 23, tone)
		_ink.draw_line(Vector2(box.position.x, box.end.y), box.end, Color(UiStyle.INK, 0.14), 1.0)
		return
	if tab == Tab.RIVALS:
		var rival: Dictionary = _lists[tab][page * _per_page() + slot]
		var title: String = rival["name"] if rival["known"] else "???"
		var font := UiStyle.title_font(0.5)
		var at := Vector2(box.position.x + 3, box.end.y - 30)
		_ink.draw_string(font, at, title, HORIZONTAL_ALIGNMENT_CENTER, box.size.x - 6, Idioma.fit(font, title, box.size.x - 20, 18), UiStyle.WAX if chosen else Color(UiStyle.INK, 1.0 if rival["known"] else 0.4))
		if RivalLore.has_news(rival["id"]): # há algo escrito ali que ainda não foi lido
			_ink.draw_string(UiStyle.hand_font(), box.position + Vector2(box.size.x - 30, 34), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 46, PEN)
	if chosen:
		var frame := CardFace.SIZE * CARD_SCALE + Vector2(10, 10) if tab == Tab.CARDS else box.size - Vector2(8, 4)
		_ink.draw_rect(Rect2(box.get_center() - frame / 2, frame), UiStyle.WAX, false, 3.0)


func _draw_card(entry: Dictionary) -> void:
	if not entry["known"]:
		_draw_unknown("Ela entra no livro quando você a vê em jogo.")
		return
	var card: CardData = entry["card"]
	var font := UiStyle.title_font(0.5)
	var typed := UiStyle.typed_font()
	var x := RIGHT.position.x + 258
	var y := RIGHT.position.y + 122
	var wide := RIGHT.end.x - x
	var kind := "Terreno" if card.is_terrain else ("Magia" if card.is_spell else ("Armadilha" if card.is_trap else ""))
	if kind != "":
		_ink.draw_string(font, Vector2(x, y), Idioma.t(kind), HORIZONTAL_ALIGNMENT_LEFT, wide, 26, UiStyle.WAX)
		y += 46.0
	var rows: Array = [] if card.is_gap else [["Custo em velas", card.cost]]
	if not card.is_special():
		rows = [["Ataque", card.atk], ["Vida", card.hp]] + rows
	for row: Array in rows:
		var label := Idioma.t(row[0])
		_ink.draw_string(typed, Vector2(x, y), label, HORIZONTAL_ALIGNMENT_LEFT, wide - 40, Idioma.fit(typed, label, wide - 44, 17), Color(UiStyle.INK, 0.8))
		_ink.draw_string(font, Vector2(x, y + 3), str(row[1]), HORIZONTAL_ALIGNMENT_RIGHT, wide, 30, UiStyle.INK)
		_ink.draw_line(Vector2(x, y + 14), Vector2(x + wide, y + 14), Color(UiStyle.INK, 0.18), 1.0)
		y += 46.0
	if card.evolves_to != null:
		var grown := Idioma.t("Ataque %d · Vida %d") % [card.evolves_to.atk, card.evolves_to.hp]
		_ink.draw_string(font, Vector2(x, y + 22), Idioma.t("Evolução"), HORIZONTAL_ALIGNMENT_LEFT, wide, 22, UiStyle.WAX)
		_ink.draw_string(typed, Vector2(x, y + 46), grown, HORIZONTAL_ALIGNMENT_LEFT, wide, Idioma.fit(typed, grown, wide, 17), UiStyle.INK)
	var parts := PackedStringArray()
	for effect: Effect in card.effects:
		parts.append(effect.explain())
	if card.is_gap:
		parts.append(Idioma.t("Um buraco na memória. Não ataca: serve de escudo ou para arquivar e ganhar foco."))
	elif parts.is_empty():
		parts.append(Idioma.t("Sem habilidade: só força e vida."))
	_paragraph("\n".join(parts), 440.0, 6)


func _draw_relic(entry: Dictionary) -> void:
	if not entry["known"]:
		_draw_unknown("Artefatos aparecem em baús e com alguns rivais difíceis.")
		return
	var level: int = Relics.tier(entry["id"])
	_ink.draw_string(UiStyle.title_font(0.5), RIGHT.position + Vector2(0, 90), Idioma.t(Relics.TIER_NAMES[level]), HORIZONTAL_ALIGNMENT_CENTER, RIGHT.size.x, 22, UiStyle.WAX)
	_paragraph(Idioma.t(Relics.text(entry["id"])), 410.0, 5, true)


func _draw_effect(entry: Dictionary) -> void:
	if not entry["known"]:
		_draw_unknown("Ela entra no livro com a primeira carta que a tem.")
		return
	_paragraph(entry["text"], 92.0, 5)
	_ink.draw_string(UiStyle.title_font(0.5), RIGHT.position + Vector2(0, 240), Idioma.t("Cartas que têm"), HORIZONTAL_ALIGNMENT_LEFT, RIGHT.size.x, 22, UiStyle.WAX)


# O que está impresso é do Quill. À mão, por cima, o que alguém acrescentou.
func _draw_rival(entry: Dictionary) -> void:
	if not entry["known"]:
		_paragraph(Idioma.t("A página se escreve quando vocês se sentam à mesma mesa."), 440.0, 4, true)
		return
	var id: String = entry["id"]
	var about: Dictionary = RivalLore.PAGES[id]
	var font := UiStyle.text_font()
	var at := RIGHT.position
	var who := Idioma.t(about["who"])
	var column := RIGHT.size.x - 168
	var tall := Idioma.fit_lines(font, who, column, 22, 7)
	_ink.draw_multiline_string(font, at + Vector2(0, 96), who, HORIZONTAL_ALIGNMENT_LEFT, column, tall, 7, UiStyle.INK)
	# As linhas em branco são para o jogador preencher.
	_ink.draw_string(UiStyle.title_font(0.5), at + Vector2(0, 338), Idioma.t("Suas anotações"), HORIZONTAL_ALIGNMENT_LEFT, RIGHT.size.x, 22, UiStyle.WAX)
	for i in NOTE_ROWS:
		var rule := at + Vector2(0, NOTES + 6 + i * NOTE_STEP)
		_ink.draw_line(rule, rule + Vector2(RIGHT.size.x, 0), Color(UiStyle.INK, 0.16), 1.0, true)
	var pen := UiStyle.hand_font()
	var note := RivalLore.scribble(id)
	if note != "":
		var words := Idioma.t(note)
		var height := font.get_multiline_string_size(who, HORIZONTAL_ALIGNMENT_LEFT, column, tall).y
		_ink.draw_set_transform(at + Vector2(6, 96 + height + 26), -0.06)
		_ink.draw_multiline_string(pen, Vector2.ZERO, words, HORIZONTAL_ALIGNMENT_LEFT, column, Idioma.fit_count(pen, words, column, UiStyle.hand_size(36), 2), 2, OLD_PEN)
		_ink.draw_set_transform(Vector2.ZERO)
	var down := NOTES
	for line: String in RivalLore.heard(id):
		var said := Idioma.t(line)
		var rows := 1
		var size := Idioma.fit(pen, said, RIGHT.size.x - 10, UiStyle.hand_size(36))
		if size < UiStyle.hand_size(28): # comprida demais para uma linha só
			rows = 2
			size = Idioma.fit_count(pen, said, RIGHT.size.x - 10, UiStyle.hand_size(34), rows)
		_handwrite(line, said, at + Vector2(4, down), -0.004, RIGHT.size.x - 10, size, rows)
		down += NOTE_STEP * rows
		var answer := RivalLore.answer(id, line)
		if answer != "": # e o livro responde
			if Collection.has_ink(line) and line != _writing:
				_ink.draw_string(UiStyle.title_font(0.6), at + Vector2(0, down), Idioma.t(answer), HORIZONTAL_ALIGNMENT_RIGHT, RIGHT.size.x - 12, 27, UiStyle.WAX)
			down += NOTE_STEP


# A letra do jogador. A frase que ainda não se escreveu não aparece; a que está se escrevendo, só até onde a pena chegou.
func _handwrite(line: String, words: String, at: Vector2, angle: float, wide: float, height: int, rows: int) -> void:
	if not Collection.has_ink(line):
		return
	var pen := UiStyle.hand_font()
	_ink.draw_set_transform(at, angle)
	if line != _writing:
		_ink.draw_multiline_string(pen, Vector2.ZERO, words, HORIZONTAL_ALIGNMENT_LEFT, wide, height, rows, PEN)
	else:
		# As quebras são as da frase inteira, para nenhuma palavra pular de linha no meio.
		var whole := TextParagraph.new()
		whole.width = wide
		whole.add_string(words, pen, height)
		var down := 0.0
		for i in whole.get_line_count():
			var span := whole.get_line_range(i)
			var out := _letters - span.x
			if out <= 0.0:
				break
			if i > 0:
				down += whole.get_line_ascent(i)
			var row := words.substr(span.x, span.y - span.x)
			var done := row.substr(0, int(out))
			_ink.draw_string(pen, Vector2(0, down), done, HORIZONTAL_ALIGNMENT_LEFT, -1, height, PEN)
			if int(out) < row.length(): # a letra que está saindo
				var x := pen.get_string_size(done, HORIZONTAL_ALIGNMENT_LEFT, -1, height).x
				_ink.draw_string(pen, Vector2(x, down), row[int(out)], HORIZONTAL_ALIGNMENT_LEFT, -1, height, Color(PEN, out - int(out)))
			down += whole.get_line_descent(i)
	_ink.draw_set_transform(Vector2.ZERO)


func _draw_unknown(hint: String) -> void:
	_paragraph(Idioma.t(hint), 440.0 if tab != Tab.EFFECTS else 92.0, 5, true)


func _paragraph(text: String, down: float, lines: int, centered := false) -> void:
	var font := UiStyle.text_font()
	var side := HORIZONTAL_ALIGNMENT_CENTER if centered else HORIZONTAL_ALIGNMENT_LEFT
	_ink.draw_multiline_string(font, RIGHT.position + Vector2(0, down), text, side, RIGHT.size.x, Idioma.fit_lines(font, text, RIGHT.size.x, 22, lines), lines, UiStyle.INK)
