extends CharacterBody3D

signal vida_alterada(atual: int, maximo: int)
signal pegou_gelo
signal recargas_alteradas(recargas: Array)

const SHADER_OUTLINE := preload("res://shaders/toon_outline.gdshader")
const Ice3D = preload("res://scripts/ice_3d.gd")
const Shield3D = preload("res://scripts/shield_3d.gd")
const Lightning3D = preload("res://scripts/lightning_3d.gd")

const GRAVIDADE := 26.0
const PULO_VEL := 11.4
const PULO_DUPLO_VEL := 10.6
const MAX_PULOS := 2
const PIXEL_SIZE := 0.0135

@export var permitir_profundidade_z := false
@export var limite_z := 2.5
# Ative true quando substituir as malhas modulares pelos modelos .glb exportados do Blender
@export var usar_malhas_3d_glb := false

var personagem_id := "tigre"
var cor_tema := Color("ff7a2f")
var vida_max := 100
var vida := 100
var vel_base := 7.0
var dano_base := 20
var defesa_total := 0
var alcance := 2.8
var tempo_guardar := 10.0
var direcao := 1.0  # 1 = direita, -1 = esquerda
var pulos_restantes := MAX_PULOS
var pulo_antes := false
var atravessando_t := 0.0
var invencivel := 0.0
var travado := 0.0
var dash_t := 0.0
var dash_cd := 0.0
var especial_cd := 0.0
var buff_vel_t := 0.0
var ocioso_t := 0.0
var combo_step := 0
var combo_reset_t := 0.0
var tem_gelo := false
var carta_cds: Array = [0.0, 0.0, 0.0]

# Estado de animacao da sprite sheet real do heroi
var anim_nome := "parado"
var anim_t := 0.0
var anim_mapa := {}  # nome -> [linha, qtd_quadros, fps, loop]
var sheet_cols := 14

# Estado de controles virtuais (mobile)
var mobile_eixo_x := 0.0
var mobile_eixo_y := 0.0
var mobile_pulo_fila := false
var mobile_ataque_fila := false
var mobile_dash_fila := false
var mobile_especial_fila := false
var mobile_carta_fila := -1

# Nos da arvore modular CharacterBase
var visuals: Node3D
var skeleton: Skeleton3D
var bone_mao: BoneAttachment3D
var arma_mesh: MeshInstance3D
var pecas_mesh := {}
var heroi_sprite: Sprite3D
var aura_equip: MeshInstance3D
var anim_player: AnimationPlayer
var anim_tree: AnimationTree
var state_machine: AnimationNodeStateMachinePlayback
var blob_shadow: MeshInstance3D
var outline_mat: ShaderMaterial

func _ready() -> void:
	add_to_group("jogador")
	collision_layer = 4
	collision_mask = 1 | 2
	axis_lock_linear_z = not permitir_profundidade_z

	personagem_id = EstadoJogo.personagem_id
	var dados: Dictionary = EstadoJogo.dados_atual()
	cor_tema = dados["cor"]
	tempo_guardar = float(dados.get("tempo_guardar", 10.0))

	_montar_arvore_nos()
	_montar_sprite_heroi(dados)
	_montar_materiais_e_equipamentos()
	_montar_animacoes()
	_recalcular_atributos(true)

	Inventario.inventario_alterado.connect(_ao_mudar_inventario)

