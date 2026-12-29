extends Node3D

const InventarioUI = preload("res://scripts/inventario_ui.gd")
const BestiarioUI = preload("res://scripts/bestiario_ui.gd")
const MobMapa = preload("res://scripts/mob_mapa.gd")
const SHADER_AGUA := preload("res://shaders/agua_estilizada.gdshader")
const SHADER_TERRENO := preload("res://shaders/terreno_splat.gdshader")
const TEX_GRAMA: Texture2D = preload("res://assets/tex_grama.png")
const TEX_PEDRA: Texture2D = preload("res://assets/tex_pedra.png")
const TEX_TERRA: Texture2D = preload("res://assets/tex_terra.png")
const TEX_SOMBRA: Texture2D = preload("res://assets/sombra_blob.png")
const TEX_TUFO: Texture2D = preload("res://assets/tufo_grama.png")
const TEX_REI_IDLE: Texture2D = preload("res://assets/rei_saga_idle.png")
const TEX_RAINHA_IDLE: Texture2D = preload("res://assets/rainha_krishina_idle.png")
const TEX_TAMANDUA_IDLE: Texture2D = preload("res://assets/tamandua_idle.png")
const TEX_NPCS := {
	"cap_weslley": preload("res://assets/npc_weslley.png"),
	"sacerdotisa_lyra": preload("res://assets/npc_lyra.png"),
	"arquivista_magnus": preload("res://assets/npc_magnus.png"),
	"guarda_estanislau": preload("res://assets/npc_estanislau.png"),
	"jardineira_flora": preload("res://assets/npc_flora.png"),
}
const PIXEL_SIZE := 0.0135

# Terreno esculpido 120m x 120m com montanhas e texture splatting real
const TAM_MAPA := 120.0
const HALF_MAPA := 54.0
const SUBDIV := 64

var nav_region: NavigationRegion3D
var jogador: CharacterBody3D
var nav_agent: NavigationAgent3D
var heroi_sprite: Sprite3D
var tex_frente: Texture2D
var tex_costas: Texture2D
var mostrando_costas := false
var camera_rig: Node3D
var spring_arm: SpringArm3D
var camera: Camera3D
var marker_clique: MeshInstance3D

var anim_t := 0.0
var anim_nome := "parado"
var anim_mapa := {}
var sheet_cols := 14
var sheet_rows := 8
var usando_caminho := false
var mob_em_alcance: Dictionary = {}
var grupos_mobs: Array = []
var portais: Array = []
var zoom_alvo := 16.0
var modo_mobile := false

# HUD do mapa aberto
var ui_layer := CanvasLayer.new()
var prompt_batalha := PanelContainer.new()
var prompt_lbl := Label.new()
var btn_entrar_batalha := Button.new()
var modal_inv: InventarioUI
var modal_bestiario: BestiarioUI
var dialogo_box := PanelContainer.new()
var dialogo_nome_lbl := Label.new()
var dialogo_txt_lbl := Label.new()
var quest_lbl := Label.new()
var npc_em_alcance: Dictionary = {}
var npcs_lista: Array = []
var pas_moinho: Node3D
var info_lbl := Label.new()
var titulo_lbl := Label.new()
var submapa_lbl := Label.new()
var mobs_container := Node3D.new()
var npc_animacoes: Array[Dictionary] = []
var npc_anim_t := 0.0
var portal_prox_lbl: Label3D
var portal_ant_lbl: Label3D
var portal_cooldown := 0.0
var env_res: Environment
var sol_luz: DirectionalLight3D
var submapa_idx := 0
var controls_mobile := Control.new()
var joy_ativo := false
var joy_centro := Vector2(180, 880)
var joy_knob := Vector2(180, 880)
var joy_vis := Control.new()
var mobile_eixo := Vector2.ZERO

func _ready() -> void:
	modo_mobile = OS.has_feature("mobile")
	_configurar_atmosfera_e_sol()
	_construir_terreno_e_navegacao()
	_construir_rio()
	_construir_vila_e_props()
	_construir_fonte_central()
	_construir_castelo_aurora()
	_construir_moinho_e_trigo()
	_construir_npcs()
	_construir_multimesh_natureza()
	_construir_jogador()
	_construir_camera_rig()
	_construir_grupos_de_mobs()
	_construir_portal_arena()
	_construir_portais_submapas()
	_construir_ui()
	_sincronizar_submapa_inicial()

func _configurar_atmosfera_e_sol() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var mat_sky := ProceduralSkyMaterial.new()
	mat_sky.sky_top_color = Color("4f94e0")
	mat_sky.sky_horizon_color = Color("d8d6c8")
	mat_sky.ground_horizon_color = Color("b6b898")
	mat_sky.ground_bottom_color = Color("3b5e2c")
	sky.sky_material = mat_sky
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("d6dde8")
	e.ambient_light_energy = 0.55
	# Neblina atmosferica suave para esconder o fim do mapa sem estourar o branco
	e.fog_enabled = true
	e.fog_light_color = Color("c9d3dc")
	e.fog_density = 0.0055
	env_res = e
	env.environment = e
	add_child(env)

	# 1 DirectionalLight3D equilibrada (zero estouro amarelo/branco no chao!)
	var sol := DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-48.0, -32.0, 0.0)
	sol.light_color = Color("fff2dc")
	sol.light_energy = 0.85
	sol.shadow_enabled = not OS.has_feature("mobile")
	sol.directional_shadow_max_distance = 30.0
	sol_luz = sol
	add_child(sol)

func altura_terreno(x: float, z: float) -> float:
	# 1. Praca central, estradas e Castelo de Aurora ficam planos para construcoes e navegacao limpa
	if absf(x) < 18.5 and z < -25.0:
		return 0.0
	var d_praca := maxf(absf(x), absf(z))
	var mask_praca := smoothstep(13.0, 22.0, d_praca)
	var d_est := minf(absf(x), absf(z))
	var mask_est := smoothstep(3.6, 8.0, d_est)

	# 2. Colinas suaves nos campos abertos
	var colina := (sin(x * 0.09) * cos(z * 0.09) * 1.45 + sin(x * 0.17 + z * 0.11) * 0.55) * mask_praca * mask_est

	# 3. Cadeia de montanhas esculpidas nas bordas do mapa
	var borda := maxf(absf(x), absf(z))
	var montanha := pow(clampf((borda - 40.0) / 20.0, 0.0, 1.0), 1.8) * 13.5
	montanha *= (0.75 + 0.25 * sin(x * 0.15 - z * 0.12))

	# 4. Leito cavado suavemente sob o rio (x = 24.0)
	var d_rio := absf(x - 24.0)
	var rio := -(1.0 - smoothstep(2.5, 6.2, d_rio)) * 1.15
	# Mantem nivel da ponte plana em z ~ 0
	rio *= smoothstep(3.2, 6.5, absf(z))

	return colina + montanha + rio

func _construir_terreno_e_navegacao() -> void:
	nav_region = NavigationRegion3D.new()
	nav_region.name = "NavigationRegion3D"
	add_child(nav_region)

	# Malha esculpida 64x64 com heightmap + shader de Texture Splatting
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var passo := TAM_MAPA / float(SUBDIV)
	var meia := TAM_MAPA * 0.5

	for gz in SUBDIV:
		for gx in SUBDIV:
			var x0 := -meia + gx * passo
			var z0 := -meia + gz * passo
			var x1 := x0 + passo
			var z1 := z0 + passo
			var p00 := Vector3(x0, altura_terreno(x0, z0), z0)
			var p10 := Vector3(x1, altura_terreno(x1, z0), z0)
			var p01 := Vector3(x0, altura_terreno(x0, z1), z1)
			var p11 := Vector3(x1, altura_terreno(x1, z1), z1)
			st.add_vertex(p00)
			st.add_vertex(p10)
			st.add_vertex(p11)
			st.add_vertex(p00)
			st.add_vertex(p11)
			st.add_vertex(p01)
	st.generate_normals()
	var arr_mesh := st.commit()

	var chao := StaticBody3D.new()
	chao.name = "Terreno"
	chao.collision_layer = 1
	var col := CollisionShape3D.new()
	col.shape = arr_mesh.create_trimesh_shape()
	chao.add_child(col)

	var mi := MeshInstance3D.new()
	mi.mesh = arr_mesh
	var mat_splat := ShaderMaterial.new()
	mat_splat.shader = SHADER_TERRENO
	mat_splat.set_shader_parameter("tex_grama", TEX_GRAMA)
	mat_splat.set_shader_parameter("tex_pedra", TEX_PEDRA)
	mat_splat.set_shader_parameter("tex_terra", TEX_TERRA)
	mi.material_override = mat_splat
	chao.add_child(mi)
	nav_region.add_child(chao)

	# NavigationMesh plana de apoio para Click-to-Move / Auto-Path
	var nav_mesh := NavigationMesh.new()
	nav_mesh.vertices = PackedVector3Array([
		Vector3(-HALF_MAPA, 0.1, -HALF_MAPA),
		Vector3(HALF_MAPA, 0.1, -HALF_MAPA),
		Vector3(HALF_MAPA, 0.1, HALF_MAPA),
		Vector3(-HALF_MAPA, 0.1, HALF_MAPA),
	])
	nav_mesh.add_polygon(PackedInt32Array([0, 1, 2, 3]))
	nav_region.navigation_mesh = nav_mesh

func _criar_piso_decorativo(pos: Vector3, tam: Vector2, cor: Color) -> void:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = tam
	mi.mesh = pm
	mi.position = pos
	var mat := StandardMaterial3D.new()
	mat.albedo_color = cor
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	mi.material_override = mat
	add_child(mi)

