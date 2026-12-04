extends RefCounted
## MONOS: los jugadores de las jugadas clave, dibujados en código. Son
## monitos simples y cabezones, de pie sobre la cancha, con la camiseta y el
## short del club y el número en el pecho o la espalda. Se animan solos:
##   - quieto: respira (sube y baja un poquito)
##   - corre: piernas y brazos alternados; se inclina hacia donde va
##   - patada (pase o tiro), barrida (entrada), estirada (portero),
##     tirado (quedó en el piso, con estrellitas) y festejo (brazos arriba)
## Cada jugador guarda su animación en su propio diccionario (clave "_ani").
## Las medidas van en "u" = el radio que antes tenía la ficha redonda: el
## cuerpo queda centrado donde estaba la ficha, así los toques no cambian.

const PIELES := [Color(0.98, 0.84, 0.70), Color(0.92, 0.74, 0.56), Color(0.78, 0.57, 0.40),
	Color(0.60, 0.42, 0.28), Color(0.42, 0.28, 0.19)]
const PELOS := [Color(0.13, 0.1, 0.08), Color(0.35, 0.22, 0.12), Color(0.85, 0.68, 0.32),
	Color(0.55, 0.28, 0.12), Color(0.08, 0.08, 0.08), Color(0.25, 0.16, 0.1)]
const CONTORNO := Color(0.08, 0.09, 0.12)
const BOTIN := Color(0.12, 0.12, 0.14)
const DURA_PATADA := 0.35
const DURA_BARRIDA := 0.55
## Los pies quedan este tanto (en u) debajo de donde iba la ficha.
const PIES := 0.75
## Tamaño del monito comparado con la ficha redonda de antes.
const TAMANO := 1.25


## Marca que el jugador hace una acción (se ve unos instantes).
## pose: "patada" o "barrida". hacia: dirección en la cancha (para la barrida).
static func accion(ent: Dictionary, pose: String, hacia := Vector2.ZERO) -> void:
	var a := _ani(ent)
	a.pose = pose
	a.pose_t = DURA_PATADA if pose == "patada" else DURA_BARRIDA
	a.pose_dur = a.pose_t
	if hacia != Vector2.ZERO:
		a.pose_lado = 1.0 if hacia.x >= 0.0 else -1.0


static func _ani(ent: Dictionary) -> Dictionary:
	if not ent.has("_ani"):
		var semilla := str(ent.get("nombre", "")).hash()
		if ent.has("e"):
			semilla = str(ent.e.j.get("id", semilla)).hash()
		ent["_ani"] = {"prev": ent.get("pos", Vector2.ZERO), "t": -1.0, "fase": randf() * TAU,
			"vel": Vector2.ZERO, "pose": "", "pose_t": 0.0, "pose_dur": 1.0, "pose_lado": 1.0,
			"piel": PIELES[absi(semilla) % PIELES.size()],
			"pelo": PELOS[absi(semilla / 7) % PELOS.size()],
			"peinado": absi(semilla / 31) % 3}
	return ent["_ani"]


