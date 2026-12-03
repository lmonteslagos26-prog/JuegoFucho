extends Control
## La cancha de la pantalla de tácticas: dibuja el césped y ubica las fichas
## de los 11 según la formación (x, y de 0 a 1; tu equipo ataca hacia arriba).

## Una posición [x, y] por cada ficha hija, en el mismo orden.
var posiciones: Array = []


func _ready() -> void:
	resized.connect(_ubicar)
	_ubicar()


func _ubicar() -> void:
	queue_redraw()
	var i := 0
	for hijo in get_children():
		if not hijo is Control or i >= posiciones.size():
			continue
		var p: Array = posiciones[i]
		hijo.size = tam_ficha()
		var medio: Vector2 = hijo.size / 2.0
		var centro := Vector2(p[0] * size.x, p[1] * size.y)
		centro.x = clampf(centro.x, medio.x + 4, size.x - medio.x - 4)
		centro.y = clampf(centro.y, medio.y + 4, size.y - medio.y - 4)
		hijo.position = centro - medio
		i += 1


## Tamaño de cada ficha según la cancha: caben 5 a lo ancho (línea de 5).
func tam_ficha() -> Vector2:
	var ancho := minf(size.x * 0.2, 124.0)
	var alto := minf(size.y * 0.105, ancho * 1.05)
	return Vector2(ancho, maxf(alto, 40.0))


func _draw() -> void:
	var verde := Color(0.13, 0.42, 0.22)
	draw_rect(Rect2(Vector2.ZERO, size), verde)
	var franjas := 10
	for k in range(0, franjas, 2):
		draw_rect(Rect2(0, k * size.y / franjas, size.x, size.y / franjas), Color(1, 1, 1, 0.04))
	var linea := Color(1, 1, 1, 0.45)
	var m := 10.0
	var c := Rect2(Vector2(m, m), size - Vector2(m, m) * 2)
	draw_rect(c, linea, false, 3)
	var centro := c.get_center()
	draw_line(Vector2(c.position.x, centro.y), Vector2(c.end.x, centro.y), linea, 3)
	draw_arc(centro, c.size.x * 0.15, 0, TAU, 48, linea, 3)
	for prop in [Vector2(0.6, 0.14), Vector2(0.3, 0.05)]:
		var ancho: float = c.size.x * prop.x
		var alto: float = c.size.y * prop.y
		var x := centro.x - ancho / 2
		draw_rect(Rect2(x, c.position.y, ancho, alto), linea, false, 3)
		draw_rect(Rect2(x, c.end.y - alto, ancho, alto), linea, false, 3)
