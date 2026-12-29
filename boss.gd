extends CharacterBody2D

const Raio = preload("res://raio.gd")
const TEX_CORPO: Texture2D = preload("res://assets/boss_corpo.png")
const TEX_ASA_ESQ: Texture2D = preload("res://assets/boss_asa_esq.png")
const TEX_ASA_DIR: Texture2D = preload("res://assets/boss_asa_dir.png")
const TEX_PLUMA: Texture2D = preload("res://assets/boss_pluma.png")
const TEX_ESPADA: Texture2D = preload("res://assets/boss_espada.png")

signal morreu_definitivo(tipo: String)
signal mudou_fase(fase: int)
signal vida_alterada(atual: int, maximo: int, vidas_restantes: int, fase: int)

const ESCALA_RIG := 0.72
const CENTRO_IMG := Vector2(126.5, 190.0)

var tipo := "boss"
var nome := "Cavaleiro dos Raios"
var alvo: Node2D
var fase := 1
var vidas_restantes := 2  # precisa matar 2x!
var vida_max := 240
var vida := 240
var congelado := false
var tempo := 0.0
var fase_asa := 0.0
var estado := "entrada"  # entrada, combate, carregando, prepara_rasante, rasante, renascendo, morto
var timer_estado := 1.2
var timer_ataque := 1.5
var timer_rasante := 3.6
var timer_pilar := 3.8
var timer_dano := 0.0
var rajadas_restantes := 0
var timer_rajada := 0.0
var onda_raio := 0.0
var direcao_rasante := Vector2.LEFT
var patrulha_lado := 1.0
var timer_troca_lado := 2.2
var timer_rastro := 0.0
var rastros: Array = []
var raios_aura: Array = []
var timer_aura := 0.0
var esp_rot := 0.0
var esp_alvo_rot := 0.0
var cor_tint := Color.WHITE

var forma := CollisionShape2D.new()
var rig := Node2D.new()
var sp_asa_esq := Sprite2D.new()
var sp_asa_dir := Sprite2D.new()
var sp_pluma := Sprite2D.new()
var sp_corpo := Sprite2D.new()
var sp_espada := Sprite2D.new()
var sprite: Sprite2D  # referencia para compatibilidade

func _configurar_peca(sp: Sprite2D, tex: Texture2D, pivo_img: Vector2) -> void:
	sp.texture = tex
	sp.centered = false
	sp.offset = -pivo_img
	sp.position = pivo_img - CENTRO_IMG
	rig.add_child(sp)

func _ready() -> void:
	add_to_group("monstros")
	add_to_group("boss")
	collision_layer = 4
	collision_mask = 0

	var caixa := RectangleShape2D.new()
	caixa.size = Vector2(110, 210)
	forma.shape = caixa
	forma.position = Vector2(0, -105)
	add_child(forma)

	rig.position = Vector2(0, -136)
	rig.scale = Vector2(ESCALA_RIG, ESCALA_RIG)
	add_child(rig)

	# Ordem de profundidade: asas atras -> pluma -> corpo -> espada na frente
	_configurar_peca(sp_asa_esq, TEX_ASA_ESQ, Vector2(110, 82))
	_configurar_peca(sp_asa_dir, TEX_ASA_DIR, Vector2(188, 82))
	_configurar_peca(sp_pluma, TEX_PLUMA, Vector2(138, 34))
	_configurar_peca(sp_corpo, TEX_CORPO, Vector2(142, 185))
	_configurar_peca(sp_espada, TEX_ESPADA, Vector2(96, 174))
	sprite = sp_corpo

	vida_alterada.emit(vida, vida_max, vidas_restantes, fase)

