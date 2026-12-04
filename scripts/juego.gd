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
const Temporada = preload("res://scripts/temporada.gd")
const Cal = preload("res://datos/calendario.gd")
const PalmaresHistorico = preload("res://datos/palmares_historico.gd")
const Carrera = preload("res://scripts/carrera.gd")
const Retos = preload("res://scripts/retos.gd")
const Club = preload("res://scripts/club.gd")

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
## Títulos ganados en esta partida por cada club: {club: {comp: cantidad}}
var titulos_partida: Dictionary = {}
## Año (fin de temporada) de cada uno de esos títulos: {club: {comp: [2027, ...]}}
var anios_partida: Dictionary = {}
## Mercado de fichajes y dinero de todos los clubes (scripts/mercado.gd).
var mercado = Mercado.new(self)
## Tu táctica, la energía y las lesiones (scripts/tacticas.gd).
var tacticas = Tacticas.new(self)
## Instalaciones de entrenamiento de todos los clubes (ver scripts/instalaciones.gd).
var instalaciones = Instalaciones.new(self)
## La temporada día por día: ligas, copas, Champions, ascensos (scripts/temporada.gd).
var temp = Temporada.new(self)
## Tu carrera de mánager: directiva, despidos, ofertas, titulares (scripts/carrera.gd).
var carrera = Carrera.new(self)
## Retos de la temporada (scripts/retos.gd).
var retos = Retos.new(self)
## Tu estadio, la afición y las entradas (scripts/club.gd).
var estadio = Club.new(self)
## Clubes de cada liga (cambian con los ascensos y descensos): id -> [nombres]
var miembros: Dictionary = {}
## Nivel de los clubes que bajaron a la League Two (de fondo): club -> media
var niveles_ext: Dictionary = {}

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
	titulos_partida = {}
	anios_partida = {}
	miembros = {}
	niveles_ext = {}
	temp = Temporada.new(self)
	_iniciar_miembros()
	tacticas.tactica = Tacticas.tactica_vacia()
	instalaciones.nueva_carrera()
	# Carrera nueva: los jugadores vuelven a ser los del archivo de la liga.
	mercado.nueva_carrera()
	_crear_mundo()
	carrera = Carrera.new(self)
	carrera.nueva_carrera()
	estadio = Club.new(self)
	estadio.nueva_carrera()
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
	_sortear_formas()
	temp.empezar()
	_enlazar_liga()
	carrera.empezar_temporada()
	if estadio.empezar_temporada():
		carrera._noticia("¡%s estrena estadio: %s mil lugares!" % [nombre_club, Club.capacidad(estadio.nivel) / 1000], "oro")
	retos.empezar_temporada()
	_preparar_proximo_partido()
	guardar_partida()


## "tabla", "calendario" y "jornada" son los de tu liga (dentro de Juego.temp).
func _enlazar_liga() -> void:
	var l: Dictionary = temp.ligas.get(liga_id, {})
	if l.is_empty():
		return
	tabla = l.tabla
	calendario = l.calendario
	jornada = int(l.jornada)
	puntos = int(tabla.get(nombre_club, {}).get("pts", 0))


## Después de ver el resumen: empieza la temporada siguiente
## (con los ascensos y descensos ya hechos).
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


## Datos de un club por su nombre (de cualquier liga, también las de afuera;
## vacío si no existe, p. ej. tu club creado).
func buscar_club(nombre: String) -> Dictionary:
	return datos_club(nombre)


var _datos_clubes: Dictionary = {}


func datos_club(nombre: String) -> Dictionary:
	if _datos_clubes.is_empty():
		for l in Ligas.LIGAS:
			for c in l.clubes:
				var d: Dictionary = c.duplicate()
				d["liga_original"] = l.id
				_datos_clubes[c.nombre] = d
		for l in Mundo.LIGAS:
			for c in l.clubes:
				_datos_clubes[c[0]] = {"nombre": c[0], "corto": c[1], "reputacion": c[2], "nivel": c[3],
					"liga_original": l.id, "color": "#888888", "color2": "#FFFFFF"}
	return _datos_clubes.get(nombre, {})


## Ligas cuyos clubes cambian con ascensos y descensos.
const LIGAS_CON_MOVIMIENTO := ["premier", "championship", "league_one", "ext_league_two"]


func _iniciar_miembros() -> void:
	for id in LIGAS_CON_MOVIMIENTO:
		if miembros.has(id):
			continue
		var lista := []
		for l in Ligas.LIGAS:
			if l.id == id:
				lista = l.clubes.map(func(c): return c.nombre)
		for l in Mundo.LIGAS:
			if l.id == id:
				lista = l.clubes.map(func(c): return c[0])
		miembros[id] = lista
	_liga_de_club_cache = {}


## Clubes de una liga (con tu club creado, si es la tuya).
func clubes_de(id_liga: String) -> Array:
	var lista: Array
	if miembros.has(id_liga):
		lista = miembros[id_liga].duplicate()
	else:
		lista = []
		for l in Ligas.LIGAS:
			if l.id == id_liga:
				lista = l.clubes.map(func(c): return c.nombre)
		if lista.is_empty():
			for l in Mundo.LIGAS:
				if l.id == id_liga:
					lista = l.clubes.map(func(c): return c[0])
	if id_liga == liga_id and nombre_club != "" and not lista.has(nombre_club):
		lista.append(nombre_club)
	return lista


var _liga_de_club_cache: Dictionary = {}


## Liga en la que juega hoy un club ("" si no existe).
func liga_de_club(club: String) -> String:
	if club == nombre_club and club != "":
		return liga_id
	if _liga_de_club_cache.is_empty():
		for l in Ligas.LIGAS:
			for c in clubes_de(l.id):
				_liga_de_club_cache[c] = l.id
		for l in Mundo.LIGAS:
			for c in clubes_de(l.id):
				_liga_de_club_cache[c] = l.id
	return str(_liga_de_club_cache.get(club, ""))


## Un club cambia de liga (ascenso o descenso): él y sus jugadores.
func mover_club(club: String, desde: String, hacia: String) -> void:
	if miembros.has(desde):
		miembros[desde].erase(club)
	if not miembros.has(hacia):
		miembros[hacia] = []
	if not miembros[hacia].has(club):
		miembros[hacia].append(club)
	if hacia.begins_with("ext_"):
		niveles_ext[club] = media_once(club)
	else:
		niveles_ext.erase(club)
	for j in jugadores.values():
		if j.club == club:
			j.liga = hacia
		if str(j.get("cedido_de", "")) == club:
			j.cedido_liga = hacia
	if club == nombre_club:
		liga_id = hacia
		division = int(liga(hacia).get("nivel", division))
	_liga_de_club_cache = {}
	_indice_sucio = true
	_limpiar_caches()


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


## Los jugadores de un club, sea de la liga que sea.
func plantilla_de(nombre: String) -> Array:
	if nombre == "":
		return []
	if jugadores.is_empty():
		_crear_mundo()
	if _indice_sucio:
		_reindexar()
	return _indice_club.get(nombre, [])


## Jugadores libres (sin club).
func libres() -> Array:
	return plantilla("", "")


var _indice_club: Dictionary = {}


