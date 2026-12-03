extends Control
## JUGADA CLAVE: una ocasión de gol que juegas tú, en una cancha vista desde
## arriba (atacas hacia el arco de arriba).
##   - Toca a un compañero: le pasas la pelota.
##   - Arrastra al que tiene la pelota (como una honda): sale regateando
##     hacia el lado contrario de donde arrastras.
##   - Desliza el dedo hacia el arco: tiro (más rápido = más fuerte).
## Qué tan bien salen los pases, regates y tiros depende de los atributos
## de cada jugador, su energía, si juega en su puesto, el esfuerzo y la
## formación (que decide dónde está cada uno). Los rivales por ahora son
## simples: presiona el más cercano y el resto se mueve poco.
## Al terminar avisa con "terminada" ({gol, goleador, asistente, texto}).

signal terminada(resultado: Dictionary)

const JA = preload("res://datos/jugadas.gd")
const T = preload("res://datos/tacticas.gd")

const ANCHO := 68.0  # ancho de la cancha (m)
const FONDO := 54.0  # cuánto se ve hacia atrás desde la línea de gol (m)
const PALO_IZQ := 30.34
const PALO_DER := 37.66
const RADIO_JUGADOR := 1.4
const CESPED := Color(0.16, 0.45, 0.24)
const CESPED_CLARO := Color(0.18, 0.49, 0.26)
const LINEAS := Color(1, 1, 1, 0.75)
const DORADO := Color(0.961, 0.773, 0.259)

## "espera" (sin jugada), "listo", "pase", "regate", "tiro", "fin"
var estado := "espera"
var tuyos: Array = []  # {pos, casa, e, nombre}
var rivales: Array = []  # {pos, casa, e, por, aturdido}
var portero: Dictionary = {}
var con_pelota := -1  # índice en tuyos
var pelota := Vector2(34, 30)
var tiempo := 0.0
var _esfuerzo_tuyo := 0.0
var _esfuerzo_rival := 0.0
var _color_tuyo := Color.WHITE
var _borde_tuyo := Color.BLACK
var _color_rival := Color.BLACK
var _borde_rival := Color.WHITE
var _ultimo_pasador := ""
var _mensaje := ""
var _mensaje_t := 0.0
var _resultado := {}
## Lo que hizo cada jugador en esta jugada (id -> puntos de nota): pases,
## regates y tiros. Lo usa la nota del partido (Juego._poner_notas).
var acciones := {}
const NOTA_ACCION := {"pase": 0.06, "pase_malo": -0.12, "regate": 0.15, "aguanta": 0.05,
	"robo": -0.12, "tiro_al_arco": 0.08, "tiro_afuera": -0.06, "tiempo": -0.05}
var _fin_t := 0.0
# Animaciones de la pelota (pase y tiro)
var _vuelo_desde := Vector2.ZERO
var _vuelo_hasta := Vector2.ZERO
var _vuelo_t := 0.0
var _vuelo_dur := 1.0
var _al_llegar := Callable()
# Regate
var _regate_destino := Vector2.ZERO
# Toques
var _toque_inicio := Vector2.ZERO
var _toque_ahora := Vector2.ZERO
var _toque_tiempo := 0.0
var _tocando := false
var _arrastrando := false
var _receptor := -1


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	resized.connect(queue_redraw)


# ================================================================ PREPARAR