func _physics_process(delta: float) -> void:
	tempo += delta
	timer_dano = maxf(0.0, timer_dano - delta)
	onda_raio = maxf(0.0, onda_raio - delta)

	# Olha na direcao do jogador (exceto durante o rasante ou morte)
	if is_instance_valid(alvo) and estado in ["entrada", "combate", "carregando", "prepara_rasante"]:
		var dx := alvo.position.x - position.x
		if absf(dx) > 16.0:
			var novo_sinal := 1.0 if dx > 0.0 else -1.0
			rig.scale.x = lerpf(rig.scale.x, -novo_sinal * ESCALA_RIG, delta * 9.0)

	# Atualiza logica de estado e movimento
	if estado == "entrada":
		timer_estado -= delta
		position.y = lerpf(position.y, 400.0, delta * 3.0)
		cor_tint = Color(1.0, 0.65, 0.78).lerp(Color.WHITE, clampf(1.0 - timer_estado / 1.2, 0.0, 1.0))
		esp_alvo_rot = -0.25
		if timer_estado <= 0.0:
			estado = "combate"
			timer_ataque = 1.1
			timer_rasante = 2.8

	elif estado == "renascendo":
		timer_estado -= delta
		cor_tint = Color(2.4, 0.45, 0.70) if fmod(tempo, 0.14) < 0.07 else Color(1.4, 0.85, 1.9)
		rig.position.x = sin(tempo * 55.0) * 7.0
		esp_alvo_rot = -1.35
		if timer_estado <= 0.0:
			rig.position.x = 0.0
			fase = 2
			vida_max = 300
			vida = vida_max
			estado = "combate"
			timer_ataque = 0.9
			timer_rasante = 2.0
			timer_pilar = 1.6
			vida_alterada.emit(vida, vida_max, vidas_restantes, fase)
			mudou_fase.emit(fase)

	elif estado == "morto":
		velocity = Vector2.ZERO

	elif estado == "combate":
		_atualizar_combate(delta)

	elif estado == "prepara_rasante":
		timer_estado -= delta
		velocity = velocity.lerp(-direcao_rasante * 90.0, delta * 6.0)
		move_and_slide()
		esp_alvo_rot = -1.25
		cor_tint = Color(1.85, 0.42, 0.58)
		if timer_estado <= 0.0:
			estado = "rasante"
			timer_estado = 0.42 if fase == 1 else 0.36
			onda_raio = 0.45

	elif estado == "rasante":
		timer_estado -= delta
		var vel_rasante := 580.0 if fase == 1 else 740.0
		velocity = direcao_rasante * vel_rasante
		move_and_slide()
		position.x = clampf(position.x, 90.0, 1190.0)
		position.y = clampf(position.y, 120.0, 560.0)
		esp_alvo_rot = 0.92
		cor_tint = Color(1.45, 0.60, 0.78)
		_spawn_rastro(delta, 0.045)
		if is_instance_valid(alvo) and absf(alvo.position.x - position.x) < 76.0 and absf(alvo.position.y - position.y) < 115.0:
			alvo.levar_dano(20 if fase == 2 else 15)
		if timer_estado <= 0.0:
			estado = "combate"
			timer_rasante = 3.8 if fase == 1 else 2.5

	elif estado == "carregando":
		timer_estado -= delta
		# Sobe levemente para preparar a rajada de raios
		velocity = Vector2(sin(tempo * 4.0) * 60.0, -40.0 if position.y > 260.0 else 0.0)
		move_and_slide()
		esp_alvo_rot = -1.55 + sin(tempo * 36.0) * 0.08
		cor_tint = Color(1.75, 0.45, 0.68)
		if timer_estado <= 0.0:
			timer_rajada -= delta
			if rajadas_restantes > 0 and timer_rajada <= 0.0:
				_disparar_raio()
				esp_rot = -0.35  # tranco visual a cada raio disparado!
				rajadas_restantes -= 1
				timer_rajada = 0.19 if fase == 1 else 0.13
			if rajadas_restantes <= 0:
				estado = "combate"
				timer_ataque = 2.6 if fase == 1 else 1.8

	# Atualiza bater de asas, pluma, inclinacao do corpo, espada e raios na armadura
	_animar_rig(delta)
	_atualizar_rastros_e_raios(delta)
	queue_redraw()

