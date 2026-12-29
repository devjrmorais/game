extends CanvasLayer

const InventarioUI = preload("res://scripts/inventario_ui.gd")

var jogador: Node3D
var modo_mobile := false

var hp_bar := ProgressBar.new()
var hp_lbl := Label.new()
var aviso_lbl := Label.new()

var boss_hud := PanelContainer.new()
var boss_nome_lbl := Label.new()
var boss_vidas_lbl := Label.new()
var boss_bar := ProgressBar.new()
var banner_lbl := Label.new()

var hud_pc := Control.new()
var controls_mobile := Control.new()
var carta_btn_lbls: Array = []

# Modal de Inventario & Cartas (estilo RPG obsidian + ouro)
var modal_inv: InventarioUI
var aba_atual := "todos"

# Estado do joystick virtual mobile
var joy_ativo := false
var joy_centro := Vector2(180, 880)
var joy_knob := Vector2(180, 880)
var joy_vis := Control.new()

func _ready() -> void:
	layer = 10
	modo_mobile = OS.has_feature("mobile")
	_criar_barra_topo()
	_criar_hud_boss()
	_criar_hud_pc()
	_criar_controls_mobile()
	_criar_modal_inventario()
	_aplicar_modo_controle()
	Inventario.inventario_alterado.connect(_atualizar_modal)

func conectar_jogador(j: Node3D) -> void:
	jogador = j
	j.vida_alterada.connect(_ao_atualizar_hp)
	j.recargas_alteradas.connect(_ao_atualizar_cds)
	_ao_atualizar_hp(j.vida, j.vida_max)
	_atualizar_botoes_cartas()

func _criar_sb(bg: Color, borda: Color, radius: int = 12, bw: int = 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = borda
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	return sb

func _criar_barra_topo() -> void:
	var dados: Dictionary = EstadoJogo.dados_atual()
	var painel := PanelContainer.new()
	painel.position = Vector2(28, 22)
	painel.size = Vector2(460, 96)
	painel.add_theme_stylebox_override("panel", _criar_sb(Color(0.06, 0.04, 0.10, 0.88), dados["cor"]))
	add_child(painel)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 14)
	painel.add_child(hb)

	var mold_retr := PanelContainer.new()
	mold_retr.add_theme_stylebox_override("panel", _criar_sb(dados["cor_escura"], dados["cor"], 10, 2))
	var retr := TextureRect.new()
	retr.texture = load(String(dados["retrato"]))
	retr.custom_minimum_size = Vector2(68, 68)
	retr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	retr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mold_retr.add_child(retr)
	hb.add_child(mold_retr)

	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 6)
	hb.add_child(vb)

	var nm := Label.new()
	nm.text = String(dados["nome"])
	nm.add_theme_font_size_override("font_size", 22)
	nm.add_theme_color_override("font_color", Color.WHITE)
	vb.add_child(nm)

	hp_bar.show_percentage = false
	hp_bar.custom_minimum_size = Vector2(0, 20)
	hp_bar.add_theme_stylebox_override("background", _criar_sb(Color(0.18, 0.08, 0.12), Color(0.3, 0.2, 0.25), 6, 1))
	hp_bar.add_theme_stylebox_override("fill", _criar_sb(dados["cor"], dados["cor"], 6, 0))
	vb.add_child(hp_bar)

	hp_lbl.add_theme_font_size_override("font_size", 14)
	hp_lbl.add_theme_color_override("font_color", Color(0.92, 0.90, 0.96))
	vb.add_child(hp_lbl)

	# Botoes rapidos no canto superior direito
	var top_btns := HBoxContainer.new()
	top_btns.position = Vector2(1420, 24)
	top_btns.add_theme_constant_override("separation", 12)
	add_child(top_btns)

	for spec in [["Inventário / Cartas (I)", func(): alternar_inventario()], ["Mobile/PC (M)", func(): _alternar_mobile()], ["Mapa (Esc)", func(): get_tree().change_scene_to_file("res://scenes/World_01.tscn")]]:
		var bt := Button.new()
		bt.text = spec[0]
		bt.custom_minimum_size = Vector2(150, 48)
		bt.add_theme_font_size_override("font_size", 15)
		bt.add_theme_stylebox_override("normal", _criar_sb(Color(0.10, 0.07, 0.16, 0.90), Color(0.55, 0.45, 0.72), 10, 2))
		bt.pressed.connect(spec[1])
		top_btns.add_child(bt)

	aviso_lbl.position = Vector2(28, 128)
	aviso_lbl.size = Vector2(1000, 72)
	aviso_lbl.add_theme_font_size_override("font_size", 20)
	aviso_lbl.add_theme_color_override("font_color", Color("ffe7b0"))
	aviso_lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	aviso_lbl.add_theme_constant_override("outline_size", 5)
	add_child(aviso_lbl)

	banner_lbl.position = Vector2(0, 320)
	banner_lbl.size = Vector2(1920, 90)
	banner_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner_lbl.add_theme_font_size_override("font_size", 56)
	banner_lbl.add_theme_color_override("font_color", Color("ff5c77"))
	banner_lbl.add_theme_color_override("font_outline_color", Color("16040a"))
	banner_lbl.add_theme_constant_override("outline_size", 11)
	banner_lbl.visible = false
	add_child(banner_lbl)

