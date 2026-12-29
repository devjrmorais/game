extends CharacterBody3D

signal morreu(tipo: String, dados_mob: Dictionary)

# vento = gargula voadora; terra = lagarto rastejante
var tipo := "vento"
var dados_mob: Dictionary = {}
var alvo: Node3D
var vida_max := 60
var vida := 60
var dano_mob := 14
var vel_mult := 1.0
var tempo := 0.0
var ocupado := 0.0
var congelado := false
var degelo := 0.0
var anim_nome := "mover"
var anim_t := 0.0
var anims_cfg := {}
var folha: Texture2D
var sprite := Sprite3D.new()
var forma := CollisionShape3D.new()
var cubo_gelo := MeshInstance3D.new()
var barra_bg := MeshInstance3D.new()
var barra_fg := MeshInstance3D.new()
var nome_lbl := Label3D.new()
var blob_shadow := MeshInstance3D.new()

func _ready() -> void:
	add_to_group("monstros")
	collision_layer = 8
	collision_mask = 1 if tipo == "terra" else 0
	axis_lock_linear_z = true

	if not dados_mob.is_empty():
		vida_max = maxi(1, int(dados_mob.get("hp", 60)))
		vida = vida_max
		dano_mob = maxi(1, int(dados_mob.get("atk", 14)))
		vel_mult = clampf(float(dados_mob.get("spd", 1.4)) / 1.4, 0.75, 1.5)
	else:
		dano_mob = 18 if tipo == "terra" else 10

	var bx := BoxShape3D.new()
	bx.size = Vector3(1.8, 1.0, 1.2) if tipo == "terra" else Vector3(1.5, 1.6, 1.2)
	forma.shape = bx
	forma.position = Vector3(0, bx.size.y * 0.5, 0)
	add_child(forma)

	if tipo == "terra":
		folha = preload("res://assets/lagarto.png")
		anims_cfg = {"parado": [0, 6, 6.0], "mover": [1, 8, 12.0], "atacar": [2, 3, 8.0], "dano": [3, 1, 4.0], "morrer": [4, 2, 4.0]}
	else:
		folha = preload("res://assets/gargula.png")
		anims_cfg = {"parado": [0, 5, 6.0], "mover": [1, 2, 5.0], "atacar": [2, 3, 8.0], "dano": [3, 1, 4.0], "morrer": [4, 3, 5.0]}

	sprite.texture = folha
	sprite.hframes = 8
	sprite.vframes = 5
	sprite.pixel_size = 0.0135
	sprite.shaded = false
	sprite.position = Vector3(0, 1.18 if tipo == "vento" else 0.96, 0)
	add_child(sprite)

	# Bloco de gelo translucido quando congelado (vira plataforma One-Way Layer 2!)
	var gm := BoxMesh.new()
	gm.size = bx.size + Vector3(0.2, 0.2, 0.2)
	cubo_gelo.mesh = gm
	cubo_gelo.position = forma.position
	var gmat := StandardMaterial3D.new()
	gmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gmat.albedo_color = Color(0.55, 0.88, 1.0, 0.42)
	cubo_gelo.material_override = gmat
	cubo_gelo.visible = false
	add_child(cubo_gelo)

	# Barrinha de vida 3D simples posicionada logo acima da cabeca do monstro
	var bm := QuadMesh.new()
	bm.size = Vector2(1.46, 0.16)
	barra_bg.mesh = bm
	barra_bg.position = Vector3(0, 2.05 if tipo == "vento" else 1.45, 0.05)
	var bmat := StandardMaterial3D.new()
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bmat.albedo_color = Color(0.10, 0.05, 0.08, 0.92)
	barra_bg.material_override = bmat
	add_child(barra_bg)

	var fm := QuadMesh.new()
	fm.size = Vector2(1.38, 0.10)
	barra_fg.mesh = fm
	barra_fg.position = barra_bg.position + Vector3(0, 0, 0.02)
	var fmat := StandardMaterial3D.new()
	fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fmat.albedo_color = Color("ff5d6c")
	barra_fg.material_override = fmat
	add_child(barra_fg)

	if not dados_mob.is_empty():
		nome_lbl.text = "Nv.%d %s [%s]" % [int(dados_mob.get("level", 1)), dados_mob.get("nome", ""), dados_mob.get("elemento", "")]
		nome_lbl.position = barra_bg.position + Vector3(0, 0.34, 0)
		nome_lbl.font_size = 24
		nome_lbl.modulate = Bestiario.cor_raridade(String(dados_mob.get("raridade", "Comum")))
		nome_lbl.outline_size = 6
		nome_lbl.outline_modulate = Color("120a14")
		nome_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		add_child(nome_lbl)

	# Blob shadow leve e suave (radial) sob o monstro
	var pm := PlaneMesh.new()
	pm.size = Vector2(1.8, 1.1)
	blob_shadow.mesh = pm
	blob_shadow.position = Vector3(0, 0.03, 0)
	var smat := StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.albedo_texture = preload("res://assets/sombra_blob.png")
	blob_shadow.material_override = smat
	add_child(blob_shadow)