func _construir_rio() -> void:
	var rio := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(9.0, 120.0)
	pm.subdivide_width = 8
	pm.subdivide_depth = 20
	rio.mesh = pm
	rio.position = Vector3(24.0, -0.22, 0.0)
	var smat := ShaderMaterial.new()
	smat.shader = SHADER_AGUA
	rio.material_override = smat
	add_child(rio)

	# Ponte de madeira sobre o rio
	var ponte := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(11.5, 0.35, 6.8)
	ponte.mesh = bm
	ponte.position = Vector3(24.0, 0.16, 0.0)
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color("8c5d37")
	pmat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	ponte.material_override = pmat
	add_child(ponte)

func _construir_fonte_central() -> void:
	# Fonte Central de pedra em 3 niveis com agua turquesa (estilo referencia Prontera/Vila de Lunaris)
	var fonte := Node3D.new()
	fonte.name = "FonteCentral"
	fonte.position = Vector3(0.0, 0.0, 0.0)
	var mat_p := StandardMaterial3D.new()
	mat_p.albedo_texture = TEX_PEDRA
	mat_p.roughness = 1.0
	var mat_ag := ShaderMaterial.new()
	mat_ag.shader = SHADER_AGUA

	for spec in [[3.4, 0.65, 0.32], [2.0, 0.55, 1.15], [0.95, 0.45, 1.95]]:
		var bacia := MeshInstance3D.new()
		var cy := CylinderMesh.new()
		cy.top_radius = spec[0]
		cy.bottom_radius = spec[0] * 0.92
		cy.height = spec[1]
		bacia.mesh = cy
		bacia.position = Vector3(0, spec[2], 0)
		bacia.material_override = mat_p
		fonte.add_child(bacia)

		var agua := MeshInstance3D.new()
		var am := CylinderMesh.new()
		am.top_radius = spec[0] * 0.84
		am.bottom_radius = spec[0] * 0.84
		am.height = 0.08
		agua.mesh = am
		agua.position = Vector3(0, spec[2] + spec[1] * 0.48, 0)
		agua.material_override = mat_ag
		fonte.add_child(agua)

	var coluna := MeshInstance3D.new()
	var cc := CylinderMesh.new()
	cc.top_radius = 0.36
	cc.bottom_radius = 0.50
	cc.height = 2.6
	coluna.mesh = cc
	coluna.position = Vector3(0, 1.3, 0)
	coluna.material_override = mat_p
	fonte.add_child(coluna)

	# Cristal brilhante de Ether no topo da fonte
	var crist := MeshInstance3D.new()
	var cr := PrismMesh.new()
	cr.size = Vector3(0.6, 0.95, 0.6)
	crist.mesh = cr
	crist.position = Vector3(0, 2.95, 0)
	var cmat := StandardMaterial3D.new()
	cmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cmat.albedo_color = Color("7ce8ff")
	crist.material_override = cmat
	fonte.add_child(crist)

	var col_f := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var csh := CylinderShape3D.new()
	csh.radius = 3.2
	csh.height = 2.0
	cs.shape = csh
	cs.position = Vector3(0, 1.0, 0)
	col_f.add_child(cs)
	fonte.add_child(col_f)
	add_child(fonte)

func _add_col_box(pai: Node3D, pos: Vector3, tam: Vector3) -> void:
	var sb := StaticBody3D.new()
	sb.collision_layer = 1
	sb.collision_mask = 0
	sb.position = pos
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = tam
	cs.shape = bx
	sb.add_child(cs)
	pai.add_child(sb)

func _add_col_cyl(pai: Node3D, pos: Vector3, raio: float, alt: float) -> void:
	var sb := StaticBody3D.new()
	sb.collision_layer = 1
	sb.collision_mask = 0
	sb.position = pos
	var cs := CollisionShape3D.new()
	var cy := CylinderShape3D.new()
	cy.radius = raio
	cy.height = alt
	cs.shape = cy
	sb.add_child(cs)
	pai.add_child(sb)

func _construir_castelo_aurora() -> void:
	# Castelo de Aurora completo: Portao principal, 4 torres de vigilancia, muralhas com colisao,
	# patio interno, jardim real, salao do trono com tapete vermelho e trono real do Rei Saga!
	var cast := Node3D.new()
	cast.name = "CasteloAurora"
	cast.position = Vector3(0.0, 0.0, -38.0)

	var mat_p := StandardMaterial3D.new()
	mat_p.albedo_texture = TEX_PEDRA
	mat_p.uv1_scale = Vector3(4.0, 2.0, 1.0)
	mat_p.roughness = 1.0

	var mat_patio := StandardMaterial3D.new()
	mat_patio.albedo_texture = TEX_PEDRA
	mat_patio.uv1_scale = Vector3(6.0, 4.0, 1.0)
	mat_patio.albedo_color = Color("d8d0c0")
	mat_patio.roughness = 1.0

	var mat_t := StandardMaterial3D.new()
	mat_t.albedo_color = Color("24416d")
	mat_t.roughness = 1.0

	var mat_ouro := StandardMaterial3D.new()
	mat_ouro.albedo_color = Color("e8b948")
	mat_ouro.metallic = 0.65
	mat_ouro.roughness = 0.35

	var mat_tapete := StandardMaterial3D.new()
	mat_tapete.albedo_color = Color("8f1d2c")
	mat_tapete.roughness = 1.0

	var mat_jardim := StandardMaterial3D.new()
	mat_jardim.albedo_color = Color("2f7d3a")
	mat_jardim.roughness = 1.0

	# Patio Interno pavimentado
	var patio := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(30.0, 0.25, 16.0)
	patio.mesh = pm
	patio.position = Vector3(0, 0.05, 1.0)
	patio.material_override = mat_patio
	cast.add_child(patio)

	# Tapete vermelho da entrada ate o trono do Rei Saga
	var tapete := MeshInstance3D.new()
	var tm := BoxMesh.new()
	tm.size = Vector3(3.4, 0.14, 15.0)
	tapete.mesh = tm
	tapete.position = Vector3(0, 0.18, 1.5)
	tapete.material_override = mat_tapete
	cast.add_child(tapete)

	# Jardim Real nos lados do patio interno
	for jx in [-9.0, 9.0]:
		var canteiro := MeshInstance3D.new()
		var cb := BoxMesh.new()
		cb.size = Vector3(7.0, 0.45, 5.0)
		canteiro.mesh = cb
		canteiro.position = Vector3(jx, 0.32, 3.8)
		canteiro.material_override = mat_jardim
		cast.add_child(canteiro)
		for fx in [-2.0, 0.0, 2.0]:
			var flor := MeshInstance3D.new()
			var fsm := SphereMesh.new()
			fsm.radius = 0.38
			fsm.height = 0.55
			flor.mesh = fsm
			flor.position = Vector3(jx + fx, 0.65, 3.8)
			var fmat := StandardMaterial3D.new()
			fmat.albedo_color = Color("ff5d73") if fx == 0.0 else Color("ffd447")
			flor.material_override = fmat
			cast.add_child(flor)

	# Muralhas frontais (esquerda/direita do Portao Principal aberto!) + colisao solida
	for mx in [-9.8, 9.8]:
		var mur := MeshInstance3D.new()
		var mb := BoxMesh.new()
		mb.size = Vector3(11.6, 6.2, 2.0)
		mur.mesh = mb
		mur.position = Vector3(mx, 3.1, 8.2)
		mur.material_override = mat_p
		cast.add_child(mur)
		_add_col_box(cast, mur.position, mb.size)
		# Ameias no topo
		for ax in range(-4, 5, 2):
			var ameia := MeshInstance3D.new()
			var ab := BoxMesh.new()
			ab.size = Vector3(1.1, 1.0, 2.15)
			ameia.mesh = ab
			ameia.position = Vector3(mx + ax, 6.7, 8.2)
			ameia.material_override = mat_p
			cast.add_child(ameia)

	# Arco superior do Portao Principal + estandartes reais
	var arco := MeshInstance3D.new()
	var arb := BoxMesh.new()
	arb.size = Vector3(8.6, 1.8, 2.2)
	arco.mesh = arb
	arco.position = Vector3(0, 6.1, 8.2)
	arco.material_override = mat_p
	cast.add_child(arco)
	for bx in [-4.2, 4.2]:
		var band := MeshInstance3D.new()
		var bdm := BoxMesh.new()
		bdm.size = Vector3(0.95, 3.2, 0.12)
		band.mesh = bdm
		band.position = Vector3(bx, 4.2, 9.35)
		band.material_override = mat_tapete
		cast.add_child(band)

	# Muralhas laterais (Oeste e Leste) com colisao
	for sx in [-15.0, 15.0]:
		var ml := MeshInstance3D.new()
		var mlb := BoxMesh.new()
		mlb.size = Vector3(2.0, 6.2, 16.4)
		ml.mesh = mlb
		ml.position = Vector3(sx, 3.1, 0.0)
		ml.material_override = mat_p
		cast.add_child(ml)
		_add_col_box(cast, ml.position, mlb.size)

	# 4 Torres de vigilancia (2 frontais + 2 no fundo) com colisao
	for tspec in [[-15.0, 8.2, 10.6], [15.0, 8.2, 10.6], [-8.8, -5.8, 13.4], [8.8, -5.8, 13.4]]:
		var tx: float = tspec[0]
		var tz: float = tspec[1]
		var alto: float = tspec[2]
		var tor := MeshInstance3D.new()
		var tc := CylinderMesh.new()
		tc.top_radius = 2.05
		tc.bottom_radius = 2.35
		tc.height = alto
		tor.mesh = tc
		tor.position = Vector3(tx, alto * 0.5, tz)
		tor.material_override = mat_p
		cast.add_child(tor)
		_add_col_cyl(cast, tor.position, 2.35, alto)

		var tel := MeshInstance3D.new()
		var co := CylinderMesh.new()
		co.top_radius = 0.0
		co.bottom_radius = 2.9
		co.height = 4.4
		tel.mesh = co
		tel.position = tor.position + Vector3(0, alto * 0.5 + 2.2, 0)
		tel.material_override = mat_t
		cast.add_child(tel)

	# Sala do Trono aberta para a frente (parede traseira + pilares + cobertura alta) + Trono Real dourado!
	var fundo_trono := MeshInstance3D.new()
	var ftb := BoxMesh.new()
	ftb.size = Vector3(16.0, 9.6, 2.2)
	fundo_trono.mesh = ftb
	fundo_trono.position = Vector3(0, 4.8, -6.8)
	fundo_trono.material_override = mat_p
	cast.add_child(fundo_trono)
	_add_col_box(cast, fundo_trono.position, ftb.size)

	for px in [-5.8, 5.8]:
		var pil := MeshInstance3D.new()
		var pcm := CylinderMesh.new()
		pcm.top_radius = 0.55
		pcm.bottom_radius = 0.65
		pcm.height = 8.4
		pil.mesh = pcm
		pil.position = Vector3(px, 4.2, -1.6)
		pil.material_override = mat_p
		cast.add_child(pil)
		_add_col_cyl(cast, pil.position, 0.72, 8.4)

	var teto := MeshInstance3D.new()
	var pr := PrismMesh.new()
	pr.size = Vector3(18.0, 5.2, 10.6)
	teto.mesh = pr
	teto.position = Vector3(0, 12.0, -3.5)
	teto.material_override = mat_t
	cast.add_child(teto)

	# Estrado e Trono Real dourado do Rei Saga
	var estrado := MeshInstance3D.new()
	var eb := BoxMesh.new()
	eb.size = Vector3(5.6, 0.55, 3.2)
	estrado.mesh = eb
	estrado.position = Vector3(0, 0.30, -4.6)
	estrado.material_override = mat_patio
	cast.add_child(estrado)

	var trono_base := MeshInstance3D.new()
	var tbm := BoxMesh.new()
	tbm.size = Vector3(1.8, 1.0, 1.2)
	trono_base.mesh = tbm
	trono_base.position = Vector3(0, 1.0, -5.0)
	trono_base.material_override = mat_ouro
	cast.add_child(trono_base)
	_add_col_box(cast, trono_base.position, Vector3(2.0, 2.2, 1.4))

	var trono_enc := MeshInstance3D.new()
	var tem := BoxMesh.new()
	tem.size = Vector3(1.8, 2.6, 0.35)
	trono_enc.mesh = tem
	trono_enc.position = Vector3(0, 2.2, -5.45)
	trono_enc.material_override = mat_ouro
	cast.add_child(trono_enc)

	for lado in [-1.0, 1.0]:
		var apoio := MeshInstance3D.new()
		var apoio_mesh := BoxMesh.new()
		apoio_mesh.size = Vector3(0.20, 0.70, 0.24)
		apoio.mesh = apoio_mesh
		apoio.position = Vector3(lado * 0.82, 1.45, -5.0)
		apoio.material_override = mat_ouro
		cast.add_child(apoio)

		var braco := MeshInstance3D.new()
		var braco_mesh := BoxMesh.new()
		braco_mesh.size = Vector3(0.30, 0.16, 1.25)
		braco.mesh = braco_mesh
		braco.position = Vector3(lado * 0.82, 1.85, -5.0)
		braco.material_override = mat_ouro
		cast.add_child(braco)

	var lbl_c := Label3D.new()
	lbl_c.text = "CASTELO DE AURORA  •  SALA DO TRONO"
	lbl_c.position = Vector3(0, 8.2, 9.5)
	lbl_c.font_size = 50
	lbl_c.modulate = Color("ffd47e")
	lbl_c.outline_size = 12
	lbl_c.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	cast.add_child(lbl_c)
	add_child(cast)

