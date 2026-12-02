extends Node
## "Juego" es un script global (autoload): existe siempre, en todas las pantallas.
## Aquí viven los datos de la carrera (tu club, la división, el dinero...)
## y las funciones para guardarlos y cargarlos del teléfono.

const RUTA_PARTIDA := "user://partida.json"
const RUTA_OPCIONES := "user://opciones.cfg"

## Todas las ligas, clubes y jugadores están en res://datos/ligas.gd
const Ligas = preload("res://datos/ligas.gd")
const Mercado = preload("res://scripts/mercado.gd")
const Mundo = preload("res://datos/mundo.gd")
const Eco = preload("res://datos/economia.gd")
const Tacticas = preload("res://scripts/tacticas.gd")
const Instalaciones = preload("res://scripts/instalaciones.gd")
const Paises = preload("res://datos/paises.gd")

## Liga donde empieza quien crea su propio club (la más baja).
const LIGA_INICIAL := "division5"

# --- Datos de la carrera ---
var nombre_club: String = ""
var liga_id: String = LIGA_INICIAL
var division: int = 5
var temporada: int = 1
var jornada: int = 1
## Presupuesto de fichajes de tu club (ver datos/economia.gd).
var dinero: int = 50000
var puntos: int = 0
var proximo_rival: String = ""
var juegas_de_local: bool = true
## Tabla de posiciones: nombre del club -> {pj, g, e, p, gf, gc, pts}
var tabla: Dictionary = {}
## Calendario: una lista de jornadas; cada jornada es una lista de [local, visita].
## "" como rival significa jornada de descanso (cuando hay clubes impares).
var calendario: Array = []
## Estadísticas de jugadores: "club|jugador" -> {club, nombre, pos, goles, pj, nota_total}
var estadisticas: Dictionary = {}
## Tus partidos de la temporada: {jornada, rival, local, gf, gc}
var resultados: Array = []
## Resumen guardado al terminar la temporada (vacío mientras se juega).
var resumen_final: Dictionary = {}
## Títulos ganados en toda la carrera: {temporada, titulo}
var palmares: Array = []
## Mercado de fichajes y dinero de todos los clubes (scripts/mercado.gd).
var mercado = Mercado.new(self)
## Tu táctica, la energía y las lesiones (scripts/tacticas.gd).
var tacticas = Tacticas.new(self)
## Instalaciones de entrenamiento de todos los clubes (ver scripts/instalaciones.gd).
var instalaciones = Instalaciones.new(self)

# --- Opciones ---
var musica_activada: bool = true
var sonido_activado: bool = true


func _ready() -> void:
	cargar_opciones()


func hay_partida_guardada() -> bool:
	return FileAccess.file_exists(RUTA_PARTIDA)


func nueva_carrera(nombre: String, dinero_inicial: int = 50000, id_liga: String = LIGA_INICIAL) -> void:
	nombre_club = nombre
	liga_id = id_liga
	division = int(liga(id_liga).get("nivel", 5))
	temporada = 1
	dinero = dinero_inicial
	palmares = []
	tacticas.tactica = Tacticas.tactica_vacia()
	instalaciones.nueva_carrera()
	# Carrera nueva: los jugadores vuelven a ser los del archivo de la liga.
	mercado.nueva_carrera()
	_crear_mundo()
	_empezar_temporada(false)


## Deja todo listo para una temporada nueva: tabla, calendario y estadísticas.
## Con pretemporada, los clubes de la IA hacen sus fichajes de verano.
func _empezar_temporada(pretemporada: bool) -> void:
	jornada = 1
	puntos = 0
	resultados = []
	estadisticas = {}
	resumen_final = {}
	mercado.empezar_temporada(pretemporada)
	tacticas.empezar_temporada()
	instalaciones.empezar_temporada()
	_reiniciar_tabla()
	_sortear_formas()
	calendario = _crear_calendario(clubes_de_la_liga())
	_preparar_proximo_partido()
	guardar_partida()


## Después de ver el resumen: empieza la temporada siguiente.
## (Ascensos y descensos llegarán cuando estén las otras ligas.)
func siguiente_temporada() -> void:
	temporada += 1
	_empezar_temporada(true)


## Año en que empieza la primera temporada de la carrera (2026-27 → 2026).
func anio_inicial() -> int:
	var t := str(liga_actual().get("temporada", ""))
	return int(t.left(4)) if t.length() >= 4 else 2026


## Todas las ligas (Premier, Championship, ...) en orden.
func ligas() -> Array:
	return Ligas.LIGAS


## Busca una liga por su id. Si no existe, devuelve la inicial.
func liga(id_liga: String) -> Dictionary:
	for l in Ligas.LIGAS:
		if l.id == id_liga:
			return l
	return Ligas.LIGAS.filter(func(l): return l.id == LIGA_INICIAL)[0]


func liga_actual() -> Dictionary:
	return liga(liga_id)


## Un club de tu liga por su nombre (vacío si no existe, p. ej. tu club creado).
func buscar_club(nombre: String) -> Dictionary:
	for club in liga_actual().clubes:
		if club.nombre == nombre:
			return club
	return {}


## Tu club con sus jugadores (vacío si creaste tu propio club).
func club_actual() -> Dictionary:
	return buscar_club(nombre_club)


# ---------------------------------------------------------------- Jugadores

## TODOS los jugadores de la carrera: los de las ligas jugables (archivo .csv),
## los del resto del mundo (datos/mundo.gd) y los libres. id -> jugador:
## {id, nombre, pos, puesto, edad, media, potencial, atributos: [6 números],
##  liga, club (dónde juega; los libres tienen "" y ""),
##  salario (por semana), contrato (temporada en que termina),
##  transferible, cedido_de / cedido_liga (si está cedido, de qué club es)}
var jugadores: Dictionary = {}
## Para dar ids a los jugadores nuevos (canteranos, jugadores de afuera).
var siguiente_id: int = 1
var _indice: Dictionary = {}
var _indice_sucio := true

const NOMBRES_ATRIBUTOS := ["RIT", "TIR", "PAS", "REG", "DEF", "FIS"]
const NOMBRES_ATRIBUTOS_POR := ["EST", "MAN", "SAQ", "REF", "VEL", "COL"]


## Todos los jugadores de un club (22 en la Premier al empezar).
func plantilla(id_liga: String, nombre: String) -> Array:
	if jugadores.is_empty():
		_crear_mundo()
	if _indice_sucio:
		_reindexar()
	return _indice.get(id_liga + "|" + nombre, [])


func plantilla_de(nombre: String) -> Array:
	return plantilla(liga_id, nombre)


## Jugadores libres (sin club).
func libres() -> Array:
	return plantilla("", "")


func _reindexar() -> void:
	_indice = {}
	for j in jugadores.values():
		var clave: String = j.liga + "|" + j.club
		if not _indice.has(clave):
			_indice[clave] = []
		_indice[clave].append(j)
	_indice_sucio = false


## Cambia a un jugador de club (o lo deja libre con "" y "").
func mover_jugador(j: Dictionary, id_liga: String, club: String) -> void:
	tacticas.olvidar(str(j.club))
	tacticas.olvidar(club)
	j.liga = id_liga
	j.club = club
	_indice_sucio = true
	_limpiar_caches()


## Crea el mundo de una carrera nueva: los jugadores de los archivos de las
## ligas y los de los clubes de afuera, con sus contratos.
## "anterior": datos de partidas guardadas con una versión vieja del juego.
func _crear_mundo(anterior: Dictionary = {}) -> void:
	jugadores = {}
	siguiente_id = 1
	for l in Ligas.LIGAS:
		for j in _leer_jugadores(l):
			jugadores[j.id] = j
	_aplicar_partida_vieja(anterior)
	mercado.crear_resto_del_mundo()
	_dar_nacionalidades()
	mercado.dar_contratos_iniciales()
	_indice_sucio = true
	_limpiar_caches()
	mercado.fijar_limites()


