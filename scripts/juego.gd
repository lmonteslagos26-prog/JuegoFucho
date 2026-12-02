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
	# Carrera nueva: los jugadores vuelven a ser los del archivo de la liga.
	cambios_jugadores = {}
	jugadores_nuevos = []
	retirados = {}
	_plantillas = {}
	_limpiar_caches()
	_empezar_temporada()


## Deja todo listo para una temporada nueva: tabla, calendario y estadísticas.
func _empezar_temporada() -> void:
	jornada = 1
	puntos = 0
	resultados = []
	estadisticas = {}
	resumen_final = {}
	_reiniciar_tabla()
	_sortear_formas()
	calendario = _crear_calendario(clubes_de_la_liga())
	_preparar_proximo_partido()
	guardar_partida()


## Después de ver el resumen: empieza la temporada siguiente.
## (Ascensos y descensos llegarán cuando estén las otras ligas.)
func siguiente_temporada() -> void:
	temporada += 1
	_empezar_temporada()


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


# ---------------------------------------------------------------- Plantillas

## Jugadores ya leídos: id_liga -> {nombre del club -> [jugadores]}
var _plantillas: Dictionary = {}

const NOMBRES_ATRIBUTOS := ["RIT", "TIR", "PAS", "REG", "DEF", "FIS"]
const NOMBRES_ATRIBUTOS_POR := ["EST", "MAN", "SAQ", "REF", "VEL", "COL"]


## Todos los jugadores de un club (22 en la Premier). Cada jugador es:
## {id, nombre, pos, puesto, edad, media, potencial, atributos: [6 números]}
func plantilla(id_liga: String, nombre: String) -> Array:
	if not _plantillas.has(id_liga):
		_plantillas[id_liga] = _leer_plantillas(liga(id_liga))
	return _plantillas[id_liga].get(nombre, [])


func plantilla_de(nombre: String) -> Array:
	return plantilla(liga_id, nombre)


func _leer_plantillas(datos_liga: Dictionary) -> Dictionary:
	var por_club := {}
	var ruta := str(datos_liga.get("archivo", ""))
	if ruta != "":
		var archivo := FileAccess.open(ruta, FileAccess.READ)
		if archivo == null:
			push_error("No se pudo leer " + ruta)
			return por_club
		var cabecera := archivo.get_csv_line()
		while not archivo.eof_reached():
			var fila := archivo.get_csv_line()
			if fila.size() < cabecera.size():
				continue
			var j := {}
			for i in cabecera.size():
				j[cabecera[i]] = fila[i]
			var club := str(j.club)
			if retirados.has(str(j.id)):
				continue
			if not por_club.has(club):
				por_club[club] = []
			var jugador := {
				"id": str(j.id), "nombre": str(j.nombre), "pos": str(j.posicion),
				"puesto": str(j.puesto), "edad": int(j.edad), "media": int(j.media),
				"potencial": int(j.potencial),
				"atributos": [int(j.ritmo), int(j.tiro), int(j.pase), int(j.regate),
					int(j.defensa), int(j.fisico)]}
			# Si el jugador ya evolucionó en esta carrera, se usan sus datos nuevos.
			var cambio: Dictionary = cambios_jugadores.get(jugador.id, {})
			if not cambio.is_empty():
				jugador.edad = int(cambio.edad)
				jugador.media = int(cambio.media)
				jugador.potencial = int(cambio.potencial)
				jugador.atributos = cambio.atributos.map(func(x): return int(x))
			por_club[club].append(jugador)
		# Juveniles que subieron de la cantera en esta carrera
		for n in jugadores_nuevos:
			if n.liga != datos_liga.id or retirados.has(n.id):
				continue
			var jugador: Dictionary = n.duplicate(true)
			jugador.erase("liga")
			jugador.erase("club")
			var cambio: Dictionary = cambios_jugadores.get(jugador.id, {})
			if not cambio.is_empty():
				jugador.edad = int(cambio.edad)
				jugador.media = int(cambio.media)
				jugador.potencial = int(cambio.potencial)
				jugador.atributos = cambio.atributos.map(func(x): return int(x))
			if not por_club.has(n.club):
				por_club[n.club] = []
			por_club[n.club].append(jugador)
	else:
		# Ligas sin archivo: jugadores escritos en ligas.gd como [nombre, pos, media]
		for club in datos_liga.clubes:
			var lista := []
			for j in club.get("jugadores", []):
				lista.append({"id": "", "nombre": j[0], "pos": j[1], "puesto": j[1],
					"edad": 25, "media": j[2], "potencial": j[2], "atributos": []})
			por_club[club.nombre] = lista
	return por_club


