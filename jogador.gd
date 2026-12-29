extends CharacterBody2D

const Gelo = preload("res://gelo.gd")
const Escudo = preload("res://escudo.gd")
signal pegou_gelo
var tem_gelo := false

const PULO := -620.0
const PULO_DUPLO := -585.0
const GRAVIDADE := 1500.0
const MAX_PULOS := 2

var personagem_id := "tigre"
var vel_base := 320.0
var dano_ataque := 20
var defesa := 0
var alcance_ataque := 120.0
var tempo_guardar := 10.0
var cor_tema := Color("ff7a2f")
var vida_max := 100
var vida := 100
var direcao := 1
var travado := 0.0
var invencivel := 0.0
var avanco := 0.0
var recarga := 0.0
var recarga_escudo := 0.0
var ocioso := 0.0
var pulos_restantes := MAX_PULOS
var espaco_antes := false
var efeitos_pulo: Array = []
var sprite := AnimatedSprite2D.new()
var barra := ProgressBar.new()

func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	personagem_id = EstadoJogo.personagem_id
	var dados: Dictionary = EstadoJogo.dados_atual()
	var bonus: Dictionary = Inventario.bonus_totais()
	vida_max = int(dados["vida"]) + int(bonus["hp"])
	vida = vida_max
	vel_base = float(dados["vel"]) * (1.0 + float(bonus["vel"]))
	dano_ataque = int(dados["dano"]) + int(bonus["atk"])
	defesa = int(bonus["def"])
	alcance_ataque = float(dados.get("alcance", 120.0))
	tempo_guardar = float(dados.get("tempo_guardar", 10.0))
	cor_tema = dados["cor"]

	var forma := CollisionShape2D.new()
	var caixa := RectangleShape2D.new()
	caixa.size = Vector2(36, 80)
	forma.shape = caixa
	forma.position.y = -40
	add_child(forma)

	var folha: Texture2D = load(String(dados["folha"]))
	var quadros := SpriteFrames.new()
	var anims: Array = dados["anims"]
	for linha in anims.size():
		var a: Array = anims[linha]
		quadros.add_animation(a[0])
		quadros.set_animation_speed(a[0], a[2])
		quadros.set_animation_loop(a[0], a[3])
		for i in int(a[1]):
			var recorte := AtlasTexture.new()
			recorte.atlas = folha
			recorte.region = Rect2(i * 320, linha * 256, 320, 256)
			quadros.add_frame(a[0], recorte)
	sprite.sprite_frames = quadros
	sprite.scale = Vector2.ONE
	sprite.position.y = -108
	add_child(sprite)
	sprite.play("parado")

	barra.show_percentage = false
	barra.max_value = vida_max
	barra.position = Vector2(-34, -172)
	barra.size = Vector2(68, 9)
	barra.value = vida
	var bg_sb := StyleBoxFlat.new()
	bg_sb.bg_color = Color(0.08, 0.06, 0.1, 0.85)
	bg_sb.set_corner_radius_all(3)
	var fill_sb := StyleBoxFlat.new()
	fill_sb.bg_color = dados["cor"]
	fill_sb.set_corner_radius_all(3)
	barra.add_theme_stylebox_override("background", bg_sb)
	barra.add_theme_stylebox_override("fill", fill_sb)
	add_child(barra)