func _construir_moinho_e_trigo() -> void:
	# Moinho de vento + campo de trigo dourado (estilo imagens de referencia!)
	var mx := -19.5
	var mz := 14.0
	var my := altura_terreno(mx, mz)
	var moinho := Node3D.new()
	moinho.name = "MoinhoDeVento"
	moinho.position = Vector3(mx, my, mz)

	var mat_p := StandardMaterial3D.new()
	mat_p.albedo_texture = TEX_PEDRA
	var mat_m := StandardMaterial3D.new()
	mat_m.albedo_color = Color("5a3b24")
	var mat_t := StandardMaterial3D.new()
	mat_t.albedo_color = Color("3a6b8c")

	var corpo := MeshInstance3D.new()
	var cy := CylinderMesh.new()
	cy.top_radius = 1.85
	cy.bottom_radius = 2.65
	cy.height = 7.2
	corpo.mesh = cy
	corpo.position = Vector3(0, 3.6, 0)
	corpo.material_override = mat_p
	moinho.add_child(corpo)
	_add_col_cyl(moinho, Vector3(0, 3.6, 0), 2.55, 7.2)

	var cone := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.1
	cm.bottom_radius = 2.5
	cm.height = 2.8
	cone.mesh = cm
	cone.position = Vector3(0, 8.6, 0)
	cone.material_override = mat_t
	moinho.add_child(cone)

	# Pas giratorias do moinho
	pas_moinho = Node3D.new()
	pas_moinho.position = Vector3(0, 6.2, 2.15)
	for i in 4:
		var bra := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.55, 4.6, 0.14)
		bra.mesh = bm
		bra.rotation_degrees.z = i * 90.0
		bra.position = Vector3(0, 0, 0).rotated(Vector3.BACK, deg_to_rad(i * 90.0))
		bra.material_override = mat_m
		pas_moinho.add_child(bra)
		var vela := MeshInstance3D.new()
		var vm := BoxMesh.new()
		vm.size = Vector3(1.15, 3.2, 0.06)
		vela.mesh = vm
		vela.position = Vector3(0.62, 1.0, 0.08)
		var vmat := StandardMaterial3D.new()
		vmat.albedo_color = Color("e8d6b0")
		vela.material_override = vmat
		bra.add_child(vela)
	moinho.add_child(pas_moinho)
	add_child(moinho)

	# Campo de trigo dourado em MultiMeshInstance3D (1 unico Draw Call!)
	var mm_trigo := MultiMesh.new()
	mm_trigo.transform_format = MultiMesh.TRANSFORM_3D
	mm_trigo.instance_count = 160
	var tb := BoxMesh.new()
	tb.size = Vector3(0.45, 0.95, 0.45)
	mm_trigo.mesh = tb
	var tr_mat := StandardMaterial3D.new()
	tr_mat.albedo_color = Color("d8a93e")
	tr_mat.roughness = 1.0
	var mmi_trigo := MultiMeshInstance3D.new()
	mmi_trigo.multimesh = mm_trigo
	mmi_trigo.material_override = tr_mat
	mmi_trigo.visibility_range_end = 55.0
	add_child(mmi_trigo)
	var idx := 0
	for gx in 16:
		for gz in 10:
			var tx := -15.0 + gx * 0.9
			var tz := 15.5 + gz * 0.9
			mm_trigo.set_instance_transform(idx, Transform3D(Basis.IDENTITY, Vector3(tx, altura_terreno(tx, tz) + 0.45, tz)))
			idx += 1

func _construir_npcs() -> void:
	npcs_lista.clear()
	npc_animacoes.clear()
	var folha_rei_sentado := _criar_folha_rei_sentado()
	for n: Dictionary in Bestiario.NPCS_LUNARIS:
		var nodo := Node3D.new()
		var nid := String(n["id"])
		var p: Vector3 = n["pos"]
		if nid == "rei_saga":
			p = Vector3(0.0, 0.0, -42.8)
		elif nid == "rainha_krishina":
			p = Vector3(3.4, 0.0, -40.8)
		p.y = altura_terreno(p.x, p.z)
		if nid == "rei_saga":
			p.y += 0.575
		nodo.position = p

		var sprite := Sprite3D.new()
		if nid == "rei_saga":
			sprite.texture = folha_rei_sentado
			sprite.hframes = 4
			sprite.position.y = 0.925 + 190.0 * PIXEL_SIZE * 0.5
			sprite.scale.x = 0.62
		elif nid == "rainha_krishina":
			sprite.texture = TEX_RAINHA_IDLE
			sprite.hframes = 4
			sprite.position.y = 1.94
		elif nid == "cap_tamandua":
			sprite.texture = TEX_TAMANDUA_IDLE
			sprite.hframes = 6
			sprite.position.y = 1.5
			sprite.scale = Vector3(1.0, 1.18, 1.0)
		else:
			sprite.texture = TEX_NPCS[nid]
			sprite.position.y = 1.94
		sprite.vframes = 1
		sprite.pixel_size = PIXEL_SIZE
		sprite.shaded = false
		sprite.double_sided = true
		sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		nodo.add_child(sprite)
		npc_animacoes.append({
			"sprite": sprite,
			"frames": sprite.hframes,
			"fase": float(abs(nid.hash() % 100)) / 100.0 * TAU,
			"base_y": sprite.position.y,
			"base_scale": sprite.scale,
		})

		# Sombra suave sob cada NPC
		var sh := MeshInstance3D.new()
		var spm := PlaneMesh.new()
		spm.size = Vector2(2.0, 1.25) if nid in ["rei_saga", "rainha_krishina", "cap_tamandua"] else Vector2(1.3, 0.9)
		sh.mesh = spm
		sh.position = Vector3(0, 0.05, 0)
		var smat := StandardMaterial3D.new()
		smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		smat.albedo_texture = TEX_SOMBRA
		sh.material_override = smat
		nodo.add_child(sh)

		var lbl := Label3D.new()
		lbl.text = "%s\n[E] Falar" % n["nome"]
		lbl.position = Vector3(0, 3.55 if nid == "rei_saga" else (2.8 if nid in ["rainha_krishina", "cap_tamandua"] else 2.65), 0)
		lbl.font_size = 34
		lbl.modulate = n["cor"]
		lbl.outline_size = 9
		lbl.outline_modulate = Color("120a14")
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		nodo.add_child(lbl)

		add_child(nodo)
		npcs_lista.append({"data": n, "node": nodo})