## Arma una jugada nueva con tu equipo y el rival del partido
## (equipos de tacticas.equipo_del_partido) y la empieza.
func empezar(eq_tuyo: Dictionary, eq_rival: Dictionary, color_tuyo: Array, color_rival: Array) -> void:
	_color_tuyo = color_tuyo[0]
	_borde_tuyo = color_tuyo[1]
	_color_rival = color_rival[0]
	_borde_rival = color_rival[1]
	if _color_tuyo.is_equal_approx(_color_rival) or _distancia_color(_color_tuyo, _color_rival) < 0.35:
		_color_rival = Color(0.95, 0.95, 0.95) if _color_tuyo.get_luminance() < 0.5 else Color(0.12, 0.12, 0.16)
		_borde_rival = Color(0.1, 0.1, 0.1) if _color_tuyo.get_luminance() < 0.5 else Color(0.9, 0.9, 0.9)
	_esfuerzo_tuyo = float(T.ESFUERZO[int(eq_tuyo.plan.esfuerzo)].puntos)
	_esfuerzo_rival = float(T.ESFUERZO[int(eq_rival.plan.esfuerzo)].puntos)
	var form_t: Array = Juego.tacticas.formacion(eq_tuyo.plan.formacion).lugares
	var form_r: Array = Juego.tacticas.formacion(eq_rival.plan.formacion).lugares
	# Cada jugada empieza un poco distinta: el bloque se corre de lado y de fondo.
	var corrida := Vector2(randf_range(-9.0, 9.0), randf_range(-3.0, 6.0))
	tuyos = []
	var cuantos := 5 + int(eq_tuyo.plan.estilo)  # defensivo 5, balanceado 6, ofensivo 7
	var candidatos := []
	for i in eq_tuyo.a.size():
		var e: Dictionary = eq_tuyo.a[i]
		if e.rol == "POR":
			continue
		var lugar: Array = _lugar_de(form_t, e.rol, i)
		candidatos.append({"e": e, "y": float(lugar[2]), "x": float(lugar[1])})
	candidatos.sort_custom(func(a, b): return a.y < b.y)
	for c in candidatos.slice(0, cuantos):
		var pos := Vector2(c.x * ANCHO, 5.0 + c.y * 56.0) + corrida \
			+ Vector2(randf_range(-2.5, 2.5), randf_range(-2.0, 2.0))
		pos = _dentro(pos)
		tuyos.append({"pos": pos, "casa": pos, "e": c.e, "nombre": _apellido(str(c.e.j.nombre))})
	# Quién arranca con la pelota: un medio o delantero, entre 18 y 38 m del arco.
	var opciones := []
	for i in tuyos.size():
		if tuyos[i].pos.y > 16.0 and tuyos[i].pos.y < 40.0:
			opciones.append(i)
	con_pelota = opciones.pick_random() if not opciones.is_empty() else tuyos.size() - 1
	if tuyos.is_empty():
		_terminar(false, "Sin jugadores para la jugada")
		return
	# Rivales: sus defensas y medios (espejados) y el portero.
	rivales = []
	portero = {}
	for i in eq_rival.a.size():
		var e: Dictionary = eq_rival.a[i]
		var lugar: Array = _lugar_de(form_r, e.rol, i)
		if e.rol == "POR":
			portero = {"pos": Vector2(34, 1.2), "casa": Vector2(34, 1.2), "e": e, "por": true, "aturdido": 0.0}
			continue
		if float(lugar[2]) < 0.45 or rivales.size() >= 7:
			continue
		var pos := Vector2((1.0 - float(lugar[1])) * ANCHO, (1.0 - float(lugar[2])) * 62.0 - 2.0)
		pos.x += corrida.x * 0.6
		pos += Vector2(randf_range(-1.5, 1.5), randf_range(-1.5, 1.5))
		rivales.append({"pos": _dentro(pos), "casa": _dentro(pos), "e": e, "por": false, "aturdido": 0.0})
	var dueno: Vector2 = tuyos[con_pelota].pos
	for r in rivales:
		if r.pos.distance_to(dueno) < 5.0:
			var lejos: Vector2 = (r.pos - dueno).normalized() if r.pos != dueno else Vector2.UP
			r.pos = _dentro(dueno + lejos * 5.0)
			r.casa = r.pos
	pelota = dueno + Vector2(0, -0.9)
	tiempo = JA.DURACION
	_ultimo_pasador = ""
	_resultado = {}
	acciones = {}
	_mensaje = ""
	_tocando = false
	_arrastrando = false
	estado = "listo"
	queue_redraw()


## Deja la cancha sin jugada (mientras corre el reloj del partido).
func esperar() -> void:
	estado = "espera"
	tuyos = []
	rivales = []
	portero = {}
	queue_redraw()


