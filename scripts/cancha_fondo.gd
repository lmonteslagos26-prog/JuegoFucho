@tool
extends Control
## Dibuja una cancha de fútbol de fondo (franjas de césped y líneas).
## "@tool" hace que también se vea dentro del editor de Godot.

@export var color_franja := Color(1, 1, 1, 0.025)
@export var color_lineas := Color(1, 1, 1, 0.08)
@export var grosor := 4.0
@export var numero_franjas := 12


func _ready() -> void:
	resized.connect(queue_redraw)


func _draw() -> void:
	# Franjas del césped
	var alto_franja := size.y / numero_franjas
	for i in range(0, numero_franjas, 2):
		draw_rect(Rect2(0, i * alto_franja, size.x, alto_franja), color_franja)

	# Borde de la cancha
	var margen := 36.0
	var cancha := Rect2(Vector2(margen, margen), size - Vector2(margen, margen) * 2)
	draw_rect(cancha, color_lineas, false, grosor)

	# Línea y círculo central
	var centro := cancha.get_center()
	draw_line(Vector2(cancha.position.x, centro.y), Vector2(cancha.end.x, centro.y), color_lineas, grosor)
	draw_arc(centro, cancha.size.x * 0.2, 0, TAU, 64, color_lineas, grosor)

	# Áreas grandes y chicas, arriba y abajo
	for proporcion in [Vector2(0.6, 0.15), Vector2(0.3, 0.06)]:
		var ancho: float = cancha.size.x * proporcion.x
		var alto: float = cancha.size.y * proporcion.y
		var x := centro.x - ancho / 2
		draw_rect(Rect2(x, cancha.position.y, ancho, alto), color_lineas, false, grosor)
		draw_rect(Rect2(x, cancha.end.y - alto, ancho, alto), color_lineas, false, grosor)