func _criar_folha_rei_sentado() -> Texture2D:
	var origem := TEX_REI_IDLE.get_image()
	var largura_quadro := origem.get_width() / 4
	var altura_quadro := 190
	var folha := Image.create(largura_quadro * 4, altura_quadro, false, Image.FORMAT_RGBA8)
	for quadro in 4:
		var retangulo := Rect2i(quadro * largura_quadro, 0, largura_quadro, altura_quadro)
		folha.blit_rect(origem, retangulo, Vector2i(quadro * largura_quadro, 0))
	return ImageTexture.create_from_image(folha)

func _interagir_npc() -> void:
	if npc_em_alcance.is_empty():
		dialogo_box.visible = false
		return
	var d: Dictionary = npc_em_alcance["data"]
	dialogo_nome_lbl.text = "%s  •  %s" % [d["nome"], d["cargo"]]
	dialogo_txt_lbl.text = String(d["fala"])
	dialogo_box.visible = true
	var acao := String(d.get("acao", ""))
	if acao == "quest" and Bestiario.quest_estagio == 0:
		Bestiario.quest_estagio = 1
		dialogo_txt_lbl.text += "\n\n★ Missão Aceita: O Primeiro Fragmento!"
	elif acao == "bestiario":
		modal_bestiario.visible = true
	elif acao == "curar":
		dialogo_txt_lbl.text += "\n\n✦ Sua energia foi restaurada pela luz de Selene!"
	quest_lbl.text = "📜 " + Bestiario.texto_quest_atual()

func _construir_vila_e_props() -> void:
	# Casas modulares ao redor da praca central (com HLOD visibility_range_end = 45m em props pequenos!)
	var casas := [
		[Vector3(-12.5, 0, -10.5), 0.0],
		[Vector3(-14.0, 0, 10.0), 90.0],
		[Vector3(12.5, 0, -11.0), 180.0],
		[Vector3(12.5, 0, 11.0), -90.0],
	]
	for c in casas:
		_criar_casa(c[0], float(c[1]))

	# Postes e barris com Visibility Range (HLOD 45m) para performance mobile
	var pos_props := [
		Vector3(-5.2, 0, -5.2), Vector3(5.2, 0, -5.2),
		Vector3(-5.2, 0, 5.2), Vector3(5.2, 0, 5.2),
		Vector3(-10.0, 0, 4.8), Vector3(9.5, 0, -5.2),
	]
	for p in pos_props:
		_criar_barril_e_poste(p)

func _criar_casa(pos: Vector3, rot_y: float) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.position = pos
	body.rotation_degrees.y = rot_y

	var col := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(5.8, 4.4, 4.8)
	col.shape = bx
	col.position = Vector3(0, 2.2, 0)
	body.add_child(col)

	var mat_pedra := StandardMaterial3D.new()
	mat_pedra.albedo_texture = TEX_PEDRA
	mat_pedra.uv1_scale = Vector3(2.2, 0.8, 1.0)
	mat_pedra.roughness = 1.0

	var base_pedra := MeshInstance3D.new()
	var bpm := BoxMesh.new()
	bpm.size = Vector3(5.9, 0.9, 4.9)
	base_pedra.mesh = bpm
	base_pedra.position = Vector3(0, 0.45, 0)
	base_pedra.material_override = mat_pedra
	body.add_child(base_pedra)

	var parede := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(5.5, 2.8, 4.5)
	parede.mesh = pm
	parede.position = Vector3(0, 2.2, 0)
	var mat_p := StandardMaterial3D.new()
	mat_p.albedo_color = Color("d8cab2")
	mat_p.roughness = 1.0
	parede.material_override = mat_p
	body.add_child(parede)

	# Vigas de madeira enxaimel estilo Prontera
	var mat_mad := StandardMaterial3D.new()
	mat_mad.albedo_color = Color("4f3422")
	mat_mad.roughness = 1.0
	for vx in [-2.72, 2.72]:
		for vz in [-2.22, 2.22]:
			var viga := MeshInstance3D.new()
			var vm := BoxMesh.new()
			vm.size = Vector3(0.28, 3.0, 0.28)
			viga.mesh = vm
			viga.position = Vector3(vx, 2.2, vz)
			viga.material_override = mat_mad
			body.add_child(viga)

	var telhado := MeshInstance3D.new()
	var tm := PrismMesh.new()
	tm.size = Vector3(7.0, 2.7, 5.8)
	telhado.mesh = tm
	telhado.position = Vector3(0, 4.85, 0)
	var mat_t := StandardMaterial3D.new()
	mat_t.albedo_color = Color("8c3224")
	mat_t.roughness = 1.0
	telhado.material_override = mat_t
	body.add_child(telhado)

	# Chamine de pedra
	var cham := MeshInstance3D.new()
	var chm := BoxMesh.new()
	chm.size = Vector3(0.75, 1.8, 0.75)
	cham.mesh = chm
	cham.position = Vector3(1.8, 5.4, -1.0)
	cham.material_override = mat_pedra
	body.add_child(cham)

	# Porta de madeira com batente e janelas quentes acesas
	var porta := MeshInstance3D.new()
	var dm := BoxMesh.new()
	dm.size = Vector3(1.3, 2.0, 0.24)
	porta.mesh = dm
	porta.position = Vector3(0, 1.0, 2.28)
	porta.material_override = mat_mad
	body.add_child(porta)

	var mat_jan := StandardMaterial3D.new()
	mat_jan.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_jan.albedo_color = Color("ffcf70")
	for jx in [-1.65, 1.65]:
		var jan := MeshInstance3D.new()
		var jm := BoxMesh.new()
		jm.size = Vector3(0.85, 0.85, 0.16)
		jan.mesh = jm
		jan.position = Vector3(jx, 2.25, 2.28)
		jan.material_override = mat_jan
		body.add_child(jan)
	add_child(body)

func _criar_barril_e_poste(pos: Vector3) -> void:
	# Poste de luz (HLOD visibility_range_end = 45m)
	var poste := MeshInstance3D.new()
	var cy := CylinderMesh.new()
	cy.top_radius = 0.08
	cy.bottom_radius = 0.12
	cy.height = 3.2
	poste.mesh = cy
	poste.position = pos + Vector3(0, 1.6, 0)
	poste.visibility_range_end = 45.0
	var pm := StandardMaterial3D.new()
	pm.albedo_color = Color("3e322a")
	poste.material_override = pm
	add_child(poste)

	var lamp := MeshInstance3D.new()
	var sp := SphereMesh.new()
	sp.radius = 0.24
	sp.height = 0.48
	lamp.mesh = sp
	lamp.position = pos + Vector3(0, 3.3, 0)
	lamp.visibility_range_end = 45.0
	var lm := StandardMaterial3D.new()
	lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lm.albedo_color = Color("ffd97d")
	lamp.material_override = lm
	add_child(lamp)

	# Barril decorativo (HLOD visibility_range_end = 45m)
	var barril := MeshInstance3D.new()
	var bc := CylinderMesh.new()
	bc.top_radius = 0.34
	bc.bottom_radius = 0.36
	bc.height = 0.85
	barril.mesh = bc
	barril.position = pos + Vector3(0.75, 0.425, 0.45)
	barril.visibility_range_end = 45.0
	var bm := StandardMaterial3D.new()
	bm.albedo_color = Color("8a522a")
	bm.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	barril.material_override = bm
	add_child(barril)