func _lugar_de(lugares: Array, rol: String, i: int) -> Array:
	if i < lugares.size() and lugares[i][0] == rol:
		return lugares[i]
	for l in lugares:
		if l[0] == rol:
			return l
	return ["MC", 0.5, 0.5]


func _apellido(nombre: String) -> String:
	var partes := nombre.split(" ")
	return partes[partes.size() - 1] if partes.size() > 0 else nombre


func _distancia_color(a: Color, b: Color) -> float:
	return absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b)


func _dentro(p: Vector2) -> Vector2:
	return Vector2(clampf(p.x, 2.0, ANCHO - 2.0), clampf(p.y, 2.0, FONDO - 2.0))


# ================================================================ ATRIBUTOS

## Atributo de un jugador en el partido (en su escala de 0 a 99): menos lo
## que pierde por jugar fuera de su puesto y por cansancio, más el esfuerzo.
## Campo: 0 RIT, 1 TIR, 2 PAS, 3 REG, 4 DEF, 5 FIS. Portero: 0 EST, 3 REF, 5 COL.
func _atributo(e: Dictionary, indice: int, mio: bool) -> float:
	var j: Dictionary = e.j
	var base: float = float(j.atributos[indice]) if j.atributos.size() > indice else float(j.media)
	return base - float(e.pen) - Juego.tacticas.penal_energia(float(e.energia)) \
		+ (_esfuerzo_tuyo if mio else _esfuerzo_rival) + float(Juego.formas.get(j.id, 0.0))


## Calidad de 0 a 1 (40 = 0, 95 = 1).
func _calidad(valor: float) -> float:
	return clampf((valor - 40.0) / 55.0, 0.0, 1.0)


func _valor_portero() -> float:
	if portero.is_empty():
		return 55.0
	var e: Dictionary = portero.e
	if e.j.pos != "POR":
		return 35.0
	return 0.3 * _atributo(e, 0, false) + 0.4 * _atributo(e, 3, false) + 0.3 * _atributo(e, 5, false)


func _velocidad(e: Dictionary, mio: bool) -> float:
	return JA.VELOCIDAD_BASE + _atributo(e, 0, mio) * JA.VELOCIDAD_POR_RITMO


# ================================================================ PANTALLA

func _escala() -> float:
	return minf(size.x / (ANCHO + 4.0), size.y / (FONDO + 4.0))


func _a_pantalla(p: Vector2) -> Vector2:
	var s := _escala()
	var origen := Vector2((size.x - ANCHO * s) / 2.0, (size.y - FONDO * s) / 2.0 + s)
	return origen + p * s


func _a_cancha(p: Vector2) -> Vector2:
	var s := _escala()
	var origen := Vector2((size.x - ANCHO * s) / 2.0, (size.y - FONDO * s) / 2.0 + s)
	return (p - origen) / s


# ================================================================ TOQUES

func _gui_input(event: InputEvent) -> void:
	if estado != "listo" and estado != "regate":
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_tocando = true
			_toque_inicio = event.position
			_toque_ahora = event.position
			_toque_tiempo = Time.get_ticks_msec() / 1000.0
			var dueno: Vector2 = _a_pantalla(tuyos[con_pelota].pos)
			_arrastrando = estado == "listo" and event.position.distance_to(dueno) < maxf(70.0, _escala() * 4.0)
		elif _tocando:
			_tocando = false
			_soltar(event.position)
		accept_event()
	elif event is InputEventMouseMotion and _tocando:
		_toque_ahora = event.position
		queue_redraw()
		accept_event()


