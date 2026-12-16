class_name Relics
extends RefCounted

# As relíquias: acessórios que o jogador usa na própria mão, até três por vez. O id é o nome do modelo em art/acessorios.
# O que cada uma faz está em BattleManager (durante o duelo) e em RunState (fora dele).
const MAX := 3
const TIER_NAMES := ["", "Comum", "Forte", "Rara", "Lendária"]
const TIER_WEIGHTS := [0, 60, 30, 10, 3] # a chance de cada nível quando uma relíquia é sorteada
const SLOT_FINGERS: Array[StringName] = [&"anelar", &"indicador", &"polegar"] # o dedo de cada um dos três lugares
# id -> [nome, efeito, nível de força (1 comum, 2 forte, 3 rara, 4 lendária)]. O nível vem de quanto ela soma às vitórias em tests/sim_balance.gd.
const ALL := {
	&"anel_ouro": ["Anel de ouro", "Você começa o duelo com duas velas acesas.", 1],
	&"anel_prata": ["Anel de prata", "A sua mão inicial vem com pelo menos 3 lembranças.", 1],
	&"anel_cobre_martelado": ["Anel martelado", "A sua primeira lembrança destruída volta para a mão.", 1],
	&"anel_cobre_torcido": ["Anel trançado", "A primeira lembrança que você joga ganha +1 de ataque e +1 de vida.", 3],
	&"anel_cobre_velho": ["Anel azinhavrado", "Quem destrói uma lembrança sua em combate leva 1 de dano.", 4],
	&"anel_ferro": ["Anel de ferro", "O primeiro ataque do rival causa 2 a menos.", 3],
	&"anel_prego": ["Prego torto", "Os seus ataques diretos na mão do rival causam +1.", 2],
	&"sinete_fechadura": ["Sinete da fechadura", "Cada rival vencido deixa 1 fragmento a mais.", 1],
	&"sinete_olho": ["Sinete do olho", "Você vê as cartas de costas do rival.", 2],
	&"dedal_prata": ["Dedal de prata", "Nenhum golpe fecha mais de um dedo seu.", 1],
	&"dedal_latao": ["Dedal de latão", "O seu primeiro descarte do duelo compra 1 carta.", 1],
	&"dedal_ferro": ["Dedal de ferro", "O primeiro dano na sua mão é 2 menor.", 2],
	&"fita_no": ["Fita com nó", "Fechar um dedo por vontade própria compra 3 cartas em vez de 2.", 1],
	&"fita_laco": ["Fita com laço", "A primeira lembrança que você joga evolui um turno antes.", 2],
	&"corrente_ferro": ["Corrente de ferro", "Com três dedos ou menos, as suas cartas têm +1 de ataque.", 3],
	&"corrente_chave": ["Corrente com chave", "Cada baú traz 2 fragmentos a mais.", 1],
	&"corrente_cadeado": ["Corrente com cadeado", "As suas cartas em defesa levam 1 a menos de dano em combate.", 2],
	&"atadura_limpa": ["Atadura limpa", "A sua mão cura 1 a cada 3 turnos seus.", 3],
	&"atadura_sangue": ["Atadura com sangue", "Quando um dedo seu se fecha, você compra 1 carta.", 2],
	&"atadura_velha": ["Atadura velha", "Cada dedo seu aguenta 4 de dano em vez de 3.", 3],
}


static func title(id: StringName) -> String:
	return ALL[id][0]


static func text(id: StringName) -> String:
	return ALL[id][1]


static func tier(id: StringName) -> int:
	return ALL[id][2]


static func on_wrist(id: StringName) -> bool:
	return HandVariant.kind_of(id) == "pulso"


# Sorteia uma que o jogador ainda não usa: primeiro o nível, depois a peça. Vazio se ele já tem todas de todos os níveis.
# `pool`: as que podem sair; as da run são as liberadas na loja do menu (AshBank.relic_pool).
static func roll(rng: RandomNumberGenerator, owned: Array, pool := ALL.keys()) -> StringName:
	var by_tier := {}
	var total := 0
	for id: StringName in pool:
		if not owned.has(id):
			if not by_tier.has(tier(id)):
				by_tier[tier(id)] = []
				total += TIER_WEIGHTS[tier(id)]
			by_tier[tier(id)].append(id)
	var left := rng.randf() * total
	for level: int in by_tier:
		left -= TIER_WEIGHTS[level]
		if left <= 0.0:
			return by_tier[level][rng.randi_range(0, by_tier[level].size() - 1)]
	return &""


# Para usar `id`, uma destas precisa sair. Vazio: há lugar. No pulso só cabe uma peça.
static func swaps(id: StringName, owned: Array) -> Array:
	if on_wrist(id):
		for other: StringName in owned:
			if on_wrist(other):
				return [other]
	return owned.duplicate() if owned.size() >= MAX else []


# As relíquias na forma que a mão entende (HandProfile.accessories). Cada lugar tem o seu dedo: trocar uma não move as outras.
static func worn(owned: Array) -> Array:
	var items: Array = []
	for i in owned.size():
		items.append({"name": String(owned[i]), "finger": &"pulso" if on_wrist(owned[i]) else SLOT_FINGERS[i]})
	return items
