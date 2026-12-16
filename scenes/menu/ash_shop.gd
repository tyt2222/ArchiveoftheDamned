class_name AshShop
extends Control

# A loja do menu: uma folha de registro onde as Cinzas viram melhorias permanentes (à esquerda) e artefatos liberados
# para aparecer nas próximas runs (à direita). Embaixo se lê sobre o item marcado; clicar nele compra, depois de confirmar.
signal closed

const SHEET := Rect2(100, 34, 1080, 652)
const LIST := Rect2(140, 180, 440, 300) # as melhorias
const LINE := 56.0
const GRID := Vector2(632, 168) # os artefatos
const CELL := Vector2(128, 106)
const COLUMNS := 4
const PIECE := 72.0
const NOTES := 506.0 # onde começa a explicação

var _sfx: Sfx
var _sheet := Control.new()
var _items := Control.new()
var _offers: Array = [] # {"id", "relic", "button", "picture"}
var _marked := 0
var _asking := false


func _init(sfx: Sfx) -> void:
	_sfx = sfx
	size = Vector2(1280, 720)
	mouse_filter = Control.MOUSE_FILTER_STOP
	draw.connect(func() -> void: draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.01, 0.0, 0.72)))
	for part: Control in [_sheet, _items]:
		part.size = size
		part.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(part)
	_sheet.draw.connect(_draw_sheet)
	for id: StringName in AshBank.UPGRADES:
		_add_offer(id, false, Rect2(LIST.position + Vector2(0, LINE * _offers.size()), Vector2(LIST.size.x, LINE)))
	var relics: Array = Relics.ALL.keys().filter(func(id: StringName) -> bool: return AshBank.relic_price(id) > 0)
	relics.sort_custom(func(a: StringName, b: StringName) -> bool:
		return AshBank.relic_price(a) < AshBank.relic_price(b) if AshBank.relic_price(a) != AshBank.relic_price(b) else String(a) < String(b))
	for i in relics.size():
		var cell := Rect2(GRID + Vector2(i % COLUMNS, i / COLUMNS) * CELL, CELL)
		_add_offer(relics[i], true, cell)
	var back := PaperButton.new("Voltar")
	back.focus_mode = Control.FOCUS_ALL
	back.position = Vector2(540, 624)
	back.size = Vector2(200, 46)
	back.pressed.connect(close)
	_items.add_child(back)


func _ready() -> void:
	_offers[0]["button"].grab_focus()
	_sfx.play(&"pegar")
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.2)


func _input(event: InputEvent) -> void:
	if not _asking and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func close() -> void:
	_sfx.play(&"carimbo")
	closed.emit()


# Cada item é um botão invisível por cima do que está escrito na folha.
func _add_offer(id: StringName, relic: bool, area: Rect2) -> void:
	var index := _offers.size()
	var button := Button.new()
	button.position = area.position
	button.size = area.size
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	button.mouse_entered.connect(button.grab_focus)
	button.focus_entered.connect(func() -> void:
		_marked = index
		_sfx.play(&"passar", 0.15)
		_sheet.queue_redraw())
	button.pressed.connect(_buy.bind(index))
	_items.add_child(button)
	_offers.append({"id": id, "relic": relic, "button": button,
			"picture": load("res://art/acessorios/icones/%s.png" % id) if relic else null}) # guardada: solta, a foto sumiria depois de desenhada


func _title(offer: Dictionary) -> String:
	return Idioma.t(Relics.title(offer["id"]) if offer["relic"] else AshBank.UPGRADES[offer["id"]][0])


# Quanto falta pagar por ele; 0 = já é do jogador.
func _price(offer: Dictionary) -> int:
	if offer["relic"]:
		return 0 if AshBank.has_relic(offer["id"]) else AshBank.relic_price(offer["id"])
	return AshBank.upgrade_price(offer["id"])


func _buy(index: int) -> void:
	var offer: Dictionary = _offers[index]
	var price := _price(offer)
	if _asking or price == 0 or price > AshBank.held():
		if not _asking:
			_sfx.play(&"passar", 0.0)
		return
	_asking = true
	_items.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	var ask := ConfirmNote.new(_title(offer), Idioma.t("Custa %d cinzas. Você tem %d.") % [price, AshBank.held()], "Comprar")
	add_child(ask)
	var yes: bool = await ask.answered
	ask.queue_free()
	_items.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	_asking = false
	if yes:
		if offer["relic"]:
			AshBank.buy_relic(offer["id"])
			Collection.see_relic(offer["id"]) # comprado, já se lê sobre ele no livro
		else:
			AshBank.buy_upgrade(offer["id"])
		_sfx.play(&"carimbo")
	offer["button"].grab_focus()
	_sheet.queue_redraw()


# ---- a tinta ----