func _construir_multimesh_natureza() -> void:
	# MultiMeshInstance3D: renderiza centenas de arvores e grama em 1 unico Draw Call!
	var rng := RandomNumberGenerator.new()
	rng.seed = 42

	# 1. Troncos de arvores (90 arvores)
	var tree_positions: Array = []
	for i in 90:
		var x := rng.randf_range(-52.0, 52.0)
		var z := rng.randf_range(-52.0, 52.0)
		# Evita praca central, estradas, rio, castelo e moinho
		if (absf(x) < 17.5 and absf(z) < 17.5) or (absf(x) < 20.0 and z < -24.0) or absf(x) < 5.5 or absf(z) < 5.5 or absf(x - 24.0) < 6.5 or Vector2(x, z).distance_to(Vector2(-19.5, 14.0)) < 6.0:
			continue
		tree_positions.append(Vector3(x, 0.0, z))

	var mm_tronco := MultiMesh.new()
	mm_tronco.transform_format = MultiMesh.TRANSFORM_3D
	mm_tronco.instance_count = tree_positions.size()
	var t_cyl := CylinderMesh.new()
	t_cyl.top_radius = 0.25
	t_cyl.bottom_radius = 0.40
	t_cyl.height = 2.6
	mm_tronco.mesh = t_cyl
	var t_mat := StandardMaterial3D.new()
	t_mat.albedo_color = Color("6b4226")
	t_mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	var mmi_tronco := MultiMeshInstance3D.new()
	mmi_tronco.multimesh = mm_tronco
	mmi_tronco.material_override = t_mat
	add_child(mmi_tronco)

	var mm_copa := MultiMesh.new()
	mm_copa.transform_format = MultiMesh.TRANSFORM_3D
	mm_copa.instance_count = tree_positions.size()
	var c_sp := SphereMesh.new()
	c_sp.radius = 1.85
	c_sp.height = 3.2
	mm_copa.mesh = c_sp
	var c_mat := StandardMaterial3D.new()
	c_mat.albedo_color = Color("2d7f36")
	c_mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	c_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	var mmi_copa := MultiMeshInstance3D.new()
	mmi_copa.multimesh = mm_copa
	mmi_copa.material_override = c_mat
	add_child(mmi_copa)

	# 2. Copas em 2 camadas (pinheiro/carvalho estilizado) para mais volume
	var mm_copa2 := MultiMesh.new()
	mm_copa2.transform_format = MultiMesh.TRANSFORM_3D
	mm_copa2.instance_count = tree_positions.size()
	var c_cone := CylinderMesh.new()
	c_cone.top_radius = 0.0
	c_cone.bottom_radius = 2.05
	c_cone.height = 3.6
	mm_copa2.mesh = c_cone
	var c_mat2 := StandardMaterial3D.new()
	c_mat2.albedo_color = Color("24662c")
	c_mat2.roughness = 1.0
	var mmi_copa2 := MultiMeshInstance3D.new()
	mmi_copa2.multimesh = mm_copa2
	mmi_copa2.material_override = c_mat2
	add_child(mmi_copa2)

	# StaticBody3D unico contendo a colisao cilindrica de TODOS os troncos das arvores!
	var col_arvores := StaticBody3D.new()
	col_arvores.name = "ColisoesArvores"
	col_arvores.collision_layer = 1
	col_arvores.collision_mask = 0
	add_child(col_arvores)

	for i in tree_positions.size():
		var p: Vector3 = tree_positions[i]
		p.y = altura_terreno(p.x, p.z)
		var sc := rng.randf_range(0.85, 1.35)
		mm_tronco.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3(sc, sc, sc)), p + Vector3(0, 1.3 * sc, 0)))
		mm_copa.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3(sc * 0.85, sc * 0.80, sc * 0.85)), p + Vector3(0, 3.6 * sc, 0)))
		mm_copa2.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3(sc, sc, sc)), p + Vector3(0, 2.8 * sc, 0)))
		var cs := CollisionShape3D.new()
		var csh := CylinderShape3D.new()
		csh.radius = 0.50 * sc
		csh.height = 3.2 * sc
		cs.shape = csh
		cs.position = p + Vector3(0, 1.5 * sc, 0)
		col_arvores.add_child(cs)

	# 3. Tufos reais de grama com alpha cutout (tufo_grama.png) em 1 unico Draw Call + HLOD 45m!
	var mm_grama := MultiMesh.new()
	mm_grama.transform_format = MultiMesh.TRANSFORM_3D
	mm_grama.instance_count = 300
	var g_quad := QuadMesh.new()
	g_quad.size = Vector2(0.95, 0.90)
	mm_grama.mesh = g_quad
	var g_mat := StandardMaterial3D.new()
	g_mat.albedo_texture = TEX_TUFO
	g_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	g_mat.alpha_scissor_threshold = 0.45
	g_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	g_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	g_mat.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	var mmi_grama := MultiMeshInstance3D.new()
	mmi_grama.multimesh = mm_grama
	mmi_grama.material_override = g_mat
	mmi_grama.visibility_range_end = 45.0
	add_child(mmi_grama)
	var placed := 0
	var tries := 0
	while placed < 300 and tries < 900:
		tries += 1
		var gx := rng.randf_range(-44.0, 44.0)
		var gz := rng.randf_range(-44.0, 44.0)
		# Evita praca de pedra, estradas e leito do rio
		if (absf(gx) < 12.2 and absf(gz) < 12.2) or absf(gx) < 3.6 or absf(gz) < 3.6 or absf(gx - 24.0) < 5.0:
			continue
		var gy := altura_terreno(gx, gz) + 0.42
		mm_grama.set_instance_transform(placed, Transform3D(Basis.IDENTITY, Vector3(gx, gy, gz)))
		placed += 1
	mm_grama.visible_instance_count = placed

func _construir_jogador() -> void:
	jogador = CharacterBody3D.new()
	jogador.name = "JogadorWorld"
	jogador.position = Vector3(0.0, 0.05, 6.0)
	jogador.collision_layer = 4
	jogador.collision_mask = 1
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.4
	cap.height = 1.6
	col.shape = cap
	col.position = Vector3(0, 0.8, 0)
	jogador.add_child(col)

	nav_agent = NavigationAgent3D.new()
	nav_agent.path_desired_distance = 0.6
	nav_agent.target_desired_distance = 0.8
	jogador.add_child(nav_agent)

	var dados: Dictionary = EstadoJogo.dados_atual()
	tex_frente = load(String(dados["folha"]))
	tex_costas = load(String(dados["costas"]))
	var anims: Array = dados["anims"]
	sheet_cols = int(tex_frente.get_width() / 320)
	sheet_rows = int(tex_frente.get_height() / 256)
	heroi_sprite = Sprite3D.new()
	heroi_sprite.texture = tex_frente
	heroi_sprite.hframes = sheet_cols
	heroi_sprite.vframes = sheet_rows
	heroi_sprite.pixel_size = PIXEL_SIZE
	heroi_sprite.position = Vector3(0, 110.0 * PIXEL_SIZE, 0)
	heroi_sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	heroi_sprite.shaded = false
	jogador.add_child(heroi_sprite)

	anim_mapa.clear()
	for linha in anims.size():
		var a: Array = anims[linha]
		anim_mapa[String(a[0])] = [linha, int(a[1]), float(a[2]), bool(a[3])]

	# Blob shadow radial suave (sem quadrado!)
	var sh := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(1.75, 1.15)
	sh.mesh = pm
	sh.position = Vector3(0, 0.04, 0)
	var smat := StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.albedo_texture = TEX_SOMBRA
	sh.material_override = smat
	jogador.add_child(sh)
	add_child(jogador)

	# Marcador de clique no chao (Click-to-Move)
	marker_clique = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.45
	tm.outer_radius = 0.56
	marker_clique.mesh = tm
	marker_clique.visible = false
	var mm := StandardMaterial3D.new()
	mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mm.albedo_color = Color("ffd47e")
	marker_clique.material_override = mm
	add_child(marker_clique)

func _construir_camera_rig() -> void:
	# Hierarquia: CameraRig -> SpringArm3D -> Camera3D (-40 deg, FOV 44, zoom 12..20m)
	camera_rig = Node3D.new()
	camera_rig.name = "CameraRig"
	camera_rig.position = jogador.position
	add_child(camera_rig)

	spring_arm = SpringArm3D.new()
	spring_arm.spring_length = zoom_alvo
	spring_arm.rotation_degrees = Vector3(-40.0, 0.0, 0.0)
	spring_arm.collision_mask = 0
	camera_rig.add_child(spring_arm)

	camera = Camera3D.new()
	camera.fov = 44.0
	spring_arm.add_child(camera)

func _construir_grupos_de_mobs() -> void:
	if not is_instance_valid(mobs_container.get_parent()):
		mobs_container.name = "MobsSubmapa"
		add_child(mobs_container)
	_recarregar_mobs_do_submapa()

