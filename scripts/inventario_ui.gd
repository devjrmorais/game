extends PanelContainer

signal fechado

const COR_FUNDO := Color("120e10")
const COR_PAINEL := Color("1a1416")
const COR_SLOT := Color("100c0e")
const COR_OURO := Color("c9a26b")
const COR_OURO_ESCURO := Color("6e5435")
const COR_TEXTO := Color("efe4d2")
const COR_SUB := Color("b8a894")

const ICONES_EQUIP := {
	"cabeca": preload("res://assets/icones/cabeca.png"),
	"corpo": preload("res://assets/icones/corpo.png"),
	"pernas": preload("res://assets/icones/pernas.png"),
	"luvas": preload("res://assets/icones/luvas.png"),
	"botas": preload("res://assets/icones/botas.png"),
	"arma": preload("res://assets/icones/arma.png"),
}
const ICONES_CARTA := {
	"vento": preload("res://assets/icones/carta_vento.png"),
	"terra": preload("res://assets/icones/carta_terra.png"),
	"boss": preload("res://assets/icones/carta_boss.png"),
}

var jogador: Node3D
var filtro := "todos"  # todos, equip, cartas
var slot_carta_foco := 0  # qual dos 3 atalhos (A=0, S=1, D=2) recebera a proxima carta clicada
var busca := ""

var hero_nome_lbl := Label.new()
var hero_classe_lbl := Label.new()
var stats_boxes := {}
var lista_passivas := VBoxContainer.new()
var equip_slot_btns := {}
var carta_slot_btns: Array = []
var grade_bolsa := GridContainer.new()
var campo_busca := LineEdit.new()
var detalhe_lbl := Label.new()
var peso_lbl := Label.new()
var peso_bar := ProgressBar.new()
var ac_lbl := Label.new()
var atk_lbl := Label.new()
var esp_lbl := Label.new()
var retr_centro := TextureRect.new()
var filter_btns := {}

func _ready() -> void:
	position = Vector2(110, 56)
	size = Vector2(1700, 968)
	add_theme_stylebox_override("panel", _sb(COR_FUNDO, COR_OURO, 14, 3, 18))

	var root_vb := VBoxContainer.new()
	root_vb.add_theme_constant_override("separation", 12)
	add_child(root_vb)

	root_vb.add_child(_construir_cabecalho())

	var colunas := HBoxContainer.new()
	colunas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	colunas.add_theme_constant_override("separation", 18)
	root_vb.add_child(colunas)

	colunas.add_child(_construir_coluna_esquerda())
	colunas.add_child(_construir_coluna_central())
	colunas.add_child(_construir_coluna_direita())

	Inventario.inventario_alterado.connect(atualizar)
	atualizar()

func _sb(bg: Color, borda: Color, radius: int = 8, bw: int = 2, pad: int = 10) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = borda
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = pad
	sb.content_margin_bottom = pad
	return sb

