class_name HoldButton
extends PaperButton

# Etiqueta que só vale segurada: a cera escorre por dentro dela e, quando enche, dispara.
signal held

const HOLD_TIME := 1.2
const DRAIN_TIME := 0.35 # soltou antes: a cera volta depressa
const TAP := 0.16 # um clique curto já mostra um pouco, para se entender que é de segurar
const INSET := Vector2(6, 5)

var _progress := 0.0
var _done := false
var _wax := Control.new()


func _init(label := "", tone := UiStyle.PAPER, ink := UiStyle.INK, font_size := 22) -> void:
	super(label, tone, ink, font_size)
	_wax.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wax.draw.connect(_draw_wax)
	_back.add_child(_wax) # por cima do papel e por baixo do texto
	button_down.connect(func() -> void: _done = false)
	button_up.connect(func() -> void:
		if not _done:
			_progress = maxf(_progress, TAP))


func _process(delta: float) -> void:
	var holding := not _done and get_draw_mode() in [DRAW_PRESSED, DRAW_HOVER_PRESSED]
	var before := _progress
	if holding:
		_progress = minf(_progress + delta / HOLD_TIME, 1.0)
		if _progress >= 1.0:
			_done = true
			held.emit()
	elif not _done:
		_progress = move_toward(_progress, 0.0, delta / DRAIN_TIME)
	# Treme cada vez mais perto do fim.
	rotation = sin(Time.get_ticks_msec() * 0.06) * 0.018 * _progress if holding else 0.0
	pivot_offset = size / 2
	if _progress != before:
		_wax.queue_redraw()


func _draw_wax() -> void:
	if _progress <= 0.0:
		return
	var area := Rect2(INSET + (PRESSED if is_pressed() else Vector2.ZERO), size - INSET * 2.0)
	var edge := area.position.x + area.size.x * _progress
	var points := PackedVector2Array([area.position])
	# A frente ondula, como líquido; encostada no fim, fica reta.
	var wave := 4.0 * (1.0 - _progress)
	for i in 9:
		var t := i / 8.0
		var x := edge + sin(t * 9.0 + Time.get_ticks_msec() * 0.012) * wave
		points.append(Vector2(clampf(x, area.position.x + 1.0, area.end.x), area.position.y + area.size.y * t))
	points.append(Vector2(area.position.x, area.end.y))
	_wax.draw_colored_polygon(points, Color(UiStyle.WAX, 0.6))
