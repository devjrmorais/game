extends Node3D

const CHARACTER_BASE_3D = preload("res://character_base_3d.tscn")
const Inimigo3D = preload("res://inimigo_3d.gd")
const JoystickVirtual = preload("res://joystick_virtual_3d.gd")

var jogador: CharacterBody3D
var camera: Camera3D
var vivos := 0
var boss_invocado := false
var jogo_encerrado := false
var aviso: Label
var vida_label: Label
var vida_barra: ProgressBar
var boss_hud: PanelContainer
var boss_nome: Label
var boss_vida: ProgressBar

func _ready() -> void:
	_criar_ambiente()
	_criar_cenario()
	_criar_camera()
	_criar_jogador()
	_criar_inimigos_iniciais()
	_criar_hud()

func _unhandled_key_input(event: InputEvent) -> void:
	if not event.pressed or event.echo:
		return
	if event.keycode == KEY_ESCAPE:
		get_tree().change_scene_to_file("res://login.tscn")
	elif event.keycode == KEY_R:
		get_tree().reload_current_scene()

func _process(_delta: float) -> void:
	if not is_instance_valid(jogador):
		return
	var camera_x := clampf(jogador.global_position.x, 0.0, 32.0)
	camera.global_position = Vector3(camera_x, 7.0, 17.0)
	camera.look_at(Vector3(camera_x, 1.5, 0.0), Vector3.UP)

func _criar_ambiente() -> void:
	var ambiente := WorldEnvironment.new()
	var recurso := Environment.new()
	recurso.background_mode = Environment.BG_SKY
	recurso.sky = Sky.new()
	recurso.sky.sky_material = ProceduralSkyMaterial.new()
	recurso.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	recurso.ambient_light_color = Color("8996b6")
	recurso.ambient_light_energy = 0.55
	ambiente.environment = recurso
	add_child(ambiente)

	var luz := DirectionalLight3D.new()
	luz.rotation_degrees = Vector3(-42.0, -28.0, 0.0)
	luz.light_energy = 1.15
	luz.shadow_enabled = false
	add_child(luz)

func _criar_cenario() -> void:
	_bloco_estatico("Chao", Vector3(36.0, 0.5, 8.0), Vector3(18.0, -0.25, 0.0), Color("4e526c"), 1)
	_bloco_estatico("ParedeEsquerda", Vector3(0.5, 12.0, 8.0), Vector3(-0.25, 5.5, 0.0), Color("373448"), 1)
	_bloco_estatico("ParedeDireita", Vector3(0.5, 12.0, 8.0), Vector3(36.25, 5.5, 0.0), Color("373448"), 1)
	_plataforma(Vector3(4.0, 0.35, 3.5), Vector3(5.5, 2.0, 0.0))
	_plataforma(Vector3(4.0, 0.35, 3.5), Vector3(12.0, 4.0, 0.0))
	_plataforma(Vector3(5.0, 0.35, 3.5), Vector3(20.0, 2.2, 0.0))
	_plataforma(Vector3(4.0, 0.35, 3.5), Vector3(27.5, 4.0, 0.0))
	_criar_fundo_parallax()

func _criar_fundo_parallax() -> void:
	var fundo := MeshInstance3D.new()
	var plano := QuadMesh.new()
	plano.size = Vector2(42.0, 15.0)
	fundo.mesh = plano
	fundo.position = Vector3(18.0, 6.0, -12.0)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_texture = load("res://assets/fundo.png")
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	fundo.material_override = material
	add_child(fundo)

func _criar_camera() -> void:
	camera = Camera3D.new()
	camera.name = "Camera3D"
	camera.fov = 32.0
	add_child(camera)
	camera.make_current()

func _criar_jogador() -> void:
	jogador = CHARACTER_BASE_3D.instantiate() as CharacterBody3D
	jogador.name = "CharacterBase"
	jogador.position = Vector3(2.0, 0.0, 0.0)
	jogador.vida_alterada.connect(_ao_mudar_vida_jogador)
	jogador.morreu.connect(_ao_morrer_jogador)
	add_child(jogador)

