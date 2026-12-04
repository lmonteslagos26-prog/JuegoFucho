extends Control
## JUGADA CLAVE: una ocasión de gol que juegas tú, en la cancha de pie
## (arcos arriba y abajo) vista de cerca: la cámara sigue a la pelota.
## arco_arriba dice hacia qué arco atacas: en el primer tiempo hacia arriba
## (deslizas hacia arriba para tirar), en el segundo hacia abajo. Por dentro
## la jugada usa metros con el arco en y = 0 (_a_pantalla y _dir_cancha giran).
##   - Toca a un compañero: le pasas la pelota.
##   - Arrastra al que tiene la pelota (como una honda): sale regateando
##     hacia el lado contrario de donde arrastras.
##   - Desliza el dedo hacia el arco: tiro (más rápido = más fuerte).
## Qué tan bien salen los pases, regates y tiros depende de los atributos
## de cada jugador, su energía, si juega en su puesto, el esfuerzo y la
## formación (que decide dónde está cada uno). La defensa rival tiene IA
## (presiona, marca, corta pases, tapa tiros y el portero achica o sale):
## ver _repartir() y _mover_rivales(), y los números en datos/jugadas.gd.
## Al terminar avisa con "terminada" ({gol, goleador, asistente, texto}).

signal terminada(resultado: Dictionary)
## Terminó la repetición de la jugada (ver repetir()).
signal repeticion_terminada

const JA = preload("res://datos/jugadas.gd")
const Estilo = preload("res://scripts/estilo.gd")
const T = preload("res://datos/tacticas.gd")
const Mono = preload("res://scripts/mono.gd")

const ANCHO := 68.0  # ancho de la cancha (m)
const FONDO := 54.0  # hasta dónde llega la jugada desde la línea de gol (m)
const LARGO := 105.0  # largo de la cancha
const PALO_IZQ := 30.34
const PALO_DER := 37.66
const RADIO_JUGADOR := 1.4
## Metros de cancha que se ven de alto (la cámara se acerca a la jugada).
const VISTA_ALTO := 34.0
const CESPED := Color(0.2, 0.55, 0.27)
const CESPED_CLARO := Color(0.24, 0.62, 0.31)
const CESPED_BORDE := Color(0.13, 0.38, 0.19)
const LINEAS := Color(1, 1, 1, 0.85)
const DORADO := Color(0.961, 0.773, 0.259)

## "espera" (sin jugada), "listo", "pase", "regate", "tiro", "fin",
## "festejo" (quieta después del gol) y "repe" (repitiendo la jugada)
var estado := "espera"
var tuyos: Array = []  # {pos, casa, e, nombre}
var rivales: Array = []  # {pos, casa, mira, e, q, reac, aturdido}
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
# IA rival
var _estilo_rival := 1
var _esfuerzo_idx_rival := 1
var _roles := {}  # índice de rival -> {tipo: presion/encierra/marca/cubre, a: índice de tuyo}
var _repartir_t := 0.0
var _presiona := -1
var _intentaron := {}  # rivales que ya se tiraron a cortar este pase
var _pasador_e: Dictionary = {}
var _portero_sale := false
var _portero_vuela := Vector2.ZERO  # hacia dónde se tira en un tiro
## Lado de la pantalla donde está el arco de la jugada (y = 0).
var arco_arriba := true
## Fila de la cancha (m) que está al centro de la pantalla; sigue a la pelota.
var _camara := LARGO / 2.0
var _camara_t := -1.0
var _camara_espera := true
# Repetición: una foto de la jugada en cada cuadro {t, tu, ri, po, pe, cp, es}.
var _grabacion: Array = []
var _grab_t := 0.0
var _grab_tuyos: Array = []
var _grab_rivales: Array = []
var _grab_portero: Dictionary = {}
var _repe_t := 0.0
var _repe_i := 0
var _repe_estado := ""
const REPE_VELOCIDAD := 0.6  # la repetición va en cámara lenta
## Espacio libre arriba y abajo de la cancha (marcador y relato).
var margen_arriba := 0.0
var margen_abajo := 0.0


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
	_esfuerzo_idx_rival = clampi(int(eq_rival.plan.esfuerzo), 0, 2)
	_estilo_rival = clampi(int(eq_rival.plan.get("estilo", 1)), 0, 2)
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
			portero = {"pos": Vector2(34, 1.2), "casa": Vector2(34, 1.2), "mira": Vector2(34, 1.2), "e": e, "por": true, "aturdido": 0.0}
			continue
		if float(lugar[2]) < 0.45 or rivales.size() >= 7:
			continue
		var pos := Vector2((1.0 - float(lugar[1])) * ANCHO, (1.0 - float(lugar[2])) * 62.0 - 2.0)
		pos.x += corrida.x * 0.6
		# Su estilo: defensivo se mete atrás y se cierra; ofensivo adelanta la línea.
		pos.y += JA.ESTILO_LINEA[_estilo_rival]
		pos.x = lerpf(pos.x, 34.0, JA.ESTILO_CERRADO[_estilo_rival])
		pos += Vector2(randf_range(-1.5, 1.5), randf_range(-1.5, 1.5))
		var q := _calidad(_atributo(e, 4, false))
		rivales.append({"pos": _dentro(pos), "casa": _dentro(pos), "mira": _dentro(pos), "e": e, "por": false,
			"aturdido": 0.0, "q": q, "reac": lerpf(JA.IA_REACCION_MALO, JA.IA_REACCION_BUENO, q)})
	var dueno: Vector2 = tuyos[con_pelota].pos
	for r in rivales:
		if r.pos.distance_to(dueno) < 5.0:
			var lejos: Vector2 = (r.pos - dueno).normalized() if r.pos != dueno else Vector2.UP
			r.pos = _dentro(dueno + lejos * 5.0)
			r.casa = r.pos
			r.mira = r.pos
	pelota = dueno + Vector2(0, -0.9)
	tiempo = JA.DURACION
	_ultimo_pasador = ""
	_roles = {}
	_repartir_t = 0.0
	_presiona = -1
	_portero_sale = false
	_resultado = {}
	acciones = {}
	_mensaje = ""
	_tocando = false
	_arrastrando = false
	estado = "listo"
	_grabacion = []
	_grab_t = 0.0
	_grab_tuyos = tuyos
	_grab_rivales = rivales
	_grab_portero = portero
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

## Metros de cancha que se ven: en pantallas altas (teléfono) se ve más
## cancha hacia atrás (hasta la cancha entera), así llena la pantalla.
func _fondo_visible() -> float:
	return LARGO


## Píxeles por metro: la cancha entera (68 m de alto) entra entre el marcador
## y el relato, y a lo largo cabe con un poco de borde.
func _escala() -> float:
	return minf(size.x / (ANCHO + 8.0), (size.y - margen_arriba - margen_abajo) / VISTA_ALTO)


## Centro de la vista en la pantalla.
func _centro() -> Vector2:
	return Vector2(size.x / 2.0, margen_arriba + (size.y - margen_arriba - margen_abajo) / 2.0)


func _a_pantalla(p: Vector2) -> Vector2:
	return _centro() + _dir_pantalla(p - Vector2(ANCHO / 2.0, _camara)) * _escala()