const FORMACION := {"POR": 1, "DEF": 4, "MED": 3, "DEL": 3}


## El mejor 11 de un club (formación 4-3-3, por media). Es el que juega.
func titulares(nombre: String, id_liga: String = "") -> Array:
	var todos := plantilla(id_liga if id_liga != "" else liga_id, nombre).duplicate()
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
	var once := titulares(nombre, id_liga)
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


func premio_victoria() -> int:
	return int(liga_actual().get("premio_victoria", 5000))


# ------------------------------------------------------------------ Partidos

## Juega la jornada: tu partido y el de todos los demás clubes.
## El resultado es simulado (en la Fase 3 del roadmap será un partido jugable).
func jugar_partido_rapido() -> Dictionary:
	var resultado := {"rival": proximo_rival, "local": juegas_de_local,
		"goles_tuyos": 0, "goles_rival": 0, "premio": 0, "goleadores": [],
		"descanso": proximo_rival == "", "fin_temporada": false}
	if temporada_terminada():
		resultado.fin_temporada = true
		return resultado
	for p in calendario[jornada - 1]:
		if p[0] == "" or p[1] == "":
			continue
		var r := _jugar(p[0], p[1])
		if p[0] == nombre_club or p[1] == nombre_club:
			var soy_local: bool = p[0] == nombre_club
			resultado.goles_tuyos = r.gl if soy_local else r.gv
			resultado.goles_rival = r.gv if soy_local else r.gl
			resultado.goleadores = r.goleadores_local if soy_local else r.goleadores_visita
			resultados.append({"jornada": jornada, "rival": proximo_rival, "local": soy_local,
				"gf": resultado.goles_tuyos, "gc": resultado.goles_rival})
	if not resultado.descanso:
		var premio := 0
		if resultado.goles_tuyos > resultado.goles_rival:
			premio = premio_victoria()
		elif resultado.goles_tuyos == resultado.goles_rival:
			premio = premio_victoria() * 2 / 5
		else:
			premio = premio_victoria() / 10
		dinero += premio
		resultado.premio = premio
	puntos = int(tabla.get(nombre_club, {}).get("pts", 0))
	jornada += 1
	if temporada_terminada():
		_cerrar_temporada()
		resultado.fin_temporada = true
	_preparar_proximo_partido()
	guardar_partida()
	return resultado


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
func _jugar(local: String, visita: String) -> Dictionary:
	var once_local := once_del_partido(local)
	var once_visita := once_del_partido(visita)
	# Una parte de los goles es "compartida" (partidos abiertos o cerrados):
	# así hay tantos empates como en la vida real.
	var comunes := _poisson(A.GOLES_COMPARTIDOS)
	var gl := comunes + _poisson(maxf(0.05, _goles_esperados(once_local, once_visita, true) - A.GOLES_COMPARTIDOS))
	var gv := comunes + _poisson(maxf(0.05, _goles_esperados(once_visita, once_local, false) - A.GOLES_COMPARTIDOS))
	_anotar_partido(local, visita, gl, gv)
	var jugadas_local := _repartir_goles(local, once_local, gl)
	var jugadas_visita := _repartir_goles(visita, once_visita, gv)
	_poner_notas(local, once_local, gl, gv, jugadas_local)
	_poner_notas(visita, once_visita, gv, gl, jugadas_visita)
	return {"gl": gl, "gv": gv,
		"goleadores_local": jugadas_local.map(func(x): return x.goleador),
		"goleadores_visita": jugadas_visita.map(func(x): return x.goleador)}