func _montar_arvore_nos() -> void:
	var col := get_node_or_null("CollisionShape3D") as CollisionShape3D
	if not col:
		col = CollisionShape3D.new()
		col.name = "CollisionShape3D"
		var cap := CapsuleShape3D.new()
		cap.height = 1.5
		cap.radius = 0.35
		col.shape = cap
		col.position = Vector3(0, 0.75, 0)
		add_child(col)

	visuals = get_node_or_null("Visuals") as Node3D
	if not visuals:
		visuals = Node3D.new()
		visuals.name = "Visuals"
		add_child(visuals)

	skeleton = visuals.get_node_or_null("Skeleton3D") as Skeleton3D
	if not skeleton:
		skeleton = Skeleton3D.new()
		skeleton.name = "Skeleton3D"
		visuals.add_child(skeleton)

	if skeleton.get_bone_count() == 0:
		_criar_esqueleto_base()

	# Estrutura modular pronta para receber malhas .glb do Blender
	pecas_mesh["cabeca"] = _obter_ou_criar_peca("Cabeca", _criar_mesh_cabeca(), Vector3(0, 1.32, 0))
	pecas_mesh["corpo"] = _obter_ou_criar_peca("Corpo", _criar_mesh_corpo(), Vector3(0, 0.88, 0))
	pecas_mesh["pernas"] = _obter_ou_criar_peca("Pernas", _criar_mesh_pernas(), Vector3(0, 0.44, 0))
	pecas_mesh["luvas"] = _obter_ou_criar_peca("Luvas", _criar_mesh_luvas(), Vector3(0.32, 0.86, 0.14))
	pecas_mesh["botas"] = _obter_ou_criar_peca("Botas", _criar_mesh_botas(), Vector3(0.0, 0.11, 0))

	bone_mao = skeleton.get_node_or_null("BoneMaoDireita") as BoneAttachment3D
	if not bone_mao:
		bone_mao = BoneAttachment3D.new()
		bone_mao.name = "BoneMaoDireita"
		bone_mao.bone_name = "mao_direita"
		skeleton.add_child(bone_mao)

	arma_mesh = bone_mao.get_node_or_null("Arma") as MeshInstance3D
	if not arma_mesh:
		arma_mesh = MeshInstance3D.new()
		arma_mesh.name = "Arma"
		var ab := BoxMesh.new()
		ab.size = Vector3(0.12, 1.05, 0.06)
		arma_mesh.mesh = ab
		arma_mesh.position = Vector3(0.08, 0.34, 0.08)
		arma_mesh.rotation_degrees = Vector3(0, 0, -24)
		bone_mao.add_child(arma_mesh)

	# Enquanto nao ha arquivos .glb externos, oculta os blocos primitivos e mostra a arte anime animada
	skeleton.visible = usar_malhas_3d_glb

	# Sprite3D com a sprite sheet real do personagem escolhido
	heroi_sprite = visuals.get_node_or_null("HeroiSprite") as Sprite3D
	if not heroi_sprite:
		heroi_sprite = Sprite3D.new()
		heroi_sprite.name = "HeroiSprite"
		visuals.add_child(heroi_sprite)
	heroi_sprite.visible = not usar_malhas_3d_glb

	# Anel sutil de raridade do equipamento sob os pes
	aura_equip = get_node_or_null("AuraEquip") as MeshInstance3D
	if not aura_equip:
		aura_equip = MeshInstance3D.new()
		aura_equip.name = "AuraEquip"
		var tor := TorusMesh.new()
		tor.inner_radius = 0.52
		tor.outer_radius = 0.62
		aura_equip.mesh = tor
		aura_equip.position = Vector3(0, 0.03, 0)
		aura_equip.scale = Vector3(1.1, 0.15, 0.72)
		add_child(aura_equip)

	# BlobShadow leve sob os pes
	blob_shadow = get_node_or_null("BlobShadow") as MeshInstance3D
	if not blob_shadow:
		blob_shadow = MeshInstance3D.new()
		blob_shadow.name = "BlobShadow"
		var quad := PlaneMesh.new()
		quad.size = Vector2(1.45, 0.92)
		blob_shadow.mesh = quad
		blob_shadow.position = Vector3(0, 0.02, 0)
		var mat_sh := StandardMaterial3D.new()
		mat_sh.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat_sh.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat_sh.albedo_texture = _gerar_textura_sombra()
		blob_shadow.material_override = mat_sh
		add_child(blob_shadow)

	anim_player = get_node_or_null("AnimationPlayer") as AnimationPlayer
	if not anim_player:
		anim_player = AnimationPlayer.new()
		anim_player.name = "AnimationPlayer"
		add_child(anim_player)

	anim_tree = get_node_or_null("AnimationTree") as AnimationTree
	if not anim_tree:
		anim_tree = AnimationTree.new()
		anim_tree.name = "AnimationTree"
		add_child(anim_tree)