func _reindexar() -> void:
	_indice = {}
	_indice_club = {}
	for j in jugadores.values():
		var clave: String = j.liga + "|" + j.club
		if not _indice.has(clave):
			_indice[clave] = []
		_indice[clave].append(j)
		if j.club != "":
			if not _indice_club.has(j.club):
				_indice_club[j.club] = []
			_indice_club[j.club].append(j)
	_indice_sucio = false


## Cambia a un jugador de club (o lo deja libre con "" y "").
func mover_jugador(j: Dictionary, id_liga: String, club: String) -> void:
	tacticas.olvidar(str(j.club))
	tacticas.olvidar(club)
	var antes := str(j.club)
	j.liga = id_liga
	j.club = club
	_indice_sucio = true
	if mercado:
		mercado.olvidar_clubes([antes, club])
	_cache_promedios.clear()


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


## El mejor 11 de un club (formación 4-3-3, por media). Sirve para medir su nivel.
func titulares(nombre: String, _id_liga: String = "") -> Array:
	return once_de(plantilla_de(nombre))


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
	return temp.terminada()


## Deja listo tu próximo partido (de liga, copa o Champions).
func _preparar_proximo_partido() -> void:
	proximo_rival = ""
	juegas_de_local = true
	var prox: Array = temp.proximos_partidos(1)
	if not prox.is_empty():
		proximo_rival = prox[0].rival
		juegas_de_local = prox[0].local


## Tu próximo partido: {dia, comp, texto, rival, local, neutral} (vacío si no hay).
func proximo_partido() -> Dictionary:
	var prox: Array = temp.proximos_partidos(1)
	return prox[0] if not prox.is_empty() else {}


# ------------------------------------------------------------------ Partidos

## Avanza hasta tu próximo partido y lo juega (con todos los partidos de las
## otras ligas y copas de esas fechas). Si ya no te quedan partidos, simula
## el resto de la temporada.
func jugar_partido_rapido() -> Dictionary:
	var resultado := {"rival": "", "local": true, "goles_tuyos": 0, "goles_rival": 0, "goleadores": [],
		"avisos": [], "descanso": true, "fin_temporada": false, "competicion": "", "extra": "", "dia": 0}
	if temporada_terminada():
		resultado.fin_temporada = true
		return resultado
	tacticas.avisos = []
	mercado.avisos = []
	var avisos_mercado := []
	var tuyo: Dictionary = temp.avanzar()
	if not tuyo.is_empty():
		resultado.merge(tuyo, true)
		resultado.descanso = false
	puntos = int(tabla.get(nombre_club, {}).get("pts", 0))
	var avisos_retos := []
	if not tuyo.is_empty():
		estadio.despues_del_partido(resultado)
		carrera.despues_del_partido(resultado)
		avisos_retos = retos.despues_del_partido(resultado)
	resultado.avisos = temp.avisos.duplicate() + tacticas.avisos.duplicate() + _avisos_mercado + avisos_retos
	resultado.sorteos = temp.sorteos.duplicate()
	_avisos_mercado = []
	partido_jugado = {}
	resultados_previos = {}
	if temporada_terminada():
		_cerrar_temporada()
		resultado.fin_temporada = true
	_preparar_proximo_partido()
	guardar_partida()
	return resultado


var _avisos_mercado: Array = []


## Solo para las pruebas de balance (herramientas/): da por jugada una
## jornada de tu liga que la prueba jugó con _jugar, sin copas ni otras ligas.
func pasar_jornada() -> void:
	temp.ligas[liga_id].jornada = int(temp.ligas[liga_id].jornada) + 1
	tacticas.despues_de_jornada()
	despues_de_tu_jornada()


## Después de cada jornada de TU liga: pasa una semana para el mercado
## (ventanas, sueldos) y las instalaciones.
func despues_de_tu_jornada() -> void:
	jornada = int(temp.ligas[liga_id].jornada)
	instalaciones.despues_de_jornada()
	mercado.despues_de_jornada()
	_avisos_mercado.append_array(mercado.avisos)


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
## Partido de tu liga (lo usan las pruebas).
func _jugar(local: String, visita: String) -> Dictionary:
	return jugar(local, visita, {"tabla": tabla, "ref": liga_id})


## Juega un partido de cualquier competición. ctx:
##   tabla: tabla donde se anota (sin tabla: partido de copa)
##   ref: liga que sirve de referencia para la media (los dos equipos igual)
##   neutral: cancha neutral (finales): nadie tiene ventaja de local
##   stats: dónde se anotan goles, asistencias y notas (liga o copa)
##   rotar: [local, visita] probabilidad de que descanse cada titular (copas)
func jugar(local: String, visita: String, ctx: Dictionary = {}) -> Dictionary:
	var rot: Array = ctx.get("rotar", [0.0, 0.0])
	var eq_local: Dictionary = tacticas.equipo_del_partido(tacticas.plan_partido(local, visita, true, float(rot[0])))
	var eq_visita: Dictionary = tacticas.equipo_del_partido(tacticas.plan_partido(visita, local, false, float(rot[1])))
	var ref := str(ctx.get("ref", liga_de_club(local)))
	var neutral := bool(ctx.get("neutral", false))
	# Una parte de los goles es "compartida" (partidos abiertos o cerrados):
	# así hay tantos empates como en la vida real.
	var comunes := _poisson(A.GOLES_COMPARTIDOS)
	var xl := _goles_esperados(eq_local, eq_visita, true, ref, neutral)
	var xv := _goles_esperados(eq_visita, eq_local, false, ref, neutral)
	var gl := comunes + _poisson(maxf(0.05, xl - A.GOLES_COMPARTIDOS))
	var gv := comunes + _poisson(maxf(0.05, xv - A.GOLES_COMPARTIDOS))
	# Resultado que ya se vio en vivo durante tu partido (otros_resultados).
	var clave := local + "|" + visita
	if resultados_previos.has(clave):
		gl = int(resultados_previos[clave][0])
		gv = int(resultados_previos[clave][1])
		resultados_previos.erase(clave)
	# Tu partido jugado en la pantalla de partido: el marcador sale de ahí.
	var forzado := {}
	if not partido_jugado.is_empty() and nombre_club in [local, visita] \
			and str(partido_jugado.rival) in [local, visita]:
		forzado = partido_jugado
		partido_jugado = {}
		var soy_local := local == nombre_club
		gl = int(forzado.goles_tuyos) if soy_local else int(forzado.goles_rival)
		gv = int(forzado.goles_rival) if soy_local else int(forzado.goles_tuyos)
		# Quién jugó y cuántos minutos (con tus cambios del partido).
		var eq_jugado: Dictionary = forzado.get("equipo", {})
		if not eq_jugado.is_empty():
			if soy_local:
				eq_local = eq_jugado
			else:
				eq_visita = eq_jugado
	if ctx.has("tabla"):
		_anotar_partido(local, visita, gl, gv, ctx.tabla)
	_stats = ctx.get("stats", estadisticas)
	# Los goles de tu partido jugado ya tienen autor (si no, se sortean).
	var jugado_local := not forzado.is_empty() and local == nombre_club
	var jugado_visita := not forzado.is_empty() and visita == nombre_club
	var jugadas_local := _goles_jugados(local, eq_local.jugaron, forzado.jugadas) if jugado_local \
		else _repartir_goles(local, eq_local.jugaron, gl)
	var jugadas_visita := _goles_jugados(visita, eq_visita.jugaron, forzado.jugadas) if jugado_visita \
		else _repartir_goles(visita, eq_visita.jugaron, gv)
	var acciones: Dictionary = forzado.get("acciones", {})
	var notas_local := _poner_notas(local, eq_local.jugaron, gl, gv, jugadas_local, xv, acciones if jugado_local else {})
	var notas_visita := _poner_notas(visita, eq_visita.jugaron, gv, gl, jugadas_visita, xl, acciones if jugado_visita else {})
	_elegir_figura(notas_local, notas_visita)
	_stats = estadisticas
	tacticas.avisos.append_array(tacticas.despues_del_partido(eq_local))
	tacticas.avisos.append_array(tacticas.despues_del_partido(eq_visita))
	return {"gl": gl, "gv": gv, "xl": xl, "xv": xv, "equipo_local": eq_local, "equipo_visita": eq_visita,
		"local": local, "visita": visita, "ref": ref, "neutral": neutral, "stats": ctx.get("stats", estadisticas),
		"goleadores_local": jugadas_local.map(func(x): return x.goleador),
		"goleadores_visita": jugadas_visita.map(func(x): return x.goleador),
		"notas_local": notas_local, "notas_visita": notas_visita}


