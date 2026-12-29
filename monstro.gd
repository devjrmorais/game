extends CharacterBody2D

signal morreu(tipo: String)

# vento = gárgula voadora; terra = lagarto rastejante
var tipo := "vento"
var alvo: Node2D
var vida := 60
var tempo := 0.0
var ocupado := 0.0
var congelado := false
var degelo := 0.0
var forma := CollisionShape2D.new()
var sprite := AnimatedSprite2D.new()

func _ready() -> void:
	add_to_group("monstros")
	collision_layer = 4
	collision_mask = 1 if tipo == "terra" else 0
	var caixa := RectangleShape2D.new()
	caixa.size = Vector2(90, 40) if tipo == "terra" else Vector2(70, 80)
	forma.shape = caixa
	forma.position.y = -caixa.size.y / 2
	add_child(forma)
	var folha: Texture2D = load("res://assets/%s.png" % ("lagarto" if tipo == "terra" else "gargula"))
	var anims: Array
	if tipo == "terra":
		anims = [["parado", 6, 6.0, true], ["mover", 8, 12.0, true], ["atacar", 3, 8.0, false], ["dano", 1, 4.0, false], ["morrer", 2, 4.0, false]]
	else:
		anims = [["parado", 5, 6.0, true], ["mover", 2, 5.0, true], ["atacar", 3, 8.0, false], ["dano", 1, 4.0, false], ["morrer", 3, 5.0, false]]
	var quadros := SpriteFrames.new()
	for linha in anims.size():
		var a: Array = anims[linha]
		quadros.add_animation(a[0])
		quadros.set_animation_speed(a[0], a[2])
		quadros.set_animation_loop(a[0], a[3])
		for i in int(a[1]):
			var recorte := AtlasTexture.new()
			recorte.atlas = folha
			recorte.region = Rect2(i * 320, linha * 220, 320, 220)
			quadros.add_frame(a[0], recorte)
	sprite.sprite_frames = quadros
	sprite.position.y = -102
	add_child(sprite)
	sprite.play("mover")

func _physics_process(delta: float) -> void:
	if vida <= 0:
		return
	if congelado:
		degelo -= delta
		if degelo <= 0.0:
			_descongelar()
		return
	tempo += delta
	ocupado -= delta
	modulate = modulate.lerp(Color.WHITE, delta * 8.0)
	var dx := alvo.position.x - position.x
	var direcao := signf(dx)
	if tipo == "terra":
		velocity.x = direcao * 75.0 if absf(dx) > 60.0 and ocupado <= 0.0 else 0.0
		velocity.y += 1500.0 * delta
	else:
		# paira acima do jogador e mergulha a cada poucos segundos
		var mergulho := fmod(tempo, 4.0) > 2.4
		var destino := alvo.position + Vector2(-direcao * 40.0, 0.0 if mergulho else -130.0)
		velocity = (destino - position).limit_length(1.0) * (220.0 if mergulho else 130.0)
	if absf(dx) > 8.0:
		# a folha do lagarto olha para a esquerda; a da gárgula, para a direita
		sprite.flip_h = (dx > 0.0) if tipo == "terra" else (dx < 0.0)
	move_and_slide()
	if absf(dx) < 75.0 and absf(alvo.position.y - position.y) < 50.0:
		if ocupado <= 0.0:
			ocupado = 0.9
			sprite.play("atacar")
			alvo.levar_dano(18 if tipo == "terra" else 10)
	if ocupado <= 0.0:
		sprite.play("mover" if tipo == "vento" or velocity.x != 0.0 else "parado")
	queue_redraw()

# congelado vira um degrau: entra na camada do mundo, pisável só por cima
func congelar() -> void:
	if vida <= 0:
		return
	congelado = true
	degelo = 8.0
	velocity = Vector2.ZERO
	forma.one_way_collision = true
	collision_layer = 5
	modulate = Color.WHITE
	sprite.modulate = Color(0.55, 0.85, 1.6)
	sprite.pause()
	queue_redraw()

func _descongelar() -> void:
	congelado = false
	forma.one_way_collision = false
	collision_layer = 4
	sprite.modulate = Color.WHITE
	sprite.play()
	queue_redraw()

func levar_dano(valor: int) -> void:
	if vida <= 0:
		return
	if congelado:
		_descongelar()
	vida -= valor
	modulate = Color(2.5, 2.5, 2.5)
	ocupado = 0.25
	sprite.play("dano")
	if vida <= 0:
		collision_layer = 0
		modulate = Color.WHITE
		remove_from_group("monstros")
		morreu.emit(tipo)
		queue_redraw()
		sprite.play("morrer")
		var queda := create_tween()
		if tipo == "vento":
			queda.tween_property(self, "position:y", 618.0, 0.35)
		queda.tween_interval(1.2)
		queda.tween_callback(queue_free)

func _draw() -> void:
	if congelado:
		var caixa: Vector2 = forma.shape.size
		draw_rect(Rect2(-caixa.x / 2, -caixa.y, caixa.x, caixa.y), Color(0.6, 0.9, 1.0, 0.35))
		draw_line(Vector2(-caixa.x / 2, -caixa.y), Vector2(caixa.x / 2, -caixa.y), Color.WHITE, 4.0)
	if vida > 0:
		var topo := -85.0 if tipo == "terra" else -130.0
		draw_rect(Rect2(-30, topo, vida, 6), Color("ff5d6c"))
