extends Control

var indice_toque := -1
var vetor := Vector2.ZERO
var acoes_ativas := {
	"mover_esquerda": false,
	"mover_direita": false,
	"mover_frente": false,
	"mover_fundo": false,
}

func _ready() -> void:
	custom_minimum_size = Vector2(160, 160)
	size = Vector2(160, 160)
	mouse_filter = Control.MOUSE_FILTER_STOP

func _exit_tree() -> void:
	for acao in acoes_ativas:
		if acoes_ativas[acao]:
			Input.action_release(acao)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and indice_toque == -1:
			indice_toque = event.index
			_atualizar_vetor(event.position)
			accept_event()
		elif not event.pressed and event.index == indice_toque:
			indice_toque = -1
			vetor = Vector2.ZERO
			_atualizar_acoes()
			queue_redraw()
			accept_event()
	elif event is InputEventScreenDrag and event.index == indice_toque:
		_atualizar_vetor(event.position)
		accept_event()

func _atualizar_vetor(pos: Vector2) -> void:
	var centro := size * 0.5
	var raio := minf(size.x, size.y) * 0.38
	vetor = (pos - centro) / raio
	if vetor.length() > 1.0:
		vetor = vetor.normalized()
	_atualizar_acoes()
	queue_redraw()

func _atualizar_acoes() -> void:
	_definir_acao("mover_esquerda", vetor.x < -0.32)
	_definir_acao("mover_direita", vetor.x > 0.32)
	_definir_acao("mover_frente", vetor.y < -0.32)
	_definir_acao("mover_fundo", vetor.y > 0.32)

func _definir_acao(acao: String, ativa: bool) -> void:
	if acoes_ativas[acao] == ativa:
		return
	acoes_ativas[acao] = ativa
	if ativa:
		Input.action_press(acao)
	else:
		Input.action_release(acao)

func _draw() -> void:
	var centro := size * 0.5
	var raio := minf(size.x, size.y) * 0.38
	draw_circle(centro, raio, Color(0.08, 0.07, 0.12, 0.56))
	draw_arc(centro, raio, 0.0, TAU, 48, Color(0.83, 0.78, 0.94, 0.78), 3.0)
	draw_circle(centro + vetor * raio, raio * 0.38, Color(0.71, 0.59, 0.92, 0.85))
