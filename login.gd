extends Control

const ORDEM := ["tigre", "dragao", "lived", "aurora"]

class CamadaBrasas extends Control:
	var cor := Color("ff7a2f")
	var brasas: Array = []
	var tempo := 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		for i in 44:
			brasas.append({
				"pos": Vector2(randf() * 1920.0, randf() * 1080.0),
				"vel": Vector2(randf_range(-24.0, 24.0), randf_range(-36.0, -88.0)),
				"raio": randf_range(2.0, 5.2),
				"fase": randf() * TAU,
			})

	func _process(delta: float) -> void:
		tempo += delta
		for b in brasas:
			b["pos"] += b["vel"] * delta
			b["pos"].x += sin(tempo * 1.4 + float(b["fase"])) * 12.0 * delta
			if b["pos"].y < -16.0:
				b["pos"] = Vector2(randf() * 1920.0, 1096.0)
		queue_redraw()

	func _draw() -> void:
		for b in brasas:
			var alfa := 0.28 + 0.42 * (0.5 + 0.5 * sin(tempo * 2.5 + float(b["fase"])))
			draw_circle(b["pos"], float(b["raio"]), Color(cor.r, cor.g, cor.b, alfa))

var selecionado := "tigre"
var classe_selecionada := "gladiador"
var cards := {}
var badges_sel := {}
var sprites_prev := {}
var classe_info_lbl := Label.new()
var botao_entrar := Button.new()
var camada_brasas := CamadaBrasas.new()

func _ready() -> void:
	selecionado = EstadoJogo.personagem_id
	if not EstadoJogo.PERSONAGENS.has(selecionado):
		selecionado = "tigre"
	classe_selecionada = String(EstadoJogo.PERSONAGENS[selecionado]["classe_id"])
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var fundo := TextureRect.new()
	fundo.texture = preload("res://assets/fundo.png")
	fundo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fundo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	fundo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(fundo)

	var escurecer := ColorRect.new()
	escurecer.color = Color(0.04, 0.02, 0.07, 0.72)
	escurecer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(escurecer)

	add_child(camada_brasas)

	var titulo := Label.new()
	titulo.text = "ETHERIA"
	titulo.position = Vector2(0, 32)
	titulo.size = Vector2(1920, 82)
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	titulo.add_theme_font_size_override("font_size", 68)
	titulo.add_theme_color_override("font_color", Color("ffd47e"))
	titulo.add_theme_color_override("font_outline_color", Color("2c0b06"))
	titulo.add_theme_constant_override("outline_size", 12)
	add_child(titulo)

	var subtitulo := Label.new()
	subtitulo.text = "A Guerra dos Fragmentos  •  Selecione seu Personagem"
	subtitulo.position = Vector2(0, 118)
	subtitulo.size = Vector2(1920, 36)
	subtitulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitulo.add_theme_font_size_override("font_size", 24)
	subtitulo.add_theme_color_override("font_color", Color(0.92, 0.88, 0.96, 0.92))
	subtitulo.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	subtitulo.add_theme_constant_override("outline_size", 5)
	add_child(subtitulo)

	# 4 personagens centralizados para viewport 1920x1080
	var card_w := 440.0
	var card_h := 590.0
	var espaco := 20.0
	var start_x := (1920.0 - (card_w * ORDEM.size() + espaco * (ORDEM.size() - 1))) / 2.0
	var start_y := 162.0

	for idx in ORDEM.size():
		var id: String = ORDEM[idx]
		var card := _criar_card(id, Vector2(start_x + idx * (card_w + espaco), start_y), Vector2(card_w, card_h))
		add_child(card)
		cards[id] = card

	classe_info_lbl.position = Vector2(0, 770)
	classe_info_lbl.size = Vector2(1920, 32)
	classe_info_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	classe_info_lbl.add_theme_font_size_override("font_size", 18)
	classe_info_lbl.add_theme_color_override("font_color", Color("e6dcf0"))
	add_child(classe_info_lbl)

	botao_entrar.position = Vector2(640, 822)
	botao_entrar.size = Vector2(640, 76)
	botao_entrar.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	botao_entrar.add_theme_font_size_override("font_size", 26)
	botao_entrar.add_theme_color_override("font_color", Color("140a14"))
	botao_entrar.add_theme_color_override("font_hover_color", Color("140a14"))
	botao_entrar.add_theme_color_override("font_pressed_color", Color("140a14"))
	botao_entrar.pressed.connect(_entrar)
	add_child(botao_entrar)

	var dica := Label.new()
	dica.text = "Escolha um herói (← / → ou 1–4)  •  Enter para entrar em Vila de Lunaris"
	dica.position = Vector2(0, 930)
	dica.size = Vector2(1920, 30)
	dica.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dica.add_theme_font_size_override("font_size", 18)
	dica.add_theme_color_override("font_color", Color(0.84, 0.80, 0.90, 0.82))
	add_child(dica)

	_atualizar_selecao()

