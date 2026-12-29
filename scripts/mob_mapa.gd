extends Node3D

const TEX_SOMBRA: Texture2D = preload("res://assets/sombra_blob.png")

var nome := "Monstro"
var tipo := "morcego"  # morcego, zumbi, gargula, lagarto
var nivel := 1
var casa := Vector3.ZERO
var destino := Vector3.ZERO
var raio_patrulha := 6.5
var vel := 3.0
var voador := false
var altura_voo := 1.6
var pausa_t := 0.0
var anim_t := 0.0
var fps := 8.0
var hframes := 4
var vframes := 1
var row_anim := 0
var cols_anim := 4
var altura_fn: Callable
var sprite := Sprite3D.new()
var label := Label3D.new()
var sombra := MeshInstance3D.new()

func _ready() -> void:
	position = casa
	_escolher_destino()

	sprite.hframes = hframes
	sprite.vframes = vframes
	sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sprite.shaded = false
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	add_child(sprite)

	# Sombra radial suave (sem quadrado!)
	var pm := PlaneMesh.new()
	pm.size = Vector2(1.9, 1.3)
	sombra.mesh = pm
	var smat := StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.albedo_texture = TEX_SOMBRA
	smat.no_depth_test = false
	sombra.material_override = smat
	add_child(sombra)

	var pct := Inventario.chance_drop_carta_pct(nivel)
	label.text = "Nv.%d  %s\nCarta: %.2f%%  •  [F] Batalha" % [nivel, nome, pct]
	label.position = Vector3(0, 2.95 if voador else 2.55, 0)
	label.font_size = 34
	label.modulate = Color("fff0f3")
	label.outline_size = 9
	label.outline_modulate = Color("120a14")
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(label)

func _escolher_destino() -> void:
	var ang := randf() * TAU
	var dist := randf_range(2.0, raio_patrulha)
	destino = casa + Vector3(cos(ang) * dist, 0.0, sin(ang) * dist)
	destino.x = clampf(destino.x, -48.0, 48.0)
	destino.z = clampf(destino.z, -48.0, 48.0)
	if not voador and absf(destino.x - 24.0) < 6.0:
		destino.x = casa.x

func _process(delta: float) -> void:
	if pausa_t > 0.0:
		pausa_t -= delta
	else:
		var dv := destino - position
		dv.y = 0.0
		if dv.length() < 0.6:
			pausa_t = randf_range(0.6, 1.8)
			_escolher_destino()
		else:
			var dir := dv.normalized()
			position.x += dir.x * vel * delta
			position.z += dir.z * vel * delta
			if absf(dir.x) > 0.05 and tipo != "morcego":
				sprite.flip_h = (dir.x > 0.0) if tipo == "lagarto" else (dir.x < 0.0)

	var chao_y := float(altura_fn.call(position.x, position.z)) if altura_fn.is_valid() else 0.0
	position.y = chao_y
	if voador:
		sprite.position.y = altura_voo + sin(Time.get_ticks_msec() * 0.005 + casa.x) * 0.35
	else:
		sprite.position.y = 1.05
	sombra.position.y = 0.04

	anim_t += delta * fps
	sprite.frame = row_anim * hframes + (int(anim_t) % maxi(1, cols_anim))
