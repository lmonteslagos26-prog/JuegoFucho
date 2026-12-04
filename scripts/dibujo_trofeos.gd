extends RefCounted
## Dibujos caricaturizados de cada trofeo, hechos con polígonos y curvas:
## contorno oscuro grueso, volumen con degradé (luz a la izquierda, sombra a
## la derecha), un brillo y un destello. Cada uno tiene la forma reconocible
## del trofeo real, sin copiar logos ni marcas.
## Todo se dibuja en un rectángulo (coordenadas de 0 a 1 dentro de él).

const PLATA := Color(0.86, 0.89, 0.94)
const ORO := Color(0.98, 0.78, 0.25)
const NEGRO := Color(0.16, 0.17, 0.22)
const VERDE_PIEDRA := Color(0.1, 0.5, 0.36)
const MADERA := Color(0.55, 0.33, 0.16)
const ROJO := Color(0.88, 0.18, 0.22)
const AZUL := Color(0.2, 0.42, 0.85)
const MORADO := Color(0.5, 0.2, 0.65)
## Contorno de dibujo animado (igual para todo).
const CONTORNO := Color(0.08, 0.09, 0.14)

## Proporción ancho/alto de cada trofeo.
const PROPORCION := 0.8


static func dibujar(ci: CanvasItem, comp: String, r: Rect2) -> void:
	# Sombra en el piso.
	_elipse_plana(ci, r, 0.5, 0.985, 0.3, 0.025, Color(0, 0, 0, 0.35))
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
	return maxf(1.0, r.size.x * (0.026 if r.size.x > 120.0 else 0.022))


## Color con volumen según la x: más claro a la izquierda (donde pega la
## luz) y más oscuro a la derecha.
static func _luz(color: Color, x: float) -> Color:
	var t := clampf((x - 0.3) / 0.45, -1.0, 1.0)
	return color.lightened(-t * 0.35) if t < 0.0 else color.darkened(t * 0.38)


## Polígono relleno con degradé y contorno grueso (estilo dibujo animado).
static func _poly(ci: CanvasItem, r: Rect2, lista: Array, color: Color, plano := false) -> void:
	var v := _pts(r, lista)
	var colores := PackedColorArray()
	for q in lista:
		colores.append(color if plano else _luz(color, q[0]))
	ci.draw_polygon(v, colores)
	v.append(v[0])
	ci.draw_polyline(v, CONTORNO, _borde(r), true)


static func _puntos_elipse(cx: float, cy: float, rx: float, ry: float) -> Array:
	var lista := []
	for i in 28:
		var a := TAU * i / 28.0
		lista.append([cx + cos(a) * rx, cy + sin(a) * ry])
	return lista


static func _elipse(ci: CanvasItem, r: Rect2, cx: float, cy: float, rx: float, ry: float, color: Color, plano := false) -> void:
	_poly(ci, r, _puntos_elipse(cx, cy, rx, ry), color, plano)


static func _elipse_plana(ci: CanvasItem, r: Rect2, cx: float, cy: float, rx: float, ry: float, color: Color) -> void:
	ci.draw_colored_polygon(_pts(r, _puntos_elipse(cx, cy, rx, ry)), color)


## Curva (Bézier cúbica) gruesa con contorno: asas y orejas.
static func _asa(ci: CanvasItem, r: Rect2, a: Array, b: Array, c: Array, d: Array, color: Color, grosor: float) -> void:
	var v := PackedVector2Array()
	var p0 := _p(r, a[0], a[1])
	var p1 := _p(r, b[0], b[1])
	var p2 := _p(r, c[0], c[1])
	var p3 := _p(r, d[0], d[1])
	for i in 21:
		var t := i / 20.0
		var u := 1.0 - t
		v.append(p0 * u * u * u + p1 * 3.0 * u * u * t + p2 * 3.0 * u * t * t + p3 * t * t * t)
	var g := grosor * r.size.x
	ci.draw_polyline(v, CONTORNO, g + _borde(r) * 2.0, true)
	ci.draw_polyline(v, _luz(color, (a[0] + d[0]) / 2.0), g, true)
	# Reflejo fino a lo largo del asa.
	ci.draw_polyline(v, Color(1, 1, 1, 0.35), maxf(1.0, g * 0.3), true)


## Asa doble (se dibuja a ambos lados, en espejo).
static func _asas(ci: CanvasItem, r: Rect2, a: Array, b: Array, c: Array, d: Array, color: Color, grosor: float) -> void:
	_asa(ci, r, a, b, c, d, color, grosor)
	_asa(ci, r, [1 - a[0], a[1]], [1 - b[0], b[1]], [1 - c[0], c[1]], [1 - d[0], d[1]], color, grosor)


