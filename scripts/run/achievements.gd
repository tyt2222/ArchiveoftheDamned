extends CanvasLayer

# Autoload "Achievements": conquistas guardadas em user://conquistas.cfg. Um aviso de papel desce no canto quando uma se abre.
# Nuvem e loja: o jogo só fala com o "backend" (ver _publish). Sem Steam, só grava o arquivo local; com a extensão
# GodotSteam instalada, o mesmo id vira a conquista de mesmo nome na página da loja.
signal unlocked(id: String)

const FILE := "user://conquistas.cfg"
# [id, título, descrição, rival (arquivo em data/enemies, vazio se não for derrota)]. Os finais entram aqui quando existirem:
# `Achievements.unlock("final_...")` e o resto se resolve sozinho.
const LIST := [
	["menino", "O Menino que Esperava", "Derrote o Menino.", "menino"],
	["gatuno", "Mãos Leves", "Derrote o Gatuno.", "gatuno"],
	["faminto", "Fome Saciada", "Derrote o Faminto.", "faminto"],
	["desenterrado", "De Volta à Terra", "Derrote o Desenterrado.", "desenterrado"],
	["marionetista", "Sem Fios", "Derrote o Marionetista.", "marionetista"],
	["nobre", "Fim do Arquivo", "Derrote a Nobre e termine uma run.", "nobre"],
	["estranho", "Um Estranho a Menos", "Derrote um Estranho no caminho.", "generico"],
	["final_pena", "Final: a Pena", "Um dos finais do Arquivo. Ainda não existe.", ""],
	["final_pagina", "Final: a Página em Branco", "Um dos finais do Arquivo. Ainda não existe.", ""],
]
const SHOWN := 3.6
const BOOK := "livro:" # na fila de avisos, o que é do livro começa assim

var path := FILE # os testes trocam, para não abrir conquistas do jogador
var _done := {} # id -> true
var _queue: Array = []
var _busy := false
var _sfx: Sfx


func _ready() -> void:
	layer = 19 # abaixo da Pausa (20): o aviso não fica por cima da ficha
	process_mode = Node.PROCESS_MODE_ALWAYS
	var file := ConfigFile.new()
	if file.load(FILE) == OK:
		for id in file.get_section_keys("abertas"):
			_done[id] = true
	_sfx = Sfx.new()
	add_child(_sfx)


func has(id: String) -> bool:
	return _done.has(id)


func count() -> int:
	return _done.size()


func entry(id: String) -> Array:
	for item in LIST:
		if item[0] == id:
			return item
	return []


# Abre uma conquista (se ainda fechada e se existir na lista).
func unlock(id: String) -> bool:
	if _done.has(id) or entry(id).is_empty():
		return false
	_done[id] = true
	_save()
	_publish(id)
	unlocked.emit(id)
	_queue.append(id)
	_next_toast()
	return true


# O jogador já derrotou este rival (o arquivo dele em data/enemies)?
func defeated(enemy_path: String) -> bool:
	var name := enemy_path.get_file().get_basename()
	for item in LIST:
		if item[3] == name:
			return has(item[0])
	return false


# Chamado quando o jogador vence um duelo: abre a conquista do rival e a dos Estranhos.
func won_against(enemy_path: String) -> void:
	var name := enemy_path.get_file().get_basename()
	for item in LIST:
		if item[3] == name:
			unlock(item[0])


func _save() -> void:
	var file := ConfigFile.new()
	for id in _done:
		file.set_value("abertas", id, true)
	file.save(path)


# Ponto de ligação com a loja: Steam (GodotSteam) se estiver presente. A nuvem do Steam leva o arquivo user:// junto,
# se a pasta for ligada no painel do Steamworks; isso é configuração da loja, não do jogo.
func _publish(id: String) -> void:
	if Engine.has_singleton("Steam"):
		var steam := Engine.get_singleton("Steam")
		steam.call("setAchievement", id)
		steam.call("storeStats")


# ---- aviso ----


# Avisa, em amarelo, que a página deste rival no livro tem algo novo.
func tell_book(rival: String) -> void:
	_queue.append(BOOK + rival)
	_next_toast()


func _book_toast(rival: String) -> void:
	var note := Control.new()
	note.size = Vector2(290, 84)
	note.position = Vector2(1280, 118)
	note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hand: Texture2D = load("res://art/livro/rivais/%s.png" % rival)
	note.draw.connect(func() -> void:
		UiStyle.draw_paper(note, Rect2(Vector2.ZERO, note.size), UiStyle.NEWS, 17, Vector2(4, 6))
		note.draw_texture_rect(hand, Rect2(14, 5, 48, 74), false)
		var room := note.size.x - 86.0
		note.draw_string(UiStyle.title_font(0.7), Vector2(74, 32), Idioma.t("Novo no livro"), HORIZONTAL_ALIGNMENT_LEFT, room, 17, UiStyle.WAX)
		var title := Idioma.t(RivalLore.PAGES[rival]["name"])
		note.draw_string(UiStyle.title_font(0.5), Vector2(74, 62), title, HORIZONTAL_ALIGNMENT_LEFT, room, Idioma.fit(UiStyle.title_font(0.5), title, room, 24), UiStyle.INK))
	add_child(note)
	_sfx.play(&"livro_folhas", 0.04)
	var slide := create_tween()
	slide.tween_property(note, "position:x", 1280.0 - 290 - 16, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	slide.tween_interval(SHOWN)
	slide.tween_property(note, "position:x", 1290.0, 0.3)
	await slide.finished
	note.queue_free()


func _next_toast() -> void:
	if _busy or _queue.is_empty():
		return
	_busy = true
	var id: String = _queue.pop_front()
	if id.begins_with(BOOK):
		await _book_toast(id.trim_prefix(BOOK))
		_busy = false
		_next_toast()
		return
	var info := entry(id)
	var note := Control.new()
	note.size = Vector2(340, 84)
	note.position = Vector2(1280 - 340 - 18, 720)
	note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	note.draw.connect(func() -> void:
		UiStyle.draw_paper(note, Rect2(Vector2.ZERO, note.size), UiStyle.PAPER, 31, Vector2(4, 6))
		AchievementStamp.paint(note, id, Vector2(14, 12), 0.62, true)
		var left := 82.0
		var room := note.size.x - left - 14.0
		note.draw_string(UiStyle.title_font(0.7), Vector2(left, 32), Idioma.t("Conquista aberta"), HORIZONTAL_ALIGNMENT_LEFT, room, 16, UiStyle.WAX)
		var title := Idioma.t(info[1])
		note.draw_string(UiStyle.title_font(0.5), Vector2(left, 62), title, HORIZONTAL_ALIGNMENT_LEFT, room, Idioma.fit(UiStyle.title_font(0.5), title, room, 22), UiStyle.INK))
	add_child(note)
	_sfx.play(&"carimbo")
	var tween := create_tween()
	tween.tween_property(note, "position:y", 720.0 - 84 - 16, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_interval(SHOWN)
	tween.tween_property(note, "position:y", 720.0, 0.3)
	await tween.finished
	note.queue_free()
	_busy = false
	_next_toast()
