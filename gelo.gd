extends Node2D

# "tijolo" (quebra com a espada), "item" (cai e pode ser pego) e "tiro" (diamante que congela)
var tipo := "tijolo"
var direcao := 1
var chao_y := -40.0
var vel_y := 0.0
var vida := 0.8
var jogador: Node2D

func _ready() -> void:
	if tipo == "tijolo":
		add_to_group("blocos")

func bater() -> void:
	var item = get_script().new()
	item.tipo = "item"
	item.jogador = jogador
	item.position = position
	item.vel_y = -260.0
	get_parent().add_child(item)
	remove_from_group("blocos")
	queue_free()

func _physics_process(delta: float) -> void:
	if tipo == "item":
		vel_y += 900.0 * delta
		position.y = minf(position.y + vel_y * delta, chao_y - 18.0)
		if position.distance_to(jogador.position + Vector2(0, -40)) < 55.0:
			jogador.ganhar_gelo()
			queue_free()
	elif tipo == "tiro":
		position.x += direcao * 650.0 * delta
		vida -= delta
		for m in get_tree().get_nodes_in_group("monstros"):
			var centro: Vector2 = m.position + Vector2(0, -35)
			if not m.congelado and absf(centro.x - position.x) < 50.0 and absf(centro.y - position.y) < 60.0:
				m.congelar()
				queue_free()
				return
		if vida <= 0.0:
			queue_free()

func _draw() -> void:
	if tipo == "tijolo":
		draw_rect(Rect2(-28, -28, 56, 56), Color("8c2f1c"))
		for y in [-28, -9, 10]:
			draw_line(Vector2(-28, y), Vector2(28, y), Color("ffb04a"), 2.0)
			var x := 0 if y == -9 else -12
			draw_line(Vector2(x, y), Vector2(x, y + 19), Color("ffb04a"), 2.0)
		draw_rect(Rect2(-28, -28, 56, 56), Color("2a0c08"), false, 3.0)
	else:
		var p := PackedVector2Array([Vector2(0, -18), Vector2(14, 0), Vector2(0, 18), Vector2(-14, 0)])
		draw_colored_polygon(p, Color("8fe8ff"))
		p.append(p[0])
		draw_polyline(p, Color.WHITE, 2.0)