func _construir_cabecalho() -> Control:
	var topo := PanelContainer.new()
	topo.add_theme_stylebox_override("panel", _sb(Color("161013"), COR_OURO_ESCURO, 10, 2, 10))
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 18)
	topo.add_child(hb)

	hero_nome_lbl.add_theme_font_size_override("font_size", 28)
	hero_nome_lbl.add_theme_color_override("font_color", COR_OURO)
	hero_nome_lbl.custom_minimum_size = Vector2(360, 0)
	hb.add_child(hero_nome_lbl)

	# Barra central de Nivel / XP no estilo BG3
	var xp_hb := HBoxContainer.new()
	xp_hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	xp_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	xp_hb.add_theme_constant_override("separation", 12)
	var lv_lbl := Label.new()
	lv_lbl.text = "Nível 1"
	lv_lbl.add_theme_font_size_override("font_size", 18)
	lv_lbl.add_theme_color_override("font_color", COR_TEXTO)
	xp_hb.add_child(lv_lbl)

	var xp_bar := ProgressBar.new()
	xp_bar.max_value = 100
	xp_bar.value = 62
	xp_bar.show_percentage = false
	xp_bar.custom_minimum_size = Vector2(340, 14)
	xp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	xp_bar.add_theme_stylebox_override("background", _sb(Color("0b0809"), COR_OURO_ESCURO, 6, 1, 0))
	xp_bar.add_theme_stylebox_override("fill", _sb(COR_OURO, COR_OURO, 6, 0, 0))
	xp_hb.add_child(xp_bar)

	var xp_txt := Label.new()
	xp_txt.text = "XP"
	xp_txt.add_theme_font_size_override("font_size", 16)
	xp_txt.add_theme_color_override("font_color", COR_SUB)
	xp_hb.add_child(xp_txt)
	hb.add_child(xp_hb)

	var fechar := Button.new()
	fechar.text = "✕  Fechar (I)"
	fechar.custom_minimum_size = Vector2(160, 44)
	fechar.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	fechar.add_theme_font_size_override("font_size", 16)
	fechar.add_theme_color_override("font_color", COR_OURO)
	fechar.add_theme_stylebox_override("normal", _sb(Color("221619"), COR_OURO_ESCURO, 8, 2, 6))
	fechar.add_theme_stylebox_override("hover", _sb(Color("342024"), COR_OURO, 8, 2, 6))
	fechar.pressed.connect(func(): fechado.emit())
	hb.add_child(fechar)
	return topo

func _construir_coluna_esquerda() -> Control:
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(380, 0)
	p.add_theme_stylebox_override("panel", _sb(COR_PAINEL, COR_OURO_ESCURO, 10, 2, 16))
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	p.add_child(vb)

	hero_classe_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hero_classe_lbl.add_theme_font_size_override("font_size", 18)
	hero_classe_lbl.add_theme_color_override("font_color", COR_SUB)
	vb.add_child(hero_classe_lbl)

	# Brasao central estilizado (arma)
	var crest := TextureRect.new()
	crest.texture = ICONES_EQUIP["arma"]
	crest.custom_minimum_size = Vector2(0, 74)
	crest.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	crest.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	vb.add_child(crest)

	# Grade de atributos (HP, ATK, DEF, VEL) estilo tabela dourada
	var grid_st := GridContainer.new()
	grid_st.columns = 4
	grid_st.add_theme_constant_override("h_separation", 8)
	grid_st.add_theme_constant_override("v_separation", 6)
	vb.add_child(grid_st)
	for k in ["HP", "ATK", "DEF", "VEL"]:
		var box := PanelContainer.new()
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.add_theme_stylebox_override("panel", _sb(COR_SLOT, COR_OURO_ESCURO, 8, 2, 8))
		var svb := VBoxContainer.new()
		svb.alignment = BoxContainer.ALIGNMENT_CENTER
		var kl := Label.new()
		kl.text = k
		kl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		kl.add_theme_font_size_override("font_size", 12)
		kl.add_theme_color_override("font_color", COR_SUB)
		svb.add_child(kl)
		var vl := Label.new()
		vl.text = "0"
		vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vl.add_theme_font_size_override("font_size", 22)
		vl.add_theme_color_override("font_color", COR_TEXTO)
		svb.add_child(vl)
		box.add_child(svb)
		grid_st.add_child(box)
		stats_boxes[k] = vl

	var sep1 := Label.new()
	sep1.text = "──  Características & Passivas  ──"
	sep1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sep1.add_theme_font_size_override("font_size", 15)
	sep1.add_theme_color_override("font_color", COR_OURO)
	vb.add_child(sep1)

	var scroll_p := ScrollContainer.new()
	scroll_p.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lista_passivas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lista_passivas.add_theme_constant_override("separation", 8)
	scroll_p.add_child(lista_passivas)
	vb.add_child(scroll_p)

	var dica := Label.new()
	dica.text = "Dica: clique em um slot de Carta (A/S/D) no centro e depois em uma carta da bolsa para vincular ao atalho!"
	dica.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dica.add_theme_font_size_override("font_size", 13)
	dica.add_theme_color_override("font_color", COR_SUB)
	vb.add_child(dica)
	return p