## El 11 de un partido: los titulares, pero a veces alguno descansa y entra
## el mejor suplente de su posición (así los suplentes suman minutos).
func once_del_partido(nombre: String) -> Array:
	var once := titulares(nombre)
	if once.is_empty():
		return once
	var en_cancha := {}
	for j in once:
		en_cancha[j.id + j.nombre] = true
	var suplentes := plantilla_de(nombre).filter(func(j): return not en_cancha.has(j.id + j.nombre))
	suplentes.sort_custom(func(a, b): return a.media > b.media)
	for i in once.size():
		var prob := A.PROB_ROTACION * (0.4 if once[i].pos == "POR" else 1.0)
		if randf() >= prob:
			continue
		for k in suplentes.size():
			if suplentes[k].pos == once[i].pos:
				once[i] = suplentes[k]
				suplentes.remove_at(k)
				break
	return once


## Goles que se esperan de "club" contra "rival" (sin jugar el partido).
func goles_esperados(club: String, rival: String, local: bool) -> float:
	return _goles_esperados(titulares(club), titulares(rival), local)


func _goles_esperados(once: Array, once_rival: Array, local: bool) -> float:
	var base := A.GOLES_BASE_LOCAL if local else A.GOLES_BASE_VISITA
	var diferencia := (_fuerza_once(once, "ataque") - _promedio_liga("ataque")) \
		- (_fuerza_once(once_rival, "defensa") - _promedio_liga("defensa"))
	var dia := exp(randfn(0.0, A.VARIACION_DIA))
	return base * exp(A.SENSIBILIDAD * diferencia) * dia


## Ataque o defensa de un 11 (en la escala de la media).
func _fuerza_once(once: Array, tarea: String) -> float:
	if once.is_empty():
		return 70.0
	var pesos: Dictionary = A.PESO_ATAQUE if tarea == "ataque" else A.PESO_DEFENSA
	var total := 0.0
	var suma_pesos := 0.0
	for j in once:
		var w: float = pesos.get(j.pos, 0.0)
		if w > 0.0:
			total += w * valor_jugador(j, tarea)
			suma_pesos += w
	return total / suma_pesos if suma_pesos > 0.0 else 70.0


## Ataque o defensa de un club con sus titulares, comparado con el promedio
## de la liga (positivo = mejor que el promedio).
func fuerza(nombre: String, tarea: String) -> float:
	return _fuerza_once(titulares(nombre), tarea) - _promedio_liga(tarea)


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
func valor_jugador(j: Dictionary, tarea: String) -> float:
	var forma: float = formas.get(j.id, 0.0)
	var pesos := _pesos_tarea(tarea, j.pos)
	if pesos.is_empty() or j.atributos.size() < 6:
		return j.media + forma
	var escala := _compuesto(j.atributos, pesos) + _ajuste_escala(tarea, j.pos)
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
			total += _fuerza_once(titulares(c), tarea)
		_cache_promedios[clave] = total / maxi(1, clubes.size())
	return _cache_promedios[clave]


func _limpiar_caches() -> void:
	_cache_promedios.clear()
	_cache_escala.clear()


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


## Decide quién marcó cada gol (según su tiro) y quién asistió (según su
## pase y regate).
func _repartir_goles(nombre: String, once: Array, goles: int) -> Array:
	if once.is_empty() or goles == 0:
		return []
	var pesos_gol := []
	var pesos_asis_base := []
	for j in once:
		pesos_gol.append(A.PESO_GOL.get(j.pos, 0.0) * _factor_calidad(valor_jugador(j, "gol")))
		pesos_asis_base.append(A.PESO_ASISTENCIA.get(j.pos, 0.0) * _factor_calidad(valor_jugador(j, "asistencia")))
	var jugadas := []
	for g in goles:
		var i := _sortear(pesos_gol)
		var goleador: Dictionary = once[i]
		_ficha(nombre, goleador).goles += 1
		var asistente := ""
		if randf() < A.PROB_ASISTENCIA:
			var pesos_asis := pesos_asis_base.duplicate()
			pesos_asis[i] = 0.0
			var a := _sortear(pesos_asis)
			if a >= 0:
				var jugador_asis: Dictionary = once[a]
				_ficha(nombre, jugador_asis).asistencias += 1
				asistente = jugador_asis.nombre
		jugadas.append({"goleador": goleador.nombre, "asistente": asistente})
	return jugadas