## Tu partido jugado en la pantalla de partido (scripts/partido.gd), que
## se usa en el próximo jugar() de tu club: {rival, goles_tuyos, goles_rival,
## jugadas: [{goleador: id, asistente: id}]} (id vacío = lo decide el sorteo).
var partido_jugado: Dictionary = {}
## Resultados de los otros partidos de tu fecha que la pantalla de partido
## mostró en vivo ("local|visita" -> [goles local, goles visita]): jugar()
## los respeta para que la tabla diga lo mismo que se vio.
var resultados_previos: Dictionary = {}


## Sortea ahora los otros partidos de tu fecha de liga (con el mismo modelo)
## y los guarda en resultados_previos. Devuelve [{local, visita, gl, gv}].
func otros_resultados() -> Array:
	resultados_previos = {}
	var lista := []
	for p in temp.otros_partidos_de_tu_fecha():
		var xl := goles_esperados(p[0], p[1], true)
		var xv := goles_esperados(p[1], p[0], false)
		var comunes := _poisson(A.GOLES_COMPARTIDOS)
		var gl := comunes + _poisson(maxf(0.05, xl - A.GOLES_COMPARTIDOS))
		var gv := comunes + _poisson(maxf(0.05, xv - A.GOLES_COMPARTIDOS))
		resultados_previos[p[0] + "|" + p[1]] = [gl, gv]
		lista.append({"local": p[0], "visita": p[1], "gl": gl, "gv": gv})
	return lista


## Lo que necesita la pantalla de partido antes de jugarlo: los dos equipos
## (con su plan, puestos y energía) y los goles esperados de cada uno.
func preparar_partido() -> Dictionary:
	var p := proximo_partido()
	if p.is_empty():
		return {}
	var eq_t: Dictionary = tacticas.equipo_del_partido(tacticas.plan_partido(nombre_club, p.rival, p.local))
	var eq_r: Dictionary = tacticas.equipo_del_partido(tacticas.plan_partido(p.rival, nombre_club, not p.local))
	var ref := liga_de_club(nombre_club)
	var neutral := bool(p.get("neutral", false))
	return {"rival": p.rival, "local": p.local, "texto": p.texto, "neutral": neutral,
		"equipo_tuyo": eq_t, "equipo_rival": eq_r,
		"xg_tuyo": _goles_esperados(eq_t, eq_r, p.local, ref, neutral),
		"xg_rival": _goles_esperados(eq_r, eq_t, not p.local, ref, neutral),
		"otros": otros_resultados()}


## Anota los goles que hiciste en la pantalla de partido: cada gol a quien
## lo marcó y lo asistió. Si no se sabe quién (jugada simulada), se sortea.
func _goles_jugados(nombre: String, jugaron: Array, lista: Array) -> Array:
	var resultado := []
	for g in lista:
		var goleador := _buscar_en(jugaron, str(g.get("goleador", "")))
		if goleador.is_empty():
			resultado.append_array(_repartir_goles(nombre, jugaron, 1))
			continue
		_ficha(nombre, goleador).goles += 1
		var asistente := _buscar_en(jugaron, str(g.get("asistente", "")))
		if not asistente.is_empty():
			_ficha(nombre, asistente).asistencias += 1
		resultado.append({"goleador": goleador.nombre, "asistente": asistente.get("nombre", "")})
	return resultado


func _buscar_en(jugaron: Array, id: String) -> Dictionary:
	if id != "":
		for e in jugaron:
			if str(e.j.id) == id:
				return e.j
	return {}


## Alargue de 30 minutos (un tercio de los goles esperados). Suma los goles
## al resultado "r" de jugar() y devuelve [goles local, goles visita].
func alargue(r: Dictionary, _ctx: Dictionary = {}) -> Array:
	var xl := _goles_esperados(r.equipo_local, r.equipo_visita, true, r.ref, r.neutral) / 3.0
	var xv := _goles_esperados(r.equipo_visita, r.equipo_local, false, r.ref, r.neutral) / 3.0
	var gl := _poisson(xl)
	var gv := _poisson(xv)
	_stats = r.stats
	var jl := _repartir_goles(r.local, r.equipo_local.b, gl)
	var jv := _repartir_goles(r.visita, r.equipo_visita.b, gv)
	_stats = estadisticas
	_sumar_en_notas(r.get("notas_local", []), jl)
	_sumar_en_notas(r.get("notas_visita", []), jv)
	r.goleadores_local.append_array(jl.map(func(x): return x.goleador))
	r.goleadores_visita.append_array(jv.map(func(x): return x.goleador))
	return [gl, gv]


## Los goles del alargue también cuentan en la pantalla de notas.
func _sumar_en_notas(notas: Array, jugadas: Array) -> void:
	for jugada in jugadas:
		for n in notas:
			if n.nombre == jugada.goleador:
				n.goles += 1
				n.nota = minf(10.0, n.nota + float(A.NOTA_GOL.get(n.grupo, 1.0)))
			elif n.nombre == jugada.asistente:
				n.asistencias += 1
				n.nota = minf(10.0, n.nota + A.NOTA_ASISTENCIA)


## Tanda de penales: cinco cada uno y después muerte súbita. Un buen
## portero ataja un poco más. Devuelve [penales local, penales visita].
func penales(local: String, visita: String) -> Array:
	var p_local := 0.76 - (_portero(visita) - 75.0) * 0.004
	var p_visita := 0.76 - (_portero(local) - 75.0) * 0.004
	var a := 0
	var b := 0
	for i in 5:
		a += 1 if randf() < p_local else 0
		b += 1 if randf() < p_visita else 0
	while a == b:
		var x := 1 if randf() < p_local else 0
		var y := 1 if randf() < p_visita else 0
		a += x
		b += y
	return [a, b]


func _portero(club: String) -> float:
	var mejor := 60.0
	for j in plantilla_de(club):
		if j.pos == "POR":
			mejor = maxf(mejor, float(j.media))
	return mejor


## Goles que se esperan de "club" contra "rival" (sin jugar el partido).
func goles_esperados(club: String, rival: String, local: bool) -> float:
	return _goles_esperados(
		tacticas.equipo_del_partido(tacticas.plan_partido(club, rival, local)),
		tacticas.equipo_del_partido(tacticas.plan_partido(rival, club, not local)), local, liga_de_club(club))


