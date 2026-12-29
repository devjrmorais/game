extends Control

var painel: PanelContainer
var abas: TabContainer

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false

	painel = PanelContainer.new()
	painel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	painel.offset_left = 64
	painel.offset_top = 54
	painel.offset_right = -64
	painel.offset_bottom = -54
	var painel_style := StyleBoxFlat.new()
	painel_style.bg_color = Color(0.055, 0.035, 0.09, 0.97)
	painel_style.border_color = Color("b18aff")
	painel_style.set_border_width_all(2)
	painel_style.set_corner_radius_all(18)
	painel_style.content_margin_left = 24
	painel_style.content_margin_right = 24
	painel_style.content_margin_top = 18
	painel_style.content_margin_bottom = 18
	painel.add_theme_stylebox_override("panel", painel_style)
	add_child(painel)

	var conteudo := VBoxContainer.new()
	conteudo.add_theme_constant_override("separation", 14)
	painel.add_child(conteudo)

	var topo := HBoxContainer.new()
	conteudo.add_child(topo)
	var titulo := Label.new()
	titulo.text = "CARTAS E EQUIPAMENTOS"
	titulo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titulo.add_theme_font_size_override("font_size", 28)
	titulo.add_theme_color_override("font_color", Color("ffd47e"))
	topo.add_child(titulo)

	var fechar := Button.new()
	fechar.text = "VOLTAR"
	fechar.pressed.connect(fechar_inventario)
	topo.add_child(fechar)

	abas = TabContainer.new()
	abas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	conteudo.add_child(abas)
	Inventario.inventario_alterado.connect(_reconstruir)
	_reconstruir()

func abrir() -> void:
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_reconstruir()

func fechar_inventario() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _reconstruir() -> void:
	for filho in abas.get_children():
		abas.remove_child(filho)
		filho.queue_free()
	abas.add_child(_criar_aba_cartas())
	abas.add_child(_criar_aba_equipamentos())

func _criar_aba_cartas() -> Control:
	var rolagem := ScrollContainer.new()
	rolagem.name = "Cartas"
	rolagem.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var lista := VBoxContainer.new()
	lista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lista.add_theme_constant_override("separation", 10)
	rolagem.add_child(lista)

	var instrucoes := Label.new()
	instrucoes.text = "Selecione até 3 cartas para levar à arena. As cartas equipadas concedem bônus passivos."
	instrucoes.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lista.add_child(instrucoes)
	for id in Inventario.colecao_cartas:
		if not Inventario.CATALOGO_CARTAS.has(id):
			continue
		var dados: Dictionary = Inventario.CATALOGO_CARTAS[id]
		var item := _criar_linha()
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var nome := Label.new()
		nome.text = "%s  •  %s" % [dados["nome"], Inventario.RARIDADE_NOMES.get(dados["raridade"], "Comum")]
		nome.add_theme_font_size_override("font_size", 17)
		nome.add_theme_color_override("font_color", Inventario.RARIDADE_CORES.get(dados["raridade"], Color.WHITE))
		info.add_child(nome)
		var descricao := Label.new()
		descricao.text = String(dados["desc"])
		descricao.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		descricao.add_theme_font_size_override("font_size", 13)
		info.add_child(descricao)
		item.add_child(info)

		var slot := Inventario.cartas_equipadas.find(id)
		var acao := Button.new()
		acao.text = "Remover (slot %d)" % (slot + 1) if slot >= 0 else "Equipar"
		acao.pressed.connect(Inventario.equipar_carta.bind(String(id)))
		item.add_child(acao)
		lista.add_child(item)

	if Inventario.colecao_cartas.is_empty():
		lista.add_child(_mensagem_vazia("Nenhuma carta encontrada. Derrote inimigos para coletar cartas."))
	return rolagem

func _criar_aba_equipamentos() -> Control:
	var rolagem := ScrollContainer.new()
	rolagem.name = "Equipamentos"
	rolagem.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var lista := VBoxContainer.new()
	lista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lista.add_theme_constant_override("separation", 10)
	rolagem.add_child(lista)

	var instrucoes := Label.new()
	instrucoes.text = "Equipe uma peça por categoria. Itens equipados concedem bônus de combate."
	lista.add_child(instrucoes)
	for slot in Inventario.SLOTS_EQUIP:
		var equipado_id: String = Inventario.equipado.get(slot, "")
		var nome_equipado := "Vazio"
		if Inventario.CATALOGO_EQUIP.has(equipado_id):
			nome_equipado = String(Inventario.CATALOGO_EQUIP[equipado_id]["nome"])
		var titulo_slot := Label.new()
		titulo_slot.text = "%s — Equipado: %s" % [Inventario.SLOTS_NOMES[slot], nome_equipado]
		titulo_slot.add_theme_font_size_override("font_size", 17)
		titulo_slot.add_theme_color_override("font_color", Color("ffd47e"))
		lista.add_child(titulo_slot)

		var encontrados := 0
		for id in Inventario.bolsa_equip:
			if not Inventario.CATALOGO_EQUIP.has(id):
				continue
			var dados: Dictionary = Inventario.CATALOGO_EQUIP[id]
			if dados["slot"] != slot:
				continue
			encontrados += 1
			var item := _criar_linha()
			var nome := Label.new()
			nome.text = "%s  •  %s  •  ATK %d / HP %d / DEF %d / VEL %.2f" % [
				dados["nome"],
				Inventario.RARIDADE_NOMES.get(dados["raridade"], "Comum"),
				int(dados["atk"]), int(dados["hp"]), int(dados["def"]), float(dados["vel"])
			]
			nome.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			nome.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			nome.add_theme_color_override("font_color", Inventario.RARIDADE_CORES.get(dados["raridade"], Color.WHITE))
			item.add_child(nome)
			var acao := Button.new()
			acao.text = "Desequipar" if equipado_id == id else "Equipar"
			acao.pressed.connect(Inventario.equipar_item.bind(String(id)))
			item.add_child(acao)
			lista.add_child(item)
		if encontrados == 0:
			lista.add_child(_mensagem_vazia("Nenhuma peça disponível neste espaço."))

	var bonus: Dictionary = Inventario.bonus_totais()
	var resumo := Label.new()
	resumo.text = "Bônus totais: ATK +%d  •  HP +%d  •  DEF +%d  •  VEL +%.2f" % [
		int(bonus["atk"]), int(bonus["hp"]), int(bonus["def"]), float(bonus["vel"])
	]
	resumo.add_theme_font_size_override("font_size", 16)
	resumo.add_theme_color_override("font_color", Color("8fe3ff"))
	lista.add_child(resumo)
	return rolagem

func _criar_linha() -> PanelContainer:
	var linha := PanelContainer.new()
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = Color(0.12, 0.08, 0.18, 0.94)
	estilo.border_color = Color(0.38, 0.29, 0.52, 0.8)
	estilo.set_border_width_all(1)
	estilo.set_corner_radius_all(10)
	estilo.content_margin_left = 12
	estilo.content_margin_right = 12
	estilo.content_margin_top = 8
	estilo.content_margin_bottom = 8
	linha.add_theme_stylebox_override("panel", estilo)
	var conteudo := HBoxContainer.new()
	conteudo.add_theme_constant_override("separation", 12)
	linha.add_child(conteudo)
	return linha

func _mensagem_vazia(texto: String) -> Label:
	var mensagem := Label.new()
	mensagem.text = texto
	mensagem.add_theme_color_override("font_color", Color(0.78, 0.74, 0.84))
	return mensagem
