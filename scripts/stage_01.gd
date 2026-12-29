extends Node3D

const CharacterBaseScene := preload("res://scenes/CharacterBase.tscn")
const Monster3D = preload("res://scripts/monster_3d.gd")
const Boss3D = preload("res://scripts/boss_3d.gd")
const Ice3D = preload("res://scripts/ice_3d.gd")
const HudStage = preload("res://scripts/hud_stage.gd")

var jogador: Node3D
var camera: Camera3D
var hud: HudStage
var boss_atual: Node3D
var parallax_longe: Sprite3D
var vivos := 0
var boss_invocado := false
var chefe_encontro: Dictionary = {}

func _ready() -> void:
	_configurar_ambiente_e_luz()
	_configurar_camera_e_parallax()
	_construir_plataformas()

	jogador = CharacterBaseScene.instantiate()
	jogador.position = Vector3(-9.0, 0.05, 0.0)
	add_child(jogador)

	var bloco_gelo := Ice3D.new()
	bloco_gelo.tipo = "tijolo"
	bloco_gelo.jogador = jogador
	bloco_gelo.chao_y = 0.0
	bloco_gelo.position = Vector3(0.0, 5.2, 0.0)
	add_child(bloco_gelo)

	hud = HudStage.new()
	add_child(hud)
	hud.conectar_jogador(jogador)
	var cls_nome := String(EstadoJogo.classe_atual().get("nome", "Guerreiro"))
	jogador.pegou_gelo.connect(func(): hud.definir_aviso("Poder de Gelo! Z dispara um diamante — congele e pule sobre os monstros!"))

	if EstadoJogo.batalha_eh_chefe and not EstadoJogo.batalha_chefe_json.is_empty():
		chefe_encontro = EstadoJogo.batalha_chefe_json
		hud.definir_aviso("[%s] %s • Chefe Nv.%d (%s • Fraqueza: %s) — Z: Atacar | F: Especial | A/S/D: Cartas | I: Inventário" % [
			cls_nome,
			chefe_encontro.get("nome", "Chefe"),
			int(chefe_encontro.get("level", 1)),
			chefe_encontro.get("elemento", ""),
			chefe_encontro.get("fraqueza", "—"),
		])
		_invocar_boss(chefe_encontro)
	else:
		var mobs_spawn: Array = EstadoJogo.batalha_mobs_json.duplicate()
		if mobs_spawn.is_empty():
			# Fallback seguro: sorteia 2 monstros reais de Campos de Aurora do Bestiario JSON
			var pool := Bestiario.filtrar("Aurora", "Todos", EstadoJogo.nivel_batalha, "", 30)
			if pool.size() >= 2:
				pool.shuffle()
				mobs_spawn = [pool[0], pool[1]]
		var pos_list := [Vector3(6.8, 3.2, 0.0), Vector3(2.8, 0.05, 0.0), Vector3(8.5, 0.05, 0.0)]
		for i in range(mini(3, mobs_spawn.size())):
			var md: Dictionary = mobs_spawn[i]
			var arq := String(md.get("arquetipo", "Equilibrado"))
			var tp := "vento" if (arq == "Ágil" or arq == "Mágico") else "terra"
			_spawn_monstro(tp, pos_list[i], md)
		if vivos == 0:
			_spawn_monstro("vento", Vector3(6.8, 3.2, 0.0), {})
			_spawn_monstro("terra", Vector3(2.8, 0.05, 0.0), {})

		var sub_txt := "%s (%s)" % [EstadoJogo.submapa_aurora_nome, EstadoJogo.submapa_aurora_id]
		hud.definir_aviso("[%s] %s • %s (Nv.%d) — Z: Atacar | F: Especial | Shift: Dash | Espaço (2x): Pulo | A/S/D: Cartas | I: Inv." % [
			cls_nome, sub_txt, EstadoJogo.nome_batalha, EstadoJogo.nivel_batalha
		])

func _configurar_ambiente_e_luz() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("190d1e")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("e4c4d0")
	e.ambient_light_energy = 1.0
	env.environment = e
	add_child(env)

	var luz := DirectionalLight3D.new()
	luz.rotation_degrees = Vector3(-35.0, 22.0, 0.0)
	luz.light_energy = 1.15
	luz.shadow_enabled = false
	add_child(luz)

func _configurar_camera_e_parallax() -> void:
	camera = Camera3D.new()
	camera.fov = 33.0
	camera.position = Vector3(-1.2, 3.6, 20.5)
	camera.rotation_degrees = Vector3(-4.5, 0.0, 0.0)
	add_child(camera)

	var tex_fundo := preload("res://assets/fundo.png")
	parallax_longe = Sprite3D.new()
	parallax_longe.texture = tex_fundo
	parallax_longe.pixel_size = 0.032
	parallax_longe.position = Vector3(0.0, 7.6, -15.0)
	parallax_longe.shaded = false
	add_child(parallax_longe)