func _physics_process(delta: float) -> void:
	travado -= delta
	invencivel -= delta
	recarga_escudo -= delta
	velocity.y += GRAVIDADE * delta
	var eixo := 0.0
	var espaco_agora := Input.is_physical_key_pressed(KEY_SPACE)
	var apertou_espaco := espaco_agora and not espaco_antes
	espaco_antes = espaco_agora
	if is_on_floor():
		pulos_restantes = MAX_PULOS
	elif pulos_restantes == MAX_PULOS:
		# ao cair de uma plataforma sem pular, resta 1 pulo aereo
		pulos_restantes = MAX_PULOS - 1
	if vida > 0:
		if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
			eixo -= 1.0
		if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
			eixo += 1.0
		if apertou_espaco and pulos_restantes > 0:
			var eh_duplo := not is_on_floor()
			velocity.y = PULO_DUPLO if eh_duplo else PULO
			pulos_restantes -= 1
			if eh_duplo:
				efeitos_pulo.append({"pos": Vector2.ZERO, "tempo": 0.0})
				sprite.play("pular")
				if sprite.sprite_frames.get_frame_count(&"pular") >= 3:
					sprite.frame = 2
		if Input.is_physical_key_pressed(KEY_J) and travado <= 0.0:
			_atacar()
		if personagem_id == "dragao" and Input.is_physical_key_pressed(KEY_K) and travado <= 0.0 and recarga_escudo <= 0.0:
			_arremessar_escudo()
	velocity.x = eixo * vel_base
	recarga -= delta
	avanco -= delta
	if vida > 0 and Input.is_physical_key_pressed(KEY_SHIFT) and recarga <= 0.0:
		recarga = 0.9
		avanco = 0.35
		travado = 0.35
		invencivel = maxf(invencivel, 0.35)
		sprite.play("investida")
	if avanco > 0.0:
		velocity.x = direcao * 700.0
	if eixo != 0.0 and avanco <= 0.0:
		direcao = int(eixo)
		sprite.flip_h = direcao < 0
	move_and_slide()
	if eixo != 0.0 or travado > 0.0 or not is_on_floor():
		ocioso = 0.0
	else:
		ocioso += delta
	if vida > 0 and travado <= 0.0:
		if not is_on_floor():
			sprite.play("pular")
		else:
			if eixo != 0.0:
				sprite.play("correr")
			else:
				var tem_guardar := sprite.sprite_frames.has_animation(&"guardar")
				if not tem_guardar or ocioso <= tempo_guardar:
					sprite.play("parado")
				elif sprite.animation != &"guardar" and sprite.animation != &"guardado":
					sprite.play("guardar")
				elif sprite.animation == &"guardar" and not sprite.is_playing():
					sprite.play("guardado")
	if not efeitos_pulo.is_empty():
		var vivos_ef: Array = []
		for ef in efeitos_pulo:
			ef["tempo"] = float(ef["tempo"]) + delta
			ef["pos"] += velocity * -delta
			if float(ef["tempo"]) < 0.30:
				vivos_ef.append(ef)
		efeitos_pulo = vivos_ef
		queue_redraw()

func _draw() -> void:
	for ef in efeitos_pulo:
		var t: float = float(ef["tempo"]) / 0.30
		var r_x := 16.0 + t * 38.0
		var r_y := 5.0 + t * 10.0
		var alfa := (1.0 - t) * 0.85
		var c := Color(cor_tema.r, cor_tema.g, cor_tema.b, alfa)
		var pts := PackedVector2Array()
		for i in 21:
			var ang := i * TAU / 20.0
			pts.append(ef["pos"] + Vector2(cos(ang) * r_x, sin(ang) * r_y))
		draw_polyline(pts, c, 3.5 * (1.0 - t * 0.5))

func _atacar() -> void:
	travado = 0.42 if personagem_id in ["dragao", "lived"] else 0.35
	sprite.play("atacar")
	for m in get_tree().get_nodes_in_group("monstros"):
		var d: Vector2 = m.position - position
		var eh_boss: bool = m.is_in_group("boss")
		var ok_y: bool = (d.y > -200.0 and d.y < 140.0) if eh_boss else (absf(d.y) < 75.0)
		var alcance_m: float = alcance_ataque + (35.0 if eh_boss else 0.0)
		if d.x * direcao > -20 and absf(d.x) < alcance_m and ok_y:
			m.levar_dano(9999 if (m.congelado and not eh_boss) else dano_ataque)
	for b in get_tree().get_nodes_in_group("blocos"):
		var d: Vector2 = b.position - position
		if d.x * direcao > -30 and absf(d.x) < alcance_ataque and d.y > -175 and d.y < 10:
			b.bater()
	if tem_gelo:
		var tiro := Gelo.new()
		tiro.tipo = "tiro"
		tiro.direcao = direcao
		tiro.position = position + Vector2(direcao * 45, -45)
		get_parent().add_child(tiro)

func _arremessar_escudo() -> void:
	recarga_escudo = 1.6
	travado = 0.36
	sprite.play("escudo")
	var esc := Escudo.new()
	esc.direcao = direcao
	esc.dono = self
	esc.position = position + Vector2(direcao * 48, -50)
	get_parent().add_child(esc)

func ganhar_gelo() -> void:
	tem_gelo = true
	pegou_gelo.emit()

func levar_dano(valor: int) -> void:
	if invencivel > 0.0 or vida <= 0:
		return
	vida -= maxi(1, valor - defesa)
	barra.value = vida
	invencivel = 1.0
	travado = 0.3
	sprite.play("dano")
	if vida <= 0:
		rotation = -PI / 2
