extends Node

const CAMINHO_JSON := "res://data/bestiario_1500.json"
const CAMINHO_REGIOES := "res://data/regioes.json"
const CAMINHO_ELEMENTOS := "res://data/elementos.json"

var titulo := "ETHERIA — A Guerra dos Fragmentos"
var mapas: Array = []
var regioes: Array = []
var submapas_aurora: Array = []
var arquetipos: Array = []
var arquetipos_info: Array = []
var comportamentos_ia: Array = []
var curva: Dictionary = {}
var chefes: Array = []
var mobs: Array = []

var bonus_cartas: Dictionary = {}
var vantagens_elementais: Dictionary = {}
var multiplicadores_elementais: Dictionary = {
	"fraqueza": 1.25,
	"neutro": 1.0,
	"resistencia": 0.8,
	"alta_resistencia": 0.6,
}
var raridades_cartas: Dictionary = {}
var regra_critica_mvp := "Monstros e chefes de elemento Luz ou Trevas NÃO dropam carta em mob comum (Somente MVP, 0%)."
var escala_grupo_hp: Dictionary = {
	"1": 1.0,
	"2": 1.65,
	"3": 2.2,
	"4": 2.7,
}

var _por_nivel := {}
var _por_regiao := {}
var _regiao_alias := {}

# Missao principal: O Primeiro Fragmento
var quest_estagio := 0  # 0=nao iniciada, 1=investigar mobs/fazenda, 2=derrotar Slime Rei / Lobo Alfa, 3=concluida
var mobs_derrotados_quest := 0

const HISTORIA_LORE := """Há centenas de anos, o mundo de Etheria era protegido por seis grandes Cristais Elementais. Cada cristal mantinha o equilíbrio entre a natureza, a magia, os seres vivos e os reinos.

Durante uma guerra entre antigas civilizações, um dos cristais foi destruído. Sua energia espalhou-se pelo mundo, transformando animais, plantas e criaturas mágicas em monstros conhecidos como Corrompidos.

Esses fragmentos também deram origem às Cartas de Ether, objetos capazes de armazenar poderes das criaturas derrotadas.

Agora, aventureiros, guerreiros, magos, clérigos e gladiadores atravessam os seis territórios em busca dos fragmentos, sem saber que a verdadeira ameaça permanece adormecida abaixo do Reino de Asterion."""

const NPCS_LUNARIS := [
	{"id": "rei_saga", "nome": "Rei Saga", "cargo": "Soberano de Aurora", "pos": Vector3(0.0, 0.0, -34.0), "cor": Color("ffd47e"), "fala": "Aventureiro, o Cristal de Aurora vibra com inquietação sob o Castelo. Proteja a Vila de Lunaris e descubra a origem dos Corrompidos!"},
	{"id": "rainha_krishina", "nome": "Rainha Krishina", "cargo": "Rainha de Aurora", "pos": Vector3(4.5, 0.0, -34.0), "cor": Color("ff9eb5"), "fala": "As Cartas de Ether guardam ecos dos antigos espíritos. Use-as com sabedoria em sua jornada pelos seis territórios."},
	{"id": "cap_tamandua", "nome": "Capitão Tamandua", "cargo": "Guarda Real", "pos": Vector3(-5.5, 0.0, -25.0), "cor": Color("80c7ff"), "fala": "O Lobo Alfa de Bell ronda as minas abandonadas no Nível 9. Treine nos Campos de Aurora antes de enfrentá-lo!"},
	{"id": "cap_weslley", "nome": "Capitão Weslley", "cargo": "Mestre do Quartel", "pos": Vector3(-13.5, 0.0, -2.5), "cor": Color("ff8c42"), "fala": "Pressione [I] para equipar suas armas e vincular até 3 Cartas de Ether nos atalhos [A], [S] e [D]!"},
	{"id": "sacerdotisa_lyra", "nome": "Sacerdotisa Lyra", "cargo": "Igreja de Selene", "pos": Vector3(13.5, 0.0, -2.5), "cor": Color("c7f9cc"), "fala": "Que a luz de Selene restaure suas forças. Sua vida foi abençoada e os monstros dos Campos de Aurora não te deterão!", "acao": "curar"},
	{"id": "arquivista_magnus", "nome": "Arquivista Magnus", "cargo": "Biblioteca Real", "pos": Vector3(9.5, 0.0, -24.0), "cor": Color("c084fc"), "fala": "Nosso Bestiário reúne 1.500 criaturas Corrompidas entre os níveis 1 e 50. Pressione [B] para consultá-lo a qualquer momento!", "acao": "bestiario"},
	{"id": "guarda_estanislau", "nome": "Guarda Estanislau", "cargo": "Portão Sul", "pos": Vector3(-4.0, 0.0, 12.5), "cor": Color("94a3b8"), "fala": "Além dos muros ficam as fazendas de trigo e o Moinho de Vento. Cuidado com o Slime Rei (Mini-chefe Nv. 5)!"},
	{"id": "jardineira_flora", "nome": "Jardineira Flora", "cargo": "Missão: O Primeiro Fragmento", "pos": Vector3(6.5, 0.0, 8.5), "cor": Color("86efac"), "fala": "Missão 'O Primeiro Fragmento': os animais das fazendas desapareceram! Derrote 2 monstros nos campos para investigar a corrupção.", "acao": "quest"},
]

