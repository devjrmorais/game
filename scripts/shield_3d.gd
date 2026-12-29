extends Node3D

const TEX_ESCUDO: Texture2D = preload("res://assets/escudo_projetil.png")

var direcao := 1.0
var dono: Node3D
var dano := 22
var tempo := 0.0
var voltando := false
var atingidos := {}
var sp := Sprite3D.new()

func _ready() -> void:
	sp.texture = TEX_ESCUDO
	sp.pixel_size = 0.011
	sp.flip_h = direcao < 0.0
	add_child(sp)

func _physics_process(delta: float) -> void:
	tempo += delta
	sp.rotation.z += direcao * 10.0 * delta
	if tempo >= 0.45:
		voltando = true
	if not voltando:
		position.x += direcao * 12.5 * delta
	else:
		if not is_instance_valid(dono):
			queue_free()
			return
		var alvo := dono.position + Vector3(0, 1.0, 0)
		var dv := alvo - position
		if dv.length() < 0.7 or tempo > 2.0:
			queue_free()
			return
		position += dv.normalized() * 15.0 * delta

	for m in get_tree().get_nodes_in_group("monstros"):
		if atingidos.has(m.get_instance_id()) and not voltando:
			continue
		if m.position.distance_to(position) < 1.35:
			atingidos[m.get_instance_id()] = true
			m.levar_dano(9999 if (m.congelado and not m.is_in_group("boss")) else dano)
			if not voltando:
				voltando = true
	for b in get_tree().get_nodes_in_group("blocos"):
		if b.position.distance_to(position) < 1.1:
			b.bater()
			voltando = true
