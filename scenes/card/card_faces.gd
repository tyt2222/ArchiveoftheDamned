class_name CardFaces
extends Node

# Desenha cada face uma única vez numa textura e a reaproveita.
var _cache := {}


func texture(card: CardData, hp := -1, atk_bonus := 0) -> Texture2D:
	var key := "verso" if card == null else "%s:%d:%d" % [card.id, card.hp if hp < 0 else hp, atk_bonus]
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