func _construir_plataformas() -> void:
	var chao_body := StaticBody3D.new()
	chao_body.collision_layer = 1
	chao_body.collision_mask = 0
	chao_body.position = Vector3(0.0, -0.8, 0.0)
	var chao_col := CollisionShape3D.new()
	var chao_bx := BoxShape3D.new()
	chao_bx.size = Vector3(34.0, 1.6, 5.4)
	chao_col.shape = chao_bx
	chao_body.add_child(chao_col)

	var chao_mi := MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(34.0, 1.6, 5.4)
	chao_mi.mesh = cm
	var cmat := StandardMaterial3D.new()
	cmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cmat.albedo_texture = preload("res://assets/textura_chao.png")
	cmat.uv1_scale = Vector3(5.0, 1.0, 1.0)
	chao_mi.material_override = cmat
	chao_body.add_child(chao_mi)
	add_child(chao_body)

	for px in [-14.0, 14.0]:
		var wall := StaticBody3D.new()
		wall.collision_layer = 1
		wall.collision_mask = 0
		wall.position = Vector3(px, 5.0, 0.0)
		var wc := CollisionShape3D.new()
		var wb := BoxShape3D.new()
		wb.size = Vector3(1.2, 14.0, 5.4)
		wc.shape = wb
		wall.add_child(wc)
		add_child(wall)

	var plats := [
		[Vector3(-7.6, 1.85, 0.0), 240],
		[Vector3(-0.2, 2.05, 0.0), 180],
		[Vector3(7.4, 1.85, 0.0), 240],
		[Vector3(-3.8, 3.85, 0.0), 200],
		[Vector3(4.0, 3.85, 0.0), 300],
		[Vector3(0.0, 5.65, 0.0), 200],
	]
	for p in plats:
		_criar_plataforma_arte(p[0], int(p[1]))

func _criar_plataforma_arte(pos: Vector3, largura_px: int) -> void:
	var px_size := 0.0195
	var larg_m := float(largura_px) * px_size
	var esp_m := 0.45

	var body := StaticBody3D.new()
	body.collision_layer = 2
	body.collision_mask = 0
	body.position = pos

	var col := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(larg_m, esp_m, 3.2)
	col.shape = bx
	col.position = Vector3(0.0, -esp_m * 0.5, 0.0)
	body.add_child(col)

	var sp := Sprite3D.new()
	var tex: Texture2D = load("res://assets/chao_%d.png" % largura_px)
	sp.texture = tex
	sp.pixel_size = px_size
	sp.shaded = false
	sp.double_sided = true
	sp.position = Vector3(0.0, -38.0 * px_size, 0.0)
	body.add_child(sp)
	add_child(body)

func _physics_process(delta: float) -> void:
	if is_instance_valid(jogador) and is_instance_valid(camera):
		var target_x := clampf(jogador.position.x, -4.0, 4.0)
		var target_y := clampf(jogador.position.y + 3.4, 3.5, 5.2)
		camera.position.x = lerpf(camera.position.x, target_x, delta * 5.0)
		camera.position.y = lerpf(camera.position.y, target_y, delta * 4.0)
		parallax_longe.position.x = camera.position.x * 0.72

func _spawn_monstro(tipo: String, pos: Vector3, dados_mob: Dictionary = {}) -> void:
	var m := Monster3D.new()
	m.tipo = tipo
	m.dados_mob = dados_mob
	m.alvo = jogador
	m.position = pos
	m.morreu.connect(_ao_morrer_mob)
	add_child(m)
	vivos += 1