## Dibuja al jugador en la pantalla (p = donde iba la ficha, u = su radio).
## o: camiseta, short, numero, mira (hacia dónde mira quieto, en la
## pantalla), escala (píxeles por metro), pose ("" = automática: quieto o
## corre), estirada (hacia dónde se tira el portero), portero (guantes).
## Corriendo de lado se ve de perfil (3/4); hacia arriba, de espalda.
static func dibujar(ci: CanvasItem, ent: Dictionary, p: Vector2, u: float, o: Dictionary) -> void:
	u *= TAMANO
	var a := _ani(ent)
	var ahora := Time.get_ticks_msec() / 1000.0
	var dt := clampf(ahora - a.t, 0.0, 0.1) if a.t >= 0.0 else 0.0
	a.t = ahora
	# La velocidad se mide en la pantalla (en metros por segundo).
	var pos: Vector2 = p / maxf(0.1, float(o.get("escala", u / 2.0)))
	if dt > 0.0:
		var v: Vector2 = (pos - a.prev) / dt
		if v.length() > 40.0:  # saltó de lugar (recibió un pase): no es correr
			v = Vector2.ZERO
		a.vel = a.vel.lerp(v, 1.0 - exp(-12.0 * dt))
	a.prev = pos
	var rapidez: float = a.vel.length()
	a.fase = fmod(a.fase + dt * (2.0 + minf(rapidez, 8.0) * 1.7), TAU)
	if a.pose_t > 0.0:
		a.pose_t = maxf(0.0, a.pose_t - dt)
	var pose: String = o.get("pose", "")
	if (pose == "" or pose == "tirado") and a.pose_t > 0.0:
		pose = a.pose
	# Hacia dónde mira: hacia donde corre, o quieto hacia donde ataca.
	# Arriba = de espalda; abajo = de frente; de lado = de perfil (cara corrida).
	var mira: Vector2 = a.vel if rapidez > 1.2 else o.get("mira", Vector2.UP)
	var de_espalda := false
	var cara := 0.0
	if absf(mira.y) > absf(mira.x) * 1.2:
		de_espalda = mira.y < 0.0
	else:
		cara = signf(mira.x)
	var d := {"u": u, "camiseta": o.camiseta, "short": o.short, "piel": a.piel, "pelo": a.pelo,
		"peinado": a.peinado, "numero": int(o.get("numero", 0)), "espalda": de_espalda, "cara": cara,
		"portero": o.get("portero", false), "fuente": o.get("fuente", null)}
	# Pose -> piernas, brazos, giro del cuerpo y salto.
	var corre := clampf((rapidez - 0.4) / 2.5, 0.0, 1.0)
	var paso := sin(a.fase) * corre
	d.pie_izq = Vector2(-0.3 + paso * 0.22 * cara, -absf(minf(paso, 0.0)) * 0.42)
	d.pie_der = Vector2(0.3 - paso * 0.22 * cara, -maxf(paso, 0.0) * 0.42)
	d.mano_izq = Vector2(-0.8 - absf(paso) * 0.08, -0.72 + paso * 0.38)
	d.mano_der = Vector2(0.8 + absf(paso) * 0.08, -0.72 - paso * 0.38)
	var giro := clampf(a.vel.x * 0.035, -0.2, 0.2)
	var salto := absf(sin(a.fase)) * 0.12 * corre + (1.0 - corre) * (sin(ahora * 2.6 + a.fase) * 0.025)
	var estrellas := false
	var progreso: float = 1.0 - a.pose_t / maxf(0.01, a.pose_dur)
	match pose:
		"patada":
			var lado: float = a.pose_lado
			var e := sin(progreso * PI)
			d.pie_der = Vector2(0.3 + 0.55 * e, -0.55 * e) if lado > 0 else d.pie_der
			d.pie_izq = Vector2(-0.3 - 0.55 * e, -0.55 * e) if lado < 0 else d.pie_izq
			d.mano_izq = Vector2(-0.95, -1.15)
			d.mano_der = Vector2(0.95, -1.15)
			giro = -0.22 * e * lado
		"barrida":
			var lado: float = a.pose_lado
			d.pie_der = Vector2(0.75, -0.1)
			d.pie_izq = Vector2(-0.1, -0.05)
			d.mano_izq = Vector2(-0.9, -1.0)
			d.mano_der = Vector2(0.5, -0.5)
			giro = 1.15 * lado * minf(1.0, progreso * 4.0)
			salto = -0.05
		"estirada":
			var hacia: Vector2 = o.get("estirada", Vector2.RIGHT)
			d.mano_izq = Vector2(-0.45, -2.35)
			d.mano_der = Vector2(0.45, -2.35)
			d.pie_izq = Vector2(-0.35, 0.0)
			d.pie_der = Vector2(0.35, 0.0)
			giro = atan2(hacia.x, -hacia.y) if hacia != Vector2.ZERO else 1.25
			salto = 0.25
		"tirado":
			d.mano_izq = Vector2(-1.0, -1.35)
			d.mano_der = Vector2(1.0, -1.35)
			d.pie_izq = Vector2(-0.45, 0.0)
			d.pie_der = Vector2(0.45, 0.0)
			giro = PI / 2.0 * (1.0 if int(a.peinado) % 2 == 0 else -1.0)
			salto = 0.0
			estrellas = true
		"festejo":
			var brinco := absf(sin(ahora * 7.0))
			d.mano_izq = Vector2(-0.75, -2.35)
			d.mano_der = Vector2(0.75, -2.35)
			salto = brinco * 0.35
	# Sombra en el piso (no sube con el salto).
	var pies := p + Vector2(0, PIES * u / TAMANO)
	_elipse(ci, pies + Vector2(0, 0.02 * u), Vector2(0.78, 0.26) * u, Color(0, 0, 0, 0.32))
	# El cuerpo gira desde los pies.
	ci.draw_set_transform(pies - Vector2(0, salto * u), giro)
	_cuerpo(ci, d, true)
	_cuerpo(ci, d, false)
	ci.draw_set_transform(Vector2.ZERO)
	if estrellas:
		for k in 3:
			var ang := ahora * 4.0 + k * TAU / 3.0
			var centro := pies + Vector2(cos(ang) * 0.9, -0.6 + sin(ang) * 0.3) * u
			_estrella(ci, centro, maxf(3.0, u * 0.18))