func _a_cancha(p: Vector2) -> Vector2:
	return Vector2(ANCHO / 2.0, _camara) + _dir_cancha(p - _centro()) / _escala()


## Una dirección de la cancha (metros, el arco hacia -y) en la pantalla.
func _dir_pantalla(v: Vector2) -> Vector2:
	return v if arco_arriba else -v


## Una dirección de la pantalla en la cancha.
func _dir_cancha(v: Vector2) -> Vector2:
	return v if arco_arriba else -v


## Lo que gira la cancha (para los arcos dibujados).
func _giro() -> float:
	return 0.0 if arco_arriba else PI


## La cámara va hacia la pelota (sin mostrar mucho más allá del arco). Nunca
## salta: entre la espera y la jugada viaja rápido pero suave.
func _mover_camara() -> void:
	var ahora := Time.get_ticks_msec() / 1000.0
	var dt := clampf(ahora - _camara_t, 0.0, 0.1) if _camara_t >= 0.0 else 1.0
	_camara_t = ahora
	if (estado == "espera") != _camara_espera:
		_camara_espera = estado == "espera"
	var objetivo := LARGO / 2.0
	var rapidez := 5.0
	if estado == "espera":
		if _amb.is_empty():
			dt = 1.0
		else:
			objetivo = pelota.y
			rapidez = 2.5
	else:
		# Entre la pelota y el arco: cerca del área se ve el arco entero.
		objetivo = pelota.y * 0.6 + 1.0
	var medio := (size.y - margen_arriba - margen_abajo) / 2.0 / maxf(0.1, _escala())
	objetivo = clampf(objetivo, -4.0 + medio, LARGO + 4.0 - medio)
	_camara = lerpf(_camara, objetivo, 1.0 - exp(-rapidez * dt)) if dt < 1.0 else objetivo


## Pone la cámara en un lugar (en metros de esta cancha) para que la jugada
## empiece desde donde se estaba mirando y viaje desde ahí.
func camara_desde(y: float) -> void:
	_camara = y
	_camara_t = Time.get_ticks_msec() / 1000.0
	_camara_espera = estado == "espera"


## Tamaño (radio) de un jugador en la pantalla.
func _radio_ficha() -> float:
	return clampf(_escala() * 0.75, 12.0, 16.0)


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
			# El regate solo se agarra desde la ficha del que lleva la pelota.
			_arrastrando = estado == "listo" and event.position.distance_to(dueno) <= _radio_agarre()
		elif _tocando:
			_tocando = false
			_soltar(event.position)
		accept_event()
	elif event is InputEventMouseMotion and _tocando:
		_toque_ahora = event.position
		queue_redraw()
		accept_event()


## Radio (en pantalla) donde un toque agarra al jugador para el regate:
## la ficha y un poquito más, para el dedo.
func _radio_agarre() -> float:
	return _radio_ficha() + JA.REGATE_MARGEN_DEDO


## Un deslizamiento hacia el arco es tiro aunque empiece en la ficha: la
## honda del regate se tira hacia atrás o de costado. mov va en la pantalla.
func _es_tiro(mov: Vector2) -> bool:
	var m := _dir_cancha(mov)
	return m.y < -JA.TIRO_MINIMO_PX and -m.y > absf(m.x) * 0.6


func _soltar(fin: Vector2) -> void:
	var mov := fin - _toque_inicio
	if _arrastrando and _es_tiro(mov):
		# Desde la ficha pero hacia el arco: es un tiro, no un regate.
		_arrastrando = false
	if _arrastrando:
		_arrastrando = false
		var tiron := _dir_cancha(_a_pantalla(tuyos[con_pelota].pos) - fin) / _escala()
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
	var mov_c := _dir_cancha(mov)
	if mov_c.y < -JA.TIRO_MINIMO_PX:
		var dur := maxf(0.05, Time.get_ticks_msec() / 1000.0 - _toque_tiempo)
		var potencia := clampf(mov.length() / dur / 2600.0, 0.25, 1.0)
		_tirar(mov_c.normalized(), potencia)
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
	# Los defensores cortan en vivo mientras la pelota viaja (_cortes_en_vuelo).
	estado = "pase"
	_receptor = i
	_pasador_e = pasador.e
	_intentaron = {}
	_repartir_t = 0.0
	_vuelo_desde = pelota
	var velocidad := 15.0 + _atributo(pasador.e, 2, true) * 0.06
	_vuelo_hasta = llega
	_vuelo_dur = maxf(0.2, d / velocidad)
	var controla: bool = llega.distance_to(hacia) <= alcance
	var nombre_pasador: String = str(pasador.e.j.id)
	Mono.accion(pasador, "patada", _dir_pantalla(hacia - desde))
	_al_llegar = func():
		_accion(nombre_pasador, "pase" if controla else "pase_malo")
		if controla:
			con_pelota = i
			_ultimo_pasador = nombre_pasador
			tuyos[i].pos = llega
			pelota = llega + Vector2(0, -0.9)
			estado = "listo"
			_repartir_t = 0.0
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
	Mono.accion(tirador, "patada", _dir_pantalla(direccion))
	var texto := ""
	var gol := false
	# 1) ¿Lo tapa un defensor en el camino?
	var tapa := -1
	for k in rivales.size():
		var r: Dictionary = rivales[k]
		if r.aturdido > 0.0:
			continue
		var punto := Geometry2D.get_closest_point_to_segment(r.pos, desde, destino)
		var prob_tapa: float = JA.PROB_BLOQUEO * (0.7 + 0.6 * float(r.q))
		if r.pos.distance_to(punto) < JA.RADIO_BLOQUEO and punto.distance_to(desde) > 1.5 and randf() < prob_tapa:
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
		# 2) El portero: alcanza según su calidad, dónde está parado (si se
		# adelantó, achica el ángulo pero tiene menos tiempo) y si está en el piso.
		var kp: Vector2 = portero.get("pos", Vector2(34, 1.2))
		var qp := _calidad(_valor_portero())
		var ky := clampf(kp.y, 0.0, desde.y - 0.5)
		var cruce := Vector2(lerpf(desde.x, x_final, (desde.y - ky) / maxf(0.5, desde.y)), ky)
		var vuelo := desde.distance_to(cruce) / velocidad
		var alcance := JA.PORTERO_BASE + qp * JA.PORTERO_CALIDAD \
			+ vuelo * (JA.PORTERO_REACCION + qp * JA.PORTERO_REACCION_CALIDAD)
		var dx := absf(cruce.x - kp.x)
		var ataja := dx < alcance * 0.6 or (dx < alcance and randf() < 0.5)
		var vaselina := potencia < JA.VASELINA_POTENCIA and kp.y > 3.5 and desde.distance_to(kp) < 12.0
		if portero.is_empty() or float(portero.get("aturdido", 0.0)) > 0.0:
			ataja = false
		elif vaselina:
			ataja = randf() < JA.VASELINA_ATAJA
		_portero_vuela = cruce if ataja else kp.move_toward(cruce, alcance)
		if ataja:
			texto = "¡Atajada del portero!"
			destino = Vector2(x_final, 0.8)
		else:
			gol = true
			texto = ("¡Vaselina! GOL de %s" if vaselina else "¡GOL de %s!") % _apellido(str(tirador.e.j.nombre))
			destino = Vector2(x_final, -1.6)
	if tapa >= 0 or texto.begins_with("¡Por") or texto.begins_with("¡Afuera") or texto.begins_with("Tiro"):
		_portero_vuela = portero.get("pos", Vector2(34, 1.2))
	if not portero.is_empty():
		var dx_vuelo: float = _portero_vuela.x - portero.pos.x
		portero["se_tira"] = signf(dx_vuelo) if absf(dx_vuelo) > 0.8 else 0.0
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
	_fin_t = JA.FIN_JUGADA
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
		if not _amb.is_empty() and is_visible_in_tree():
			_amb_mover(delta)
			queue_redraw()
		return
	if estado == "festejo":
		queue_redraw()
		return
	if estado == "repe":
		_avanzar_repe(delta)
		queue_redraw()
		return
	if _mensaje_t > 0.0 and _mensaje_t < 50.0:
		_mensaje_t -= delta
		if _mensaje_t <= 0.0:
			_mensaje = ""
	if estado == "fin":
		_fin_t -= delta
		if _fin_t > JA.FIN_JUGADA - 0.7:
			_grabar(delta)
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
		if estado == "pase" and _cortes_en_vuelo(t):
			queue_redraw()
			return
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
	_grabar(delta)
	queue_redraw()