func _ao_morrer_mob(tipo: String, dados_mob: Dictionary) -> void:
	var nivel := int(dados_mob.get("level", EstadoJogo.nivel_batalha))
	var res_carta: Dictionary
	if not dados_mob.is_empty():
		res_carta = Inventario.tentar_drop_carta_mob(dados_mob)
	else:
		res_carta = Inventario.tentar_drop_carta(tipo, nivel)
	var nome_equip := Inventario.conceder_drop_equip(tipo)
	var xp_ganho := int(dados_mob.get("xp", 12 + nivel * 8))
	var ouro_ganho := maxi(1, int(round(float(dados_mob.get("gold", 5 + nivel * 4)))))
	Inventario.ganhar_recompensa_xp_ouro(xp_ganho, ouro_ganho, 1)
	if Bestiario.quest_estagio == 1:
		Bestiario.mobs_derrotados_quest += 1
		if Bestiario.mobs_derrotados_quest >= 2:
			Bestiario.quest_estagio = 2
	vivos -= 1
	var mob_nome := String(dados_mob.get("nome", tipo))
	var hab := String(dados_mob.get("habilidade", ""))
	if bool(res_carta.get("somente_mvp", false)):
		hud.definir_aviso("%s (Nv.%d): Luz/Trevas = Somente MVP (0%) • [%s] | +%d XP +%d Ouro +1 Frag." % [mob_nome, nivel, nome_equip, xp_ganho, ouro_ganho])
	elif bool(res_carta["dropou"]):
		hud.mostrar_banner("★ CARTA DROPADA! [%s]" % res_carta["nome"], 2.8)
		hud.definir_aviso("%s (%.2f%%): CARTA [%s] + [%s] | +%d XP +%d Ouro +1 Frag." % [mob_nome, res_carta["chance_pct"], res_carta["nome"], nome_equip, xp_ganho, ouro_ganho])
	else:
		hud.definir_aviso("%s (Nv.%d): Sem carta (%.2f%%) • [%s]%s | +%d XP +%d Ouro" % [mob_nome, nivel, res_carta["chance_pct"], nome_equip, (" • Hab: " + hab) if hab != "" else "", xp_ganho, ouro_ganho])
	if vivos == 0 and not boss_invocado:
		# No submapa 5/6 aciona Slime Rei; 7-10 aciona Lobo Alfa de Bell; senao Cavaleiro dos Raios
		var chefe_auto := {}
		if EstadoJogo.submapa_aurora_id in ["AU05", "AU06"]:
			chefe_auto = Bestiario.obter_chefe("slime_rei")
		elif EstadoJogo.submapa_aurora_id in ["AU07", "AU08", "AU09", "AU10"]:
			chefe_auto = Bestiario.obter_chefe("lobo_alfa_bell")
		_invocar_boss(chefe_auto)

func _invocar_boss(dados_chefe: Dictionary = {}) -> void:
	boss_invocado = true
	chefe_encontro = dados_chefe
	boss_atual = Boss3D.new()
	boss_atual.dados_chefe = dados_chefe
	boss_atual.alvo = jogador
	boss_atual.position = Vector3(0.0, 7.2, 0.0)
	boss_atual.vida_alterada.connect(hud.atualizar_boss)
	boss_atual.mudou_fase.connect(func(f):
		hud.mostrar_banner("FASE %d — ELE RENASCEU EM FÚRIA!" % f, 2.8)
		hud.definir_aviso("Fase %d! Desvie dos ataques e finalize o chefe!" % f)
	)
	boss_atual.morreu_definitivo.connect(_ao_boss_morrer)
	add_child(boss_atual)
	hud.atualizar_boss(boss_atual.vida, boss_atual.vida_max, boss_atual.vidas_restantes, boss_atual.fase)
	var b_nome := String(boss_atual.nome).to_upper()
	var mec := String(dados_chefe.get("mecanicas", "Desvie dos raios e rasantes"))
	hud.mostrar_banner("CHEFE: %s!" % b_nome)
	hud.definir_aviso("%s (%dx fases) — %s" % [boss_atual.nome, boss_atual.vidas_restantes, mec])

func _ao_boss_morrer(_tipo: String) -> void:
	var nivel_boss := int(chefe_encontro.get("level", mini(50, maxi(1, EstadoJogo.nivel_batalha + 5))))
	var b_nome := String(chefe_encontro.get("nome", "Cavaleiro dos Raios"))
	var drop_c := String(chefe_encontro.get("drop_carta", ""))
	var res_carta: Dictionary = Inventario.tentar_drop_carta("boss", nivel_boss)
	if drop_c != "" and not Inventario.colecao_cartas_bestiario.has(drop_c):
		Inventario.colecao_cartas_bestiario.append(drop_c)
	var nome_equip := Inventario.conceder_drop_equip("boss")
	Inventario.ganhar_recompensa_xp_ouro(420 + nivel_boss * 20, 180 + nivel_boss * 10, 5)
	if Bestiario.quest_estagio == 2:
		Bestiario.quest_estagio = 3
	hud.mostrar_banner("VITÓRIA! %s DERROTADO!" % b_nome.to_upper(), 3.2)
	var msg_carta := drop_c if drop_c != "" else String(res_carta.get("nome", ""))
	hud.definir_aviso("%s (Nv.%d): [%s] + [%s] +5 Frag. Ether — R: novo | Esc: Aurora" % [b_nome, nivel_boss, msg_carta if msg_carta != "" else "Sem carta", nome_equip])

func _unhandled_key_input(event: InputEvent) -> void:
	if not event.pressed or event.echo:
		return
	if event.keycode == KEY_R:
		get_tree().reload_current_scene()
	elif event.keycode == KEY_ESCAPE:
		get_tree().change_scene_to_file("res://scenes/World_01.tscn")
