class_name SpellShow
extends Control

# A magia ou a armadilha em cena, igual para os dois lados: a carta vai ao centro, diz quem a usou e o que ela faz,
# espera a leitura (um clique adianta), abre espaço para agir à vista de todos e só então queima.
signal _waited

const MIDDLE := Vector2(640, 300)
const ACT_AT := Vector2(640, 78) # de onde ela age: acima das gavetas do rival, sem cobrir nenhuma carta
const SHOW_SCALE := 0.42
const ACT_SCALE := 0.27
const SPELL_TIME := 3.0
const TRAP_TIME := 2.0
const DIM := 0.5

var waiting := false
var card: CardSprite
var _b: BattleScene
var _shade := ColorRect.new()
var _texts := Control.new()
var _wait: Tween


func _init(battle_scene: BattleScene, data: CardData, heading: String) -> void:
	_b = battle_scene
	z_index = 8 # acima das etiquetas do alto da tela
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shade.color = Color(0, 0, 0, DIM)
	_shade.size = Vector2(1280, 720)
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shade.modulate.a = 0.0
	add_child(_shade)
	_texts.modulate.a = 0.0
	_texts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_texts)
	var half := CardFace.SIZE.y * SHOW_SCALE / 2
	_write(heading, MIDDLE.y - half - 92, 24, Color("f3e3bd"))
	_write(Idioma.t(data.title), MIDDLE.y - half - 64, 42, Color("ffd35a"))
	_write(data.effects_text(), MIDDLE.y + half + 12, 26, Color("f3e3bd"))
	_write(Idioma.t("clique para seguir"), MIDDLE.y + half + 92, 16, Color("f3e3bd", 0.6))


func _write(text: String, y: float, font_size: int, color: Color) -> void:
	var label := Label.new()
	label.text = text
	label.position = Vector2(MIDDLE.x - 330, y)
	label.size.x = 660
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_override("font", UiStyle.title_font(0.5))
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 8)
	_texts.add_child(label)


# A carta sai de onde estava e cresce até o centro.
func open(data: CardData, from: Vector2, turn: float, from_scale: float) -> void:
	card = _b._make_card(self, data, from, -1, turn, from_scale)
	card.lift = 0.6
	card._shadow.visible = false # em cena ela não projeta sombra
	var rise := create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	rise.tween_property(card, "position", MIDDLE - CardFace.SIZE / 2, 0.4)
	rise.tween_property(card, "scale", Vector2.ONE * SHOW_SCALE, 0.4)
	rise.tween_property(card, "rotation", 0.0, 0.4)
	rise.tween_property(_shade, "modulate:a", 1.0, 0.3).set_trans(Tween.TRANS_SINE)
	rise.tween_property(_texts, "modulate:a", 1.0, 0.3).set_trans(Tween.TRANS_SINE)
	await rise.finished


# O tempo de ler. Um clique ou a barra de espaço adianta (ver skip).
func hold(seconds: float) -> void:
	waiting = true
	_wait = create_tween()
	_wait.tween_interval(seconds)
	_wait.tween_callback(skip)
	await _waited


func skip() -> void:
	if not waiting:
		return
	waiting = false
	_wait.kill()
	_waited.emit()


# Sobe e encolhe, e a mesa volta a clarear: o que ela faz acontece com a carta ainda à vista.
func step_aside() -> void:
	var leave := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	leave.tween_property(card, "position", ACT_AT - CardFace.SIZE / 2, 0.4)
	leave.tween_property(card, "scale", Vector2.ONE * ACT_SCALE, 0.4)
	leave.tween_property(_shade, "modulate:a", 0.0, 0.4)
	leave.tween_property(_texts, "modulate:a", 0.0, 0.2)
	await leave.finished


func close() -> void:
	_b._sfx.play(&"queimar")
	card.burn_away(0.9)
	Embers.burst(_b, ACT_AT, CardFace.SIZE * ACT_SCALE, 0.0)
	var gone := create_tween()
	gone.tween_interval(0.5)
	await gone.finished
	get_tree().create_timer(0.6, false).timeout.connect(queue_free)
