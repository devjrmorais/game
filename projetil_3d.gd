extends Area3D

var alvo: CharacterBody3D
var dano := 10
var velocidade := 6.0
var cor := Color("6dc9ff")
var vida_restante := 4.0
var direcao := Vector3.ZERO

func _ready() -> void:
	collision_layer = 0
	collision_mask = 1
	monitoring = true
	var forma := CollisionShape3D.new()
	var esfera := SphereShape3D.new()
	esfera.radius = 0.28
	forma.shape = esfera
	add_child(forma)
	var malha := MeshInstance3D.new()
	var esfera_visual := SphereMesh.new()
	esfera_visual.radius = 0.22
	esfera_visual.height = 0.44
	malha.mesh = esfera_visual
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = cor
	malha.material_override = material
	add_child(malha)
	if is_instance_valid(alvo):
		direcao = (alvo.global_position + Vector3(0.0, 0.8, 0.0) - global_position).normalized()
	body_entered.connect(_ao_atingir)

func _physics_process(delta: float) -> void:
	vida_restante -= delta
	global_position += direcao * velocidade * delta
	if vida_restante <= 0.0:
		queue_free()

func _ao_atingir(corpo: Node3D) -> void:
	if corpo == alvo:
		alvo.levar_dano(dano)
		queue_free()