func _soltar(fin: Vector2) -> void:
	var mov := fin - _toque_inicio
	if _arrastrando:
		_arrastrando = false
		var tiron := (_a_pantalla(tuyos[con_pelota].pos) - fin) / _escala()
		if tiron.length() > 0.8 and estado == "listo":
			_regatear(tiron)
		return
	if estado != "listo":
		return
	if mov.length() < 25.0:
		# Toque: pase al compañero más cercano al dedo.
		var mejor := -1
		var mejor_d := maxf(60.0, _escala() * 4.0)
		for i in tuyos.size():
			if i == con_pelota:
				continue
			var d := fin.distance_to(_a_pantalla(tuyos[i].pos))
			if d < mejor_d:
				mejor_d = d
				mejor = i
		if mejor >= 0:
			_pasar(mejor)
		return
	if mov.y < -15.0:
		var dur := maxf(0.05, Time.get_ticks_msec() / 1000.0 - _toque_tiempo)
		var potencia := clampf(mov.length() / dur / 2600.0, 0.25, 1.0)
		_tirar(mov.normalized(), potencia)
	else:
		_avisar("Para tirar, desliza hacia el arco")


# ================================================================ ACCIONES

func _pasar(i: int) -> void:
	var pasador: Dictionary = tuyos[con_pelota]
	var receptor: Dictionary = tuyos[i]
	var desde: Vector2 = pasador.pos
	var hacia: Vector2 = receptor.pos
	var d := desde.distance_to(hacia)
	var q := _calidad(_atributo(pasador.e, 2, true))
	var error := (JA.ERROR_PASE_BASE + d * JA.ERROR_PASE_POR_METRO * (1.5 - q))
	var llega: Vector2 = _dentro(hacia + Vector2(randfn(0.0, error), randfn(0.0, error)))
	var alcance: float = JA.ALCANCE_CONTROL + (_atributo(receptor.e, 0, true) - 70.0) * 0.02
	# ¿Lo corta un defensor?
	var corte := -1
	var corte_t := 2.0
	for k in rivales.size():
		var r: Dictionary = rivales[k]
		if r.aturdido > 0.0:
			continue
		var punto := Geometry2D.get_closest_point_to_segment(r.pos, desde, llega)
		var t := (punto - desde).length() / maxf(0.1, d)
		if t < 0.08 or t > 0.97:
			continue
		var dist: float = r.pos.distance_to(punto)
		if dist > JA.RADIO_CORTE:
			continue
		var p := clampf(JA.CORTE_BASE + (_atributo(r.e, 4, false) - _atributo(pasador.e, 2, true)) * JA.CORTE_POR_PUNTO
			- dist * 0.2, 0.05, 0.85)
		if randf() < p and t < corte_t:
			corte = k
			corte_t = t
	estado = "pase"
	_receptor = i
	_vuelo_desde = pelota
	var velocidad := 15.0 + _atributo(pasador.e, 2, true) * 0.06
	if corte >= 0:
		_vuelo_hasta = desde.lerp(llega, corte_t)
		_vuelo_dur = maxf(0.15, desde.distance_to(_vuelo_hasta) / velocidad)
		var nombre_corte := _apellido(str(rivales[corte].e.j.nombre))
		var id_corte := str(pasador.e.j.id)
		_al_llegar = func():
			_accion(id_corte, "pase_malo")
			_terminar(false, "%s cortó el pase" % nombre_corte)
	else:
		_vuelo_hasta = llega
		_vuelo_dur = maxf(0.2, d / velocidad)
		var controla: bool = llega.distance_to(hacia) <= alcance
		var nombre_pasador: String = str(pasador.e.j.id)
		_al_llegar = func():
			_accion(nombre_pasador, "pase" if controla else "pase_malo")
			if controla:
				con_pelota = i
				_ultimo_pasador = nombre_pasador
				tuyos[i].pos = llega
				pelota = llega + Vector2(0, -0.9)
				estado = "listo"
			else:
				_terminar(false, "Pase impreciso: la pelota se fue")
	_vuelo_t = 0.0
	queue_redraw()


func _regatear(tiron: Vector2) -> void:
	var largo := clampf(tiron.length() * JA.REGATE_POR_ARRASTRE, 2.0, JA.REGATE_MAXIMO)
	_regate_destino = _dentro(tuyos[con_pelota].pos + tiron.normalized() * largo)
	_regate_destino.y = maxf(_regate_destino.y, 3.0)
	estado = "regate"
	queue_redraw()


