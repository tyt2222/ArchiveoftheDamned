class_name CardFaces
extends Node

# Desenha cada face uma única vez numa textura e a reaproveita.
var _cache := {}


func texture(card: CardData, hp := -1, atk_bonus := 0) -> Texture2D:
	if card != null:
		Collection.see(card.id) # desenhada na tela, entra no livro
	# Ataque e custo entram na chave: pedras e o modo infinito mudam os números da mesma carta.
	var key := "verso" if card == null else "%s:%d:%d:%d:%d" % [card.id, card.hp if hp < 0 else hp, atk_bonus, card.atk, card.cost]
	if not _cache.has(key):
		var viewport := SubViewport.new()
		viewport.size = Vector2i(CardFace.SIZE)
		viewport.transparent_bg = true
		viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		add_child(viewport)
		var face := CardFace.new()
		face.card = card
		face.hp = hp
		face.atk_bonus = atk_bonus
		viewport.add_child(face)
		_cache[key] = viewport
	return _cache[key].get_texture()