func _criar_hud_boss() -> void:
	boss_hud.position = Vector2(560, 28)
	boss_hud.size = Vector2(800, 82)
	boss_hud.visible = false
	boss_hud.add_theme_stylebox_override("panel", _criar_sb(Color(0.08, 0.03, 0.07, 0.92), Color("ff2e55"), 14, 3))
	add_child(boss_hud)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	boss_hud.add_child(vb)

	var topo := HBoxContainer.new()
	vb.add_child(topo)
	boss_nome_lbl.text = "CAVALEIRO DOS RAIOS  •  FASE 1"
	boss_nome_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	boss_nome_lbl.add_theme_font_size_override("font_size", 20)
	boss_nome_lbl.add_theme_color_override("font_color", Color("ffd4de"))
	topo.add_child(boss_nome_lbl)

	boss_vidas_lbl.text = "VIDAS:  ◆ ◆"
	boss_vidas_lbl.add_theme_font_size_override("font_size", 20)
	boss_vidas_lbl.add_theme_color_override("font_color", Color("ff4d6d"))
	topo.add_child(boss_vidas_lbl)

	boss_bar.show_percentage = false
	boss_bar.custom_minimum_size = Vector2(0, 20)
	boss_bar.add_theme_stylebox_override("background", _criar_sb(Color(0.18, 0.08, 0.12), Color(0.2, 0.08, 0.12), 6, 1))
	boss_bar.add_theme_stylebox_override("fill", _criar_sb(Color("ff2e55"), Color("ff2e55"), 6, 0))
	vb.add_child(boss_bar)

func _criar_hud_pc() -> void:
	hud_pc.name = "HUD_PC"
	hud_pc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud_pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hud_pc)

	var barra := PanelContainer.new()
	barra.position = Vector2(540, 962)
	barra.size = Vector2(840, 96)
	barra.add_theme_stylebox_override("panel", _criar_sb(Color(0.06, 0.04, 0.10, 0.88), Color(0.45, 0.36, 0.62), 16, 2))
	hud_pc.add_child(barra)

	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 14)
	barra.add_child(hb)

	var specs := [
		["Z", "Ataque", -1],
		["F", "Especial", -1],
		["Shift", "Dash", -1],
		["A", "Carta 1", 0],
		["S", "Carta 2", 1],
		["D", "Carta 3", 2],
	]
	carta_btn_lbls.clear()
	for sp in specs:
		var slot_box := PanelContainer.new()
		slot_box.custom_minimum_size = Vector2(120, 68)
		slot_box.add_theme_stylebox_override("panel", _criar_sb(Color(0.14, 0.10, 0.22, 0.95), Color(0.62, 0.50, 0.85), 10, 2))
		var vb := VBoxContainer.new()
		vb.alignment = BoxContainer.ALIGNMENT_CENTER
		var k_lbl := Label.new()
		k_lbl.text = String(sp[0])
		k_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		k_lbl.add_theme_font_size_override("font_size", 18)
		k_lbl.add_theme_color_override("font_color", Color("ffd47e"))
		vb.add_child(k_lbl)
		var d_lbl := Label.new()
		d_lbl.text = String(sp[1])
		d_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		d_lbl.add_theme_font_size_override("font_size", 13)
		d_lbl.add_theme_color_override("font_color", Color.WHITE)
		vb.add_child(d_lbl)
		slot_box.add_child(vb)
		hb.add_child(slot_box)
		if int(sp[2]) >= 0:
			carta_btn_lbls.append(d_lbl)

