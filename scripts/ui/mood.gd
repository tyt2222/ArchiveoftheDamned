class_name Mood
extends RefCounted

# O clima de cada tela: os três tons da mesa, a cor da penumbra e a cor das luzes.
# Sombras frias, verde-azuladas; o que a luz alcança puxa para o vermelho.
const GRADE := preload("res://scripts/ui/table_grade.gdshader")
const ENGRAVING := preload("res://scripts/ui/engraving.gdshader")
const PRESETS := {
	&"duelo": {"shadow": Color("142420"), "mid": Color("4a7a6e"), "high": Color("d09a68"), "ambient": Color(0.8, 1.08, 1.05), "lamp": Color(1.0, 0.56, 0.4)},
	&"mapa": {"shadow": Color("121c24"), "mid": Color("456a7a"), "high": Color("c2b394"), "ambient": Color(0.82, 1.0, 1.15), "lamp": Color(1.0, 0.7, 0.48)},
	&"loja": {"shadow": Color("1e180c"), "mid": Color("6a6238"), "high": Color("dcb070"), "ambient": Color(1.05, 1.0, 0.82), "lamp": Color(1.0, 0.72, 0.45)},
	&"menu": {"shadow": Color("121e1c"), "mid": Color("3c6058"), "high": Color("b09070"), "ambient": Color(0.85, 1.05, 1.05), "lamp": Color(1.0, 0.72, 0.52)},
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


# Gravura para as imagens pintadas (mãos, balança), para combinarem com o logo.
# `low` e `high`: brilho da imagem que vira tinta cheia e papel limpo.
static func engraving(low: float, high: float, paper := Color(0.89, 0.8, 0.62), spacing := 11.0) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = ENGRAVING
	material.set_shader_parameter("low", low)
	material.set_shader_parameter("high", high)
	material.set_shader_parameter("paper", paper)
	material.set_shader_parameter("spacing", spacing)
	return material