## Guarda una foto de la jugada para la repetición.
func _grabar(delta: float) -> void:
	_grab_t += delta
	if _grabacion.size() > 3000:
		return
	_grabacion.append({"t": _grab_t, "tu": tuyos.map(func(x): return x.pos),
		"ri": rivales.map(func(x): return x.pos), "po": portero.get("pos", Vector2.ZERO),
		"pe": pelota, "cp": con_pelota, "es": estado})


## Después del gol la cancha queda quieta con los jugadores festejando
## (hasta que el partido sigue o se pide la repetición).
func festejar() -> void:
	estado = "festejo"
	tuyos = _grab_tuyos
	rivales = _grab_rivales
	portero = _grab_portero
	queue_redraw()


## Repite la jugada en cámara lenta. Al terminar avisa con repeticion_terminada.
func repetir() -> void:
	if _grabacion.is_empty():
		repeticion_terminada.emit()
		return
	tuyos = _grab_tuyos
	rivales = _grab_rivales
	portero = _grab_portero
	estado = "repe"
	_repe_t = 0.0
	_repe_i = 0
	_camara_t = -1.0
	_avanzar_repe(0.0)


func _avanzar_repe(delta: float) -> void:
	_repe_t += delta * REPE_VELOCIDAD
	while _repe_i < _grabacion.size() - 1 and float(_grabacion[_repe_i + 1].t) <= _repe_t:
		_repe_i += 1
	var f: Dictionary = _grabacion[_repe_i]
	for k in mini(tuyos.size(), f.tu.size()):
		tuyos[k].pos = f.tu[k]
	for k in mini(rivales.size(), f.ri.size()):
		rivales[k].pos = f.ri[k]
	if not portero.is_empty():
		portero.pos = f.po
	pelota = f.pe
	con_pelota = int(f.cp)
	var antes := _repe_estado
	_repe_estado = str(f.es)
	# Los pases y el tiro también se ven en la repetición (la patada).
	if _repe_estado in ["pase", "tiro"] and antes != _repe_estado and con_pelota >= 0 and con_pelota < tuyos.size():
		Mono.accion(tuyos[con_pelota], "patada", _dir_pantalla(Vector2(0, -1)))
	if _repe_i >= _grabacion.size() - 1:
		# Al final queda festejando.
		estado = "festejo"
		repeticion_terminada.emit()


## El estado que se ve en la cancha (en la repetición, el de la foto; en el
## festejo, el final de la jugada).
func _visto() -> String:
	if estado == "repe":
		return _repe_estado
	if estado == "festejo":
		return "fin"
	return estado


func _mover_tuyos(delta: float) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	for i in tuyos.size():
		if i == con_pelota and (estado == "listo" or estado == "regate"):
			continue
		var e: Dictionary = tuyos[i]
		var objetivo: Vector2 = e.casa + Vector2(sin(t * 0.6 + i * 1.7) * 3.0, cos(t * 0.45 + i) * 2.0)
		# Se despegan de su marcador buscando espacio para recibir.
		var marca := _rival_mas_cerca(e.pos)
		if marca >= 0:
			var d: float = rivales[marca].pos.distance_to(e.pos)
			if d < 4.5 and d > 0.01:
				objetivo += (e.pos - rivales[marca].pos).normalized() * (4.5 - d) * 1.2
		if estado == "pase" and i == _receptor:
			objetivo = _vuelo_hasta
		e.pos = e.pos.move_toward(_dentro(objetivo), _velocidad(e.e, true) * delta * (1.6 if i == _receptor else 0.6))


func _rival_mas_cerca(p: Vector2) -> int:
	var mejor := -1
	var mejor_d := INF
	for k in rivales.size():
		var d: float = rivales[k].pos.distance_to(p)
		if rivales[k].aturdido <= 0.0 and d < mejor_d:
			mejor_d = d
			mejor = k
	return mejor


## IA: reparte a los defensores. Uno presiona al que tiene la pelota, otro lo
## encierra si está cerca del área (o siempre con esfuerzo alto), los demás
## marcan a tus jugadores más peligrosos (los más cerca del arco) y los que
## sobran cubren el camino entre la pelota y el arco.
func _repartir() -> void:
	_roles = {}
	_presiona = -1
	if tuyos.is_empty() or con_pelota < 0:
		return
	var dueno: Vector2 = tuyos[con_pelota].pos if estado != "pase" else _vuelo_hasta
	var libres := []
	for k in rivales.size():
		if rivales[k].aturdido <= 0.0:
			libres.append(k)
	if libres.is_empty():
		return
	# 1) Presión: el que llega antes (cerca y rápido).
	libres.sort_custom(func(a, b): return _llega_en(a, dueno) < _llega_en(b, dueno))
	if estado != "pase":
		_presiona = libres[0]
		_roles[_presiona] = {"tipo": "presion", "a": con_pelota}
		libres.remove_at(0)
		var cerca_del_arco := dueno.distance_to(Vector2(34, 0)) < JA.DOBLE_PRESION_ZONA
		if not libres.is_empty() and (cerca_del_arco or _esfuerzo_idx_rival == 2) \
				and rivales[libres[0]].pos.distance_to(dueno) < 12.0:
			_roles[libres[0]] = {"tipo": "encierra", "a": con_pelota}
			libres.remove_at(0)
	# 2) Marcas: tus jugadores sin pelota, del más peligroso al menos.
	var atacantes := []
	for i in tuyos.size():
		if i != con_pelota or estado == "pase":
			atacantes.append(i)
	atacantes.sort_custom(func(a, b): return tuyos[a].pos.distance_to(Vector2(34, 0)) < tuyos[b].pos.distance_to(Vector2(34, 0)))
	for i in atacantes:
		if libres.is_empty():
			break
		var mejor := 0
		for n in libres.size():
			if rivales[libres[n]].pos.distance_to(tuyos[i].pos) < rivales[libres[mejor]].pos.distance_to(tuyos[i].pos):
				mejor = n
		_roles[libres[mejor]] = {"tipo": "marca", "a": i}
		libres.remove_at(mejor)
	# 3) Los que sobran cubren.
	var n := 0
	for k in libres:
		_roles[k] = {"tipo": "cubre", "a": n}
		n += 1


