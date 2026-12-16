class_name CardFx
extends RefCounted

# O brilho desenhado por cima da carta: o vento do Pião e as magias da Mercenária.
# As outras habilidades mudam a própria carta (osso, sangue e as matérias em card.gdshader).
const SHADER := preload("res://scenes/battle/vfx/card_fx.gdshader")
const MODES := {&"giro": 0, &"marca": 1, &"municao": 2}
const SECONDS := {&"giro": 0.8, &"marca": 1.1, &"municao": 0.7}
const AREA := Vector2(520, 700)


# Mostra o efeito sobre a carta em `center`. Devolve quando termina.
static func play(host: Node, center: Vector2, kind: StringName, card_scale := 1.0) -> void:
	if not MODES.has(kind):
		return
	var rect := ColorRect.new()
	var material := ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter("mode", MODES[kind])
	material.set_shader_parameter("seed", randf() * 40.0)
	material.set_shader_parameter("card_uv_size", Vector2(300.0 * card_scale, 420.0 * card_scale) / (AREA * card_scale) * 0.78)
	rect.material = material
	rect.size = AREA * card_scale
	rect.position = center - rect.size / 2
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.z_index = 6
	host.add_child(rect)
	var seconds: float = SECONDS[kind]
	var tween := rect.create_tween()
	tween.tween_method(func(value: float) -> void: material.set_shader_parameter("t", value), 0.0, 1.0, seconds)
	await tween.finished
	rect.queue_free()


# Qual brilho uma magia usa, pelo que ela faz.
static func kind_of(card: CardData) -> StringName:
	for effect in card.effects:
		if effect is EffectMark:
			return &"marca"
		if effect is EffectAmmo:
			return &"municao"
	return &""