func _physics_process(delta: float) -> void:
	if vida <= 0:
		return
	if congelado:
		degelo -= delta
		if degelo <= 0.0:
			_descongelar()
		return

	tempo += delta
	ocupado = maxf(0.0, ocupado - delta)
	sprite.modulate = sprite.modulate.lerp(Color.WHITE, delta * 8.0)

	if is_instance_valid(alvo):
		var dx := alvo.position.x - position.x
		var dir := signf(dx)
		if tipo == "terra":
			velocity.x = dir * 1.9 * vel_mult if (absf(dx) > 1.2 and ocupado <= 0.0) else 0.0
			velocity.y -= 26.0 * delta
		else:
			var mergulho := fmod(tempo, 4.0) > 2.4
			var dest := alvo.position + Vector3(-dir * 0.9, 0.6 if mergulho else 3.1, 0)
			velocity = (dest - position).limit_length(1.0) * (4.8 if mergulho else 2.8) * vel_mult
		if absf(dx) > 0.2:
			sprite.flip_h = (dx > 0.0) if tipo == "terra" else (dx < 0.0)
		move_and_slide()
		position.x = clampf(position.x, -12.5, 12.5)

		if absf(dx) < 1.6 and absf(alvo.position.y - position.y) < 1.2:
			if ocupado <= 0.0:
				ocupado = 0.95
				anim_nome = "atacar"
				anim_t = 0.0
				alvo.levar_dano(dano_mob)

	if ocupado <= 0.0:
		anim_nome = "mover" if (tipo == "vento" or absf(velocity.x) > 0.05) else "parado"

	# Atualiza quadro da sprite sheet
	var cfg: Array = anims_cfg[anim_nome]
	anim_t += delta * float(cfg[2])
	var frame_col := int(anim_t) % int(cfg[1])
	sprite.frame = int(cfg[0]) * 8 + frame_col

func congelar() -> void:
	if vida <= 0:
		return
	congelado = true
	degelo = 8.0
	velocity = Vector3.ZERO
	collision_layer = 2 | 8  # entra na Layer 2 (One-Way) para o jogador poder subir nele!
	cubo_gelo.visible = true
	sprite.modulate = Color(0.55, 0.85, 1.5)

func _descongelar() -> void:
	congelado = false
	collision_layer = 8
	cubo_gelo.visible = false
	sprite.modulate = Color.WHITE

func levar_dano(valor: int) -> void:
	if vida <= 0:
		return
	if congelado:
		_descongelar()
	vida = maxi(0, vida - valor)
	var ratio := float(vida) / float(vida_max)
	barra_fg.scale.x = maxf(0.01, ratio)
	sprite.modulate = Color(2.4, 2.4, 2.4)
	ocupado = 0.22
	anim_nome = "dano"
	anim_t = 0.0
	if vida <= 0:
		collision_layer = 0
		remove_from_group("monstros")
		barra_bg.visible = false
		barra_fg.visible = false
		nome_lbl.visible = false
		morreu.emit(tipo, dados_mob)
		var tw := create_tween()
		tw.tween_property(sprite, "modulate:a", 0.0, 0.6)
		tw.tween_callback(queue_free)
