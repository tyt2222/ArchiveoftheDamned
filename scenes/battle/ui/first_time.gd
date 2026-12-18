class_name FirstTime
extends HintNote

# Avisos que aparecem uma vez só, na primeira vez que cada coisa acontece num duelo. Não travam a partida:
# somem sozinhos ou com um clique em cima. O que já foi visto fica em user://dicas.cfg.
const SECONDS := 9.0
const PAUSE := 1.2 # respiro entre um aviso e o próximo
const SPOT := Vector2(24, 346) # à esquerda, longe da mão e das cartas
const TIPS := {
	&"comprar": ["Comprar", "Seu turno começa puxando uma carta: clique no seu monte."],
	&"vida": ["A mão", "A mão é a sua vida. Cada dedo aguenta 3 de dano, e com os cinco fechados você perde."],
	&"oferta": ["Fechar um dedo", "Faltou vela? Uma vez por turno, clique na sua mão: você perde um dedo e acende as velas ou compra 2 cartas."],
	&"costas": ["De costas", "Uma carta virada do rival: ninguém sabe o que é. Atacá-la a revela, e ela apanha como se estivesse em defesa."],
	&"terreno": ["Terreno", "Ali fica o terreno: só cabe um, e vale para os dois lados."],
	&"magia": ["Magia", "Magia: solte a carta no lugar aceso. Ela age na hora e some."],
	&"armadilha": ["Armadilha", "Armadilha: fica escondida atrás do seu baralho até uma carta do rival atacar."],
	&"cansaco": ["Cansaço", "Duelo longo: depois do turno 15, cada lado perde 1 de vida no começo de cada turno."],
	&"mao": ["Mão cheia", "Mão cheia. Arquive um Husk para abrir espaço e ainda acender uma vela."],
	&"baralho": ["Cuidado", "Sua mão está se fechando. Ponha cartas em defesa para protegê-la."],
	&"encerrar": ["Encerrar", "Sem mais jogadas? Aperte Encerrar turno, embaixo à direita."],
}

static var path := "user://dicas.cfg" # os testes trocam, para não gastar os avisos do jogador
static var _seen: ConfigFile # o que já apareceu; lido do disco no primeiro duelo

var _kind := &""
var _left := 0.0
var _rest := 0.0


static func forget() -> void:
	_seen = ConfigFile.new()
	_seen.save(path)


func _ready() -> void:
	if _seen == null:
		_seen = ConfigFile.new()
		_seen.load(path)
	position = SPOT


func _process(delta: float) -> void:
	_rest = maxf(_rest - delta, 0.0)
	if not visible:
		return
	_left -= delta
	modulate.a = clampf(_left / 0.4, 0.0, 1.0)
	if _left <= 0.0:
		visible = false
		_rest = PAUSE


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		_left = minf(_left, 0.4)
		accept_event()


# Olha a mesa no turno do jogador e mostra o primeiro aviso que ainda falta. Um por vez.
func look(battle: BattleManager) -> void:
	if visible and _kind == &"comprar" and not battle.can_draw(BattleManager.PLAYER):
		_left = minf(_left, 0.4) # já comprou
	if visible or _rest > 0.0 or battle.is_over() or battle.active != BattleManager.PLAYER:
		return
	for kind: StringName in _due(battle):
		if tell(kind):
			return


func tell(kind: StringName) -> bool:
	if visible or _seen.get_value("vistas", kind, false):
		return false
	_seen.set_value("vistas", kind, true)
	_seen.save(path)
	present(TIPS[kind][0], [[TIPS[kind][1], UiStyle.INK]])
	mouse_filter = Control.MOUSE_FILTER_STOP
	_kind = kind
	_left = SECONDS
	return true


# O que está acontecendo agora, do mais urgente ao menos.
func _due(battle: BattleManager) -> Array:
	var me := BattleManager.PLAYER
	var hand: Array = battle.hands[me]
	if battle.can_draw(me):
		return [&"comprar"]
	var due: Array = []
	if hand.size() >= BattleManager.MAX_HAND and battle.pending_draw > 0:
		due.append(&"mao")
	due.append(&"vida")
	if battle.fingers(me) <= BattleManager.RAGE_FINGERS:
		due.append(&"baralho")
	if battle.turns_taken(me) >= BattleManager.FATIGUE_TURN - 2:
		due.append(&"cansaco")
	if battle.can_offer() and hand.any(func(card: CardData) -> bool: return card.cost > battle.essence[me]):
		due.append(&"oferta")
	for lane in Board.LANES:
		var creature := battle.board.get_creature(BattleManager.ENEMY, lane)
		if creature != null and creature.face_down:
			due.append(&"costas")
	if hand.any(func(card: CardData) -> bool: return card.is_terrain):
		due.append(&"terreno")
	if hand.any(func(card: CardData) -> bool: return card.is_spell):
		due.append(&"magia")
	if hand.any(func(card: CardData) -> bool: return card.is_trap):
		due.append(&"armadilha")
	if not _can_act(battle):
		due.append(&"encerrar")
	return due


func _can_act(battle: BattleManager) -> bool:
	var me := BattleManager.PLAYER
	for lane in Board.LANES:
		if not battle.attack_targets(lane).is_empty():
			return true
		for i in battle.hands[me].size():
			if battle.can_play(me, i, lane):
				return true
	for i in battle.hands[me].size():
		if battle.can_cast(me, i) or battle.can_arm(me, i) or battle.can_play_terrain(me, i):
			return true
	return false