func _construir_coluna_central() -> Control:
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(560, 0)
	p.add_theme_stylebox_override("panel", _sb(Color("140f11"), COR_OURO_ESCURO, 10, 2, 14))
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	p.add_child(vb)

	# Area superior: slots de equipamento nas laterais + personagem no centro
	var palco := HBoxContainer.new()
	palco.size_flags_vertical = Control.SIZE_EXPAND_FILL
	palco.add_theme_constant_override("separation", 14)
	vb.add_child(palco)

	var col_e := VBoxContainer.new()
	col_e.alignment = BoxContainer.ALIGNMENT_CENTER
	col_e.add_theme_constant_override("separation", 16)
	palco.add_child(col_e)
	for slot in ["cabeca", "corpo", "luvas"]:
		col_e.add_child(_criar_slot_equip(slot))

	# Retrato dramatico central do personagem
	var mold := PanelContainer.new()
	mold.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mold.add_theme_stylebox_override("panel", _sb(Color("0e090c"), COR_OURO_ESCURO, 12, 2, 6))
	retr_centro.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	retr_centro.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mold.add_child(retr_centro)
	palco.add_child(mold)

	var col_d := VBoxContainer.new()
	col_d.alignment = BoxContainer.ALIGNMENT_CENTER
	col_d.add_theme_constant_override("separation", 16)
	palco.add_child(col_d)
	for slot in ["pernas", "botas", "arma"]:
		col_d.add_child(_criar_slot_equip(slot))

	# Faixa AC / DEF / ATK estilo BG3
	var ac_hb := HBoxContainer.new()
	ac_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	ac_hb.add_theme_constant_override("separation", 28)
	vb.add_child(ac_hb)

	var atk_vb := VBoxContainer.new()
	atk_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	atk_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	atk_lbl.add_theme_font_size_override("font_size", 22)
	atk_lbl.add_theme_color_override("font_color", COR_TEXTO)
	var atk_sub := Label.new()
	atk_sub.text = "Ataque (Z)"
	atk_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	atk_sub.add_theme_font_size_override("font_size", 12)
	atk_sub.add_theme_color_override("font_color", COR_SUB)
	atk_vb.add_child(atk_lbl)
	atk_vb.add_child(atk_sub)
	ac_hb.add_child(atk_vb)

	var shield_box := PanelContainer.new()
	shield_box.custom_minimum_size = Vector2(96, 80)
	shield_box.add_theme_stylebox_override("panel", _sb(Color("1c1618"), COR_OURO, 14, 3, 6))
	var sh_vb := VBoxContainer.new()
	sh_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	var sh_t := Label.new()
	sh_t.text = "DEF"
	sh_t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sh_t.add_theme_font_size_override("font_size", 12)
	sh_t.add_theme_color_override("font_color", COR_OURO)
	ac_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ac_lbl.add_theme_font_size_override("font_size", 28)
	ac_lbl.add_theme_color_override("font_color", Color.WHITE)
	sh_vb.add_child(sh_t)
	sh_vb.add_child(ac_lbl)
	shield_box.add_child(sh_vb)
	ac_hb.add_child(shield_box)

	var esp_vb := VBoxContainer.new()
	esp_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	esp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	esp_lbl.add_theme_font_size_override("font_size", 15)
	esp_lbl.add_theme_color_override("font_color", COR_TEXTO)
	var esp_sub := Label.new()
	esp_sub.text = "Especial (F)"
	esp_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	esp_sub.add_theme_font_size_override("font_size", 12)
	esp_sub.add_theme_color_override("font_color", COR_SUB)
	esp_vb.add_child(esp_lbl)
	esp_vb.add_child(esp_sub)
	ac_hb.add_child(esp_vb)

	# 3 SLOTS DE CARTAS EQUIPADAS (ATALHOS DE HABILIDADE A / S / D)
	var tit_cartas := Label.new()
	tit_cartas.text = "──  3 SLOTS DE CARTAS  (Atalhos de Habilidade:  A  •  S  •  D)  ──"
	tit_cartas.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tit_cartas.add_theme_font_size_override("font_size", 14)
	tit_cartas.add_theme_color_override("font_color", COR_OURO)
	vb.add_child(tit_cartas)

	var hb_cartas := HBoxContainer.new()
	hb_cartas.alignment = BoxContainer.ALIGNMENT_CENTER
	hb_cartas.add_theme_constant_override("separation", 14)
	vb.add_child(hb_cartas)

	carta_slot_btns.clear()
	var teclas := ["A", "S", "D"]
	for i in 3:
		var bt := Button.new()
		bt.custom_minimum_size = Vector2(166, 118)
		bt.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		bt.pressed.connect(func():
			if slot_carta_foco == i and String(Inventario.cartas_equipadas[i]) != "":
				# segundo clique no slot selecionado desequipa a carta
				Inventario.cartas_equipadas[i] = ""
				Inventario.inventario_alterado.emit()
			else:
				slot_carta_foco = i
				filtro = "cartas"
				atualizar()
		)
		var cvb := VBoxContainer.new()
		cvb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		cvb.alignment = BoxContainer.ALIGNMENT_CENTER
		cvb.mouse_filter = Control.MOUSE_FILTER_IGNORE

		var key_pill := Label.new()
		key_pill.name = "Key"
		key_pill.text = "ATALHO [%s]" % teclas[i]
		key_pill.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		key_pill.add_theme_font_size_override("font_size", 12)
		key_pill.add_theme_color_override("font_color", COR_OURO)
		key_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cvb.add_child(key_pill)

		var ico := TextureRect.new()
		ico.name = "Ico"
		ico.custom_minimum_size = Vector2(44, 44)
		ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cvb.add_child(ico)

		var nm := Label.new()
		nm.name = "Nome"
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		nm.add_theme_font_size_override("font_size", 13)
		nm.add_theme_color_override("font_color", COR_TEXTO)
		nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cvb.add_child(nm)

		bt.add_child(cvb)
		hb_cartas.add_child(bt)
		carta_slot_btns.append(bt)

	return p