func _montar_sprite_heroi(dados: Dictionary) -> void:
	var folha: Texture2D = load(String(dados["folha"]))
	var anims: Array = dados["anims"]
	sheet_cols = int(folha.get_width() / 320)
	var sheet_rows := int(folha.get_height() / 256)
	heroi_sprite.texture = folha
	heroi_sprite.hframes = sheet_cols
	heroi_sprite.vframes = sheet_rows
	heroi_sprite.pixel_size = PIXEL_SIZE
	# Linha dos pes em cada celula (238/256): alinha perfeitamente sobre y=0.0
	heroi_sprite.position = Vector3(0.0, 110.0 * PIXEL_SIZE, 0.0)
	heroi_sprite.shaded = false
	heroi_sprite.double_sided = true
	heroi_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED

	anim_mapa.clear()
	for linha in anims.size():
		var a: Array = anims[linha]
		anim_mapa[String(a[0])] = [linha, int(a[1]), float(a[2]), bool(a[3])]
	_tocar_sprite_anim("parado")

func _tocar_sprite_anim(nome: String) -> void:
	if not anim_mapa.has(nome):
		nome = "parado"
	if anim_nome != nome:
		anim_nome = nome
		anim_t = 0.0

func _atualizar_quadro_sprite(delta: float) -> void:
	if not heroi_sprite or not heroi_sprite.visible or not anim_mapa.has(anim_nome):
		return
	var cfg: Array = anim_mapa[anim_nome]
	var linha := int(cfg[0])
	var qtd := int(cfg[1])
	var fps := float(cfg[2])
	var loop := bool(cfg[3])

	anim_t += delta * fps
	var col := 0
	if loop:
		col = int(anim_t) % maxi(1, qtd)
	else:
		col = mini(int(anim_t), maxi(0, qtd - 1))
	heroi_sprite.frame = linha * sheet_cols + col

	# Flash branco sutil ao tomar dano
	if invencivel > 0.72:
		heroi_sprite.modulate = Color(2.0, 1.4, 1.4)
	elif buff_vel_t > 0.0:
		heroi_sprite.modulate = cor_tema.lightened(0.45)
	else:
		heroi_sprite.modulate = Color.WHITE

func _anim_terminou() -> bool:
	if not anim_mapa.has(anim_nome):
		return true
	var cfg: Array = anim_mapa[anim_nome]
	return (not bool(cfg[3])) and anim_t >= float(cfg[1]) - 0.1

func _criar_esqueleto_base() -> void:
	skeleton.add_bone("raiz")
	skeleton.set_bone_rest(0, Transform3D.IDENTITY)
	skeleton.add_bone("quadril")
	skeleton.set_bone_parent(1, 0)
	skeleton.set_bone_rest(1, Transform3D(Basis.IDENTITY, Vector3(0, 0.65, 0)))
	skeleton.add_bone("tronco")
	skeleton.set_bone_parent(2, 1)
	skeleton.set_bone_rest(2, Transform3D(Basis.IDENTITY, Vector3(0, 0.25, 0)))
	skeleton.add_bone("mao_direita")
	skeleton.set_bone_parent(3, 2)
	skeleton.set_bone_rest(3, Transform3D(Basis.IDENTITY, Vector3(0.38, -0.05, 0.22)))

func _obter_ou_criar_peca(nome_no: String, mesh: Mesh, pos: Vector3) -> MeshInstance3D:
	var mi := skeleton.get_node_or_null(nome_no) as MeshInstance3D
	if not mi:
		mi = MeshInstance3D.new()
		mi.name = nome_no
		mi.mesh = mesh
		mi.position = pos
		skeleton.add_child(mi)
	return mi

func _criar_mesh_cabeca() -> Mesh:
	var sp := SphereMesh.new()
	sp.radius = 0.26
	sp.height = 0.50
	return sp

func _criar_mesh_corpo() -> Mesh:
	var bx := BoxMesh.new()
	bx.size = Vector3(0.46, 0.56, 0.30)
	return bx

func _criar_mesh_pernas() -> Mesh:
	var bx := BoxMesh.new()
	bx.size = Vector3(0.40, 0.44, 0.26)
	return bx

func _criar_mesh_luvas() -> Mesh:
	var sp := SphereMesh.new()
	sp.radius = 0.13
	sp.height = 0.24
	return sp

func _criar_mesh_botas() -> Mesh:
	var bx := BoxMesh.new()
	bx.size = Vector3(0.46, 0.22, 0.34)
	return bx

