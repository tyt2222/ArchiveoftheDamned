extends CanvasLayer

# Autoload "FinalLook": passa o mesmo acabamento por cima do jogo inteiro, menus incluídos.
const SHADER := preload("res://scripts/ui/final_look.gdshader")


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	var glass := ColorRect.new()
	glass.size = Vector2(1280, 720)
	glass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var material := ShaderMaterial.new()
	material.shader = SHADER
	glass.material = material
	add_child(glass)
