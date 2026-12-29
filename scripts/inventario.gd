extends Node

signal inventario_alterado

const RARIDADE_CORES := {
	"comum": Color("7cc4ff"),
	"rara": Color("c07bff"),
	"lendaria": Color("ffb838"),
}

const RARIDADE_NOMES := {
	"comum": "Comum",
	"rara": "Rara",
	"lendaria": "Lendária",
}

const SLOTS_EQUIP := ["cabeca", "corpo", "pernas", "luvas", "botas", "arma"]
const SLOTS_NOMES := {
	"cabeca": "Elmo",
	"corpo": "Armadura",
	"pernas": "Calça",
	"luvas": "Luvas",
	"botas": "Botas",
	"arma": "Arma",
}

# Catalogo de equipamentos modulares (compativel com slots do CharacterBase 3D)
const CATALOGO_EQUIP := {
	"elmo_iniciante": {"nome": "Diadema do Caçador", "slot": "cabeca", "raridade": "comum", "hp": 10, "def": 3, "atk": 0, "vel": 0.0, "cor": Color("6b7c93")},
	"elmo_chama": {"nome": "Coroa de Brasa", "slot": "cabeca", "raridade": "rara", "hp": 20, "def": 5, "atk": 4, "vel": 0.1, "cor": Color("ff7a2f")},
	"elmo_abismo": {"nome": "Elmo do Abismo", "slot": "cabeca", "raridade": "lendaria", "hp": 35, "def": 10, "atk": 8, "vel": 0.15, "cor": Color("a670ff")},

	"armadura_couro": {"nome": "Cota de Batalha", "slot": "corpo", "raridade": "comum", "hp": 20, "def": 6, "atk": 0, "vel": 0.0, "cor": Color("4a5568")},
	"armadura_tigre": {"nome": "Peitoral do Tigre", "slot": "corpo", "raridade": "rara", "hp": 35, "def": 10, "atk": 5, "vel": 0.1, "cor": Color("ff8833")},
	"armadura_dragao": {"nome": "Couraça Dracônica", "slot": "corpo", "raridade": "lendaria", "hp": 60, "def": 18, "atk": 6, "vel": 0.0, "cor": Color("8e5cff")},

	"calca_ferro": {"nome": "Grevas de Ferro", "slot": "pernas", "raridade": "comum", "hp": 15, "def": 4, "atk": 0, "vel": 0.0, "cor": Color("3d4852")},
	"calca_vento": {"nome": "Calça da Brisa", "slot": "pernas", "raridade": "rara", "hp": 22, "def": 6, "atk": 0, "vel": 0.45, "cor": Color("5ce1e6")},

	"luvas_couro": {"nome": "Luvas Firmes", "slot": "luvas", "raridade": "comum", "hp": 5, "def": 2, "atk": 4, "vel": 0.0, "cor": Color("7f5539")},
	"luvas_garra": {"nome": "Manoplas Carmesim", "slot": "luvas", "raridade": "rara", "hp": 10, "def": 4, "atk": 9, "vel": 0.1, "cor": Color("ff477e")},

	"botas_agil": {"nome": "Botas do Viajante", "slot": "botas", "raridade": "comum", "hp": 8, "def": 2, "atk": 0, "vel": 0.35, "cor": Color("5c6b73")},
	"botas_trovao": {"nome": "Botas do Trovão", "slot": "botas", "raridade": "lendaria", "hp": 18, "def": 5, "atk": 3, "vel": 0.85, "cor": Color("ff3d6e")},

	"arma_treinamento": {"nome": "Espada de Aprendiz", "slot": "arma", "raridade": "comum", "hp": 0, "def": 0, "atk": 6, "vel": 0.0, "cor": Color("cbd5e1")},
	"escudo_carvalho": {"nome": "Escudo de Carvalho", "slot": "luvas", "raridade": "comum", "hp": 18, "def": 8, "atk": 1, "vel": 0.0, "cor": Color("8f5b32")},
	"cajado_arcano": {"nome": "Cajado de Madeira Arcana", "slot": "arma", "raridade": "rara", "hp": 12, "def": 2, "atk": 11, "vel": 0.1, "cor": Color("7dd3fc")},
	"livro_cura": {"nome": "Livro de Cura", "slot": "luvas", "raridade": "rara", "hp": 32, "def": 5, "atk": 3, "vel": 0.0, "cor": Color("86efac")},
	"orbe_verde": {"nome": "Orbe Verde", "slot": "cabeca", "raridade": "rara", "hp": 26, "def": 6, "atk": 5, "vel": 0.15, "cor": Color("4ade80")},
	"arma_magma": {"nome": "Gume de Magma", "slot": "arma", "raridade": "rara", "hp": 0, "def": 0, "atk": 13, "vel": 0.1, "cor": Color("ff5f2e")},
	"arma_raio_boss": {"nome": "Espada dos Raios", "slot": "arma", "raridade": "lendaria", "hp": 15, "def": 4, "atk": 22, "vel": 0.25, "cor": Color("ff2e55")},
}

