extends Control
## Escudo genérico dibujado con código: forma de escudo con los colores
## del club y sus 3 letras. No usa ningún escudo real.

var color1: Color = Color.WHITE
var color2: Color = Color.BLACK
var siglas: String = ""


func configurar(club: Dictionary) -> void:
	color1 = Color(str(club.get("color", "#FFFFFF")))
	color2 = Color(str(club.get("color2", "#000000")))
	siglas = str(club.get("corto", ""))
	custom_minimum_size = Vector2(86, 100)
	queue_redraw()


func _forma(ancho: float, alto: float, margen: float) -> PackedVector2Array:
	var puntos := PackedVector2Array()
	puntos.append(Vector2(margen, margen))
	puntos.append(Vector2(ancho - margen, margen))
	puntos.append(Vector2(ancho - margen, alto * 0.55))
	# Punta redondeada de abajo
	for i in range(1, 12):
		var t := i / 12.0
		var x := lerpf(ancho - margen, ancho / 2.0, t)
		var y := lerpf(alto * 0.55, alto - margen, sin(t * PI / 2.0))
		puntos.append(Vector2(x, y))
	for i in range(0, 12):
		var t := i / 12.0
		var x := lerpf(ancho / 2.0, margen, t)
		var y := lerpf(alto - margen, alto * 0.55, 1.0 - cos(t * PI / 2.0))
		puntos.append(Vector2(x, y))
	puntos.append(Vector2(margen, alto * 0.55))
	return puntos


func _draw() -> void:
	var w := size.x
	var h := size.y
	# Borde dorado y fondo con el color principal
	draw_colored_polygon(_forma(w, h, 0), Color(0.961, 0.773, 0.259))
	draw_colored_polygon(_forma(w, h, 4), color1)
	# Franja diagonal con el segundo color
	var franja := PackedVector2Array([
		Vector2(4, h * 0.30), Vector2(w - 4, h * 0.12),
		Vector2(w - 4, h * 0.30), Vector2(4, h * 0.48)])
	draw_colored_polygon(franja, color2)
	# Siglas en el centro, con el color que más contraste
	if h < 40:
		return
	var fuente := get_theme_default_font()
	var tam := int(clampf(h * 0.22, 8.0, 22.0))
	var texto_color := Color.BLACK if color1.get_luminance() > 0.6 else Color.WHITE
	var ancho_texto := fuente.get_string_size(siglas, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x
	draw_string(fuente, Vector2((w - ancho_texto) / 2.0, h * 0.72), siglas,
		HORIZONTAL_ALIGNMENT_LEFT, -1, tam, texto_color)