func _llega_en(k: int, punto: Vector2) -> float:
	return rivales[k].pos.distance_to(punto) / maxf(1.0, _velocidad(rivales[k].e, false))


## A dónde quiere ir cada defensor según su papel.
func _objetivo_rival(k: int) -> Array:
	var r: Dictionary = rivales[k]
	var arco := Vector2(34, 0)
	var rol: Dictionary = _roles.get(k, {"tipo": "cubre", "a": 0})
	var base_presion: float = JA.PRESION_VELOCIDAD + JA.PRESION_POR_ESFUERZO[_esfuerzo_idx_rival]
	var dueno: Vector2 = tuyos[con_pelota].pos
	# Durante un pase: el que está cerca de la trayectoria va a cortarla; el
	# marcador del receptor va a disputarla.
	if estado == "pase":
		var punto := Geometry2D.get_closest_point_to_segment(r.pos, pelota, _vuelo_hasta)
		if r.pos.distance_to(punto) < JA.ANTICIPA_RADIO * (0.6 + 0.6 * float(r.q)):
			return [punto, 1.0]
		if rol.tipo == "marca" and int(rol.a) == _receptor:
			return [_vuelo_hasta, 0.9]
	match str(rol.tipo):
		"presion":
			# Llega por el lado del arco; uno bueno se anticipa al regate.
			var a_donde := dueno
			if estado == "regate":
				a_donde = dueno.lerp(_regate_destino, 0.25 + 0.4 * float(r.q))
			return [a_donde + (arco - a_donde).normalized() * 0.6, base_presion]
		"encierra":
			var lado := (arco - dueno).normalized()
			return [dueno + lado * JA.ENCIERRA_DISTANCIA, base_presion * 0.9]
		"marca":
			var a: Vector2 = tuyos[int(rol.a)].pos
			var dir := ((arco - a).normalized() * (1.0 - JA.MARCA_LINEA) + (pelota - a).normalized() * JA.MARCA_LINEA).normalized()
			return [a + dir * lerpf(JA.MARCA_LEJOS, JA.MARCA_CERCA, float(r.q)), JA.MARCA_VELOCIDAD]
		_:
			# Cubre: entre la pelota y el arco, repartidos de lado.
			var lado_x := (float(rol.a) - 0.5) * 6.0
			var p := arco.lerp(pelota, 0.45) + Vector2(lado_x, 0)
			return [p, JA.COBERTURA_VELOCIDAD]


func _mover_rivales(delta: float) -> void:
	_repartir_t -= delta
	if _repartir_t <= 0.0 and (estado == "listo" or estado == "regate" or estado == "pase"):
		_repartir()
		_repartir_t = JA.IA_RECALCULO
	var respiro := tiempo > JA.DURACION - JA.IA_INICIO
	for k in rivales.size():
		var r: Dictionary = rivales[k]
		r.aturdido = maxf(0.0, r.aturdido - delta)
		if r.aturdido > 0.0:
			continue
		var objetivo: Vector2 = r.casa
		var factor := 0.3
		if estado != "tiro" and estado != "fin":
			var o: Array = _objetivo_rival(k)
			objetivo = o[0]
			factor = o[1]
		if respiro:
			factor *= JA.IA_INICIO_VELOCIDAD
		# No ve todo al instante: corrige hacia dónde va según qué tan bueno es.
		r.mira = r.mira.lerp(objetivo, 1.0 - exp(-float(r.reac) * delta))
		r.pos = r.pos.move_toward(_dentro(r.mira), _velocidad(r.e, false) * factor * delta)
	# No se amontonan.
	for k in rivales.size():
		for m in range(k + 1, rivales.size()):
			var d: Vector2 = rivales[m].pos - rivales[k].pos
			if d.length() < 1.8 and d.length() > 0.01:
				var empuje := d.normalized() * (1.8 - d.length()) * 0.5
				rivales[k].pos -= empuje
				rivales[m].pos += empuje
	_mover_portero(delta)


## Portero: se para entre la pelota y el centro del arco y se adelanta para
## achicar cuando la pelota se acerca. Si quedas solo frente a él en el área,
## sale a taparte. En un tiro se tira hacia donde va la pelota.
func _mover_portero(delta: float) -> void:
	if portero.is_empty():
		return
	if portero.aturdido > 0.0:
		portero.aturdido = maxf(0.0, portero.aturdido - delta)
		return
	var arco := Vector2(34, 0)
	var qp := _calidad(_valor_portero())
	if estado == "tiro":
		portero.pos = portero.pos.move_toward(_portero_vuela, (6.0 + 3.0 * qp) * delta)
		return
	var objetivo: Vector2
	var vel := JA.PORTERO_VELOCIDAD + 2.0 * qp
	if (estado == "listo" or estado == "regate") and _mano_a_mano():
		if not _portero_sale and _mensaje == "":
			_avisar("¡Sale el portero!")
		_portero_sale = true
		objetivo = tuyos[con_pelota].pos
		vel = JA.PORTERO_VELOCIDAD_SALIDA + 1.5 * qp
	else:
		_portero_sale = false
		var foco := _vuelo_hasta if estado == "pase" else pelota
		var dist := foco.distance_to(arco)
		var salida := clampf((32.0 - dist) / 22.0, 0.0, 1.0) * lerpf(JA.PORTERO_SALIDA_MIN, JA.PORTERO_SALIDA_MAX, qp)
		objetivo = arco + (foco - arco).normalized() * (1.2 + salida)
		objetivo.y = maxf(objetivo.y, 0.8)
		# No se cierra del todo al palo: deja algo de arco para el tiro cruzado.
		objetivo.x = clampf(34.0 + (objetivo.x - 34.0) * JA.PORTERO_CIERRA, PALO_IZQ + 0.8, PALO_DER - 0.8)
	portero.mira = portero.mira.lerp(objetivo, 1.0 - exp(-(3.0 + 4.0 * qp) * delta))
	portero.pos = portero.pos.move_toward(portero.mira, vel * delta)


## ¿Tu jugador quedó solo frente al portero dentro del área?
func _mano_a_mano() -> bool:
	var p: Vector2 = tuyos[con_pelota].pos
	if p.y > 14.0 or absf(p.x - 34.0) > 14.0:
		return false
	var arco := Vector2(34, 0)
	for r in rivales:
		if r.aturdido > 0.0:
			continue
		var punto := Geometry2D.get_closest_point_to_segment(r.pos, p, arco)
		if r.pos.distance_to(punto) < 3.0 and punto.distance_to(p) > 0.5:
			return false
	return true


