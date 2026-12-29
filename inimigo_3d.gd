extends CharacterBody3D

signal morreu(tipo: String)
signal vida_alterada(atual: int, maximo: int, vidas: int, fase: int)

const Projetil3D = preload("res://projetil_3d.gd")

var tipo := "vento"
var alvo: CharacterBody3D
var vida_max := 60
var vida := 60
var vidas_restantes := 2
var fase := 1
var tempo_ataque := 1.5
var tempo_dano := 0.0
var tempo := 0.0
var morto := false
var visuais: Node3D
var material_corpo: StandardMaterial3D
var cor_base := Color.WHITE

func _ready() -> void:
	add_to_group("inimigos_3d")
	collision_layer = 4
	collision_mask = 1
	if tipo == "terra":
		vida_max = 70
	elif tipo == "boss":
		add_to_group("boss_3d")
		vida_max = 240
	vidas_restantes = 2 if tipo == "boss" else 1
	vida = vida_max
	_criar_corpo()
	vida_alterada.emit(vida, vida_max, vidas_restantes, fase)

func _physics_process(delta: float) -> void:
	if morto:
		return
	tempo += delta
	tempo_ataque = maxf(0.0, tempo_ataque - delta)
	tempo_dano = maxf(0.0, tempo_dano - delta)
	if not is_instance_valid(alvo) or alvo.vida <= 0:
		velocity = Vector3.ZERO
		return

	var dx := alvo.global_position.x - global_position.x
	var dz := alvo.global_position.z - global_position.z
	var velocidade := 2.2 if tipo == "terra" else (2.6 if tipo == "vento" else 3.2 + float(fase))
	var distancia_objetivo := 1.5 if tipo == "terra" else (5.0 if tipo == "vento" else 4.0)
	velocity.x = 0.0
	if absf(dx) > distancia_objetivo:
		velocity.x = signf(dx) * velocidade
	velocity.z = clampf(dz, -1.5, 1.5) * 1.4

	if tipo == "vento" or tipo == "boss":
		var altura_alvo := 3.0 if tipo == "vento" else 3.6 + sin(tempo * 2.0) * 0.45
		global_position.y = move_toward(global_position.y, altura_alvo, delta * (2.0 if tipo == "vento" else 2.8))
		velocity.y = 0.0
	else:
		velocity.y -= 24.0 * delta

	if absf(dx) < (2.0 if tipo == "terra" else 11.0) and absf(dz) < 1.5 and tempo_ataque <= 0.0:
		_atacar()
	move_and_slide()
	visuais.position.y = sin(tempo * 4.0) * 0.08 if tipo != "terra" else 0.0
	material_corpo.albedo_color = Color(2.0, 2.0, 2.0) if tempo_dano > 0.0 else cor_base

func _criar_corpo() -> void:
	visuais = Node3D.new()
	visuais.name = "Visuals"
	add_child(visuais)
	var malha := CapsuleMesh.new()
	malha.radius = 0.42 if tipo != "boss" else 0.78
	malha.height = 1.65 if tipo != "boss" else 2.8
	var corpo := MeshInstance3D.new()
	corpo.mesh = malha
	corpo.position.y = malha.height * 0.5
	material_corpo = StandardMaterial3D.new()
	cor_base = Color("a13e66") if tipo == "boss" else (Color("55a8c6") if tipo == "vento" else Color("83a64a"))
	material_corpo.albedo_color = cor_base
	material_corpo.roughness = 0.75
	corpo.material_override = material_corpo
	visuais.add_child(corpo)

	var forma := CollisionShape3D.new()
	var colisao := CapsuleShape3D.new()
	colisao.radius = malha.radius
	colisao.height = malha.height
	forma.shape = colisao
	forma.position.y = malha.height * 0.5
	add_child(forma)

func _atacar() -> void:
	if tipo == "terra" and absf(alvo.global_position.x - global_position.x) < 2.0:
		alvo.levar_dano(18)
		tempo_ataque = 1.25
		return
	var dano := 18 if tipo == "boss" and fase == 2 else (14 if tipo == "boss" else 10)
	var projetil: Area3D = Projetil3D.new()
	projetil.alvo = alvo
	projetil.dano = dano
	projetil.velocidade = 8.0 if tipo == "boss" else 6.0
	projetil.cor = Color("ff365c") if tipo == "boss" else Color("6dc9ff")
	projetil.global_position = global_position + Vector3(0.0, 1.0, 0.0)
	get_tree().current_scene.add_child(projetil)
	tempo_ataque = 1.25 if tipo == "boss" else 2.0

func receber_dano(valor: int) -> void:
	if morto:
		return
	vida -= maxi(1, valor)
	tempo_dano = 0.12
	if tipo == "boss" and vida <= 0 and vidas_restantes > 1:
		vidas_restantes -= 1
		fase = 2
		vida_max = 300
		vida = vida_max
		tempo_ataque = 0.8
		vida_alterada.emit(vida, vida_max, vidas_restantes, fase)
		return
	vida = maxi(0, vida)
	vida_alterada.emit(vida, vida_max, vidas_restantes, fase)
	if vida > 0:
		return
	morto = true
	collision_layer = 0
	remove_from_group("inimigos_3d")
	morreu.emit(tipo)
	queue_free()
