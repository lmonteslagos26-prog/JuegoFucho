extends Control
## Copa dibujada con polígonos (no depende de emojis, que en la web pueden
## no verse). Sirve de icono y de imagen provisoria en la vitrina hasta que
## haya dibujos caricaturizados de cada trofeo.

@export var color: Color = Color(0.961, 0.773, 0.259)


func _draw() -> void:
	var w := size.x
	var h := size.y
	var oscuro := color.darkened(0.35)
	var g := maxf(2.0, w * 0.07)
	# Asas
	draw_arc(Vector2(w * 0.22, h * 0.3), w * 0.14, PI * 0.5, PI * 1.5, 16, oscuro, g)
	draw_arc(Vector2(w * 0.78, h * 0.3), w * 0.14, -PI * 0.5, PI * 0.5, 16, oscuro, g)
	# Copa
	var copa := PackedVector2Array([Vector2(w * 0.2, h * 0.1), Vector2(w * 0.8, h * 0.1),
		Vector2(w * 0.74, h * 0.42), Vector2(w * 0.56, h * 0.58), Vector2(w * 0.44, h * 0.58),
		Vector2(w * 0.26, h * 0.42)])
	draw_colored_polygon(copa, color)
	# Pie y base
	draw_rect(Rect2(w * 0.44, h * 0.56, w * 0.12, h * 0.2), color)
	draw_rect(Rect2(w * 0.3, h * 0.74, w * 0.4, h * 0.08), oscuro)
	draw_rect(Rect2(w * 0.24, h * 0.82, w * 0.52, h * 0.1), color)
	# Brillo
	draw_line(Vector2(w * 0.32, h * 0.16), Vector2(w * 0.36, h * 0.38), color.lightened(0.5), maxf(1.0, w * 0.04))
