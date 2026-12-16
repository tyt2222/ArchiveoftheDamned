extends Node

# Autoload "CardLight": diz ao shader das cartas onde estão as duas luzes da mesa, o cursor e as velas.
# As cartas usam esses dois pontos para acender o relevo da própria arte.
const BASE := Vector2(1280.0, 720.0)
const OUT_OF_SIGHT := Vector2(-1000.0, -1000.0)


func _process(_delta: float) -> void:
	var scene := get_tree().current_scene
	if scene != null and scene.has_method("duel"):
		RenderingServer.global_shader_parameter_set("light_mouse", scene.game.get_mouse_position())
		scene = scene.duel()
	else:
		RenderingServer.global_shader_parameter_set("light_mouse", get_viewport().get_mouse_position())
	var candles = scene.get("_candles") if scene != null else null
	var spot := OUT_OF_SIGHT
	if is_instance_valid(candles) and candles is Control and candles.is_visible_in_tree():
		spot = candles.get_global_rect().get_center()
	RenderingServer.global_shader_parameter_set("light_candle", spot)