## Reflejo blanco curvo sobre el cuerpo.
static func _brillo(ci: CanvasItem, r: Rect2, a: Array, b: Array) -> void:
	var g := maxf(1.5, r.size.x * 0.05)
	ci.draw_line(_p(r, a[0], a[1]), _p(r, b[0], b[1]), Color(1, 1, 1, 0.8), g, true)
	ci.draw_circle(_p(r, a[0], a[1] - 0.045), g * 0.55, Color(1, 1, 1, 0.85))


## Destello de cuatro puntas.
static func _destello(ci: CanvasItem, r: Rect2, x: float, y: float, tam: float) -> void:
	var c := _p(r, x, y)
	var s := tam * r.size.x
	var v := PackedVector2Array([c + Vector2(0, -s), c + Vector2(s * 0.22, -s * 0.22), c + Vector2(s, 0),
		c + Vector2(s * 0.22, s * 0.22), c + Vector2(0, s), c + Vector2(-s * 0.22, s * 0.22),
		c + Vector2(-s, 0), c + Vector2(-s * 0.22, -s * 0.22)])
	ci.draw_colored_polygon(v, Color(1, 1, 1, 0.95))


## Base escalonada (dos bloques) con una placa.
static func _base(ci: CanvasItem, r: Rect2, arriba: float, ancho: float, color: Color, placa: Color) -> void:
	var a := ancho / 2.0
	_poly(ci, r, [[0.5 - a, 1.0], [0.5 + a, 1.0], [0.5 + a * 0.9, arriba + (1.0 - arriba) * 0.45],
		[0.5 - a * 0.9, arriba + (1.0 - arriba) * 0.45]], color)
	_poly(ci, r, [[0.5 - a * 0.85, arriba + (1.0 - arriba) * 0.45], [0.5 + a * 0.85, arriba + (1.0 - arriba) * 0.45],
		[0.5 + a * 0.7, arriba], [0.5 - a * 0.7, arriba]], color.darkened(0.08))
	var y0 := arriba + (1.0 - arriba) * 0.58
	_poly(ci, r, [[0.5 - a * 0.45, y0], [0.5 + a * 0.45, y0], [0.5 + a * 0.45, 0.94], [0.5 - a * 0.45, 0.94]], placa, true)


# ------------------------------------------------------------ Trofeos
## Liga de Campeones: plateada, alta y con las famosas "orejas" enormes que
## bajan del borde de la copa hasta el pie.
static func _champions(ci: CanvasItem, r: Rect2) -> void:
	_base(ci, r, 0.86, 0.46, NEGRO, PLATA.darkened(0.2))
	_asas(ci, r, [0.33, 0.12], [-0.06, 0.02], [-0.06, 0.62], [0.43, 0.74], PLATA, 0.085)
	_poly(ci, r, [[0.36, 0.87], [0.43, 0.64], [0.57, 0.64], [0.64, 0.87]], PLATA)
	_poly(ci, r, [[0.29, 0.1], [0.71, 0.1], [0.7, 0.3], [0.62, 0.5], [0.56, 0.64], [0.44, 0.64], [0.38, 0.5], [0.3, 0.3]], PLATA)
	_elipse(ci, r, 0.5, 0.1, 0.21, 0.04, PLATA.lightened(0.35), true)
	_elipse(ci, r, 0.5, 0.1, 0.16, 0.022, PLATA.darkened(0.35), true)
	# Anillo decorativo de estrellitas en la panza.
	for i in 5:
		var x := 0.38 + i * 0.06
		ci.draw_circle(_p(r, x, 0.36 + absf(i - 2) * 0.012), r.size.x * 0.016, Color(1, 1, 1, 0.9))
	_brillo(ci, r, [0.36, 0.17], [0.4, 0.42])
	_destello(ci, r, 0.75, 0.08, 0.07)


