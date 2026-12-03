extends Container
## El banco de suplentes de la pantalla Plantilla: acomoda las fichas en una
## grilla que siempre cabe en su espacio (sin scroll), con fichas de tamaño
## normal que solo se achican si hay demasiados suplentes.

const SEPARACION := 6.0
const TAM := Vector2(80, 78)


func _notification(que: int) -> void:
	if que == NOTIFICATION_SORT_CHILDREN:
		_acomodar()


func _acomodar() -> void:
	var fichas: Array = get_children().filter(func(c): return c is Control and c.visible)
	var n := fichas.size()
	if n == 0:
		return
	# Fichas de tamaño normal (como las de la cancha); solo se achican si no caben.
	var ancho := TAM.x
	var alto := TAM.y
	var columnas := maxi(1, floori((size.x + SEPARACION) / (ancho + SEPARACION)))
	var filas := ceili(float(n) / columnas)
	var total := filas * alto + (filas - 1) * SEPARACION
	if total > size.y:
		var k := (size.y - (filas - 1) * SEPARACION) / (filas * alto)
		ancho *= k
		alto *= k
		columnas = maxi(1, floori((size.x + SEPARACION) / (ancho + SEPARACION)))
	for i in n:
		var c: Control = fichas[i]
		var pos := Vector2((i % columnas) * (ancho + SEPARACION), (i / columnas) * (alto + SEPARACION))
		fit_child_in_rect(c, Rect2(pos, Vector2(ancho, alto)))