func _recarregar_mobs_do_submapa() -> void:
	for ch in mobs_container.get_children():
		ch.queue_free()
	grupos_mobs.clear()
	mob_em_alcance = {}
	_atualizar_prompt_batalha()

	var tex_morcego := preload("res://assets/morcego.png")
	var tex_zumbi := preload("res://assets/zumbi.png")
	var tex_gargula := preload("res://assets/gargula.png")
	var tex_lagarto := preload("res://assets/lagarto.png")

	var submaps: Array = Bestiario.submapas_aurora
	var sm: Dictionary = submaps[clampi(submapa_idx, 0, maxi(0, submaps.size() - 1))] if submaps.size() > 0 else {"id": "AU01", "nome": "Vila de Lunaris"}
	var chave_mapa := "%s %s" % [sm.get("id", "AU01"), sm.get("nome", "Vila de Lunaris")]

	# Sorteia monstros REAIS do Bestiario JSON pertencentes a este submapa de Aurora!
	var pool: Array = Bestiario.obter_por_mapa(chave_mapa)
	if pool.is_empty():
		pool = Bestiario.obter_por_mapa("Aurora")
	var rng := RandomNumberGenerator.new()
	rng.seed = 100 + submapa_idx * 37
	var escolhidos: Array = []
	if pool.size() > 0:
		for i in range(6):
			escolhidos.append(pool[rng.randi_range(0, pool.size() - 1)])

	var pontos := [
		Vector3(-9.0, 0.0, -17.0),
		Vector3(11.0, 0.0, -18.0),
		Vector3(-16.0, 0.0, 4.0),
		Vector3(6.5, 0.0, 17.0),
		Vector3(31.0, 0.0, 7.0),
		Vector3(32.0, 0.0, -6.0),
	]

	for i in range(escolhidos.size()):
		var md: Dictionary = escolhidos[i]
		var arq := String(md.get("arquetipo", "Equilibrado"))
		var fam := String(md.get("familia", ""))
		var voador := (arq == "Ágil" or arq == "Mágico" or fam == "Criaturas Mágicas")
		var tex: Texture2D = tex_morcego if voador else tex_zumbi
		var hf := 4
		var vf := 1
		var row := 0
		var cols := 4
		var fps := 8.5 if voador else 6.5
		var px := 0.0115
		if arq == "Resistente":
			tex = tex_lagarto
			hf = 8
			vf = 5
			row = 1
			cols = 8
			fps = 10.0
			px = 0.0135
		elif fam == "Elite" or arq == "Mágico":
			tex = tex_gargula
			hf = 8
			vf = 5
			row = 1
			cols = 2
			fps = 5.5
			px = 0.0135
			voador = true

		var mob := MobMapa.new()
		var nv := int(md.get("level", 1))
		var nm_exibir := "%s [%s]" % [md.get("nome", "Monstro"), md.get("elemento", "")]
		mob.nome = nm_exibir
		mob.tipo = "vento" if voador else "terra"
		mob.nivel = nv
		var pos_ini: Vector3 = pontos[i]
		pos_ini.y = altura_terreno(pos_ini.x, pos_ini.z)
		mob.casa = pos_ini
		mob.raio_patrulha = 7.5
		mob.vel = clampf(float(md.get("spd", 1.4)) * 2.1, 2.0, 4.6)
		mob.voador = voador
		mob.fps = fps
		mob.hframes = hf
		mob.vframes = vf
		mob.row_anim = row
		mob.cols_anim = cols
		mob.sprite.texture = tex
		mob.sprite.pixel_size = px
		mob.altura_fn = Callable(self, "altura_terreno")
		mobs_container.add_child(mob)
		grupos_mobs.append({
			"nome": nm_exibir,
			"tipo": mob.tipo,
			"nivel": nv,
			"eh_chefe": false,
			"dados_mob": md,
			"node": mob,
		})

	# Chefes regionais de Aurora (Slime Rei Nv.5 e Lobo Alfa de Bell Nv.9) acionados com dados REAIS do JSON!
	var chefe_specs := []
	var sm_id := String(sm.get("id", "AU01"))
	if sm_id in ["AU01", "AU05", "AU06"]:
		chefe_specs.append(["slime_rei", Vector3(28.0, 0.0, 12.0), Color(0.55, 0.90, 1.30)])
	if sm_id in ["AU01", "AU07", "AU08", "AU09", "AU10"]:
		chefe_specs.append(["lobo_alfa_bell", Vector3(-19.5, 0.0, -16.0), Color(0.70, 1.25, 0.72)])

	for cs in chefe_specs:
		var ch_data: Dictionary = Bestiario.obter_chefe(String(cs[0]))
		if ch_data.is_empty():
			continue
		var bm := MobMapa.new()
		var b_nome := "★ %s (CHEFE)" % ch_data.get("nome", "Chefe")
		bm.nome = b_nome
		bm.tipo = "boss"
		bm.nivel = int(ch_data.get("level", 5))
		var bp: Vector3 = cs[1]
		bp.y = altura_terreno(bp.x, bp.z)
		bm.casa = bp
		bm.raio_patrulha = 6.5
		bm.vel = 2.8
		bm.voador = (String(cs[0]) == "slime_rei")
		bm.fps = 5.5
		bm.hframes = 8
		bm.vframes = 5
		bm.row_anim = 1
		bm.cols_anim = 2 if bm.voador else 8
		bm.sprite.texture = tex_gargula if bm.voador else tex_lagarto
		bm.sprite.pixel_size = 0.017
		bm.sprite.modulate = cs[2]
		bm.altura_fn = Callable(self, "altura_terreno")
		mobs_container.add_child(bm)
		grupos_mobs.append({
			"nome": b_nome,
			"tipo": "boss",
			"nivel": bm.nivel,
			"eh_chefe": true,
			"dados_chefe": ch_data,
			"node": bm,
		})

func _construir_portais_submapas() -> void:
	# Portal Leste -> Proximo submapa de Aurora (AU01..AU10)
	var p_prox := _criar_portal_warp(Vector3(41.0, 0.0, 0.0), Color(0.45, 1.0, 0.72, 0.72), "PRÓXIMO SUBMAPA →")
	portal_prox_lbl = p_prox.get_node("Label3D") as Label3D
	p_prox.body_entered.connect(func(b):
		if b == jogador and portal_cooldown <= 0.0:
			mudar_submapa((submapa_idx + 1) % maxi(1, Bestiario.submapas_aurora.size()), Vector3(-31.0, 0.3, 0.0))
	)
	add_child(p_prox)

	# Portal Oeste -> Submapa anterior de Aurora
	var p_ant := _criar_portal_warp(Vector3(-39.0, 0.0, 0.0), Color(1.0, 0.78, 0.42, 0.72), "← SUBMAPA ANTERIOR")
	portal_ant_lbl = p_ant.get_node("Label3D") as Label3D
	p_ant.body_entered.connect(func(b):
		if b == jogador and portal_cooldown <= 0.0:
			var total := maxi(1, Bestiario.submapas_aurora.size())
			mudar_submapa((submapa_idx - 1 + total) % total, Vector3(33.0, 0.3, 0.0))
	)
	add_child(p_ant)

func _criar_portal_warp(pos: Vector3, cor: Color, texto: String) -> Area3D:
	var portal := Area3D.new()
	pos.y = altura_terreno(pos.x, pos.z)
	portal.position = pos
	var col := CollisionShape3D.new()
	var sp_c := CylinderShape3D.new()
	sp_c.radius = 2.6
	sp_c.height = 3.2
	col.shape = sp_c
	col.position = Vector3(0, 1.5, 0)
	portal.add_child(col)

	var disc := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 2.5
	cm.bottom_radius = 2.5
	cm.height = 0.10
	disc.mesh = cm
	disc.position = Vector3(0, 0.08, 0)
	var dmat := StandardMaterial3D.new()
	dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dmat.albedo_color = cor
	disc.material_override = dmat
	portal.add_child(disc)

	var lbl := Label3D.new()
	lbl.name = "Label3D"
	lbl.text = texto
	lbl.position = Vector3(0, 3.2, 0)
	lbl.font_size = 40
	lbl.modulate = Color(cor.r, cor.g, cor.b, 1.0).lightened(0.25)
	lbl.outline_size = 10
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	portal.add_child(lbl)
	return portal

func _sincronizar_submapa_inicial() -> void:
	var idx_found := 0
	for i in range(Bestiario.submapas_aurora.size()):
		if String(Bestiario.submapas_aurora[i].get("id", "")) == EstadoJogo.submapa_aurora_id:
			idx_found = i
			break
	submapa_idx = idx_found
	_atualizar_visual_submapa()

func mudar_submapa(novo_idx: int, pos_spawn: Vector3 = Vector3.INF) -> void:
	var total := Bestiario.submapas_aurora.size()
	if total == 0:
		return
	portal_cooldown = 1.6
	submapa_idx = posmod(novo_idx, total)
	var sm: Dictionary = Bestiario.submapas_aurora[submapa_idx]
	EstadoJogo.submapa_aurora_id = String(sm.get("id", "AU01"))
	EstadoJogo.submapa_aurora_nome = String(sm.get("nome", "Vila de Lunaris"))
	if pos_spawn != Vector3.INF:
		jogador.position = Vector3(pos_spawn.x, altura_terreno(pos_spawn.x, pos_spawn.z) + 0.3, pos_spawn.z)
		usando_caminho = false
		marker_clique.visible = false
	_recarregar_mobs_do_submapa()
	_atualizar_visual_submapa()

func _atualizar_visual_submapa() -> void:
	var total := Bestiario.submapas_aurora.size()
	if total == 0:
		return
	var sm: Dictionary = Bestiario.submapas_aurora[submapa_idx]
	var sm_prox: Dictionary = Bestiario.submapas_aurora[(submapa_idx + 1) % total]
	var sm_ant: Dictionary = Bestiario.submapas_aurora[(submapa_idx - 1 + total) % total]
	var dados: Dictionary = EstadoJogo.dados_atual()
	var cls_nome := String(EstadoJogo.classe_atual().get("nome", "Guerreiro"))
	titulo_lbl.text = "ETHERIA • %s (%s) • %s [%s]" % [sm.get("nome", "Vila de Lunaris"), sm.get("id", "AU01"), dados["nome"], cls_nome]
	submapa_lbl.text = "Submapa %s (Nv.%s • %s) | Portais: Oeste ← %s | Leste → %s" % [
		sm.get("id", "AU01"), sm.get("lvl", "1"), sm.get("tipo", "field"), sm_ant.get("id", ""), sm_prox.get("id", "")
	]
	if is_instance_valid(portal_prox_lbl):
		portal_prox_lbl.text = "PORTAL → %s\n%s (Nv.%s)" % [sm_prox.get("id", ""), sm_prox.get("nome", ""), sm_prox.get("lvl", "")]
	if is_instance_valid(portal_ant_lbl):
		portal_ant_lbl.text = "← PORTAL %s\n%s (Nv.%s)" % [sm_ant.get("id", ""), sm_ant.get("nome", ""), sm_ant.get("lvl", "")]

	# Ajusta levemente a atmosfera por tipo de submapa (campo, dungeon Mina de Bell, castelo)
	if env_res and sol_luz:
		var tipo_sm := String(sm.get("tipo", "field"))
		if tipo_sm == "dungeon":
			env_res.ambient_light_color = Color("8ca4c4")
			env_res.fog_light_color = Color("46536a")
			sol_luz.light_energy = 0.45
		elif tipo_sm == "castle":
			env_res.ambient_light_color = Color("ffdca8")
			env_res.fog_light_color = Color("b8a898")
			sol_luz.light_energy = 0.92
		elif tipo_sm == "border":
			env_res.ambient_light_color = Color("b4d8b8")
			env_res.fog_light_color = Color("8ea896")
			sol_luz.light_energy = 0.72
		else:
			env_res.ambient_light_color = Color("d6dde8")
			env_res.fog_light_color = Color("c9d3dc")
			sol_luz.light_energy = 0.85