func _criar_slot_equip(slot: String) -> Button:
	var bt := Button.new()
	bt.custom_minimum_size = Vector2(96, 96)
	bt.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	bt.tooltip_text = Inventario.SLOTS_NOMES[slot]
	bt.pressed.connect(func(): Inventario.desequipar_slot(slot))
	bt.mouse_entered.connect(func():
		var id: String = Inventario.equipado.get(slot, "")
		if id != "" and Inventario.CATALOGO_EQUIP.has(id):
			var it: Dictionary = Inventario.CATALOGO_EQUIP[id]
			detalhe_lbl.text = "%s (%s) — HP +%d | ATK +%d | DEF +%d | VEL +%.1f  [clique p/ remover]" % [
				it["nome"], Inventario.SLOTS_NOMES[slot], it["hp"], it["atk"], it["def"], it["vel"]
			]
		else:
			detalhe_lbl.text = "Slot %s (vazio)" % Inventario.SLOTS_NOMES[slot]
	)
	var ico := TextureRect.new()
	ico.name = "Ico"
	ico.texture = ICONES_EQUIP[slot]
	ico.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ico.offset_left = 14
	ico.offset_top = 14
	ico.offset_right = -14
	ico.offset_bottom = -14
	ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bt.add_child(ico)
	equip_slot_btns[slot] = bt
	return bt

