extends "res://scripts/jugada_clave.gd"
## DEFENSA CLAVE: una ocasión del rival que defiendes, en la misma cancha
## vista desde arriba (tu arco es el de arriba). Tus defensores y tu portero
## se mueven solos; tú solo eliges CUÁNDO meter la entrada:
##   - Cuando tu defensor llega al que lleva la pelota, un anillo se cierra
##     sobre el atacante. Desliza el dedo cuando el anillo está en verde:
##     tu defensor se barre HACIA DONDE DESLIZAS (izquierda, derecha, lo que
##     sea). Si la barrida pasa por el atacante, hay entrada; si no, al vacío.
##   - Si te barres antes de tiempo, te pasa o haces falta (tiro libre o penal).
##   - Si no tocas, al cerrarse el anillo el atacante intenta gambetearte.
##   - Contra un buen regateador la ventana verde es más corta.
## Todo depende de los atributos, la energía, el esfuerzo y el estilo de los
## dos equipos. Los números están en datos/jugadas.gd (DEFENSA).
## Al terminar avisa con "terminada" ({gol, texto, acciones, defensa: true});
## gol = true si el rival te hizo un gol.

const ROJO := Color(1.0, 0.35, 0.3)
const VERDE := Color(0.45, 0.9, 0.5)
const NOTA_DEF := {"entrada": 0.15, "entrada_fallida": -0.06, "falta": -0.15, "corte": 0.12,
	"bloqueo": 0.12, "atajada": 0.25, "atajada_penal": 0.4, "gambeteado": -0.05}

var atacantes: Array = []  # rival: {pos, casa, e, nombre, aturdido}
var defensores: Array = []  # tuyos: {pos, mira, e, nombre, aturdido, q, reac, intento}
var mi_portero: Dictionary = {}
var lleva := -1  # atacante con la pelota
var activo := -1  # tu defensor que presiona (lo elige la IA)
var _decide_t := 0.0
var _pase_a := -1
var _pase_aviso := 0.0
var _anillo_t := 0.0  # avance del anillo (0 a DEF_CICLO); -1 = fuera de alcance
var _tocado := false  # ya tocaste en este anillo
var _marcas := {}
var _marcas_t := 0.0
var _tiro := {}
var _balon_parado_t := 0.0
var _balon_parado := {}
var _estilo_tuyo := 1
var _barrida := {}  # tu barrida en curso: {k, dir, t, a_tiempo}
## Para las pruebas (herramientas/probar_defensa.gd): ventana del anillo actual.
var ventana := 0.2


# ================================================================ PREPARAR

func empezar(eq_tuyo: Dictionary, eq_rival: Dictionary, color_tuyo: Array, color_rival: Array) -> void:
	_color_tuyo = color_tuyo[0]
	_borde_tuyo = color_tuyo[1]
	_color_rival = color_rival[0]
	_borde_rival = color_rival[1]
	if _distancia_color(_color_tuyo, _color_rival) < 0.35:
		_color_rival = Color(0.95, 0.95, 0.95) if _color_tuyo.get_luminance() < 0.5 else Color(0.12, 0.12, 0.16)
		_borde_rival = Color(0.1, 0.1, 0.1) if _color_tuyo.get_luminance() < 0.5 else Color(0.9, 0.9, 0.9)
	_esfuerzo_tuyo = float(T.ESFUERZO[int(eq_tuyo.plan.esfuerzo)].puntos)
	_esfuerzo_rival = float(T.ESFUERZO[int(eq_rival.plan.esfuerzo)].puntos)
	_estilo_rival = clampi(int(eq_rival.plan.get("estilo", 1)), 0, 2)
	_estilo_tuyo = clampi(int(eq_tuyo.plan.get("estilo", 1)), 0, 2)
	var form_t: Array = Juego.tacticas.formacion(eq_tuyo.plan.formacion).lugares
	var form_r: Array = Juego.tacticas.formacion(eq_rival.plan.formacion).lugares
	var corrida := Vector2(randf_range(-9.0, 9.0), randf_range(-3.0, 6.0))
	# Atacantes: los más adelantados del rival (más si juega ofensivo).
	atacantes = []
	var candidatos := []
	for i in eq_rival.a.size():
		var e: Dictionary = eq_rival.a[i]
		if e.rol == "POR":
			continue
		var lugar: Array = _lugar_de(form_r, e.rol, i)
		candidatos.append({"e": e, "x": float(lugar[1]), "y": float(lugar[2])})
	candidatos.sort_custom(func(a, b): return a.y < b.y)
	for c in candidatos.slice(0, JA.DEF_ATACANTES + _estilo_rival):
		var pos := _dentro(Vector2(c.x * ANCHO, 5.0 + c.y * 56.0) + corrida
			+ Vector2(randf_range(-2.5, 2.5), randf_range(-2.0, 2.0)))
		atacantes.append({"pos": pos, "casa": pos, "e": c.e, "nombre": _apellido(str(c.e.j.nombre)), "aturdido": 0.0})
	# Tus defensores: los de atrás (y los medios de contención).
	defensores = []
	mi_portero = {}
	var mios := []
	for i in eq_tuyo.a.size():
		var e: Dictionary = eq_tuyo.a[i]
		var lugar: Array = _lugar_de(form_t, e.rol, i)
		if e.rol == "POR":
			mi_portero = {"pos": Vector2(34, 1.2), "mira": Vector2(34, 1.2), "e": e, "aturdido": 0.0, "por": true}
			continue
		if float(lugar[2]) >= 0.45:
			mios.append({"e": e, "x": float(lugar[1]), "y": float(lugar[2])})
	mios.sort_custom(func(a, b): return a.y > b.y)
	for c in mios.slice(0, 6):
		var pos := Vector2((1.0 - c.x) * ANCHO, (1.0 - c.y) * 62.0 - 2.0)
		pos.x += corrida.x * 0.6
		pos.y += JA.ESTILO_LINEA[_estilo_tuyo]
		pos += Vector2(randf_range(-1.5, 1.5), randf_range(-1.5, 1.5))
		pos = _dentro(pos)
		var q := _calidad(_atributo(c.e, 4, true))
		defensores.append({"pos": pos, "mira": pos, "e": c.e, "nombre": _apellido(str(c.e.j.nombre)),
			"aturdido": 0.0, "q": q, "reac": lerpf(JA.IA_REACCION_MALO, JA.IA_REACCION_BUENO, q), "intento": 0.0})
	if atacantes.is_empty() or defensores.is_empty():
		_terminar(false, "El rival no llegó")
		return
	# Quién lleva la pelota: un atacante entre 20 y 38 m del arco.
	var opciones := []
	for k in atacantes.size():
		if atacantes[k].pos.y > 18.0 and atacantes[k].pos.y < 38.0:
			opciones.append(k)
	lleva = opciones.pick_random() if not opciones.is_empty() else atacantes.size() - 1
	var dueno: Vector2 = atacantes[lleva].pos
	for d in defensores:
		if d.pos.distance_to(dueno) < 5.0:
			var lejos: Vector2 = (d.pos - dueno).normalized() if d.pos != dueno else Vector2.UP
			d.pos = _dentro(dueno + lejos * 5.0)
			d.mira = d.pos
	pelota = dueno + Vector2(0, -0.9)
	tiempo = JA.DEF_DURACION
	activo = _defensor_mas_cerca(dueno)
	_decide_t = 0.6
	_pase_a = -1
	_pase_aviso = 0.0
	_anillo_t = -1.0
	_tocado = false
	_marcas = {}
	_marcas_t = 0.0
	_tiro = {}
	_balon_parado = {}
	_barrida = {}
	_resultado = {}
	acciones = {}
	_mensaje = ""
	_tocando = false
	_arrastrando = false
	estado = "listo"
	_avisar("¡Ataca el rival!")
	queue_redraw()


