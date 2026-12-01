extends Node
## "Juego" es un script global (autoload): existe siempre, en todas las pantallas.
## Aquí viven los datos de la carrera (tu club, la división, el dinero...)
## y las funciones para guardarlos y cargarlos del teléfono.

const RUTA_PARTIDA := "user://partida.json"
const RUTA_OPCIONES := "user://opciones.cfg"

## Todas las ligas, clubes y jugadores están en res://datos/ligas.gd
const Ligas = preload("res://datos/ligas.gd")

## Liga donde empieza quien crea su propio club (la más baja).
const LIGA_INICIAL := "division5"

# --- Datos de la carrera ---
var nombre_club: String = ""
var liga_id: String = LIGA_INICIAL
var division: int = 5
var temporada: int = 1
var jornada: int = 1
var dinero: int = 50000
var puntos: int = 0
var proximo_rival: String = ""
## Tabla de posiciones: nombre del club -> {pj, g, e, p, gf, gc, pts}
var tabla: Dictionary = {}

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
	jornada = 1
	dinero = dinero_inicial
	puntos = 0
	_reiniciar_tabla()
	proximo_rival = _rival_de_la_jornada()
	guardar_partida()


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


## Tu club con sus jugadores (vacío si creaste tu propio club).
func club_actual() -> Dictionary:
	for club in liga_actual().clubes:
		if club.nombre == nombre_club:
			return club
	return {}


## Lista de rivales: todos los clubes de la liga menos el tuyo.
func rivales() -> Array:
	var lista := []
	for club in liga_actual().clubes:
		if club.nombre != nombre_club:
			lista.append(club.nombre)
	return lista


func _rival_de_la_jornada() -> String:
	var lista := rivales()
	return lista[(jornada - 1) % lista.size()]


func texto_dificultad(nivel: int) -> String:
	return ["Fácil", "Media", "Difícil"][clampi(nivel, 1, 3) - 1]


## Partido de prueba: el resultado es al azar. En la Fase 3 del roadmap
## esto se cambia por un partido jugable de verdad.
func jugar_partido_rapido() -> Dictionary:
	var goles_tuyos := _goles(media_club(nombre_club), media_club(proximo_rival), true)
	var goles_rival := _goles(media_club(proximo_rival), media_club(nombre_club), false)
	_anotar_partido(nombre_club, proximo_rival, goles_tuyos, goles_rival)
	_simular_resto_de_jornada(proximo_rival)
	var premio := 0
	if goles_tuyos > goles_rival:
		puntos += 3
		premio = 5000
	elif goles_tuyos == goles_rival:
		puntos += 1
		premio = 2000
	else:
		premio = 500
	dinero += premio
	var resultado := {
		"rival": proximo_rival,
		"goles_tuyos": goles_tuyos,
		"goles_rival": goles_rival,
		"premio": premio,
	}
	jornada += 1
	proximo_rival = _rival_de_la_jornada()
	guardar_partida()
	return resultado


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


## Media de un club (promedio de sus jugadores). Sin jugadores: 70.
func media_club(nombre: String) -> float:
	for club in liga_actual().clubes:
		if club.nombre == nombre and not club.jugadores.is_empty():
			var total := 0.0
			for j in club.jugadores:
				total += j[2]
			return total / club.jugadores.size()
	return 70.0


## Goles al azar, pero el equipo con mejor media tiende a marcar más.
func _goles(media_propia: float, media_rival: float, local: bool) -> int:
	var esperado := clampf(1.3 + (media_propia - media_rival) * 0.08 + (0.2 if local else 0.0), 0.2, 3.5)
	var goles := 0
	for i in 6:
		if randf() < esperado / 6.0:
			goles += 1
	return goles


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


## Los demás clubes también juegan su partido de la jornada.
func _simular_resto_de_jornada(rival: String) -> void:
	var resto := clubes_de_la_liga().filter(func(n): return n != nombre_club and n != rival)
	resto.shuffle()
	while resto.size() >= 2:
		var a: String = resto.pop_back()
		var b: String = resto.pop_back()
		_anotar_partido(a, b, _goles(media_club(a), media_club(b), true), _goles(media_club(b), media_club(a), false))


func nombre_division() -> String:
	return str(liga_actual().nombre)


func dinero_con_formato() -> String:
	return formatear_dinero(dinero)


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
		"tabla": tabla,
	}
	var archivo := FileAccess.open(RUTA_PARTIDA, FileAccess.WRITE)
	if archivo:
		archivo.store_string(JSON.stringify(datos, "\t"))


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
	proximo_rival = str(datos.get("proximo_rival", _rival_de_la_jornada()))
	tabla = {}
	var t = datos.get("tabla", {})
	if typeof(t) == TYPE_DICTIONARY:
		for nombre in t:
			var f: Dictionary = {}
			for k in ["pj", "g", "e", "p", "gf", "gc", "pts"]:
				f[k] = int(t[nombre].get(k, 0))
			tabla[nombre] = f
	if tabla.is_empty() or not tabla.has(nombre_club):
		_reiniciar_tabla()
	return true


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