## Jugadores de una liga tal como vienen en su archivo (sin cambios de la carrera).
func _leer_jugadores(datos_liga: Dictionary) -> Array:
	var lista := []
	var ruta := str(datos_liga.get("archivo", ""))
	if ruta != "":
		var archivo := FileAccess.open(ruta, FileAccess.READ)
		if archivo == null:
			push_error("No se pudo leer " + ruta)
			return lista
		var cabecera := archivo.get_csv_line()
		while not archivo.eof_reached():
			var fila := archivo.get_csv_line()
			if fila.size() < cabecera.size():
				continue
			var j := {}
			for i in cabecera.size():
				j[cabecera[i]] = fila[i]
			lista.append({
				"id": str(j.id), "nombre": str(j.nombre), "pos": str(j.posicion),
				"puesto": str(j.puesto), "edad": int(j.edad), "media": int(j.media),
				"potencial": int(j.potencial),
				"atributos": [int(j.ritmo), int(j.tiro), int(j.pase), int(j.regate),
					int(j.defensa), int(j.fisico)],
				"liga": str(datos_liga.id), "club": str(j.club), "nac": str(j.get("nacionalidad", ""))})
	else:
		# Ligas sin archivo: jugadores escritos en ligas.gd como [nombre, pos, media]
		var n := 0
		for club in datos_liga.clubes:
			for j in club.get("jugadores", []):
				n += 1
				lista.append({"id": "%s%04d" % [str(datos_liga.id).left(3).to_upper(), n], "nombre": j[0],
					"pos": j[1], "puesto": j[1], "edad": 25, "media": j[2], "potencial": j[2],
					"atributos": [], "liga": str(datos_liga.id), "club": club.nombre})
	return lista


## Partidas guardadas antes del mercado: guardaban solo los cambios.
func _aplicar_partida_vieja(d: Dictionary) -> void:
	if d.is_empty():
		return
	var cambios: Dictionary = d.get("jugadores", {}) if typeof(d.get("jugadores")) == TYPE_DICTIONARY else {}
	for n in d.get("jugadores_nuevos", []):
		jugadores[str(n.id)] = {"id": str(n.id), "liga": str(n.liga), "club": str(n.club),
			"nombre": str(n.nombre), "pos": str(n.pos), "puesto": str(n.puesto),
			"edad": int(n.edad), "media": int(n.media), "potencial": int(n.potencial),
			"atributos": n.atributos.map(func(x): return int(x))}
		siguiente_id += 1
	for id in cambios:
		if jugadores.has(id):
			var c: Dictionary = cambios[id]
			jugadores[id].edad = int(c.edad)
			jugadores[id].media = int(c.media)
			jugadores[id].potencial = int(c.potencial)
			jugadores[id].atributos = c.atributos.map(func(x): return int(x))
	for id in d.get("retirados", {}):
		jugadores.erase(id)


## Un jugador nuevo inventado (canterano o de un club de afuera).
func crear_jugador(pos: String, puesto: String, edad: int, media: int, potencial: int,
		apellidos: String, id_liga: String, club: String) -> Dictionary:
	var ajuste: Array = A.ATRIBUTOS_POR_PUESTO.get(puesto, [0, 0, 0, 0, 0, 0])
	var atributos := []
	for k in 6:
		atributos.append(clampi(media + ajuste[k] + randi_range(-4, 4), A.ATRIBUTO_MINIMO, A.ATRIBUTO_MAXIMO))
	var lista: Array = Mundo.APELLIDOS.get(apellidos, Mundo.APELLIDOS.mix)
	var apellido: String = lista.pick_random()
	var j := {"id": "GEN%05d" % siguiente_id, "nombre": "%s %s" % [Mundo.INICIALES.pick_random(), apellido],
		"nac": Paises.sortear(apellidos, apellido),
		"pos": pos, "puesto": puesto, "edad": edad, "media": media, "potencial": potencial,
		"atributos": atributos, "liga": id_liga, "club": club, "salario": 0, "contrato": temporada,
		"transferible": false, "cedido_de": "", "cedido_liga": ""}
	siguiente_id += 1
	jugadores[j.id] = j
	_indice_sucio = true
	return j


## Nacionalidad (código de datos/paises.gd) de un jugador.
func nacionalidad(j: Dictionary) -> String:
	var n := str(j.get("nac", ""))
	return n if n != "" else Paises.POR_DEFECTO


## Partidas viejas y jugadores sin país: se les da uno. Los del archivo
## de la liga, el del archivo; los demás, según su liga y su apellido.
func _dar_nacionalidades() -> void:
	var del_archivo := {}
	for j in jugadores.values():
		if str(j.get("nac", "")) != "":
			continue
		if del_archivo.is_empty():
			for l in Ligas.LIGAS:
				for x in _leer_jugadores(l):
					del_archivo[x.id] = str(x.get("nac", ""))
		var nac := str(del_archivo.get(j.id, ""))
		if nac == "":
			var apellidos := "en"
			var info: Dictionary = mercado.info_club(str(j.club)) if str(j.club) != "" else {}
			if info.get("exterior", false):
				apellidos = str(mercado.liga_exterior(info.liga).get("apellidos", "mix"))
			var partes := str(j.nombre).split(" ", false, 1)
			nac = Paises.sortear(apellidos, partes[1] if partes.size() > 1 else str(j.nombre))
		j.nac = nac


## Plantilla de un club tal como viene en el archivo (para elegir club).
var _plantillas_iniciales: Dictionary = {}


func plantilla_inicial(id_liga: String, nombre: String) -> Array:
	if not _plantillas_iniciales.has(id_liga):
		var por_club := {}
		for j in _leer_jugadores(liga(id_liga)):
			if not por_club.has(j.club):
				por_club[j.club] = []
			por_club[j.club].append(j)
		_plantillas_iniciales[id_liga] = por_club
	return _plantillas_iniciales[id_liga].get(nombre, [])


const FORMACION := {"POR": 1, "DEF": 4, "MED": 3, "DEL": 3}


## El mejor 11 de un club (formación 4-3-3, por media). Es el que juega.
func titulares(nombre: String, id_liga: String = "") -> Array:
	return once_de(plantilla(id_liga if id_liga != "" else liga_id, nombre))


## El mejor 4-3-3 de una lista de jugadores.
func once_de(lista: Array) -> Array:
	var todos := lista.duplicate()
	todos.sort_custom(func(a, b): return a.media > b.media)
	var once := []
	var resto := []
	var cupos: Dictionary = FORMACION.duplicate()
	for j in todos:
		if cupos.get(j.pos, 0) > 0:
			cupos[j.pos] -= 1
			once.append(j)
		else:
			resto.append(j)
	# Si faltan puestos, se completan con los mejores que sobran (no porteros)
	for j in resto:
		if once.size() >= 11:
			break
		if j.pos != "POR":
			once.append(j)
	return once


## Media del mejor 11.
func media_once(nombre: String, id_liga: String = "") -> float:
	return media_de_once(titulares(nombre, id_liga))


func media_de_once(once: Array) -> float:
	if once.is_empty():
		return 70.0
	var total := 0.0
	for j in once:
		total += j.media
	return total / once.size()


func texto_dificultad(nivel: int) -> String:
	return ["Fácil", "Media", "Difícil"][clampi(nivel, 1, 3) - 1]


# ---------------------------------------------------------------- Calendario

## Calendario de ida y vuelta (método del círculo): cada club juega contra
## todos dos veces, una de local y otra de visita.
## Con 20 clubes salen 38 jornadas. Sirve igual para cualquier liga.
func _crear_calendario(clubes: Array) -> Array:
	var equipos := clubes.duplicate()
	equipos.shuffle()
	if equipos.size() % 2 == 1:
		equipos.append("")  # descanso
	var n := equipos.size()
	var ida := []
	for ronda in n - 1:
		var partidos := []
		for i in int(n / 2.0):
			var a: String = equipos[i]
			var b: String = equipos[n - 1 - i]
			# Alternar quién juega de local para que no repita siempre
			if (i == 0 and ronda % 2 == 1) or (i > 0 and i % 2 == 1):
				partidos.append([b, a])
			else:
				partidos.append([a, b])
		ida.append(partidos)
		# Rotar: el primero queda fijo, el último pasa a la segunda posición
		equipos.insert(1, equipos.pop_back())
	var vuelta := []
	for partidos in ida:
		var invertidos := []
		for p in partidos:
			invertidos.append([p[1], p[0]])
		vuelta.append(invertidos)
	return ida + vuelta