# Catalogo de cartas (passivas de atributo + habilidade ativa em combate nas teclas 1 / 2 / 3)
const CATALOGO_CARTAS := {
	"lamina_ar": {"nome": "Lâmina de Ar", "tipo": "vento", "raridade": "comum", "desc": "+4 ATK | Ativa: impulso aéreo e golpe rápido.", "atk": 4, "hp": 0, "def": 0, "vel": 0.2, "ativo": "impulso", "recarga": 5.0},
	"passo_brisa": {"nome": "Passo da Brisa", "tipo": "vento", "raridade": "comum", "desc": "+0.6 VEL | Ativa: corrida veloz por 3s.", "atk": 0, "hp": 0, "def": 0, "vel": 0.6, "ativo": "vel", "recarga": 6.0},
	"redemoinho": {"nome": "Redemoinho", "tipo": "vento", "raridade": "rara", "desc": "+6 ATK, +0.3 VEL | Ativa: dano em área ao redor.", "atk": 6, "hp": 10, "def": 0, "vel": 0.3, "ativo": "area", "recarga": 7.0},
	"punho_pedra": {"nome": "Punho de Pedra", "tipo": "terra", "raridade": "comum", "desc": "+5 ATK, +15 HP | Ativa: golpe sísmico pesado.", "atk": 5, "hp": 15, "def": 2, "vel": 0.0, "ativo": "area", "recarga": 6.5},
	"muralha": {"nome": "Muralha", "tipo": "terra", "raridade": "comum", "desc": "+25 HP, +6 DEF | Ativa: recupera 25 de vida.", "atk": 0, "hp": 25, "def": 6, "vel": 0.0, "ativo": "cura", "recarga": 8.0},
	"tremor": {"nome": "Tremor", "tipo": "terra", "raridade": "rara", "desc": "+8 ATK, +20 HP | Ativa: onda de choque nos inimigos.", "atk": 8, "hp": 20, "def": 3, "vel": 0.0, "ativo": "area", "recarga": 7.5},
	"espada_trovao": {"nome": "Espada do Trovão", "tipo": "boss", "raridade": "lendaria", "desc": "+14 ATK | Ativa: raio vermelhão nos inimigos!", "atk": 14, "hp": 10, "def": 0, "vel": 0.2, "ativo": "raio", "recarga": 6.0},
	"slime_rei": {"nome": "Carta do Slime Rei", "tipo": "boss", "raridade": "rara", "desc": "+35 HP, +8 DEF | Ativa: recupera 35 de vida.", "atk": 3, "hp": 35, "def": 8, "vel": 0.0, "ativo": "cura", "recarga": 7.0},
	"lobo_alfa": {"nome": "Carta do Lobo Alfa", "tipo": "boss", "raridade": "lendaria", "desc": "+12 ATK, +0.7 VEL | Ativa: investida feroz!", "atk": 12, "hp": 15, "def": 3, "vel": 0.7, "ativo": "impulso", "recarga": 5.5},
	"asas_abismo": {"nome": "Asas do Abismo", "tipo": "boss", "raridade": "lendaria", "desc": "+1.0 VEL, +20 HP | Ativa: voo + escudo temporário.", "atk": 5, "hp": 20, "def": 5, "vel": 1.0, "ativo": "vel", "recarga": 5.5},
	"furia_carmesim": {"nome": "Fúria Carmesim", "tipo": "boss", "raridade": "lendaria", "desc": "+12 ATK, +30 HP | Ativa: cura 40 + explosão!", "atk": 12, "hp": 30, "def": 4, "vel": 0.25, "ativo": "cura", "recarga": 7.0},
}

