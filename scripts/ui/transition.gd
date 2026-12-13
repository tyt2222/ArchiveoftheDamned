extends CanvasLayer

# Autoload "Transition": a luz apaga, a cena troca, a luz volta.
const FADE_OUT := 0.25
const FADE_IN := 0.35

var _veil := ColorRect.new()
var _busy := false


func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	_veil.color = Color(0.02, 0.01, 0.0, 0.0)
	_veil.size = Vector2(1280, 720)
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_veil)


func to(path: String) -> void:
	_run(func() -> void: get_tree().change_scene_to_file(TableStage.route(path)))


func reload() -> void:
	_run(func() -> void: get_tree().reload_current_scene())


func _run(change: Callable) -> void:
	if _busy:
		return
	_busy = true
	_veil.mouse_filter = Control.MOUSE_FILTER_STOP
	var out := create_tween()
	out.tween_property(_veil, "color:a", 1.0, FADE_OUT)
	await out.finished
	change.call()
	await get_tree().process_frame
	await get_tree().process_frame
	var back := create_tween()
	back.tween_property(_veil, "color:a", 0.0, FADE_IN)
	await back.finished
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_busy = false