func total_jornadas() -> int:
	return calendario.size()


func temporada_terminada() -> bool:
	return not calendario.is_empty() and jornada > calendario.size()


## Busca tu partido de esta jornada y deja listo el rival.
func _preparar_proximo_partido() -> void:
	proximo_rival = ""
	juegas_de_local = true
	if temporada_terminada() or calendario.is_empty():
		return
	for p in calendario[jornada - 1]:
		if p[0] == nombre_club:
			proximo_rival = p[1]
			juegas_de_local = true
		elif p[1] == nombre_club:
			proximo_rival = p[0]
			juegas_de_local = false


# ------------------------------------------------------------------ Partidos

## Juega la jornada: tu partido y el de todos los demás clubes.
## El resultado es simulado (en la Fase 3 del roadmap será un partido jugable).
func jugar_partido_rapido() -> Dictionary:
	var resultado := {"rival": proximo_rival, "local": juegas_de_local,
		"goles_tuyos": 0, "goles_rival": 0, "goleadores": [], "avisos": [],
		"descanso": proximo_rival == "", "fin_temporada": false}
	if temporada_terminada():
		resultado.fin_temporada = true
		return resultado
	tacticas.avisos = []
	for p in calendario[jornada - 1]:
		if p[0] == "" or p[1] == "":
			continue
		var r := _jugar(p[0], p[1])
		if p[0] == nombre_club or p[1] == nombre_club:
			var soy_local: bool = p[0] == nombre_club
			resultado.goles_tuyos = r.gl if soy_local else r.gv
			resultado.goles_rival = r.gv if soy_local else r.gl
			resultado.goleadores = r.goleadores_local if soy_local else r.goleadores_visita
			resultado["xg"] = [r.xl, r.xv] if soy_local else [r.xv, r.xl]
			resultados.append({"jornada": jornada, "rival": proximo_rival, "local": soy_local,
				"gf": resultado.goles_tuyos, "gc": resultado.goles_rival})
	# Ya no se cobra por partido: el dinero llega al final de la temporada.
	puntos = int(tabla.get(nombre_club, {}).get("pts", 0))
	pasar_jornada()
	resultado.avisos = tacticas.avisos.duplicate() + mercado.avisos.duplicate()
	if temporada_terminada():
		_cerrar_temporada()
		resultado.fin_temporada = true
	_preparar_proximo_partido()
	guardar_partida()
	return resultado


## Después de jugar todos los partidos de la jornada: pasa una semana.
func pasar_jornada() -> void:
	jornada += 1
	tacticas.despues_de_jornada()
	instalaciones.despues_de_jornada()
	mercado.despues_de_jornada()


# ---------------------------------------------------- Modelo de simulación
## Cómo se decide un partido (modelo de Poisson, el mismo tipo que usan
## las casas de apuestas). Todos los números están en datos/ajustes.gd.
##  1. Cada jugador tiene un valor de ATAQUE y uno de DEFENSA que salen de
##     sus atributos (un delantero ataca con tiro, regate y ritmo; un central
##     defiende con defensa y físico; el portero con reflejos y estirada...),
##     mezclados con su media.
##  2. El equipo suma esos valores según la posición (los delanteros pesan
##     más en ataque, los defensas y el portero en defensa).
##  3. Goles esperados = base × e^(K × (tu ataque − defensa rival)).
##     La base del local es mayor: jugar en casa ayuda.
##  4. Cada equipo tiene un "día" bueno o malo, y cada jugador una "forma"
##     de temporada (oculta) que lo hace rendir más o menos todo el año.
##  5. Los goles se sortean con Poisson; quién marca depende del tiro y
##     quién asiste del pase y el regate.
## Calibrado con temporadas simuladas de la Premier: ~2,8 goles por
## partido, 45% gana el local, 25% empate, 30% la visita.

const A = preload("res://datos/ajustes.gd")

## Forma oculta de cada jugador esta temporada (id -> puntos de media).
var formas: Dictionary = {}


## Simula un partido, lo anota en la tabla y reparte goles, asistencias y notas.
## Cada club llega con su plan (formación, 11, esfuerzo y estilo; ver
## scripts/tacticas.gd). Juegan dos fases: hasta los cambios (~65') y
## después, con los suplentes frescos y los titulares más cansados.
func _jugar(local: String, visita: String) -> Dictionary:
	var eq_local: Dictionary = tacticas.equipo_del_partido(tacticas.plan_partido(local, visita, true))
	var eq_visita: Dictionary = tacticas.equipo_del_partido(tacticas.plan_partido(visita, local, false))
	# Una parte de los goles es "compartida" (partidos abiertos o cerrados):
	# así hay tantos empates como en la vida real.
	var comunes := _poisson(A.GOLES_COMPARTIDOS)
	var xl := _goles_esperados(eq_local, eq_visita, true)
	var xv := _goles_esperados(eq_visita, eq_local, false)
	var gl := comunes + _poisson(maxf(0.05, xl - A.GOLES_COMPARTIDOS))
	var gv := comunes + _poisson(maxf(0.05, xv - A.GOLES_COMPARTIDOS))
	_anotar_partido(local, visita, gl, gv)
	var jugadas_local := _repartir_goles(local, eq_local.jugaron, gl)
	var jugadas_visita := _repartir_goles(visita, eq_visita.jugaron, gv)
	_poner_notas(local, eq_local.jugaron, gl, gv, jugadas_local)
	_poner_notas(visita, eq_visita.jugaron, gv, gl, jugadas_visita)
	tacticas.avisos.append_array(tacticas.despues_del_partido(eq_local))
	tacticas.avisos.append_array(tacticas.despues_del_partido(eq_visita))
	return {"gl": gl, "gv": gv, "xl": xl, "xv": xv, "equipo_local": eq_local, "equipo_visita": eq_visita,
		"goleadores_local": jugadas_local.map(func(x): return x.goleador),
		"goleadores_visita": jugadas_visita.map(func(x): return x.goleador)}


## Goles que se esperan de "club" contra "rival" (sin jugar el partido).
func goles_esperados(club: String, rival: String, local: bool) -> float:
	return _goles_esperados(
		tacticas.equipo_del_partido(tacticas.plan_partido(club, rival, local)),
		tacticas.equipo_del_partido(tacticas.plan_partido(rival, club, not local)), local)


func _goles_esperados(equipo: Dictionary, rival: Dictionary, local: bool) -> float:
	var base := A.GOLES_BASE_LOCAL if local else A.GOLES_BASE_VISITA
	var diferencia := (fuerza_equipo(equipo, "ataque") - _promedio_liga("ataque")) \
		- (fuerza_equipo(rival, "defensa") - _promedio_liga("defensa"))
	var dia := exp(randfn(0.0, A.VARIACION_DIA))
	return base * exp(A.SENSIBILIDAD * diferencia) * dia * tacticas.factor_estilo(equipo, rival)


## Ataque o defensa de un equipo en el partido (en la escala de la media):
## la fase antes de los cambios pesa ~72%, la de después ~28%. Suma la
## forma de la formación y el esfuerzo.
func fuerza_equipo(equipo: Dictionary, tarea: String) -> float:
	var f: float = tacticas.T.MINUTO_CAMBIOS
	return f * _fuerza_entradas(equipo.a, tarea) + (1.0 - f) * _fuerza_entradas(equipo.b, tarea) \
		+ tacticas.extra_fuerza(equipo, tarea)


