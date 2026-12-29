extends CharacterBody3D

signal vida_alterada(atual: int, maximo: int)
signal morreu

const VELOCIDADE_BASE := 7.0
const IMPULSO_PULO := 9.5
const GRAVIDADE := 24.0
const PROFUNDIDADE_LIMITE := 2.5

var direcao := 1
var pulos_restantes := 2
var tempo_dash := 0.0
var recarga_dash := 0.0
var recarga_ataque := 0.0
var tempo_animacao_ataque := 0.0
var tempo_soltar_plataforma := 0.0
var estado_animacao := ""
var bonus: Dictionary
var personagem_id := "tigre"
var vida_max := 100
var vida := 100
var dano_ataque := 20
var defesa := 0
var invulneravel := 0.0
var recarga_escudo := 0.0
var recargas_cartas: Array[float] = [0.0, 0.0, 0.0]
var bonus_velocidade_habilidade := 0.0
var tempo_bonus_velocidade := 0.0
@onready var visuais: Node3D = $Visuals
var reproducao_animacao

func _ready() -> void:
	_configurar_acoes()
	collision_layer = 1
	collision_mask = 1
	bonus = Inventario.bonus_totais()
	personagem_id = EstadoJogo.personagem_id
	var dados: Dictionary = EstadoJogo.dados_atual()
	vida_max = int(dados["vida"]) + int(bonus["hp"])
	vida = vida_max
	dano_ataque = int(dados["dano"]) + int(bonus["atk"])
	defesa = int(bonus["def"])
	_criar_visuais()

func _physics_process(delta: float) -> void:
	recarga_dash = maxf(0.0, recarga_dash - delta)
	recarga_ataque = maxf(0.0, recarga_ataque - delta)
	recarga_escudo = maxf(0.0, recarga_escudo - delta)
	invulneravel = maxf(0.0, invulneravel - delta)
	tempo_bonus_velocidade = maxf(0.0, tempo_bonus_velocidade - delta)
	if tempo_bonus_velocidade <= 0.0:
		bonus_velocidade_habilidade = 0.0
	for i in recargas_cartas.size():
		recargas_cartas[i] = maxf(0.0, recargas_cartas[i] - delta)
	tempo_animacao_ataque = maxf(0.0, tempo_animacao_ataque - delta)
	tempo_dash = maxf(0.0, tempo_dash - delta)
	tempo_soltar_plataforma = maxf(0.0, tempo_soltar_plataforma - delta)
	if vida <= 0:
		velocity.y -= GRAVIDADE * delta
		move_and_slide()
		_atualizar_animacao(0.0)
		return

	var eixo_x := Input.get_axis("mover_esquerda", "mover_direita")
	var eixo_z := Input.get_axis("mover_frente", "mover_fundo")
	if absf(eixo_x) > 0.05:
		direcao = 1 if eixo_x > 0.0 else -1
		visuais.rotation.y = 0.0 if direcao > 0 else PI

	if is_on_floor():
		pulos_restantes = 2
	elif pulos_restantes == 2:
		pulos_restantes = 1

	if Input.is_action_just_pressed("pular") and pulos_restantes > 0:
		if is_on_floor() and Input.is_action_pressed("mover_fundo"):
			tempo_soltar_plataforma = 0.25
			set_collision_mask_value(2, false)
		else:
			velocity.y = IMPULSO_PULO
			pulos_restantes -= 1

	if Input.is_action_just_pressed("dash") and recarga_dash <= 0.0:
		recarga_dash = 0.9
		tempo_dash = 0.22

	if Input.is_action_just_pressed("atacar") and recarga_ataque <= 0.0:
		recarga_ataque = 0.38
		_atacar()
	if Input.is_action_just_pressed("escudo") and recarga_escudo <= 0.0 and personagem_id == "dragao":
		recarga_escudo = 2.0
		invulneravel = maxf(invulneravel, 0.65)
	for i in recargas_cartas.size():
		if Input.is_action_just_pressed("carta_%d" % (i + 1)):
			_usar_carta(i)

	if tempo_soltar_plataforma > 0.0 or velocity.y > 0.0:
		set_collision_mask_value(2, false)
	else:
		set_collision_mask_value(2, true)

	var dados: Dictionary = EstadoJogo.dados_atual()
	var velocidade := VELOCIDADE_BASE * float(dados["vel"]) / 350.0 * (1.0 + float(bonus["vel"]) + bonus_velocidade_habilidade)
	velocity.x = float(direcao) * 15.0 if tempo_dash > 0.0 else eixo_x * velocidade
	velocity.z = eixo_z * velocidade
	velocity.y -= GRAVIDADE * delta
	move_and_slide()
	position.z = clampf(position.z, -PROFUNDIDADE_LIMITE, PROFUNDIDADE_LIMITE)
	_atualizar_animacao(eixo_x)