func _construir_coluna_direita() -> Control:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.add_theme_stylebox_override("panel", _sb(COR_PAINEL, COR_OURO_ESCURO, 10, 2, 14))
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	p.add_child(vb)

	# Barra de busca + filtros (Todos / Equip / Cartas) estilo BG3
	var topo_b := HBoxContainer.new()
	topo_b.add_theme_constant_override("separation", 8)
	vb.add_child(topo_b)

	campo_busca.placeholder_text = "Buscar item ou carta..."
	campo_busca.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	campo_busca.custom_minimum_size = Vector2(0, 44)
	campo_busca.add_theme_color_override("font_color", COR_TEXTO)
	campo_busca.add_theme_stylebox_override("normal", _sb(COR_SLOT, COR_OURO_ESCURO, 20, 2, 10))
	campo_busca.add_theme_stylebox_override("focus", _sb(COR_SLOT, COR_OURO, 20, 2, 10))
	campo_busca.text_changed.connect(func(txt: String):
		busca = txt.strip_edges().to_lower()
		_preencher_grade()
	)
	topo_b.add_child(campo_busca)

	for spec in [["todos", "Todos"], ["equip", "Equip"], ["cartas", "Cartas"]]:
		var fbt := Button.new()
		fbt.text = spec[1]
		fbt.custom_minimum_size = Vector2(82, 44)
		fbt.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var f_id: String = spec[0]
		fbt.pressed.connect(func():
			filtro = f_id
			atualizar()
		)
		topo_b.add_child(fbt)
		filter_btns[f_id] = fbt

	# Grade de slots quadrados (6 colunas, 30 slots visiveis com fundo escuro rebaixado)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grade_bolsa.columns = 6
	grade_bolsa.add_theme_constant_override("h_separation", 8)
	grade_bolsa.add_theme_constant_override("v_separation", 8)
	grade_bolsa.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(grade_bolsa)
	vb.add_child(scroll)

	# Painel de detalhes do item/carta em foco
	var det_box := PanelContainer.new()
	det_box.custom_minimum_size = Vector2(0, 62)
	det_box.add_theme_stylebox_override("panel", _sb(COR_SLOT, COR_OURO_ESCURO, 8, 2, 10))
	detalhe_lbl.text = "Passe o mouse ou clique em um equipamento ou carta."
	detalhe_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detalhe_lbl.add_theme_font_size_override("font_size", 14)
	detalhe_lbl.add_theme_color_override("font_color", COR_TEXTO)
	det_box.add_child(detalhe_lbl)
	vb.add_child(det_box)

	# Barra de capacidade inferior (estilo barra de peso BG3)
	var cap_hb := HBoxContainer.new()
	cap_hb.add_theme_constant_override("separation", 10)
	vb.add_child(cap_hb)
	peso_lbl.add_theme_font_size_override("font_size", 14)
	peso_lbl.add_theme_color_override("font_color", COR_SUB)
	cap_hb.add_child(peso_lbl)
	peso_bar.max_value = 30
	peso_bar.show_percentage = false
	peso_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	peso_bar.custom_minimum_size = Vector2(0, 12)
	peso_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	peso_bar.add_theme_stylebox_override("background", _sb(Color("0b0809"), COR_OURO_ESCURO, 6, 1, 0))
	peso_bar.add_theme_stylebox_override("fill", _sb(Color("c9a26b"), Color("c9a26b"), 6, 0, 0))
	cap_hb.add_child(peso_bar)
	return p

func _equipar_carta_no_slot(carta_id: String, idx: int) -> void:
	# Se ja estiver em outro slot, troca de lugar
	var antigo := Inventario.cartas_equipadas.find(carta_id)
	if antigo >= 0:
		Inventario.cartas_equipadas[antigo] = ""
	Inventario.cartas_equipadas[idx] = carta_id
	Inventario.inventario_alterado.emit()

