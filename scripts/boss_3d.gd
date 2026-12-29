extends CharacterBody3D

const Lightning3D = preload("res://scripts/lightning_3d.gd")
const TEX_CORPO: Texture2D = preload("res://assets/boss_corpo.png")
const TEX_ASA_ESQ: Texture2D = preload("res://assets/boss_asa_esq.png")
const TEX_ASA_DIR: Texture2D = preload("res://assets/boss_asa_dir.png")
const TEX_PLUMA: Texture2D = preload("res://assets/boss_pluma.png")
const TEX_ESPADA: Texture2D = preload("res://assets/boss_espada.png")

signal morreu_definitivo(tipo: String)
signal mudou_fase(fase: int)
signal vida_alterada(atual: int, maximo: int, vidas_restantes: int, fase: int)

const PIXEL_SIZE := 0.0135
const CENTRO_IMG := Vector2(126.5, 190.0)

var tipo := "boss"
var nome := "Cavaleiro dos Raios"
var dados_chefe: Dictionary = {}
var cor_base_boss := Color.WHITE
var alvo: Node3D
var fase := 1
var vidas_restantes := 2  # precisa matar 2x!
var vida_max := 240
var vida := 240
var congelado := false
var tempo := 0.0
var fase_asa := 0.0
var estado := "entrada"  # entrada, combate, carregando, prepara_rasante, rasante, renascendo, morto
var timer_estado := 1.2
var timer_ataque := 1.6
var timer_rasante := 3.6
var timer_pilar := 3.6
var timer_dano := 0.0
var rajadas_restantes := 0
var timer_rajada := 0.0
var direcao_rasante := Vector3.LEFT
var patrulha_lado := 1.0
var timer_troca_lado := 2.2
var esp_rot := 0.0
var esp_alvo_rot := 0.0
var cor_tint := Color.WHITE

var forma := CollisionShape3D.new()
var rig := Node3D.new()
var sp_asa_esq := Sprite3D.new()
var sp_asa_dir := Sprite3D.new()
var sp_pluma := Sprite3D.new()
var sp_corpo := Sprite3D.new()
var sp_espada := Sprite3D.new()
var blob_shadow := MeshInstance3D.new()

func _configurar_peca(sp: Sprite3D, tex: Texture2D, pivo_img: Vector2, z_ord: float) -> void:
	sp.texture = tex
	sp.centered = false
	sp.pixel_size = PIXEL_SIZE
	sp.offset = Vector2(-pivo_img.x, -(tex.get_height() - pivo_img.y))
	sp.position = Vector3((pivo_img.x - CENTRO_IMG.x) * PIXEL_SIZE, (CENTRO_IMG.y - pivo_img.y) * PIXEL_SIZE, z_ord)
	rig.add_child(sp)

