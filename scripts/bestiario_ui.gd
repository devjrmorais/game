extends PanelContainer

signal fechado

const COR_FUNDO := Color("120e10")
const COR_PAINEL := Color("1a1416")
const COR_OURO := Color("c9a26b")
const COR_OURO_ESC := Color("6e5435")
const COR_TEXTO := Color("efe4d2")
const COR_SUB := Color("b8a894")
const COR_MVP := Color("f87171")

var aba := "mobs"  # mobs, chefes, regioes, elementos, historia
var mapa_filtro := "Todos"
var arq_filtro := "Todos"
var nivel_filtro := 0
var busca := ""

var lista_vb := VBoxContainer.new()
var resumo_lbl := Label.new()
var opt_mapa := OptionButton.new()
var opt_arq := OptionButton.new()
var spin_lvl := SpinBox.new()
var campo_busca := LineEdit.new()
var filtros_box := HBoxContainer.new()
var botoes_aba := {}

func _ready() -> void:
	position = Vector2(96, 54)
	size = Vector2(1728, 972)
	add_theme_stylebox_override("panel", _sb(COR_FUNDO, COR_OURO, 14, 3, 18))

	var root_vb := VBoxContainer.new()
	root_vb.add_theme_constant_override("separation", 12)
	add_child(root_vb)

	# Cabecalho
	var topo := HBoxContainer.new()
	topo.add_theme_constant_override("separation", 10)
	var tit := Label.new()
	tit.text = "BESTIÁRIO DE ETHERIA  •  1.500 MOBS (NV. 1–50)"
	tit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tit.add_theme_font_size_override("font_size", 24)
	tit.add_theme_color_override("font_color", COR_OURO)
	topo.add_child(tit)

	var abas_spec := [
		["mobs", "1.500 Mobs"],
		["chefes", "14 Chefes"],
		["regioes", "6 Regiões"],
		["elementos", "Elementos & IA"],
		["historia", "História & Missão"],
	]
	for spec in abas_spec:
		var bt := Button.new()
		bt.text = spec[1]
		bt.custom_minimum_size = Vector2(148, 42)
		var aid: String = spec[0]
		bt.pressed.connect(func():
			aba = aid
			atualizar()
		)
		bt.add_theme_stylebox_override("normal", _sb(Color("241a1d"), COR_OURO_ESC, 8, 2, 6))
		topo.add_child(bt)
		botoes_aba[aid] = bt

	var fechar := Button.new()
	fechar.text = "✕ Fechar (B)"
	fechar.custom_minimum_size = Vector2(138, 42)
	fechar.pressed.connect(func(): fechado.emit())
	fechar.add_theme_stylebox_override("normal", _sb(Color("28181b"), COR_OURO_ESC, 8, 2, 6))
	topo.add_child(fechar)
	root_vb.add_child(topo)

	# Barra de filtros (aba Mobs)
	filtros_box.add_theme_constant_override("separation", 12)
	opt_mapa.add_item("Todas as Regiões")
	opt_mapa.set_item_metadata(0, "Todos")
	for i in range(Bestiario.mapas.size()):
		var mp: Dictionary = Bestiario.mapas[i]
		var curto := String(mp.get("nome", ""))
		var txt := "%s (Nv.%d–%d)" % [curto, int(mp.get("min_lvl", 1)), int(mp.get("max_lvl", 50))]
		opt_mapa.add_item(txt)
		opt_mapa.set_item_metadata(i + 1, curto)
	opt_mapa.custom_minimum_size = Vector2(260, 42)
	opt_mapa.item_selected.connect(func(idx):
		mapa_filtro = String(opt_mapa.get_item_metadata(idx))
		atualizar()
	)
	filtros_box.add_child(opt_mapa)

	opt_arq.add_item("Todos")
	for arq in Bestiario.arquetipos:
		opt_arq.add_item(String(arq))
	opt_arq.custom_minimum_size = Vector2(180, 42)
	opt_arq.item_selected.connect(func(idx):
		arq_filtro = opt_arq.get_item_text(idx)
		atualizar()
	)
	filtros_box.add_child(opt_arq)

	var l_lbl := Label.new()
	l_lbl.text = "Nv (0=Todos):"
	l_lbl.add_theme_color_override("font_color", COR_SUB)
	filtros_box.add_child(l_lbl)

	spin_lvl.min_value = 0
	spin_lvl.max_value = 50
	spin_lvl.value = 0
	spin_lvl.custom_minimum_size = Vector2(96, 42)
	spin_lvl.value_changed.connect(func(v):
		nivel_filtro = int(v)
		atualizar()
	)
	filtros_box.add_child(spin_lvl)

	campo_busca.placeholder_text = "Buscar nome, submapa, elemento ou família..."
	campo_busca.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	campo_busca.custom_minimum_size = Vector2(0, 42)
	campo_busca.text_changed.connect(func(t):
		busca = t
		atualizar()
	)
	filtros_box.add_child(campo_busca)
	root_vb.add_child(filtros_box)

	resumo_lbl.add_theme_font_size_override("font_size", 15)
	resumo_lbl.add_theme_color_override("font_color", COR_SUB)
	resumo_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root_vb.add_child(resumo_lbl)

	# Area rolavel de conteudo
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lista_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lista_vb.add_theme_constant_override("separation", 8)
	scroll.add_child(lista_vb)
	root_vb.add_child(scroll)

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