func esperar() -> void:
	atacantes = []
	defensores = []
	mi_portero = {}
	super.esperar()


func _defensor_mas_cerca(p: Vector2) -> int:
	var mejor := -1
	var mejor_d := INF
	for k in defensores.size():
		var d: float = defensores[k].pos.distance_to(p)
		if defensores[k].aturdido > 0.0:
			d += 6.0
		if d < mejor_d:
			mejor_d = d
			mejor = k
	return mejor


func _valor_mi_portero() -> float:
	if mi_portero.is_empty():
		return 35.0
	var e: Dictionary = mi_portero.e
	if e.j.pos != "POR":
		return 35.0
	return 0.3 * _atributo(e, 0, true) + 0.4 * _atributo(e, 3, true) + 0.3 * _atributo(e, 5, true)


func _accion_def(id: String, tipo: String) -> void:
	acciones[id] = float(acciones.get(id, 0.0)) + float(NOTA_DEF[tipo])


func _lleva_pos() -> Vector2:
	return atacantes[lleva].pos if lleva >= 0 else pelota


# ================================================================ TOQUES

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_tocando = true
			_toque_inicio = event.position
			_toque_ahora = event.position
		elif _tocando:
			_tocando = false
			var mov: Vector2 = event.position - _toque_inicio
			if estado == "listo":
				if mov.length() >= JA.DEF_DESLIZ_MIN_PX:
					deslizar(_dir_cancha(mov))
				elif _mensaje == "":
					_avisar("Desliza el dedo hacia el atacante")
		accept_event()
	elif event is InputEventMouseMotion and _tocando:
		_toque_ahora = event.position
		accept_event()


## Deslizaste el dedo: tu defensor se barre HACIA DONDE DESLIZASTE (dir va
## en la cancha). Si la barrida pasa por el atacante con el anillo en verde,
## puedes robarla; si no apuntas bien, te barres al vacío y quedas en el piso.
func deslizar(dir: Vector2) -> void:
	if estado != "listo" or activo < 0 or dir == Vector2.ZERO or not _barrida.is_empty():
		return
	var df: Dictionary = defensores[activo]
	if df.aturdido > 0.0:
		return
	var en_verde := _anillo_t >= 0.0 and not _tocado and _anillo_t >= JA.DEF_CICLO - ventana
	if _anillo_t >= 0.0:
		_tocado = true
	_barrida = {"k": activo, "dir": dir.normalized(), "t": JA.DEF_BARRIDA_DUR, "a_tiempo": en_verde}
	Mono.accion(df, "barrida", _dir_pantalla(dir))


