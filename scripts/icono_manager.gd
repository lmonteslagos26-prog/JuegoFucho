extends Control
## Mánager dibujado (cabeza, traje y corbata dorada): botón de
## "Tu carrera" en Inicio. La letra del juego no trae emojis.

@export var color: Color = Color(0.86, 0.89, 0.94)
@export var corbata: Color = Color(0.961, 0.773, 0.259)


func _draw() -> void:
	var w := size.x
	var h := size.y
	var oscuro := color.darkened(0.45)
	# Traje: hombros redondeados.
	var traje := PackedVector2Array()
	traje.append(Vector2(w * 0.1, h * 0.95))
	for i in range(0, 13):
		var a := PI + PI * i / 12.0
		traje.append(Vector2(w * 0.5 + cos(a) * w * 0.4, h * 0.78 + sin(a) * h * 0.3))
	traje.append(Vector2(w * 0.9, h * 0.95))
	draw_colored_polygon(traje, oscuro)
	# Camisa (V del cuello) y corbata.
	draw_colored_polygon(PackedVector2Array([Vector2(w * 0.38, h * 0.5), Vector2(w * 0.62, h * 0.5),
		Vector2(w * 0.5, h * 0.78)]), color)
	draw_colored_polygon(PackedVector2Array([Vector2(w * 0.46, h * 0.52), Vector2(w * 0.54, h * 0.52),
		Vector2(w * 0.57, h * 0.8), Vector2(w * 0.5, h * 0.9), Vector2(w * 0.43, h * 0.8)]), corbata)
	# Cabeza.
	draw_circle(Vector2(w * 0.5, h * 0.27), w * 0.19, color)