func _goles_esperados(equipo: Dictionary, rival: Dictionary, local: bool, ref: String = "", neutral: bool = false) -> float:
	if ref == "":
		ref = liga_id
	var base := A.GOLES_BASE_LOCAL if local else A.GOLES_BASE_VISITA
	if neutral:
		base = (A.GOLES_BASE_LOCAL + A.GOLES_BASE_VISITA) / 2.0
	var diferencia := (fuerza_equipo(equipo, "ataque") - _promedio_liga("ataque", ref)) \
		- (fuerza_equipo(rival, "defensa") - _promedio_liga("defensa", ref))
	# Jerarquía: los grandes de verdad imponen su plantel (ver DOMINIO_LIGA).
	diferencia += _bono_grande(str(equipo.plan.club), ref) - _bono_grande(str(rival.plan.club), ref)
	var dia := exp(randfn(0.0, A.VARIACION_DIA))
	var sensibilidad: float = A.SENSIBILIDAD * float(A.SENSIBILIDAD_LIGA.get(ref, 1.0))
	var x := base * exp(sensibilidad * diferencia) * dia * tacticas.factor_estilo(equipo, rival)
	# Tu afición empuja (o pesa) cuando juegas en tu estadio.
	if local and not neutral and str(equipo.plan.club) == nombre_club:
		x *= estadio.factor_local()
	return x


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
	return _fuerza_entradas(_entradas_neutras(titulares(nombre)), tarea) - _promedio_liga(tarea, liga_de_club(nombre))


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
	var clave := "%s|%s" % [tarea, pos]
	if not _cache_escala.has(clave):
		var pesos := _pesos_tarea(tarea, pos)
		var suma := 0.0
		var n := 0
		var clubes: Array = clubes_de("premier") + clubes_de("championship") + clubes_de("league_one")
		if not clubes.has(nombre_club):
			clubes.append_array(clubes_de_la_liga())
		for club in clubes:
			for j in plantilla_de(club):
				if j.pos == pos and j.atributos.size() >= 6:
					suma += j.media - _compuesto(j.atributos, pesos)
					n += 1
		_cache_escala[clave] = suma / n if n > 0 else 0.0
	return _cache_escala[clave]


var _cache_promedios: Dictionary = {}


## Ataque o defensa promedio de los titulares de la liga. Se resta para que
## la base de goles no cambie aunque toda la liga suba o baje de nivel.
func _promedio_liga(tarea: String, ref: String = "") -> float:
	if ref == "" or ref.begins_with("ext_"):
		ref = "premier"
	var clave := "%s|%s|%s" % [ref, nombre_club, tarea]
	if not _cache_promedios.has(clave):
		var clubes := clubes_de(ref)
		var total := 0.0
		for c in clubes:
			total += _fuerza_entradas(_entradas_neutras(titulares(c)), tarea)
		_cache_promedios[clave] = total / maxi(1, clubes.size())
	return _cache_promedios[clave]


## Bono de "grande": crece con el cuadrado de lo que el 11 ideal del club
## (descansado) supera al promedio de su liga. Cero para los del montón.
func _bono_grande(club: String, ref: String) -> float:
	var k: float = float(A.DOMINIO_LIGA.get(ref, 0.0))
	if k <= 0.0 or club == "":
		return 0.0
	var clave := "grande|%s|%s" % [ref, club]
	if not _cache_promedios.has(clave):
		var e := _entradas_neutras(titulares(club))
		var sobre := (_fuerza_entradas(e, "ataque") - _promedio_liga("ataque", ref)
			+ _fuerza_entradas(e, "defensa") - _promedio_liga("defensa", ref)) / 2.0
		_cache_promedios[clave] = k * sobre * sobre if sobre > 0.0 else 0.0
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
## POTENCIAL A OJO: [mínimo, máximo] del rango de potencial que ve el
## mánager (ver datos/ajustes.gd). El de verdad está dentro, en un lugar que
## cambia cada temporada; nunca baja de la media actual.
func rango_potencial(j: Dictionary) -> Array:
	var pot := int(j.potencial)
	var media := int(j.media)
	var edad := int(j.edad)
	var ancho := 2.0
	for fila in A.POT_ANCHO_POR_EDAD:
		if edad <= int(fila[0]):
			ancho = float(fila[1])
			break
	if str(j.get("club", "")) == nombre_club:
		var desde := maxi(int(j.get("llegada", 0)), int(carrera.actual().desde))
		ancho -= maxi(0, temporada - desde) * A.POT_POR_TEMPORADA_EN_CLUB
		ancho -= instalaciones.nivel(nombre_club) / 50.0 * A.POT_POR_INSTALACIONES
	else:
		ancho += A.POT_FUERA_DEL_CLUB
	var w := maxi(A.POT_ANCHO_MINIMO, roundi(ancho))
	if pot <= media and edad >= 27:
		return [media, media]
	var h := absi(hash("%s:%d" % [str(j.id), temporada]))
	var lugar := 0.15 + float(h % 1000) / 1000.0 * 0.7
	var bajo := pot - roundi(w * lugar)
	var alto := bajo + w
	if alto > 99:
		bajo -= alto - 99
		alto = 99
	bajo = clampi(bajo, media, pot)
	return [bajo, maxi(alto, pot)]


func texto_potencial(j: Dictionary) -> String:
	var r := rango_potencial(j)
	return str(r[0]) if r[0] == r[1] else "%d-%d" % r


func nota_esperada(media: float) -> float:
	return A.NOTA_BASE + (media - 78.0) * A.NOTA_POR_MEDIA