func _criar_visuais() -> void:
	_parte_capsula("Corpo", 0.34, 0.82, Vector3(0.0, 0.98, 0.0), _cor_equipado("corpo", Color("4a5568")))
	_parte_esfera("Cabeca", 0.25, Vector3(0.0, 1.62, 0.0), _cor_equipado("cabeca", Color("d9b18a")))
	_parte_caixa("Pernas", Vector3(0.48, 0.42, 0.34), Vector3(0.0, 0.38, 0.0), _cor_equipado("pernas", Color("3d4852")))
	_parte_caixa("Luvas", Vector3(0.18, 0.25, 0.22), Vector3(0.39, 0.99, 0.0), _cor_equipado("luvas", Color("7f5539")))
	_parte_caixa("Botas", Vector3(0.22, 0.16, 0.30), Vector3(0.12, 0.08, 0.0), _cor_equipado("botas", Color("5c6b73")))

	var skeleton := Skeleton3D.new()
	skeleton.name = "Skeleton3D"
	skeleton.add_bone("hand_r")
	skeleton.set_bone_rest(0, Transform3D(Basis.IDENTITY, Vector3(0.48, 1.02, 0.0)))
	visuais.add_child(skeleton)
	var attachment := BoneAttachment3D.new()
	attachment.name = "Arma"
	attachment.bone_name = "hand_r"
	skeleton.add_child(attachment)
	var lamina := MeshInstance3D.new()
	var malha_arma := BoxMesh.new()
	malha_arma.size = Vector3(0.12, 0.82, 0.10)
	lamina.mesh = malha_arma
	var mat_arma := StandardMaterial3D.new()
	mat_arma.albedo_color = _cor_equipado("arma", Color("cbd5e1"))
	mat_arma.roughness = 0.35
	lamina.material_override = mat_arma
	attachment.add_child(lamina)

	var sombra := MeshInstance3D.new()
	sombra.name = "BlobShadow"
	var disco := CylinderMesh.new()
	disco.top_radius = 0.38
	disco.bottom_radius = 0.38
	disco.height = 0.018
	sombra.mesh = disco
	sombra.position.y = 0.02
	var mat_sombra := StandardMaterial3D.new()
	mat_sombra.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_sombra.albedo_color = Color(0.015, 0.01, 0.02, 0.36)
	mat_sombra.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sombra.material_override = mat_sombra
	add_child(sombra)
	_configurar_animacoes()

func _configurar_animacoes() -> void:
	var player := AnimationPlayer.new()
	player.name = "AnimationPlayer"
	var biblioteca := AnimationLibrary.new()
	var estados := ["Idle", "Run", "Jump", "Attack", "Dash", "Hurt"]
	for estado in estados:
		var animacao := Animation.new()
		animacao.length = 0.4
		animacao.loop_mode = Animation.LOOP_LINEAR if estado in ["Idle", "Run"] else Animation.LOOP_NONE
		var trilha := animacao.add_track(Animation.TYPE_VALUE)
		animacao.track_set_path(trilha, NodePath("Visuals:scale"))
		animacao.track_insert_key(trilha, 0.0, Vector3.ONE)
		if estado == "Run":
			animacao.track_insert_key(trilha, 0.2, Vector3(1.0, 0.94, 1.0))
		elif estado == "Attack":
			animacao.track_insert_key(trilha, 0.12, Vector3(1.12, 0.92, 1.0))
		elif estado == "Dash":
			animacao.track_insert_key(trilha, 0.12, Vector3(1.25, 0.82, 1.0))
		elif estado == "Jump":
			animacao.track_insert_key(trilha, 0.12, Vector3(0.92, 1.12, 1.0))
		animacao.track_insert_key(trilha, 0.4, Vector3.ONE)
		biblioteca.add_animation(estado, animacao)
	player.add_animation_library("", biblioteca)
	add_child(player)

	var maquina := AnimationNodeStateMachine.new()
	for estado in estados:
		var no_animacao := AnimationNodeAnimation.new()
		no_animacao.animation = estado
		maquina.add_node(estado, no_animacao)
	maquina.add_transition("Start", "Idle", AnimationNodeStateMachineTransition.new())
	for origem in estados:
		for destino in estados:
			if origem == destino:
				continue
			var transicao := AnimationNodeStateMachineTransition.new()
			transicao.switch_mode = AnimationNodeStateMachineTransition.SWITCH_MODE_IMMEDIATE
			maquina.add_transition(origem, destino, transicao)

	var arvore := AnimationTree.new()
	arvore.name = "AnimationTree"
	arvore.anim_player = NodePath("../AnimationPlayer")
	arvore.tree_root = maquina
	add_child(arvore)
	arvore.active = true
	reproducao_animacao = arvore.get("parameters/playback")

func _atualizar_animacao(eixo_x: float) -> void:
	var novo_estado := "Idle"
	if vida <= 0:
		novo_estado = "Hurt"
	elif tempo_animacao_ataque > 0.0:
		novo_estado = "Attack"
	elif tempo_dash > 0.0:
		novo_estado = "Dash"
	elif not is_on_floor():
		novo_estado = "Jump"
	elif absf(eixo_x) > 0.05:
		novo_estado = "Run"
	if novo_estado != estado_animacao:
		estado_animacao = novo_estado
		reproducao_animacao.travel(estado_animacao)

