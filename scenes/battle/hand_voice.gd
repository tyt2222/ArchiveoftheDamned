class_name HandVoice
extends SpeechBubble

# Comentários curtos da mão durante o duelo. Somem sozinhos e não bloqueiam nada.
# Ao lado da mão, no vão entre ela e a placa com o nome, sem cobrir nada.
const AREA := Rect2(216, 34, 236, 62)
const TEXT_WIDTH := 182.0
const FONT_SIZE := 21
const LINES_MAX := 3
const SECONDS := 2.8
const LINES := {
	&"perdeu": ["Lá se vai mais um.", "Você gostava desse, não gostava?", "Cinzas. Acontece com as melhores.", "Essa doeu. Ou já esqueceu?"],
	&"nitida": ["Olha só. Está ficando nítido.", "Lembrou de um detalhe, foi?", "Mais forte. Não se acostume."],
	&"monte": ["Sobrou pouco para segurar.", "Cuidado. Sua mão está quase fechada."],
	&"oferta": ["Você fez isso de propósito?", "Corajoso. Ou burro."],
}

var lines: Dictionary = {} # falas do rival; o que faltar sai de LINES
# O tutorial usa o mesmo balão: fica até a próxima fala, num canto um pouco mais largo.
var sticky := false
var area := AREA
var text_width := TEXT_WIDTH
# Na abertura a mão fica grande no meio da mesa: aí vale o balão largo de SpeechBubble.
var big := false

var _left := 0.0
var _next := {}


func _ready() -> void:
	tail_left = true
	_label.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	_label.clip_text = true # o texto ainda sem quebras não alarga a caixa: quem manda na largura é o balão


# A fala quebra em até três linhas; o balão cresce para baixo conforme precisa.
func _fit_text() -> void:
	if big:
		super()
		return
	var font := UiStyle.text_font()
	var font_size := Idioma.fit_lines(font, _label.text, text_width, FONT_SIZE, LINES_MAX)
	_label.add_theme_font_size_override("font_size", font_size)
	_label.text = _wrap(_label.text, font, font_size)
	var height := font.get_multiline_string_size(_label.text, HORIZONTAL_ALIGNMENT_CENTER, -1, font_size).y
	custom_minimum_size = Vector2(area.size.x, maxf(area.size.y, height + 22.0))
	size = custom_minimum_size


# As quebras vão no próprio texto: com a quebra automática do Label, o balão às vezes media
# o texto antes de saber a largura e esticava até o pé da tela.
func _wrap(text: String, font: Font, font_size: int) -> String:
	var paragraph := TextParagraph.new()
	paragraph.width = text_width
	paragraph.add_string(text, font, font_size)
	var lines := PackedStringArray()
	for i in paragraph.get_line_count():
		var span := paragraph.get_line_range(i)
		lines.append(text.substr(span.x, span.y - span.x).strip_edges())
	return "\n".join(lines)


func react(kind: StringName) -> void:
	# O aviso de monte baixo passa na frente; os outros esperam a fala acabar.
	if visible and kind != &"monte":
		return
	var options: Array = lines.get(kind, LINES.get(kind, []))
	if options.is_empty():
		return
	var index: int = _next.get(kind, randi() % options.size())
	_next[kind] = (index + 1) % options.size()
	position = AREA.position
	custom_minimum_size = AREA.size
	size = AREA.size
	_left = SECONDS
	say(options[index])


func hush() -> void:
	visible = false


func _process(delta: float) -> void:
	super(delta)
	if visible and not is_typing() and not sticky:
		_left -= delta
		if _left <= 0.0:
			hush()
