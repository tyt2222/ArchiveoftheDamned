class_name HandVoice
extends SpeechBubble

# Comentários curtos da mão durante o duelo. Somem sozinhos e não bloqueiam nada.
const AREA := Rect2(362, 92, 560, 52)
const SECONDS := 2.8
const LINES := {
	&"perdeu": ["Lá se vai mais um.", "Você gostava desse, não gostava?", "Cinzas. Acontece com as melhores.", "Essa doeu. Ou já esqueceu?"],
	&"nitida": ["Olha só. Está ficando nítido.", "Lembrou de um detalhe, foi?", "Mais forte. Não se acostume."],
	&"monte": ["Sobrou pouco aí dentro.", "Cuidado. Você está quase vazio."],
}

var _left := 0.0
var _next := {}


func react(kind: StringName) -> void:
	# O aviso de monte baixo passa na frente; os outros esperam a fala acabar.
	if visible and kind != &"monte":
		return
	var index: int = _next.get(kind, randi() % LINES[kind].size())
	_next[kind] = (index + 1) % LINES[kind].size()
	position = AREA.position
	custom_minimum_size = AREA.size
	size = AREA.size
	_left = SECONDS
	say(LINES[kind][index])


func hush() -> void:
	visible = false


func _process(delta: float) -> void:
	super(delta)
	if visible and not is_typing():
		_left -= delta
		if _left <= 0.0:
			hush()