## Ataque o defensa de los que están en la cancha. Cada jugador rinde según
## sus atributos para su puesto, menos lo que pierde fuera de su puesto y
## por cansancio. Si faltan jugadores (expulsados, plantilla corta) se nota.
func _fuerza_entradas(entradas: Array, tarea: String) -> float:
	if entradas.is_empty():
		return 60.0
	var clave := "atq" if tarea == "ataque" else "def"
	var total := 0.0
	var suma_pesos := 0.0
	for e in entradas:
		var w: float = tacticas.datos_puesto(e.rol)[clave]
		if w > 0.0:
			total += w * valor_en_cancha(e, tarea)
			suma_pesos += w
	var faltan := maxi(0, 11 - entradas.size())
	return (total / suma_pesos if suma_pesos > 0.0 else 60.0) - faltan * 4.0


## Valor de un jugador en un puesto de la cancha para una tarea.
func valor_en_cancha(e: Dictionary, tarea: String) -> float:
	return valor_jugador(e.j, tarea, e.grupo) - e.pen - tacticas.penal_energia(e.energia)


## Un 11 "neutro" (cada uno en su puesto natural, descansado), para medir
## el nivel normal de la liga.
func _entradas_neutras(once: Array) -> Array:
	var lista := []
	for j in once:
		var rol: String = tacticas.puesto_de(j)
		lista.append({"j": j, "rol": rol, "grupo": tacticas.grupo(rol), "pen": 0.0, "energia": 100.0, "min": 1.0})
	return lista


## Ataque o defensa de un club con sus titulares, comparado con el promedio
## de la liga (positivo = mejor que el promedio).
func fuerza(nombre: String, tarea: String) -> float:
	return _fuerza_entradas(_entradas_neutras(titulares(nombre)), tarea) - _promedio_liga(tarea)


## Qué atributos usa un jugador para cada tarea.
func _pesos_tarea(tarea: String, pos: String) -> Array:
	match tarea:
		"ataque":
			return A.ATRIBUTOS_ATAQUE.get(pos, [])
		"defensa":
			return A.ATRIBUTOS_DEFENSA.get(pos, [])
		"gol":
			return [] if pos == "POR" else A.ATRIBUTOS_GOL
		"asistencia":
			return [] if pos == "POR" else A.ATRIBUTOS_ASISTENCIA
	return []


func _compuesto(atributos: Array, pesos: Array) -> float:
	var total := 0.0
	var suma := 0.0
	for i in mini(atributos.size(), pesos.size()):
		total += pesos[i] * atributos[i]
		suma += pesos[i]
	return total / suma if suma > 0.0 else 0.0


## Valor de un jugador para una tarea ("ataque", "defensa", "gol",
## "asistencia"), en la escala de la media: mezcla su media con los
## atributos que importan para esa tarea, más su forma de la temporada.
func valor_jugador(j: Dictionary, tarea: String, grupo: String = "") -> float:
	var forma: float = formas.get(j.id, 0.0)
	if grupo == "":
		grupo = j.pos
	# Un portero en el campo, o uno de campo en el arco: sus atributos no sirven.
	if (grupo == "POR") != (j.pos == "POR"):
		return j.media + forma
	var pesos := _pesos_tarea(tarea, grupo)
	if pesos.is_empty() or j.atributos.size() < 6:
		return j.media + forma
	var escala := _compuesto(j.atributos, pesos) + _ajuste_escala(tarea, grupo)
	return (1.0 - A.MEZCLA_ATRIBUTOS) * j.media + A.MEZCLA_ATRIBUTOS * escala + forma


## Los atributos de una tarea no están en la escala de la media (un central
## tiene poco tiro aunque sea un 85). Este ajuste los lleva a la misma escala:
## en promedio, los jugadores de cada posición quedan con su media, y los que
## son mejores en esa tarea quedan por encima.
var _cache_escala: Dictionary = {}


func _ajuste_escala(tarea: String, pos: String) -> float:
	var clave := "%s|%s|%s" % [liga_id, tarea, pos]
	if not _cache_escala.has(clave):
		var pesos := _pesos_tarea(tarea, pos)
		var suma := 0.0
		var n := 0
		for club in clubes_de_la_liga():
			for j in plantilla_de(club):
				if j.pos == pos and j.atributos.size() >= 6:
					suma += j.media - _compuesto(j.atributos, pesos)
					n += 1
		_cache_escala[clave] = suma / n if n > 0 else 0.0
	return _cache_escala[clave]


var _cache_promedios: Dictionary = {}


## Ataque o defensa promedio de los titulares de la liga. Se resta para que
## la base de goles no cambie aunque toda la liga suba o baje de nivel.
func _promedio_liga(tarea: String) -> float:
	var clave := "%s|%s|%s" % [liga_id, nombre_club, tarea]
	if not _cache_promedios.has(clave):
		var clubes := clubes_de_la_liga()
		var total := 0.0
		for c in clubes:
			total += _fuerza_entradas(_entradas_neutras(titulares(c)), tarea)
		_cache_promedios[clave] = total / maxi(1, clubes.size())
	return _cache_promedios[clave]


func _limpiar_caches() -> void:
	_cache_promedios.clear()
	_cache_escala.clear()
	if mercado:
		mercado.limpiar_cache()


## Sortea un número de goles con la distribución de Poisson.
func _poisson(esperado: float) -> int:
	var limite := exp(-esperado)
	var k := 0
	var p := randf()
	while p > limite:
		k += 1
		p *= randf()
	return k


## Media de un club (la de su mejor 11). Sin jugadores: 70.
func media_club(nombre: String) -> float:
	return media_once(nombre)


## Los cracks pesan más: un 91 pesa casi el doble que un 80.
func _factor_calidad(valor: float) -> float:
	return pow(maxf(valor - 50.0, 5.0) / 30.0, 2.0)


## Sorteo con pesos: devuelve el índice elegido (o -1).
func _sortear(pesos: Array) -> int:
	var total := 0.0
	for w in pesos:
		total += w
	if total <= 0.0:
		return -1
	var tiro := randf() * total
	for i in pesos.size():
		tiro -= pesos[i]
		if tiro <= 0.0:
			return i
	return pesos.size() - 1


## Decide quién marcó cada gol (según su tiro, su puesto y sus minutos) y
## quién asistió (según su pase y regate).
func _repartir_goles(nombre: String, jugaron: Array, goles: int) -> Array:
	if jugaron.is_empty() or goles == 0:
		return []
	var TT = tacticas.T
	var pesos_gol := []
	var pesos_asis_base := []
	for e in jugaron:
		pesos_gol.append(TT.PESO_GOL.get(e.rol, 0.3) * e.min * _factor_calidad(valor_jugador(e.j, "gol", e.grupo)))
		pesos_asis_base.append(TT.PESO_ASISTENCIA.get(e.rol, 0.5) * e.min * _factor_calidad(valor_jugador(e.j, "asistencia", e.grupo)))
	var jugadas := []
	for g in goles:
		var i := _sortear(pesos_gol)
		var goleador: Dictionary = jugaron[i].j
		_ficha(nombre, goleador).goles += 1
		var asistente := ""
		if randf() < A.PROB_ASISTENCIA:
			var pesos_asis := pesos_asis_base.duplicate()
			pesos_asis[i] = 0.0
			var a := _sortear(pesos_asis)
			if a >= 0:
				var jugador_asis: Dictionary = jugaron[a].j
				_ficha(nombre, jugador_asis).asistencias += 1
				asistente = jugador_asis.nombre
		jugadas.append({"goleador": goleador.nombre, "asistente": asistente})
	return jugadas


## Nota que se espera de un jugador según su media (en un partido normal).
func nota_esperada(media: float) -> float:
	return 6.0 + (media - 78.0) * 0.04


