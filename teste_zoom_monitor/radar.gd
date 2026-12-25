extends Control

const CENTRO := Vector2(352, 198)
const BASE := Vector2(704, 396)
const CLARO := Color("dedede")
const FRACO := Color("adadad")
const ALVO := Color.WHITE
const FUNDO := Color("151515")
const CONTATOS := [Vector2(262, 228), Vector2(318, 105), Vector2(405, 296)]

var tempo := 0.0


func _process(delta: float) -> void:
	if not visible:
		return
	tempo += delta
	queue_redraw()


func _texto(x: float, y: float, frase: String, cor: Color) -> void:
	draw_string(ThemeDB.fallback_font, Vector2(x, y), frase, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, cor)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), FUNDO)
	var escala := minf(size.x / BASE.x, size.y / BASE.y)
	draw_set_transform((size - BASE * escala) * 0.5, 0.0, Vector2.ONE * escala)
	for x in range(0, 705, 32):
		draw_line(Vector2(x, 0), Vector2(x, 396), Color(CLARO, 0.08))
	for y in range(6, 396, 32):
		draw_line(Vector2(0, y), Vector2(704, y), Color(CLARO, 0.08))

	# Varredura da missão simulada.
	var angulo := tempo * 1.9
	for i in range(44):
		var a := angulo - i * 0.025
		var fatia := PackedVector2Array([
			CENTRO,
			CENTRO + Vector2.from_angle(a) * 156,
			CENTRO + Vector2.from_angle(a - 0.026) * 156
		])
		draw_colored_polygon(fatia, Color(CLARO, 0.32 * (1.0 - i / 44.0)))
	draw_line(CENTRO, CENTRO + Vector2.from_angle(angulo) * 156, CLARO, 2, true)
	for raio in [39, 78, 117, 156]:
		draw_arc(CENTRO, raio, 0, TAU, 128, Color(CLARO, 0.33), 1, true)
	for i in range(72):
		var eixo := Vector2.from_angle(i * TAU / 72.0)
		var comprimento := 10 if i % 6 == 0 else 4
		draw_line(CENTRO + eixo * 160, CENTRO + eixo * (160 + comprimento), FRACO, 1, true)
	draw_line(Vector2(168, 198), Vector2(536, 198), Color(CLARO, 0.32))
	draw_line(Vector2(352, 18), Vector2(352, 378), Color(CLARO, 0.32))
	draw_circle(CENTRO, 4, CLARO)
	for ponto in CONTATOS:
		draw_circle(ponto, 8, Color(CLARO, 0.14))
		draw_circle(ponto, 3, CLARO)

	var sinal := Vector2(446, 139)
	var fase := fmod(tempo, 1.0)
	draw_arc(sinal, 7 + fase * 21, 0, TAU, 48, Color(ALVO, 1.0 - fase), 2, true)
	draw_rect(Rect2(sinal - Vector2(4, 4), Vector2(8, 8)), ALVO)
	draw_line(sinal + Vector2(10, -10), Vector2(507, 78), ALVO, 1, true)
	draw_line(Vector2(507, 78), Vector2(593, 78), ALVO)
	_texto(516, 70, "SINAL  01", ALVO)
	_texto(22, 32, "SETOR   /   07", CLARO)
	_texto(22, 54, "VARREDURA", FRACO)
	_texto(583, 32, "AO VIVO   %02d" % (int(tempo) % 60), CLARO)
	for i in range(18):
		var altura := 5.0 + 24.0 * absf(sin(i * 1.67 + tempo * 3.0) * cos(tempo + i))
		draw_rect(Rect2(24 + i * 6, 324 - altura, 3, altura), FRACO)
	for y in range(0, 396, 4):
		draw_rect(Rect2(0, y, 704, 1), Color(0, 0, 0, 0.10))
	_texto(22, 374, "MISSÃO INICIADA", CLARO)
	_texto(432, 374, "ESPAÇO   REPETIR       ESC   VOLTAR", FRACO)
