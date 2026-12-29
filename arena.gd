extends Node2D

const Jogador = preload("res://jogador.gd")
const Monstro = preload("res://monstro.gd")
const Gelo = preload("res://gelo.gd")
const Boss = preload("res://boss.gd")

var jogador: Jogador
var boss_atual: Boss
var aviso := Label.new()
var vivos := 0
var boss_invocado := false
var boss_hud := PanelContainer.new()
var boss_nome_lbl := Label.new()
var boss_vidas_lbl := Label.new()
var boss_barra := ProgressBar.new()
var boss_banner := Label.new()

func _ready() -> void:
	var fundo := Sprite2D.new()
	fundo.texture = preload("res://assets/fundo.png")
	fundo.centered = false
	fundo.position.y = -240
	var camera := Camera2D.new()
	camera.position = Vector2(640, 240)
	add_child(camera)
	add_child(fundo)
	_plataforma(Rect2(0, 620, 1280, 100), false)
	_plataforma(Rect2(60, 510, 240, 28), true)
	_plataforma(Rect2(560, 515, 160, 28), true)
	_plataforma(Rect2(1010, 510, 200, 28), true)
	_plataforma(Rect2(320, 400, 180, 28), true)
	_plataforma(Rect2(730, 395, 300, 28), true)
	# mais 11 chãos acima
	for p in [[90, 290, 180], [520, 285, 240], [1040, 290, 160],
			[300, 180, 160], [760, 175, 200], [1070, 170, 140],
			[60, 70, 200], [480, 70, 160], [880, 65, 180],
			[270, -40, 180], [540, -40, 200]]:
		_plataforma(Rect2(p[0], p[1], p[2], 28), true)
	_plataforma(Rect2(-40, -240, 40, 960), false)
	_plataforma(Rect2(1280, -240, 40, 960), false)
	jogador = Jogador.new()
	jogador.position = Vector2(120, 618)
	add_child(jogador)
	jogador.pegou_gelo.connect(func(): aviso.text += "\nPoder de gelo! J dispara um diamante. Acerte o congelado para matar.")
	var tijolo := Gelo.new()
	tijolo.jogador = jogador
	tijolo.position = Vector2(640, -135)
	add_child(tijolo)
	_monstro("vento", Vector2(1030, 500))
	_monstro("terra", Vector2(800, 618))
	aviso.position = Vector2(24, -220)
	aviso.add_theme_font_size_override("font_size", 20)
	aviso.add_theme_color_override("font_color", Color.WHITE)
	aviso.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	aviso.add_theme_constant_override("outline_size", 4)
	add_child(aviso)
	var dados: Dictionary = EstadoJogo.dados_atual()
	var extra_escudo := " | K: escudo" if EstadoJogo.personagem_id == "dragao" else ""
	aviso.text = "%s — A/D: andar | Espaço (2x): pulo duplo | J: atacar%s | Shift: investida | R: reiniciar | Esc: trocar herói" % [dados["nome"], extra_escudo]
	_criar_hud_boss()

func _criar_hud_boss() -> void:
	boss_hud.position = Vector2(310, -155)
	boss_hud.size = Vector2(660, 68)
	boss_hud.visible = false
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.03, 0.07, 0.88)
	sb.border_color = Color("ff2e55")
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(12)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	boss_hud.add_theme_stylebox_override("panel", sb)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 5)
	boss_hud.add_child(vb)

	var topo := HBoxContainer.new()
	vb.add_child(topo)
	boss_nome_lbl.text = "CAVALEIRO DOS RAIOS  •  FASE 1"
	boss_nome_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	boss_nome_lbl.add_theme_font_size_override("font_size", 16)
	boss_nome_lbl.add_theme_color_override("font_color", Color("ffd4de"))
	topo.add_child(boss_nome_lbl)

	boss_vidas_lbl.text = "VIDAS:  ◆ ◆"
	boss_vidas_lbl.add_theme_font_size_override("font_size", 16)
	boss_vidas_lbl.add_theme_color_override("font_color", Color("ff4d6d"))
	topo.add_child(boss_vidas_lbl)

	boss_barra.show_percentage = false
	boss_barra.custom_minimum_size = Vector2(0, 16)
	var b_bg := StyleBoxFlat.new()
	b_bg.bg_color = Color(0.18, 0.08, 0.12, 0.95)
	b_bg.set_corner_radius_all(6)
	var b_fill := StyleBoxFlat.new()
	b_fill.bg_color = Color("ff2e55")
	b_fill.set_corner_radius_all(6)
	boss_barra.add_theme_stylebox_override("background", b_bg)
	boss_barra.add_theme_stylebox_override("fill", b_fill)
	vb.add_child(boss_barra)
	add_child(boss_hud)

	boss_banner.position = Vector2(0, 120)
	boss_banner.size = Vector2(1280, 70)
	boss_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_banner.add_theme_font_size_override("font_size", 42)
	boss_banner.add_theme_color_override("font_color", Color("ff5c77"))
	boss_banner.add_theme_color_override("font_outline_color", Color("1a040a"))
	boss_banner.add_theme_constant_override("outline_size", 9)
	boss_banner.visible = false
	add_child(boss_banner)

