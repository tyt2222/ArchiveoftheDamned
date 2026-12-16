class_name HandVariant
extends RefCounted

# Variação das mãos dos NPCs genéricos: todos usam o modelo do garoto, mas cada duelo sorteia tom de pele, tamanho
# (quase sempre maior que o do garoto) e, de vez em quando, um ou dois anéis. Os chefes não usam isto.

# Tons de pele: a cor média (sRGB) da pele, o quanto ela brilha (rough, menor é mais brilhante) e o contraste do relevo.
# Pele escura precisa de mais brilho e contraste para se ler como pele escura e não como mão mal iluminada.
const SKIN_TONES: Array[Dictionary] = [
	{"tone": Color(0.76, 0.58, 0.47), "rough": 0.6, "specular": 0.25, "contrast": 1.0}, # o tom do garoto
	{"tone": Color(0.90, 0.79, 0.73), "rough": 0.6, "specular": 0.25, "contrast": 1.0}, # pálido
	{"tone": Color(0.76, 0.65, 0.53), "rough": 0.6, "specular": 0.25, "contrast": 1.0}, # claro, oliváceo
	{"tone": Color(0.85, 0.73, 0.60), "rough": 0.6, "specular": 0.25, "contrast": 1.0}, # asiático oriental, claro e amarelado
	{"tone": Color(0.72, 0.58, 0.43), "rough": 0.62, "specular": 0.22, "contrast": 1.05}, # asiático, tostado
	{"tone": Color(0.60, 0.43, 0.33), "rough": 0.68, "specular": 0.18, "contrast": 1.1}, # indígena, marrom avermelhado
	{"tone": Color(0.64, 0.48, 0.38), "rough": 0.65, "specular": 0.2, "contrast": 1.05}, # pardo
	{"tone": Color(0.54, 0.39, 0.30), "rough": 0.7, "specular": 0.16, "contrast": 1.15}, # sul-asiático
	{"tone": Color(0.44, 0.31, 0.24), "rough": 0.7, "specular": 0.18, "contrast": 1.25}, # negro, pele parda escura
	{"tone": Color(0.34, 0.24, 0.19), "rough": 0.7, "specular": 0.18, "contrast": 1.35}, # negro, pele marrom escura
	{"tone": Color(0.25, 0.18, 0.15), "rough": 0.7, "specular": 0.17, "contrast": 1.45}, # negro, pele retinta
	{"tone": Color(0.72, 0.66, 0.54), "rough": 0.6, "specular": 0.22, "contrast": 1.0}, # amarelado, doente
]
const SIZE_RANGE := Vector2(1.0, 1.25) # fator sobre o model_scale do perfil
const RINGS := ["anel_ouro", "anel_prata"] # os que um Estranho pode usar
const RING_CHANCE := 0.12 # chance de a mão ter algum anel; com anel, 20% de ter dois


# As posições dos acessórios, feitas no editor (tools/maos/editor_acessorios.gd), ficam ao lado das juntas da mão.
static func load_slots(profile: HandProfile) -> Dictionary:
	if profile.joints_3d == null:
		return {}
	var path := profile.joints_3d.resource_path.get_base_dir().path_join("acessorios.json")
	if not FileAccess.file_exists(path):
		return {}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary else {}


# Todo anel tem o mesmo furo e o mesmo eixo: a mão guarda uma marca por dedo para cada tipo de peça, e não por modelo.
static func kind_of(accessory: String) -> String:
	if accessory.begins_with("anel") or accessory.begins_with("sinete"):
		return "anel"
	return "dedal" if accessory.begins_with("dedal") else "pulso"


static func apply(profile: HandProfile, rng: RandomNumberGenerator = null) -> void:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	profile.skin_look = SKIN_TONES[rng.randi() % SKIN_TONES.size()]
	profile.model_scale *= rng.randf_range(SIZE_RANGE.x, SIZE_RANGE.y)
	var items: Array = []
	var marks: Dictionary = load_slots(profile).get("itens", {}).get("anel", {})
	if not marks.is_empty() and rng.randf() < RING_CHANCE:
		var used: Array = []
		for i in (2 if rng.randf() < 0.2 else 1):
			var name: String = RINGS[rng.randi() % RINGS.size()]
			var fingers: Array = marks.keys().filter(func(f: String) -> bool: return not used.has(f))
			if fingers.is_empty():
				continue
			var finger: String = fingers[rng.randi() % fingers.size()]
			used.append(finger)
			items.append({"name": name, "finger": StringName(finger)})
	profile.accessories = items
