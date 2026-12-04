extends Control
## Icono dibujado de un reto de la temporada (la letra del juego no trae
## emojis): escudo, rayo, arco, pelota, estrella, red o llama. Cumplido:
## dorado con un visto verde; pendiente: gris claro.

const DORADO := Color(0.961, 0.773, 0.259)
const GRIS := Color(0.72, 0.76, 0.82)
const VERDE := Color(0.45, 0.85, 0.5)

var tipo := "escudo"
var hecho := false


func _ready() -> void:
	resized.connect(queue_redraw)


func _draw() -> void:
	var w := size.x
	var h := size.y
	var c := Vector2(w, h) / 2.0
	var r := minf(w, h) * 0.42
	var color := DORADO if hecho else GRIS
	var fondo := Color(color, 0.14)
	draw_circle(c, r * 1.15, fondo)
	match tipo:
		"escudo":
			var pts := PackedVector2Array([c + Vector2(-r * 0.7, -r * 0.7), c + Vector2(r * 0.7, -r * 0.7),
				c + Vector2(r * 0.7, 0), c + Vector2(0, r * 0.85), c + Vector2(-r * 0.7, 0)])
			draw_colored_polygon(pts, color)
			draw_line(c + Vector2(0, -r * 0.55), c + Vector2(0, r * 0.6), fondo.darkened(0.6), 2.0)
		"rayo":
			draw_colored_polygon(PackedVector2Array([c + Vector2(r * 0.15, -r * 0.85), c + Vector2(-r * 0.5, r * 0.1),
				c + Vector2(-r * 0.05, r * 0.1), c + Vector2(-r * 0.2, r * 0.85), c + Vector2(r * 0.5, -r * 0.15),
				c + Vector2(r * 0.05, -r * 0.15)]), color)
		"arco":
			var g := maxf(2.0, r * 0.14)
			draw_line(c + Vector2(-r * 0.8, r * 0.5), c + Vector2(-r * 0.8, -r * 0.45), color, g)
			draw_line(c + Vector2(r * 0.8, r * 0.5), c + Vector2(r * 0.8, -r * 0.45), color, g)
			draw_line(c + Vector2(-r * 0.8, -r * 0.45), c + Vector2(r * 0.8, -r * 0.45), color, g)
			for i in range(1, 4):
				var x := -r * 0.8 + r * 1.6 * i / 4.0
				draw_line(c + Vector2(x, -r * 0.45), c + Vector2(x, r * 0.5), Color(color, 0.45), 1.5)
			draw_line(c + Vector2(-r * 0.8, r * 0.05), c + Vector2(r * 0.8, r * 0.05), Color(color, 0.45), 1.5)
			draw_arc(c + Vector2(0, r * 0.1), r * 0.28, 0, TAU, 20, color, 3.0)
		"pelota":
			_pelota(c, r * 0.75, color)
		"estrella":
			var pts := PackedVector2Array()
			for i in 10:
				var a := -PI / 2.0 + i * PI / 5.0
				pts.append(c + Vector2(cos(a), sin(a)) * (r * 0.85 if i % 2 == 0 else r * 0.38))
			draw_colored_polygon(pts, color)
		"red":
			var g := maxf(2.0, r * 0.12)
			draw_rect(Rect2(c + Vector2(-r * 0.8, -r * 0.55), Vector2(r * 1.6, r * 1.1)), Color(color, 0.25))
			for i in range(0, 5):
				var x := -r * 0.8 + r * 1.6 * i / 4.0
				draw_line(c + Vector2(x, -r * 0.55), c + Vector2(x, r * 0.55), Color(color, 0.5), 1.5)
			draw_rect(Rect2(c + Vector2(-r * 0.8, -r * 0.55), Vector2(r * 1.6, r * 1.1)), color, false, g)
			_pelota(c + Vector2(r * 0.2, r * 0.1), r * 0.32, color)
		"llama":
			var pts := PackedVector2Array()
			for i in 25:
				var t := i / 24.0
				var a := PI * 0.5 + t * TAU
				var rr := r * 0.55
				var p := Vector2(cos(a) * rr, sin(a) * rr * 0.9)
				# Punta arriba: estira la parte de arriba.
				if p.y < 0:
					p.y *= 1.6
					p.x *= 1.0 - (-p.y / (r * 1.6)) * 0.6
				pts.append(c + p + Vector2(0, r * 0.2))
			draw_colored_polygon(pts, color)
			draw_circle(c + Vector2(0, r * 0.38), r * 0.22, fondo.darkened(0.5))
	if hecho:
		var o := Vector2(w - r * 0.45, h - r * 0.45)
		draw_circle(o, r * 0.42, VERDE)
		draw_polyline(PackedVector2Array([o + Vector2(-r * 0.2, 0), o + Vector2(-r * 0.04, r * 0.17),
			o + Vector2(r * 0.22, -r * 0.16)]), Color(0.05, 0.15, 0.05), maxf(2.0, r * 0.1))


func _pelota(c: Vector2, r: float, color: Color) -> void:
	draw_circle(c, r, color)
	var oscuro := Color(0.1, 0.12, 0.16)
	var pts := PackedVector2Array()
	for i in 5:
		var a := -PI / 2.0 + i * TAU / 5.0
		pts.append(c + Vector2(cos(a), sin(a)) * r * 0.36)
	draw_colored_polygon(pts, oscuro)
	for i in 5:
		var a := -PI / 2.0 + i * TAU / 5.0
		draw_line(c + Vector2(cos(a), sin(a)) * r * 0.36, c + Vector2(cos(a), sin(a)) * r, oscuro, maxf(1.5, r * 0.08))