## Nota del partido (de 3 a 10, como las webs de estadísticas) de cada
## jugador que jugó. Parte de lo que se espera de él (media, forma, energía,
## puesto) y suma lo que pasó:
##   - goles (valen más si los mete un defensa o un medio) y asistencias,
##   - el resultado y la diferencia de gol (más pesa cuanto más jugó),
##   - atrás: valla invicta suma; cada gol recibido resta, sobre todo al
##     portero y los defensas; el portero suma si atajó más de lo esperado
##     (recibió menos goles que los goles esperados del rival),
##   - adelante: los goles del equipo suman un poco a los atacantes,
##   - en tu partido jugado: pases, regates y tiros de las jugadas clave.
## Los suplentes que entran también tienen nota (para la pantalla), pero la
## nota media de la temporada (que mueve la evolución) es la de los titulares.
## Devuelve la lista de notas del partido: {id, nombre, grupo, nota, goles,
## asistencias, suplente}, primero los titulares y después los que entraron.
func _poner_notas(nombre: String, jugaron: Array, gf: int, gc: int, jugadas: Array,
		xg_rival: float = -1.0, acciones: Dictionary = {}) -> Array:
	var lista := []
	var resultado := 0.0
	if gf > gc:
		resultado = A.NOTA_VICTORIA
	elif gf < gc:
		resultado = -A.NOTA_VICTORIA
	resultado += clampf((gf - gc) * A.NOTA_POR_DIFERENCIA, -0.3, 0.3)
	for e in jugaron:
		var j: Dictionary = e.j
		var f := _ficha(nombre, j)
		var grupo: String = e.grupo
		var minutos: float = clampf(float(e.get("min", 1.0)), 0.1, 1.0)
		var goles := 0
		var asis := 0
		for jugada in jugadas:
			if jugada.goleador == j.nombre:
				goles += 1
			if jugada.asistente == j.nombre:
				asis += 1
		# Lo esperado + el día del jugador (menos variación si jugó poco).
		var nota: float = nota_esperada(j.media) + randfn(0.0, A.NOTA_AZAR * sqrt(minutos)) \
			+ float(formas.get(j.id, 0.0)) * A.NOTA_POR_FORMA \
			- (e.pen + tacticas.penal_energia(e.energia)) * 0.04
		# Lo que hizo el equipo mientras estaba en la cancha.
		var equipo := resultado
		match grupo:
			"POR":
				equipo += A.NOTA_INVICTO_POR if gc == 0 else -A.NOTA_GOL_RECIBIDO_POR * gc
				if xg_rival >= 0.0:
					equipo += clampf((xg_rival - gc) * A.NOTA_ATAJADAS, -0.8, 1.2)
			"DEF":
				equipo += A.NOTA_INVICTO_DEF if gc == 0 else -A.NOTA_GOL_RECIBIDO_DEF * gc
			"MED":
				equipo += -A.NOTA_GOL_RECIBIDO_MED * gc + A.NOTA_GOL_EQUIPO * 0.5 * (gf - goles)
			_:
				equipo += A.NOTA_GOL_EQUIPO * (gf - goles)
		nota += equipo * minutos
		nota += goles * float(A.NOTA_GOL.get(grupo, 1.0)) + asis * A.NOTA_ASISTENCIA
		nota += float(acciones.get(str(j.id), 0.0))
		nota = snappedf(clampf(nota, 3.0, 10.0), 0.1)
		var ultimas: Array = f.get("ultimas", [])
		ultimas.append(nota)
		f["ultimas"] = ultimas.slice(maxi(0, ultimas.size() - 5))
		if e.get("suplente", false):
			f.ent += 1
		else:
			f.pj += 1
			f.nota_total += nota
		lista.append({"id": str(j.id), "nombre": str(j.nombre), "grupo": grupo, "nota": nota,
			"goles": goles, "asistencias": asis, "suplente": bool(e.get("suplente", false))})
	return lista


## La figura del partido: la nota más alta de los dos equipos (a igualdad,
## el que hizo más goles y asistencias).
func _elegir_figura(notas_a: Array, notas_b: Array) -> void:
	var figura := {}
	for n in notas_a + notas_b:
		if figura.is_empty() or n.nota > figura.nota \
				or (n.nota == figura.nota and n.goles + n.asistencias > figura.goles + figura.asistencias):
			figura = n
	for n in notas_a + notas_b:
		n.figura = n == figura


## Las estadísticas siguen al jugador (por su id) aunque cambie de club.
func _clave_ficha(club: String, j: Dictionary) -> String:
	return str(j.id) if str(j.get("id", "")) != "" else "%s|%s" % [club, j.nombre]


## Dónde se anotan goles, asistencias y notas del partido que se juega
## (las estadísticas de liga o las de una copa).
var _stats: Dictionary = {}


func _ficha(club: String, j: Dictionary) -> Dictionary:
	var clave := _clave_ficha(club, j)
	var destino: Dictionary = _stats if _stats != null else estadisticas
	if not destino.has(clave):
		destino[clave] = {"club": club, "nombre": j.nombre, "pos": j.pos,
			"goles": 0, "asistencias": 0, "pj": 0, "ent": 0, "nota_total": 0.0}
	destino[clave].club = club
	return destino[clave]


## Goles, asistencias y nota media de un jugador en esta temporada.
func estadistica_jugador(j: Dictionary, club: String = "") -> Dictionary:
	var f: Dictionary = estadisticas.get(_clave_ficha(club if club != "" else nombre_club, j), {})
	var pj := int(f.get("pj", 0))
	return {"goles": int(f.get("goles", 0)), "asistencias": int(f.get("asistencias", 0)), "pj": pj,
		"ent": int(f.get("ent", 0)), "ultimas": f.get("ultimas", []),
		"nota": (float(f.get("nota_total", 0.0)) / pj) if pj > 0 else 0.0}


## Partidos, goles y asistencias de un jugador en las copas de esta temporada.
func estadistica_copas(j: Dictionary) -> Dictionary:
	var r := {"pj": 0, "ent": 0, "goles": 0, "asistencias": 0}
	for comp in temp.est_copas:
		var f: Dictionary = temp.est_copas[comp].get(str(j.id), {})
		for k in r:
			r[k] += int(f.get(k, 0))
	return r


## Ranking de una estadística ("goles" o "asistencias"),
## de un club o de toda una liga si club es "" (tu liga si id_liga es "").
## Con id_liga = "fa_cup", "copa_liga" o "champions": el de esa copa.
func ranking(campo: String, club: String = "", cuantos: int = 5, id_liga: String = "") -> Array:
	var lista := []
	for f in _fichas_de(id_liga, club):
		if f.get(campo, 0) > 0:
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
func mejores_jugadores(cuantos: int = 3, club: String = "tuyo", id_liga: String = "") -> Array:
	if club == "tuyo":
		club = nombre_club
	var j_liga := jornada
	if id_liga != "" and temp.ligas.has(id_liga):
		j_liga = int(temp.ligas[id_liga].jornada)
	var minimo := maxi(1, floori((j_liga - 1) / 3.0))
	var lista := []
	for f in _fichas_de(id_liga, club):
		if f.pj >= minimo:
			var copia: Dictionary = f.duplicate()
			copia["nota"] = f.nota_total / f.pj
			lista.append(copia)
	lista.sort_custom(func(a, b): return a.nota > b.nota)
	return lista.slice(0, cuantos)


## Fichas de estadísticas de una liga (o copa) y, si se pide, de un club.
func _fichas_de(id_liga: String, club: String) -> Array:
	if id_liga in ["fa_cup", "copa_liga", "champions"]:
		return temp.est_copas.get(id_liga, {}).values().filter(func(f): return club == "" or f.club == club)
	if club != "":
		return estadisticas.values().filter(func(f): return f.club == club)
	var de_la_liga := {}
	for c in clubes_de(id_liga if id_liga != "" else liga_id):
		de_la_liga[c] = true
	return estadisticas.values().filter(func(f): return de_la_liga.has(f.club))


# ------------------------------------------------------------------- Tabla

## Todos los clubes de tu liga (si creaste tu club, también el tuyo).
func clubes_de_la_liga() -> Array:
	return clubes_de(liga_id)


func fila_vacia() -> Dictionary:
	return {"pj": 0, "g": 0, "e": 0, "p": 0, "gf": 0, "gc": 0, "pts": 0}


func _reiniciar_tabla() -> void:
	tabla = {}
	for nombre in clubes_de_la_liga():
		tabla[nombre] = fila_vacia()


## Más puntos, luego diferencia de gol, luego goles a favor.
static func orden_tabla(a: Dictionary, b: Dictionary) -> bool:
	if a.pts != b.pts:
		return a.pts > b.pts
	if a.gf - a.gc != b.gf - b.gc:
		return a.gf - a.gc > b.gf - b.gc
	return a.gf > b.gf


