extends Control

## Troque o conteúdo abaixo da cortina enquanto a tela está preta.
signal enquadrado

@export var cortina: ColorRect
@export_range(0.1, 2.0, 0.01) var velocidade := 0.70
@export_range(0.0, 1.0, 0.01, "suffix:s") var pausa := 0.10
@export_range(0.1, 2.0, 0.01, "suffix:s") var duracao_zoom := 0.40
## Tempo real do último quadro, independente da velocidade da transição.
@export_range(0.0, 5.0, 0.05, "suffix:s") var pausa_final := 1.0
@export_range(0.0, 0.6, 0.01) var intensidade_stretch := 0.32
@export_range(0.0, 0.8, 0.01) var rastro := 0.46
@export var cinza := Color("c0c0c0")
@export_range(0.0, 0.3, 0.01, "suffix:s") var duracao_clarao := 0.05
@export_range(0.0, 1.0, 0.01, "suffix:s") var duracao_preto := 0.25
@export_range(0.05, 1.5, 0.01, "suffix:s") var duracao_entrada := 0.30

@onready var visao := get_node_or_null("Visao") as SubViewport
var em_curso := false
var _efeito := ShaderMaterial.new()


func _ready() -> void:
	_efeito.shader = preload("res://teste_zoom_monitor/mergulho.gdshader")
	material = _efeito


func iniciar(camera: Camera3D, vidro: MeshInstance3D, tamanho: Vector2, reduzir_flash: bool) -> void:
	if em_curso:
		return
	em_curso = true
	# O teste usa o SubViewport ao vivo. O menu fornece o quadro já congelado.
	if visao:
		await RenderingServer.frame_post_draw
		visao.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var resolucao := camera.get_viewport().get_visible_rect().size
	var centro := camera.unproject_position(vidro.global_position) / resolucao
	# O visor usa o plano XY local. Recorte por dentro da moldura, sem achatar a imagem.
	var recorte := 1.0
	for canto in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var p: Vector2 = canto * tamanho * 0.5
		var mundo := vidro.to_global(Vector3(p.x, p.y, 0.0))
		var distancia := (camera.unproject_position(mundo) / resolucao - centro).abs()
		recorte = minf(recorte, 2.0 * minf(distancia.x, distancia.y))

	_efeito.set_shader_parameter("foco", centro)
	_efeito.set_shader_parameter("recorte", recorte * 0.94)
	_efeito.set_shader_parameter("esticar", intensidade_stretch)
	_efeito.set_shader_parameter("rastro", rastro)
	_efeito.set_shader_parameter("cinza", cinza)
	_efeito.set_shader_parameter("reduzir_flash", reduzir_flash)
	var tween := create_tween().set_ignore_time_scale(true)
	tween.tween_interval(pausa / velocidade)
	tween.tween_method(_animar, 0.0, 1.0, duracao_zoom / velocidade)
	# Mantenha o visor enquadrado antes de cobrir a imagem com o clarão.
	tween.tween_interval(pausa_final)
	tween.tween_method(_clarear, 0.0, 1.0, 0.10 / velocidade)
	if not reduzir_flash:
		tween.tween_interval(duracao_clarao / velocidade)
	tween.tween_callback(_cortar)
	tween.tween_interval(duracao_preto / velocidade)
	await tween.finished
	if not visao:
		hide()
	enquadrado.emit()
	if not visao:
		# A troca remove a cena atual imediatamente e instala a próxima no fim do quadro.
		if get_tree().current_scene == null:
			await get_tree().scene_changed
		await RenderingServer.frame_post_draw
	var entrada := create_tween().set_ignore_time_scale(true)
	entrada.tween_property(cortina, "color:a", 0.0, duracao_entrada / velocidade).set_trans(Tween.TRANS_SINE)
	await entrada.finished
	cortina.hide()
	em_curso = false
	if not visao:
		get_parent().queue_free()


func _animar(t: float) -> void:
	_efeito.set_shader_parameter("progresso", t)


func _clarear(t: float) -> void:
	_efeito.set_shader_parameter("clarao", t)


func _cortar() -> void:
	cortina.color = Color.BLACK
	cortina.show()
	_animar(0.0)
	_clarear(0.0)


func voltar() -> void:
	visao.render_target_update_mode = SubViewport.UPDATE_ALWAYS