func _tirar(direccion: Vector2, potencia: float) -> void:
	var tirador: Dictionary = tuyos[con_pelota]
	var desde: Vector2 = tirador.pos
	# Hacia dónde apuntaste: donde la línea del dedo cruza la línea de gol.
	var x_apunta := desde.x + direccion.x * (desde.y / maxf(0.15, -direccion.y))
	var d := desde.distance_to(Vector2(34, 0))
	var q := _calidad(_atributo(tirador.e, 1, true))
	var error := JA.ERROR_TIRO_BASE + d * JA.ERROR_TIRO_POR_METRO * (1.5 - q) \
		+ potencia * JA.ERROR_POR_POTENCIA * (1.2 - q)
	var x_final := x_apunta + randfn(0.0, error)
	var velocidad := JA.TIRO_LENTO + JA.TIRO_EXTRA * potencia
	var destino := Vector2(x_final, -0.4)
	var texto := ""
	var gol := false
	# 1) ¿Lo tapa un defensor en el camino?
	var tapa := -1
	for k in rivales.size():
		var r: Dictionary = rivales[k]
		if r.aturdido > 0.0:
			continue
		var punto := Geometry2D.get_closest_point_to_segment(r.pos, desde, destino)
		if r.pos.distance_to(punto) < JA.RADIO_BLOQUEO and punto.distance_to(desde) > 1.5 and randf() < JA.PROB_BLOQUEO:
			tapa = k
			destino = punto
			break
	if tapa >= 0:
		texto = "Tiro tapado por %s" % _apellido(str(rivales[tapa].e.j.nombre))
	elif randf() < clampf((potencia - 0.75) * 1.2 * (1.2 - q), 0.0, 0.4):
		texto = "¡Por arriba del travesaño!"
	elif x_final < PALO_IZQ or x_final > PALO_DER:
		texto = "¡Afuera, cerca del palo!" if absf(x_final - 34.0) < 5.5 else "Tiro desviado"
	else:
		# 2) El portero: alcanza según su calidad y el tiempo que tiene.
		var vuelo := d / velocidad
		var qp := _calidad(_valor_portero())
		var alcance := JA.PORTERO_BASE + qp * JA.PORTERO_CALIDAD \
			+ vuelo * (JA.PORTERO_REACCION + qp * JA.PORTERO_REACCION_CALIDAD)
		var dx := absf(x_final - float(portero.get("pos", Vector2(34, 1)).x))
		var ataja := dx < alcance * 0.6 or (dx < alcance and randf() < 0.5)
		if ataja:
			texto = "¡Atajada del portero!"
			destino = Vector2(x_final, 0.8)
		else:
			gol = true
			texto = "¡GOL de %s!" % _apellido(str(tirador.e.j.nombre))
			destino = Vector2(x_final, -1.6)
	estado = "tiro"
	_vuelo_desde = pelota
	_vuelo_hasta = destino
	_vuelo_dur = maxf(0.15, pelota.distance_to(destino) / velocidad)
	_vuelo_t = 0.0
	var goleador := str(tirador.e.j.id)
	var asistente := _ultimo_pasador
	var al_arco := gol or texto == "¡Atajada del portero!"
	_al_llegar = func():
		if not gol:
			_accion(goleador, "tiro_al_arco" if al_arco else "tiro_afuera")
		_terminar(gol, texto, goleador if gol else "", asistente if gol else "")
	queue_redraw()


func _terminar(gol: bool, texto: String, goleador: String = "", asistente: String = "") -> void:
	estado = "fin"
	_resultado = {"gol": gol, "goleador": goleador, "asistente": asistente, "texto": texto, "acciones": acciones}
	_mensaje = texto
	_mensaje_t = 99.0
	_fin_t = 1.6
	queue_redraw()


func _accion(id: String, tipo: String) -> void:
	acciones[id] = float(acciones.get(id, 0.0)) + float(NOTA_ACCION[tipo])


func _avisar(texto: String) -> void:
	_mensaje = texto
	_mensaje_t = 1.2
	queue_redraw()


# ================================================================ CADA CUADRO