## Dibuja el monito con los pies en (0, 0). contorno = true dibuja solo la
## silueta un poco más gruesa en oscuro (el borde de dibujo animado).
static func _cuerpo(ci: CanvasItem, d: Dictionary, contorno: bool) -> void:
	var u: float = d.u
	var g := 0.13 * u if contorno else 0.0
	var oscuro: Color = CONTORNO
	var camiseta: Color = d.camiseta
	var short: Color = d.short
	var piel: Color = d.piel
	# Piernas (medias del color de la camiseta) y botines.
	for pie in [d.pie_izq, d.pie_der]:
		var cadera := Vector2(signf(pie.x) * 0.24, -0.5) * u
		var tobillo: Vector2 = pie * u + Vector2(0, -0.08 * u)
		ci.draw_line(cadera, tobillo, oscuro if contorno else piel, 0.3 * u + g * 2.0)
		if not contorno:
			ci.draw_line(cadera.lerp(tobillo, 0.45), tobillo, camiseta.darkened(0.08), 0.3 * u)
		_elipse(ci, tobillo + Vector2(signf(pie.x) * 0.06 * u, 0.04 * u),
			Vector2(0.2, 0.13) * u + Vector2(g, g), oscuro if contorno else BOTIN)
	# Short.
	_caja(ci, Rect2(Vector2(-0.48, -0.78) * u, Vector2(0.96, 0.36) * u), 0.12 * u, g, oscuro if contorno else short)
	# Brazos (manga corta y mano).
	for mano in [d.mano_izq, d.mano_der]:
		var hombro := Vector2(signf(mano.x) * 0.5, -1.38) * u
		var m: Vector2 = mano * u
		ci.draw_line(hombro, m, oscuro if contorno else piel, 0.24 * u + g * 2.0)
		if not contorno:
			ci.draw_line(hombro, hombro.lerp(m, 0.42), camiseta, 0.3 * u)
		ci.draw_circle(m, 0.15 * u + g, oscuro if contorno else (Color(0.95, 0.95, 0.95) if d.portero else piel))
	# Camiseta (con cuello o borde del segundo color).
	_caja(ci, Rect2(Vector2(-0.58, -1.5) * u, Vector2(1.16, 0.82) * u), 0.26 * u, g, oscuro if contorno else camiseta)
	if not contorno:
		ci.draw_rect(Rect2(Vector2(-0.58, -0.82) * u, Vector2(1.16, 0.1) * u), short.lerp(camiseta, 0.25))
		ci.draw_circle(Vector2(-0.3, -1.32) * u, 0.12 * u, Color(1, 1, 1, 0.16))
		if not d.espalda:
			_elipse(ci, Vector2(0, -1.47) * u, Vector2(0.2, 0.08) * u, short)
	# Cabeza (grande, estilo monito).
	var cabeza := Vector2(0, -2.02) * u
	var rc := 0.56 * u
	ci.draw_circle(cabeza, rc + g, oscuro if contorno else piel)
	if not contorno:
		_pelo(ci, d, cabeza, rc)
		if not d.espalda:
			# Cara: dos ojitos y una sonrisa chica (corrida si mira de lado).
			var c: float = d.cara
			var cc := cabeza + Vector2(c * 0.22, 0) * u
			ci.draw_circle(cc + Vector2(-0.2 + c * 0.06, 0.06) * u, 0.07 * u * (0.8 if c > 0 else 1.0), oscuro)
			ci.draw_circle(cc + Vector2(0.2 + c * 0.06, 0.06) * u, 0.07 * u * (0.8 if c < 0 else 1.0), oscuro)
			ci.draw_arc(cc + Vector2(c * 0.08, 0.2) * u, 0.13 * u, 0.3, PI - 0.3, 8, oscuro, maxf(1.0, 0.05 * u))
		_numero(ci, d, u)