func _criar_inimigos_iniciais() -> void:
	_criar_inimigo("vento", Vector3(10.0, 3.0, 0.0))
	_criar_inimigo("terra", Vector3(20.0, 0.0, 0.0))

func _criar_inimigo(tipo: String, pos: Vector3) -> void:
	var inimigo := Inimigo3D.new()
	inimigo.tipo = tipo
	inimigo.alvo = jogador
	inimigo.position = pos
	inimigo.morreu.connect(_ao_morrer_inimigo)
	if tipo == "boss":
		inimigo.vida_alterada.connect(_ao_mudar_vida_boss)
	add_child(inimigo)
	if tipo != "boss":
		vivos += 1
	else:
		boss_invocado = true
		boss_hud.visible = true
		aviso.text = "CHEFE: Cavaleiro dos Raios — derrote as duas fases!"

func _ao_morrer_inimigo(tipo: String) -> void:
	if tipo == "boss":
		var carta := Inventario.conceder_drop_carta("boss")
		var equipamento := Inventario.conceder_drop_equip("boss")
		boss_hud.visible = false
		jogo_encerrado = true
		aviso.text = "VITÓRIA! Recompensas: carta %s e equipamento %s. R reinicia; Esc volta ao menu." % [carta, equipamento]
		return

	vivos -= 1
	var carta := Inventario.conceder_drop_carta(tipo)
	aviso.text = "Carta obtida: %s  •  Inimigos restantes: %d" % [carta, vivos]
	if vivos <= 0 and not boss_invocado:
		_criar_inimigo("boss", Vector3(18.0, 3.6, 0.0))

func _ao_mudar_vida_jogador(atual: int, maximo: int) -> void:
	vida_barra.max_value = maximo
	vida_barra.value = atual
	vida_label.text = "VIDA  %d / %d" % [atual, maximo]

func _ao_morrer_jogador() -> void:
	jogo_encerrado = true
	aviso.text = "VOCÊ FOI DERROTADO  •  R para tentar novamente  •  Esc para voltar"

func _ao_mudar_vida_boss(atual: int, maximo: int, vidas: int, fase: int) -> void:
	boss_vida.max_value = maximo
	boss_vida.value = atual
	boss_nome.text = "CAVALEIRO DOS RAIOS  •  FASE %d  •  VIDAS %d" % [fase, vidas]

func _criar_hud() -> void:
	var camada := CanvasLayer.new()
	add_child(camada)
	var ui := Control.new()
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	camada.add_child(ui)

	var titulo := Label.new()
	titulo.text = "CONQUISTADOR DO MUNDO  •  A/D mover  W/S profundidade  Espaço pulo duplo  J atacar  Shift dash  1/2/3 cartas"
	titulo.position = Vector2(22, 16)
	titulo.size = Vector2(1450, 34)
	titulo.add_theme_font_size_override("font_size", 17)
	titulo.add_theme_color_override("font_color", Color.WHITE)
	titulo.add_theme_color_override("font_outline_color", Color(0.04, 0.03, 0.08, 0.95))
	titulo.add_theme_constant_override("outline_size", 5)
	ui.add_child(titulo)

	vida_label = Label.new()
	vida_label.position = Vector2(24, 58)
	vida_label.size = Vector2(300, 24)
	vida_label.add_theme_font_size_override("font_size", 16)
	ui.add_child(vida_label)
	vida_barra = ProgressBar.new()
	vida_barra.position = Vector2(24, 84)
	vida_barra.size = Vector2(300, 18)
	vida_barra.show_percentage = false
	ui.add_child(vida_barra)
	_ao_mudar_vida_jogador(jogador.vida, jogador.vida_max)

	aviso = Label.new()
	aviso.position = Vector2(24, 112)
	aviso.size = Vector2(1050, 32)
	aviso.add_theme_font_size_override("font_size", 17)
	aviso.add_theme_color_override("font_color", Color("ffe6a3"))
	aviso.add_theme_color_override("font_outline_color", Color(0.04, 0.03, 0.08, 0.95))
	aviso.add_theme_constant_override("outline_size", 4)
	aviso.text = "Derrote os inimigos para atrair o Cavaleiro dos Raios."
	ui.add_child(aviso)

	boss_hud = PanelContainer.new()
	boss_hud.position = Vector2(390, 58)
	boss_hud.size = Vector2(500, 60)
	boss_hud.visible = false
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = Color(0.08, 0.03, 0.07, 0.9)
	estilo.border_color = Color("ff2e55")
	estilo.set_border_width_all(2)
	estilo.set_corner_radius_all(10)
	estilo.content_margin_left = 12
	estilo.content_margin_right = 12
	estilo.content_margin_top = 6
	estilo.content_margin_bottom = 6
	boss_hud.add_theme_stylebox_override("panel", estilo)
	var conteudo := VBoxContainer.new()
	boss_hud.add_child(conteudo)
	boss_nome = Label.new()
	boss_nome.text = "CAVALEIRO DOS RAIOS"
	boss_nome.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_nome.add_theme_color_override("font_color", Color("ffd8e0"))
	conteudo.add_child(boss_nome)
	boss_vida = ProgressBar.new()
	boss_vida.show_percentage = false
	boss_vida.custom_minimum_size = Vector2(0, 15)
	conteudo.add_child(boss_vida)
	ui.add_child(boss_hud)

	if OS.has_feature("mobile"):
		_criar_controles_touch(ui)

