extends Control
## Bandera chica dibujada con código (ver datos/paises.gd).
## Uso: var b = Bandera.new(); b.codigo = "ESP"

const Paises = preload("res://datos/paises.gd")

var codigo: String = "":
	set(valor):
		codigo = valor
		tooltip_text = Paises.nombre(valor)
		queue_redraw()


func _init() -> void:
	custom_minimum_size = Vector2(36, 24)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var w := size.x
	var h := size.y
	# Bandera de 3:2 centrada en el espacio que tiene.
	var alto := minf(h, w * 2.0 / 3.0)
	var ancho := alto * 1.5
	var o := Vector2((w - ancho) / 2.0, (h - alto) / 2.0)
	var datos: Array = Paises.PAISES.get(codigo, [])
	if datos.is_empty():
		draw_rect(Rect2(o, Vector2(ancho, alto)), Color(0.4, 0.4, 0.4))
	else:
		for capa in datos[1]:
			_capa(capa, o, ancho, alto)
	draw_rect(Rect2(o, Vector2(ancho, alto)), Color(0, 0, 0, 0.5), false, 1.0)


func _capa(c: Array, o: Vector2, w: float, h: float) -> void:
	match str(c[0]):
		"h":
			var colores: Array = c[1]
			var n := colores.size()
			for i in n:
				draw_rect(Rect2(o + Vector2(0, h * i / n), Vector2(w, h / n + 0.5)), Color(colores[i]))
		"v":
			var colores: Array = c[1]
			var n := colores.size()
			for i in n:
				draw_rect(Rect2(o + Vector2(w * i / n, 0), Vector2(w / n + 0.5, h)), Color(colores[i]))
		"cruz":
			var g: float = h * float(c[2])
			draw_rect(Rect2(o + Vector2((w - g) / 2.0, 0), Vector2(g, h)), Color(c[1]))
			draw_rect(Rect2(o + Vector2(0, (h - g) / 2.0), Vector2(w, g)), Color(c[1]))
		"nordica":
			var g: float = h * float(c[2])
			var x := w * 0.36
			draw_rect(Rect2(o + Vector2(x - g / 2.0, 0), Vector2(g, h)), Color(c[1]))
			draw_rect(Rect2(o + Vector2(0, (h - g) / 2.0), Vector2(w, g)), Color(c[1]))
		"aspa":
			var g: float = h * float(c[2])
			draw_line(o, o + Vector2(w, h), Color(c[1]), g)
			draw_line(o + Vector2(0, h), o + Vector2(w, 0), Color(c[1]), g)
		"circulo":
			draw_circle(o + Vector2(w * float(c[3]), h / 2.0), h * float(c[2]), Color(c[1]))
		"rombo":
			var m := h * 0.12
			draw_colored_polygon(PackedVector2Array([o + Vector2(w / 2.0, m), o + Vector2(w - m, h / 2.0),
				o + Vector2(w / 2.0, h - m), o + Vector2(m, h / 2.0)]), Color(c[1]))
		"triangulo":
			draw_colored_polygon(PackedVector2Array([o, o + Vector2(w * float(c[2]), h / 2.0),
				o + Vector2(0, h)]), Color(c[1]))
		"canton":
			draw_rect(Rect2(o, Vector2(w * 0.4, h * 0.54)), Color(c[1]))
		"cruz_chica":
			var g := h * 0.18
			var l := h * 0.6
			draw_rect(Rect2(o + Vector2((w - g) / 2.0, (h - l) / 2.0), Vector2(g, l)), Color(c[1]))
			draw_rect(Rect2(o + Vector2((w - l) / 2.0, (h - g) / 2.0), Vector2(l, g)), Color(c[1]))