static func _pelo(ci: CanvasItem, d: Dictionary, cabeza: Vector2, rc: float) -> void:
	var pelo: Color = d.pelo
	if d.espalda:
		# De espalda se ve casi toda la nuca con pelo.
		match int(d.peinado):
			0:
				ci.draw_circle(cabeza + Vector2(0, -0.08 * rc), rc * 0.94, pelo)
			1:
				ci.draw_circle(cabeza + Vector2(0, -0.2 * rc), rc * 0.86, pelo)
			_:
				ci.draw_circle(cabeza + Vector2(0, -0.02 * rc), rc * 0.98, pelo)
				ci.draw_circle(cabeza + Vector2(0, -0.98 * rc), rc * 0.3, pelo)  # moñito
		return
	if d.cara != 0.0:
		# De perfil: el pelo cubre arriba y la nuca (el lado de atrás).
		var c: float = d.cara
		var perfil := PackedVector2Array()
		for k in 15:
			var ang := lerpf(0.3 * PI, 1.15 * PI, k / 14.0)  # de la frente a la nuca
			perfil.append(cabeza + Vector2(cos(ang) * c, -sin(ang)) * rc * 1.03)
		perfil.append(cabeza + Vector2(-c * 0.1, 0.1) * rc)
		ci.draw_colored_polygon(perfil, pelo)
		return
	# De frente: un casquete arriba y el flequillo.
	var puntos := PackedVector2Array()
	var bajo := 0.15 if int(d.peinado) == 2 else -0.15
	for k in 15:
		var ang := lerpf(PI + bajo, TAU - bajo, k / 14.0)
		puntos.append(cabeza + Vector2(cos(ang), sin(ang)) * rc * 1.02)
	puntos.append(cabeza + Vector2(rc * 0.6, -rc * 0.3))
	puntos.append(cabeza + Vector2(-rc * 0.1, -rc * 0.4 if int(d.peinado) == 1 else -rc * 0.2))
	puntos.append(cabeza + Vector2(-rc * 0.7, -rc * 0.25))
	ci.draw_colored_polygon(puntos, pelo)
	if int(d.peinado) == 2:
		ci.draw_circle(cabeza + Vector2(0, -0.98 * rc), rc * 0.3, pelo)


static func _numero(ci: CanvasItem, d: Dictionary, u: float) -> void:
	if d.numero <= 0 or d.fuente == null:
		return
	var fuente: Font = d.fuente
	var tam := int(clampf(u * (0.66 if d.espalda else 0.46), 9, 26))
	var txt := str(d.numero)
	var ancho := fuente.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x
	var y := -1.05 if d.espalda else -1.0
	var corrido := 0.0 if d.espalda else (0.2 * u if d.cara == 0.0 else float(d.cara) * 0.12 * u)
	var base := Vector2(-ancho / 2.0 + corrido, y * u + tam * 0.36)
	var camiseta: Color = d.camiseta
	var claro := camiseta.get_luminance() > 0.6
	ci.draw_string_outline(fuente, base, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, maxi(2, int(tam / 5.0)),
		Color(1, 1, 1, 0.7) if claro else Color(0, 0, 0, 0.6))
	ci.draw_string(fuente, base, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, CONTORNO if claro else Color.WHITE)


static func _caja(ci: CanvasItem, rect: Rect2, radio: float, g: float, color: Color) -> void:
	var caja := StyleBoxFlat.new()
	caja.bg_color = color
	caja.set_corner_radius_all(int(radio + g))
	caja.anti_aliasing = true
	ci.draw_style_box(caja, rect.grow(g))


static func _elipse(ci: CanvasItem, centro: Vector2, radios: Vector2, color: Color) -> void:
	var puntos := PackedVector2Array()
	for k in 16:
		var ang := k * TAU / 16.0
		puntos.append(centro + Vector2(cos(ang) * radios.x, sin(ang) * radios.y))
	ci.draw_colored_polygon(puntos, color)


static func _estrella(ci: CanvasItem, c: Vector2, r: float) -> void:
	var puntos := PackedVector2Array()
	for k in 10:
		var ang := -PI / 2.0 + k * PI / 5.0
		puntos.append(c + Vector2(cos(ang), sin(ang)) * (r if k % 2 == 0 else r * 0.45))
	ci.draw_colored_polygon(puntos, Color(1.0, 0.86, 0.25))