const DROPS_CARTAS := {
	"vento": ["lamina_ar", "passo_brisa", "redemoinho"],
	"terra": ["punho_pedra", "muralha", "tremor"],
	"boss": ["espada_trovao", "asas_abismo", "furia_carmesim", "slime_rei", "lobo_alfa"],
}

const DROPS_EQUIP := {
	"vento": ["calca_vento", "elmo_chama", "botas_agil", "cajado_arcano", "orbe_verde"],
	"terra": ["armadura_tigre", "luvas_garra", "arma_magma", "escudo_carvalho", "livro_cura"],
	"boss": ["arma_raio_boss", "armadura_dragao", "elmo_abismo", "botas_trovao"],
}

# Economia e progressao do jogador (ETHERIA)
var ouro := 120
var xp := 0
var xp_proximo := 100
var nivel_jogador := 1
var fragmentos_ether := 3

func ganhar_recompensa_xp_ouro(qtd_xp: int, qtd_ouro: int, qtd_frag: int = 0) -> bool:
	ouro += qtd_ouro
	xp += qtd_xp
	fragmentos_ether += qtd_frag
	var subiu := false
	while xp >= xp_proximo and nivel_jogador < 50:
		xp -= xp_proximo
		nivel_jogador += 1
		xp_proximo = int(round(100.0 * pow(float(nivel_jogador), 1.45)))
		subiu = true
	inventario_alterado.emit()
	return subiu

# Inventario atual do jogador
var bolsa_equip: Array = ["elmo_iniciante", "armadura_couro", "calca_ferro", "luvas_couro", "botas_agil", "arma_treinamento", "elmo_chama", "arma_magma"]
var equipado := {
	"cabeca": "elmo_iniciante",
	"corpo": "armadura_couro",
	"pernas": "calca_ferro",
	"luvas": "luvas_couro",
	"botas": "botas_agil",
	"arma": "arma_treinamento",
}

var colecao_cartas: Array = ["lamina_ar", "muralha", "punho_pedra"]
var colecao_cartas_bestiario: Array = []  # Cartas nomeadas dropadas dos 1.500 monstros do Bestiario
var cartas_equipadas: Array = ["lamina_ar", "muralha", ""]  # 3 slots ativos (teclas 1, 2, 3)

func equipar_item(item_id: String) -> void:
	if not CATALOGO_EQUIP.has(item_id) or not bolsa_equip.has(item_id):
		return
	var slot: String = CATALOGO_EQUIP[item_id]["slot"]
	equipado[slot] = "" if equipado.get(slot, "") == item_id else item_id
	inventario_alterado.emit()

func desequipar_slot(slot: String) -> void:
	if equipado.has(slot):
		equipado[slot] = ""
		inventario_alterado.emit()

func equipar_carta(carta_id: String) -> void:
	if not CATALOGO_CARTAS.has(carta_id) or not colecao_cartas.has(carta_id):
		return
	# se ja equipada, remove
	var idx_existente := cartas_equipadas.find(carta_id)
	if idx_existente >= 0:
		cartas_equipadas[idx_existente] = ""
		inventario_alterado.emit()
		return
	# procura slot vazio
	var idx_vazio := cartas_equipadas.find("")
	if idx_vazio >= 0:
		cartas_equipadas[idx_vazio] = carta_id
	else:
		cartas_equipadas[0] = carta_id
	inventario_alterado.emit()