## Avanza la barrida: el defensor se tira en línea recta; si toca al
## atacante, se decide la entrada.
func _avanzar_barrida(d: float) -> void:
	var k := int(_barrida.k)
	var df: Dictionary = defensores[k]
	var c: Dictionary = atacantes[lleva]
	var antes: Vector2 = df.pos
	df.pos = _dentro(df.pos + _barrida.dir * JA.DEF_BARRIDA_VEL * d)
	df.mira = df.pos
	_barrida.t -= d
	# Toca al atacante si pasa cerca de él en este tramo de la barrida.
	var punto := Geometry2D.get_closest_point_to_segment(c.pos, antes, df.pos)
	if punto.distance_to(c.pos) <= JA.DEF_BARRIDA_CONTACTO:
		var a_tiempo: bool = _barrida.a_tiempo
		_barrida = {}
		_entrada(df, c, a_tiempo)
		return
	if _barrida.t <= 0.0:
		_barrida = {}
		_accion_def(str(df.e.j.id), "entrada_fallida")
		df.aturdido = JA.DEF_BARRIDA_FALLA
		_anillo_t = -1.0
		_avisar("¡Barrida al vacío!")
		_marcas_t = 0.0


## Para las pruebas y para el toque: barrida directo hacia el atacante.
func tocar() -> void:
	if activo >= 0 and lleva >= 0:
		deslizar(atacantes[lleva].pos - defensores[activo].pos)


## La barrida llegó al atacante: entrada (a tiempo o no).
func _entrada(df: Dictionary, c: Dictionary, a_tiempo: bool) -> void:
	if a_tiempo and randf() < _prob_entrada(df, c):
		_accion_def(str(df.e.j.id), "entrada")
		_terminar(false, "¡Entrada limpia de %s!" % df.nombre)
		return
	var p_falta := 0.0
	if not a_tiempo:
		p_falta = JA.DEF_FALTA_BASE + (JA.DEF_FALTA_ATRAS if _desde_atras(df, c) else 0.0) \
			+ maxf(0.0, 70.0 - _atributo(df.e, 4, true)) * JA.DEF_FALTA_POR_PUNTO_MALO
	if randf() < p_falta:
		_accion_def(str(df.e.j.id), "falta")
		_falta(c.pos)
		return
	_accion_def(str(df.e.j.id), "entrada_fallida")
	_pasado(df, "¡Muy pronto! Te pasó" if not a_tiempo else "¡Ganó el duelo! Te pasó")


func _pasado(df: Dictionary, texto: String) -> void:
	df.aturdido = JA.DEF_ATURDIDO
	_anillo_t = -1.0
	_avisar(texto)
	_marcas_t = 0.0


## Avanza el anillo de la entrada. Si se cierra sin que toques, el atacante
## intenta gambetearte.
func _anillo(d: float) -> void:
	if activo < 0 or defensores[activo].aturdido > 0.0 \
			or defensores[activo].pos.distance_to(_lleva_pos()) > JA.DEF_ALCANCE:
		_anillo_t = -1.0
		return
	var df: Dictionary = defensores[activo]
	var c: Dictionary = atacantes[lleva]
	if _anillo_t < 0.0:
		_anillo_t = 0.0
		_tocado = false
		var diferencia := _atributo(df.e, 4, true) - _atributo(c.e, 3, false)
		ventana = clampf(JA.DEF_VENTANA_BASE + diferencia * JA.DEF_VENTANA_POR_PUNTO, JA.DEF_VENTANA_MIN, JA.DEF_VENTANA_MAX)
	_anillo_t += d
	if _anillo_t < JA.DEF_CICLO:
		return
	_anillo_t = -1.0
	if _tocado:
		return
	var p := JA.DEF_GAMBETA_BASE + (_atributo(c.e, 3, false) - _atributo(df.e, 4, true)) * JA.DEF_GAMBETA_POR_PUNTO
	if randf() < clampf(p, 0.15, 0.85):
		_accion_def(str(df.e.j.id), "gambeteado")
		_pasado(df, "¡Lo gambeteó!")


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
	if estado == "parado":
		_balon_parado_t -= delta
		if _balon_parado_t <= 0.0:
			_rival_tira(int(_balon_parado.tirador), _balon_parado.desde, _balon_parado.tipo)
		queue_redraw()
		return
	var d := delta
	if estado == "listo" or estado == "pase":
		tiempo -= d
		if tiempo <= 0.0:
			_terminar(false, "¡Bien defendido! Se les acabó la jugada")
			return
	_mover_atacantes(d)
	_mover_defensores(d)
	_mover_mi_portero(d)
	match estado:
		"listo":
			var c: Dictionary = atacantes[lleva]
			pelota = c.pos + Vector2(0, -0.9)
			if not _barrida.is_empty():
				_avanzar_barrida(d)
			if estado == "listo":
				_anillo(d)
			if estado == "listo":
				_robos_companeros()
			if estado == "listo":
				_decidir(d)
		"pase":
			_vuelo_t += d
			var t := clampf(_vuelo_t / _vuelo_dur, 0.0, 1.0)
			pelota = _vuelo_desde.lerp(_vuelo_hasta, t)
			if t > 0.12 and _cortes_def():
				queue_redraw()
				return
			if t >= 1.0:
				_llega_pase()
		"tiro":
			_vuelo_t += d
			var t := clampf(_vuelo_t / _vuelo_dur, 0.0, 1.0)
			pelota = _vuelo_desde.lerp(_vuelo_hasta, t)
			if t >= 1.0:
				_resolver_tiro()
	queue_redraw()


