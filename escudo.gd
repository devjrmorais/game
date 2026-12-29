extends Node2D

const TEX_ESCUDO: Texture2D = preload("res://assets/escudo_projetil.png")

var direcao := 1
var dono: Node2D
var dano := 18
var tempo := 0.0
var voltando := false
var atingidos := {}
var sprite := Sprite2D.new()

func _ready() -> void:
	sprite.texture = TEX_ESCUDO
	sprite.scale = Vector2(0.58, 0.58)
	sprite.flip_h = direcao < 0
	add_child(sprite)

func _physics_process(delta: float) -> void:
	tempo += delta
	sprite.rotation += direcao * 10.0 * delta
	if tempo >= 0.42:
		voltando = true
	if not voltando:
		position.x += direcao * 560.0 * delta
	else:
		if not is_instance_valid(dono):
			queue_free()
			return
		var alvo_pos := dono.position + Vector2(0, -45)
		var delta_v := alvo_pos - position
		if delta_v.length() < 32.0 or tempo > 1.8:
			queue_free()
			return
		position += delta_v.normalized() * 680.0 * delta
	for m in get_tree().get_nodes_in_group("monstros"):
		if atingidos.has(m.get_instance_id()) and not voltando:
			continue
		var centro: Vector2 = m.position + Vector2(0, -35)
		if centro.distance_to(position) < 58.0:
			atingidos[m.get_instance_id()] = true
			m.levar_dano(9999 if m.congelado else dano)
			if not voltando:
				voltando = true
	for b in get_tree().get_nodes_in_group("blocos"):
		if b.position.distance_to(position) < 48.0:
			b.bater()
			voltando = true