func _destacar_abas() -> void:
	for aid: String in botoes_aba.keys():
		var bt: Button = botoes_aba[aid]
		var ativo := (aid == aba)
		var bg := Color("3b2a1c") if ativo else Color("241a1d")
		var bd := COR_OURO if ativo else COR_OURO_ESC
		bt.add_theme_stylebox_override("normal", _sb(bg, bd, 8, 2, 6))
		bt.add_theme_color_override("font_color", COR_OURO if ativo else COR_TEXTO)

func _label(txt: String, cor: Color, tam: int = 15, min_w: float = 0.0, wrap: bool = false) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_color_override("font_color", cor)
	l.add_theme_font_size_override("font_size", tam)
	if min_w > 0.0:
		l.custom_minimum_size = Vector2(min_w, 0)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l

func atualizar() -> void:
	for ch in lista_vb.get_children():
		ch.queue_free()
	filtros_box.visible = (aba == "mobs")
	_destacar_abas()

	match aba:
		"mobs":
			_render_mobs()
		"chefes":
			_render_chefes()
		"regioes":
			_render_regioes()
		"elementos":
			_render_elementos()
		_:
			_render_historia()

func _render_mobs() -> void:
	var itens := Bestiario.filtrar(mapa_filtro, arq_filtro, nivel_filtro, busca, 90)
	var qtd_mvp := Bestiario.contar_somente_mvp()
	resumo_lbl.text = "Exibindo %d registros (de %d monstros únicos • 6 regiões • 50 níveis × 30 mobs/nível • %d Luz/Trevas = Somente MVP)" % [
		itens.size(), Bestiario.total(), qtd_mvp
	]

	# Cabecalho das colunas
	var hdr := PanelContainer.new()
	hdr.add_theme_stylebox_override("panel", _sb(Color("241a1d"), COR_OURO_ESC, 6, 1, 7))
	var hhb := HBoxContainer.new()
	hhb.add_theme_constant_override("separation", 12)
	hhb.add_child(_label("Nv / Monstro", COR_OURO, 14, 300))
	hhb.add_child(_label("Arquétipo", COR_OURO, 14, 110))
	hhb.add_child(_label("Região / Submapa", COR_OURO, 14, 240))
	hhb.add_child(_label("Elem. / Raridade", COR_OURO, 14, 185))
	hhb.add_child(_label("Atributos (HP/ATK/DEF/SPD/XP/Ouro)", COR_OURO, 14, 430))
	hhb.add_child(_label("Carta / Drop", COR_OURO, 14, 180))
	hdr.add_child(hhb)
	lista_vb.add_child(hdr)

	for m: Dictionary in itens:
		var pode_drop := Bestiario.drop_carta_permitido(m)
		var rar := String(m.get("raridade", "Comum"))
		var elem := String(m.get("elemento", ""))
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", _sb(COR_PAINEL, Color("5a3034") if not pode_drop else COR_OURO_ESC, 6, 1, 7))
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 12)
		p.add_child(hb)

		hb.add_child(_label("Nv.%02d  %s" % [int(m.get("level", 1)), m.get("nome", "")], COR_OURO, 15, 300))
		hb.add_child(_label(String(m.get("arquetipo", "")), Color("a8e0ff"), 14, 110))
		hb.add_child(_label("%s • %s" % [m.get("regiao", ""), m.get("mapa", "")], COR_SUB, 13, 240))

		var cor_elem := COR_MVP if not pode_drop else Bestiario.cor_raridade(rar)
		hb.add_child(_label("%s • %s" % [elem, rar], cor_elem, 14, 185))

		var st_lbl := _label("HP:%d  ATK:%d  DEF:%d  SPD:%.2f  XP:%d  Ouro:%.2f" % [
			int(m.get("hp", 0)), int(m.get("atk", 0)), int(m.get("def", 0)),
			float(m.get("spd", 1.0)), int(m.get("xp", 0)), float(m.get("gold", 0.0))
		], COR_TEXTO, 14, 430)
		hb.add_child(st_lbl)

		var txt_drop := ("★ Somente MVP (0%)" if not pode_drop else "Drop: %.2f%%" % float(m.get("drop_carta_pct", 0.0)))
		var d_lbl := _label(txt_drop, COR_MVP if not pode_drop else Color("86efac"), 14, 180)
		d_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(d_lbl)
		var hab := String(m.get("habilidade", ""))
		var drp := String(m.get("drop", ""))
		p.tooltip_text = "%s (%s)\nHabilidade: %s\nDrops: %s\nPercepção: %d px | Respawn: %ds | Agressivo: %s\nCarta: %s" % [
			String(m.get("nome", "")),
			String(m.get("familia", "")),
			hab if hab != "" else "—",
			drp if drp != "" else "—",
			int(m.get("percepcao_px", 0)),
			int(m.get("respawn_s", 0)),
			"Sim" if bool(m.get("agressivo", false)) else "Não",
			String(m.get("carta", "—")),
		]
		lista_vb.add_child(p)