## Mientras la pelota viaja en un pase, el defensor (o el portero) que la
## tiene cerca se tira a cortarla, una vez por pase. Devuelve true si la cortó.
func _cortes_en_vuelo(avance: float) -> bool:
	if avance < 0.12:
		return false
	for k in rivales.size():
		var r: Dictionary = rivales[k]
		if r.aturdido > 0.0 or _intentaron.has(k):
			continue
		var dist: float = r.pos.distance_to(pelota)
		if dist > JA.RADIO_CORTE:
			continue
		_intentaron[k] = true
		var p := clampf(JA.CORTE_BASE + (_atributo(r.e, 4, false) - _atributo(_pasador_e, 2, true)) * JA.CORTE_POR_PUNTO
			- dist * 0.2, 0.05, 0.85)
		if randf() < p:
			_cortar(_apellido(str(r.e.j.nombre)) + " cortó el pase")
			return true
		r.aturdido = JA.CORTE_FALLIDO
	if not portero.is_empty() and portero.aturdido <= 0.0 and not _intentaron.has("por") \
			and pelota.y < 16.5 and portero.pos.distance_to(pelota) < JA.RADIO_CORTE + 0.4:
		_intentaron["por"] = true
		if randf() < JA.PORTERO_CORTE + 0.3 * _calidad(_valor_portero()):
			_cortar("El portero se quedó con el pase")
			return true
	return false


func _cortar(texto: String) -> void:
	_al_llegar = Callable()
	_accion(str(_pasador_e.j.id), "pase_malo")
	_terminar(false, texto)


## Un defensor que llega a tu jugador intenta quitarle la pelota. El portero,
## si salió a taparte, también: si le ganas queda en el piso.
func _duelos() -> void:
	var dueno: Dictionary = tuyos[con_pelota]
	var regateando := estado == "regate"
	var protege: float
	if regateando:
		protege = 0.6 * _atributo(dueno.e, 3, true) + 0.4 * _atributo(dueno.e, 0, true)
	else:
		protege = 0.5 * _atributo(dueno.e, 3, true) + 0.5 * _atributo(dueno.e, 5, true)
	for r in rivales:
		if r.aturdido > 0.0 or r.pos.distance_to(dueno.pos) > JA.RADIO_ENTRADA:
			continue
		var defiende := 0.7 * _atributo(r.e, 4, false) + 0.3 * _atributo(r.e, 5, false)
		var p := clampf(JA.ROBO_BASE + (defiende - protege) * JA.ROBO_POR_PUNTO, 0.1, 0.85)
		if regateando:
			p *= JA.ROBO_REGATEANDO
		if r.pos.y > dueno.pos.y + 0.5:
			p *= JA.ROBO_DESDE_ATRAS  # viene de atrás: ya lo pasaste
		if randf() < p:
			Mono.accion(r, "barrida", _dir_pantalla(dueno.pos - r.pos))
			_accion(str(dueno.e.j.id), "robo")
			_terminar(false, "%s te quitó la pelota" % _apellido(str(r.e.j.nombre)))
		else:
			r.aturdido = JA.ATURDIDO
			_accion(str(dueno.e.j.id), "regate" if regateando else "aguanta")
			_avisar("¡Lo pasó!" if regateando else "¡Aguantó la pelota!")
			_repartir_t = 0.0
		return
	if not portero.is_empty() and portero.aturdido <= 0.0 and _portero_sale \
			and portero.pos.distance_to(dueno.pos) < JA.RADIO_ENTRADA + 0.3:
		var p := clampf(JA.PORTERO_ROBO_BASE + (_valor_portero() - protege) * 0.015, 0.15, 0.75)
		if randf() < p:
			_accion(str(dueno.e.j.id), "robo")
			_terminar(false, "¡El portero le tapó la salida!")
		else:
			portero.aturdido = JA.PORTERO_EN_EL_PISO
			_accion(str(dueno.e.j.id), "regate")
			_avisar("¡Gambeteó al portero!")


# ================================================================ DIBUJO

func _draw() -> void:
	_mover_camara()
	if not _dibujar_cancha():
		return
	var s := _escala()
	var fuente := get_theme_default_font()
	var r := _radio_ficha()
	_dibujar_jugada(s, fuente, r)


## La cancha entera con sus dos arcos. Devuelve false si no hay jugada
## (cancha a oscuras, mientras corre el reloj).
func _dibujar_cancha() -> bool:
	var s := _escala()
	draw_rect(_rect(Vector2(-3.0, -6.0), Vector2(ANCHO + 3.0, LARGO + 6.0)), CESPED_BORDE)
	draw_rect(_rect(Vector2(0, 0), Vector2(ANCHO, LARGO)), CESPED)
	var franja := LARGO / 14.0
	for n in 14:
		if n % 2 == 0:
			draw_rect(_rect(Vector2(0, n * franja), Vector2(ANCHO, (n + 1) * franja)), CESPED_CLARO)
	var g := maxf(2.0, s * 0.18)
	_linea_rect(Rect2(0, 0, ANCHO, LARGO), g)
	draw_line(_a_pantalla(Vector2(0, LARGO / 2.0)), _a_pantalla(Vector2(ANCHO, LARGO / 2.0)), LINEAS, g)
	var medio := _a_pantalla(Vector2(ANCHO / 2.0, LARGO / 2.0))
	draw_arc(medio, 9.15 * s, 0, TAU, 40, LINEAS, g)
	draw_circle(medio, maxf(3.0, s * 0.3), LINEAS)
	for lado in 2:
		# lado 0: el arco de la jugada (y = 0); lado 1: el otro.
		var y0 := 0.0 if lado == 0 else LARGO
		var dy := 1.0 if lado == 0 else -1.0
		_linea_rect(Rect2(13.84, minf(y0, y0 + dy * 16.5), 40.32, 16.5), g)
		_linea_rect(Rect2(24.84, minf(y0, y0 + dy * 5.5), 18.32, 5.5), g)
		var penal := _a_pantalla(Vector2(34, y0 + dy * 11.0))
		draw_circle(penal, maxf(3.0, s * 0.3), LINEAS)
		var a0 := deg_to_rad(37) if lado == 0 else deg_to_rad(217)
		draw_arc(penal, 9.15 * s, a0 + _giro(), a0 + deg_to_rad(106) + _giro(), 24, LINEAS, g)
		# Arco con red
		var fondo_arco := y0 - dy * 2.2
		draw_rect(_rect(Vector2(PALO_IZQ, fondo_arco), Vector2(PALO_DER, y0)), Color(1, 1, 1, 0.12))
		for k in 9:
			var x := lerpf(PALO_IZQ, PALO_DER, k / 8.0)
			draw_line(_a_pantalla(Vector2(x, fondo_arco)), _a_pantalla(Vector2(x, y0)), Color(1, 1, 1, 0.25), 1.0)
		draw_rect(_rect(Vector2(PALO_IZQ, fondo_arco), Vector2(PALO_DER, y0)), Color.WHITE, false, g * 1.3)
	if estado == "espera":
		if _amb.is_empty():
			draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.35))
		else:
			_dibujar_ambiente(s)
		return false
	return true