func atualizar() -> void:
	var dados: Dictionary = EstadoJogo.dados_atual()
	var b: Dictionary = Inventario.bonus_totais()
	hero_nome_lbl.text = String(dados["nome"])
	hero_classe_lbl.text = String(dados["titulo"])
	retr_centro.texture = load(String(dados["retrato"]))

	var hp_tot := int(dados["vida"]) + int(b["hp"])
	var atk_tot := int(dados["dano"]) + int(b["atk"])
	var def_tot := int(b["def"])
	var vel_tot := (float(dados["vel"]) / 46.0) + float(b["vel"])
	stats_boxes["HP"].text = str(hp_tot)
	stats_boxes["ATK"].text = str(atk_tot)
	stats_boxes["DEF"].text = str(def_tot)
	stats_boxes["VEL"].text = "%.1f" % vel_tot
	ac_lbl.text = str(def_tot)
	atk_lbl.text = "+%d" % atk_tot
	esp_lbl.text = String(dados["especial_nome"]).split("(")[0].strip_edges()

	# Atualiza botoes de filtro
	for f_id: String in filter_btns.keys():
		var ativo: bool = (f_id == filtro)
		var fbt: Button = filter_btns[f_id]
		fbt.add_theme_stylebox_override("normal", _sb(Color("2c2018") if ativo else COR_SLOT, COR_OURO if ativo else COR_OURO_ESCURO, 8, 2, 6))
		fbt.add_theme_color_override("font_color", COR_OURO if ativo else COR_SUB)

	# Atualiza slots de equipamento
	for slot in Inventario.SLOTS_EQUIP:
		var bt: Button = equip_slot_btns[slot]
		var ico: TextureRect = bt.get_node("Ico")
		var id: String = Inventario.equipado.get(slot, "")
		if id != "" and Inventario.CATALOGO_EQUIP.has(id):
			var rar: Color = Inventario.RARIDADE_CORES[Inventario.CATALOGO_EQUIP[id]["raridade"]]
			bt.add_theme_stylebox_override("normal", _sb(Color("1e171a"), rar, 8, 3, 6))
			ico.modulate = Color.WHITE
		else:
			bt.add_theme_stylebox_override("normal", _sb(COR_SLOT, COR_OURO_ESCURO, 8, 2, 6))
			ico.modulate = Color(1, 1, 1, 0.22)

	# Atualiza 3 slots de cartas (A / S / D)
	var teclas := ["A", "S", "D"]
	for i in 3:
		var bt: Button = carta_slot_btns[i]
		var cid: String = Inventario.cartas_equipadas[i]
		var em_foco: bool = (i == slot_carta_foco)
		var nm: Label = bt.get_node("VBoxContainer/Nome") if bt.has_node("VBoxContainer/Nome") else bt.get_child(0).get_node("Nome")
		var ico: TextureRect = bt.get_child(0).get_node("Ico")
		var kp: Label = bt.get_child(0).get_node("Key")
		kp.text = "▶ ATALHO [%s]" % teclas[i] if em_foco else "ATALHO [%s]" % teclas[i]
		if cid != "" and Inventario.CATALOGO_CARTAS.has(cid):
			var c: Dictionary = Inventario.CATALOGO_CARTAS[cid]
			var rar: Color = Inventario.RARIDADE_CORES[c["raridade"]]
			bt.add_theme_stylebox_override("normal", _sb(Color("221822"), COR_OURO if em_foco else rar, 10, 4 if em_foco else 2, 6))
			nm.text = String(c["nome"])
			ico.texture = ICONES_CARTA.get(c["tipo"], ICONES_CARTA["vento"])
			ico.modulate = Color.WHITE
		else:
			bt.add_theme_stylebox_override("normal", _sb(COR_SLOT, COR_OURO if em_foco else COR_OURO_ESCURO, 10, 3 if em_foco else 2, 6))
			nm.text = "(vazio)"
			ico.texture = ICONES_CARTA["vento"]
			ico.modulate = Color(1, 1, 1, 0.16)

	# Atualiza passivas na coluna esquerda
	for ch in lista_passivas.get_children():
		ch.queue_free()
	var algum := false
	for i in 3:
		var cid: String = Inventario.cartas_equipadas[i]
		if cid != "" and Inventario.CATALOGO_CARTAS.has(cid):
			algum = true
			var c: Dictionary = Inventario.CATALOGO_CARTAS[cid]
			var pl := Label.new()
			pl.text = "• [%s] %s — %s" % [teclas[i], c["nome"], c["desc"]]
			pl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			pl.add_theme_font_size_override("font_size", 14)
			pl.add_theme_color_override("font_color", Inventario.RARIDADE_CORES[c["raridade"]])
			lista_passivas.add_child(pl)
	if not algum:
		var vazio := Label.new()
		vazio.text = "Nenhuma carta equipada."
		vazio.add_theme_font_size_override("font_size", 14)
		vazio.add_theme_color_override("font_color", COR_SUB)
		lista_passivas.add_child(vazio)

	_preencher_grade()