# ---------------------------------------------------------------- Atacantes

func _mover_atacantes(d: float) -> void:
	var arco := Vector2(34, 0)
	var t := Time.get_ticks_msec() / 1000.0
	for k in atacantes.size():
		var a: Dictionary = atacantes[k]
		a.aturdido = maxf(0.0, a.aturdido - d)
		if a.aturdido > 0.0 or estado == "tiro" or estado == "parado":
			continue
		var vel := _velocidad(a.e, false)
		var objetivo: Vector2
		if k == lleva and estado == "listo":
			# Conduce hacia el arco, esquivando al defensor más cercano.
			var meta := Vector2(34.0 + (a.pos.x - 34.0) * 0.45, 9.0)
			var dir: Vector2 = (meta - a.pos).normalized()
			var cerca := _defensor_mas_cerca(a.pos)
			if cerca >= 0:
				var dd: float = defensores[cerca].pos.distance_to(a.pos)
				if dd < 5.0 and dd > 0.01 and defensores[cerca].aturdido <= 0.0:
					var lejos: Vector2 = (a.pos - defensores[cerca].pos).normalized()
					lejos.y = minf(lejos.y, 0.3)
					dir = (dir + lejos * (5.0 - dd) / 5.0 * 1.1).normalized()
			var factor := JA.DEF_VEL_CONDUCE * (0.45 if _pase_aviso > 0.0 else 1.0)
			a.pos = _dentro(a.pos + dir * vel * factor * d)
			continue
		if estado == "pase" and k == _pase_a:
			objetivo = _vuelo_hasta
			a.pos = a.pos.move_toward(objetivo, vel * d)
			continue
		# Los demás se desmarcan: avanzan hacia el área y se alejan de su marca.
		a.casa.y = maxf(8.0, a.casa.y - 1.1 * d)
		objetivo = a.casa + Vector2(sin(t * 0.7 + k * 1.9) * 2.5, cos(t * 0.5 + k) * 1.5)
		var marca := _defensor_mas_cerca(a.pos)
		if marca >= 0:
			var dm: float = defensores[marca].pos.distance_to(a.pos)
			if dm < 4.0 and dm > 0.01:
				objetivo += (a.pos - defensores[marca].pos).normalized() * (4.0 - dm) * 1.3
		a.pos = a.pos.move_toward(_dentro(objetivo), vel * JA.DEF_VEL_DESMARQUE * d)
	# No se amontonan.
	for k in atacantes.size():
		for m in range(k + 1, atacantes.size()):
			var v: Vector2 = atacantes[m].pos - atacantes[k].pos
			if v.length() < 2.0 and v.length() > 0.01:
				var empuje := v.normalized() * (2.0 - v.length()) * 0.5
				if k != lleva:
					atacantes[k].pos -= empuje
				if m != lleva:
					atacantes[m].pos += empuje
	if lleva >= 0:
		atacantes[lleva].pos.x = clampf(atacantes[lleva].pos.x, 2.0, ANCHO - 2.0)


## El que lleva la pelota decide: tirar, pasar o seguir.
func _decidir(d: float) -> void:
	if _pase_aviso > 0.0:
		_pase_aviso -= d
		if _pase_aviso <= 0.0:
			_rival_pasa(_pase_a)
		return
	_decide_t -= d
	if _decide_t > 0.0:
		return
	_decide_t = 0.25
	var c: Dictionary = atacantes[lleva]
	var arco := Vector2(34, 0)
	var dist: float = c.pos.distance_to(arco)
	var jugado := JA.DEF_DURACION - tiempo
	var urgente := tiempo < 2.2
	var presion := INF
	for df in defensores:
		if df.aturdido <= 0.0:
			presion = minf(presion, df.pos.distance_to(c.pos))
	if jugado > JA.DEF_TIRO_MINIMO:
		var libre := _linea_libre(c.pos, arco, 1.2)
		if dist < JA.DEF_TIRO_SEGURO or (urgente and dist < 32.0) \
				or (dist < JA.DEF_TIRO_LEJANO and libre and randf() < JA.DEF_PROB_TIRO_LEJANO):
			_rival_tira(lleva, c.pos, "tiro")
			return
	if presion < JA.DEF_PASA_SI_PRESION and randf() < JA.DEF_PROB_PASE:
		var mejor := -1
		var mejor_v := -INF
		for k in atacantes.size():
			if k == lleva or atacantes[k].aturdido > 0.0:
				continue
			var a: Dictionary = atacantes[k]
			var marca := INF
			for df in defensores:
				marca = minf(marca, df.pos.distance_to(a.pos))
			var v: float = minf(marca, 6.0) - a.pos.distance_to(arco) * 0.15
			if not _linea_libre(c.pos, a.pos, 1.0):
				v -= 3.0
			if v > mejor_v:
				mejor_v = v
				mejor = k
		if mejor >= 0:
			_pase_a = mejor
			_pase_aviso = JA.DEF_PASE_AVISO


func _linea_libre(desde: Vector2, hasta: Vector2, radio: float) -> bool:
	for df in defensores:
		if df.aturdido > 0.0:
			continue
		var p := Geometry2D.get_closest_point_to_segment(df.pos, desde, hasta)
		if df.pos.distance_to(p) < radio and p.distance_to(desde) > 1.0:
			return false
	return true