## Rectángulo en la pantalla entre dos esquinas de la cancha (en metros).
func _rect(a: Vector2, b: Vector2) -> Rect2:
	var pa := _a_pantalla(a)
	return Rect2(pa, _a_pantalla(b) - pa).abs()


func _dibujar_jugada(s: float, fuente: Font, r: float) -> void:
	# Honda del regate (si el dedo va hacia el arco, se ve como tiro)
	if _arrastrando and _tocando and con_pelota >= 0 and not _es_tiro(_toque_ahora - _toque_inicio):
		var c := _a_pantalla(tuyos[con_pelota].pos)
		draw_line(c, _toque_ahora, Color(1, 1, 1, 0.5), 3.0)
		var tiron := _dir_cancha(c - _toque_ahora) / s
		if tiron.length() > 0.8:
			var largo := clampf(tiron.length() * JA.REGATE_POR_ARRASTRE, 2.0, JA.REGATE_MAXIMO)
			var fin := _a_pantalla(tuyos[con_pelota].pos + tiron.normalized() * largo)
			_flecha(c, fin, DORADO, 6.0)
	elif _tocando and _toque_ahora.distance_to(_toque_inicio) > 25.0:
		# Tiro: flecha blanca si va hacia el arco; si no, la línea se ve tenue.
		if _es_tiro(_toque_ahora - _toque_inicio):
			_flecha(_toque_inicio, _toque_ahora, Color(1, 1, 1, 0.85), 6.0)
		else:
			draw_line(_toque_inicio, _toque_ahora, Color(1, 1, 1, 0.35), 4.0)
	# Rivales
	for k in rivales.size():
		var rv: Dictionary = rivales[k]
		var prv := _a_pantalla(rv.pos)
		# El que te va a quitar la pelota se marca en rojo cuando está cerca.
		if k == _presiona and rv.aturdido <= 0.0 and (_visto() == "listo" or _visto() == "regate") \
				and rv.pos.distance_to(tuyos[con_pelota].pos) < 6.0:
			draw_arc(prv, r + 5.0, 0, TAU, 28, Color(1.0, 0.3, 0.25, 0.85), 3.0)
		_mono(rv, r, _color_rival, _borde_rival, false, "tirado" if rv.aturdido > 0.0 else "")
	if not portero.is_empty():
		_mono(portero, r, Color(0.95, 0.85, 0.2), Color(0.1, 0.1, 0.1), false, _pose_portero(portero),
			float(portero.get("se_tira", 1.0)))
	# Tuyos
	for i in tuyos.size():
		var p := _a_pantalla(tuyos[i].pos)
		if i == con_pelota and _visto() != "pase" and _visto() != "tiro":
			var pulso := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 160.0)
			draw_arc(p, r + 6.0 + pulso * 3.0, 0, TAU, 32, DORADO, 3.0)
		var festeja: bool = _visto() == "fin" and i == con_pelota and _resultado.get("gol", false)
		_mono(tuyos[i], r, _color_tuyo, _borde_tuyo, true, "festejo" if festeja else "")
		_nombre(p, r, tuyos[i].nombre, i == con_pelota)
	_vaciar_colas()
	_pelota(_pelota_en_pantalla(r), s)
	_dibujar_tiempo(s, tiempo / JA.DURACION)
	_dibujar_mensaje(fuente, DORADO if _resultado.get("gol", false) else Color.WHITE)


## Barra del tiempo que le queda a la jugada (fraccion de 0 a 1).
func _dibujar_tiempo(s: float, fraccion: float) -> void:
	if estado == "festejo" or estado == "repe":
		return
	var barra := Rect2(Vector2(size.x - 236.0, 14.0), Vector2(220.0, 10.0))
	draw_style_box(Estilo.caja(Color(0, 0, 0, 0.4), 5), barra.grow(2))
	var f := clampf(fraccion, 0, 1)
	if f > 0.02:
		var color := Estilo.VERDE if f > 0.5 else (Estilo.AMARILLO if f > 0.25 else Estilo.ROJO)
		draw_style_box(Estilo.caja(color, 5), Rect2(barra.position, Vector2(barra.size.x * f, 10)))


