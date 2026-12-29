extends SceneTree

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var arena: Node3D = load("res://arena.tscn").instantiate()
	root.add_child(arena)
	await process_frame

	var jogador: CharacterBody3D = arena.get_node("CharacterBase")
	if jogador.vida <= 0 or arena.vivos != 2:
		push_error("A arena nao iniciou com jogador vivo e dois inimigos.")
		quit(1)
		return

	jogador.vida = 10
	jogador._usar_carta(1)
	if jogador.vida != 35:
		push_error("A habilidade ativa de cura da carta nao foi aplicada.")
		quit(1)
		return

	jogador.dano_ataque = 1000
	var inimigos: Array = get_nodes_in_group("inimigos_3d")
	inimigos[0].global_position = jogador.global_position + Vector3(1.0, 0.0, 0.0)
	jogador._atacar()
	if arena.vivos != 1:
		push_error("Derrotar o primeiro inimigo nao atualizou a contagem.")
		quit(1)
		return

	inimigos = get_nodes_in_group("inimigos_3d")
	inimigos[0].global_position = jogador.global_position + Vector3(1.0, 0.0, 0.0)
	jogador._atacar()
	var chefes := get_nodes_in_group("boss_3d")
	if chefes.size() != 1:
		push_error("O chefe nao apareceu apos a derrota dos inimigos.")
		quit(1)
		return

	var inventario := root.get_node("Inventario")
	var cartas_antes: Array = inventario.get("colecao_cartas")
	var equipamentos_antes: Array = inventario.get("bolsa_equip")
	var total_cartas_antes := cartas_antes.size()
	var total_equipamentos_antes := equipamentos_antes.size()
	var chefe = chefes[0]
	chefe.receber_dano(1000)
	if chefe.fase != 2 or chefe.vidas_restantes != 1 or chefe.vida != 300:
		push_error("A transicao da segunda fase do chefe falhou.")
		quit(1)
		return
	chefe.receber_dano(1000)
	if not arena.jogo_encerrado or arena.boss_hud.visible:
		push_error("A vitoria nao encerrou a luta nem ocultou a barra do chefe.")
		quit(1)
		return
	if (inventario.get("colecao_cartas") as Array).size() <= total_cartas_antes or (inventario.get("bolsa_equip") as Array).size() <= total_equipamentos_antes:
		push_error("A recompensa do chefe nao foi adicionada ao inventario.")
		quit(1)
		return

	arena.queue_free()
	await process_frame
	quit(0)