func _rival_pasa(k: int) -> void:
	var pasador: Dictionary = atacantes[lleva]
	var receptor: Dictionary = atacantes[k]
	var dist: float = pasador.pos.distance_to(receptor.pos)
	var q := _calidad(_atributo(pasador.e, 2, false))
	var error := JA.ERROR_PASE_BASE + dist * JA.ERROR_PASE_POR_METRO * (1.5 - q)
	var llega := _dentro(receptor.pos + Vector2(randfn(0.0, error), randfn(0.0, error)))
	_pasador_e = pasador.e
	Mono.accion(pasador, "patada", _dir_pantalla(receptor.pos - pasador.pos))
	_intentaron = {}
	_vuelo_desde = pelota
	_vuelo_hasta = llega
	_vuelo_dur = maxf(0.25, dist / (15.0 + _atributo(pasador.e, 2, false) * 0.06))
	_vuelo_t = 0.0
	_receptor = k
	_pase_aviso = 0.0
	estado = "pase"


func _llega_pase() -> void:
	var r: Dictionary = atacantes[_receptor]
	var alcance: float = JA.ALCANCE_CONTROL + (_atributo(r.e, 0, false) - 70.0) * 0.02
	if r.pos.distance_to(_vuelo_hasta) > alcance:
		_terminar(false, "Pase largo: la pelota se fue")
		return
	lleva = _receptor
	_pase_a = -1
	r.pos = _vuelo_hasta
	estado = "listo"
	_decide_t = 0.45
	_anillo_t = -1.0
	_marcas_t = 0.0


## Mientras la pelota viaja, el defensor que mandaste a cortar (o uno que
## la tenga muy cerca) se tira a cortarla, una vez por pase.
func _cortes_def() -> bool:
	for k in defensores.size():
		var df: Dictionary = defensores[k]
		if df.aturdido > 0.0 or _intentaron.has(k):
			continue
		var dist: float = df.pos.distance_to(pelota)
		if dist > JA.DEF_CORTE_RADIO:
			continue
		_intentaron[k] = true
		var p := clampf(JA.CORTE_BASE + (_atributo(df.e, 4, true) - _atributo(_pasador_e, 2, false)) * JA.CORTE_POR_PUNTO
			- dist * 0.15 - JA.DEF_CORTE_MENOS, 0.05, 0.85)
		if randf() < p:
			_accion_def(str(df.e.j.id), "corte")
			_terminar(false, "¡%s cortó el pase!" % df.nombre)
			return true
		df.aturdido = JA.CORTE_FALLIDO
	if not mi_portero.is_empty() and not _intentaron.has("por") and pelota.y < 16.5 \
			and mi_portero.pos.distance_to(pelota) < JA.RADIO_CORTE + 0.4:
		_intentaron["por"] = true
		if randf() < JA.PORTERO_CORTE + 0.3 * _calidad(_valor_mi_portero()):
			_accion_def(str(mi_portero.e.j.id), "corte")
			_terminar(false, "¡Tu portero se quedó con el pase!")
			return true
	return false


# ---------------------------------------------------------------- Defensores

func _repartir_marcas() -> void:
	_marcas = {}
	# Presiona el que llega antes (si cambia, el anillo empieza de nuevo).
	if lleva >= 0 and estado == "listo":
		var mejor := -1
		var mejor_t := INF
		for k in defensores.size():
			if defensores[k].aturdido > 0.0:
				continue
			var t: float = defensores[k].pos.distance_to(_lleva_pos()) / _velocidad(defensores[k].e, true)
			if k == activo:
				t -= 0.3  # no cambia por poco
			if t < mejor_t:
				mejor_t = t
				mejor = k
		if mejor != activo and _barrida.is_empty():
			activo = mejor
			_anillo_t = -1.0
	var libres := []
	for k in defensores.size():
		if k != activo and defensores[k].aturdido <= 0.0:
			libres.append(k)
	var arco := Vector2(34, 0)
	var peligrosos := []
	for k in atacantes.size():
		if k != lleva:
			peligrosos.append(k)
	peligrosos.sort_custom(func(a, b): return atacantes[a].pos.distance_to(arco) < atacantes[b].pos.distance_to(arco))
	for k in peligrosos:
		if libres.is_empty():
			break
		var mejor := 0
		for n in libres.size():
			if defensores[libres[n]].pos.distance_to(atacantes[k].pos) < defensores[libres[mejor]].pos.distance_to(atacantes[k].pos):
				mejor = n
		_marcas[libres[mejor]] = {"tipo": "marca", "a": k}
		libres.remove_at(mejor)
	var n := 0
	for k in libres:
		_marcas[k] = {"tipo": "cubre", "a": n}
		n += 1