## Tabla ordenada de una liga (la tuya si id_liga es "").
func tabla_ordenada(id_liga: String = "") -> Array:
	var t: Dictionary = tabla
	if id_liga != "" and id_liga != liga_id:
		t = temp.ligas.get(id_liga, {}).get("tabla", {})
	elif tabla.is_empty():
		_reiniciar_tabla()
	var filas := []
	for nombre in t:
		var fila: Dictionary = t[nombre].duplicate()
		fila["nombre"] = nombre
		filas.append(fila)
	filas.sort_custom(orden_tabla)
	return filas


func posicion_actual() -> int:
	var filas := tabla_ordenada()
	for i in filas.size():
		if filas[i].nombre == nombre_club:
			return i + 1
	return filas.size()


func _anotar_partido(local: String, visita: String, gl: int, gv: int, t = null) -> void:
	if t == null:
		t = tabla
	for datos in [[local, gl, gv], [visita, gv, gl]]:
		if not t.has(datos[0]):
			continue
		var f: Dictionary = t[datos[0]]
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
	for j in jugadores.values():
		if j.club != "":
			formas[j.id] = snappedf(randfn(0.0, A.FORMA_TEMPORADA), 0.01)


## Redondeo al azar: 2,3 queda en 3 el 30% de las veces y en 2 el 70%.
## Así los cambios pequeños se acumulan bien con los años.
func _redondear(x: float) -> int:
	var base := floorf(x)
	return int(base) + (1 if randf() < x - base else 0)


## Media de los titulares de la liga (para saber qué tan fuerte es).
func media_de_la_liga(id_liga: String = "") -> float:
	var total := 0.0
	var n := 0
	for club in clubes_de(id_liga if id_liga != "" else liga_id):
		if not titulares(club).is_empty():
			total += media_once(club)
			n += 1
	return total / n if n > 0 else 60.0


## Rendimiento de cada jugador en "desviaciones" (0 = lo normal para su media,
## +2 = temporada enorme, -2 = muy mala). Se le quita la parte que viene del
## equipo (ganar suma nota a todos), para medir lo que hizo él.
func _rendimientos(clubes: Array) -> Dictionary:
	var residuos := {}
	var por_grupo := {}
	for club in clubes:
		for j in plantilla_de(club):
			var e := estadistica_jugador(j, club)
			if e.pj == 0:
				continue
			var r: float = e.nota - nota_esperada(j.media)
			var clave := "%s|%s" % [club, "DEF" if j.pos == "POR" else j.pos]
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


## Hace evolucionar a todos los jugadores del mundo. Los de las ligas que se
## juegan (Premier, Championship, League One) según lo que hicieron en los
## partidos (liga y copas); el resto (afuera, libres) según lo que se estima
## que jugaron. Devuelve los cambios de los jugadores de tu liga.
func _evolucionar_liga() -> Array:
	var cambios := []
	var hechos := {}
	for id in temp.ligas_jugadas():
		var clubes: Array = clubes_de(id)
		var nivel := int(liga(id).get("nivel", 1))
		var datos_nivel: Dictionary = A.NIVELES_LIGA.get(nivel, {"factor": 0.15, "media": 50.0})
		var factor: float = datos_nivel.factor
		var techo := minf(media_de_la_liga(id), datos_nivel.media) + A.MARGEN_TECHO
		var rendimientos := _rendimientos(clubes)
		var de_la_liga := 0
		var t: Dictionary = temp.ligas.get(id, {}).get("tabla", {})
		for f in t.values():
			de_la_liga = maxi(de_la_liga, int(f.pj))
		for club in clubes:
			var partidos := maxi(1, maxi(de_la_liga, int(temp.partidos_club.get(club, 0))))
			for j in plantilla_de(club):
				var e := estadistica_jugador(j, club)
				var ec := estadistica_copas(j)
				var antes := {"media": j.media, "potencial": j.potencial}
				# Entrar desde el banco cuenta como una parte de un partido.
				var jugados: float = e.pj + ec.pj + (e.ent + ec.ent) * tacticas.T.MINUTOS_SUPLENTE
				_evolucionar_jugador(j, jugados / partidos, rendimientos.get(j.id, 0.0), factor, techo,
					instalaciones.nivel_efectivo(club))
				hechos[j.id] = true
				if id == liga_id:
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
	# La Premier marca el nivel de todo el mundo.
	_normalizar_nivel("premier", float(A.NIVELES_LIGA[1].media))
	_limpiar_caches()
	return cambios


## Las medias son relativas (como en los juegos de cada año): si la liga
## quedó por encima de su media normal, todos los jugadores del mundo bajan
## una parte de ese exceso. Así, después de muchas temporadas, un 90 sigue
## siendo un crack y no hay 95 en todos los equipos.
func _normalizar_nivel(id_liga: String, media_normal: float) -> void:
	_limpiar_caches()
	var exceso := media_de_la_liga(id_liga) - media_normal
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

## El objetivo de la directiva depende de la fama de tu club en su liga:
## los grandes deben pelear arriba, los chicos salvarse.
## Devuelve {puesto (hay que terminar en ese puesto o mejor), texto}.
func objetivo(club: String = "") -> Dictionary:
	if club == "":
		club = nombre_club
	var id_liga := liga_de_club(club)
	if id_liga == "":
		id_liga = liga_id
	var clubes := clubes_de(id_liga)
	var total := clubes.size()
	var por_fama := clubes.duplicate()
	por_fama.sort_custom(func(a, b): return mercado.info_club(a).rep > mercado.info_club(b).rep)
	var esperado := por_fama.find(club) + 1
	var nombre_liga: String = liga(id_liga).nombre
	if id_liga == "premier":
		var cl: int = temp.cupos_premier()
		if esperado <= 6:
			return {"puesto": cl, "texto": "Termina entre los %d primeros para jugar la Liga de Campeones." % cl}
		if esperado <= 12:
			return {"puesto": 10, "texto": "Termina en la mitad de arriba de la tabla (10º o mejor)."}
		return {"puesto": total - 3, "texto": "Sálvate del descenso: los 3 últimos bajan a la Championchip."}
	if id_liga in ["championship", "league_one"]:
		var arriba: String = liga(Temporada.LIGAS_INGLESAS[Temporada.LIGAS_INGLESAS.find(id_liga) - 1]).nombre
		if esperado <= 6:
			return {"puesto": 2, "ascenso": true, "texto": "Sube a la %s: los 2 primeros suben directo y del 3º al 6º juegan el play-off." % arriba}
		if esperado <= 14:
			return {"puesto": 6, "texto": "Entra a los play-offs de ascenso (6º o mejor)."}
		var bajan := 4 if id_liga == "league_one" else 3
		return {"puesto": total - bajan, "texto": "Sálvate del descenso: los %d últimos bajan." % bajan}
	return {"puesto": 3, "texto": "Termina entre los 3 primeros de la %s." % nombre_liga}