func _mostrar_banner(texto: String, duracao: float = 2.4) -> void:
	boss_banner.text = texto
	boss_banner.visible = true
	boss_banner.modulate.a = 1.0
	var tw := create_tween()
	tw.tween_interval(duracao * 0.65)
	tw.tween_property(boss_banner, "modulate:a", 0.0, duracao * 0.35)
	tw.tween_callback(func(): boss_banner.visible = false)

func _invocar_boss() -> void:
	boss_invocado = true
	boss_atual = Boss.new()
	boss_atual.alvo = jogador
	boss_atual.position = Vector2(640, -180)
	boss_atual.vida_alterada.connect(_ao_atualizar_boss)
	boss_atual.mudou_fase.connect(_ao_mudar_fase_boss)
	boss_atual.morreu_definitivo.connect(_ao_boss_morrer)
	add_child(boss_atual)
	boss_hud.visible = true
	_mostrar_banner("CHEFE APARECEU: CAVALEIRO DOS RAIOS!")
	aviso.text = "Chefe na arena! Desvie dos raios e derrote-o 2x!"

func _ao_atualizar_boss(atual: int, maximo: int, vidas_rest: int, fase: int) -> void:
	boss_barra.max_value = maximo
	boss_barra.value = atual
	boss_nome_lbl.text = "CAVALEIRO DOS RAIOS  •  FASE %d" % fase
	if vidas_rest >= 2:
		boss_vidas_lbl.text = "VIDAS:  ◆ ◆"
	elif vidas_rest == 1:
		boss_vidas_lbl.text = "VIDAS:  ◆ ◇"
	else:
		boss_vidas_lbl.text = "DERROTADO"

func _ao_mudar_fase_boss(fase: int) -> void:
	_mostrar_banner("FASE %d — ELE RENASCEU EM FÚRIA!" % fase, 2.6)
	aviso.text = "Fase 2! Rajadas de raio mais rápidas — derrote-o mais uma vez!"

func _ao_boss_morrer(_tipo: String) -> void:
	var carta := Inventario.conceder_drop_carta("boss")
	var equipamento := Inventario.conceder_drop_equip("boss")
	boss_hud.visible = false
	_mostrar_banner("VITÓRIA! CHEFE DERROTADO 2x!", 3.2)
	aviso.text = "Recompensas: carta %s e equipamento %s.\nVitória! R para jogar de novo ou Esc para trocar herói." % [carta, equipamento]

func _plataforma(r: Rect2, atravessavel: bool) -> void:
	var corpo := StaticBody2D.new()
	var forma := CollisionShape2D.new()
	var caixa := RectangleShape2D.new()
	caixa.size = r.size
	forma.shape = caixa
	forma.one_way_collision = atravessavel
	corpo.position = r.get_center()
	corpo.add_child(forma)
	if atravessavel:
		var chao := Sprite2D.new()
		chao.texture = load("res://assets/chao_%d.png" % int(r.size.x))
		chao.centered = false
		# o topo pisável da imagem (y = 14) coincide com o topo da colisão
		chao.position = Vector2(-r.size.x / 2 - 10, -r.size.y / 2 - 14)
		corpo.add_child(chao)
	add_child(corpo)

func _monstro(tipo: String, pos: Vector2) -> void:
	var m := Monstro.new()
	m.tipo = tipo
	m.alvo = jogador
	m.position = pos
	m.morreu.connect(_ao_morrer)
	add_child(m)
	vivos += 1

func _ao_morrer(tipo: String) -> void:
	vivos -= 1
	var carta := Inventario.conceder_drop_carta(tipo)
	aviso.text += "\nCarta obtida: " + carta
	if vivos == 0 and not boss_invocado:
		_invocar_boss()

func _unhandled_key_input(event: InputEvent) -> void:
	if event.pressed and event.keycode == KEY_R:
		get_tree().reload_current_scene()
	elif event.pressed and event.keycode == KEY_ESCAPE:
		get_tree().change_scene_to_file("res://login.tscn")