func _ready() -> void:
	carregar()

func _ler_json(caminho: String):
	if not FileAccess.file_exists(caminho):
		push_error("JSON nao encontrado: " + caminho)
		return null
	var f := FileAccess.open(caminho, FileAccess.READ)
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	return parsed

func carregar() -> void:
	# 1. Bestiario principal (1.500 mobs, 14 chefes, arquetipos, IA, curva)
	var parsed = _ler_json(CAMINHO_JSON)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("Falha ao interpretar bestiario_1500.json")
		return
	titulo = String(parsed.get("titulo", titulo))
	mapas = parsed.get("mapas", [])
	arquetipos = parsed.get("arquetipos", [])
	arquetipos_info = parsed.get("arquetipos_info", [])
	comportamentos_ia = parsed.get("comportamentos_ia", [])
	curva = parsed.get("curva", {})
	chefes = parsed.get("chefes", [])
	mobs = parsed.get("mobs", [])

	_regiao_alias.clear()
	for mp in mapas:
		if typeof(mp) == TYPE_DICTIONARY:
			var curto := String(mp.get("nome", ""))
			var completo := String(mp.get("nome_completo", curto))
			if curto != "":
				_regiao_alias[curto.to_lower()] = curto
			if completo != "":
				_regiao_alias[completo.to_lower()] = curto

	# 2. Regioes e submapas de Aurora
	var reg_data = _ler_json(CAMINHO_REGIOES)
	if typeof(reg_data) == TYPE_DICTIONARY:
		regioes = reg_data.get("regioes", [])
		submapas_aurora = reg_data.get("submapas_aurora", [])
		for r in regioes:
			if typeof(r) == TYPE_DICTIONARY:
				var curto_r := String(r.get("curto", r.get("nome", "")))
				var nome_r := String(r.get("nome", curto_r))
				var id_r := String(r.get("id", curto_r))
				if curto_r != "":
					_regiao_alias[curto_r.to_lower()] = curto_r
					_regiao_alias[nome_r.to_lower()] = curto_r
					_regiao_alias[id_r.to_lower()] = curto_r

	# 3. Elementos, raridades, regra MVP e escala de grupo
	var el_data = _ler_json(CAMINHO_ELEMENTOS)
	if typeof(el_data) == TYPE_DICTIONARY:
		bonus_cartas = el_data.get("bonus_cartas", {})
		vantagens_elementais = el_data.get("vantagens", {})
		multiplicadores_elementais = el_data.get("multiplicadores", multiplicadores_elementais)
		raridades_cartas = el_data.get("raridades", {})
		regra_critica_mvp = String(el_data.get("regra_critica_mvp", regra_critica_mvp))
		escala_grupo_hp = el_data.get("escala_grupo_hp", escala_grupo_hp)

	# 4. Indices rapidos por nivel e por regiao
	_por_nivel.clear()
	_por_regiao.clear()
	for m: Dictionary in mobs:
		var lv := int(m.get("level", 1))
		if not _por_nivel.has(lv):
			_por_nivel[lv] = []
		_por_nivel[lv].append(m)

		var reg := String(m.get("regiao", m.get("mapa", "")))
		if not _por_regiao.has(reg):
			_por_regiao[reg] = []
		_por_regiao[reg].append(m)

func normalizar_regiao(nome_regiao: String) -> String:
	var chave := nome_regiao.strip_edges().to_lower()
	if _regiao_alias.has(chave):
		return String(_regiao_alias[chave])
	return nome_regiao.strip_edges()

func total() -> int:
	return mobs.size()

func obter_por_nivel(nivel: int) -> Array:
	return _por_nivel.get(clampi(nivel, 1, 50), [])

