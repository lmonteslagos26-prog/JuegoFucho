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
	_empezar_temporada()


## Deja todo listo para una temporada nueva: tabla, calendario y estadísticas.
func _empezar_temporada() -> void:
	jornada = 1
	puntos = 0
	resultados = []
	estadisticas = {}
	resumen_final = {}
	_reiniciar_tabla()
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


## Simula un partido, lo anota en la tabla y reparte goles y notas.
func _jugar(local: String, visita: String) -> Dictionary:
	var gl := _goles(media_club(local), media_club(visita), true)
	var gv := _goles(media_club(visita), media_club(local), false)
	_anotar_partido(local, visita, gl, gv)
	var goleadores_local := _repartir_goles(local, gl)
	var goleadores_visita := _repartir_goles(visita, gv)
	if local == nombre_club:
		_poner_notas(local, gl, gv, goleadores_local)
	elif visita == nombre_club:
		_poner_notas(visita, gv, gl, goleadores_visita)
	return {"gl": gl, "gv": gv, "goleadores_local": goleadores_local,
		"goleadores_visita": goleadores_visita}


## Media de un club (promedio de sus jugadores). Sin jugadores: 70.
func media_club(nombre: String) -> float:
	var club := buscar_club(nombre)
	if club.is_empty() or club.jugadores.is_empty():
		return 70.0
	var total := 0.0
	for j in club.jugadores:
		total += j[2]
	return total / club.jugadores.size()


## Goles al azar, pero el equipo con mejor media tiende a marcar más.
func _goles(media_propia: float, media_rival: float, local: bool) -> int:
	var esperado := clampf(1.3 + (media_propia - media_rival) * 0.08 + (0.2 if local else 0.0), 0.2, 3.5)
	var goles := 0
	for i in 6:
		if randf() < esperado / 6.0:
			goles += 1
	return goles


const PESO_GOL := {"POR": 0.0, "DEF": 1.0, "MED": 3.0, "DEL": 6.0}


## Elige quién marcó cada gol: delanteros y jugadores con más media marcan más.
func _repartir_goles(nombre: String, goles: int) -> Array:
	var club := buscar_club(nombre)
	if club.is_empty() or club.jugadores.is_empty() or goles == 0:
		return []
	var pesos := []
	var total := 0.0
	for j in club.jugadores:
		var peso: float = PESO_GOL.get(j[1], 1.0) * maxf(1.0, j[2] - 60.0)
		pesos.append(peso)
		total += peso
	var anotadores := []
	for g in goles:
		var tiro := randf() * total
		for i in pesos.size():
			tiro -= pesos[i]
			if tiro <= 0.0:
				var j: Array = club.jugadores[i]
				var ficha := _ficha(nombre, j)
				ficha.goles += 1
				anotadores.append(j[0])
				break
	return anotadores


## Nota del partido (de 1 a 10) para cada jugador de tu club.
func _poner_notas(nombre: String, gf: int, gc: int, anotadores: Array) -> void:
	var club := buscar_club(nombre)
	if club.is_empty():
		return
	for j in club.jugadores:
		var nota: float = 6.0 + randf_range(-0.8, 0.8) + (j[2] - 78.0) * 0.04
		nota += anotadores.count(j[0]) * 1.0
		if gf > gc:
			nota += 0.5
		elif gf < gc:
			nota -= 0.5
		if gc == 0 and (j[1] == "POR" or j[1] == "DEF"):
			nota += 0.7
		var f := _ficha(nombre, j)
		f.pj += 1
		f.nota_total += clampf(nota, 3.0, 10.0)


func _ficha(club: String, j: Array) -> Dictionary:
	var clave := "%s|%s" % [club, j[0]]
	if not estadisticas.has(clave):
		estadisticas[clave] = {"club": club, "nombre": j[0], "pos": j[1],
			"goles": 0, "pj": 0, "nota_total": 0.0}
	return estadisticas[clave]


## Goles y nota media de un jugador de tu club en esta temporada.
func estadistica_jugador(j: Array) -> Dictionary:
	var f: Dictionary = estadisticas.get("%s|%s" % [nombre_club, j[0]], {})
	var pj := int(f.get("pj", 0))
	return {"goles": int(f.get("goles", 0)), "pj": pj,
		"nota": (float(f.get("nota_total", 0.0)) / pj) if pj > 0 else 0.0}


## Los máximos goleadores (de un club, o de toda la liga si club es "").
func goleadores(club: String = "", cuantos: int = 5) -> Array:
	var lista := []
	for f in estadisticas.values():
		if f.goles > 0 and (club == "" or f.club == club):
			lista.append(f)
	lista.sort_custom(func(a, b): return a.goles > b.goles)
	return lista.slice(0, cuantos)


## Los jugadores de tu club con mejor nota media.
func mejores_jugadores(cuantos: int = 3) -> Array:
	var lista := []
	for f in estadisticas.values():
		if f.club == nombre_club and f.pj > 0:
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
	}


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
				"pj": int(f.get("pj", 0)), "nota_total": float(f.get("nota_total", 0.0))}
	resultados = []
	for r in datos.get("resultados", []):
		resultados.append({"jornada": int(r.jornada), "rival": str(r.rival), "local": bool(r.local),
			"gf": int(r.gf), "gc": int(r.gc)})
	resumen_final = datos.get("resumen_final", {}) if typeof(datos.get("resumen_final")) == TYPE_DICTIONARY else {}
	palmares = datos.get("palmares", []) if typeof(datos.get("palmares")) == TYPE_ARRAY else []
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