func _construir_portal_arena() -> void:
	# Portal circular brilhante no norte da praca (tambem leva para Stage_01 ao entrar ou apertar F)
	var portal := Area3D.new()
	portal.position = Vector3(0.0, 0.0, -28.0)
	var col := CollisionShape3D.new()
	var sp_c := CylinderShape3D.new()
	sp_c.radius = 2.6
	sp_c.height = 3.0
	col.shape = sp_c
	col.position = Vector3(0, 1.5, 0)
	portal.add_child(col)

	var disc := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 2.4
	cm.bottom_radius = 2.4
	cm.height = 0.08
	disc.mesh = cm
	disc.position = Vector3(0, 0.08, 0)
	var dmat := StandardMaterial3D.new()
	dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dmat.albedo_color = Color(0.55, 0.85, 1.0, 0.65)
	disc.material_override = dmat
	portal.add_child(disc)

	var lbl := Label3D.new()
	lbl.text = "PORTAL DA ARENA PvE\nEntre ou pressione [F]"
	lbl.position = Vector3(0, 3.2, 0)
	lbl.font_size = 44
	lbl.modulate = Color("b0f0ff")
	lbl.outline_size = 10
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	portal.add_child(lbl)

	portal.body_entered.connect(func(b):
		if b == jogador:
			entrar_batalha()
	)
	add_child(portal)
	portais.append(portal)

func _construir_ui() -> void:
	ui_layer.layer = 10
	add_child(ui_layer)

	var dados: Dictionary = EstadoJogo.dados_atual()
	var top := PanelContainer.new()
	top.position = Vector2(28, 22)
	top.add_theme_stylebox_override("panel", _sb(Color(0.08, 0.06, 0.08, 0.88), Color("c9a26b")))
	var thb := HBoxContainer.new()
	thb.add_theme_constant_override("separation", 12)
	titulo_lbl.text = "ETHERIA • Vila de Lunaris (AU01) • %s [%s]" % [dados["nome"], EstadoJogo.classe_atual()["nome"]]
	titulo_lbl.add_theme_font_size_override("font_size", 20)
	titulo_lbl.add_theme_color_override("font_color", Color("ffd47e"))
	thb.add_child(titulo_lbl)
	top.add_child(thb)
	ui_layer.add_child(top)

	submapa_lbl.position = Vector2(28, 72)
	submapa_lbl.add_theme_font_size_override("font_size", 15)
	submapa_lbl.add_theme_color_override("font_color", Color("a8e0ff"))
	submapa_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	submapa_lbl.add_theme_constant_override("outline_size", 3)
	ui_layer.add_child(submapa_lbl)

	info_lbl.text = "WASD/Clique: Mover | F: Batalha | E: Falar NPC | I: Inventário | B: Bestiário | Ouro: %d | Frag.: %d" % [Inventario.ouro, Inventario.fragmentos_ether]
	info_lbl.position = Vector2(28, 98)
	info_lbl.add_theme_font_size_override("font_size", 17)
	info_lbl.add_theme_color_override("font_color", Color.WHITE)
	info_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	info_lbl.add_theme_constant_override("outline_size", 4)
	ui_layer.add_child(info_lbl)

	quest_lbl.text = "📜 " + Bestiario.texto_quest_atual()
	quest_lbl.position = Vector2(28, 122)
	quest_lbl.add_theme_font_size_override("font_size", 17)
	quest_lbl.add_theme_color_override("font_color", Color("a8ffb8"))
	quest_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	quest_lbl.add_theme_constant_override("outline_size", 4)
	ui_layer.add_child(quest_lbl)

	# Botoes topo direito
	var btns := HBoxContainer.new()
	btns.position = Vector2(960, 22)
	btns.add_theme_constant_override("separation", 8)
	ui_layer.add_child(btns)
	for spec in [
		["◀ Mapa", func(): mudar_submapa(submapa_idx - 1)],
		["Mapa ▶", func(): mudar_submapa(submapa_idx + 1)],
		["Inventário (I)", func(): modal_inv.visible = not modal_inv.visible],
		["Bestiário (B)", func(): modal_bestiario.visible = not modal_bestiario.visible],
		["Mobile/PC (M)", func(): _alternar_mobile()],
		["Heróis (Esc)", func(): get_tree().change_scene_to_file("res://login.tscn")],
	]:
		var bt := Button.new()
		bt.text = spec[0]
		bt.custom_minimum_size = Vector2(128, 48)
		bt.add_theme_stylebox_override("normal", _sb(Color(0.10, 0.08, 0.12, 0.92), Color("c9a26b")))
		bt.pressed.connect(spec[1])
		btns.add_child(bt)

	# Prompt centralizado de entrar em batalha [F]
	prompt_batalha.position = Vector2(680, 880)
	prompt_batalha.size = Vector2(560, 108)
	prompt_batalha.visible = false
	prompt_batalha.add_theme_stylebox_override("panel", _sb(Color(0.14, 0.04, 0.08, 0.94), Color("ff476b")))
	var pvb := VBoxContainer.new()
	pvb.alignment = BoxContainer.ALIGNMENT_CENTER
	pvb.add_theme_constant_override("separation", 6)
	prompt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt_lbl.add_theme_font_size_override("font_size", 22)
	prompt_lbl.add_theme_color_override("font_color", Color("ffe0e6"))
	pvb.add_child(prompt_lbl)
	btn_entrar_batalha.text = "⚔  APERTAR [F] PARA INICIAR BATALHA"
	btn_entrar_batalha.custom_minimum_size = Vector2(0, 44)
	btn_entrar_batalha.pressed.connect(entrar_batalha)
	btn_entrar_batalha.add_theme_stylebox_override("normal", _sb(Color("ff476b"), Color("ffd47e")))
	pvb.add_child(btn_entrar_batalha)
	prompt_batalha.add_child(pvb)
	ui_layer.add_child(prompt_batalha)

	# Controles mobile (joystick + botao batalha)
	controls_mobile.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	controls_mobile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	controls_mobile.visible = modo_mobile
	ui_layer.add_child(controls_mobile)

	joy_vis.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	joy_vis.mouse_filter = Control.MOUSE_FILTER_IGNORE
	joy_vis.draw.connect(func():
		joy_vis.draw_circle(joy_centro, 92.0, Color(0.08, 0.05, 0.14, 0.45))
		joy_vis.draw_arc(joy_centro, 92.0, 0, TAU, 32, Color(0.9, 0.85, 1.0, 0.6), 3.0)
		joy_vis.draw_circle(joy_knob, 38.0, Color(0.95, 0.85, 1.0, 0.65))
	)
	controls_mobile.add_child(joy_vis)
	var jzone := Control.new()
	jzone.position = Vector2(30, 680)
	jzone.size = Vector2(360, 360)
	jzone.gui_input.connect(_on_joy_input)
	controls_mobile.add_child(jzone)

	var b_atk := Button.new()
	b_atk.text = "BATALHA (F)"
	b_atk.position = Vector2(1600, 820)
	b_atk.size = Vector2(220, 120)
	b_atk.add_theme_font_size_override("font_size", 22)
	b_atk.add_theme_stylebox_override("normal", _sb(Color(0.85, 0.2, 0.35, 0.65), Color("ffd47e")))
	b_atk.pressed.connect(entrar_batalha)
	controls_mobile.add_child(b_atk)

	# Caixa de dialogo de NPCs
	dialogo_box.position = Vector2(460, 720)
	dialogo_box.size = Vector2(1000, 150)
	dialogo_box.visible = false
	dialogo_box.add_theme_stylebox_override("panel", _sb(Color(0.09, 0.06, 0.08, 0.96), Color("c9a26b")))
	var dvb := VBoxContainer.new()
	dvb.add_theme_constant_override("separation", 8)
	dialogo_nome_lbl.add_theme_font_size_override("font_size", 22)
	dialogo_nome_lbl.add_theme_color_override("font_color", Color("ffd47e"))
	dvb.add_child(dialogo_nome_lbl)
	dialogo_txt_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dialogo_txt_lbl.add_theme_font_size_override("font_size", 19)
	dialogo_txt_lbl.add_theme_color_override("font_color", Color("efe4d2"))
	dvb.add_child(dialogo_txt_lbl)
	dialogo_box.add_child(dvb)
	ui_layer.add_child(dialogo_box)

	# Modal de inventario compartilhado (3 colunas estilo BG3)
	modal_inv = InventarioUI.new()
	modal_inv.visible = false
	modal_inv.fechado.connect(func(): modal_inv.visible = false)
	ui_layer.add_child(modal_inv)

	# Modal do Bestiario de 1.500 monstros + Historia & Missao
	modal_bestiario = BestiarioUI.new()
	modal_bestiario.visible = false
	modal_bestiario.fechado.connect(func(): modal_bestiario.visible = false)
	ui_layer.add_child(modal_bestiario)