func _process(delta: float) -> void:
	if estado == "espera":
		return
	if _mensaje_t > 0.0 and _mensaje_t < 50.0:
		_mensaje_t -= delta
		if _mensaje_t <= 0.0:
			_mensaje = ""
	if estado == "fin":
		_fin_t -= delta
		if _fin_t <= 0.0:
			estado = "espera"
			terminada.emit(_resultado)
		queue_redraw()
		return
	tiempo -= delta
	if tiempo <= 0.0 and (estado == "listo" or estado == "regate"):
		_accion(str(tuyos[con_pelota].e.j.id), "tiempo")
		_terminar(false, "Se acabó el tiempo: el rival recuperó")
		return
	_mover_tuyos(delta)
	_mover_rivales(delta)
	if estado == "pase" or estado == "tiro":
		_vuelo_t += delta
		var t := clampf(_vuelo_t / _vuelo_dur, 0.0, 1.0)
		pelota = _vuelo_desde.lerp(_vuelo_hasta, t)
		if t >= 1.0:
			var al_llegar := _al_llegar
			_al_llegar = Callable()
			if al_llegar.is_valid():
				al_llegar.call()
	elif estado == "regate":
		var e: Dictionary = tuyos[con_pelota]
		var vel: float = JA.VELOCIDAD_REGATE + _atributo(e.e, 0, true) * JA.REGATE_POR_RITMO
		e.pos = e.pos.move_toward(_regate_destino, vel * delta)
		pelota = e.pos + (_regate_destino - e.pos).normalized() * 0.9 if e.pos != _regate_destino else e.pos + Vector2(0, -0.9)
		if e.pos.distance_to(_regate_destino) < 0.05:
			estado = "listo"
	elif estado == "listo":
		pelota = tuyos[con_pelota].pos + Vector2(0, -0.9)
	if estado == "listo" or estado == "regate":
		_duelos()
	queue_redraw()


func _mover_tuyos(delta: float) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	for i in tuyos.size():
		if i == con_pelota and (estado == "listo" or estado == "regate"):
			continue
		var e: Dictionary = tuyos[i]
		var objetivo: Vector2 = e.casa + Vector2(sin(t * 0.6 + i * 1.7) * 3.0, cos(t * 0.45 + i) * 2.0)
		if estado == "pase" and i == _receptor:
			objetivo = _vuelo_hasta
		e.pos = e.pos.move_toward(_dentro(objetivo), _velocidad(e.e, true) * delta * (1.6 if i == _receptor else 0.6))


func _mover_rivales(delta: float) -> void:
	var presiona := -1
	var cerca := INF
	for k in rivales.size():
		var r: Dictionary = rivales[k]
		r.aturdido = maxf(0.0, r.aturdido - delta)
		var d: float = r.pos.distance_to(pelota)
		if r.aturdido <= 0.0 and d < cerca:
			cerca = d
			presiona = k
	for k in rivales.size():
		var r: Dictionary = rivales[k]
		if r.aturdido > 0.0:
			continue
		var objetivo: Vector2 = r.casa + (pelota - r.casa) * JA.ATRACCION_PELOTA
		var factor := 0.5
		if k == presiona and estado != "tiro":
			objetivo = pelota
			factor = JA.PRESION_VELOCIDAD
		r.pos = r.pos.move_toward(objetivo, _velocidad(r.e, false) * factor * delta)
	if not portero.is_empty():
		var x := clampf(34.0 + (pelota.x - 34.0) * 0.25, PALO_IZQ + 0.8, PALO_DER - 0.8)
		portero.pos = portero.pos.move_toward(Vector2(x, 1.2), 3.0 * delta)


