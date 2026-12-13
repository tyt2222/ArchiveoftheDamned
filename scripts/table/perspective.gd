extends Node

# Autoload "Perspective": no duelo, a mesa é vista de uma câmera baixa, como um plano que foge para o fundo.
# A cena continua sendo desenhada de cima, como sempre; uma camada por cima reprojeta a imagem pronta, e o mouse
# faz o caminho inverso: o ponto da tela vira o ponto da mesa e é entregue ao jogo, que não sabe da diferença.
const BASE := Vector2(1280.0, 720.0)
# Onde os quatro cantos da mesa caem na tela: perto (embaixo) quase a largura toda, longe (em cima) mais estreito.
const NEAR_Y := 726.0
const NEAR_OUT := 36.0 # o quanto a borda de baixo passa dos lados da tela
const FAR_Y := 110.0
const FAR_WIDTH := 0.5 # largura do fundo em relação à de baixo

var _layer := CanvasLayer.new()
var _rect := ColorRect.new()
var _g: Array = [] # a matriz 3x3 da tela para a mesa, por linhas
var _injecting := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_g = _solve([
		[Vector2(-NEAR_OUT, NEAR_Y), Vector2(0, 720)],
		[Vector2(BASE.x + NEAR_OUT, NEAR_Y), Vector2(1280, 720)],
		[Vector2(BASE.x * 0.5 + (BASE.x + NEAR_OUT * 2.0) * 0.5 * FAR_WIDTH, FAR_Y), Vector2(1280, 0)],
		[Vector2(BASE.x * 0.5 - (BASE.x + NEAR_OUT * 2.0) * 0.5 * FAR_WIDTH, FAR_Y), Vector2(0, 0)],
	])
	_layer.layer = 10
	_rect.size = BASE
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var material := ShaderMaterial.new()
	material.shader = load("res://scripts/table/perspective.gdshader")
	material.set_shader_parameter("G", Basis(Vector3(_g[0], _g[3], _g[6]), Vector3(_g[1], _g[4], _g[7]), Vector3(_g[2], _g[5], 1.0)))
	_rect.material = material
	_layer.add_child(_rect)
	_layer.visible = false
	add_child(_layer)
	# O mouse só chega ao jogo depois de passar por aqui: este nó fica por último, e por isso é o primeiro a ver o evento.
	get_tree().root.child_entered_tree.connect(func(_node: Node) -> void: get_tree().root.move_child.call_deferred(self, -1))


func active() -> bool:
	var scene := get_tree().current_scene
	if scene == null or DisplayServer.get_name() == "headless":
		return false
	var path := scene.scene_file_path
	return path.contains("battle") or path.contains("tutorial")


func _process(_delta: float) -> void:
	_layer.visible = active()


func _input(event: InputEvent) -> void:
	if _injecting or not event is InputEventMouse or not active() or Settings.is_open():
		return
	var copy: InputEventMouse = event.duplicate()
	var at := to_table(event.position)
	copy.position = at
	copy.global_position = at
	if copy is InputEventMouseMotion:
		(copy as InputEventMouseMotion).relative = (event as InputEventMouseMotion).relative
	get_viewport().set_input_as_handled()
	_inject.call_deferred(copy)


func _inject(event: InputEvent) -> void:
	_injecting = true
	get_viewport().push_input(event, true)
	_injecting = false


# O ponto da tela (de 1280x720) e o ponto da mesa que está ali.
func to_table(screen: Vector2) -> Vector2:
	var z: float = _g[6] * screen.x + _g[7] * screen.y + 1.0
	return Vector2((_g[0] * screen.x + _g[1] * screen.y + _g[2]) / z, (_g[3] * screen.x + _g[4] * screen.y + _g[5]) / z)


# Os oito coeficientes que levam quatro pontos de origem a quatro de destino (cada par é [origem, destino]).
func _solve(pairs: Array) -> Array:
	var m: Array = []
	for pair in pairs:
		var p: Vector2 = pair[0]
		var q: Vector2 = pair[1]
		m.append([p.x, p.y, 1.0, 0.0, 0.0, 0.0, -q.x * p.x, -q.x * p.y, q.x])
		m.append([0.0, 0.0, 0.0, p.x, p.y, 1.0, -q.y * p.x, -q.y * p.y, q.y])
	for col in 8:
		var pivot := col
		for row in range(col + 1, 8):
			if absf(m[row][col]) > absf(m[pivot][col]):
				pivot = row
		var swap: Array = m[col]
		m[col] = m[pivot]
		m[pivot] = swap
		var lead: float = m[col][col]
		for k in 9:
			m[col][k] /= lead
		for row in 8:
			if row != col:
				var factor: float = m[row][col]
				for k in 9:
					m[row][k] -= factor * m[col][k]
	var h: Array = []
	for row in 8:
		h.append(m[row][8])
	return h
