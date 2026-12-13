extends Node

# Autoload: troca o cursor do sistema pelo de papel e tinta. A imagem vem em 64 px e é
# reduzida conforme a janela, para ter o mesmo tamanho na mesa em qualquer tela.
const SHAPES := {
	Input.CURSOR_ARROW: "seta",
	Input.CURSOR_POINTING_HAND: "mao",
	Input.CURSOR_HELP: "ajuda",
	Input.CURSOR_DRAG: "arrasto",
	Input.CURSOR_CAN_DROP: "arrasto",
	Input.CURSOR_BUSY: "seta",
}
const BASE := Vector2(1280, 720)
const HOTSPOT := Vector2(5, 5) # a ponta, na imagem de 64 px
const SIZE := 34.0 # lado do cursor numa janela de 1280x720

const GLOW_PAD := 16 # margem, em pixels da imagem de 64, para o brilho caber em volta do cursor
const GLOW_COLOR := Color(1.0, 0.82, 0.42)

# Brilho quente em volta do cursor, para avisar que há algo a fazer ali (uma carta que pode ser jogada).
var glow := false:
	set(value):
		if value == glow:
			return
		glow = value
		_apply()
var _images := {}


func _ready() -> void:
	for shape: int in SHAPES:
		var name: String = SHAPES[shape]
		if not _images.has(name):
			_images[name] = (load("res://art/cursor/%s.png" % name) as Texture2D).get_image()
	get_window().size_changed.connect(_apply)
	_apply()


func _apply() -> void:
	var window := get_window()
	var factor := clampf(minf(window.size.x / BASE.x, window.size.y / BASE.y), 0.75, 2.5)
	var side := int(round(SIZE * factor))
	for shape: int in SHAPES:
		var image: Image = _images[SHAPES[shape]].duplicate()
		var hotspot := HOTSPOT
		var span := 64
		if glow:
			image = _with_glow(image)
			hotspot += Vector2(GLOW_PAD, GLOW_PAD)
			span += GLOW_PAD * 2
		var pixels := int(round(side * span / 64.0))
		image.resize(pixels, pixels, Image.INTERPOLATE_LANCZOS)
		Input.set_custom_mouse_cursor(ImageTexture.create_from_image(image), shape as Input.CursorShape, hotspot * side / 64.0)


# O cursor sobre um halo que esmaece para fora.
func _with_glow(cursor: Image) -> Image:
	var span := 64 + GLOW_PAD * 2
	var halo := Image.create(span, span, false, Image.FORMAT_RGBA8)
	var center := Vector2(span, span) / 2.0 - Vector2(6, 6) # o corpo do cursor fica um pouco acima do centro
	var radius := span * 0.5
	for y in span:
		for x in span:
			var strength := pow(clampf(1.0 - Vector2(x, y).distance_to(center) / radius, 0.0, 1.0), 2.0) * 0.55
			halo.set_pixel(x, y, Color(GLOW_COLOR.r, GLOW_COLOR.g, GLOW_COLOR.b, strength))
	halo.blend_rect(cursor, Rect2i(0, 0, 64, 64), Vector2i(GLOW_PAD, GLOW_PAD))
	return halo
