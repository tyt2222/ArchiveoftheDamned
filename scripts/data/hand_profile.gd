class_name HandProfile
extends Resource

# A arte de uma mão e o jeito dela se mexer. Os valores de fábrica são os da mão do tutorial.
@export_group("Arte")
@export var texture: Texture2D
@export var pointing: Texture2D # opcional, no mesmo enquadramento
@export_file("*.glb") var model_path := "" # mão 3D (opcional): com ela, o duelo usa a HandRig3D
var model: PackedScene: # só entra na memória quando alguém pede: o mapa lê o nome do rival sem carregar a mão dele
	get:
		if model == null and model_path != "":
			model = load(model_path)
		return model
@export var joints_3d: JSON # as juntas do modelo, de tools/maos/editor_mao.gd
@export var model_scale := 1.0 # 3D: tamanho em relação ao padrão, só para casos especiais (criança, mulher, brutamontes)
@export var accessories: Array = [] # 3D: anéis e outros enfeites presos a um dedo: {"name": "anel_ouro", "finger": &"anelar"}; as posições vêm do acessorios.json da mão
@export var strings := false # 3D: fios de marionete presos à mão, saindo pelo alto da tela (PuppetStrings); só enfeite
@export var vary := false # 3D: NPC genérico, sorteia tom de pele, tamanho e anéis a cada duelo (HandVariant)
@export var skin_look: Dictionary = {} # 3D: tom de pele próprio (shader hand_skin): {"tone": Color, "rough": float, "contrast": float}; vale mais que skin_tint
@export var skin_tint := Color.WHITE # 3D: multiplica a cor do modelo (para igualar o tom de pele entre mãos)
@export var point_tip := Vector2(578, 1625) # ponta do indicador na imagem apontando
@export var arm_base := Vector2(440, 150)
@export var wrist := Vector2(510, 1060)
@export var tip := Vector2(532, 1635) # ponta do dedo médio: é a posição do nó
# Base, meio e ponta de cada dedo: polegar, indicador, médio, anelar, mínimo.
@export var joints := PackedVector2Array([
	Vector2(668, 1245), Vector2(728, 1298), Vector2(772, 1362),
	Vector2(592, 1335), Vector2(622, 1458), Vector2(652, 1598),
	Vector2(515, 1352), Vector2(524, 1478), Vector2(532, 1635),
	Vector2(434, 1340), Vector2(422, 1452), Vector2(414, 1595),
	Vector2(362, 1300), Vector2(326, 1384), Vector2(308, 1495),
])

@export_group("Movimento")
@export var style: StringName # tique próprio; ver HandRig
@export var move_stiffness := 110.0 # a mola que leva o braço até o destino
@export var move_damping := 16.0
@export var return_stiffness := 0.0 # mola só para a volta ao descanso; 0 usa a mesma
@export var return_damping := 0.0
@export var jerk := 0.0 # anda aos trancos: segundos entre um tranco e outro
@export var tempo := 1.0 # multiplica as pausas ao comprar e jogar
@export var linger := 0.0 # quanto demora em cima da carta que baixou
@export var slap_force := 1.0

@export_group("Dedos")
@export var finger_stiffness := 130.0
@export var finger_damping := 11.0
@export var limp_finger := -1 # um dedo que pende, quase solto
@export var finger_limits := PackedFloat32Array() # 3D: por dedo (polegar a mínimo), fração da dobra; vazio = todos inteiros
@export var curl_limit := 1.0 # 3D: fração do ângulo de dobra dos dedos (modelos de dedos curtos e abertos fecham torto com a dobra inteira)
@export var straighten := 0.0 # 3D: quanto o leque em repouso é desfeito (0 a 1), para dedos que já saem tortos para o lado
@export var close_fingers := 0.0 # 3D: quanto os dedos se alinham ao agarrar, para modelos de dedos abertos (0 a 1)
@export var breath := Vector2(10, 15)
@export var breath_rate := Vector2(0.7, 1.15)
@export var drum_every := Vector2(5, 10) # intervalo da batucada; zero desliga
@export var tremor := 0.0