func _criar_controles_touch(ui: Control) -> void:
	var joystick: Control = JoystickVirtual.new()
	joystick.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	joystick.position = Vector2(24, -190)
	ui.add_child(joystick)

	var acoes := HBoxContainer.new()
	acoes.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	acoes.position = Vector2(-300, -112)
	acoes.add_theme_constant_override("separation", 6)
	ui.add_child(acoes)
	_botao_acao(acoes, "PULO", "pular", Vector2(82, 72))
	_botao_acao(acoes, "ATK", "atacar", Vector2(82, 72))
	_botao_acao(acoes, "DASH", "dash", Vector2(82, 72))
	if EstadoJogo.personagem_id == "dragao":
		_botao_acao(acoes, "K", "escudo", Vector2(68, 72))
	for i in Inventario.cartas_equipadas.size():
		if Inventario.cartas_equipadas[i] != "":
			_botao_acao(acoes, str(i + 1), "carta_%d" % (i + 1), Vector2(58, 72))

func _botao_acao(pai: Control, texto: String, acao: String, tamanho: Vector2) -> void:
	var botao := Button.new()
	botao.text = texto
	botao.custom_minimum_size = tamanho
	botao.add_theme_font_size_override("font_size", 16)
	botao.button_down.connect(_pressionar_acao.bind(acao))
	botao.button_up.connect(_soltar_acao.bind(acao))
	pai.add_child(botao)

func _pressionar_acao(acao: String) -> void:
	Input.action_press(acao)

func _soltar_acao(acao: String) -> void:
	Input.action_release(acao)

func _bloco_estatico(nome: String, tamanho: Vector3, pos: Vector3, cor: Color, camada: int) -> void:
	var corpo := StaticBody3D.new()
	corpo.name = nome
	corpo.collision_layer = camada
	corpo.collision_mask = 1
	corpo.position = pos
	var forma := CollisionShape3D.new()
	var caixa := BoxShape3D.new()
	caixa.size = tamanho
	forma.shape = caixa
	corpo.add_child(forma)
	var malha := MeshInstance3D.new()
	var caixa_visual := BoxMesh.new()
	caixa_visual.size = tamanho
	malha.mesh = caixa_visual
	var material := StandardMaterial3D.new()
	material.albedo_color = cor
	material.roughness = 0.9
	malha.material_override = material
	corpo.add_child(malha)
	add_child(corpo)

func _plataforma(tamanho: Vector3, pos: Vector3) -> void:
	_bloco_estatico("PlataformaAtravessavel", tamanho, pos, Color("7a668e"), 2)