## Nota del partido (de 1 a 10) para cada titular. Los que entraron desde
## el banco suman una aparición como suplente (sin nota).
func _poner_notas(nombre: String, jugaron: Array, gf: int, gc: int, jugadas: Array) -> void:
	for e in jugaron:
		var j: Dictionary = e.j
		var f := _ficha(nombre, j)
		if e.get("suplente", false):
			f.ent += 1
			continue
		var nota: float = nota_esperada(j.media) + randfn(0.0, 0.45) \
			+ float(formas.get(j.id, 0.0)) * A.NOTA_POR_FORMA \
			- (e.pen + tacticas.penal_energia(e.energia)) * 0.04
		for jugada in jugadas:
			if jugada.goleador == j.nombre:
				nota += 1.0
			if jugada.asistente == j.nombre:
				nota += 0.6
		if gf > gc:
			nota += 0.4
		elif gf < gc:
			nota -= 0.4
		var defiende: bool = e.grupo == "POR" or e.grupo == "DEF"
		if gc == 0 and defiende:
			nota += 0.7
		elif defiende:
			nota -= 0.15 * gc
		f.pj += 1
		f.nota_total += clampf(nota, 3.0, 10.0)


## Las estadísticas siguen al jugador (por su id) aunque cambie de club.
func _clave_ficha(club: String, j: Dictionary) -> String:
	return str(j.id) if str(j.get("id", "")) != "" else "%s|%s" % [club, j.nombre]


func _ficha(club: String, j: Dictionary) -> Dictionary:
	var clave := _clave_ficha(club, j)
	if not estadisticas.has(clave):
		estadisticas[clave] = {"club": club, "nombre": j.nombre, "pos": j.pos,
			"goles": 0, "asistencias": 0, "pj": 0, "ent": 0, "nota_total": 0.0}
	estadisticas[clave].club = club
	return estadisticas[clave]


## Goles, asistencias y nota media de un jugador en esta temporada.
func estadistica_jugador(j: Dictionary, club: String = "") -> Dictionary:
	var f: Dictionary = estadisticas.get(_clave_ficha(club if club != "" else nombre_club, j), {})
	var pj := int(f.get("pj", 0))
	return {"goles": int(f.get("goles", 0)), "asistencias": int(f.get("asistencias", 0)), "pj": pj,
		"ent": int(f.get("ent", 0)),
		"nota": (float(f.get("nota_total", 0.0)) / pj) if pj > 0 else 0.0}


## Ranking de una estadística ("goles" o "asistencias"),
## de un club o de toda la liga si club es "".
func ranking(campo: String, club: String = "", cuantos: int = 5) -> Array:
	var lista := []
	for f in estadisticas.values():
		if f.get(campo, 0) > 0 and (club == "" or f.club == club):
			lista.append(f)
	lista.sort_custom(func(a, b):
		if a[campo] != b[campo]:
			return a[campo] > b[campo]
		return a.pj < b.pj)
	return lista.slice(0, cuantos)


func goleadores(club: String = "", cuantos: int = 5) -> Array:
	return ranking("goles", club, cuantos)


## Jugadores con mejor nota media (de tu club, o de la liga si club es "").
## Para entrar hay que haber jugado al menos un tercio de las jornadas.
func mejores_jugadores(cuantos: int = 3, club: String = "tuyo") -> Array:
	if club == "tuyo":
		club = nombre_club
	var minimo := maxi(1, floori((jornada - 1) / 3.0))
	var lista := []
	for f in estadisticas.values():
		if (club == "" or f.club == club) and f.pj >= minimo:
			var copia: Dictionary = f.duplicate()
			copia["nota"] = f.nota_total / f.pj
			lista.append(copia)
	lista.sort_custom(func(a, b): return a.nota > b.nota)
	return lista.slice(0, cuantos)


# ------------------------------------------------------------------- Tabla

## Todos los clubes de tu liga (si creaste tu club, también el tuyo).
func clubes_de_la_liga() -> Array:
	var lista := []
	for club in liga_actual().clubes:
		lista.append(club.nombre)
	if not lista.has(nombre_club):
		lista.append(nombre_club)
	return lista


func _reiniciar_tabla() -> void:
	tabla = {}
	for nombre in clubes_de_la_liga():
		tabla[nombre] = {"pj": 0, "g": 0, "e": 0, "p": 0, "gf": 0, "gc": 0, "pts": 0}


## Tabla ordenada: más puntos, luego diferencia de gol, luego goles a favor.
func tabla_ordenada() -> Array:
	if tabla.is_empty():
		_reiniciar_tabla()
	var filas := []
	for nombre in tabla:
		var fila: Dictionary = tabla[nombre].duplicate()
		fila["nombre"] = nombre
		filas.append(fila)
	filas.sort_custom(func(a, b):
		if a.pts != b.pts:
			return a.pts > b.pts
		if a.gf - a.gc != b.gf - b.gc:
			return a.gf - a.gc > b.gf - b.gc
		return a.gf > b.gf)
	return filas


func posicion_actual() -> int:
	var filas := tabla_ordenada()
	for i in filas.size():
		if filas[i].nombre == nombre_club:
			return i + 1
	return filas.size()


func _anotar_partido(local: String, visita: String, gl: int, gv: int) -> void:
	if tabla.is_empty():
		_reiniciar_tabla()
	for datos in [[local, gl, gv], [visita, gv, gl]]:
		if not tabla.has(datos[0]):
			continue
		var f: Dictionary = tabla[datos[0]]
		f.pj += 1
		f.gf += datos[1]
		f.gc += datos[2]
		if datos[1] > datos[2]:
			f.g += 1
			f.pts += 3
		elif datos[1] == datos[2]:
			f.e += 1
			f.pts += 1
		else:
			f.p += 1


# ------------------------------------------------------ Desarrollo
## Al terminar la temporada todos los jugadores de la liga evolucionan:
## suben o bajan de media y de potencial según su edad, sus minutos, su
## rendimiento y el nivel de la liga. Los números están en datos/ajustes.gd.

## Da a cada jugador de la liga su forma oculta para esta temporada.
func _sortear_formas() -> void:
	formas = {}
	for club in clubes_de_la_liga():
		for j in plantilla_de(club):
			if j.id != "":
				formas[j.id] = randfn(0.0, A.FORMA_TEMPORADA)


## Redondeo al azar: 2,3 queda en 3 el 30% de las veces y en 2 el 70%.
## Así los cambios pequeños se acumulan bien con los años.
func _redondear(x: float) -> int:
	var base := floorf(x)
	return int(base) + (1 if randf() < x - base else 0)


## Media de los titulares de la liga (para saber qué tan fuerte es).
func media_de_la_liga() -> float:
	var total := 0.0
	var n := 0
	for club in liga_actual().clubes:
		if not titulares(club.nombre).is_empty():
			total += media_once(club.nombre)
			n += 1
	return total / n if n > 0 else 60.0


## Rendimiento de cada jugador en "desviaciones" (0 = lo normal para su media,
## +2 = temporada enorme, -2 = muy mala). Se le quita la parte que viene del
## equipo (ganar suma nota a todos), para medir lo que hizo él.
func _rendimientos() -> Dictionary:
	var residuos := {}
	var por_grupo := {}
	for club in liga_actual().clubes:
		for j in plantilla_de(club.nombre):
			var e := estadistica_jugador(j, club.nombre)
			if e.pj == 0:
				continue
			var r: float = e.nota - nota_esperada(j.media)
			var clave := "%s|%s" % [club.nombre, "DEF" if j.pos == "POR" else j.pos]
			residuos[j.id] = [r, clave, e.pj]
			if not por_grupo.has(clave):
				por_grupo[clave] = [0.0, 0.0]
			por_grupo[clave][0] += r * e.pj
			por_grupo[clave][1] += e.pj
	var resultado := {}
	for id in residuos:
		var datos: Array = residuos[id]
		var grupo: Array = por_grupo[datos[1]]
		var promedio: float = grupo[0] / grupo[1]
		resultado[id] = (datos[0] - 0.85 * promedio) / A.DESVIACION_RENDIMIENTO
	return resultado


