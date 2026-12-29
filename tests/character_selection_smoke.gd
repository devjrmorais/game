extends Node

func _ready() -> void:
	call_deferred("_run")

func _run() -> void:
	var seletor := load("res://login.tscn").instantiate() as Control
	add_child(seletor)
	await get_tree().process_frame

	var cards: Dictionary = seletor.get("cards")
	if cards.size() != 4:
		push_error("A tela de seleção não mostrou os quatro heróis.")
		get_tree().quit(1)
		return

	var classes_esperadas := {
		"tigre": "gladiador",
		"dragao": "guerreiro",
		"lived": "mago",
		"aurora": "clerigo",
	}
	for personagem: String in classes_esperadas:
		seletor.call("_selecionar", personagem)
		if String(seletor.get("classe_selecionada")) != classes_esperadas[personagem]:
			push_error("A seleção não associou o papel correto a " + personagem)
			get_tree().quit(1)
			return
		EstadoJogo.definir_personagem(personagem)
		if EstadoJogo.classe_id != classes_esperadas[personagem]:
			push_error("Classe incorreta para " + personagem)
			get_tree().quit(1)
			return

	var heroi := load("res://scenes/CharacterBase.tscn").instantiate() as CharacterBody3D
	add_child(heroi)
	await get_tree().process_frame
	heroi.vida = 20
	heroi.call("_usar_especial")
	if heroi.vida != 70:
		push_error("A habilidade de suporte da Aurora não restaurou a vida esperada.")
		get_tree().quit(1)
		return

	var vila := load("res://scenes/World_01.tscn").instantiate() as Node3D
	add_child(vila)
	await get_tree().process_frame
	var npcs: Array = vila.get("npcs_lista")
	if npcs.size() != Bestiario.NPCS_LUNARIS.size():
		push_error("A vila não criou todos os NPCs.")
		get_tree().quit(1)
		return

	var rei: Node3D
	for npc: Dictionary in npcs:
		var id: String = npc["data"]["id"]
		var sprite := npc["node"].get_node_or_null("Sprite3D") as Sprite3D
		if sprite == null or sprite.texture == null or sprite.billboard != BaseMaterial3D.BILLBOARD_FIXED_Y:
			push_error("O NPC %s não está usando o visual em sprite dos heróis." % id)
			get_tree().quit(1)
			return
		if id == "rei_saga":
			rei = npc["node"]
			if sprite.texture.get_height() != 190 or sprite.hframes != 4 or sprite.vframes != 1:
				push_error("O sprite do rei não foi ajustado à pose sentada.")
				get_tree().quit(1)
				return

	if rei == null or rei.position.z != -42.8 or rei.position.y < 0.5:
		push_error("O Rei Saga não está sentado no trono.")
		get_tree().quit(1)
		return

	var jogador_world: CharacterBody3D = vila.get("jogador")
	var heroi_sprite: Sprite3D = vila.get("heroi_sprite")
	jogador_world.velocity = Vector3(0, 0, 7)
	vila.call("_physics_process", 1.0 / 60.0)
	if heroi_sprite.texture != vila.get("tex_costas") or heroi_sprite.hframes != 4 or heroi_sprite.vframes != 1:
		push_error("O herói não mostra a folha de costas ao se afastar da câmera.")
		get_tree().quit(1)
		return

	jogador_world.velocity = Vector3(0, 0, -7)
	vila.call("_physics_process", 1.0 / 60.0)
	var folha_frente: Texture2D = vila.get("tex_frente")
	if heroi_sprite.texture != folha_frente or heroi_sprite.hframes != int(folha_frente.get_width() / 320) or heroi_sprite.vframes != int(folha_frente.get_height() / 256):
		push_error("O herói não retorna à folha frontal ao caminhar em direção à câmera.")
		get_tree().quit(1)
		return

	get_tree().quit(0)