func _criar_estilo_card(cor_borda: Color, largura_borda: int, cor_fundo: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = cor_fundo
	sb.border_color = cor_borda
	sb.set_border_width_all(largura_borda)
	sb.set_corner_radius_all(20)
	sb.shadow_color = Color(cor_borda.r, cor_borda.g, cor_borda.b, 0.28)
	sb.shadow_size = 18 if largura_borda >= 3 else 6
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	sb.content_margin_top = 16
	sb.content_margin_bottom = 16
	return sb

func _criar_card(id: String, pos: Vector2, tam: Vector2) -> PanelContainer:
	var dados: Dictionary = EstadoJogo.PERSONAGENS[id]
	var cor: Color = dados["cor"]
	var painel := PanelContainer.new()
	painel.position = pos
	painel.size = tam
	painel.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	painel.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			_selecionar(id)
			if ev.double_click:
				_entrar()
	)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	painel.add_child(vbox)

	var topo := HBoxContainer.new()
	vbox.add_child(topo)

	var classe_lbl := Label.new()
	classe_lbl.text = String(dados["titulo"]).to_upper()
	classe_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	classe_lbl.add_theme_font_size_override("font_size", 15)
	classe_lbl.add_theme_color_override("font_color", cor)
	topo.add_child(classe_lbl)

	var sel_pill := PanelContainer.new()
	var pill_sb := StyleBoxFlat.new()
	pill_sb.bg_color = cor
	pill_sb.set_corner_radius_all(10)
	pill_sb.content_margin_left = 12
	pill_sb.content_margin_right = 12
	pill_sb.content_margin_top = 3
	pill_sb.content_margin_bottom = 3
	sel_pill.add_theme_stylebox_override("panel", pill_sb)
	var sel_lbl := Label.new()
	sel_lbl.text = "SELECIONADO"
	sel_lbl.add_theme_font_size_override("font_size", 12)
	sel_lbl.add_theme_color_override("font_color", Color("120a18"))
	sel_pill.add_child(sel_lbl)
	topo.add_child(sel_pill)
	badges_sel[id] = sel_pill

	var moldura := Panel.new()
	moldura.custom_minimum_size = Vector2(0, 250)
	moldura.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	var m_sb := StyleBoxFlat.new()
	m_sb.bg_color = dados["cor_escura"]
	m_sb.border_color = Color(cor.r, cor.g, cor.b, 0.55)
	m_sb.set_border_width_all(2)
	m_sb.set_corner_radius_all(14)
	moldura.add_theme_stylebox_override("panel", m_sb)
	moldura.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(moldura)

	var retrato := TextureRect.new()
	retrato.texture = load(String(dados["retrato"]))
	retrato.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	retrato.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	retrato.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	retrato.offset_left = 6
	retrato.offset_top = 6
	retrato.offset_right = -6
	retrato.offset_bottom = -6
	retrato.mouse_filter = Control.MOUSE_FILTER_IGNORE
	moldura.add_child(retrato)

	var mini_bg := Panel.new()
	mini_bg.anchor_left = 1.0
	mini_bg.anchor_top = 1.0
	mini_bg.anchor_right = 1.0
	mini_bg.anchor_bottom = 1.0
	mini_bg.offset_left = -118
	mini_bg.offset_top = -118
	mini_bg.offset_right = -10
	mini_bg.offset_bottom = -10
	mini_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mini_sb := StyleBoxFlat.new()
	mini_sb.bg_color = Color(0.06, 0.04, 0.10, 0.85)
	mini_sb.border_color = cor
	mini_sb.set_border_width_all(2)
	mini_sb.set_corner_radius_all(12)
	mini_bg.add_theme_stylebox_override("panel", mini_sb)
	moldura.add_child(mini_bg)

	var anim_prev := _criar_sprite_preview(dados)
	anim_prev.position = Vector2(54, 62)
	anim_prev.scale = Vector2(0.52, 0.52)
	mini_bg.add_child(anim_prev)
	sprites_prev[id] = anim_prev

	var nome_lbl := Label.new()
	nome_lbl.text = String(dados["nome"])
	nome_lbl.add_theme_font_size_override("font_size", 32)
	nome_lbl.add_theme_color_override("font_color", Color.WHITE)
	nome_lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	nome_lbl.add_theme_constant_override("outline_size", 4)
	vbox.add_child(nome_lbl)

	var desc_lbl := Label.new()
	desc_lbl.text = String(dados["descricao"])
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_lbl.custom_minimum_size = Vector2(0, 50)
	desc_lbl.add_theme_font_size_override("font_size", 16)
	desc_lbl.add_theme_color_override("font_color", Color(0.86, 0.83, 0.90))
	vbox.add_child(desc_lbl)

	var stats: Dictionary = dados["stats"]
	for chave in stats.keys():
		var linha := HBoxContainer.new()
		linha.add_theme_constant_override("separation", 12)
		var s_lbl := Label.new()
		s_lbl.text = String(chave)
		s_lbl.custom_minimum_size = Vector2(108, 0)
		s_lbl.add_theme_font_size_override("font_size", 16)
		s_lbl.add_theme_color_override("font_color", Color(0.92, 0.90, 0.95))
		linha.add_child(s_lbl)

		var pb := ProgressBar.new()
		pb.max_value = 100
		pb.value = float(stats[chave])
		pb.show_percentage = false
		pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pb.custom_minimum_size = Vector2(0, 14)
		var pb_bg := StyleBoxFlat.new()
		pb_bg.bg_color = Color(0.14, 0.11, 0.19, 0.95)
		pb_bg.set_corner_radius_all(6)
		var pb_fill := StyleBoxFlat.new()
		pb_fill.bg_color = cor
		pb_fill.set_corner_radius_all(6)
		pb.add_theme_stylebox_override("background", pb_bg)
		pb.add_theme_stylebox_override("fill", pb_fill)
		linha.add_child(pb)

		var val_lbl := Label.new()
		val_lbl.text = str(int(stats[chave]))
		val_lbl.custom_minimum_size = Vector2(36, 0)
		val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		val_lbl.add_theme_font_size_override("font_size", 15)
		val_lbl.add_theme_color_override("font_color", cor)
		linha.add_child(val_lbl)
		vbox.add_child(linha)

	var esp_box := PanelContainer.new()
	var esp_sb := StyleBoxFlat.new()
	esp_sb.bg_color = Color(cor.r * 0.25, cor.g * 0.25, cor.b * 0.25, 0.6)
	esp_sb.border_color = Color(cor.r, cor.g, cor.b, 0.45)
	esp_sb.set_border_width_all(1)
	esp_sb.set_corner_radius_all(8)
	esp_sb.content_margin_left = 12
	esp_sb.content_margin_right = 12
	esp_sb.content_margin_top = 8
	esp_sb.content_margin_bottom = 8
	esp_box.add_theme_stylebox_override("panel", esp_sb)
	var esp_lbl := Label.new()
	esp_lbl.text = "Especial:  " + String(dados["especial_nome"])
	esp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	esp_lbl.add_theme_font_size_override("font_size", 15)
	esp_lbl.add_theme_color_override("font_color", Color.WHITE)
	esp_box.add_child(esp_lbl)
	vbox.add_child(esp_box)

	return painel

