extends Container
## El banco de suplentes de la pantalla Plantilla: acomoda las fichas en una
## grilla que siempre cabe en su espacio (sin scroll). Con pocos suplentes
## usa fichas grandes; con muchos, más columnas y fichas más chicas.

const SEPARACION := 6.0


func _notification(que: int) -> void:
	if que == NOTIFICATION_SORT_CHILDREN:
		_acomodar()


func _acomodar() -> void:
	var fichas: Array = get_children().filter(func(c): return c is Control and c.visible)
	var n := fichas.size()
	if n == 0:
		return
	var columnas := 2
	var ancho := 0.0
	var alto := 0.0
	while true:
		ancho = (size.x - SEPARACION * (columnas - 1)) / columnas
		alto = minf(ancho * 0.9, 104.0)
		var filas := ceili(float(n) / columnas)
		var total := filas * alto + (filas - 1) * SEPARACION
		if total <= size.y or columnas >= 5:
			if total > size.y:
				alto = maxf(30.0, (size.y - (filas - 1) * SEPARACION) / filas)
			break
		columnas += 1
	for k in n:
		var c: Control = fichas[k]
		var pos := Vector2((k % columnas) * (ancho + SEPARACION), (k / columnas) * (alto + SEPARACION))
		fit_child_in_rect(c, Rect2(pos, Vector2(ancho, alto)))