## Pasas a dirigir otro club (te despidieron o aceptaste una oferta). Tu
## presupuesto queda en el club viejo y recibes el del nuevo.
func cambiar_de_club(nuevo: String) -> void:
	var viejo := nombre_club
	var nueva_liga := liga_de_club(nuevo)
	mercado.presupuestos[viejo] = dinero
	dinero = int(mercado.presupuestos.get(nuevo, 0))
	mercado.presupuestos.erase(nuevo)
	nombre_club = nuevo
	liga_id = nueva_liga
	division = int(liga(nueva_liga).get("nivel", division))
	mercado.ofertas = []
	mercado.negociaciones = {}
	mercado.acuerdos = {}
	tacticas.tactica = Tacticas.tactica_vacia()
	tacticas.olvidar(viejo)
	tacticas.olvidar(nuevo)
	instalaciones.acumulado = 0.0
	instalaciones.jornadas = 0
	resultados = []
	_liga_de_club_cache = {}
	_indice_sucio = true
	mercado.limpiar_cache()
	_limpiar_caches()
	carrera.llegar_a(nuevo)
	estadio.llegar_a(nuevo)
	_enlazar_liga()
	if not temporada_terminada():
		retos.empezar_temporada()
	_preparar_proximo_partido()
	guardar_partida()


func puestos_objetivo() -> int:
	return int(objetivo().puesto)


func texto_objetivo() -> String:
	return str(objetivo().texto)


## Arma el resumen de la temporada, paga el premio final, hace los ascensos
## y descensos y suma títulos.
func _cerrar_temporada() -> void:
	var obj := objetivo()
	var filas := tabla_ordenada()
	var pos := posicion_actual()
	var total := filas.size()
	var fila: Dictionary = tabla.get(nombre_club, fila_vacia())
	var titulos := []
	_sumar_titulos_partida()
	if pos == 1:
		titulos.append(str(liga_actual().nombre))
		palmares.append({"temporada": temporada, "titulo": str(liga_actual().nombre)})
	var copas := []
	var estado: Dictionary = temp.estado_copas()
	for comp in Temporada.COPAS:
		var c: Dictionary = temp.copas.get(comp, {})
		if c.is_empty():
			continue
		if c.campeon == nombre_club:
			titulos.append(temp.nombre_comp(comp))
			palmares.append({"temporada": temporada, "titulo": temp.nombre_comp(comp)})
		if estado.has(comp):
			copas.append("%s: %s" % [temp.nombre_comp(comp), estado[comp]])
			if c.campeon != "" and c.campeon != nombre_club:
				copas.append("   Campeón: %s" % c.campeon)
		elif c.campeon != "":
			copas.append("%s: campeón %s" % [temp.nombre_comp(comp), c.campeon])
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
		"copas": copas,
		"objetivo": str(obj.texto),
		"objetivo_cumplido": pos <= int(obj.puesto),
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
	# directiva da el presupuesto para la próxima temporada (cada liga, el suyo).
	var dinero_antes := dinero
	var liga_antes := liga_id
	var mov: Array = temp.calcular_movimientos()
	# La directiva juzga la temporada (su bono va en el presupuesto).
	var sube := false
	var baja := false
	for x in mov:
		if x.club == nombre_club:
			sube = str(x.como).begins_with("asciende")
			baja = not sube
	if pos == 1:
		carrera._noticia("¡%s, CAMPEÓN DE LA %s!" % [nombre_club.to_upper(), str(liga_actual().nombre).to_upper()], "oro")
	resumen_final["directiva"] = carrera.evaluar_temporada(pos, obj, sube, baja)
	estadio.fin_de_temporada(titulos.size(), sube, baja)
	resumen_final["retos"] = retos.resumen()
	temp.cerrar_copas()
	var cierre: Dictionary = mercado.fin_de_temporada(temp.tablas_finales())
	resumen_final["presupuesto"] = cierre.presupuesto
	resumen_final["premio_final"] = dinero - dinero_antes
	# Ascensos y descensos (con el presupuesto ya pagado en la liga que se jugó).
	temp.aplicar_movimientos(mov)
	carrera.despues_de_movimientos()
	resumen_final["movimientos"] = mov.filter(func(x): return not str(x.hacia).begins_with("ext_") or x.desde == "league_one")
	if liga_id != liga_antes:
		var subio := int(liga(liga_id).get("nivel", 9)) < int(liga(liga_antes).get("nivel", 9))
		resumen_final["cambio_liga"] = ("¡ASCENDISTE A LA %s!" if subio else "Descendiste a la %s.") % str(liga(liga_id).nombre).to_upper()
		resumen_final["ascenso"] = subio
		if subio:
			resumen_final["objetivo_cumplido"] = true
		if subio and liga(liga_antes).get("id", "") != "":
			palmares.append({"temporada": temporada, "titulo": "Ascenso a la %s" % liga(liga_id).nombre})
	elif obj.get("ascenso", false):
		resumen_final["objetivo_cumplido"] = false
	if temp.clasificados_cl.has(nombre_club):
		resumen_final["champions"] = "¡Jugarás la Liga de Campeones la próxima temporada!"
	# Con el presupuesto nuevo, los clubes de la IA mejoran sus instalaciones.
	instalaciones.inversion_ia()
	resumen_final["canteranos"] = ultimos_canteranos.filter(func(c): return c.club == nombre_club)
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


## Suma los campeones de esta temporada (ligas y copas) a la vitrina de cada club.
func _sumar_titulos_partida() -> void:
	var ganadores := {}
	for id in PalmaresHistorico.COMPETICIONES:
		if Temporada.COPAS.has(id):
			ganadores[id] = str(temp.copas.get(id, {}).get("campeon", ""))
		else:
			var filas := tabla_ordenada(id)
			ganadores[id] = str(filas[0].nombre) if not filas.is_empty() and int(filas[0].get("pj", 0)) > 0 else ""
	for comp in ganadores:
		var club: String = ganadores[comp]
		if club == "":
			continue
		if not titulos_partida.has(club):
			titulos_partida[club] = {}
		titulos_partida[club][comp] = int(titulos_partida[club].get(comp, 0)) + 1
		if not anios_partida.has(club):
			anios_partida[club] = {}
		if not anios_partida[club].has(comp):
			anios_partida[club][comp] = []
		anios_partida[club][comp].append(anio_fin_temporada())


## Año en que termina la temporada (la 1.ª, 2026-27, termina en 2027).
func anio_fin_temporada(t: int = -1) -> int:
	return anio_inicial() + (temporada if t < 0 else t)


func nombre_trofeo(comp: String) -> String:
	return temp.nombre_comp(comp)


## Vitrina de un club: [[nombre, cantidad, comp], ...] (históricos + esta partida).
func trofeos_club(club: String) -> Array:
	var lista := []
	for comp in PalmaresHistorico.COMPETICIONES:
		var anios: Array = PalmaresHistorico.anios(club, comp).duplicate()
		anios.append_array(anios_partida.get(club, {}).get(comp, []))
		var n: int = PalmaresHistorico.anios(club, comp).size() + int(titulos_partida.get(club, {}).get(comp, 0))
		lista.append([nombre_trofeo(comp), n, comp, _etiquetas_temporadas(anios, n)])
	return lista


## Vitrina del mánager: lo ganado en esta carrera (los ascensos no cuentan).
func trofeos_manager() -> Array:
	var anios := {}
	for p in palmares:
		var t := str(p.get("titulo", ""))
		if t != "" and not t.begins_with("Ascenso"):
			if not anios.has(t):
				anios[t] = []
			anios[t].append(anio_fin_temporada(int(p.get("temporada", temporada))))
	var lista := []
	for comp in PalmaresHistorico.COMPETICIONES:
		var n := nombre_trofeo(comp)
		var a: Array = anios.get(n, [])
		lista.append([n, a.size(), comp, _etiquetas_temporadas(a, a.size())])
		anios.erase(n)
	for t in anios:
		lista.append([t, anios[t].size(), "", _etiquetas_temporadas(anios[t], anios[t].size())])
	return lista