func _criar_sprite_preview(dados: Dictionary) -> AnimatedSprite2D:
	var folha: Texture2D = load(String(dados["folha"]))
	var frames := SpriteFrames.new()
	var anims: Array = dados["anims"]
	for linha in mini(2, anims.size()):
		var a: Array = anims[linha]
		frames.add_animation(a[0])
		frames.set_animation_speed(a[0], a[2])
		frames.set_animation_loop(a[0], true)
		for i in int(a[1]):
			var rec := AtlasTexture.new()
			rec.atlas = folha
			rec.region = Rect2(i * 320, linha * 256, 320, 256)
			frames.add_frame(a[0], rec)
	var sp := AnimatedSprite2D.new()
	sp.sprite_frames = frames
	sp.play("parado")
	return sp

func _selecionar(id: String) -> void:
	if selecionado == id:
		return
	selecionado = id
	classe_selecionada = String(EstadoJogo.PERSONAGENS[id]["classe_id"])
	_atualizar_selecao()

func _atualizar_selecao() -> void:
	var dados_ativos: Dictionary = EstadoJogo.PERSONAGENS[selecionado]
	var cor_ativa: Color = dados_ativos["cor"]
	camada_brasas.cor = cor_ativa
	for id: String in ORDEM:
		var ativo: bool = (id == selecionado)
		var cor: Color = EstadoJogo.PERSONAGENS[id]["cor"]
		var card: PanelContainer = cards[id]
		var fundo_card := Color(0.11, 0.08, 0.16, 0.94) if ativo else Color(0.07, 0.05, 0.10, 0.78)
		var borda := cor if ativo else Color(0.32, 0.28, 0.38, 0.55)
		card.add_theme_stylebox_override("panel", _criar_estilo_card(borda, 4 if ativo else 2, fundo_card))
		card.modulate = Color.WHITE if ativo else Color(0.82, 0.82, 0.86, 0.92)
		badges_sel[id].visible = ativo
		sprites_prev[id].play("correr" if ativo else "parado")

	var c_ativa: Dictionary = EstadoJogo.CLASSES[classe_selecionada]
	var papel: String = String(dados_ativos["titulo"]).split(" • ")[0]
	classe_info_lbl.text = "Papel: %s  •  Classe: %s  •  Armas: %s" % [
		papel, c_ativa["nome"], c_ativa["equipamentos"]
	]
	classe_info_lbl.add_theme_color_override("font_color", cor_ativa)

	botao_entrar.text = "JOGAR COM %s  ▶" % String(dados_ativos["nome"]).to_upper()
	var btn_sb := StyleBoxFlat.new()
	btn_sb.bg_color = cor_ativa
	btn_sb.set_corner_radius_all(16)
	btn_sb.shadow_color = Color(cor_ativa.r, cor_ativa.g, cor_ativa.b, 0.45)
	btn_sb.shadow_size = 18
	var btn_hov := btn_sb.duplicate()
	btn_hov.bg_color = cor_ativa.lightened(0.18)
	var btn_pre := btn_sb.duplicate()
	btn_pre.bg_color = cor_ativa.darkened(0.14)
	botao_entrar.add_theme_stylebox_override("normal", btn_sb)
	botao_entrar.add_theme_stylebox_override("hover", btn_hov)
	botao_entrar.add_theme_stylebox_override("pressed", btn_pre)

func _unhandled_key_input(event: InputEvent) -> void:
	if not event.pressed or event.echo:
		return
	var idx := ORDEM.find(selecionado)
	if event.keycode == KEY_LEFT or event.keycode == KEY_A:
		_selecionar(ORDEM[(idx - 1 + ORDEM.size()) % ORDEM.size()])
	elif event.keycode == KEY_RIGHT or event.keycode == KEY_D:
		_selecionar(ORDEM[(idx + 1) % ORDEM.size()])
	elif event.keycode in [KEY_1, KEY_2, KEY_3, KEY_4]:
		_selecionar(ORDEM[event.keycode - KEY_1])
	elif event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER:
		_entrar()

func _entrar() -> void:
	EstadoJogo.definir_personagem(selecionado)
	EstadoJogo.submapa_aurora_id = "AU01"
	EstadoJogo.submapa_aurora_nome = "Vila de Lunaris"
	get_tree().change_scene_to_file("res://scenes/World_01.tscn")