func _atualizar_combate(delta: float) -> void:
	timer_troca_lado -= delta
	if timer_troca_lado <= 0.0:
		patrulha_lado = -patrulha_lado
		timer_troca_lado = randf_range(2.2, 3.6)

	if is_instance_valid(alvo):
		# Movimentacao ativa em oito / flanqueamento aereo
		var dist_h := (240.0 if fase == 1 else 190.0) * patrulha_lado
		var alvo_x := clampf(alvo.position.x + dist_h + sin(tempo * 1.9) * 90.0, 110.0, 1170.0)
		var alvo_y := clampf(alvo.position.y - 115.0 + sin(tempo * 3.1) * 85.0, 110.0, 500.0)
		var dest := Vector2(alvo_x, alvo_y)
		var vel_m := 230.0 if fase == 1 else 310.0
		velocity = velocity.lerp((dest - position).limit_length(1.0) * vel_m, delta * 3.8)
		move_and_slide()
		if fase == 2:
			_spawn_rastro(delta, 0.11)

		if absf(alvo.position.x - position.x) < 62.0 and absf(alvo.position.y - position.y) < 110.0:
			alvo.levar_dano(16 if fase == 2 else 12)

	esp_alvo_rot = -0.18 + sin(tempo * 3.6) * 0.14
	cor_tint = Color(1.18, 0.88, 0.96) if fase == 2 else Color.WHITE

	timer_ataque -= delta
	timer_rasante -= delta
	timer_pilar -= delta

	if timer_rasante <= 0.0 and is_instance_valid(alvo):
		direcao_rasante = (alvo.position + Vector2(0, -45) - position).normalized()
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
	# Frequencia e amplitude das asas variam com o estado!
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
	# Perspectiva ao bater asas (estreita levemente no pico da batida)
	var squash_x := 0.86 + 0.14 * absf(cos(fase_asa))

	if estado == "renascendo":
		sp_asa_esq.rotation = -0.45 - absf(s) * 0.18
		sp_asa_dir.rotation = 0.45 + absf(s) * 0.18
		sp_asa_esq.scale = Vector2(1.06, 1.06)
		sp_asa_dir.scale = Vector2(1.06, 1.06)
	else:
		sp_asa_esq.rotation = -0.10 + flap
		sp_asa_dir.rotation = 0.10 - flap
		sp_asa_esq.scale = Vector2(squash_x, 0.96 + 0.08 * s)
		sp_asa_dir.scale = Vector2(squash_x, 0.96 + 0.08 * s)

	# Sustento fisico: quando as asas descem (s > 0), o corpo sobe!
	var lift := -s * 14.0
	rig.position.y = -136.0 + lift

	# Inclinacao do corpo na direcao do voo
	var incl := clampf(velocity.x * 0.00065, -0.28, 0.28)
	if estado == "rasante":
		incl = clampf(direcao_rasante.x * 0.42, -0.42, 0.42)
	rig.rotation = lerpf(rig.rotation, incl, delta * 8.0)

	# Pluma vermelha balancando contra o vento
	var vento := clampf(-velocity.x * 0.0008, -0.35, 0.35)
	sp_pluma.rotation = vento + sin(tempo * 5.2 + 0.8) * 0.16
	sp_pluma.scale.x = 0.96 + sin(tempo * 4.4) * 0.06

	# Espada eletrica balanca/ergue/golpeia suavemente
	esp_rot = lerpf(esp_rot, esp_alvo_rot, delta * 12.0)
	sp_espada.rotation = esp_rot

	# Flash branco ao tomar dano
	var c := Color(2.4, 2.4, 2.4) if timer_dano > 0.0 else cor_tint
	for sp in [sp_asa_esq, sp_asa_dir, sp_pluma, sp_corpo, sp_espada]:
		sp.modulate = c

func _spawn_rastro(delta: float, intervalo: float) -> void:
	timer_rastro -= delta
	if timer_rastro <= 0.0:
		timer_rastro = intervalo
		rastros.append({
			"pos": Vector2.ZERO,
			"mundo": position,
			"tempo": 0.0,
			"rot": rig.rotation,
			"sx": rig.scale.x,
		})

func _atualizar_rastros_e_raios(delta: float) -> void:
	var vivos_r: Array = []
	for r in rastros:
		r["tempo"] = float(r["tempo"]) + delta
		r["pos"] = r["mundo"] - position
		if float(r["tempo"]) < 0.28:
			vivos_r.append(r)
	rastros = vivos_r

	timer_aura -= delta
	var taxa := 0.055 if (estado in ["carregando", "rasante", "renascendo"] or fase == 2) else 0.14
	if timer_aura <= 0.0 and estado != "morto":
		timer_aura = taxa
		var pts := PackedVector2Array()
		var p0 := Vector2(randf_range(-70, 70), randf_range(-210, -30))
		var p1 := p0 + Vector2(randf_range(-60, 60), randf_range(-60, 60))
		for i in 5:
			var f := float(i) / 4.0
			var off := Vector2.ZERO if (i == 0 or i == 4) else Vector2(randf_range(-16, 16), randf_range(-16, 16))
			pts.append(p0.lerp(p1, f) + off)
		raios_aura.append({"pts": pts, "tempo": 0.0})

	var vivos_a: Array = []
	for a in raios_aura:
		a["tempo"] = float(a["tempo"]) + delta
		if float(a["tempo"]) < 0.12:
			vivos_a.append(a)
	raios_aura = vivos_a