func _preencher_grade() -> void:
	for ch in grade_bolsa.get_children():
		ch.queue_free()

	var itens_exibidos: Array = []
	if filtro in ["todos", "equip"]:
		for id in Inventario.bolsa_equip:
			if not Inventario.CATALOGO_EQUIP.has(id):
				continue
			var it: Dictionary = Inventario.CATALOGO_EQUIP[id]
			if busca != "" and not String(it["nome"]).to_lower().contains(busca):
				continue
			itens_exibidos.append({"kind": "equip", "id": id, "data": it})
	if filtro in ["todos", "cartas"]:
		for cid in Inventario.colecao_cartas:
			if not Inventario.CATALOGO_CARTAS.has(cid):
				continue
			var c: Dictionary = Inventario.CATALOGO_CARTAS[cid]
			if busca != "" and not String(c["nome"]).to_lower().contains(busca):
				continue
			itens_exibidos.append({"kind": "carta", "id": cid, "data": c})

	var total_itens := Inventario.bolsa_equip.size() + Inventario.colecao_cartas.size()
	peso_lbl.text = "%d / 30" % total_itens
	peso_bar.value = mini(30, total_itens)

	var total_slots := maxi(30, int(ceil(itens_exibidos.size() / 6.0)) * 6)
	var teclas := ["A", "S", "D"]
	for idx in total_slots:
		if idx < itens_exibidos.size():
			var entry: Dictionary = itens_exibidos[idx]
			var d: Dictionary = entry["data"]
			var rar: Color = Inventario.RARIDADE_CORES[d["raridade"]]
			var bt := Button.new()
			bt.custom_minimum_size = Vector2(98, 98)
			bt.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			var esta_eq := false
			var badge_txt := ""
			if entry["kind"] == "equip":
				esta_eq = Inventario.equipado.get(d["slot"], "") == entry["id"]
				badge_txt = "★" if esta_eq else ""
				bt.pressed.connect(func(): Inventario.equipar_item(entry["id"]))
				bt.mouse_entered.connect(func():
					detalhe_lbl.text = "[%s] %s — HP +%d | ATK +%d | DEF +%d | VEL +%.1f" % [
						Inventario.SLOTS_NOMES[d["slot"]], d["nome"], d["hp"], d["atk"], d["def"], d["vel"]
					]
				)
			else:
				var slot_c: int = Inventario.cartas_equipadas.find(entry["id"])
				esta_eq = slot_c >= 0
				badge_txt = teclas[slot_c] if esta_eq else ""
				bt.pressed.connect(func(): _equipar_carta_no_slot(entry["id"], slot_carta_foco))
				bt.mouse_entered.connect(func():
					detalhe_lbl.text = "[Carta • %s] %s — %s  (equipa no atalho %s)" % [
						String(d["tipo"]).to_upper(), d["nome"], d["desc"], teclas[slot_carta_foco]
					]
				)
			bt.add_theme_stylebox_override("normal", _sb(Color("22181f") if esta_eq else Color("140f12"), rar, 8, 3 if esta_eq else 2, 4))
			bt.add_theme_stylebox_override("hover", _sb(Color("2d2026"), COR_OURO, 8, 3, 4))

			var ico := TextureRect.new()
			ico.texture = ICONES_EQUIP[d["slot"]] if entry["kind"] == "equip" else ICONES_CARTA.get(d["tipo"], ICONES_CARTA["vento"])
			ico.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			ico.offset_left = 10
			ico.offset_top = 10
			ico.offset_right = -10
			ico.offset_bottom = -10
			ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
			bt.add_child(ico)

			if badge_txt != "":
				var bg := Label.new()
				bg.text = badge_txt
				bg.position = Vector2(68, 4)
				bg.size = Vector2(26, 24)
				bg.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
				bg.add_theme_font_size_override("font_size", 16)
				bg.add_theme_color_override("font_color", COR_OURO)
				bg.add_theme_color_override("font_outline_color", Color.BLACK)
				bg.add_theme_constant_override("outline_size", 4)
				bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
				bt.add_child(bg)

			grade_bolsa.add_child(bt)
		else:
			var vazio := Panel.new()
			vazio.custom_minimum_size = Vector2(98, 98)
			vazio.add_theme_stylebox_override("panel", _sb(Color("0e0a0c"), Color("342820"), 8, 1, 0))
			grade_bolsa.add_child(vazio)
