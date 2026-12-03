extends RefCounted
## Dibujos caricaturizados de cada trofeo, hechos con polígonos y curvas.
## Se parecen a la forma de los trofeos reales, sin copiar logos ni marcas.
## Todo se dibuja en un rectángulo (coordenadas de 0 a 1 dentro de él).

const PLATA := Color(0.84, 0.87, 0.92)
const PLATA_OSCURA := Color(0.55, 0.6, 0.68)
const ORO := Color(0.96, 0.77, 0.26)
const ORO_OSCURO := Color(0.7, 0.5, 0.12)
const NEGRO := Color(0.12, 0.12, 0.15)
const MADERA := Color(0.45, 0.27, 0.13)
const BRILLO := Color(1, 1, 1, 0.75)

## Proporción ancho/alto de cada trofeo.
const PROPORCION := 0.8


static func dibujar(ci: CanvasItem, comp: String, r: Rect2) -> void:
	match comp:
		"champions":
			_champions(ci, r)
		"premier":
			_premier(ci, r)
		"fa_cup":
			_fa_cup(ci, r)
		"copa_liga":
			_copa_liga(ci, r)
		"championship":
			_championship(ci, r)
		"league_one":
			_league_one(ci, r)
		_:
			_generica(ci, r)


# ------------------------------------------------------------ Ayudas
static func _p(r: Rect2, x: float, y: float) -> Vector2:
	return r.position + Vector2(x * r.size.x, y * r.size.y)


static func _pts(r: Rect2, lista: Array) -> PackedVector2Array:
	var v := PackedVector2Array()
	for q in lista:
		v.append(_p(r, q[0], q[1]))
	return v


static func _borde(r: Rect2) -> float:
	return maxf(1.0, r.size.x * 0.025)


## Polígono relleno con borde oscuro (estilo dibujo animado).
static func _poly(ci: CanvasItem, r: Rect2, lista: Array, color: Color, borde: Color) -> void:
	var v := _pts(r, lista)
	ci.draw_colored_polygon(v, color)
	v.append(v[0])
	ci.draw_polyline(v, borde, _borde(r), true)


static func _elipse(ci: CanvasItem, r: Rect2, cx: float, cy: float, rx: float, ry: float, color: Color, borde: Color) -> void:
	var lista := []
	for i in 24:
		var a := TAU * i / 24.0
		lista.append([cx + cos(a) * rx, cy + sin(a) * ry])
	_poly(ci, r, lista, color, borde)


## Curva (cubic Bézier) gruesa: asas y orejas.
static func _asa(ci: CanvasItem, r: Rect2, a: Array, b: Array, c: Array, d: Array, color: Color, grosor: float, borde: Color) -> void:
	var v := PackedVector2Array()
	var p0 := _p(r, a[0], a[1])
	var p1 := _p(r, b[0], b[1])
	var p2 := _p(r, c[0], c[1])
	var p3 := _p(r, d[0], d[1])
	for i in 17:
		var t := i / 16.0
		var u := 1.0 - t
		v.append(p0 * u * u * u + p1 * 3.0 * u * u * t + p2 * 3.0 * u * t * t + p3 * t * t * t)
	var g := grosor * r.size.x
	ci.draw_polyline(v, borde, g + _borde(r) * 2.0, true)
	ci.draw_polyline(v, color, g, true)


static func _brillo(ci: CanvasItem, r: Rect2, a: Array, b: Array) -> void:
	ci.draw_line(_p(r, a[0], a[1]), _p(r, b[0], b[1]), BRILLO, maxf(1.0, r.size.x * 0.04), true)


## Asa doble (se dibuja a ambos lados, en espejo).
static func _asas(ci: CanvasItem, r: Rect2, a: Array, b: Array, c: Array, d: Array, color: Color, grosor: float, borde: Color) -> void:
	_asa(ci, r, a, b, c, d, color, grosor, borde)
	_asa(ci, r, [1 - a[0], a[1]], [1 - b[0], b[1]], [1 - c[0], c[1]], [1 - d[0], d[1]], color, grosor, borde)


# ------------------------------------------------------------ Trofeos
## Liga de Campeones: copa plateada alta con orejas enormes.
static func _champions(ci: CanvasItem, r: Rect2) -> void:
	_poly(ci, r, [[0.3, 0.88], [0.7, 0.88], [0.72, 1.0], [0.28, 1.0]], NEGRO, NEGRO)
	_asas(ci, r, [0.33, 0.16], [0.02, 0.08], [-0.02, 0.5], [0.42, 0.62], PLATA, 0.07, PLATA_OSCURA)
	_poly(ci, r, [[0.42, 0.88], [0.46, 0.6], [0.54, 0.6], [0.58, 0.88]], PLATA, PLATA_OSCURA)
	_elipse(ci, r, 0.5, 0.88, 0.2, 0.035, PLATA, PLATA_OSCURA)
	_poly(ci, r, [[0.3, 0.12], [0.7, 0.12], [0.68, 0.36], [0.58, 0.6], [0.42, 0.6], [0.32, 0.36]], PLATA, PLATA_OSCURA)
	_elipse(ci, r, 0.5, 0.12, 0.2, 0.035, PLATA.lightened(0.3), PLATA_OSCURA)
	_brillo(ci, r, [0.37, 0.18], [0.4, 0.42])