func _disparar_raio() -> void:
	if not is_instance_valid(alvo):
		return
	var origem := position + Vector2(0, -110)
	var base_dir := (alvo.position + Vector2(0, -40) - origem).normalized()
	var n_tiros := 1 if fase == 1 else 2
	for k in n_tiros:
		var ang := 0.0 if n_tiros == 1 else (k - 0.5) * 0.22
		var r := Raio.new()
		r.tipo = "projetil"
		r.alvo_node = alvo
		r.direcao = base_dir.rotated(ang)
		r.velocidade = 490.0 if fase == 1 else 590.0
		r.dano = 12 if fase == 1 else 16
		r.position = origem
		get_parent().add_child(r)

func _invocar_pilares() -> void:
	var qtd := 1 if fase == 1 else 3
	for i in qtd:
		var p := Raio.new()
		p.tipo = "pilar"
		p.alvo_node = alvo
		var offset_x := 0.0 if i == 0 else randf_range(-240.0, 240.0)
		p.position = Vector2(clampf(alvo.position.x + offset_x, 80.0, 1200.0), 0.0)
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
			onda_raio = 1.8
			vida_alterada.emit(0, vida_max, vidas_restantes, fase)
		else:
			estado = "morto"
			collision_layer = 0
			remove_from_group("monstros")
			remove_from_group("boss")
			onda_raio = 1.2
			vida_alterada.emit(0, vida_max, 0, fase)
			morreu_definitivo.emit(tipo)
			var tw := create_tween()
			tw.tween_property(rig, "modulate:a", 0.0, 1.0)
			tw.parallel().tween_property(rig, "scale", Vector2(ESCALA_RIG * 1.4, ESCALA_RIG * 1.4), 1.0)
			tw.tween_callback(queue_free)

func _draw() -> void:
	# Rastros fantasma durante o rasante / Fase 2
	for r in rastros:
		var t: float = float(r["tempo"]) / 0.28
		var a := (1.0 - t) * 0.34
		draw_circle(r["pos"] + Vector2(0, -110), 62.0 * (1.0 - t * 0.4), Color(1.0, 0.16, 0.32, a))

	# Sombra suave abaixo do boss no chao/arena
	var dist_chao := clampf(620.0 - position.y, 0.0, 520.0)
	var sh_s := lerpf(1.0, 0.35, dist_chao / 520.0)
	draw_set_transform(Vector2(0, dist_chao), 0.0, Vector2(sh_s, 0.28 * sh_s))
	draw_circle(Vector2.ZERO, 65.0, Color(0.0, 0.0, 0.0, 0.38 * sh_s))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Raios vermelhos crepitando ao redor da armadura/espada
	for ra in raios_aura:
		var ta: float = 1.0 - float(ra["tempo"]) / 0.12
		draw_polyline(ra["pts"], Color(1.0, 0.18, 0.35, 0.72 * ta), 4.0)
		draw_polyline(ra["pts"], Color(1.0, 0.92, 0.96, 0.95 * ta), 1.8)

	if estado == "prepara_rasante":
		# Linha de aviso vermelha indicando direcao do rasante!
		draw_line(Vector2(0, -110), Vector2(0, -110) + direcao_rasante * 260.0, Color(1.0, 0.25, 0.40, 0.75), 4.0)
	elif estado == "carregando":
		var rc := 68.0 + sin(tempo * 28.0) * 14.0
		draw_circle(Vector2(0, -115), rc, Color(1.0, 0.15, 0.30, 0.24))
		draw_arc(Vector2(0, -115), rc + 10.0, 0, TAU, 28, Color(1.0, 0.45, 0.60, 0.85), 3.0)
	elif fase == 2 and estado != "morto":
		var r2 := 76.0 + sin(tempo * 16.0) * 8.0
		draw_arc(Vector2(0, -120), r2, tempo * 2.5, tempo * 2.5 + PI * 1.4, 24, Color(1.0, 0.22, 0.38, 0.55), 3.0)

	if onda_raio > 0.0:
		var p := clampf(1.0 - (onda_raio / 1.8), 0.0, 1.0)
		var rad := 40.0 + p * 340.0
		draw_arc(Vector2(0, -110), rad, 0, TAU, 36, Color(1.0, 0.25, 0.42, (1.0 - p) * 0.9), 10.0 * (1.0 - p * 0.6))