## Nota que se espera de un jugador según su media (en un partido normal).
func nota_esperada(media: float) -> float:
	return 6.0 + (media - 78.0) * 0.04


## Nota del partido (de 1 a 10) para cada jugador que jugó.
func _poner_notas(nombre: String, once: Array, gf: int, gc: int, jugadas: Array) -> void:
	for j in once:
		var nota: float = nota_esperada(j.media) + randfn(0.0, 0.45) \
			+ float(formas.get(j.id, 0.0)) * A.NOTA_POR_FORMA
		for jugada in jugadas:
			if jugada.goleador == j.nombre:
				nota += 1.0
			if jugada.asistente == j.nombre:
				nota += 0.6
		if gf > gc:
			nota += 0.4
		elif gf < gc:
			nota -= 0.4
		if gc == 0 and (j.pos == "POR" or j.pos == "DEF"):
			nota += 0.7
		elif j.pos == "POR" or j.pos == "DEF":
			nota -= 0.15 * gc
		var f := _ficha(nombre, j)
		f.pj += 1
		f.nota_total += clampf(nota, 3.0, 10.0)


func _ficha(club: String, j: Dictionary) -> Dictionary:
	var clave := "%s|%s" % [club, j.nombre]
	if not estadisticas.has(clave):
		estadisticas[clave] = {"club": club, "nombre": j.nombre, "pos": j.pos,
			"goles": 0, "asistencias": 0, "pj": 0, "nota_total": 0.0}
	return estadisticas[clave]