## Premier: copa plateada con tapa y corona dorada arriba.
static func _premier(ci: CanvasItem, r: Rect2) -> void:
	_poly(ci, r, [[0.26, 0.86], [0.74, 0.86], [0.76, 1.0], [0.24, 1.0]], NEGRO, NEGRO)
	_poly(ci, r, [[0.26, 0.82], [0.74, 0.82], [0.74, 0.87], [0.26, 0.87]], ORO, ORO_OSCURO)
	_asas(ci, r, [0.3, 0.38], [0.1, 0.34], [0.1, 0.58], [0.34, 0.6], PLATA, 0.06, PLATA_OSCURA)
	_poly(ci, r, [[0.44, 0.82], [0.46, 0.7], [0.54, 0.7], [0.56, 0.82]], PLATA, PLATA_OSCURA)
	_poly(ci, r, [[0.27, 0.32], [0.73, 0.32], [0.72, 0.52], [0.62, 0.7], [0.38, 0.7], [0.28, 0.52]], PLATA, PLATA_OSCURA)
	_elipse(ci, r, 0.5, 0.3, 0.24, 0.05, PLATA.lightened(0.3), PLATA_OSCURA)
	_poly(ci, r, [[0.36, 0.28], [0.36, 0.14], [0.43, 0.2], [0.5, 0.06], [0.57, 0.2], [0.64, 0.14], [0.64, 0.28]], ORO, ORO_OSCURO)
	_elipse(ci, r, 0.5, 0.06, 0.035, 0.03, Color(0.55, 0.15, 0.6), ORO_OSCURO)
	_elipse(ci, r, 0.36, 0.13, 0.025, 0.022, Color(0.85, 0.15, 0.25), ORO_OSCURO)
	_elipse(ci, r, 0.64, 0.13, 0.025, 0.022, Color(0.85, 0.15, 0.25), ORO_OSCURO)
	_brillo(ci, r, [0.34, 0.37], [0.37, 0.52])


## Copa FA: jarra plateada con asas curvas, tapa con figurita y cintas.
static func _fa_cup(ci: CanvasItem, r: Rect2) -> void:
	_poly(ci, r, [[0.32, 0.86], [0.68, 0.86], [0.7, 1.0], [0.3, 1.0]], NEGRO, NEGRO)
	_asas(ci, r, [0.35, 0.3], [0.08, 0.18], [0.12, 0.52], [0.4, 0.54], PLATA, 0.055, PLATA_OSCURA)
	# Cintas de colores colgando de las asas
	_poly(ci, r, [[0.16, 0.4], [0.24, 0.4], [0.26, 0.72], [0.2, 0.66], [0.14, 0.72]], Color(0.85, 0.15, 0.2), Color(0.5, 0.05, 0.1))
	_poly(ci, r, [[0.76, 0.4], [0.84, 0.4], [0.86, 0.72], [0.8, 0.66], [0.74, 0.72]], Color(0.95, 0.95, 0.97), PLATA_OSCURA)
	_poly(ci, r, [[0.44, 0.86], [0.47, 0.6], [0.53, 0.6], [0.56, 0.86]], PLATA, PLATA_OSCURA)
	_elipse(ci, r, 0.5, 0.86, 0.15, 0.03, PLATA, PLATA_OSCURA)
	_poly(ci, r, [[0.33, 0.26], [0.67, 0.26], [0.65, 0.42], [0.58, 0.6], [0.42, 0.6], [0.35, 0.42]], PLATA, PLATA_OSCURA)
	_elipse(ci, r, 0.5, 0.25, 0.19, 0.04, PLATA.lightened(0.3), PLATA_OSCURA)
	_elipse(ci, r, 0.5, 0.2, 0.12, 0.05, PLATA, PLATA_OSCURA)
	_poly(ci, r, [[0.48, 0.16], [0.48, 0.08], [0.52, 0.08], [0.52, 0.16]], PLATA, PLATA_OSCURA)
	_elipse(ci, r, 0.5, 0.06, 0.035, 0.03, PLATA, PLATA_OSCURA)
	_brillo(ci, r, [0.39, 0.3], [0.42, 0.48])