func _render_chefes() -> void:
	resumo_lbl.text = "%d Chefes e Mini-chefes de Etheria (Nv. 5–50) • HP base (escala em grupo: 2J=1.65×, 3J=2.20×, 4J=2.70×):" % Bestiario.chefes.size()
	for c: Dictionary in Bestiario.chefes:
		var tipo := String(c.get("tipo", "Chefe"))
		var borda := Color("ff4d6d")
		var fundo := Color("221418")
		if tipo == "Chefe Final":
			borda = Color("fbbf24")
			fundo = Color("2b1b12")
		elif tipo == "Mini-chefe":
			borda = Color("60a5fa")
			fundo = Color("161c24")

		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", _sb(fundo, borda, 10, 2, 15))
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 4)

		var elem := String(c.get("elemento", ""))
		var tag_mvp := "  •  ★ CARTA EXCLUSIVA MVP" if (elem == "Luz" or elem == "Trevas") else ""
		vb.add_child(_label("★ %s  [%s • Nv.%d • %s]%s" % [
			c.get("nome", ""), tipo, int(c.get("level", 1)), c.get("regiao", c.get("mapa", "")), tag_mvp
		], Color("ffe8b0") if tipo == "Chefe Final" else Color("ffd4de"), 21))

		vb.add_child(_label("HP: %s  |  Fases: %d  |  Grupo rec.: %d jog.  |  Elemento: %s  |  Fraqueza: %s  |  Missão: %s" % [
			_fmt_num(int(c.get("hp", 0))),
			int(c.get("fases", 1)),
			int(c.get("jogadores", 1)),
			elem,
			String(c.get("fraqueza", "—")),
			String(c.get("missao", "—")),
		], COR_TEXTO, 15, 0.0, true))

		var mec := String(c.get("mecanicas", ""))
		if mec != "":
			vb.add_child(_label("Mecânicas: " + mec, COR_SUB, 14, 0.0, true))

		var recs: Array = c.get("recompensas", [])
		var drop_c := String(c.get("drop_carta", ""))
		vb.add_child(_label("Carta: %s  |  Recompensas: %s" % [
			drop_c if drop_c != "" else "—",
			", ".join(PackedStringArray(recs))
		], COR_OURO, 14, 0.0, true))

		p.add_child(vb)
		lista_vb.add_child(p)