## Hace evolucionar a todos los jugadores del mundo. Los de tu liga según
## lo que hicieron en los partidos; el resto (afuera, cedidos, libres) según
## lo que se estima que jugaron. Devuelve los cambios de los jugadores de
## tu liga (para el resumen de la temporada).
func _evolucionar_liga() -> Array:
	var nivel := int(liga_actual().get("nivel", 1))
	var datos_nivel: Dictionary = A.NIVELES_LIGA.get(nivel, {"factor": 0.15, "media": 50.0})
	var factor: float = datos_nivel.factor
	var techo := minf(media_de_la_liga(), datos_nivel.media) + A.MARGEN_TECHO
	var rendimientos := _rendimientos()
	var partidos := 0
	for f in tabla.values():
		partidos = maxi(partidos, int(f.pj))
	partidos = maxi(1, partidos)
	var cambios := []
	var hechos := {}
	for club in clubes_de_la_liga():
		for j in plantilla_de(club):
			var e := estadistica_jugador(j, club)
			var antes := {"media": j.media, "potencial": j.potencial}
			# Entrar desde el banco cuenta como una parte de un partido.
			var jugados: float = e.pj + e.ent * tacticas.T.MINUTOS_SUPLENTE
			_evolucionar_jugador(j, jugados / partidos, rendimientos.get(j.id, 0.0), factor, techo,
				instalaciones.nivel_efectivo(club))
			hechos[j.id] = true
			cambios.append({"club": club, "nombre": j.nombre, "pos": j.pos, "edad": j.edad,
				"media_antes": antes.media, "media": j.media,
				"potencial_antes": antes.potencial, "potencial": j.potencial,
				"rendimiento": snappedf(rendimientos.get(j.id, 0.0), 0.1), "pj": e.pj})
	for j in jugadores.values():
		if hechos.has(j.id):
			continue
		var d := _evolucion_estimada(j)
		_evolucionar_jugador(j, d[0], d[1], d[2], d[3], instalaciones.nivel_efectivo(str(j.club)))
	_retiros()
	_normalizar_nivel(datos_nivel.media)
	_limpiar_caches()
	return cambios


## Las medias son relativas (como en los juegos de cada año): si la liga
## quedó por encima de su media normal, todos los jugadores del mundo bajan
## una parte de ese exceso. Así, después de muchas temporadas, un 90 sigue
## siendo un crack y no hay 95 en todos los equipos.
func _normalizar_nivel(media_normal: float) -> void:
	_limpiar_caches()
	var exceso := media_de_la_liga() - media_normal
	if exceso <= 0.0:
		return
	var bajada := exceso * Eco.NORMALIZAR_EXCESO
	for j in jugadores.values():
		var antes: int = j.media
		j.media = clampi(_redondear(j.media - bajada), A.MEDIA_MINIMA, A.MEDIA_MAXIMA)
		j.potencial = maxi(j.media, clampi(_redondear(j.potencial - bajada), A.MEDIA_MINIMA, A.MEDIA_MAXIMA))
		_ajustar_atributos(j, j.media - antes, 25)


## Minutos, rendimiento, factor y techo de un jugador cuyos partidos no se
## juegan (clubes de afuera, otras ligas, libres).
func _evolucion_estimada(j: Dictionary) -> Array:
	if str(j.club) == "":
		return [0.0, 0.0, 0.3, 70.0]
	var z := randfn(0.0, 0.8)
	var info: Dictionary = mercado.info_club(j.club)
	if info.exterior:
		var liga_ext: Dictionary = mercado.liga_exterior(info.liga)
		var minutos := 0.8 if (str(j.get("cedido_de", "")) != "" or j.media >= info.nivel - 4) else 0.45
		return [minutos, z, float(liga_ext.factor), info.nivel + 10.0]
	var nivel := int(liga(info.liga).get("nivel", 1))
	var titular: bool = titulares(j.club, info.liga).has(j)
	var datos_nivel: Dictionary = A.NIVELES_LIGA.get(nivel, {"factor": 0.15, "media": 50.0})
	return [0.85 if titular else 0.25, z, float(datos_nivel.factor),
		minf(info.nivel, datos_nivel.media) + A.MARGEN_TECHO]


## Retiros: los veteranos (de cualquier club o libres) cuelgan las botas.
## Los de tu liga quedan en "ultimos_retiros". Los juveniles suben después,
## en Juego.subir_canteranos (lo llama el mercado al cerrar la temporada).
var ultimos_retiros: Array = []
var ultimos_canteranos: Array = []


func _retiros() -> void:
	ultimos_retiros = []
	ultimos_canteranos = []
	var de_mi_liga := {}
	for club in clubes_de_la_liga():
		de_mi_liga[club] = true
	for j in jugadores.values().duplicate():
		var prob: float = A.PROB_RETIRO.get(j.edad, A.PROB_RETIRO_MAXIMA if j.edad > 37 else 0.0)
		if randf() >= prob:
			continue
		var club := str(j.club)
		if str(j.get("cedido_de", "")) != "":
			club = str(j.cedido_de)
		if de_mi_liga.has(club) and j.liga in [liga_id, str(j.get("cedido_liga", ""))]:
			ultimos_retiros.append({"club": club, "nombre": j.nombre, "pos": j.pos,
				"edad": j.edad, "media": j.media})
		jugadores.erase(j.id)
	_indice_sucio = true


## Cantera: cada club sube al menos un juvenil por año, y más si le faltan
## jugadores (hasta tener PLANTILLA_MINIMA, máximo 4). Del puesto donde
## tiene menos gente. Devuelve los que subieron.
func subir_canteranos(id_liga: String, club: String) -> Array:
	var lista := plantilla(id_liga, club)
	var nivel_club := media_once(club, id_liga) if not lista.is_empty() else 60.0
	var cuantos := {}
	for j in lista:
		cuantos[j.pos] = int(cuantos.get(j.pos, 0)) + 1
	var minimo: Dictionary = Eco.MINIMO_POR_PUESTO
	var n := clampi(Eco.PLANTILLA_MINIMA - lista.size(), 1, Eco.CANTERA_MAXIMA)
	var nuevos := []
	for i in n:
		var pos := "MED"
		var falta := -99.0
		for p in minimo:
			var f: float = minimo[p] - int(cuantos.get(p, 0)) + randf() * 0.5
			if f > falta:
				falta = f
				pos = p
		cuantos[pos] = int(cuantos.get(pos, 0)) + 1
		var j := _crear_canterano(id_liga, club, pos, nivel_club)
		nuevos.append({"club": club, "nombre": j.nombre, "pos": j.pos, "edad": j.edad,
			"media": j.media, "potencial": j.potencial})
		if id_liga == liga_id:
			ultimos_canteranos.append(nuevos[-1])
	return nuevos


const PUESTOS_POR_POSICION := {"POR": ["POR"], "DEF": ["LD", "LI", "DFC", "DFC"],
	"MED": ["MCD", "MC", "MCO"], "DEL": ["ED", "EI", "DC"]}


func _crear_canterano(id_liga: String, club: String, pos: String, nivel_club: float) -> Dictionary:
	var rango: Array = A.CANTERA_MEDIA_BAJO_CLUB
	var media := clampi(roundi(nivel_club - randf_range(rango[0], rango[1])), A.MEDIA_MINIMA, 85)
	var extra: Array = A.CANTERA_POTENCIAL_EXTRA
	# Mejores instalaciones (y academia) = juveniles con más futuro.
	var extra_inst := Instalaciones.extra_cantera(instalaciones.nivel_efectivo(club))
	var potencial := clampi(roundi(media + randf_range(extra[0], extra[1]) + extra_inst), media, 94)
	var j := crear_jugador(pos, PUESTOS_POR_POSICION[pos].pick_random(), randi_range(17, 19),
		media, potencial, "en", id_liga, club)
	j.id = "CAN" + str(j.id).substr(3)
	jugadores.erase("GEN" + str(j.id).substr(3))
	jugadores[j.id] = j
	j.salario = mercado.redondear_sueldo(mercado.sueldo_base(j, club) * 0.8)
	j.contrato = temporada + 3
	return j


