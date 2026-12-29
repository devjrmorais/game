extends Node3D

# "tijolo" (quebra com ataque), "item" (cai e da poder de gelo), "tiro" (diamante que congela)
var tipo := "tijolo"
var direcao := 1.0
var chao_y := 0.2
var vel_y := 0.0
var vida := 1.1
var jogador: Node3D
var mesh := MeshInstance3D.new()

func _ready() -> void:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if tipo == "tijolo":
		add_to_group("blocos")
		var bx := BoxMesh.new()
		bx.size = Vector3(1.15, 1.15, 1.15)
		mesh.mesh = bx
		mat.albedo_texture = preload("res://assets/tijolo_gelo.png")
	else:
		var pr := PrismMesh.new()
		pr.size = Vector3(0.65, 0.72, 0.45)
		mesh.mesh = pr
		mat.albedo_color = Color("8fe8ff")
		mat.emission_enabled = true
		mat.emission = Color("4ad0ff")
	mesh.material_override = mat
	add_child(mesh)

func bater() -> void:
	var item = get_script().new()
	item.tipo = "item"
	item.jogador = jogador
	item.position = position
	item.vel_y = 6.2
	get_parent().add_child(item)
	remove_from_group("blocos")
	queue_free()

func _physics_process(delta: float) -> void:
	if tipo == "item":
		vel_y -= 18.0 * delta
		position.y = maxf(position.y + vel_y * delta, chao_y + 0.45)
		mesh.rotation.y += delta * 2.5
		if is_instance_valid(jogador) and position.distance_to(jogador.position + Vector3(0, 0.9, 0)) < 1.25:
			jogador.ganhar_gelo()
			queue_free()
	elif tipo == "tiro":
		position.x += direcao * 14.5 * delta
		mesh.rotation.z += delta * 8.0
		vida -= delta
		for m in get_tree().get_nodes_in_group("monstros"):
			var centro: Vector3 = m.position + Vector3(0, 1.0, 0)
			if not m.congelado and absf(centro.x - position.x) < 1.15 and absf(centro.y - position.y) < 1.55:
				m.congelar()
				queue_free()
				return
		if vida <= 0.0:
			queue_free()