func _criar_controls_mobile() -> void:
	controls_mobile.name = "Controls_Mobile"
	controls_mobile.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	controls_mobile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(controls_mobile)

	# Joystick virtual visual (desenhado em Control)
	joy_vis.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	joy_vis.mouse_filter = Control.MOUSE_FILTER_IGNORE
	joy_vis.draw.connect(func():
		joy_vis.draw_circle(joy_centro, 92.0, Color(0.08, 0.05, 0.14, 0.45))
		joy_vis.draw_arc(joy_centro, 92.0, 0, TAU, 32, Color(0.9, 0.85, 1.0, 0.6), 3.0)
		joy_vis.draw_circle(joy_knob, 38.0, Color(0.95, 0.85, 1.0, 0.65))
	)
	controls_mobile.add_child(joy_vis)

	# Area do joystick esquerdo
	var joy_zone := Control.new()
	joy_zone.position = Vector2(30, 680)
	joy_zone.size = Vector2(360, 360)
	joy_zone.gui_input.connect(_on_joy_input)
	controls_mobile.add_child(joy_zone)

	# Botoes de acao (direita)
	var acoes := [
		["ATK", Vector2(1660, 820), Vector2(150, 150), Color("ff5c77"), func(): if jogador: jogador.mobile_ataque_fila = true],
		["PULO", Vector2(1490, 860), Vector2(130, 130), Color("5ce1e6"), func(): if jogador: jogador.mobile_pulo_fila = true],
		["DASH", Vector2(1700, 660), Vector2(115, 115), Color("ffb838"), func(): if jogador: jogador.mobile_dash_fila = true],
		["ESP", Vector2(1520, 700), Vector2(115, 115), Color("a670ff"), func(): if jogador: jogador.mobile_especial_fila = true],
		["C1", Vector2(1350, 890), Vector2(96, 96), Color("7cc4ff"), func(): if jogador: jogador.mobile_carta_fila = 0],
		["C2", Vector2(1350, 770), Vector2(96, 96), Color("c07bff"), func(): if jogador: jogador.mobile_carta_fila = 1],
		["C3", Vector2(1350, 650), Vector2(96, 96), Color("ffb838"), func(): if jogador: jogador.mobile_carta_fila = 2],
	]
	for ac in acoes:
		var bt := Button.new()
		bt.text = ac[0]
		bt.position = ac[1]
		bt.size = ac[2]
		bt.add_theme_font_size_override("font_size", 22)
		var c: Color = ac[3]
		bt.add_theme_stylebox_override("normal", _criar_sb(Color(c.r, c.g, c.b, 0.35), c, 60, 3))
		bt.pressed.connect(ac[4])
		controls_mobile.add_child(bt)

func _on_joy_input(ev: InputEvent) -> void:
	if not jogador:
		return
	if ev is InputEventMouseButton or ev is InputEventScreenTouch:
		if ev.pressed:
			joy_ativo = true
			_atualizar_joy(ev.position + Vector2(30, 680))
		else:
			joy_ativo = false
			joy_knob = joy_centro
			jogador.mobile_eixo_x = 0.0
			jogador.mobile_eixo_y = 0.0
			joy_vis.queue_redraw()
	elif (ev is InputEventMouseMotion or ev is InputEventScreenDrag) and joy_ativo:
		_atualizar_joy(ev.position + Vector2(30, 680))