func _ready() -> void:
	add_to_group("monstros")
	add_to_group("boss")
	collision_layer = 8
	collision_mask = 0
	axis_lock_linear_z = true

	if not dados_chefe.is_empty():
		nome = String(dados_chefe.get("nome", nome))
		var fases_cfg := clampi(int(dados_chefe.get("fases", 1)), 1, 3)
		vidas_restantes = fases_cfg
		# Divide o HP total do JSON pelas fases (ex: Slime Rei = 1500/1; Lobo Alfa = 5000/2 = 2500 por fase)
		var hp_total := maxi(240, int(dados_chefe.get("hp", 240)))
		vida_max = maxi(120, int(round(float(hp_total) / float(fases_cfg))))
		vida = vida_max
		var el := String(dados_chefe.get("elemento", ""))
		if el == "Água":
			cor_base_boss = Color(0.55, 0.88, 1.25)
		elif el == "Natureza":
			cor_base_boss = Color(0.65, 1.20, 0.72)
		elif el == "Trevas":
			cor_base_boss = Color(0.85, 0.55, 1.15)
		elif el == "Luz":
			cor_base_boss = Color(1.30, 1.20, 0.70)
		cor_tint = cor_base_boss

	var bx := BoxShape3D.new()
	bx.size = Vector3(2.4, 4.4, 1.8)
	forma.shape = bx
	forma.position = Vector3(0, 2.2, 0)
	add_child(forma)

	rig.position = Vector3(0, 2.4, 0)
	add_child(rig)

	_configurar_peca(sp_asa_esq, TEX_ASA_ESQ, Vector2(110, 82), -0.08)
	_configurar_peca(sp_asa_dir, TEX_ASA_DIR, Vector2(188, 82), -0.08)
	_configurar_peca(sp_pluma, TEX_PLUMA, Vector2(138, 34), -0.04)
	_configurar_peca(sp_corpo, TEX_CORPO, Vector2(142, 185), 0.0)
	_configurar_peca(sp_espada, TEX_ESPADA, Vector2(96, 174), 0.06)

	var pm := PlaneMesh.new()
	pm.size = Vector2(3.1, 1.8)
	blob_shadow.mesh = pm
	blob_shadow.position = Vector3(0, 0.04, 0)
	var smat := StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.albedo_texture = preload("res://assets/sombra_blob.png")
	blob_shadow.material_override = smat
	add_child(blob_shadow)

	vida_alterada.emit(vida, vida_max, vidas_restantes, fase)

func _physics_process(delta: float) -> void:
	tempo += delta
	timer_dano = maxf(0.0, timer_dano - delta)

	if is_instance_valid(alvo) and estado in ["entrada", "combate", "carregando", "prepara_rasante"]:
		var dx := alvo.position.x - position.x
		if absf(dx) > 0.4:
			var novo_sinal := 1.0 if dx > 0.0 else -1.0
			rig.scale.x = lerpf(rig.scale.x, -novo_sinal, delta * 8.0)

	if estado == "entrada":
		timer_estado -= delta
		position.y = lerpf(position.y, 1.8, delta * 3.0)
		cor_tint = Color(1.0, 0.65, 0.78).lerp(cor_base_boss, clampf(1.0 - timer_estado / 1.2, 0.0, 1.0))
		esp_alvo_rot = 0.25
		if timer_estado <= 0.0:
			estado = "combate"
			timer_ataque = 1.0
			timer_rasante = 2.8
	elif estado == "renascendo":
		timer_estado -= delta
		cor_tint = Color(2.4, 0.45, 0.70) if fmod(tempo, 0.14) < 0.07 else Color(1.4, 0.85, 1.9)
		rig.position.x = sin(tempo * 55.0) * 0.16
		esp_alvo_rot = 1.35
		if timer_estado <= 0.0:
			rig.position.x = 0.0
			fase += 1
			if dados_chefe.is_empty():
				vida_max = 300
			vida = vida_max
			estado = "combate"
			timer_ataque = 0.8
			timer_rasante = 1.9
			timer_pilar = 1.5
			vida_alterada.emit(vida, vida_max, vidas_restantes, fase)
			mudou_fase.emit(fase)
	elif estado == "combate":
		_atualizar_combate(delta)
	elif estado == "prepara_rasante":
		timer_estado -= delta
		velocity = velocity.lerp(-direcao_rasante * 2.0, delta * 6.0)
		move_and_slide()
		esp_alvo_rot = 1.25
		cor_tint = Color(1.85, 0.42, 0.58)
		if timer_estado <= 0.0:
			estado = "rasante"
			timer_estado = 0.42 if fase == 1 else 0.36
	elif estado == "rasante":
		timer_estado -= delta
		var vel_rasante := 13.0 if fase == 1 else 16.5
		velocity = direcao_rasante * vel_rasante
		move_and_slide()
		position.x = clampf(position.x, -11.5, 11.5)
		position.y = clampf(position.y, 0.4, 6.2)
		esp_alvo_rot = -0.92
		cor_tint = Color(1.45, 0.60, 0.78)
		if is_instance_valid(alvo) and absf(alvo.position.x - position.x) < 1.65 and absf(alvo.position.y - position.y) < 2.4:
			alvo.levar_dano(20 if fase == 2 else 15)
		if timer_estado <= 0.0:
			estado = "combate"
			timer_rasante = 3.8 if fase == 1 else 2.5
	elif estado == "carregando":
		timer_estado -= delta
		velocity = Vector3(sin(tempo * 4.0) * 1.4, 0.8 if position.y < 3.6 else 0.0, 0)
		move_and_slide()
		esp_alvo_rot = 1.55 + sin(tempo * 36.0) * 0.08
		cor_tint = Color(1.75, 0.45, 0.68)
		if timer_estado <= 0.0:
			timer_rajada -= delta
			if rajadas_restantes > 0 and timer_rajada <= 0.0:
				_disparar_raio()
				esp_rot = 0.35
				rajadas_restantes -= 1
				timer_rajada = 0.19 if fase == 1 else 0.13
			if rajadas_restantes <= 0:
				estado = "combate"
				timer_ataque = 2.6 if fase == 1 else 1.8

	_animar_rig(delta)
	blob_shadow.position.y = -position.y + 0.04