func _mover_defensores(d: float) -> void:
	_marcas_t -= d
	if _marcas_t <= 0.0:
		_repartir_marcas()
		_marcas_t = JA.IA_RECALCULO
	var arco := Vector2(34, 0)
	for k in defensores.size():
		var df: Dictionary = defensores[k]
		df.aturdido = maxf(0.0, df.aturdido - d)
		df.intento = maxf(0.0, df.intento - d)
		if df.aturdido > 0.0 or estado == "parado" or (not _barrida.is_empty() and k == int(_barrida.k)):
			continue
		var vel := _velocidad(df.e, true)
		if k == activo and lleva >= 0 and estado == "listo":
			# Presiona: se pone entre la pelota y el arco, pegado al atacante.
			var c := _lleva_pos()
			var meta := c + (arco - c).normalized() * 1.3
			df.pos = df.pos.move_toward(meta, vel * JA.DEF_VEL_PRESION * d)
			df.mira = df.pos
			continue
		if estado == "tiro":
			continue
		var objetivo: Vector2 = df.pos
		var rol: Dictionary = _marcas.get(k, {"tipo": "cubre", "a": 0})
		match str(rol.tipo):
			"contiene":
				var c := _lleva_pos()
				objetivo = c + (arco - c).normalized() * 3.0
			"marca":
				var a: Vector2 = atacantes[int(rol.a)].pos
				var dir := ((arco - a).normalized() * 0.65 + (pelota - a).normalized() * 0.35).normalized()
				objetivo = a + dir * lerpf(JA.MARCA_LEJOS, JA.MARCA_CERCA, float(df.q))
				if estado == "pase" and int(rol.a) == _receptor:
					objetivo = _vuelo_hasta
			_:
				objetivo = arco.lerp(pelota, 0.4) + Vector2((float(rol.a) - 0.5) * 6.0, 0)
		df.mira = df.mira.lerp(objetivo, 1.0 - exp(-float(df.reac) * d))
		df.pos = df.pos.move_toward(_dentro(df.mira), vel * JA.DEF_VEL_COMPANEROS * d)
	for k in defensores.size():
		for m in range(k + 1, defensores.size()):
			var v: Vector2 = defensores[m].pos - defensores[k].pos
			if v.length() < 1.8 and v.length() > 0.01:
				var empuje := v.normalized() * (1.8 - v.length()) * 0.5
				defensores[k].pos -= empuje
				defensores[m].pos += empuje


## Tus compañeros meten la pierna si el atacante pasa pegado a ellos.
func _robos_companeros() -> void:
	var c: Dictionary = atacantes[lleva]
	for k in defensores.size():
		var df: Dictionary = defensores[k]
		if k == activo or df.aturdido > 0.0 or df.intento > 0.0 \
				or df.pos.distance_to(c.pos) > JA.DEF_RADIO_COMPANERO:
			continue
		df.intento = 1.5
		var p := _prob_entrada(df, c) * JA.DEF_ROBO_COMPANERO
		if randf() < p:
			Mono.accion(df, "barrida", _dir_pantalla(c.pos - df.pos))
			_accion_def(str(df.e.j.id), "entrada")
			_terminar(false, "¡%s le quitó la pelota!" % df.nombre)
			return


func _prob_entrada(df: Dictionary, c: Dictionary) -> float:
	var defiende := 0.7 * _atributo(df.e, 4, true) + 0.3 * _atributo(df.e, 5, true)
	var protege := 0.5 * _atributo(c.e, 3, false) + 0.5 * _atributo(c.e, 5, false)
	var p := JA.DEF_ENTRADA_BASE + (defiende - protege) * JA.DEF_ENTRADA_POR_PUNTO
	if _desde_atras(df, c):
		p *= JA.DEF_DESDE_ATRAS
	return clampf(p, 0.08, 0.9)


## El defensor está más lejos del arco que el atacante: ya lo pasaron.
func _desde_atras(df: Dictionary, c: Dictionary) -> bool:
	return df.pos.y > c.pos.y + 0.8


## Falta: penal en el área, tiro libre si está cerca y, si no, sin peligro.
func _falta(p: Vector2) -> void:
	var en_area := p.y < 16.5 and absf(p.x - 34.0) < 20.16
	if en_area:
		_balon_parado = {"tirador": _mejor_tirador(), "desde": Vector2(34, 11), "tipo": "penal"}
		_avisar("¡PENAL!")
	elif p.distance_to(Vector2(34, 0)) < JA.DEF_TIRO_LIBRE_MAX:
		_balon_parado = {"tirador": _mejor_tirador(), "desde": p, "tipo": "libre"}
		_avisar("Falta: tiro libre peligroso")
	else:
		# Lejos del arco: sacan rápido y siguen atacando; tu defensor quedó atrás.
		defensores[activo].aturdido = JA.DEF_ATURDIDO
		_anillo_t = -1.0
		_avisar("Falta: sacan rápido y siguen")
		return
	estado = "parado"
	_balon_parado_t = 1.3
	pelota = _balon_parado.desde
	_mensaje_t = 1.3


func _mejor_tirador() -> int:
	var mejor := lleva
	for k in atacantes.size():
		if _atributo(atacantes[k].e, 1, false) > _atributo(atacantes[mejor].e, 1, false):
			mejor = k
	return mejor


# ---------------------------------------------------------------- Portero