func _atualizar_joy(pos_tela: Vector2) -> void:
	var dv := pos_tela - joy_centro
	if dv.length() > 78.0:
		dv = dv.normalized() * 78.0
	joy_knob = joy_centro + dv
	jogador.mobile_eixo_x = dv.x / 78.0
	jogador.mobile_eixo_y = -dv.y / 78.0
	joy_vis.queue_redraw()

func _criar_modal_inventario() -> void:
	modal_inv = InventarioUI.new()
	modal_inv.visible = false
	modal_inv.fechado.connect(func(): modal_inv.visible = false)
	add_child(modal_inv)

func alternar_inventario() -> void:
	modal_inv.visible = not modal_inv.visible
	if modal_inv.visible:
		_atualizar_modal()

func _atualizar_modal() -> void:
	_atualizar_botoes_cartas()
	if is_instance_valid(modal_inv):
		modal_inv.filtro = "todos" if aba_atual == "todos" else ("cartas" if aba_atual == "cartas" else "equip")
		modal_inv.atualizar()

func _atualizar_botoes_cartas() -> void:
	for i in mini(3, carta_btn_lbls.size()):
		var cid: String = Inventario.cartas_equipadas[i]
		carta_btn_lbls[i].text = String(Inventario.CATALOGO_CARTAS[cid]["nome"]) if (cid != "" and Inventario.CATALOGO_CARTAS.has(cid)) else "Vazio"

func _ao_atualizar_cds(cds: Array) -> void:
	for i in mini(3, carta_btn_lbls.size()):
		var cd := float(cds[i])
		var cid: String = Inventario.cartas_equipadas[i]
		if cd > 0.05:
			carta_btn_lbls[i].text = "%.1fs" % cd
		elif cid != "" and Inventario.CATALOGO_CARTAS.has(cid):
			carta_btn_lbls[i].text = String(Inventario.CATALOGO_CARTAS[cid]["nome"])
		else:
			carta_btn_lbls[i].text = "Vazio"

func _alternar_mobile() -> void:
	modo_mobile = not modo_mobile
	_aplicar_modo_controle()

func _aplicar_modo_controle() -> void:
	hud_pc.visible = not modo_mobile
	controls_mobile.visible = modo_mobile

func _ao_atualizar_hp(atual: int, maximo: int) -> void:
	hp_bar.max_value = maximo
	hp_bar.value = atual
	hp_lbl.text = "HP: %d / %d" % [atual, maximo]

func definir_aviso(texto: String) -> void:
	aviso_lbl.text = texto

func mostrar_banner(texto: String, duracao: float = 2.6) -> void:
	banner_lbl.text = texto
	banner_lbl.visible = true
	banner_lbl.modulate.a = 1.0
	var tw := create_tween()
	tw.tween_interval(duracao * 0.65)
	tw.tween_property(banner_lbl, "modulate:a", 0.0, duracao * 0.35)
	tw.tween_callback(func(): banner_lbl.visible = false)

func atualizar_boss(atual: int, maximo: int, vidas_rest: int, fase: int) -> void:
	boss_hud.visible = vidas_rest > 0
	boss_bar.max_value = maximo
	boss_bar.value = atual
	boss_nome_lbl.text = "CAVALEIRO DOS RAIOS  •  FASE %d" % fase
	boss_vidas_lbl.text = "VIDAS:  ◆ ◆" if vidas_rest >= 2 else ("VIDAS:  ◆ ◇" if vidas_rest == 1 else "DERROTADO")

func _unhandled_key_input(event: InputEvent) -> void:
	if not event.pressed or event.echo:
		return
	if event.keycode == KEY_I:
		alternar_inventario()
	elif event.keycode == KEY_M:
		_alternar_mobile()
	elif jogador and not modal_inv.visible:
		if event.keycode == KEY_A:
			jogador.usar_carta_slot(0)
		elif event.keycode == KEY_S:
			jogador.usar_carta_slot(1)
		elif event.keycode == KEY_D:
			jogador.usar_carta_slot(2)