func _atualizar_combate(delta: float) -> void:
	timer_troca_lado -= delta
	if timer_troca_lado <= 0.0:
		patrulha_lado = -patrulha_lado
		timer_troca_lado = randf_range(2.2, 3.6)

	if is_instance_valid(alvo):
		var dist_h := (5.2 if fase == 1 else 4.2) * patrulha_lado
		var alvo_x := clampf(alvo.position.x + dist_h + sin(tempo * 1.9) * 1.8, -11.0, 11.0)
		var alvo_y := clampf(alvo.position.y + 1.8 + sin(tempo * 3.1) * 1.6, 0.6, 5.6)
		var dest := Vector3(alvo_x, alvo_y, 0.0)
		var vel_m := 5.2 if fase == 1 else 7.2
		velocity = velocity.lerp((dest - position).limit_length(1.0) * vel_m, delta * 3.8)
		move_and_slide()
		if absf(alvo.position.x - position.x) < 1.35 and absf(alvo.position.y - position.y) < 2.2:
			alvo.levar_dano(16 if fase == 2 else 12)

	esp_alvo_rot = 0.18 + sin(tempo * 3.6) * 0.14
	cor_tint = Color(1.18, 0.88, 0.96) if fase == 2 else Color.WHITE

	timer_ataque -= delta
	timer_rasante -= delta
	timer_pilar -= delta
	if timer_rasante <= 0.0 and is_instance_valid(alvo):
		direcao_rasante = (alvo.position + Vector3(0, 0.9, 0) - position).normalized()
		estado = "prepara_rasante"
		timer_estado = 0.45 if fase == 1 else 0.32
	elif timer_ataque <= 0.0:
		estado = "carregando"
		timer_estado = 0.58 if fase == 1 else 0.44
		rajadas_restantes = 3 if fase == 1 else 5
		timer_rajada = 0.0
	if timer_pilar <= 0.0 and is_instance_valid(alvo):
		_invocar_pilares()
		timer_pilar = 4.4 if fase == 1 else 2.8