func _mover_mi_portero(d: float) -> void:
	if mi_portero.is_empty():
		return
	var arco := Vector2(34, 0)
	var qp := _calidad(_valor_mi_portero())
	if estado == "tiro":
		mi_portero.pos = mi_portero.pos.move_toward(_portero_vuela, (6.0 + 3.0 * qp) * d)
		return
	var foco := _vuelo_hasta if estado == "pase" else pelota
	var dist := foco.distance_to(arco)
	var salida := clampf((32.0 - dist) / 22.0, 0.0, 1.0) * lerpf(JA.PORTERO_SALIDA_MIN, JA.PORTERO_SALIDA_MAX, qp)
	var objetivo := arco + (foco - arco).normalized() * (1.2 + salida)
	objetivo.y = maxf(objetivo.y, 0.8)
	objetivo.x = clampf(34.0 + (objetivo.x - 34.0) * JA.PORTERO_CIERRA, PALO_IZQ + 0.8, PALO_DER - 0.8)
	mi_portero.mira = mi_portero.mira.lerp(objetivo, 1.0 - exp(-(3.0 + 4.0 * qp) * d))
	mi_portero.pos = mi_portero.pos.move_toward(mi_portero.mira, (JA.PORTERO_VELOCIDAD + 2.0 * qp) * d)


# ---------------------------------------------------------------- Tiro rival

## tipo: "tiro", "penal" o "libre".
func _rival_tira(k: int, desde: Vector2, tipo: String) -> void:
	var tirador: Dictionary = atacantes[k]
	Mono.accion(tirador, "patada", _dir_pantalla(Vector2(34, 0) - desde))
	var q := _calidad(_atributo(tirador.e, 1, false))
	var dist := desde.distance_to(Vector2(34, 0))
	if tipo == "penal" and not mi_portero.is_empty():
		mi_portero.pos = Vector2(34, 0.8)
	# Apunta lejos del portero (a veces al otro palo).
	var kp: Vector2 = mi_portero.get("pos", Vector2(34, 1.2))
	var lado := -1.0 if kp.x > 34.0 else 1.0
	if randf() < 0.35:
		lado = -lado
	var x_apunta := 34.0 + lado * randf_range(1.0, 3.2)
	var error := JA.ERROR_TIRO_BASE + dist * JA.ERROR_TIRO_POR_METRO * (1.5 - q)
	if tipo == "penal":
		error = 0.5 * (1.4 - q)
	var x_final := x_apunta + randfn(0.0, error)
	var afuera := x_final < PALO_IZQ or x_final > PALO_DER or randf() < (0.08 if tipo == "tiro" else 0.04)
	var tapa := -1
	var destino := Vector2(x_final, -0.6)
	if tipo == "tiro":
		for n in defensores.size():
			var df: Dictionary = defensores[n]
			if df.aturdido > 0.0:
				continue
			var punto := Geometry2D.get_closest_point_to_segment(df.pos, desde, destino)
			if df.pos.distance_to(punto) < JA.RADIO_BLOQUEO and punto.distance_to(desde) > 1.5 \
					and randf() < JA.DEF_PROB_BLOQUEO * (0.7 + 0.6 * float(df.q)):
				tapa = n
				destino = punto
				break
	elif tipo == "libre" and randf() < JA.DEF_BARRERA:
		tapa = -2
		destino = desde + (destino - desde).normalized() * 9.0
	_tiro = {"tirador": k, "x": x_final, "afuera": afuera, "tapa": tapa, "penal": tipo == "penal", "tipo": tipo}
	pelota = desde
	_vuelo_desde = desde
	_vuelo_hasta = destino
	var velocidad := JA.DEF_TIRO_VELOCIDAD + JA.DEF_TIRO_VELOCIDAD_CALIDAD * q
	_vuelo_dur = maxf(0.25, desde.distance_to(destino) / velocidad)
	_vuelo_t = 0.0
	_pase_aviso = 0.0
	_pase_a = -1
	_anillo_t = -1.0
	estado = "tiro"
	_decidir_atajada(desde, velocidad)
	_avisar("¡Tira!")


## Tu portero (lo maneja la IA, igual que el rival en tus jugadas): alcanza
## según su calidad y el tiempo que vuela la pelota.
func _decidir_atajada(desde: Vector2, velocidad: float) -> void:
	_tiro["ataja"] = false
	if mi_portero.is_empty():
		return
	var x := float(_tiro.x)
	var kp: Vector2 = mi_portero.pos
	var qp := _calidad(_valor_mi_portero())
	var ky := clampf(kp.y, 0.0, desde.y - 0.5)
	var cruce := Vector2(lerpf(desde.x, x, (desde.y - ky) / maxf(0.5, desde.y)), ky)
	var vuelo := desde.distance_to(cruce) / velocidad
	var alcance := JA.PORTERO_BASE + qp * JA.PORTERO_CALIDAD + vuelo * (JA.PORTERO_REACCION + qp * JA.PORTERO_REACCION_CALIDAD)
	var dx := absf(cruce.x - kp.x)
	var ataja := dx < alcance * JA.DEF_PORTERO_SEGURO or (dx < alcance and randf() < JA.DEF_PORTERO_DUDA)
	if _tiro.penal:
		ataja = randf() < JA.DEF_PENAL_ATAJA + JA.DEF_PENAL_ATAJA_CALIDAD * qp
		cruce = Vector2(x if ataja else 34.0 - (x - 34.0) * 0.8, 0.8)
	_tiro["ataja"] = ataja and not _tiro.afuera and int(_tiro.tapa) == -1
	_portero_vuela = cruce if ataja else kp.move_toward(cruce, alcance)
	var dx_vuelo: float = _portero_vuela.x - kp.x
	mi_portero["se_tira"] = signf(dx_vuelo) if absf(dx_vuelo) > 0.8 else 0.0


