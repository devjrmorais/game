extends Node2D

# "projetil" (raio direcionado do boss ao jogador) ou "pilar" (raio vertical do ceu com aviso)
var tipo := "projetil"
var alvo_node: Node2D
var direcao := Vector2.LEFT
var velocidade := 520.0
var dano := 14
var tempo := 0.0
var aviso_dur := 0.72
var ativo_dur := 0.34
var vida_max := 2.4
var ja_acertou := false
var pontos := PackedVector2Array()
var semente_t := 0.0

func _ready() -> void:
	_recalcular_raio()

func _physics_process(delta: float) -> void:
	tempo += delta
	semente_t += delta
	if tipo == "projetil":
		position += direcao * velocidade * delta
		if semente_t >= 0.05:
			semente_t = 0.0
			_recalcular_raio()
		if is_instance_valid(alvo_node) and not ja_acertou:
			var centro_j := alvo_node.position + Vector2(0, -40)
			if position.distance_to(centro_j) < 34.0:
				ja_acertou = true
				alvo_node.levar_dano(dano)
				queue_free()
				return
		if tempo >= vida_max or position.x < -120 or position.x > 1400 or position.y < -360 or position.y > 820:
			queue_free()
	else:
		# Pilar de raio do ceu ate o chao
		if tempo >= aviso_dur and tempo < aviso_dur + ativo_dur:
			if semente_t >= 0.04:
				semente_t = 0.0
				_recalcular_raio()
			if is_instance_valid(alvo_node) and not ja_acertou:
				if absf(alvo_node.position.x - position.x) < 34.0 and alvo_node.position.y > -240 and alvo_node.position.y < 640:
					ja_acertou = true
					alvo_node.levar_dano(dano)
		elif tempo >= aviso_dur + ativo_dur:
			queue_free()
	queue_redraw()

func _recalcular_raio() -> void:
	pontos.clear()
	if tipo == "projetil":
		var perp := Vector2(-direcao.y, direcao.x)
		var comp := 68.0
		var segs := 6
		for i in segs + 1:
			var f := float(i) / float(segs)
			var base := -direcao * (comp * (1.0 - f))
			var off := 0.0 if (i == 0 or i == segs) else randf_range(-13.0, 13.0)
			pontos.append(base + perp * off)
	else:
		var y_top := -240.0 - position.y
		var y_bot := 625.0 - position.y
		var segs := 14
		for i in segs + 1:
			var f := float(i) / float(segs)
			var off := 0.0 if (i == 0 or i == segs) else randf_range(-20.0, 20.0)
			pontos.append(Vector2(off, lerpf(y_top, y_bot, f)))

func _draw() -> void:
	if tipo == "projetil":
		if pontos.size() >= 2:
			draw_polyline(pontos, Color(1.0, 0.14, 0.28, 0.45), 16.0)
			draw_polyline(pontos, Color(1.0, 0.30, 0.45, 0.92), 7.0)
			draw_polyline(pontos, Color(1.0, 0.94, 0.98, 1.0), 2.8)
		draw_circle(Vector2.ZERO, 15.0, Color(1.0, 0.18, 0.32, 0.55))
		draw_circle(Vector2.ZERO, 7.0, Color(1.0, 0.95, 0.98, 1.0))
	else:
		var y_top := -240.0 - position.y
		var y_bot := 625.0 - position.y
		if tempo < aviso_dur:
			var p := tempo / aviso_dur
			var alfa := 0.28 + 0.5 * p
			draw_line(Vector2(0, y_top), Vector2(0, y_bot), Color(1.0, 0.25, 0.35, alfa), 2.0 + 4.0 * p)
			draw_rect(Rect2(-28.0 * (1.0 - p * 0.3), y_bot - 12.0, 56.0 * (1.0 - p * 0.3), 12.0), Color(1.0, 0.2, 0.3, alfa))
		else:
			if pontos.size() >= 2:
				draw_polyline(pontos, Color(1.0, 0.12, 0.28, 0.40), 42.0)
				draw_polyline(pontos, Color(1.0, 0.32, 0.48, 0.90), 16.0)
				draw_polyline(pontos, Color(1.0, 0.96, 1.0, 1.0), 5.0)
			draw_circle(Vector2(0, y_bot), 36.0, Color(1.0, 0.28, 0.42, 0.65))