func obter_por_mapa(nome_mapa: String) -> Array:
	var norm := normalizar_regiao(nome_mapa)
	if _por_regiao.has(norm):
		return _por_regiao[norm]
	# fallback caso busque pelo nome do submapa ex: "AU01 Vila de Lunaris"
	var res: Array = []
	for m: Dictionary in mobs:
		if String(m.get("mapa", "")) == nome_mapa:
			res.append(m)
	return res

func obter_regiao_info(nome_regiao: String) -> Dictionary:
	var norm := normalizar_regiao(nome_regiao).to_lower()
	for r in regioes:
		if typeof(r) == TYPE_DICTIONARY:
			if String(r.get("curto", "")).to_lower() == norm or String(r.get("nome", "")).to_lower() == norm:
				return r
	return {}

func obter_chefe(id_chefe: String) -> Dictionary:
	for c: Dictionary in chefes:
		if String(c.get("id", "")) == id_chefe:
			return c
	return {}

func curva_nivel(nivel: int) -> Dictionary:
	var key := str(clampi(nivel, 1, 50))
	return curva.get(key, {})

func multiplicador_elemental(elem_atk: String, elem_def: String) -> float:
	if elem_atk == "" or elem_def == "":
		return float(multiplicadores_elementais.get("neutro", 1.0))
	var lista_vantagem: Array = vantagens_elementais.get(elem_atk, [])
	if lista_vantagem.has(elem_def):
		return float(multiplicadores_elementais.get("fraqueza", 1.25))
	var lista_reversa: Array = vantagens_elementais.get(elem_def, [])
	if lista_reversa.has(elem_atk):
		return float(multiplicadores_elementais.get("resistencia", 0.8))
	return float(multiplicadores_elementais.get("neutro", 1.0))

func multiplicador_hp_grupo(qtd_jogadores: int) -> float:
	var key := str(clampi(qtd_jogadores, 1, 4))
	return float(escala_grupo_hp.get(key, 1.0))

func drop_carta_permitido(mob: Dictionary) -> bool:
	var elem := String(mob.get("elemento", ""))
	if elem == "Luz" or elem == "Trevas":
		return false
	if String(mob.get("carta", "")) == "Somente MVP":
		return false
	return true

func chance_drop_raridade(raridade: String) -> float:
	var info: Dictionary = raridades_cartas.get(raridade, {})
	if info.has("drop_pct"):
		return float(info["drop_pct"])
	return 5.0

func cor_raridade(raridade: String) -> Color:
	var info: Dictionary = raridades_cartas.get(raridade, {})
	if info.has("cor"):
		return Color(String(info["cor"]))
	return Color("efe4d2")

func contar_somente_mvp() -> int:
	var n := 0
	for m: Dictionary in mobs:
		if not drop_carta_permitido(m):
			n += 1
	return n

func filtrar(mapa_filtro: String, arquetipo_filtro: String, nivel_filtro: int, busca: String, limite: int = 90) -> Array:
	var res: Array = []
	var b := busca.strip_edges().to_lower()
	var reg_filtro := "" if mapa_filtro == "Todos" else normalizar_regiao(mapa_filtro)
	for m: Dictionary in mobs:
		if reg_filtro != "":
			var m_reg := String(m.get("regiao", ""))
			var m_mapa := String(m.get("mapa", ""))
			if m_reg != reg_filtro and m_mapa != mapa_filtro:
				continue
		if arquetipo_filtro != "Todos" and String(m.get("arquetipo", "")) != arquetipo_filtro:
			continue
		if nivel_filtro > 0 and int(m.get("level", 0)) != nivel_filtro:
			continue
		if b != "":
			var texto := (String(m.get("nome", "")) + " " + String(m.get("mapa", "")) + " " + String(m.get("elemento", "")) + " " + String(m.get("familia", "")) + " " + String(m.get("habilidade", "")) + " " + String(m.get("drop", ""))).to_lower()
			if not texto.contains(b):
				continue
		res.append(m)
		if res.size() >= limite:
			break
	return res

func texto_quest_atual() -> String:
	match quest_estagio:
		0:
			return "Fale com a Jardineira Flora (Sul da Praça) para iniciar 'O Primeiro Fragmento'."
		1:
			return "O Primeiro Fragmento: Derrote Corrompidos nos Campos (%d / 2)." % mini(2, mobs_derrotados_quest)
		2:
			return "O Primeiro Fragmento: Derrote o Slime Rei (Nv.5) ou o Lobo Alfa de Bell (Nv.9)!"
		_:
			return "✓ Missão 'O Primeiro Fragmento' concluída! Explore os 6 territórios de Etheria."