func _render_regioes() -> void:
	resumo_lbl.text = "%d grandes territórios exploráveis de Etheria • %d submapas iniciais em Campos de Aurora (AU01–AU10):" % [
		Bestiario.regioes.size(), Bestiario.submapas_aurora.size()
	]
	for r: Dictionary in Bestiario.regioes:
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", _sb(COR_PAINEL, COR_OURO, 10, 2, 14))
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 4)
		var elems := ", ".join(PackedStringArray(r.get("elementos", [])))
		vb.add_child(_label("%s  (Nv.%d–%d • %d mobs)" % [
			r.get("nome", ""), int(r.get("min_lvl", 1)), int(r.get("max_lvl", 50)), int(r.get("qtd_mobs", 0))
		], COR_OURO, 21))
		vb.add_child(_label("Tema: %s  |  Clima: %s  |  Elementos: %s  |  Cores: %s" % [
			r.get("tema", ""), r.get("clima", ""), elems, r.get("cores", "")
		], COR_TEXTO, 15, 0.0, true))
		vb.add_child(_label("Cidade: %s  |  Castelo: %s  |  Dungeon: %s  |  Cristal: %s" % [
			r.get("cidade", ""), r.get("castelo", ""), r.get("dungeon", ""), r.get("cristal", "")
		], Color("a8e0ff"), 14, 0.0, true))
		vb.add_child(_label("Mini-chefe: %s  |  Chefe: %s  |  Missão: %s" % [
			r.get("miniboss", ""), r.get("chefe", ""), r.get("missao", "")
		], Color("ffd4de"), 14, 0.0, true))
		vb.add_child(_label("Vegetação: " + String(r.get("vegetacao", "")), COR_SUB, 13, 0.0, true))
		p.add_child(vb)
		lista_vb.add_child(p)

	if Bestiario.submapas_aurora.size() > 0:
		var sp := PanelContainer.new()
		sp.add_theme_stylebox_override("panel", _sb(Color("181316"), COR_OURO_ESC, 10, 2, 14))
		var svb := VBoxContainer.new()
		svb.add_theme_constant_override("separation", 8)
		svb.add_child(_label("Submapas de Campos de Aurora (AU01–AU10)", COR_OURO, 19))
		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 18)
		grid.add_theme_constant_override("v_separation", 6)
		for sm: Dictionary in Bestiario.submapas_aurora:
			var item_lbl := _label("• %s — %s  (Nv.%s • %s)" % [
				sm.get("id", ""), sm.get("nome", ""), sm.get("lvl", ""), sm.get("tipo", "")
			], COR_TEXTO, 14, 680)
			grid.add_child(item_lbl)
		svb.add_child(grid)
		sp.add_child(svb)
		lista_vb.add_child(sp)