func _mat_toon(cor: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = cor
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	mat.roughness = 1.0
	if not OS.has_feature("mobile"):
		if not outline_mat:
			outline_mat = ShaderMaterial.new()
			outline_mat.shader = SHADER_OUTLINE
		mat.next_pass = outline_mat
	return mat

func _gerar_textura_sombra() -> ImageTexture:
	var sz := 64
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var c := Vector2(sz * 0.5, sz * 0.5)
	for y in sz:
		for x in sz:
			var d := Vector2(x, y).distance_to(c) / (sz * 0.48)
			var a := clampf(1.0 - d * d, 0.0, 1.0) * 0.62
			img.set_pixel(x, y, Color(0, 0, 0, a))
	return ImageTexture.create_from_image(img)

func _montar_materiais_e_equipamentos() -> void:
	for slot in ["cabeca", "corpo", "pernas", "luvas", "botas"]:
		var item_id: String = Inventario.equipado.get(slot, "")
		var cor := cor_tema.darkened(0.35)
		if item_id != "" and Inventario.CATALOGO_EQUIP.has(item_id):
			cor = Inventario.CATALOGO_EQUIP[item_id]["cor"]
		pecas_mesh[slot].material_override = _mat_toon(cor)

	var arma_id: String = Inventario.equipado.get("arma", "")
	var cor_arma := cor_tema.lightened(0.25)
	var cor_rar := cor_tema
	if arma_id != "" and Inventario.CATALOGO_EQUIP.has(arma_id):
		cor_arma = Inventario.CATALOGO_EQUIP[arma_id]["cor"]
		cor_rar = Inventario.RARIDADE_CORES[Inventario.CATALOGO_EQUIP[arma_id]["raridade"]]
	arma_mesh.material_override = _mat_toon(cor_arma)
	arma_mesh.visible = (arma_id != "")

	if aura_equip:
		var amat := StandardMaterial3D.new()
		amat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		amat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		amat.albedo_color = Color(cor_rar.r, cor_rar.g, cor_rar.b, 0.42)
		aura_equip.material_override = amat

func _montar_animacoes() -> void:
	var lib := AnimationLibrary.new()
	lib.add_animation("Idle", _criar_anim_idle())
	lib.add_animation("Run", _criar_anim_run())
	lib.add_animation("Jump", _criar_anim_jump())
	lib.add_animation("Attack1", _criar_anim_attack(0.30, -95.0))
	lib.add_animation("Attack2", _criar_anim_attack(0.28, -125.0))
	lib.add_animation("Attack3", _criar_anim_attack(0.36, -165.0))
	lib.add_animation("Skill", _criar_anim_attack(0.40, -190.0))
	lib.add_animation("Hurt", _criar_anim_hurt())
	if anim_player.has_animation_library(""):
		anim_player.remove_animation_library("")
	anim_player.add_animation_library("", lib)

	var sm := AnimationNodeStateMachine.new()
	for nome_st in ["Idle", "Run", "Jump", "Attack1", "Attack2", "Attack3", "Skill", "Hurt"]:
		var node := AnimationNodeAnimation.new()
		node.animation = nome_st
		sm.add_node(nome_st, node)
	var tr_start := AnimationNodeStateMachineTransition.new()
	tr_start.advance_mode = AnimationNodeStateMachineTransition.ADVANCE_MODE_AUTO
	sm.add_transition("Start", "Idle", tr_start)
	anim_tree.tree_root = sm
	anim_tree.anim_player = NodePath("../AnimationPlayer")
	anim_tree.active = true
	state_machine = anim_tree.get("parameters/playback")

func _track_pos(anim: Animation, path: NodePath, keys: Array) -> void:
	var t := anim.add_track(Animation.TYPE_POSITION_3D)
	anim.track_set_path(t, path)
	for k in keys:
		anim.position_track_insert_key(t, k[0], k[1])

func _track_rot(anim: Animation, path: NodePath, keys: Array) -> void:
	var t := anim.add_track(Animation.TYPE_ROTATION_3D)
	anim.track_set_path(t, path)
	for k in keys:
		anim.rotation_track_insert_key(t, k[0], Quaternion.from_euler(Vector3(deg_to_rad(k[1].x), deg_to_rad(k[1].y), deg_to_rad(k[1].z))))

func _criar_anim_idle() -> Animation:
	var a := Animation.new()
	a.length = 1.2
	a.loop_mode = Animation.LOOP_LINEAR
	_track_pos(a, "Visuals/Skeleton3D", [[0.0, Vector3.ZERO], [0.6, Vector3(0, 0.06, 0)], [1.2, Vector3.ZERO]])
	return a

func _criar_anim_run() -> Animation:
	var a := Animation.new()
	a.length = 0.44
	a.loop_mode = Animation.LOOP_LINEAR
	_track_pos(a, "Visuals/Skeleton3D", [[0.0, Vector3.ZERO], [0.11, Vector3(0, 0.14, 0)], [0.22, Vector3.ZERO], [0.33, Vector3(0, 0.14, 0)], [0.44, Vector3.ZERO]])
	return a

func _criar_anim_jump() -> Animation:
	var a := Animation.new()
	a.length = 0.4
	_track_pos(a, "Visuals/Skeleton3D", [[0.0, Vector3(0, 0.08, 0)], [0.4, Vector3(0, 0.04, 0)]])
	return a

func _criar_anim_attack(dur: float, ang_final: float) -> Animation:
	var a := Animation.new()
	a.length = dur
	_track_rot(a, "Visuals/Skeleton3D/BoneMaoDireita/Arma", [[0.0, Vector3(0, 0, 35)], [dur * 0.45, Vector3(0, 0, ang_final)], [dur, Vector3(0, 0, -24)]])
	return a

func _criar_anim_hurt() -> Animation:
	var a := Animation.new()
	a.length = 0.30
	_track_rot(a, "Visuals/Skeleton3D", [[0.0, Vector3(0, 0, 26)], [0.30, Vector3.ZERO]])
	return a

func _ao_mudar_inventario() -> void:
	_montar_materiais_e_equipamentos()
	_recalcular_atributos(false)

func _recalcular_atributos(cheio: bool) -> void:
	var dados: Dictionary = EstadoJogo.dados_atual()
	var bonus: Dictionary = Inventario.bonus_totais()
	var cls: Dictionary = EstadoJogo.classe_atual()
	var hp_ant := vida_max
	vida_max = int(dados["vida"]) + int(bonus["hp"]) + int(cls.get("bonus_hp", 0))
	vel_base = (float(dados["vel"]) / 46.0) + float(bonus["vel"]) + float(cls.get("bonus_vel", 0.0))
	dano_base = int(dados["dano"]) + int(bonus["atk"]) + int(cls.get("bonus_atk", 0))
	defesa_total = int(bonus["def"]) + int(cls.get("bonus_def", 0))
	alcance = (float(dados.get("alcance", 120.0)) / 42.0) + float(cls.get("bonus_alcance", 0.0))
	if cheio:
		vida = vida_max
	elif vida_max > hp_ant:
		vida += (vida_max - hp_ant)
	vida = clampi(vida, 0, vida_max)
	vida_alterada.emit(vida, vida_max)

func _physics_process(delta: float) -> void:
	invencivel = maxf(0.0, invencivel - delta)
	travado = maxf(0.0, travado - delta)
	dash_t = maxf(0.0, dash_t - delta)
	dash_cd = maxf(0.0, dash_cd - delta)
	especial_cd = maxf(0.0, especial_cd - delta)
	buff_vel_t = maxf(0.0, buff_vel_t - delta)
	atravessando_t = maxf(0.0, atravessando_t - delta)
	if combo_reset_t > 0.0:
		combo_reset_t -= delta
		if combo_reset_t <= 0.0:
			combo_step = 0
	for i in 3:
		carta_cds[i] = maxf(0.0, float(carta_cds[i]) - delta)
	recargas_alteradas.emit(carta_cds)

	velocity.y -= GRAVIDADE * delta

	var eixo_x := mobile_eixo_x
	var eixo_y := mobile_eixo_y
	var pulo_agora := Input.is_physical_key_pressed(KEY_SPACE) or mobile_pulo_fila
	var apertou_pulo := (pulo_agora and not pulo_antes) or mobile_pulo_fila
	pulo_antes = Input.is_physical_key_pressed(KEY_SPACE)
	mobile_pulo_fila = false

	if vida > 0:
		if Input.is_physical_key_pressed(KEY_LEFT):
			eixo_x -= 1.0
		if Input.is_physical_key_pressed(KEY_RIGHT):
			eixo_x += 1.0
		if Input.is_physical_key_pressed(KEY_DOWN):
			eixo_y -= 1.0
		if Input.is_physical_key_pressed(KEY_UP):
			eixo_y += 1.0

		var pediu_ataque := Input.is_physical_key_pressed(KEY_Z) or Input.is_physical_key_pressed(KEY_J) or mobile_ataque_fila
		mobile_ataque_fila = false
		if pediu_ataque and travado <= 0.0:
			_atacar()

		var pediu_especial := Input.is_physical_key_pressed(KEY_F) or Input.is_physical_key_pressed(KEY_K) or mobile_especial_fila
		mobile_especial_fila = false
		if pediu_especial and travado <= 0.0 and especial_cd <= 0.0:
			_usar_especial()

		var pediu_dash := Input.is_physical_key_pressed(KEY_SHIFT) or mobile_dash_fila
		mobile_dash_fila = false
		if pediu_dash and dash_cd <= 0.0:
			dash_cd = 0.85
			dash_t = 0.24
			travado = 0.24
			invencivel = maxf(invencivel, 0.28)
			_tocar_estado("Run")
			_tocar_sprite_anim("investida")

		if mobile_carta_fila >= 0:
			usar_carta_slot(mobile_carta_fila)
			mobile_carta_fila = -1

	eixo_x = clampf(eixo_x, -1.0, 1.0)
	var vel_mult := 1.45 if buff_vel_t > 0.0 else 1.0
	velocity.x = (direcao * vel_base * 2.2) if dash_t > 0.0 else (eixo_x * vel_base * vel_mult)
	if permitir_profundidade_z:
		velocity.z = -eixo_y * vel_base * 0.65

	if is_on_floor():
		pulos_restantes = MAX_PULOS
	elif pulos_restantes == MAX_PULOS:
		pulos_restantes = MAX_PULOS - 1

	if vida > 0 and apertou_pulo:
		if eixo_y < -0.45 and is_on_floor():
			atravessando_t = 0.30
			position.y -= 0.08
		elif pulos_restantes > 0:
			var eh_duplo := not is_on_floor()
			velocity.y = PULO_DUPLO_VEL if eh_duplo else PULO_VEL
			pulos_restantes -= 1
			_tocar_estado("Jump")
			_tocar_sprite_anim("pular")
			if eh_duplo and anim_mapa.has("pular") and int(anim_mapa["pular"][1]) >= 3:
				anim_t = 2.0

	if velocity.y > 0.05 or atravessando_t > 0.0:
		set_collision_mask_value(2, false)
	else:
		set_collision_mask_value(2, true)

	if eixo_x != 0.0 and dash_t <= 0.0:
		direcao = 1.0 if eixo_x > 0.0 else -1.0
		heroi_sprite.flip_h = direcao < 0.0
		skeleton.scale.x = direcao

	move_and_slide()
	if permitir_profundidade_z:
		global_position.z = clampf(global_position.z, -limite_z, limite_z)

	position.x = clampf(position.x, -13.0, 13.0)

	# Tempo ocioso (para guardar espada/escudo do Tigre e do Cavaleiro do Dragao)
	if absf(eixo_x) > 0.05 or travado > 0.0 or not is_on_floor():
		ocioso_t = 0.0
	else:
		ocioso_t += delta

	if vida > 0 and travado <= 0.0:
		if not is_on_floor():
			_tocar_estado("Jump")
			_tocar_sprite_anim("pular")
		elif absf(eixo_x) > 0.05:
			_tocar_estado("Run")
			_tocar_sprite_anim("correr")
		else:
			_tocar_estado("Idle")
			if anim_mapa.has("guardar") and ocioso_t > tempo_guardar:
				if anim_nome != "guardar" and anim_nome != "guardado":
					_tocar_sprite_anim("guardar")
				elif anim_nome == "guardar" and _anim_terminou():
					_tocar_sprite_anim("guardado")
			else:
				_tocar_sprite_anim("parado")

	_atualizar_quadro_sprite(delta)

func _tocar_estado(nome_st: String) -> void:
	if state_machine and state_machine.get_current_node() != nome_st:
		state_machine.travel(nome_st)

func _atacar() -> void:
	combo_step = (combo_step % 3) + 1
	combo_reset_t = 0.75
	travado = 0.30
	_tocar_estado("Attack" + str(combo_step))
	_tocar_sprite_anim("atacar")
	var mult_combo := 1.0 + (combo_step - 1) * 0.2
	var dano_golpe := int(round(dano_base * mult_combo))

	for m in get_tree().get_nodes_in_group("monstros"):
		var d: Vector3 = m.position - position
		var eh_boss: bool = m.is_in_group("boss")
		var ok_y := absf(d.y) < (3.6 if eh_boss else 1.8)
		var ok_x := (d.x * direcao > -0.5) and (absf(d.x) < alcance + (0.9 if eh_boss else 0.0))
		if ok_x and ok_y:
			m.levar_dano(9999 if (m.congelado and not eh_boss) else dano_golpe)

	for b in get_tree().get_nodes_in_group("blocos"):
		var d: Vector3 = b.position - position
		if d.x * direcao > -0.8 and absf(d.x) < alcance and d.y > -0.4 and d.y < 3.4:
			b.bater()

	if tem_gelo:
		var tiro := Ice3D.new()
		tiro.tipo = "tiro"
		tiro.direcao = direcao
		tiro.position = position + Vector3(direcao * 0.9, 1.0, 0)
		get_parent().add_child(tiro)

func _usar_especial() -> void:
	if personagem_id == "aurora":
		if vida >= vida_max:
			return
		especial_cd = 5.0
		travado = 0.34
		_tocar_estado("Skill")
		_tocar_sprite_anim("atacar")
		var cura := 35 + int(EstadoJogo.classe_atual().get("bonus_cura", 0))
		vida = mini(vida_max, vida + cura)
		vida_alterada.emit(vida, vida_max)
		return

	especial_cd = 1.6
	travado = 0.34
	_tocar_estado("Skill")
	if personagem_id == "dragao":
		_tocar_sprite_anim("escudo")
		var esc := Shield3D.new()
		esc.direcao = direcao
		esc.dono = self
		esc.dano = int(dano_base * 1.1)
		esc.position = position + Vector3(direcao * 0.9, 1.0, 0)
		get_parent().add_child(esc)
	else:
		_tocar_sprite_anim("investida")
		dash_t = 0.16
		for m in get_tree().get_nodes_in_group("monstros"):
			if m.position.distance_to(position) < alcance + 1.8:
				m.levar_dano(int(dano_base * 1.7))

func usar_carta_slot(slot_idx: int) -> void:
	if vida <= 0 or slot_idx < 0 or slot_idx >= 3:
		return
	if float(carta_cds[slot_idx]) > 0.0:
		return
	var cid: String = Inventario.cartas_equipadas[slot_idx]
	if cid == "" or not Inventario.CATALOGO_CARTAS.has(cid):
		return
	var c: Dictionary = Inventario.CATALOGO_CARTAS[cid]
	carta_cds[slot_idx] = float(c["recarga"])
	_tocar_estado("Skill")
	_tocar_sprite_anim("atacar")

	match String(c["ativo"]):
		"cura":
			vida = mini(vida_max, vida + 30)
			vida_alterada.emit(vida, vida_max)
		"vel":
			buff_vel_t = 3.0
		"impulso":
			velocity.y = PULO_VEL * 0.95
			velocity.x = direcao * vel_base * 2.0
		"area":
			for m in get_tree().get_nodes_in_group("monstros"):
				if m.position.distance_to(position) < 4.5:
					m.levar_dano(int(dano_base * 1.8))
		"raio":
			for m in get_tree().get_nodes_in_group("monstros"):
				var r := Lightning3D.new()
				r.tipo = "aliado"
				r.position = Vector3(m.position.x, 0.0, 0.0)
				r.dano = int(dano_base * 2.2)
				get_parent().add_child(r)
				m.levar_dano(int(dano_base * 2.2))

func ganhar_gelo() -> void:
	tem_gelo = true
	pegou_gelo.emit()

func levar_dano(valor: int) -> void:
	if invencivel > 0.0 or vida <= 0:
		return
	var dano_real := maxi(2, valor - int(defesa_total * 0.35))
	vida = maxi(0, vida - dano_real)
	vida_alterada.emit(vida, vida_max)
	invencivel = 0.95
	travado = 0.25
	_tocar_estado("Hurt")
	_tocar_sprite_anim("dano")
	if vida <= 0:
		visuals.rotation_degrees.z = 90.0