func _sb(bg: Color, borda: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = borda
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(12)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb

func _alternar_mobile() -> void:
	modo_mobile = not modo_mobile
	controls_mobile.visible = modo_mobile

func _on_joy_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton or ev is InputEventScreenTouch:
		if ev.pressed:
			joy_ativo = true
			_atualizar_joy(ev.position + Vector2(30, 680))
		else:
			joy_ativo = false
			joy_knob = joy_centro
			mobile_eixo = Vector2.ZERO
			joy_vis.queue_redraw()
	elif (ev is InputEventMouseMotion or ev is InputEventScreenDrag) and joy_ativo:
		_atualizar_joy(ev.position + Vector2(30, 680))

func _atualizar_joy(pos_tela: Vector2) -> void:
	var dv := pos_tela - joy_centro
	if dv.length() > 78.0:
		dv = dv.normalized() * 78.0
	joy_knob = joy_centro + dv
	mobile_eixo = dv / 78.0
	joy_vis.queue_redraw()

func _atualizar_prompt_batalha() -> void:
	if mob_em_alcance.is_empty():
		prompt_batalha.visible = false
	else:
		prompt_batalha.visible = true
		var nv := int(mob_em_alcance.get("nivel", 1))
		if bool(mob_em_alcance.get("eh_chefe", false)):
			var ch: Dictionary = mob_em_alcance.get("dados_chefe", {})
			prompt_lbl.text = "%s (Nv.%d • HP %d • %d fases)" % [mob_em_alcance["nome"], nv, int(ch.get("hp", 0)), int(ch.get("fases", 1))]
		else:
			var md: Dictionary = mob_em_alcance.get("dados_mob", {})
			var pode := Bestiario.drop_carta_permitido(md) if not md.is_empty() else true
			var drop_txt := ("Drop: %.2f%%" % float(md.get("drop_carta_pct", Inventario.chance_drop_carta_pct(nv)))) if pode else "Somente MVP (0%)"
			prompt_lbl.text = "%s (Nv.%d)  •  %s" % [mob_em_alcance["nome"], nv, drop_txt]

func entrar_batalha() -> void:
	EstadoJogo.batalha_eh_chefe = false
	EstadoJogo.batalha_chefe_json = {}
	EstadoJogo.batalha_mobs_json = []
	if not mob_em_alcance.is_empty():
		EstadoJogo.nivel_batalha = int(mob_em_alcance.get("nivel", 1))
		EstadoJogo.nome_batalha = String(mob_em_alcance.get("nome", "Campo"))
		if bool(mob_em_alcance.get("eh_chefe", false)):
			EstadoJogo.batalha_eh_chefe = true
			EstadoJogo.batalha_chefe_json = mob_em_alcance.get("dados_chefe", {})
		else:
			var md: Dictionary = mob_em_alcance.get("dados_mob", {})
			if not md.is_empty():
				EstadoJogo.batalha_mobs_json.append(md)
			# Completa o grupo com mais 1 mob real do mesmo submapa de Aurora
			for g in grupos_mobs:
				if EstadoJogo.batalha_mobs_json.size() >= 2:
					break
				if not bool(g.get("eh_chefe", false)) and g != mob_em_alcance:
					var m2: Dictionary = g.get("dados_mob", {})
					if not m2.is_empty():
						EstadoJogo.batalha_mobs_json.append(m2)
	else:
		EstadoJogo.nivel_batalha = 1
		EstadoJogo.nome_batalha = "Portal da Arena"
	get_tree().change_scene_to_file("res://scenes/Stage_01.tscn")

func _physics_process(delta: float) -> void:
	var dir := Vector3.ZERO
	if not modal_inv.visible:
		var ex := mobile_eixo.x
		var ez := mobile_eixo.y
		if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
			ex -= 1.0
		if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
			ex += 1.0
		if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
			ez -= 1.0
		if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
			ez += 1.0
		dir = Vector3(ex, 0.0, ez)

	if dir.length() > 0.08:
		usando_caminho = false
		marker_clique.visible = false
		dir = dir.normalized()
		jogador.velocity.x = dir.x * 8.5
		jogador.velocity.z = dir.z * 8.5
		if absf(dir.x) > 0.05:
			heroi_sprite.flip_h = dir.x < 0.0
	elif usando_caminho and not nav_agent.is_navigation_finished():
		var prox := nav_agent.get_next_path_position()
		var dv := prox - jogador.position
		dv.y = 0.0
		if dv.length() > 0.25:
			dv = dv.normalized()
			jogador.velocity.x = dv.x * 8.2
			jogador.velocity.z = dv.z * 8.2
			if absf(dv.x) > 0.05:
				heroi_sprite.flip_h = dv.x < 0.0
		else:
			jogador.velocity.x = 0.0
			jogador.velocity.z = 0.0
	else:
		usando_caminho = false
		marker_clique.visible = false
		jogador.velocity.x = lerpf(jogador.velocity.x, 0.0, delta * 12.0)
		jogador.velocity.z = lerpf(jogador.velocity.z, 0.0, delta * 12.0)

	jogador.velocity.y -= 24.0 * delta
	jogador.move_and_slide()
	jogador.position.x = clampf(jogador.position.x, -HALF_MAPA, HALF_MAPA)
	jogador.position.z = clampf(jogador.position.z, -HALF_MAPA, HALF_MAPA)

	# A camera fica ao sul do jogador: z positivo o afasta da camera e mostra as costas.
	var vel_v := Vector2(jogador.velocity.x, jogador.velocity.z)
	var movendo := vel_v.length() > 0.4
	if movendo:
		if jogador.velocity.z > 1.0 and absf(jogador.velocity.z) >= absf(jogador.velocity.x) * 0.65:
			mostrando_costas = true
		elif jogador.velocity.z < -0.6 or absf(jogador.velocity.x) > 1.2:
			mostrando_costas = false

	if mostrando_costas:
		if heroi_sprite.texture != tex_costas:
			heroi_sprite.texture = tex_costas
			heroi_sprite.hframes = 4
			heroi_sprite.vframes = 1
			heroi_sprite.flip_h = false
			anim_t = 0.0
		if movendo:
			anim_t += delta * 8.0
			heroi_sprite.frame = int(anim_t) % 4
		else:
			heroi_sprite.frame = 0
	else:
		if heroi_sprite.texture != tex_frente:
			heroi_sprite.texture = tex_frente
			heroi_sprite.hframes = sheet_cols
			heroi_sprite.vframes = sheet_rows
			anim_t = 0.0
		var novo_anim := "correr" if movendo else "parado"
		if novo_anim != anim_nome:
			anim_nome = novo_anim
			anim_t = 0.0
		if anim_mapa.has(anim_nome):
			var cfg: Array = anim_mapa[anim_nome]
			anim_t += delta * float(cfg[2])
			heroi_sprite.frame = int(cfg[0]) * sheet_cols + (int(anim_t) % maxi(1, int(cfg[1])))

	if is_instance_valid(pas_moinho):
		pas_moinho.rotation.z += delta * 0.55
	npc_anim_t += delta
	for anim: Dictionary in npc_animacoes:
		var sprite: Sprite3D = anim["sprite"]
		var fase: float = anim["fase"]
		var respiracao := sin(npc_anim_t * 1.8 + fase)
		sprite.position.y = float(anim["base_y"]) + respiracao * 0.025
		sprite.scale = anim["base_scale"] * Vector3(1.0 - respiracao * 0.006, 1.0 + respiracao * 0.01, 1.0)
		if int(anim["frames"]) > 1:
			sprite.frame = int(npc_anim_t * 6.5 + fase) % int(anim["frames"])
	portal_cooldown = maxf(0.0, portal_cooldown - delta)

	# Detecta NPC proximo para conversa [E]
	var npc_perto: Dictionary = {}
	var menor_npc := 4.4
	for np in npcs_lista:
		var nd: Node3D = np["node"]
		var dn := jogador.position.distance_to(nd.position)
		if dn < menor_npc:
			menor_npc = dn
			npc_perto = np
	if npc_perto != npc_em_alcance:
		npc_em_alcance = npc_perto
		if npc_em_alcance.is_empty():
			dialogo_box.visible = false

	# Detecta o mob vivo mais proximo para exibir o prompt [F]
	var mais_perto: Dictionary = {}
	var menor_dist := 4.8
	for g in grupos_mobs:
		var m_node: Node3D = g["node"]
		if is_instance_valid(m_node):
			var d := jogador.position.distance_to(m_node.position)
			if d < menor_dist:
				menor_dist = d
				mais_perto = g
	if mais_perto != mob_em_alcance:
		mob_em_alcance = mais_perto
		_atualizar_prompt_batalha()

	# CameraRig segue suavemente + zoom com Scroll
	camera_rig.position = camera_rig.position.lerp(jogador.position, delta * 6.0)
	spring_arm.spring_length = lerpf(spring_arm.spring_length, zoom_alvo, delta * 8.0)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom_alvo = clampf(zoom_alvo - 1.5, 12.0, 20.0)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom_alvo = clampf(zoom_alvo + 1.5, 12.0, 20.0)
		elif event.button_index == MOUSE_BUTTON_LEFT and not modal_inv.visible:
			# Click-to-Move via RayCast3D + NavigationAgent3D
			var de := camera.project_ray_origin(event.position)
			var ate := de + camera.project_ray_normal(event.position) * 200.0
			var query := PhysicsRayQueryParameters3D.create(de, ate, 1)
			var hit := get_world_3d().direct_space_state.intersect_ray(query)
			if not hit.is_empty():
				var p: Vector3 = hit["position"]
				p.x = clampf(p.x, -HALF_MAPA, HALF_MAPA)
				p.z = clampf(p.z, -HALF_MAPA, HALF_MAPA)
				nav_agent.target_position = p
				usando_caminho = true
				marker_clique.position = p + Vector3(0, 0.08, 0)
				marker_clique.visible = true

func _unhandled_key_input(event: InputEvent) -> void:
	if not event.pressed or event.echo:
		return
	if event.keycode == KEY_I:
		modal_inv.visible = not modal_inv.visible
	elif event.keycode == KEY_B:
		modal_bestiario.visible = not modal_bestiario.visible
	elif event.keycode == KEY_E and not modal_inv.visible and not modal_bestiario.visible:
		_interagir_npc()
	elif event.keycode == KEY_M:
		_alternar_mobile()
	elif event.keycode == KEY_F and not modal_inv.visible and not modal_bestiario.visible:
		if not mob_em_alcance.is_empty():
			entrar_batalha()
	elif event.keycode == KEY_ESCAPE:
		if modal_bestiario.visible:
			modal_bestiario.visible = false
		elif modal_inv.visible:
			modal_inv.visible = false
		else:
			get_tree().change_scene_to_file("res://login.tscn")