## Un defensor que llega a tu jugador intenta quitarle la pelota.
func _duelos() -> void:
	var dueno: Dictionary = tuyos[con_pelota]
	for r in rivales:
		if r.aturdido > 0.0 or r.pos.distance_to(dueno.pos) > JA.RADIO_ENTRADA:
			continue
		var regateando := estado == "regate"
		var protege: float
		if regateando:
			protege = 0.6 * _atributo(dueno.e, 3, true) + 0.4 * _atributo(dueno.e, 0, true)
		else:
			protege = 0.5 * _atributo(dueno.e, 3, true) + 0.5 * _atributo(dueno.e, 5, true)
		var defiende := 0.7 * _atributo(r.e, 4, false) + 0.3 * _atributo(r.e, 5, false)
		var p := clampf(JA.ROBO_BASE + (defiende - protege) * JA.ROBO_POR_PUNTO, 0.1, 0.85)
		if regateando:
			p *= JA.ROBO_REGATEANDO
		if randf() < p:
			_accion(str(dueno.e.j.id), "robo")
			_terminar(false, "%s te quitó la pelota" % _apellido(str(r.e.j.nombre)))
		else:
			r.aturdido = JA.ATURDIDO
			_accion(str(dueno.e.j.id), "regate" if regateando else "aguanta")
			_avisar("¡Lo pasó!" if regateando else "¡Aguantó la pelota!")
		return


# ================================================================ DIBUJO