func _dibujar_mensaje(fuente: Font, color: Color) -> void:
	if _mensaje == "" or estado == "festejo" or estado == "repe":
		return
	var tam := 40 if estado == "fin" else 30
	var negrita := _negrita()
	var ancho := negrita.get_string_size(_mensaje, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x
	var pos_m := Vector2((size.x - ancho) / 2.0, size.y * 0.42)
	# Cartel: franja oscura con un borde del color del mensaje.
	var cartel := Rect2(pos_m + Vector2(-26, -tam * 1.05), Vector2(ancho + 52, tam * 1.5))
	var caja := Estilo.caja(Color(Estilo.OSCURO, 0.88), 14)
	caja.border_width_left = 6
	caja.border_color = color
	draw_style_box(caja, cartel)
	draw_string(negrita, pos_m, _mensaje, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, color)


func _linea_rect(rect: Rect2, grosor: float) -> void:
	draw_rect(_rect(rect.position, rect.end), LINEAS, false, grosor)


## Un jugador: un monito animado (scripts/mono.gd) con la camiseta y el
## short del club y su número. mira_arriba = hacia dónde mira quieto.
func _mono(ent: Dictionary, r: float, camiseta: Color, short: Color, mira_arriba: bool,
		pose := "", lado := 1.0) -> void:
	# Se dibujan al final, ordenados de arriba a abajo (el de adelante tapa).
	_cola_monos.append([_a_pantalla(ent.pos).y, func(): _mono_ya(ent, r, camiseta, short, mira_arriba, pose, lado)])


var _cola_monos: Array = []
var _cola_nombres: Array = []


## Dibuja los monos y después los nombres que quedaron en cola.
func _vaciar_colas() -> void:
	_cola_monos.sort_custom(func(a, b): return a[0] < b[0])
	for m in _cola_monos:
		m[1].call()
	for n in _cola_nombres:
		n.call()
	_cola_monos = []
	_cola_nombres = []


func _mono_ya(ent: Dictionary, r: float, camiseta: Color, short: Color, mira_arriba: bool,
		pose: String, lado: float) -> void:
	Mono.dibujar(self, ent, _a_pantalla(ent.pos), r, {"camiseta": camiseta, "short": short,
		"numero": _dorsal(ent), "mira": _dir_pantalla(Vector2(0, -1.0 if mira_arriba else 1.0)),
		"escala": _escala(), "pose": pose, "estirada": _dir_pantalla(Vector2(lado, 0)),
		"portero": ent.get("por", false), "fuente": _negrita()})


## Pose del portero: en el piso si lo gambetearon, estirado si se tiró a un tiro.
func _pose_portero(k: Dictionary) -> String:
	if float(k.get("aturdido", 0.0)) > 0.0:
		return "tirado"
	if (_visto() == "tiro" or _visto() == "fin") and float(k.get("se_tira", 0.0)) != 0.0:
		return "estirada"
	return ""


## La pelota en pantalla: los monos están de pie, así que la pelota baja un
## poco para quedar a sus pies (menos cerca del arco, para que el gol se vea adentro).
func _pelota_en_pantalla(r: float) -> Vector2:
	return _a_pantalla(pelota) + Vector2(0, Mono.PIES * r * clampf(pelota.y / 3.0, 0.0, 1.0))


## Nombre debajo de la ficha, en una pastilla oscura (dorada si lleva la pelota).
## Solo se ve el nombre del que lleva la pelota (o tu defensor que presiona):
## así la cancha no se llena de carteles.
func _nombre(p: Vector2, r: float, nombre: String, destacar := false) -> void:
	if not destacar:
		return
	_cola_nombres.append(func(): _nombre_ya(p, r, nombre, destacar))


func _nombre_ya(p: Vector2, r: float, nombre: String, destacar: bool) -> void:
	var fuente := _negrita()
	var tam := 14
	var ancho := fuente.get_string_size(nombre, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x
	# Arriba de la cabeza (abajo queda la pelota).
	var caja := Rect2(p + Vector2(-ancho / 2.0 - 6, -r * 2.75 - tam - 8), Vector2(ancho + 12, tam + 6))
	draw_style_box(Estilo.caja(DORADO if destacar else Color(Estilo.OSCURO, 0.78), 8), caja)
	draw_string(fuente, caja.position + Vector2(6, tam), nombre, HORIZONTAL_ALIGNMENT_LEFT, -1, tam,
		Estilo.OSCURO if destacar else Color.WHITE)


## Pelota blanca con manchas negras.
func _pelota(pp: Vector2, s: float) -> void:
	var rb := maxf(7.0, 0.6 * s)
	draw_circle(pp + Vector2(2, 4), rb, Color(0, 0, 0, 0.35))
	draw_circle(pp, rb, Color.WHITE)
	draw_circle(pp, rb * 0.36, Color(0.12, 0.12, 0.14))
	for k in 5:
		var a := -PI / 2.0 + k * TAU / 5.0
		draw_circle(pp + Vector2(cos(a), sin(a)) * rb * 0.82, rb * 0.2, Color(0.12, 0.12, 0.14))
	draw_arc(pp, rb, 0, TAU, 24, Color(0.1, 0.1, 0.1), 1.5)


func _dorsal(x: Dictionary) -> int:
	if not x.has("e"):
		return 0
	return int(x.e.j.get("dorsal", 0))


func _negrita() -> Font:
	return get_theme_font("font", &"TextoTitulo")


func _flecha(desde: Vector2, hasta: Vector2, color: Color, grosor: float) -> void:
	var dir := (hasta - desde).normalized()
	if dir == Vector2.ZERO:
		return
	var punta := hasta
	var base := hasta - dir * 22.0
	draw_line(desde, base, color, grosor)
	var lado := Vector2(-dir.y, dir.x) * 13.0
	draw_colored_polygon(PackedVector2Array([punta, base + lado, base - lado]), color)


# ================================================================ AMBIENTE
## Mientras corre el reloj (sin jugada clave) la cancha no queda vacía: los
## 22 juegan solos, como de fondo. La pelota va de pie en pie (la posesión
## sigue a la barra del partido), los equipos se corren con ella y la cámara
## la sigue suave. Un poco antes de una jugada clave, el que ataca lleva la
## pelota hacia el arco (preparar_ataque), así la jugada empieza donde ya
## estaba mirando la cámara. Es solo dibujo: no cambia ningún resultado.
## Coordenadas: las de esta cancha (atacas hacia y = 0; tu arco en y = LARGO).

var _amb: Array = []  # {pos, casa, mira, tuyo, e, por}
var _amb_dueno := -1
var _amb_decide := 0.0
var _amb_vuelo := {}  # {desde, hasta, t, dur, a}
var _amb_ataca := 0  # 0 = libre, 1 = atacas tú, -1 = ataca el rival
## Posesión de tu equipo (0 a 1): la pone el partido.
var amb_posesion := 0.5


## Arma (o actualiza tras un cambio) a los 22 del fondo. Los que ya estaban
## siguen donde estaban.
func ambiente(eq_tuyo: Dictionary, eq_rival: Dictionary, color_tuyo: Array, color_rival: Array) -> void:
	_color_tuyo = color_tuyo[0]
	_borde_tuyo = color_tuyo[1]
	_color_rival = color_rival[0]
	_borde_rival = color_rival[1]
	if _distancia_color(_color_tuyo, _color_rival) < 0.35:
		_color_rival = Color(0.95, 0.95, 0.95) if _color_tuyo.get_luminance() < 0.5 else Color(0.12, 0.12, 0.16)
		_borde_rival = Color(0.1, 0.1, 0.1) if _color_tuyo.get_luminance() < 0.5 else Color(0.9, 0.9, 0.9)
	var antes := _amb
	_amb = []
	for lado in 2:
		var eq: Dictionary = eq_tuyo if lado == 0 else eq_rival
		var form: Array = Juego.tacticas.formacion(eq.plan.formacion).lugares
		for i in eq.a.size():
			var e: Dictionary = eq.a[i]
			var casa: Vector2
			if e.rol == "POR":
				casa = Vector2(34, LARGO - 3.0)
			else:
				var lugar: Array = _lugar_de(form, e.rol, i)
				casa = Vector2(float(lugar[1]) * ANCHO, LARGO - 8.0 - (1.0 - float(lugar[2])) * 46.0)
			if lado == 1:
				casa = Vector2(ANCHO - casa.x, LARGO - casa.y)
			var ent := {"pos": casa, "casa": casa, "mira": casa, "tuyo": lado == 0, "e": e, "por": e.rol == "POR"}
			var n := _amb.size()
			if n < antes.size() and antes[n].tuyo == ent.tuyo:
				ent.pos = antes[n].pos
				ent.mira = antes[n].mira
				if antes[n].has("_ani"):
					ent["_ani"] = antes[n]._ani
			_amb.append(ent)
	if antes.is_empty() or _amb_dueno >= _amb.size():
		reanudar_ambiente("centro")
	queue_redraw()


## Saque después de una jugada: "centro" (tras un gol), "tu_arquero" o
## "su_arquero" (la pelota la tiene ese portero).
func reanudar_ambiente(donde: String) -> void:
	if _amb.is_empty():
		return
	_amb_ataca = 0
	_amb_vuelo = {}
	var quien := -1
	for k in _amb.size():
		var a: Dictionary = _amb[k]
		if donde == "centro":
			a.pos = a.casa.lerp(Vector2(a.casa.x, LARGO / 2.0 + (8.0 if a.tuyo else -8.0)), 0.5)
			if quien < 0 and not a.por and (randf() < 0.5) == a.tuyo:
				quien = k
		elif a.por and a.tuyo == (donde == "tu_arquero"):
			quien = k
	if quien < 0:
		quien = 0
	if donde == "centro":
		_amb[quien].pos = Vector2(34, LARGO / 2.0)
	_amb_dueno = quien
	pelota = _amb[quien].pos + Vector2(0, -0.9)
	_amb_decide = randf_range(0.5, 0.9)


## Un poco antes de una jugada clave: el que va a atacar se lleva la pelota.
func preparar_ataque(tuyo: bool) -> void:
	if _amb.is_empty() or _amb_ataca != 0:
		return
	_amb_ataca = 1 if tuyo else -1
	var mejor := -1
	var mejor_v := INF
	for k in _amb.size():
		var a: Dictionary = _amb[k]
		if a.tuyo != tuyo or a.por:
			continue
		var al_arco: float = a.pos.y if tuyo else LARGO - a.pos.y
		var v: float = al_arco + absf(a.pos.x - 34.0) * 0.4 + a.pos.distance_to(pelota) * 0.5
		if v < mejor_v:
			mejor_v = v
			mejor = k
	if mejor >= 0:
		_amb_pasa(mejor)


func _amb_arco(tuyo: bool) -> Vector2:
	return Vector2(34, 0) if tuyo else Vector2(34, LARGO)


func _amb_mover(d: float) -> void:
	if _amb.is_empty():
		return
	var padre := get_parent()
	if padre != null and "_estado" in padre and str(padre.get("_estado")) != "corriendo":
		return
	var t := Time.get_ticks_msec() / 1000.0
	var con := true
	if _amb_dueno >= 0:
		con = _amb[_amb_dueno].tuyo
	elif not _amb_vuelo.is_empty():
		con = _amb[int(_amb_vuelo.a)].tuyo
	# La pelota.
	if not _amb_vuelo.is_empty():
		_amb_vuelo.t += d
		var f := clampf(_amb_vuelo.t / _amb_vuelo.dur, 0.0, 1.0)
		pelota = _amb_vuelo.desde.lerp(_amb_vuelo.hasta, f)
		if f >= 1.0:
			_amb_dueno = int(_amb_vuelo.a)
			_amb_vuelo = {}
			_amb_decide = randf_range(0.45, 1.1) if _amb_ataca == 0 else 0.35
	elif _amb_dueno >= 0:
		var c: Dictionary = _amb[_amb_dueno]
		var arco := _amb_arco(c.tuyo)
		var al_arco: float = c.pos.distance_to(arco)
		var meta := Vector2(lerpf(c.pos.x, 34.0, 0.3), arco.y)
		var rapidez := 3.2 if _amb_ataca == 0 else 6.0
		if al_arco > (24.0 if _amb_ataca != 0 else 30.0) and not c.por:
			c.pos = _dentro_amb(c.pos.move_toward(meta, rapidez * d))
		pelota = c.pos + (meta - c.pos).normalized() * 0.9
		_amb_decide -= d
		if _amb_decide <= 0.0 and _amb_ataca == 0:
			_amb_decidir()
	# Los jugadores: el bloque se corre con la pelota.
	var mas_cerca := -1
	var mas_cerca_d := INF
	for k in _amb.size():
		var a: Dictionary = _amb[k]
		if a.tuyo != con and not a.por:
			var dd: float = a.pos.distance_to(pelota)
			if dd < mas_cerca_d:
				mas_cerca_d = dd
				mas_cerca = k
	for k in _amb.size():
		var a: Dictionary = _amb[k]
		if k == _amb_dueno:
			continue
		var objetivo: Vector2
		var vel := 5.0
		if a.por:
			var arco := Vector2(34, LARGO - 1.5) if a.tuyo else Vector2(34, 1.5)
			objetivo = arco + Vector2((pelota.x - 34.0) * 0.12, 0)
			vel = 3.0
		elif not _amb_vuelo.is_empty() and k == int(_amb_vuelo.a):
			objetivo = _amb_vuelo.hasta
			vel = 7.0
		elif k == mas_cerca:
			objetivo = pelota.lerp(_amb_arco(not a.tuyo), 0.04)
			vel = 5.5
		else:
			var empuje := 13.0 if a.tuyo == con else -5.0
			var hacia := -1.0 if a.tuyo else 1.0
			objetivo = a.casa + Vector2((pelota.x - 34.0) * 0.3, (pelota.y - LARGO / 2.0) * 0.35 + empuje * hacia)
			objetivo += Vector2(sin(t * 0.6 + k * 1.7) * 2.0, cos(t * 0.45 + k * 2.3) * 1.5)
		a.mira = a.mira.lerp(_dentro_amb(objetivo), 1.0 - exp(-2.5 * d))
		a.pos = a.pos.move_toward(a.mira, vel * d)


func _dentro_amb(p: Vector2) -> Vector2:
	return Vector2(clampf(p.x, 1.5, ANCHO - 1.5), clampf(p.y, 1.0, LARGO - 1.0))


## El que tiene la pelota la pasa: casi siempre a un compañero (más hacia
## adelante); a veces se la quitan (según la posesión).
func _amb_decidir() -> void:
	var c: Dictionary = _amb[_amb_dueno]
	var arco := _amb_arco(c.tuyo)
	var suya := amb_posesion if c.tuyo else 1.0 - amb_posesion
	var pierde := randf() < 0.32 * (1.0 - suya) * 2.0
	var cerca_arco: bool = c.pos.distance_to(arco) < 32.0
	var mejor := -1
	var mejor_v := -INF
	for k in _amb.size():
		var a: Dictionary = _amb[k]
		if k == _amb_dueno or a.por:
			continue
		var dist: float = a.pos.distance_to(c.pos)
		if dist < 6.0 or dist > 32.0:
			continue
		var es_mio: bool = a.tuyo == c.tuyo
		if es_mio == pierde:
			continue  # pierde: solo rivales; si no, solo compañeros
		var avance: float = c.pos.distance_to(arco) - a.pos.distance_to(arco)
		var v := -dist * 0.15 + randf() * 6.0
		if pierde:
			v = -dist
		elif cerca_arco:
			v -= maxf(0.0, avance) * 0.6  # cerca del área: la mueven para atrás
		else:
			v += avance * 0.35
		if v > mejor_v:
			mejor_v = v
			mejor = k
	if mejor < 0:
		_amb_decide = 0.4
		return
	_amb_pasa(mejor)


func _amb_pasa(k: int) -> void:
	var c: Dictionary = _amb[_amb_dueno] if _amb_dueno >= 0 else {}
	var desde := pelota
	var hasta: Vector2 = _amb[k].pos
	if _amb_ataca != 0 and _amb[k].tuyo == (_amb_ataca == 1):
		# Pase en profundidad: hacia el arco.
		hasta = hasta.move_toward(_amb_arco(_amb[k].tuyo), 4.0)
	if not c.is_empty():
		Mono.accion(c, "patada", _dir_pantalla(hasta - desde))
	_amb_vuelo = {"desde": desde, "hasta": hasta, "t": 0.0, "dur": maxf(0.25, desde.distance_to(hasta) / 20.0), "a": k}
	_amb_dueno = -1


func _dibujar_ambiente(s: float) -> void:
	var r := _radio_ficha()
	for a in _amb:
		var camiseta: Color = _color_tuyo if a.tuyo else _color_rival
		var short: Color = _borde_tuyo if a.tuyo else _borde_rival
		if a.por:
			camiseta = Color(0.3, 0.85, 0.55) if a.tuyo else Color(0.95, 0.85, 0.2)
			short = Color(0.05, 0.2, 0.1) if a.tuyo else Color(0.1, 0.1, 0.1)
		_mono(a, r, camiseta, short, a.tuyo)
	_vaciar_colas()
	_pelota(_pelota_en_pantalla(r), s)
