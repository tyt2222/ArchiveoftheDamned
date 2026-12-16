class_name AshShop
extends TableCorner

# A loja do menu: num canto da mesa, cada melhoria permanente é uma carta. A escolhida se ergue e mostra o que faz, quantos
# níveis já tem e o preço do próximo. Comprar é segurar o botão.
signal closed

# O desenho de cada melhoria: [arquivo, só o traço, pedaço].
const PICTURES := {
	&"bolso": ["res://art/loja/fragmentos.png", false, Rect2(0, 0, 256, 256)],
	&"guardada": ["res://art/mapa/olho.png", true, Rect2()],
	&"fregues": ["res://art/mapa/balanca.png", true, Rect2()],
	&"faro": ["res://art/mapa/bau.png", true, Rect2()],
	&"heranca": ["res://art/acessorios/icones/anel_ouro.png", false, Rect2()],
}

var _ids: Array = AshBank.UPGRADES.keys()
var _faces: Array = []


func _init(sfx: Sfx, table: MenuTable) -> void:
	super(sfx, table, 1, HoldButton.new("Comprar", Color("c08a3c")))
	for i in _ids.size():
		_steps.append(_add_upgrade.bind(i))
	_steps.append(_rehearse)
	(_main as HoldButton).held.connect(_purchase)
	_hud.draw.connect(_draw_hud)


func _left() -> void:
	closed.emit()


func _add_upgrade(index: int) -> void:
	var id: StringName = _ids[index]
	var face := TableFace.new()
	var picture: Array = PICTURES[id]
	face.heading = AshBank.UPGRADES[id][0]
	face.body = AshBank.UPGRADES[id][1]
	face.picture = load(picture[0])
	face.inked = picture[1]
	face.region = picture[2]
	_faces.append(face)
	_write_face(index)
	_put_in_row(face, index, _ids.size())


func _write_face(index: int) -> void:
	var id: StringName = _ids[index]
	var price := AshBank.upgrade_price(id)
	_faces[index].pips = Vector2i(AshBank.level(id), AshBank.most(id))
	_faces[index].foot = str(price) if price > 0 else ""
	_faces[index].foot_tone = CardFace.WAX if price <= AshBank.held() else Color(CardFace.INK, 0.45)


func _chose() -> void:
	super()
	if chosen >= 0:
		var price := AshBank.upgrade_price(_ids[chosen])
		_main.disabled = price == 0 or price > AshBank.held()


func _purchase() -> void:
	if _leaving or chosen < 0 or not AshBank.buy_upgrade(_ids[chosen]):
		return
	_sfx.play(&"carimbo")
	for i in _ids.size(): # o que sobrou pode não pagar mais as outras
		_write_face(i)
		refresh(_faces[i])
	_chose()
	_hud.queue_redraw()


func _draw_hud() -> void:
	var text := Idioma.t("%d cinzas") % AshBank.held()
	if chosen >= 0:
		var price := AshBank.upgrade_price(_ids[chosen])
		if price == 0:
			text += "  ·  " + Idioma.t("Já é seu.")
		elif price > AshBank.held():
			text += "  ·  " + Idioma.t("Faltam %d cinzas.") % (price - AshBank.held())
	_chalk(text, 710, 24)