## ["2019-20", ...] ordenadas; si faltan años (partidas viejas) dice "Esta partida".
func _etiquetas_temporadas(anios: Array, total: int) -> Array:
	var orden := anios.map(func(a): return int(a))
	orden.sort()
	var r: Array = orden.map(func(a): return PalmaresHistorico.temporada(a))
	while r.size() < total:
		r.append("Esta partida")
	return r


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
		"estadisticas": estadisticas,
		"resultados": resultados,
		"resumen_final": resumen_final,
		"palmares": palmares,
		"titulos_partida": titulos_partida,
		"anios_partida": anios_partida,
		"formas": formas,
		"version": 3,
		"temp": temp.guardar(),
		"miembros": miembros,
		"niveles_ext": niveles_ext,
		"mundo": jugadores,
		"siguiente_id": siguiente_id,
		"mercado": mercado.guardar(),
		"tactica": tacticas.guardar(),
		"instalaciones": instalaciones.guardar(),
		"carrera": carrera.guardar(),
		"retos": retos.guardar(),
		"club": estadio.guardar(),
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
			"gf": int(r.gf), "gc": int(r.gc), "comp": str(r.get("comp", liga_id)), "dia": int(r.get("dia", 0))})
	resumen_final = datos.get("resumen_final", {}) if typeof(datos.get("resumen_final")) == TYPE_DICTIONARY else {}
	palmares = datos.get("palmares", []) if typeof(datos.get("palmares")) == TYPE_ARRAY else []
	titulos_partida = {}
	var tp = datos.get("titulos_partida", {})
	if typeof(tp) == TYPE_DICTIONARY:
		for club in tp:
			titulos_partida[str(club)] = {}
			for comp in tp[club]:
				titulos_partida[str(club)][str(comp)] = int(tp[club][comp])
	anios_partida = {}
	var ap = datos.get("anios_partida", {})
	if typeof(ap) == TYPE_DICTIONARY:
		for club in ap:
			anios_partida[str(club)] = {}
			for comp in ap[club]:
				anios_partida[str(club)][str(comp)] = Array(ap[club][comp]).map(func(x): return int(x))
	miembros = {}
	var mi = datos.get("miembros", {})
	if typeof(mi) == TYPE_DICTIONARY:
		for id in mi:
			miembros[str(id)] = mi[id].map(func(x): return str(x))
	_iniciar_miembros()
	niveles_ext = {}
	for k in datos.get("niveles_ext", {}):
		niveles_ext[str(k)] = float(datos.niveles_ext[k])
	_datos_clubes = {}
	_cargar_mundo(datos)
	tacticas.cargar(datos.get("tactica", {}))
	instalaciones.cargar(datos.get("instalaciones", {}))
	formas = {}
	var fo = datos.get("formas", {})
	if typeof(fo) == TYPE_DICTIONARY:
		for id in fo:
			formas[id] = float(fo[id])
	_limpiar_caches()
	temp = Temporada.new(self)
	if int(datos.get("version", 1)) >= 3 and typeof(datos.get("temp")) == TYPE_DICTIONARY:
		temp.cargar(datos.temp)
		_enlazar_liga()
	else:
		_migrar_temporada(datos)
	carrera = Carrera.new(self)
	carrera.cargar(datos.get("carrera", {}))
	retos = Retos.new(self)
	retos.cargar(datos.get("retos", {}))
	estadio = Club.new(self)
	estadio.cargar(datos.get("club", {}))
	_preparar_proximo_partido()
	return true


## Partidas de antes de las copas (versión 2 o menos): se agregan la
## Championship y la League One de verdad, la League Two y los amateurs, y
## se arma la temporada con fechas. Si estabas a mitad de temporada, tu liga
## sigue igual y el resto (otras ligas, copas) se juega hasta el mismo día.
func _migrar_temporada(datos: Dictionary) -> void:
	var t = datos.get("tabla", {})
	var cal = datos.get("calendario", [])
	var j_vieja := int(datos.get("jornada", 1))
	temp.empezar()
	var l: Dictionary = temp.ligas.get(liga_id, {})
	var sirve: bool = typeof(t) == TYPE_DICTIONARY and t.has(nombre_club) and typeof(cal) == TYPE_ARRAY \
		and cal.size() == l.get("calendario", []).size()
	if not sirve:
		_enlazar_liga()
		guardar_partida()
		return
	l.calendario = cal
	for nombre in t:
		var f := fila_vacia()
		for k in f:
			f[k] = int(t[nombre].get(k, 0))
		l.tabla[nombre] = f
	l.jornada = j_vieja
	_enlazar_liga()
	if j_vieja > cal.size():
		# La temporada ya había terminado: queda cerrada como estaba.
		temp.indice = temp.agenda.size()
		return
	# Se juegan las otras competiciones hasta el día de tu próxima jornada.
	var hasta: int = int(l.fechas[j_vieja - 1])
	while temp.indice < temp.agenda.size() and int(temp.agenda[temp.indice].dia) < hasta:
		var fecha: Dictionary = temp.agenda[temp.indice]
		fecha.eventos = fecha.eventos.filter(func(ev): return not (ev[0] == "liga" and ev[1] == liga_id))
		temp.jugar_fecha()
	temp.avisos = []
	tacticas.avisos = []
	guardar_partida()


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
	if int(datos.get("version", 1)) < 3:
		_migrar_mundo()
	_dar_nacionalidades()


## Nombres viejos de los clubes inventados de la Championship de relleno.
const NOMBRES_VIEJOS := {"West Brom": "West Bromich Albion"}


## Partidas de la versión 2: la Championship y la League One eran clubes de
## relleno con 10 jugadores inventados. Se reemplazan por los de verdad
## (los jugadores que fichaste de esos clubes se quedan donde están).
func _migrar_mundo() -> void:
	for j in jugadores.values().duplicate():
		if not (j.liga in ["championship", "league_one"]):
			continue
		var club: String = NOMBRES_VIEJOS.get(j.club, j.club)
		if str(j.id).begins_with("GEN"):
			jugadores.erase(j.id)
			continue
		var nueva := liga_de_club(club)
		if nueva == "":
			j.club = ""
			j.liga = ""
		else:
			j.club = club
			j.liga = nueva
	for j in jugadores.values():
		if NOMBRES_VIEJOS.has(str(j.get("cedido_de", ""))):
			j.cedido_de = NOMBRES_VIEJOS[j.cedido_de]
		if str(j.get("cedido_de", "")) != "":
			j.cedido_liga = liga_de_club(j.cedido_de)
	var nuevos := []
	for l in Ligas.LIGAS:
		if not (l.id in ["championship", "league_one"]):
			continue
		for j in _leer_jugadores(l):
			if not jugadores.has(j.id):
				jugadores[j.id] = j
				nuevos.append(j)
	_indice_sucio = true
	_limpiar_caches()
	mercado.nueva_carrera_clubes()
	mercado.completar_exteriores()
	_indice_sucio = true
	for j in nuevos:
		mercado.dar_contrato_inicial(j)
	mercado.fijar_limites(true)
	_indice_sucio = true
	_limpiar_caches()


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
