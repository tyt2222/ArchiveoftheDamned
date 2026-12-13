class_name Mood
extends RefCounted

# O clima de cada tela: os três tons da mesa, a cor da penumbra e a cor das luzes.
# A madeira é sempre marrom; cada tela muda só o tom. Os rivais têm fundos próprios.
const GRADE := preload("res://scripts/table/table_grade.gdshader")
const PRESETS := {
	&"duelo": {"shadow": Color("170e08"), "mid": Color("5c3b25"), "high": Color("c8945e"), "ambient": Color(1.06, 0.95, 0.86), "lamp": Color(1.0, 0.66, 0.45)},
	&"mapa": {"shadow": Color("120d0a"), "mid": Color("4b3728"), "high": Color("b89a72"), "ambient": Color(1.02, 0.96, 0.9), "lamp": Color(1.0, 0.72, 0.5)},
	&"loja": {"shadow": Color("191007"), "mid": Color("664523"), "high": Color("d8a864"), "ambient": Color(1.08, 0.97, 0.82), "lamp": Color(1.0, 0.72, 0.45)},
	&"menu": {"shadow": Color("110a07"), "mid": Color("412a1b"), "high": Color("a87c54"), "ambient": Color(1.05, 0.95, 0.88), "lamp": Color(1.0, 0.72, 0.52)},
}


static func grade(kind: StringName, low := 0.04, high := 0.22) -> ShaderMaterial:
	var preset: Dictionary = PRESETS[kind]
	var material := ShaderMaterial.new()
	material.shader = GRADE
	material.set_shader_parameter("shadow_color", preset["shadow"])
	material.set_shader_parameter("mid_color", preset["mid"])
	material.set_shader_parameter("high_color", preset["high"])
	material.set_shader_parameter("low", low)
	material.set_shader_parameter("high", high)
	return material


# Fundo próprio de um rival: a textura já vem em cinza, com o brilho de 0 a 1.
static func rival_grade(enemy: EnemyData) -> ShaderMaterial:
	var material := grade(&"duelo", 0.0, 1.0)
	material.set_shader_parameter("shadow_color", enemy.table_shadow)
	material.set_shader_parameter("mid_color", enemy.table_mid)
	material.set_shader_parameter("high_color", enemy.table_high)
	return material


static func light(table_light: TableLight, kind: StringName) -> void:
	table_light.set_mood(PRESETS[kind]["ambient"], PRESETS[kind]["lamp"])


# O fundo, por trás de uma cena que desenha o resto por cima (mapa, loja).
static func backdrop(texture: Texture2D, kind: StringName, low := 0.04, high := 0.22) -> TextureRect:
	var back := TextureRect.new()
	back.texture = texture
	back.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	back.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.position = Vector2(-24, -24)
	back.size = Vector2(1328, 768)
	back.show_behind_parent = true
	back.material = grade(kind, low, high)
	return back