func _animar_rig(delta: float) -> void:
	var freq := 6.8 if fase == 1 else 9.2
	var amp := 0.34
	if estado in ["rasante", "prepara_rasante"]:
		freq = 13.5
		amp = 0.46
	elif estado in ["carregando", "renascendo"]:
		freq = 11.0
		amp = 0.40
	fase_asa += delta * freq

	var s := sin(fase_asa)
	var flap := s * amp
	var squash_x := 0.86 + 0.14 * absf(cos(fase_asa))

	if estado == "renascendo":
		sp_asa_esq.rotation.z = 0.45 + absf(s) * 0.18
		sp_asa_dir.rotation.z = -0.45 - absf(s) * 0.18
		sp_asa_esq.scale = Vector3(1.06, 1.06, 1.0)
		sp_asa_dir.scale = Vector3(1.06, 1.06, 1.0)
	else:
		sp_asa_esq.rotation.z = 0.10 - flap
		sp_asa_dir.rotation.z = -0.10 + flap
		sp_asa_esq.scale = Vector3(squash_x, 0.96 + 0.08 * s, 1.0)
		sp_asa_dir.scale = Vector3(squash_x, 0.96 + 0.08 * s, 1.0)

	rig.position.y = 2.4 + s * 0.28
	var incl := clampf(-velocity.x * 0.032, -0.28, 0.28)
	if estado == "rasante":
		incl = clampf(-direcao_rasante.x * 0.40, -0.40, 0.40)
	rig.rotation.z = lerpf(rig.rotation.z, incl, delta * 8.0)

	sp_pluma.rotation.z = clampf(velocity.x * 0.038, -0.35, 0.35) + sin(tempo * 5.2 + 0.8) * 0.16
	esp_rot = lerpf(esp_rot, esp_alvo_rot, delta * 12.0)
	sp_espada.rotation.z = esp_rot

	var c := Color(2.4, 2.4, 2.4) if timer_dano > 0.0 else cor_tint
	for sp in [sp_asa_esq, sp_asa_dir, sp_pluma, sp_corpo, sp_espada]:
		sp.modulate = c

func _disparar_raio() -> void:
	if not is_instance_valid(alvo):
		return
	var origem := position + Vector3(0, 2.2, 0)
	var base_dir := (alvo.position + Vector3(0, 0.9, 0) - origem).normalized()
	var n_tiros := 1 if fase == 1 else 2
	for k in n_tiros:
		var ang := 0.0 if n_tiros == 1 else (k - 0.5) * 0.22
		var r := Lightning3D.new()
		r.tipo = "projetil"
		r.alvo_node = alvo
		r.direcao = base_dir.rotated(Vector3.FORWARD, ang)
		r.velocidade = 11.5 if fase == 1 else 14.0
		r.dano = 12 if fase == 1 else 16
		r.position = origem
		get_parent().add_child(r)

func _invocar_pilares() -> void:
	var qtd := 1 if fase == 1 else 3
	for i in qtd:
		var p := Lightning3D.new()
		p.tipo = "pilar"
		p.alvo_node = alvo
		var offset_x := 0.0 if i == 0 else randf_range(-5.2, 5.2)
		p.position = Vector3(clampf(alvo.position.x + offset_x, -11.5, 11.5), 0.0, 0.0)
		p.dano = 18 if fase == 1 else 22
		p.aviso_dur = 0.78 if fase == 1 else 0.62
		get_parent().add_child(p)

func congelar() -> void:
	levar_dano(25)

func levar_dano(valor: int) -> void:
	if estado in ["entrada", "renascendo", "morto"]:
		return
	vida = maxi(0, vida - valor)
	timer_dano = 0.14
	vida_alterada.emit(vida, vida_max, vidas_restantes, fase)
	if vida <= 0:
		vidas_restantes -= 1
		if vidas_restantes >= 1:
			estado = "renascendo"
			timer_estado = 1.8
			vida_alterada.emit(0, vida_max, vidas_restantes, fase)
		else:
			estado = "morto"
			collision_layer = 0
			remove_from_group("monstros")
			remove_from_group("boss")
			vida_alterada.emit(0, vida_max, 0, fase)
			morreu_definitivo.emit(tipo)
			var tw := create_tween()
			for sp in [sp_asa_esq, sp_asa_dir, sp_pluma, sp_corpo, sp_espada]:
				tw.parallel().tween_property(sp, "modulate:a", 0.0, 1.0)
			tw.tween_callback(queue_free)