func _render_elementos() -> void:
	resumo_lbl.text = "Regras elementais, raridades de carta, escala de HP em grupo, 5 arquétipos e 12 comportamentos de IA:"

	# Regra critica Luz/Trevas MVP
	var alerta := PanelContainer.new()
	alerta.add_theme_stylebox_override("panel", _sb(Color("2b1518"), COR_MVP, 10, 2, 14))
	alerta.add_child(_label("⚠ REGRA CRÍTICA: " + Bestiario.regra_critica_mvp, Color("fecaca"), 16, 0.0, true))
	lista_vb.add_child(alerta)

	# Multiplicadores & Bonus elementais
	var p_el := PanelContainer.new()
	p_el.add_theme_stylebox_override("panel", _sb(COR_PAINEL, COR_OURO, 10, 2, 14))
	var v_el := VBoxContainer.new()
	v_el.add_theme_constant_override("separation", 6)
	v_el.add_child(_label("Multiplicadores Elementais", COR_OURO, 19))
	var mults := Bestiario.multiplicadores_elementais
	v_el.add_child(_label("Fraqueza: %.2f×  |  Neutro: %.2f×  |  Resistência: %.2f×  |  Alta Resistência: %.2f×" % [
		float(mults.get("fraqueza", 1.25)),
		float(mults.get("neutro", 1.0)),
		float(mults.get("resistencia", 0.8)),
		float(mults.get("alta_resistencia", 0.6)),
	], Color("a8e0ff"), 15))
	v_el.add_child(_label("Bônus das Cartas Elementais:", COR_OURO, 16))
	for el_nome: String in Bestiario.bonus_cartas.keys():
		var vants: Array = Bestiario.vantagens_elementais.get(el_nome, [])
		var v_txt := ("  |  Forte contra: " + ", ".join(PackedStringArray(vants))) if vants.size() > 0 else ""
		var cor_l := COR_MVP if (el_nome == "Luz" or el_nome == "Trevas") else COR_TEXTO
		v_el.add_child(_label("• %s: %s%s" % [el_nome, String(Bestiario.bonus_cartas[el_nome]), v_txt], cor_l, 14, 0.0, true))
	p_el.add_child(v_el)
	lista_vb.add_child(p_el)

	# Raridades & Escala de Grupo
	var p_rg := PanelContainer.new()
	p_rg.add_theme_stylebox_override("panel", _sb(COR_PAINEL, COR_OURO_ESC, 10, 2, 14))
	var v_rg := VBoxContainer.new()
	v_rg.add_theme_constant_override("separation", 6)
	v_rg.add_child(_label("Raridades de Carta (Drop base por raridade)", COR_OURO, 18))
	var r_hb := HBoxContainer.new()
	r_hb.add_theme_constant_override("separation", 22)
	for r_nome: String in Bestiario.raridades_cartas.keys():
		var rinfo: Dictionary = Bestiario.raridades_cartas[r_nome]
		r_hb.add_child(_label("%s: %.2f%%" % [r_nome, float(rinfo.get("drop_pct", 0.0))], Color(String(rinfo.get("cor", "#ffffff"))), 15))
	v_rg.add_child(r_hb)

	var esc := Bestiario.escala_grupo_hp
	v_rg.add_child(_label("Escala de HP dos Chefes por Grupo:   1J = %.2f×   |   2J = %.2f×   |   3J = %.2f×   |   4J = %.2f×" % [
		float(esc.get("1", 1.0)), float(esc.get("2", 1.65)), float(esc.get("3", 2.2)), float(esc.get("4", 2.7))
	], COR_TEXTO, 15))
	p_rg.add_child(v_rg)
	lista_vb.add_child(p_rg)

	# 5 Arquetipos
	var p_aq := PanelContainer.new()
	p_aq.add_theme_stylebox_override("panel", _sb(COR_PAINEL, COR_OURO_ESC, 10, 2, 14))
	var v_aq := VBoxContainer.new()
	v_aq.add_theme_constant_override("separation", 5)
	v_aq.add_child(_label("5 Arquétipos de Combate", COR_OURO, 18))
	for aq: Dictionary in Bestiario.arquetipos_info:
		v_aq.add_child(_label("• %s (%s) — HP×%.2f  ATK×%.2f  DEF×%.2f  SPD %.2f  XP×%.2f  |  %s" % [
			aq.get("nome", ""), aq.get("perfil", ""),
			float(aq.get("hp_m", 1.0)), float(aq.get("atk_m", 1.0)),
			float(aq.get("def_m", 1.0)), float(aq.get("spd", 1.4)),
			float(aq.get("xp_m", 1.0)), aq.get("desc", ""),
		], COR_TEXTO, 14, 0.0, true))
	p_aq.add_child(v_aq)
	lista_vb.add_child(p_aq)

	# 12 Comportamentos de IA
	var p_ia := PanelContainer.new()
	p_ia.add_theme_stylebox_override("panel", _sb(COR_PAINEL, COR_OURO_ESC, 10, 2, 14))
	var v_ia := VBoxContainer.new()
	v_ia.add_theme_constant_override("separation", 6)
	v_ia.add_child(_label("12 Comportamentos de IA dos Monstros", COR_OURO, 18))
	var ia_grid := GridContainer.new()
	ia_grid.columns = 2
	ia_grid.add_theme_constant_override("h_separation", 20)
	ia_grid.add_theme_constant_override("v_separation", 6)
	for ia: Dictionary in Bestiario.comportamentos_ia:
		ia_grid.add_child(_label("• %s: %s" % [ia.get("nome", ""), ia.get("desc", "")], COR_SUB, 14, 720, true))
	v_ia.add_child(ia_grid)
	p_ia.add_child(v_ia)
	lista_vb.add_child(p_ia)

func _render_historia() -> void:
	resumo_lbl.text = "Missão Atual: " + Bestiario.texto_quest_atual()
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _sb(COR_PAINEL, COR_OURO, 10, 2, 20))
	var lbl := Label.new()
	lbl.text = Bestiario.HISTORIA_LORE
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.add_theme_font_size_override("font_size", 20)
	lbl.add_theme_color_override("font_color", COR_TEXTO)
	card.add_child(lbl)
	lista_vb.add_child(card)

func _fmt_num(valor: int) -> String:
	var s := str(valor)
	var out := ""
	var cont := 0
	for i in range(s.length() - 1, -1, -1):
		if cont > 0 and cont % 3 == 0:
			out = "." + out
		out = s[i] + out
		cont += 1
	return out