## Premier: copa plateada con tapa, corona dorada arriba, asas con cabeza
## de león y base de piedra verde.
static func _premier(ci: CanvasItem, r: Rect2) -> void:
	_base(ci, r, 0.84, 0.54, VERDE_PIEDRA, ORO)
	_poly(ci, r, [[0.42, 0.85], [0.45, 0.7], [0.55, 0.7], [0.58, 0.85]], PLATA)
	_elipse(ci, r, 0.5, 0.71, 0.08, 0.02, PLATA)
	_asas(ci, r, [0.3, 0.36], [0.06, 0.34], [0.07, 0.6], [0.34, 0.6], PLATA, 0.065)
	# Cabezas de león (bolitas doradas con melena) sobre las asas.
	for x in [0.11, 0.89]:
		_elipse(ci, r, x, 0.45, 0.075, 0.06, ORO, true)
		_elipse(ci, r, x, 0.455, 0.04, 0.032, ORO.lightened(0.35), true)
	_poly(ci, r, [[0.26, 0.32], [0.74, 0.32], [0.73, 0.5], [0.64, 0.66], [0.56, 0.71], [0.44, 0.71], [0.36, 0.66], [0.27, 0.5]], PLATA)
	_poly(ci, r, [[0.27, 0.42], [0.73, 0.42], [0.72, 0.47], [0.28, 0.47]], ORO)
	_elipse(ci, r, 0.5, 0.31, 0.25, 0.05, PLATA.lightened(0.3), true)
	# Corona
	_poly(ci, r, [[0.33, 0.3], [0.33, 0.13], [0.42, 0.2], [0.5, 0.04], [0.58, 0.2], [0.67, 0.13], [0.67, 0.3]], ORO)
	_poly(ci, r, [[0.33, 0.25], [0.67, 0.25], [0.67, 0.3], [0.33, 0.3]], ORO.darkened(0.15), true)
	_elipse(ci, r, 0.5, 0.045, 0.035, 0.03, MORADO, true)
	_elipse(ci, r, 0.33, 0.12, 0.026, 0.022, ROJO, true)
	_elipse(ci, r, 0.67, 0.12, 0.026, 0.022, ROJO, true)
	_elipse(ci, r, 0.5, 0.275, 0.03, 0.02, AZUL, true)
	_brillo(ci, r, [0.33, 0.39], [0.36, 0.58])
	_destello(ci, r, 0.78, 0.18, 0.06)


## Copa FA: la clásica copa de dos asas curvas, alta y con tapa con una
## figurita arriba, y cintas de colores colgando de las asas.
static func _fa_cup(ci: CanvasItem, r: Rect2) -> void:
	_base(ci, r, 0.88, 0.4, NEGRO, PLATA.darkened(0.2))
	_poly(ci, r, [[0.4, 0.89], [0.46, 0.62], [0.54, 0.62], [0.6, 0.89]], PLATA)
	_elipse(ci, r, 0.5, 0.79, 0.09, 0.02, PLATA)
	_asas(ci, r, [0.34, 0.3], [0.04, 0.14], [0.06, 0.56], [0.41, 0.56], PLATA, 0.06)
	# Cintas
	_poly(ci, r, [[0.11, 0.38], [0.21, 0.38], [0.24, 0.76], [0.16, 0.69], [0.09, 0.77]], ROJO)
	_poly(ci, r, [[0.79, 0.38], [0.89, 0.38], [0.91, 0.77], [0.84, 0.69], [0.76, 0.76]], Color(0.97, 0.97, 1.0))
	_poly(ci, r, [[0.32, 0.26], [0.68, 0.26], [0.67, 0.4], [0.6, 0.55], [0.54, 0.62], [0.46, 0.62], [0.4, 0.55], [0.33, 0.4]], PLATA)
	_elipse(ci, r, 0.5, 0.25, 0.2, 0.042, PLATA.lightened(0.3), true)
	# Tapa en cúpula y figurita
	_poly(ci, r, [[0.36, 0.24], [0.4, 0.17], [0.5, 0.14], [0.6, 0.17], [0.64, 0.24]], PLATA)
	_poly(ci, r, [[0.475, 0.15], [0.475, 0.08], [0.525, 0.08], [0.525, 0.15]], PLATA)
	_elipse(ci, r, 0.5, 0.06, 0.04, 0.035, PLATA)
	_brillo(ci, r, [0.38, 0.32], [0.41, 0.5])
	_destello(ci, r, 0.7, 0.1, 0.06)