## Copa de la Liga: copa plateada ancha de tres asas, con tapa.
static func _copa_liga(ci: CanvasItem, r: Rect2) -> void:
	_poly(ci, r, [[0.3, 0.86], [0.7, 0.86], [0.72, 1.0], [0.28, 1.0]], NEGRO, NEGRO)
	_poly(ci, r, [[0.3, 0.84], [0.7, 0.84], [0.7, 0.88], [0.3, 0.88]], Color(0.15, 0.55, 0.3), NEGRO)
	_asas(ci, r, [0.28, 0.36], [0.06, 0.3], [0.08, 0.6], [0.36, 0.62], PLATA, 0.055, PLATA_OSCURA)
	_poly(ci, r, [[0.43, 0.84], [0.46, 0.66], [0.54, 0.66], [0.57, 0.84]], PLATA, PLATA_OSCURA)
	_poly(ci, r, [[0.25, 0.32], [0.75, 0.32], [0.7, 0.52], [0.6, 0.66], [0.4, 0.66], [0.3, 0.52]], PLATA, PLATA_OSCURA)
	# Tercera asa, de frente
	_asa(ci, r, [0.46, 0.36], [0.4, 0.46], [0.6, 0.46], [0.54, 0.36], PLATA.darkened(0.1), 0.04, PLATA_OSCURA)
	_elipse(ci, r, 0.5, 0.31, 0.25, 0.045, PLATA.lightened(0.3), PLATA_OSCURA)
	_poly(ci, r, [[0.36, 0.3], [0.4, 0.2], [0.6, 0.2], [0.64, 0.3]], PLATA, PLATA_OSCURA)
	_poly(ci, r, [[0.48, 0.2], [0.48, 0.12], [0.52, 0.12], [0.52, 0.2]], PLATA, PLATA_OSCURA)
	_elipse(ci, r, 0.5, 0.1, 0.045, 0.04, PLATA, PLATA_OSCURA)
	_brillo(ci, r, [0.32, 0.36], [0.35, 0.5])


## Championship: copa plateada redonda con dos asas de aro sobre base alta.
static func _championship(ci: CanvasItem, r: Rect2) -> void:
	_poly(ci, r, [[0.3, 0.72], [0.7, 0.72], [0.72, 1.0], [0.28, 1.0]], NEGRO, NEGRO)
	_poly(ci, r, [[0.29, 0.84], [0.71, 0.84], [0.715, 0.88], [0.285, 0.88]], ORO, ORO_OSCURO)
	_asas(ci, r, [0.32, 0.3], [0.08, 0.24], [0.08, 0.5], [0.34, 0.52], PLATA, 0.05, PLATA_OSCURA)
	_poly(ci, r, [[0.42, 0.72], [0.46, 0.58], [0.54, 0.58], [0.58, 0.72]], PLATA, PLATA_OSCURA)
	_poly(ci, r, [[0.3, 0.26], [0.7, 0.26], [0.7, 0.42], [0.6, 0.58], [0.4, 0.58], [0.3, 0.42]], PLATA, PLATA_OSCURA)
	_elipse(ci, r, 0.5, 0.25, 0.2, 0.04, PLATA.lightened(0.3), PLATA_OSCURA)
	_elipse(ci, r, 0.5, 0.21, 0.13, 0.06, PLATA, PLATA_OSCURA)
	_elipse(ci, r, 0.5, 0.12, 0.04, 0.04, PLATA, PLATA_OSCURA)
	_brillo(ci, r, [0.36, 0.3], [0.38, 0.46])


## League One: copa dorada más chica y estilizada, sobre base de madera.
static func _league_one(ci: CanvasItem, r: Rect2) -> void:
	_poly(ci, r, [[0.28, 0.84], [0.72, 0.84], [0.74, 1.0], [0.26, 1.0]], MADERA, MADERA.darkened(0.4))
	_asas(ci, r, [0.34, 0.24], [0.14, 0.2], [0.14, 0.46], [0.4, 0.5], ORO, 0.05, ORO_OSCURO)
	_poly(ci, r, [[0.44, 0.84], [0.47, 0.56], [0.53, 0.56], [0.56, 0.84]], ORO, ORO_OSCURO)
	_elipse(ci, r, 0.5, 0.84, 0.14, 0.03, ORO, ORO_OSCURO)
	_poly(ci, r, [[0.33, 0.18], [0.67, 0.18], [0.62, 0.42], [0.54, 0.56], [0.46, 0.56], [0.38, 0.42]], ORO, ORO_OSCURO)
	_elipse(ci, r, 0.5, 0.18, 0.17, 0.035, ORO.lightened(0.3), ORO_OSCURO)
	_brillo(ci, r, [0.4, 0.22], [0.43, 0.42])


## Cualquier otro título: copa dorada clásica.
static func _generica(ci: CanvasItem, r: Rect2) -> void:
	_poly(ci, r, [[0.26, 0.86], [0.74, 0.86], [0.74, 1.0], [0.26, 1.0]], ORO_OSCURO, ORO_OSCURO.darkened(0.3))
	_asas(ci, r, [0.3, 0.2], [0.06, 0.16], [0.08, 0.46], [0.36, 0.5], ORO, 0.06, ORO_OSCURO)
	_poly(ci, r, [[0.44, 0.86], [0.46, 0.6], [0.54, 0.6], [0.56, 0.86]], ORO, ORO_OSCURO)
	_poly(ci, r, [[0.24, 0.12], [0.76, 0.12], [0.7, 0.42], [0.56, 0.6], [0.44, 0.6], [0.3, 0.42]], ORO, ORO_OSCURO)
	_brillo(ci, r, [0.34, 0.18], [0.38, 0.42])