func _draw() -> void:
	var s := _escala()
	var esquina := _a_pantalla(Vector2(-1.5, -3.0))
	var abajo := _a_pantalla(Vector2(ANCHO + 1.5, FONDO))
	draw_rect(Rect2(esquina, abajo - esquina), CESPED)
	var franja := 6.0
	var y := 0.0
	var n := 0
	while y < FONDO:
		if n % 2 == 0:
			var a := _a_pantalla(Vector2(-1.5, y))
			var b := _a_pantalla(Vector2(ANCHO + 1.5, minf(FONDO, y + franja)))
			draw_rect(Rect2(a, b - a), CESPED_CLARO)
		y += franja
		n += 1
	var g := maxf(2.0, s * 0.18)
	draw_line(_a_pantalla(Vector2(0, 0)), _a_pantalla(Vector2(ANCHO, 0)), LINEAS, g)
	draw_line(_a_pantalla(Vector2(0, 0)), _a_pantalla(Vector2(0, FONDO)), LINEAS, g)
	draw_line(_a_pantalla(Vector2(ANCHO, 0)), _a_pantalla(Vector2(ANCHO, FONDO)), LINEAS, g)
	_linea_rect(Rect2(13.84, 0, 40.32, 16.5), g)
	_linea_rect(Rect2(24.84, 0, 18.32, 5.5), g)
	draw_circle(_a_pantalla(Vector2(34, 11)), maxf(3.0, s * 0.3), LINEAS)
	draw_arc(_a_pantalla(Vector2(34, 11)), 9.15 * s, deg_to_rad(37), deg_to_rad(143), 24, LINEAS, g)
	draw_line(_a_pantalla(Vector2(0, 52.5)), _a_pantalla(Vector2(ANCHO, 52.5)), LINEAS, g)
	draw_arc(_a_pantalla(Vector2(34, 52.5)), 9.15 * s, PI, TAU, 32, LINEAS, g)
	# Arco con red
	var arco_a := _a_pantalla(Vector2(PALO_IZQ, -2.2))
	var arco_b := _a_pantalla(Vector2(PALO_DER, 0))
	draw_rect(Rect2(arco_a, arco_b - arco_a), Color(1, 1, 1, 0.12))
	for k in 9:
		var x := lerpf(arco_a.x, arco_b.x, k / 8.0)
		draw_line(Vector2(x, arco_a.y), Vector2(x, arco_b.y), Color(1, 1, 1, 0.25), 1.0)
	draw_rect(Rect2(arco_a, arco_b - arco_a), Color.WHITE, false, g * 1.3)
	if estado == "espera":
		draw_rect(Rect2(esquina, abajo - esquina), Color(0, 0, 0, 0.35))
		return
	var fuente := get_theme_default_font()
	var r := maxf(12.0, RADIO_JUGADOR * s)
	# Honda del regate
	if _arrastrando and _tocando and con_pelota >= 0:
		var c := _a_pantalla(tuyos[con_pelota].pos)
		draw_line(c, _toque_ahora, Color(1, 1, 1, 0.5), 3.0)
		var tiron := (c - _toque_ahora) / s
		if tiron.length() > 0.8:
			var largo := clampf(tiron.length() * JA.REGATE_POR_ARRASTRE, 2.0, JA.REGATE_MAXIMO)
			var fin := _a_pantalla(tuyos[con_pelota].pos + tiron.normalized() * largo)
			_flecha(c, fin, DORADO, 6.0)
	elif _tocando and not _arrastrando and _toque_ahora.distance_to(_toque_inicio) > 25.0:
		draw_line(_toque_inicio, _toque_ahora, Color(1, 1, 1, 0.6), 5.0)
	# Rivales
	for rv in rivales:
		_jugador(_a_pantalla(rv.pos), r, _color_rival.darkened(0.3) if rv.aturdido > 0.0 else _color_rival, _borde_rival)
	if not portero.is_empty():
		_jugador(_a_pantalla(portero.pos), r, Color(0.95, 0.85, 0.2), Color(0.1, 0.1, 0.1))
	# Tuyos
	for i in tuyos.size():
		var p := _a_pantalla(tuyos[i].pos)
		if i == con_pelota and estado != "pase" and estado != "tiro":
			var pulso := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 160.0)
			draw_arc(p, r + 6.0 + pulso * 3.0, 0, TAU, 32, DORADO, 3.0)
		_jugador(p, r, _color_tuyo, _borde_tuyo)
		var nombre: String = tuyos[i].nombre
		var tam := 18
		var ancho := fuente.get_string_size(nombre, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x
		var pos_texto := p + Vector2(-ancho / 2.0, r + 20.0)
		draw_string_outline(fuente, pos_texto, nombre, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, 4, Color(0, 0, 0, 0.7))
		draw_string(fuente, pos_texto, nombre, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, Color.WHITE)
	# Pelota
	var pp := _a_pantalla(pelota)
	draw_circle(pp + Vector2(2, 3), maxf(6.0, 0.55 * s), Color(0, 0, 0, 0.3))
	draw_circle(pp, maxf(6.0, 0.55 * s), Color.WHITE)
	draw_arc(pp, maxf(6.0, 0.55 * s), 0, TAU, 20, Color(0.1, 0.1, 0.1), 2.0)
	# Tiempo de la jugada
	var barra := Rect2(_a_pantalla(Vector2(2, FONDO - 2.5)), Vector2((ANCHO - 4.0) * s, 8))
	draw_rect(barra, Color(0, 0, 0, 0.35))
	draw_rect(Rect2(barra.position, Vector2(barra.size.x * clampf(tiempo / JA.DURACION, 0, 1), 8)), DORADO)
	# Mensaje
	if _mensaje != "":
		var tam := 40 if estado == "fin" else 30
		var ancho := fuente.get_string_size(_mensaje, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x
		var pos_m := Vector2((size.x - ancho) / 2.0, size.y * 0.42)
		draw_string_outline(fuente, pos_m, _mensaje, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, 8, Color(0, 0, 0, 0.8))
		var color := DORADO if _resultado.get("gol", false) else Color.WHITE
		draw_string(fuente, pos_m, _mensaje, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, color)


func _linea_rect(rect: Rect2, grosor: float) -> void:
	var a := _a_pantalla(rect.position)
	var b := _a_pantalla(rect.end)
	draw_rect(Rect2(a, b - a), LINEAS, false, grosor)


func _jugador(p: Vector2, r: float, relleno: Color, borde: Color) -> void:
	draw_circle(p + Vector2(3, 4), r, Color(0, 0, 0, 0.3))
	draw_circle(p, r, relleno)
	draw_arc(p, r, 0, TAU, 32, borde, 3.0)


func _flecha(desde: Vector2, hasta: Vector2, color: Color, grosor: float) -> void:
	var dir := (hasta - desde).normalized()
	if dir == Vector2.ZERO:
		return
	var punta := hasta
	var base := hasta - dir * 22.0
	draw_line(desde, base, color, grosor)
	var lado := Vector2(-dir.y, dir.x) * 13.0
	draw_colored_polygon(PackedVector2Array([punta, base + lado, base - lado]), color)