func _draw_sheet() -> void:
	UiStyle.draw_paper(_sheet, SHEET, UiStyle.PAPER, 61, Vector2(10, 14))
	var heading := UiStyle.title_font(0.7)
	_sheet.draw_string(heading, Vector2(SHEET.position.x, 96), Idioma.t("Loja"), HORIZONTAL_ALIGNMENT_CENTER, SHEET.size.x, 44, UiStyle.INK)
	_sheet.draw_line(Vector2(240, 112), Vector2(1040, 112), UiStyle.INK, 2.5)
	_line(UiStyle.typed_font(), Idioma.t("%d cinzas") % AshBank.held(), Vector2(LIST.position.x, 90), 230, 24, UiStyle.WAX)
	_line(heading, "Melhorias", LIST.position - Vector2(0, 28), LIST.size.x, 26, UiStyle.WAX)
	_line(heading, "Artefatos", Vector2(GRID.x, LIST.position.y - 28), CELL.x * COLUMNS, 26, UiStyle.WAX)
	for i in _offers.size():
		if _offers[i]["relic"]:
			_draw_relic(i)
		else:
			_draw_upgrade(i)
	_draw_notes()


# Nome, quantos níveis já tem e o preço do próximo, com pontilhado no meio.
func _draw_upgrade(index: int) -> void:
	var offer: Dictionary = _offers[index]
	var area: Rect2 = offer["button"].get_rect()
	var base := area.position.y + 36.0
	var font := UiStyle.title_font(0.5)
	var name := _title(offer)
	var font_size := Idioma.fit(font, name, 230, 25)
	_sheet.draw_string(font, Vector2(area.position.x, base), name, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, UiStyle.WAX if index == _marked else UiStyle.INK)
	var x := area.position.x + font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x + 12.0
	while x < area.position.x + 284.0:
		_sheet.draw_circle(Vector2(x, base - 5), 1.3, Color(UiStyle.INK, 0.5))
		x += 9.0
	_line(UiStyle.typed_font(), "%d/%d" % [AshBank.level(offer["id"]), AshBank.most(offer["id"])], Vector2(area.position.x + 292, base), 50, 20, UiStyle.INK)
	_line(UiStyle.typed_font(), _price_text(offer), Vector2(area.end.x - 90, base), 90, 22, _price_tone(offer), HORIZONTAL_ALIGNMENT_RIGHT)
	_sheet.draw_line(Vector2(area.position.x, area.end.y), area.end, Color(UiStyle.INK, 0.16), 1.0)


func _draw_relic(index: int) -> void:
	var offer: Dictionary = _offers[index]
	var area: Rect2 = offer["button"].get_rect()
	var mine := _price(offer) == 0
	_sheet.draw_texture_rect(offer["picture"], Rect2(area.position + Vector2((area.size.x - PIECE) / 2, 4), Vector2.ONE * PIECE), false, Color.WHITE if mine else Color(0.5, 0.45, 0.4, 0.85))
	_line(UiStyle.typed_font(), _price_text(offer), area.position + Vector2(0, 96), area.size.x, 18, _price_tone(offer), HORIZONTAL_ALIGNMENT_CENTER)
	if index == _marked:
		_sheet.draw_rect(area.grow(-4), UiStyle.WAX, false, 3.0)


func _price_text(offer: Dictionary) -> String:
	return Idioma.t("seu") if _price(offer) == 0 else str(_price(offer))


func _price_tone(offer: Dictionary) -> Color:
	return Color(UiStyle.INK, 0.45) if _price(offer) > AshBank.held() else UiStyle.INK


func _draw_notes() -> void:
	var offer: Dictionary = _offers[_marked]
	var left := LIST.position.x
	var width := SHEET.size.x - 80.0
	_sheet.draw_line(Vector2(left, NOTES), Vector2(left + width, NOTES), Color(UiStyle.INK, 0.6), 2.0)
	var name := _title(offer)
	if offer["relic"]:
		name += " · " + Idioma.t(Relics.TIER_NAMES[Relics.tier(offer["id"])])
	_line(UiStyle.title_font(0.7), name, Vector2(left, NOTES + 34), width, 25, UiStyle.INK, HORIZONTAL_ALIGNMENT_CENTER)
	var about := Relics.text(offer["id"]) if offer["relic"] else str(AshBank.UPGRADES[offer["id"]][1])
	_line(UiStyle.text_font(), about, Vector2(left, NOTES + 64), width, 22, UiStyle.INK, HORIZONTAL_ALIGNMENT_CENTER)
	var hint := "Vale a partir da próxima partida." if not offer["relic"] else "Comprado, ele passa a aparecer em baús e com rivais difíceis."
	var price := _price(offer)
	if price > AshBank.held():
		hint = Idioma.t("Faltam %d cinzas.") % (price - AshBank.held())
	elif price == 0:
		hint = "Já é seu."
	_line(UiStyle.typed_font(), hint, Vector2(left, NOTES + 94), width, 16, Color(UiStyle.INK, 0.7), HORIZONTAL_ALIGNMENT_CENTER)


func _line(font: Font, text: String, at: Vector2, width: float, font_size: int, tone: Color, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var shown := Idioma.t(text)
	_sheet.draw_string(font, at, shown, align, width, Idioma.fit(font, shown, width, font_size), tone)