const NIVEL_MAX := 50

# Chance de drop de carta conforme o level do mob:
# Lvl 1 = 0.99% | Lvl 50 = 0.10% (diminui linearmente ate o level 50)
func chance_drop_carta_pct(nivel: int) -> float:
	var n := clampi(nivel, 1, NIVEL_MAX)
	return lerpf(0.99, 0.10, float(n - 1) / float(NIVEL_MAX - 1))

# Rola o drop de carta baseado no nivel do mob. Retorna Dictionary {dropou, chance_pct, nome}
func tentar_drop_carta(tipo_inimigo: String, nivel: int) -> Dictionary:
	var chance_pct := chance_drop_carta_pct(nivel)
	var rolagem := randf() * 100.0
	if rolagem <= chance_pct:
		var nome := conceder_drop_carta(tipo_inimigo)
		return {"dropou": true, "chance_pct": chance_pct, "nome": nome, "rolagem": rolagem}
	return {"dropou": false, "chance_pct": chance_pct, "nome": "", "rolagem": rolagem}

# Rola o drop de carta usando o registro do Bestiario (planilha de 6 abas).
# Respeita a regra critica: monstros de elemento Luz ou Trevas = "Somente MVP" (0% em mob comum).
func tentar_drop_carta_mob(mob: Dictionary) -> Dictionary:
	if not Bestiario.drop_carta_permitido(mob):
		return {"dropou": false, "chance_pct": 0.0, "nome": "", "somente_mvp": true, "rolagem": 100.0}
	var rar := String(mob.get("raridade", "Comum"))
	var chance_pct := float(mob.get("drop_carta_pct", Bestiario.chance_drop_raridade(rar)))
	var rolagem := randf() * 100.0
	if rolagem <= chance_pct:
		var nome_carta := String(mob.get("carta", "Carta de " + String(mob.get("nome", "Monstro"))))
		if not colecao_cartas_bestiario.has(nome_carta):
			colecao_cartas_bestiario.append(nome_carta)
		inventario_alterado.emit()
		return {"dropou": true, "chance_pct": chance_pct, "nome": nome_carta, "somente_mvp": false, "rolagem": rolagem}
	return {"dropou": false, "chance_pct": chance_pct, "nome": "", "somente_mvp": false, "rolagem": rolagem}

func conceder_drop_carta(tipo_inimigo: String) -> String:
	var opcoes: Array = DROPS_CARTAS.get(tipo_inimigo, DROPS_CARTAS["vento"])
	var id: String = opcoes.pick_random()
	if not colecao_cartas.has(id):
		colecao_cartas.append(id)
	inventario_alterado.emit()
	return String(CATALOGO_CARTAS[id]["nome"])

func conceder_drop_equip(tipo_inimigo: String) -> String:
	var opcoes: Array = DROPS_EQUIP.get(tipo_inimigo, DROPS_EQUIP["vento"])
	var id: String = opcoes.pick_random()
	if not bolsa_equip.has(id):
		bolsa_equip.append(id)
	inventario_alterado.emit()
	return String(CATALOGO_EQUIP[id]["nome"])

func bonus_totais() -> Dictionary:
	var tot := {"hp": 0, "atk": 0, "def": 0, "vel": 0.0}
	for slot in SLOTS_EQUIP:
		var id: String = equipado.get(slot, "")
		if id != "" and CATALOGO_EQUIP.has(id):
			var it: Dictionary = CATALOGO_EQUIP[id]
			tot["hp"] += int(it["hp"])
			tot["atk"] += int(it["atk"])
			tot["def"] += int(it["def"])
			tot["vel"] += float(it["vel"])
	for cid in cartas_equipadas:
		if cid != "" and CATALOGO_CARTAS.has(cid):
			var c: Dictionary = CATALOGO_CARTAS[cid]
			tot["hp"] += int(c["hp"])
			tot["atk"] += int(c["atk"])
			tot["def"] += int(c["def"])
			tot["vel"] += float(c["vel"])
	return tot