## Goles, asistencias y nota media de un jugador de tu club.
func estadistica_jugador(j: Dictionary, club: String = "") -> Dictionary:
	var f: Dictionary = estadisticas.get("%s|%s" % [club if club != "" else nombre_club, j.nombre], {})
	var pj := int(f.get("pj", 0))
	return {"goles": int(f.get("goles", 0)), "asistencias": int(f.get("asistencias", 0)), "pj": pj,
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

## Cambios de cada jugador respecto del archivo de la liga:
## id -> {edad, media, potencial, atributos}. Se guarda con la partida.
var cambios_jugadores: Dictionary = {}
## Juveniles que subieron de la cantera: {id, liga, club, nombre, pos, ...}
var jugadores_nuevos: Array = []
## Jugadores retirados (id -> temporada en que se retiró).
var retirados: Dictionary = {}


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


## Hace evolucionar a todos los jugadores de la liga. Devuelve los cambios
## de los jugadores (para el resumen de la temporada).
func _evolucionar_liga() -> Array:
	var nivel := int(liga_actual().get("nivel", 1))
	var factor: float = A.NIVELES_LIGA.get(nivel, {"factor": 0.15}).factor
	var techo := media_de_la_liga() + A.MARGEN_TECHO
	var rendimientos := _rendimientos()
	var partidos := 0
	if tabla.has(nombre_club):
		partidos = int(tabla[nombre_club].pj)
	for f in tabla.values():
		partidos = maxi(partidos, int(f.pj))
	partidos = maxi(1, partidos)
	var cambios := []
	for club in liga_actual().clubes:
		for j in plantilla_de(club.nombre):
			if j.id == "":
				continue
			var e := estadistica_jugador(j, club.nombre)
			var antes := {"media": j.media, "potencial": j.potencial}
			_evolucionar_jugador(j, float(e.pj) / partidos, rendimientos.get(j.id, 0.0), factor, techo)
			cambios_jugadores[j.id] = {"edad": j.edad, "media": j.media,
				"potencial": j.potencial, "atributos": j.atributos.duplicate()}
			cambios.append({"club": club.nombre, "nombre": j.nombre, "pos": j.pos, "edad": j.edad,
				"media_antes": antes.media, "media": j.media,
				"potencial_antes": antes.potencial, "potencial": j.potencial,
				"rendimiento": snappedf(rendimientos.get(j.id, 0.0), 0.1), "pj": e.pj})
	_retiros_y_cantera()
	_limpiar_caches()
	return cambios


## Retiros y cantera: los veteranos se retiran y por cada uno sube un juvenil
## del mismo puesto. Así las plantillas no envejecen para siempre.
## Lo que pasó queda en "ultimos_retiros" y "ultimos_canteranos".
var ultimos_retiros: Array = []
var ultimos_canteranos: Array = []


func _retiros_y_cantera() -> void:
	ultimos_retiros = []
	ultimos_canteranos = []
	for club in liga_actual().clubes:
		var lista: Array = plantilla_de(club.nombre)
		var nivel_club := media_once(club.nombre)
		for i in range(lista.size() - 1, -1, -1):
			var j: Dictionary = lista[i]
			var prob: float = A.PROB_RETIRO.get(j.edad, A.PROB_RETIRO_MAXIMA if j.edad > 37 else 0.0)
			if j.id == "" or randf() >= prob:
				continue
			retirados[j.id] = temporada
			ultimos_retiros.append({"club": club.nombre, "nombre": j.nombre, "pos": j.pos,
				"edad": j.edad, "media": j.media})
			var nuevo := _crear_canterano(club.nombre, j.pos, j.puesto, nivel_club)
			lista[i] = nuevo
			ultimos_canteranos.append({"club": club.nombre, "nombre": nuevo.nombre, "pos": nuevo.pos,
				"edad": nuevo.edad, "media": nuevo.media, "potencial": nuevo.potencial})


const NOMBRES_CANTERA := ["A.", "B.", "C.", "D.", "E.", "F.", "G.", "H.", "J.", "K.", "L.",
	"M.", "N.", "O.", "P.", "R.", "S.", "T.", "W."]
const APELLIDOS_CANTERA := ["Ashford", "Bramley", "Calloway", "Dunmore", "Ellery", "Fenwick",
	"Garside", "Hartwell", "Ingleby", "Jessop", "Kettering", "Lumley", "Marlowe", "Netherby",
	"Oakridge", "Pembury", "Quarrie", "Rowntree", "Stainton", "Thackery", "Underhill", "Varley",
	"Whitmore", "Yardley", "Abbots", "Birtles", "Cobbold", "Dearden", "Eastwick", "Farrow",
	"Gosling", "Hebden", "Iveson", "Jowett", "Kirkham", "Lindley", "Moxon", "Nuttall", "Ormsby",
	"Prentice", "Ramsden", "Sowerby", "Tetley", "Uttley", "Waddington", "Brannigan", "Okafor",
	"Mensah", "Adeyemi", "Boateng", "Achterberg", "Moreau", "Delacroix", "Santoro", "Ferreira",
	"Kowalczyk", "Lindqvist", "Haaland-Berg", "O'Rourke", "McCallister"]


func _crear_canterano(club: String, pos: String, puesto: String, nivel_club: float) -> Dictionary:
	var rango: Array = A.CANTERA_MEDIA_BAJO_CLUB
	var media := clampi(roundi(nivel_club - randf_range(rango[0], rango[1])), A.MEDIA_MINIMA, 85)
	var extra: Array = A.CANTERA_POTENCIAL_EXTRA
	var potencial := clampi(roundi(media + randf_range(extra[0], extra[1])), media, 94)
	var ajuste: Array = A.ATRIBUTOS_POR_PUESTO.get(puesto, [0, 0, 0, 0, 0, 0])
	var atributos := []
	for k in 6:
		atributos.append(clampi(media + ajuste[k] + randi_range(-4, 4), A.ATRIBUTO_MINIMO, A.ATRIBUTO_MAXIMO))
	var id := "CAN%05d" % (jugadores_nuevos.size() + 1)
	var nombre := "%s %s" % [NOMBRES_CANTERA.pick_random(), APELLIDOS_CANTERA.pick_random()]
	var jugador := {"id": id, "nombre": nombre, "pos": pos, "puesto": puesto,
		"edad": randi_range(17, 19), "media": media, "potencial": potencial, "atributos": atributos}
	var guardado := jugador.duplicate(true)
	guardado["liga"] = liga_id
	guardado["club"] = club
	jugadores_nuevos.append(guardado)
	return jugador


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
func _evolucionar_jugador(j: Dictionary, minutos: float, rendimiento: float,
		factor: float, techo: float) -> void:
	var edad: int = j.edad
	var media := float(j.media)
	var potencial := float(j.potencial)
	minutos = clampf(minutos, 0.0, 1.0)

	# 1. Edad y minutos: los jóvenes crecen hacia su potencial, los veteranos bajan.
	var por_minutos: float = lerpf(A.CRECIMIENTO_SIN_MINUTOS, 1.0,
		clampf(minutos / A.MINUTOS_COMPLETOS, 0.0, 1.0))
	if minutos >= 0.8:
		por_minutos *= A.BONO_TITULAR_FIJO
	var tasa: float = A.CRECIMIENTO_POR_EDAD.get(edad, 0.34 if edad < 16 else 0.0)
	var crecimiento := tasa * maxf(potencial - media, 0.0) * por_minutos
	var bajada: float = A.BAJADA_POR_EDAD.get(edad, A.BAJADA_MAXIMA if edad > 37 else 0.0)
	if bajada > 0.0:
		bajada *= randf_range(0.6, 1.4)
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
		cambio_pot += randfn(0.0, A.RUIDO_POTENCIAL_JOVEN)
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
	# Premio por posición final: el campeón cobra 20 victorias, el último 1.
	var premio_final := premio_victoria() * maxi(1, roundi(20.0 * (total - pos + 1) / total))
	dinero += premio_final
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
		"premio_final": premio_final,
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
	resumen_final["canteranos"] = ultimos_canteranos.filter(func(c): return c.club == nombre_club)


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
		"juegas_de_local": juegas_de_local,
		"tabla": tabla,
		"calendario": calendario,
		"estadisticas": estadisticas,
		"resultados": resultados,
		"resumen_final": resumen_final,
		"palmares": palmares,
		"jugadores": cambios_jugadores,
		"jugadores_nuevos": jugadores_nuevos,
		"retirados": retirados,
		"formas": formas,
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
				"pj": int(f.get("pj", 0)), "nota_total": float(f.get("nota_total", 0.0))}
	resultados = []
	for r in datos.get("resultados", []):
		resultados.append({"jornada": int(r.jornada), "rival": str(r.rival), "local": bool(r.local),
			"gf": int(r.gf), "gc": int(r.gc)})
	resumen_final = datos.get("resumen_final", {}) if typeof(datos.get("resumen_final")) == TYPE_DICTIONARY else {}
	palmares = datos.get("palmares", []) if typeof(datos.get("palmares")) == TYPE_ARRAY else []
	cambios_jugadores = datos.get("jugadores", {}) if typeof(datos.get("jugadores")) == TYPE_DICTIONARY else {}
	jugadores_nuevos = []
	for n in datos.get("jugadores_nuevos", []):
		jugadores_nuevos.append({"id": str(n.id), "liga": str(n.liga), "club": str(n.club),
			"nombre": str(n.nombre), "pos": str(n.pos), "puesto": str(n.puesto),
			"edad": int(n.edad), "media": int(n.media), "potencial": int(n.potencial),
			"atributos": n.atributos.map(func(x): return int(x))})
	retirados = datos.get("retirados", {}) if typeof(datos.get("retirados")) == TYPE_DICTIONARY else {}
	formas = {}
	var fo = datos.get("formas", {})
	if typeof(fo) == TYPE_DICTIONARY:
		for id in fo:
			formas[id] = float(fo[id])
	_plantillas = {}
	_limpiar_caches()
	# Partidas guardadas antes del calendario: se arma uno nuevo.
	if tabla.is_empty() or not tabla.has(nombre_club) or calendario.is_empty():
		_empezar_temporada()
	_preparar_proximo_partido()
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
