class_name Idioma
extends RefCounted

# Os textos do jogo são escritos em português no código e traduzidos por translations/textos.csv.
# [código, nome no próprio idioma]
const LIST := [["pt", "Português"], ["en", "English"], ["es", "Español"], ["ru", "Русский"], ["zh", "简体中文"]]
const SMALLEST := 9


static func t(text: String) -> String:
	return String(TranslationServer.translate(text))


# O idioma do sistema, se o jogo o tiver; senão, inglês.
static func system() -> String:
	var code := OS.get_locale_language()
	return code if LIST.any(func(entry: Array) -> bool: return entry[0] == code) else "en"


static func use(code: String) -> void:
	TranslationServer.set_locale("zh_CN" if code == "zh" else code)


static func title(code: String) -> String:
	for entry in LIST:
		if entry[0] == code:
			return entry[1]
	return code


# O ajuste de tamanho do texto. Busca o autoload pelo nome para o script compilar também fora do jogo (testes).
static func _text_scale() -> float:
	var settings: Node = (Engine.get_main_loop() as SceneTree).root.get_node_or_null("Settings")
	return settings.text_scale if settings != null else 1.0


# Maior letra, até `font_size`, com que o texto cabe numa linha desta largura.
static func fit(font: Font, text: String, width: float, font_size: int) -> int:
	var result := roundi(font_size * _text_scale()) # o ajuste de acessibilidade; a largura ainda manda
	while result > SMALLEST and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, result).x > width:
		result -= 1
	return result


# O mesmo para um parágrafo que pode ocupar até `lines` linhas.
static func fit_lines(font: Font, text: String, width: float, font_size: int, lines: int) -> int:
	var result := roundi(font_size * _text_scale())
	while result > SMALLEST and font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, width, result).y > font.get_height(result) * lines + 1.0:
		result -= 1
	return result


# Igual ao fit_lines, mas conta as linhas de verdade. É o que serve para a letra à mão: as fontes reservas dela são mais
# altas, e a conta pela altura deixa passar linhas a mais.
static func fit_count(font: Font, text: String, width: float, font_size: int, lines: int) -> int:
	var result := roundi(font_size * _text_scale())
	while result > SMALLEST:
		var paragraph := TextParagraph.new()
		paragraph.width = width
		paragraph.add_string(text, font, result)
		if paragraph.get_line_count() <= lines:
			break
		result -= 1
	return result