## Si una subida pasa del techo de la liga, lo que sobra cuenta poco.
func _con_techo(desde: float, subida: float, techo: float) -> float:
	if subida <= 0.0 or desde + subida <= techo:
		return subida
	var bajo_techo := maxf(0.0, techo - desde)
	return bajo_techo + (subida - bajo_techo) * A.SUBIDA_SOBRE_TECHO


## Una temporada en la vida de un jugador.
## minutos: parte de los partidos que jugó (0 a 1).
## rendimiento: en desviaciones (ver _rendimientos).
## factor y techo: los del nivel de la liga (ver NIVELES_LIGA).
## instal: nivel de las instalaciones de entrenamiento de su club (1 a 50).
func _evolucionar_jugador(j: Dictionary, minutos: float, rendimiento: float,
		factor: float, techo: float, instal: float = Instalaciones.I.NIVEL_NEUTRO) -> void:
	var edad: int = j.edad
	var media := float(j.media)
	var potencial := float(j.potencial)
	minutos = clampf(minutos, 0.0, 1.0)

	# 1. Edad y minutos: los jóvenes crecen hacia su potencial, los veteranos bajan.
	#    Las instalaciones multiplican este crecimiento y ayudan sobre todo
	#    a los que no juegan (entrenar es lo único que tienen).
	var por_minutos: float = lerpf(Instalaciones.sin_minutos(instal), 1.0,
		clampf(minutos / A.MINUTOS_COMPLETOS, 0.0, 1.0))
	if minutos >= 0.8:
		por_minutos *= A.BONO_TITULAR_FIJO
	var tasa: float = A.CRECIMIENTO_POR_EDAD.get(edad, 0.34 if edad < 16 else 0.0)
	var crecimiento := tasa * maxf(potencial - media, 0.0) * por_minutos * Instalaciones.mult_crecimiento(instal)
	var bajada: float = A.BAJADA_POR_EDAD.get(edad, A.BAJADA_MAXIMA if edad > 37 else 0.0)
	if bajada > 0.0:
		bajada *= randf_range(0.6, 1.4) * Instalaciones.mult_bajada(instal)
		if minutos < A.MINUTOS_PARA_RENDIMIENTO:
			bajada *= A.BAJADA_EXTRA_SIN_MINUTOS

	# 2. Rendimiento: solo cuenta si jugó lo suficiente.
	var z := clampf(rendimiento, -3.0, 3.0) if minutos >= A.MINUTOS_PARA_RENDIMIENTO else 0.0
	var por_rendimiento := z * A.MEDIA_POR_RENDIMIENTO
	if por_rendimiento > 0.0:
		por_rendimiento = _con_techo(media + crecimiento, por_rendimiento * factor, techo)
	var nueva_media := media + crecimiento - bajada + por_rendimiento + randfn(0.0, 0.4)

	# 3. Potencial: se mueve con el rendimiento (menos con los años y en
	#    ligas chicas), y en los jóvenes con algo de azar.
	var movil: float = A.POTENCIAL_MOVIL_POR_EDAD.get(edad, 1.0 if edad < 16 else 0.0)
	var cambio_pot := z * movil * (A.POTENCIAL_POR_RENDIMIENTO if z > 0.0 else A.POTENCIAL_POR_MAL_RENDIMIENTO)
	if cambio_pot > 0.0:
		cambio_pot = _con_techo(potencial, cambio_pot * factor, techo)
	if edad < 24:
		cambio_pot += randfn(0.0, A.RUIDO_POTENCIAL_JOVEN) + Instalaciones.extra_potencial(instal) * movil
	if edad >= 21 and edad < 30 and minutos < A.MINUTOS_MINIMOS_JOVEN \
			and randf() < A.PROB_PERDER_POTENCIAL_SIN_JUGAR:
		cambio_pot -= randf_range(1.0, 2.0)
	var nuevo_pot := potencial + cambio_pot

	var m := clampi(_redondear(nueva_media), A.MEDIA_MINIMA, A.MEDIA_MAXIMA)
	var p := clampi(_redondear(nuevo_pot), A.MEDIA_MINIMA, A.MEDIA_MAXIMA)
	# A partir de los 30 el potencial es la media: ya llegó a su techo.
	if edad >= 29:
		p = m
	p = maxi(p, m)
	_ajustar_atributos(j, m - int(j.media), edad)
	j.media = m
	j.potencial = p
	j.edad = edad + 1


## Reparte el cambio de media entre los atributos. Al envejecer se pierde
## sobre todo ritmo y físico; al crecer, todo sube un poco (con variedad).
func _ajustar_atributos(j: Dictionary, cambio: int, edad: int) -> void:
	if cambio == 0 or j.atributos.size() < 6:
		return
	var forma := [1.0, 1.0, 1.0, 1.0, 1.0, 1.0]
	if cambio < 0 and edad >= 28:
		forma = A.FORMA_BAJADA_POR if j.pos == "POR" else A.FORMA_BAJADA
	for i in 6:
		var valor: float = j.atributos[i] + cambio * forma[i] + randfn(0.0, 0.5 * sqrt(absf(cambio)))
		j.atributos[i] = clampi(_redondear(valor), A.ATRIBUTO_MINIMO, A.ATRIBUTO_MAXIMO)


# ------------------------------------------------------- Fin de temporada

## Puestos que cumplen el objetivo: Europa en la 1.ª división, ascenso en las demás.
func puestos_objetivo() -> int:
	return 4 if division == 1 else 3


func texto_objetivo() -> String:
	if division == 1:
		return "Termina entre los %d primeros para jugar en Europa." % puestos_objetivo()
	return "Termina entre los %d primeros para subir a la División %d." % [puestos_objetivo(), division - 1]


## Arma el resumen de la temporada, paga el premio final y suma títulos.
func _cerrar_temporada() -> void:
	var filas := tabla_ordenada()
	var pos := posicion_actual()
	var total := filas.size()
	var fila: Dictionary = tabla[nombre_club]
	var titulos := []
	if pos == 1:
		titulos.append(str(liga_actual().nombre))
		palmares.append({"temporada": temporada, "titulo": str(liga_actual().nombre)})
	var mejor_victoria := {}
	for r in resultados:
		if r.gf > r.gc and (mejor_victoria.is_empty() or r.gf - r.gc > mejor_victoria.gf - mejor_victoria.gc):
			mejor_victoria = r
	resumen_final = {
		"temporada": temporada,
		"liga": str(liga_actual().nombre),
		"posicion": pos,
		"total_clubes": total,
		"campeon": filas[0].nombre,
		"pts": fila.pts, "g": fila.g, "e": fila.e, "p": fila.p, "gf": fila.gf, "gc": fila.gc,
		"titulos": titulos,
		"objetivo": texto_objetivo(),
		"objetivo_cumplido": pos <= puestos_objetivo(),
		"mejor_victoria": mejor_victoria,
		"mejores_jugadores": mejores_jugadores(3),
		"goleadores_club": goleadores(nombre_club, 3),
		"goleadores_liga": goleadores("", 5),
		"asistentes_club": ranking("asistencias", nombre_club, 3),
		"asistentes_liga": ranking("asistencias", "", 5),
		"mejores_liga": mejores_jugadores(5, ""),
	}
	# Los jugadores evolucionan (después de armar el resumen con sus datos).
	var cambios := _evolucionar_liga()
	resumen_final["evolucion"] = cambios.filter(func(c): return c.club == nombre_club)
	var revelaciones := cambios.filter(func(c): return c.edad <= 25 and c.potencial > c.potencial_antes)
	revelaciones.sort_custom(func(a, b): return a.potencial - a.potencial_antes > b.potencial - b.potencial_antes)
	resumen_final["revelaciones"] = revelaciones.slice(0, 5)
	resumen_final["retiros"] = ultimos_retiros.filter(func(c): return c.club == nombre_club)
	# Mercado: vuelven los cedidos, terminan contratos, sube la cantera y la
	# directiva da el presupuesto para la próxima temporada.
	var dinero_antes := dinero
	var cierre: Dictionary = mercado.fin_de_temporada(filas)
	# Con el presupuesto nuevo, los clubes de la IA mejoran sus instalaciones.
	instalaciones.inversion_ia()
	resumen_final["canteranos"] = ultimos_canteranos.filter(func(c): return c.club == nombre_club)
	resumen_final["presupuesto"] = cierre.presupuesto
	resumen_final["premio_final"] = dinero - dinero_antes
	resumen_final["dinero_total"] = dinero
	resumen_final["gastado"] = int(mercado.balance.gastado)
	resumen_final["ingresado"] = int(mercado.balance.ingresado)
	for k in ["vuelven", "se_van", "fichajes_liga", "tus_fichajes", "tus_ventas"]:
		resumen_final[k] = cierre[k]