func _resolver_tiro() -> void:
	var tirador: Dictionary = atacantes[int(_tiro.tirador)]
	var tapa := int(_tiro.tapa)
	if tapa >= 0:
		_accion_def(str(defensores[tapa].e.j.id), "bloqueo")
		_terminar(false, "¡Tiro bloqueado por %s!" % defensores[tapa].nombre)
		return
	if tapa == -2:
		_terminar(false, "¡La barrera rechazó el tiro libre!")
		return
	if _tiro.afuera:
		_terminar(false, "¡Afuera! Se salvó tu arco")
		return
	var x := float(_tiro.x)
	var ataja: bool = _tiro.get("ataja", false)
	if ataja:
		_accion_def(str(mi_portero.e.j.id), "atajada_penal" if _tiro.penal else "atajada")
		pelota = Vector2(x, 1.0)
		_terminar(false, "¡Atajó el penal!" if _tiro.penal else "¡Atajadón de tu portero!")
		return
	pelota = Vector2(x, -1.6)
	_terminar(true, "Gol de %s" % tirador.nombre)


# ================================================================ DIBUJO

func _dibujar_jugada(s: float, fuente: Font, r: float) -> void:
	# Pase que va a dar el atacante: línea punteada.
	if _pase_aviso > 0.0 and _pase_a >= 0 and lleva >= 0:
		draw_dashed_line(_a_pantalla(atacantes[lleva].pos), _a_pantalla(atacantes[_pase_a].pos),
			Color(1, 1, 1, 0.45), 3.0, 12.0)
	# Atacantes del rival.
	for k in atacantes.size():
		var a: Dictionary = atacantes[k]
		var pa := _a_pantalla(a.pos)
		if k == lleva and (estado == "listo" or estado == "parado"):
			draw_arc(pa, r + 5.0, 0, TAU, 28, Color(ROJO, 0.9), 3.0)
		var festeja: bool = estado == "fin" and _resultado.get("gol", false) and k == int(_tiro.get("tirador", -1))
		_mono(a, r, _color_rival, _borde_rival, true, "festejo" if festeja else ("tirado" if a.aturdido > 0.0 else ""))
	# Tu portero.
	if not mi_portero.is_empty():
		_mono(mi_portero, r, Color(0.3, 0.85, 0.55), Color(0.05, 0.2, 0.1), false, _pose_portero(mi_portero),
			float(mi_portero.get("se_tira", 1.0)))
	# Anillo de la entrada: se cierra sobre el atacante; verde = ¡ahora!
	if estado == "listo" and _anillo_t >= 0.0 and lleva >= 0 and not _tocado:
		var pa := _a_pantalla(_lleva_pos())
		var avance := clampf(_anillo_t / JA.DEF_CICLO, 0.0, 1.0)
		var lejos := r + 6.0 + 48.0
		var radio := lerpf(lejos, r + 6.0, avance)
		var desde_verde := lerpf(lejos, r + 6.0, 1.0 - ventana / JA.DEF_CICLO)
		draw_arc(pa, (desde_verde + r + 6.0) / 2.0, 0, TAU, 40, Color(VERDE, 0.25), desde_verde - r - 6.0)
		var en_verde := _anillo_t >= JA.DEF_CICLO - ventana
		draw_arc(pa, radio, 0, TAU, 40, VERDE if en_verde else Color.WHITE, 5.0 if en_verde else 3.0)
	# Tus defensores (con nombre); el activo con anillo dorado.
	for k in defensores.size():
		var df: Dictionary = defensores[k]
		var p := _a_pantalla(df.pos)
		if k == activo:
			var pulso := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 160.0)
			draw_arc(p, r + 6.0 + pulso * 3.0, 0, TAU, 32, DORADO, 3.0)
		var gana: bool = estado == "fin" and not _resultado.get("gol", false) and k == activo and df.aturdido <= 0.0
		_mono(df, r, _color_tuyo, _borde_tuyo, false, "festejo" if gana else ("tirado" if df.aturdido > 0.0 else ""))
		_nombre(p, r, df.nombre, k == activo)
	_vaciar_colas()
	# Barrida que estás apuntando con el dedo: flecha desde tu defensor.
	if _tocando and estado == "listo" and activo >= 0 and _barrida.is_empty() \
			and _toque_ahora.distance_to(_toque_inicio) >= JA.DEF_DESLIZ_MIN_PX:
		var desde := _a_pantalla(defensores[activo].pos)
		var dir := _dir_cancha(_toque_ahora - _toque_inicio).normalized()
		var largo := maxf(90.0, (JA.DEF_BARRIDA_VEL * JA.DEF_BARRIDA_DUR + JA.DEF_BARRIDA_CONTACTO) * s)
		_flecha(desde, desde + _dir_pantalla(dir) * largo, Color(VERDE, 0.95), 7.0)
	_pelota(_pelota_en_pantalla(r), s)
	_dibujar_tiempo(s, tiempo / JA.DEF_DURACION)
	var color := Color.WHITE
	if estado == "fin":
		color = ROJO if _resultado.get("gol", false) else VERDE
	_dibujar_mensaje(fuente, color)
