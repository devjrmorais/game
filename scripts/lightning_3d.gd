extends Node3D

# "projetil" (raio do boss ao jogador), "pilar" (raio vertical do ceu), "aliado" (carta do jogador)
var tipo := "projetil"
var alvo_node: Node3D
var direcao := Vector3.LEFT
var velocidade := 12.0
var dano := 14
var tempo := 0.0
var aviso_dur := 0.72
var ativo_dur := 0.34
var vida_max := 2.4
var ja_acertou := false
var beam := MeshInstance3D.new()
var mat := StandardMaterial3D.new()

func _ready() -> void:
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if tipo == "projetil":
		var sp := SphereMesh.new()
		sp.radius = 0.28
		sp.height = 0.56
		beam.mesh = sp
		beam.scale = Vector3(2.2, 0.75, 0.75)
		mat.albedo_color = Color(1.0, 0.25, 0.42, 0.95)
	elif tipo == "aliado":
		var cy := CylinderMesh.new()
		cy.top_radius = 0.36
		cy.bottom_radius = 0.55
		cy.height = 12.0
		beam.mesh = cy
		beam.position = Vector3(0, 6.0, 0)
		mat.albedo_color = Color(1.0, 0.85, 0.35, 0.90)
	else:
		var cy := CylinderMesh.new()
		cy.top_radius = 0.22
		cy.bottom_radius = 0.22
		cy.height = 14.0
		beam.mesh = cy
		beam.position = Vector3(0, 7.0, 0)
		mat.albedo_color = Color(1.0, 0.22, 0.38, 0.35)
	beam.material_override = mat
	add_child(beam)

func _physics_process(delta: float) -> void:
	tempo += delta
	if tipo == "projetil":
		position += direcao * velocidade * delta
		beam.rotation.z = atan2(direcao.y, direcao.x)
		beam.scale.y = 0.6 + randf() * 0.45
		if is_instance_valid(alvo_node) and not ja_acertou:
			if position.distance_to(alvo_node.position + Vector3(0, 0.9, 0)) < 0.85:
				ja_acertou = true
				alvo_node.levar_dano(dano)
				queue_free()
				return
		if tempo >= vida_max or absf(position.x) > 16.0 or position.y < -2.0 or position.y > 14.0:
			queue_free()
	elif tipo == "aliado":
		mat.albedo_color.a = clampf(1.0 - tempo / 0.38, 0.0, 1.0)
		if tempo >= 0.38:
			queue_free()
	else:
		if tempo < aviso_dur:
			var p := tempo / aviso_dur
			beam.scale = Vector3(0.4 + p * 0.4, 1.0, 0.4 + p * 0.4)
			mat.albedo_color = Color(1.0, 0.22, 0.38, 0.25 + 0.5 * p)
		elif tempo < aviso_dur + ativo_dur:
			beam.scale = Vector3(2.1 + randf() * 0.5, 1.0, 2.1 + randf() * 0.5)
			mat.albedo_color = Color(1.0, 0.85, 0.92, 0.95)
			if is_instance_valid(alvo_node) and not ja_acertou:
				if absf(alvo_node.position.x - position.x) < 0.85 and alvo_node.position.y < 10.0:
					ja_acertou = true
					alvo_node.levar_dano(dano)
		else:
			queue_free()
