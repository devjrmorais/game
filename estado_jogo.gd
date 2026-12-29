extends Node

# Personagem selecionado ("tigre", "dragao", "lived" ou "aurora")
var personagem_id := "tigre"
# Classe selecionada ("guerreiro", "gladiador", "clerigo" ou "mago")
var classe_id := "gladiador"
# Submapa atual de Campos de Aurora ("AU01".."AU10")
var submapa_aurora_id := "AU01"
var submapa_aurora_nome := "Vila de Lunaris"
# Nivel e nome da batalha selecionada no mapa aberto (1..50)
var nivel_batalha := 1
var nome_batalha := "Campo Inicial"
# Dados reais do JSON para o encontro atual (World_01 -> Stage_01)
var batalha_mobs_json: Array = []
var batalha_chefe_json: Dictionary = {}
var batalha_eh_chefe := false

const ORDEM_CLASSES := ["guerreiro", "gladiador", "clerigo", "mago"]

const CLASSES := {
	"guerreiro": {
		"nome": "Guerreiro",
		"funcao": "Tank",
		"equipamentos": "Espada e escudo ou duas espadas",
		"cor": Color("60a5fa"),
		"bonus_hp": 30,
		"bonus_atk": 2,
		"bonus_def": 8,
		"bonus_vel": 0.0,
		"bonus_alcance": 0.0,
		"bonus_cura": 0,
	},
	"gladiador": {
		"nome": "Gladiador",
		"funcao": "DPS",
		"equipamentos": "Duas espadas",
		"cor": Color("f97316"),
		"bonus_hp": 10,
		"bonus_atk": 10,
		"bonus_def": 2,
		"bonus_vel": 0.45,
		"bonus_alcance": 0.15,
		"bonus_cura": 0,
	},
	"clerigo": {
		"nome": "Clérigo",
		"funcao": "Cura / Suporte",
		"equipamentos": "Cajado ou maça e livro",
		"cor": Color("4ade80"),
		"bonus_hp": 25,
		"bonus_atk": 4,
		"bonus_def": 6,
		"bonus_vel": 0.15,
		"bonus_alcance": 0.10,
		"bonus_cura": 15,
	},
	"mago": {
		"nome": "Mago",
		"funcao": "DPS Mágico",
		"equipamentos": "Livro, cajado ou orbes",
		"cor": Color("c084fc"),
		"bonus_hp": 0,
		"bonus_atk": 14,
		"bonus_def": 0,
		"bonus_vel": 0.2,
		"bonus_alcance": 0.45,
		"bonus_cura": 0,
	},
}

const PERSONAGENS := {
	"tigre": {
		"nome": "Guerreiro do Tigre",
		"classe_id": "gladiador",
		"titulo": "Gladiador • Lâminas Duplas",
		"descricao": "Ágil e ofensivo. Avança rápido com duas espadas e golpeia em sequência.",
		"retrato": "res://assets/retrato_tigre.png",
		"folha": "res://assets/heroi.png",
		"costas": "res://assets/costas_tigre.png",
		"cor": Color("ff7a2f"),
		"cor_escura": Color("471c12"),
		"vida": 100,
		"vel": 350.0,
		"dano": 22,
		"alcance": 120.0,
		"tempo_guardar": 10.0,
		"especial_nome": "Investida Flamejante (Shift)",
		"stats": {"Ataque": 90, "Velocidade": 92, "Defesa": 65},
		"anims": [
			["parado", 8, 7.0, true],
			["correr", 12, 20.0, true],
			["pular", 2, 6.0, false],
			["atacar", 5, 15.0, false],
			["dano", 2, 8.0, false],
			["investida", 5, 14.0, false],
			["guardado", 8, 6.0, true],
			["guardar", 14, 12.0, false],
		],
	},
	"dragao": {
		"nome": "Cavaleiro do Dragão",
		"classe_id": "guerreiro",
		"titulo": "Tank • Espada e Escudo",
		"descricao": "Resistente e tático. Desliza com o escudo e pode arremessá-lo à distância.",
		"retrato": "res://assets/retrato_dragao.png",
		"folha": "res://assets/dragao.png",
		"costas": "res://assets/costas_dragao.png",
		"cor": Color("a670ff"),
		"cor_escura": Color("24153d"),
		"vida": 130,
		"vel": 300.0,
		"dano": 20,
		"alcance": 120.0,
		"tempo_guardar": 4.0,
		"especial_nome": "Arremesso de Escudo (K)",
		"stats": {"Ataque": 78, "Velocidade": 72, "Defesa": 95},
		"anims": [
			["parado", 8, 7.0, true],
			["correr", 12, 18.0, true],
			["pular", 2, 6.0, false],
			["atacar", 7, 16.0, false],
			["dano", 2, 8.0, false],
			["investida", 5, 14.0, false],
			["escudo", 6, 15.0, false],
			["guardado", 8, 6.0, true],
			["guardar", 12, 11.0, false],
		],
	},
	"lived": {
		"nome": "Lived",
		"classe_id": "mago",
		"titulo": "Mago • Foice Espectral",
		"descricao": "Asas sombrias e magia do abismo. Alto dano mágico e grande alcance nos golpes.",
		"retrato": "res://assets/retrato_lived.png",
		"folha": "res://assets/lived.png",
		"costas": "res://assets/costas_lived.png",
		"cor": Color("ff4796"),
		"cor_escura": Color("361028"),
		"vida": 105,
		"vel": 335.0,
		"dano": 24,
		"alcance": 148.0,
		"tempo_guardar": 99.0,
		"especial_nome": "Investida Alada (Shift)",
		"stats": {"Ataque": 96, "Velocidade": 86, "Defesa": 68},
		"anims": [
			["parado", 8, 7.0, true],
			["correr", 8, 15.0, true],
			["pular", 3, 7.0, false],
			["atacar", 7, 16.0, false],
			["dano", 2, 8.0, false],
			["investida", 4, 12.0, false],
		],
	},
	"aurora": {
		"nome": "Aurora",
		"classe_id": "clerigo",
		"titulo": "Healer • Suporte de Luz",
		"descricao": "Guardiã da luz sagrada. Equilibra cura, proteção divina e raios purificadores.",
		"retrato": "res://assets/retrato_aurora.png",
		"folha": "res://assets/aurora.png",
		"costas": "res://assets/costas_aurora.png",
		"cor": Color("4ade80"),
		"cor_escura": Color("102e28"),
		"vida": 120,
		"vel": 318.0,
		"dano": 19,
		"alcance": 136.0,
		"tempo_guardar": 99.0,
		"especial_nome": "Luz Purificadora (F/K)",
		"stats": {"Ataque": 74, "Velocidade": 80, "Defesa": 88},
		"anims": [
			["parado", 8, 6.0, true],
			["correr", 8, 12.0, true],
			["pular", 3, 7.0, false],
			["atacar", 7, 14.0, false],
			["dano", 2, 8.0, false],
			["investida", 4, 12.0, false],
		],
	},
}

func dados_atual() -> Dictionary:
	return PERSONAGENS.get(personagem_id, PERSONAGENS["tigre"])

func definir_personagem(id: String) -> void:
	if PERSONAGENS.has(id):
		personagem_id = id
		classe_id = String(PERSONAGENS[id].get("classe_id", classe_id))

func classe_atual() -> Dictionary:
	return CLASSES.get(classe_id, CLASSES["guerreiro"])