## Copa de la Liga: copa plateada ancha de tres asas (una al frente),
## con tapa y una franja de color en la base.
static func _copa_liga(ci: CanvasItem, r: Rect2) -> void:
	_base(ci, r, 0.86, 0.48, NEGRO, Color(0.2, 0.7, 0.4))
	_poly(ci, r, [[0.41, 0.87], [0.46, 0.66], [0.54, 0.66], [0.59, 0.87]], PLATA)
	_asas(ci, r, [0.27, 0.36], [0.02, 0.3], [0.05, 0.62], [0.37, 0.64], PLATA, 0.06)
	_poly(ci, r, [[0.23, 0.32], [0.77, 0.32], [0.73, 0.5], [0.62, 0.64], [0.54, 0.67], [0.46, 0.67], [0.38, 0.64], [0.27, 0.5]], PLATA)
	# Tercera asa, de frente
	_asa(ci, r, [0.45, 0.37], [0.42, 0.47], [0.58, 0.47], [0.55, 0.37], PLATA.darkened(0.05), 0.035)
	_elipse(ci, r, 0.5, 0.31, 0.27, 0.05, PLATA.lightened(0.3), true)
	_poly(ci, r, [[0.34, 0.3], [0.39, 0.19], [0.61, 0.19], [0.66, 0.3]], PLATA)
	_poly(ci, r, [[0.475, 0.2], [0.475, 0.12], [0.525, 0.12], [0.525, 0.2]], PLATA)
	_elipse(ci, r, 0.5, 0.1, 0.05, 0.042, PLATA)
	_brillo(ci, r, [0.3, 0.37], [0.33, 0.5])
	_destello(ci, r, 0.76, 0.2, 0.06)


## Championship: copa plateada redonda con tapa alta y dos asas de aro,
## sobre una base alta con banda dorada.
static func _championship(ci: CanvasItem, r: Rect2) -> void:
	_base(ci, r, 0.74, 0.46, NEGRO, ORO)
	_poly(ci, r, [[0.42, 0.75], [0.46, 0.6], [0.54, 0.6], [0.58, 0.75]], PLATA)
	_asas(ci, r, [0.31, 0.3], [0.05, 0.22], [0.05, 0.52], [0.33, 0.52], PLATA, 0.055)
	_poly(ci, r, [[0.29, 0.27], [0.71, 0.27], [0.71, 0.42], [0.63, 0.55], [0.55, 0.6], [0.45, 0.6], [0.37, 0.55], [0.29, 0.42]], PLATA)
	_poly(ci, r, [[0.29, 0.35], [0.71, 0.35], [0.71, 0.39], [0.29, 0.39]], ORO)
	_elipse(ci, r, 0.5, 0.26, 0.21, 0.042, PLATA.lightened(0.3), true)
	_poly(ci, r, [[0.37, 0.25], [0.4, 0.16], [0.6, 0.16], [0.63, 0.25]], PLATA)
	_elipse(ci, r, 0.5, 0.15, 0.1, 0.03, PLATA)
	_elipse(ci, r, 0.5, 0.09, 0.045, 0.045, ORO)
	_brillo(ci, r, [0.35, 0.31], [0.37, 0.48])
	_destello(ci, r, 0.75, 0.14, 0.06)


## League One: copa dorada estilizada, de cáliz, sobre base de madera.
static func _league_one(ci: CanvasItem, r: Rect2) -> void:
	_base(ci, r, 0.84, 0.46, MADERA, ORO)
	_poly(ci, r, [[0.42, 0.85], [0.47, 0.55], [0.53, 0.55], [0.58, 0.85]], ORO)
	_elipse(ci, r, 0.5, 0.68, 0.07, 0.02, ORO)
	_asas(ci, r, [0.33, 0.22], [0.1, 0.16], [0.12, 0.46], [0.41, 0.5], ORO, 0.05)
	_poly(ci, r, [[0.3, 0.17], [0.7, 0.17], [0.66, 0.38], [0.57, 0.52], [0.53, 0.56], [0.47, 0.56], [0.43, 0.52], [0.34, 0.38]], ORO)
	_elipse(ci, r, 0.5, 0.17, 0.2, 0.04, ORO.lightened(0.3), true)
	_elipse(ci, r, 0.5, 0.17, 0.15, 0.022, ORO.darkened(0.35), true)
	_brillo(ci, r, [0.37, 0.24], [0.41, 0.42])
	_destello(ci, r, 0.74, 0.1, 0.06)


## Cualquier otro título: copa dorada clásica.
static func _generica(ci: CanvasItem, r: Rect2) -> void:
	_base(ci, r, 0.86, 0.5, MADERA, ORO)
	_asas(ci, r, [0.3, 0.2], [0.04, 0.16], [0.06, 0.48], [0.38, 0.52], ORO, 0.06)
	_poly(ci, r, [[0.42, 0.87], [0.46, 0.6], [0.54, 0.6], [0.58, 0.87]], ORO)
	_poly(ci, r, [[0.24, 0.12], [0.76, 0.12], [0.72, 0.38], [0.6, 0.56], [0.54, 0.6], [0.46, 0.6], [0.4, 0.56], [0.28, 0.38]], ORO)
	_elipse(ci, r, 0.5, 0.12, 0.26, 0.045, ORO.lightened(0.3), true)
	_brillo(ci, r, [0.34, 0.2], [0.38, 0.42])
	_destello(ci, r, 0.78, 0.1, 0.06)