func nombre_division() -> String:
	return str(liga_actual().nombre)


func dinero_con_formato() -> String:
	return formatear_dinero(dinero)


## Dinero en corto: "$ 45 M", "$ 2,5 M", "$ 850 mil".
func dinero_corto(cantidad: int) -> String:
	var signo := "-" if cantidad < 0 else ""
	var x := absi(cantidad)
	if x >= 1_000_000:
		var m := x / 1_000_000.0
		var texto := ("%.1f" % m).replace(".0", "") if m < 100 else str(roundi(m))
		return "%s$ %s M" % [signo, texto.replace(".", ",")]
	if x >= 1000:
		return "%s$ %d mil" % [signo, roundi(x / 1000.0)]
	return "%s$ %d" % [signo, x]


## Convierte 50000 en "$ 50.000"
func formatear_dinero(cantidad: int) -> String:
	var texto := str(cantidad)
	var con_puntos := ""
	while texto.length() > 3:
		con_puntos = "." + texto.right(3) + con_puntos
		texto = texto.left(texto.length() - 3)
	return "$ " + texto + con_puntos


func guardar_partida() -> void:
	var datos := {
		"nombre_club": nombre_club,
		"liga_id": liga_id,
		"division": division,
		"temporada": temporada,
		"jornada": jornada,
		"dinero": dinero,
		"puntos": puntos,
		"proximo_rival": proximo_rival,
		"juegas_de_local": juegas_de_local,
		"tabla": tabla,
		"calendario": calendario,
		"estadisticas": estadisticas,
		"resultados": resultados,
		"resumen_final": resumen_final,
		"palmares": palmares,
		"formas": formas,
		"version": 2,
		"mundo": jugadores,
		"siguiente_id": siguiente_id,
		"mercado": mercado.guardar(),
		"tactica": tacticas.guardar(),
		"instalaciones": instalaciones.guardar(),
	}
	var archivo := FileAccess.open(RUTA_PARTIDA, FileAccess.WRITE)
	if archivo:
		archivo.store_string(JSON.stringify(datos))


func cargar_partida() -> bool:
	if not hay_partida_guardada():
		return false
	var datos = JSON.parse_string(FileAccess.get_file_as_string(RUTA_PARTIDA))
	if typeof(datos) != TYPE_DICTIONARY:
		return false
	nombre_club = str(datos.get("nombre_club", "Mi Club"))
	liga_id = str(datos.get("liga_id", LIGA_INICIAL))
	division = int(datos.get("division", 5))
	temporada = int(datos.get("temporada", 1))
	jornada = int(datos.get("jornada", 1))
	dinero = int(datos.get("dinero", 50000))
	puntos = int(datos.get("puntos", 0))
	tabla = {}
	var t = datos.get("tabla", {})
	if typeof(t) == TYPE_DICTIONARY:
		for nombre in t:
			var f: Dictionary = {}
			for k in ["pj", "g", "e", "p", "gf", "gc", "pts"]:
				f[k] = int(t[nombre].get(k, 0))
			tabla[nombre] = f
	calendario = datos.get("calendario", []) if typeof(datos.get("calendario")) == TYPE_ARRAY else []
	# JSON guarda los números como decimales: se vuelven a enteros.
	estadisticas = {}
	var e = datos.get("estadisticas", {})
	if typeof(e) == TYPE_DICTIONARY:
		for clave in e:
			var f: Dictionary = e[clave]
			estadisticas[clave] = {"club": str(f.get("club", "")), "nombre": str(f.get("nombre", "")),
				"pos": str(f.get("pos", "")), "goles": int(f.get("goles", 0)),
				"asistencias": int(f.get("asistencias", 0)),
				"pj": int(f.get("pj", 0)), "ent": int(f.get("ent", 0)),
				"nota_total": float(f.get("nota_total", 0.0))}
	resultados = []
	for r in datos.get("resultados", []):
		resultados.append({"jornada": int(r.jornada), "rival": str(r.rival), "local": bool(r.local),
			"gf": int(r.gf), "gc": int(r.gc)})
	resumen_final = datos.get("resumen_final", {}) if typeof(datos.get("resumen_final")) == TYPE_DICTIONARY else {}
	palmares = datos.get("palmares", []) if typeof(datos.get("palmares")) == TYPE_ARRAY else []
	_cargar_mundo(datos)
	tacticas.cargar(datos.get("tactica", {}))
	instalaciones.cargar(datos.get("instalaciones", {}))
	formas = {}
	var fo = datos.get("formas", {})
	if typeof(fo) == TYPE_DICTIONARY:
		for id in fo:
			formas[id] = float(fo[id])
	_limpiar_caches()
	# Partidas guardadas antes del calendario: se arma uno nuevo.
	if tabla.is_empty() or not tabla.has(nombre_club) or calendario.is_empty():
		_empezar_temporada(false)
	_preparar_proximo_partido()
	return true


## Los jugadores de la partida. Las partidas de antes del mercado no los
## tenían todos: se arma el mundo desde los archivos y se aplican sus cambios.
func _cargar_mundo(datos: Dictionary) -> void:
	var mundo = datos.get("mundo", null)
	if typeof(mundo) != TYPE_DICTIONARY or mundo.is_empty():
		_crear_mundo(datos)
		mercado.cargar({})
		_convertir_estadisticas_viejas()
		return
	jugadores = {}
	for id in mundo:
		var j: Dictionary = mundo[id]
		for k in ["edad", "media", "potencial", "salario", "contrato"]:
			j[k] = int(j.get(k, 0))
		for k in ["liga", "club", "cedido_de", "cedido_liga", "nombre", "pos", "puesto", "id", "nac"]:
			j[k] = str(j.get(k, ""))
		j.atributos = j.get("atributos", []).map(func(x): return int(x))
		j.transferible = bool(j.get("transferible", false))
		if j.has("energia"):
			j.energia = float(j.energia)
		for k in ["libre_desde", "llegada", "lesion"]:
			if j.has(k):
				j[k] = int(j[k])
		jugadores[str(id)] = j
	siguiente_id = int(datos.get("siguiente_id", jugadores.size() + 1))
	_indice_sucio = true
	mercado.cargar(datos.get("mercado", {}))
	_dar_nacionalidades()


## Antes las estadísticas iban por "club|nombre"; ahora por el id del jugador.
func _convertir_estadisticas_viejas() -> void:
	var nuevas := {}
	for clave in estadisticas:
		var f: Dictionary = estadisticas[clave]
		var nueva: String = clave
		for j in plantilla(liga_id, f.club):
			if j.nombre == f.nombre:
				nueva = j.id
		nuevas[nueva] = f
	estadisticas = nuevas


func guardar_opciones() -> void:
	var config := ConfigFile.new()
	config.set_value("audio", "musica", musica_activada)
	config.set_value("audio", "sonido", sonido_activado)
	config.save(RUTA_OPCIONES)


func cargar_opciones() -> void:
	var config := ConfigFile.new()
	if config.load(RUTA_OPCIONES) == OK:
		musica_activada = config.get_value("audio", "musica", true)
		sonido_activado = config.get_value("audio", "sonido", true)