func _parte_capsula(nome: String, raio: float, altura: float, pos: Vector3, cor: Color) -> void:
	var parte := MeshInstance3D.new()
	parte.name = nome
	var malha := CapsuleMesh.new()
	malha.radius = raio
	malha.height = altura
	parte.mesh = malha
	parte.position = pos
	parte.material_override = _material(cor)
	visuais.add_child(parte)

func _parte_esfera(nome: String, raio: float, pos: Vector3, cor: Color) -> void:
	var parte := MeshInstance3D.new()
	parte.name = nome
	var malha := SphereMesh.new()
	malha.radius = raio
	malha.height = raio * 2.0
	parte.mesh = malha
	parte.position = pos
	parte.material_override = _material(cor)
	visuais.add_child(parte)

func _parte_caixa(nome: String, tamanho: Vector3, pos: Vector3, cor: Color) -> void:
	var parte := MeshInstance3D.new()
	parte.name = nome
	var malha := BoxMesh.new()
	malha.size = tamanho
	parte.mesh = malha
	parte.position = pos
	parte.material_override = _material(cor)
	visuais.add_child(parte)

func _material(cor: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = cor
	material.roughness = 0.82
	return material

func _cor_equipado(slot: String, padrao: Color) -> Color:
	var id: String = Inventario.equipado.get(slot, "")
	if Inventario.CATALOGO_EQUIP.has(id):
		return Inventario.CATALOGO_EQUIP[id]["cor"]
	return padrao

func _atacar() -> void:
	tempo_animacao_ataque = 0.3
	for inimigo in get_tree().get_nodes_in_group("inimigos_3d"):
		var diferenca: Vector3 = inimigo.global_position - global_position
		if diferenca.x * direcao > -0.5 and absf(diferenca.x) <= 3.2 and absf(diferenca.z) <= 1.6 and absf(diferenca.y) <= 2.0:
			inimigo.receber_dano(dano_ataque)

func levar_dano(valor: int) -> void:
	if vida <= 0 or invulneravel > 0.0:
		return
	vida = maxi(0, vida - maxi(1, valor - defesa))
	invulneravel = 0.9
	vida_alterada.emit(vida, vida_max)
	if vida == 0:
		morreu.emit()

func curar(valor: int) -> void:
	if vida <= 0:
		return
	vida = mini(vida_max, vida + valor)
	vida_alterada.emit(vida, vida_max)

func _usar_carta(slot: int) -> void:
	var carta_id: String = Inventario.cartas_equipadas[slot]
	if carta_id == "" or not Inventario.CATALOGO_CARTAS.has(carta_id) or recargas_cartas[slot] > 0.0:
		return
	var carta: Dictionary = Inventario.CATALOGO_CARTAS[carta_id]
	recargas_cartas[slot] = float(carta["recarga"])
	match String(carta["ativo"]):
		"cura":
			curar(40 if carta_id == "furia_carmesim" else 25)
		"vel":
			bonus_velocidade_habilidade = 0.8
			tempo_bonus_velocidade = 3.0
		"impulso":
			tempo_dash = maxf(tempo_dash, 0.35)
			velocity.y = maxf(velocity.y, 6.5)
			_dano_em_area(28, 2.8)
		"area":
			_dano_em_area(24 + int(carta["atk"]), 5.5)
		"raio":
			_dano_em_area(48 + int(carta["atk"]), 10.0)

func _dano_em_area(valor: int, raio: float) -> void:
	for inimigo in get_tree().get_nodes_in_group("inimigos_3d"):
		if inimigo.global_position.distance_to(global_position) <= raio:
			inimigo.receber_dano(valor)

func _configurar_acoes() -> void:
	_adicionar_acao("mover_esquerda", [KEY_A, KEY_LEFT])
	_adicionar_acao("mover_direita", [KEY_D, KEY_RIGHT])
	_adicionar_acao("mover_frente", [KEY_W, KEY_UP])
	_adicionar_acao("mover_fundo", [KEY_S, KEY_DOWN])
	_adicionar_acao("pular", [KEY_SPACE])
	_adicionar_acao("atacar", [KEY_J])
	_adicionar_acao("dash", [KEY_SHIFT])
	_adicionar_acao("escudo", [KEY_K])
	_adicionar_acao("carta_1", [KEY_1])
	_adicionar_acao("carta_2", [KEY_2])
	_adicionar_acao("carta_3", [KEY_3])

func _adicionar_acao(nome: String, teclas: Array) -> void:
	if not InputMap.has_action(nome):
		InputMap.add_action(nome)
	for tecla in teclas:
		var evento := InputEventKey.new()
		evento.physical_keycode = tecla
		if not InputMap.action_has_event(nome, evento):
			InputMap.action_add_event(nome, evento)
