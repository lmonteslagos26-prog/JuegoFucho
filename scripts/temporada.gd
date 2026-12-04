extends RefCounted
## LA TEMPORADA COMPLETA, DÍA POR DÍA.
## Lo usa Juego (scripts/juego.gd) como "Juego.temp". Aquí está:
##  - El calendario con fechas reales: las tres ligas inglesas (Premier,
##    Championship y League One) se juegan a la vez, sábados y entre semana.
##  - Partidos aplazados: si un club juega una copa cerca de su partido de
##    liga, ese partido se juega más adelante (como en la vida real).
##  - Ascensos y descensos con play-offs (3º a 6º) y final en Wembley.
##  - Copa FA, Copa de la Liga y Liga de Campeones, con sus premios.
## Fechas, rondas y premios: datos/calendario.gd.

const C = preload("res://datos/calendario.gd")
const E = preload("res://datos/economia.gd")

const LIGAS_INGLESAS := ["premier", "championship", "league_one"]
const LIGA_FONDO := "ext_league_two"
const AMATEURS := "ext_national"
const COPAS := ["fa_cup", "copa_liga", "champions"]

var J  # el autoload Juego

# --- Lo que se guarda con la partida ---
## Estado de cada liga que se juega: id -> {calendario, fechas, jornada,
## tabla, pendientes, recuperacion, playoff}
var ligas: Dictionary = {}
## Las fechas de la temporada: [{dia, eventos: [[tipo, ...]]}], en orden.
var agenda: Array = []
## Próxima fecha de la agenda que se juega.
var indice: int = 0
## Copas: comp -> {ronda, vivos, llaves, ida, historial, campeon, finalista, eliminados}
var copas: Dictionary = {}
## Fase de liga de la Champions: {equipos, pais, bombo, jornadas, md, tabla}
var champions: Dictionary = {}
## Goles, asistencias y notas en cada copa: comp -> {id: ficha}
var est_copas: Dictionary = {}
## Partidos jugados por cada club en la temporada (todas las competiciones).
var partidos_club: Dictionary = {}
## Pagos de paracaídas pendientes de los que bajaron de la Premier: club -> [montos]
var paracaidas: Dictionary = {}
## Países con un cupo extra en la próxima Champions (los dos mejores de esta).
var cupo_extra: Array = []
## Clubes ingleses que juegan la próxima Champions.
var clasificados_cl: Array = []
## Campeones de la temporada pasada: comp -> club
var campeones: Dictionary = {}
## Ascensos y descensos de la última temporada: [{club, desde, hacia}]
var movimientos: Array = []

# --- No se guarda ---
## Avisos para tu club (sorteos, partidos aplazados, eliminaciones).
var avisos: Array = []
## Sorteos de copa de tu club (se muestran en una ventana, no en el texto):
## {comp, ronda, rival, donde, fecha}
var sorteos: Array = []
## Tu partido de la última fecha jugada (para mostrarlo).
var ultimo_partido: Dictionary = {}


func _init(juego) -> void:
	J = juego


# ================================================================ DATOS

func nombre_comp(comp: String) -> String:
	match comp:
		"fa_cup":
			return C.FA_CUP.nombre
		"copa_liga":
			return C.COPA_LIGA.nombre
		"champions":
			return C.CHAMPIONS.nombre
	return str(J.liga(comp).nombre)


func _datos_copa(comp: String) -> Dictionary:
	match comp:
		"fa_cup":
			return C.FA_CUP
		"copa_liga":
			return C.COPA_LIGA
	return C.CHAMPIONS


## Ligas que se juegan esta temporada: las tres inglesas y la tuya.
func ligas_jugadas() -> Array:
	var lista := LIGAS_INGLESAS.duplicate()
	if not lista.has(J.liga_id):
		lista.append(J.liga_id)
	return lista


## Día de hoy en la carrera (el de la próxima fecha, o el último si terminó).
func dia_actual() -> int:
	if agenda.is_empty():
		return C.dia([C.ANIO_BASE, 8, 1]) + C.corrimiento(J.temporada)
	return int(agenda[mini(indice, agenda.size() - 1)].dia)


func terminada() -> bool:
	return not agenda.is_empty() and indice >= agenda.size()


# ================================================================ TEMPORADA NUEVA

## Arma todo: ligas con sus fechas, agenda, sorteos de las copas y la Champions.
func empezar() -> void:
	ligas = {}
	copas = {}
	est_copas = {"fa_cup": {}, "copa_liga": {}, "champions": {}}
	partidos_club = {}
	indice = 0
	avisos = []
	sorteos = []
	ultimo_partido = {}
	for id in ligas_jugadas():
		ligas[id] = _nueva_liga(id)
	_empezar_champions()
	for comp in ["fa_cup", "copa_liga"]:
		copas[comp] = _nueva_copa()
	_armar_agenda()
	_sortear_ronda("fa_cup")
	_sortear_ronda("copa_liga")
	_pagar_paracaidas()


func _nueva_liga(id: String) -> Dictionary:
	var clubes: Array = J.clubes_de(id)
	var cal: Array = J._crear_calendario(clubes)
	var fechas := _fechas_liga(id, cal.size())
	var tabla := {}
	for c in clubes:
		tabla[c] = J.fila_vacia()
	return {"id": id, "calendario": cal, "fechas": fechas.rondas, "recuperacion": fechas.recuperacion,
		"jornada": 1, "tabla": tabla, "pendientes": [], "playoff": {}}


func _nueva_copa() -> Dictionary:
	return {"ronda": 0, "vivos": [], "llaves": [], "ida": [], "historial": [], "campeon": "",
		"finalista": "", "eliminados": {}}


func _d(f: Array) -> int:
	return C.dia(f) + C.corrimiento(J.temporada)


## Días de las jornadas de una liga: sábados, festivos y, si faltan, entre semana.
## También unas fechas libres para recuperar partidos aplazados.
func _fechas_liga(id: String, n: int) -> Dictionary:
	var cfg: Dictionary = C.LIGAS.get(id, C.LIGA_POR_DEFECTO)
	var ini := _d(cfg.inicio)
	var fin := _d(cfg.fin)
	var sin := {}
	for f in cfg.sin_fecha:
		sin[_d(f)] = true
	var sabado: int = ini + (6 - int(C.fecha(ini).semana) + 7) % 7
	var findes := []
	var d: int = sabado
	while d <= fin - 4:
		if not sin.has(d):
			findes.append(d)
		d += 7
	findes.append(fin)
	var festivos := []
	for f in C.FESTIVOS:
		var x := _d(f)
		if x > ini and x < fin:
			festivos.append(x)
	# Semanas en que no se juega liga entre semana.
	var bloqueo := []
	for f in C.SEMANAS_SELECCIONES:
		bloqueo.append(_d(f))
	for r in C.COPA_LIGA.rondas:
		bloqueo.append(_d(r.fecha))
		if r.has("vuelta"):
			bloqueo.append(_d(r.vuelta))
	if id == "premier":
		for f in C.CHAMPIONS.jornadas:
			bloqueo.append(_d(f))
		for r in C.CHAMPIONS.rondas:
			bloqueo.append(_d(r.fecha))
			if r.has("vuelta"):
				bloqueo.append(_d(r.vuelta))
	var candidatos := []
	d = sabado + (3 if int(cfg.dia_semana) == 2 else 4)
	while d < fin - 3:
		var libre := not festivos.has(d) and not festivos.any(func(x): return absi(x - d) <= 2)
		for b in bloqueo:
			if absi(b - d) <= 3:
				libre = false
		if libre and d > ini + 2:
			candidatos.append(d)
		d += 7
	var faltan := n - findes.size() - festivos.size()
	var mitad_semana := []
	if faltan < 0:
		# Sobran sábados (ligas cortas): se usan los mejor repartidos.
		var elegidos := []
		var total := n - festivos.size()
		for i in total:
			elegidos.append(findes[floori((i + 0.5) * findes.size() / float(total))])
		if not elegidos.has(fin):
			elegidos[-1] = fin
		findes = elegidos
	elif faltan > 0:
		for i in mini(faltan, candidatos.size()):
			mitad_semana.append(candidatos[floori((i + 0.5) * candidatos.size() / float(faltan))])
		# Casi imposible: si aún faltan, jueves sin mirar las copas.
		var extra: int = sabado + 5
		while mitad_semana.size() < faltan and extra < fin:
			mitad_semana.append(extra)
			extra += 14
	var rondas: Array = findes + festivos + mitad_semana
	rondas.sort()
	# Recuperación de aplazados: semanas libres de la segunda mitad.
	var libres := candidatos.filter(func(x): return not mitad_semana.has(x) and x > rondas[rondas.size() / 2])
	var recup := []
	for i in mini(4, libres.size()):
		recup.append(libres[floori((i + 0.5) * libres.size() / 4.0)])
	return {"rondas": rondas.slice(0, n), "recuperacion": recup}


func _armar_agenda() -> void:
	var por_dia := {}
	var agregar := func(dia: int, ev: Array):
		if not por_dia.has(dia):
			por_dia[dia] = []
		por_dia[dia].append(ev)
	for id in ligas:
		var l: Dictionary = ligas[id]
		for r in l.fechas.size():
			agregar.call(int(l.fechas[r]), ["liga", id, r])
		for x in l.recuperacion:
			agregar.call(int(x), ["recup", id])
		if C.PLAYOFFS.has(id):
			var p: Dictionary = C.PLAYOFFS[id]
			agregar.call(_d(p.ida), ["playoff", id, 0])
			agregar.call(_d(p.vuelta), ["playoff", id, 1])
			agregar.call(_d(p.final), ["playoff", id, 2])
	for comp in ["fa_cup", "copa_liga", "champions"]:
		var datos := _datos_copa(comp)
		for r in datos.rondas.size():
			var ronda: Dictionary = datos.rondas[r]
			agregar.call(_d(ronda.fecha), ["copa", comp, r, 0])
			if ronda.has("vuelta"):
				agregar.call(_d(ronda.vuelta), ["copa", comp, r, 1])
	for md in C.CHAMPIONS.jornadas.size():
		agregar.call(_d(C.CHAMPIONS.jornadas[md]), ["cl", md])
	var dias := por_dia.keys()
	dias.sort()
	agenda = []
	for dia in dias:
		var evs: Array = por_dia[dia]
		# Primero copas (para saber quién está ocupado), después ligas y play-offs.
		evs.sort_custom(func(a, b): return _orden_evento(a) < _orden_evento(b))
		agenda.append({"dia": dia, "eventos": evs})


func _orden_evento(e: Array) -> int:
	return {"copa": 0, "cl": 0, "liga": 1, "recup": 2, "playoff": 3}.get(e[0], 4)


# ================================================================ JUGAR

## Juega fechas hasta que se juegue un partido de tu club (o termine la
## temporada). Devuelve tu partido (vacío si no jugaste).
func avanzar() -> Dictionary:
	avisos = []
	sorteos = []
	ultimo_partido = {}
	while not terminada():
		jugar_fecha()
		if not ultimo_partido.is_empty():
			break
	return ultimo_partido


## Juega todos los partidos de la próxima fecha.
func jugar_fecha() -> void:
	if terminada():
		return
	var fecha: Dictionary = agenda[indice]
	var dia := int(fecha.dia)
	var ocupados := _ocupados(dia)
	var ronda_tuya := false
	for ev in fecha.eventos:
		match ev[0]:
			"copa":
				_jugar_ronda_copa(ev[1], ev[2], ev[3], dia)
			"cl":
				_jugar_jornada_cl(ev[1], dia)
			"liga":
				_jugar_jornada_liga(ev[1], ev[2], ocupados, dia)
				if ev[1] == J.liga_id:
					ronda_tuya = true
			"recup":
				_jugar_aplazados(ev[1], ocupados, dia, false)
			"playoff":
				_jugar_playoff(ev[1], ev[2], dia)
	indice += 1
	var siguiente := int(agenda[indice].dia) if indice < agenda.size() else dia + 7
	J.tacticas.recuperar_todos(siguiente - dia)
	if ronda_tuya:
		J.despues_de_tu_jornada()


## Clubes con un partido de copa o Champions entre dos días antes y dos
## días después (su partido de liga de esa fecha se aplaza).
func _ocupados(dia: int) -> Dictionary:
	var lista := {}
	for k in range(indice, agenda.size()):
		var f: Dictionary = agenda[k]
		if int(f.dia) > dia + 2:
			break
		for ev in f.eventos:
			if ev[0] == "copa" and int(copas.get(ev[1], {}).get("ronda", -1)) == int(ev[2]):
				for ll in copas[ev[1]].llaves:
					for c in ll:
						lista[c] = true
			elif ev[0] == "cl" and not champions.is_empty() and int(champions.md) == int(ev[1]):
				for p in champions.jornadas[ev[1]]:
					lista[p[0]] = true
					lista[p[1]] = true
	# Los partidos de copa de los días anteriores ya se jugaron, pero cuentan.
	for k in range(maxi(0, indice - 3), indice):
		var f: Dictionary = agenda[k]
		if int(f.dia) < dia - 2:
			continue
		for c in f.get("jugaron", []):
			lista[c] = true
	return lista


func _anotar_jugaron(clubes: Array) -> void:
	var f: Dictionary = agenda[indice]
	if not f.has("jugaron"):
		f["jugaron"] = []
	f.jugaron.append_array(clubes)


## Juega un partido y lo anota. ctx: ver Juego.jugar().
func _partido(local: String, visita: String, ctx: Dictionary, comp: String, texto: String, dia: int) -> Dictionary:
	var r: Dictionary = J.jugar(local, visita, ctx)
	partidos_club[local] = int(partidos_club.get(local, 0)) + 1
	partidos_club[visita] = int(partidos_club.get(visita, 0)) + 1
	if J.nombre_club in [local, visita]:
		_registrar_tuyo(r, local, visita, comp, texto, dia)
	return r


func _registrar_tuyo(r: Dictionary, local: String, visita: String, comp: String, texto: String, dia: int) -> void:
	var soy_local: bool = local == J.nombre_club
	ultimo_partido = {"rival": visita if soy_local else local, "local": soy_local,
		"goles_tuyos": r.gl if soy_local else r.gv, "goles_rival": r.gv if soy_local else r.gl,
		"goleadores": r.goleadores_local if soy_local else r.goleadores_visita,
		"xg": [r.xl, r.xv] if soy_local else [r.xv, r.xl],
		"comp": comp, "competicion": texto, "dia": dia, "extra": "", "neutral": bool(r.get("neutral", false)),
		# Notas del partido de los dos equipos (las mismas listas que el
		# alargue completa con sus goles): local primero.
		"notas_local": r.notas_local, "notas_visita": r.notas_visita}
	J.resultados.append({"jornada": J.jornada, "rival": ultimo_partido.rival, "local": soy_local,
		"gf": ultimo_partido.goles_tuyos, "gc": ultimo_partido.goles_rival, "comp": comp, "dia": dia})


func _ctx_liga(id: String) -> Dictionary:
	return {"tabla": ligas[id].tabla, "ref": id, "stats": J.estadisticas}


func _jugar_jornada_liga(id: String, r: int, ocupados: Dictionary, dia: int) -> void:
	var l: Dictionary = ligas[id]
	if r >= l.calendario.size():
		return
	var ultima: bool = r == l.calendario.size() - 1
	if ultima:
		_jugar_aplazados(id, ocupados, dia, true)
	var texto := "%s · Jornada %d" % [nombre_comp(id), r + 1]
	for p in l.calendario[r]:
		if p[0] == "" or p[1] == "":
			continue
		if not ultima and (ocupados.has(p[0]) or ocupados.has(p[1])):
			l.pendientes.append([p[0], p[1], r])
			if J.nombre_club in p:
				avisos.append("Tu partido de liga contra %s (jornada %d) se aplazó por la copa: se jugará más adelante." % [
					p[1] if p[0] == J.nombre_club else p[0], r + 1])
			continue
		_partido(p[0], p[1], _ctx_liga(id), id, texto, dia)
	l.jornada = r + 2
	if ultima:
		_terminar_liga(id)


func _jugar_aplazados(id: String, ocupados: Dictionary, dia: int, todos: bool) -> void:
	var l: Dictionary = ligas[id]
	var quedan := []
	var usados := {}
	for p in l.pendientes:
		if not todos and (ocupados.has(p[0]) or ocupados.has(p[1]) or usados.has(p[0]) or usados.has(p[1])):
			quedan.append(p)
			continue
		usados[p[0]] = true
		usados[p[1]] = true
		_partido(p[0], p[1], _ctx_liga(id), id, "%s · Jornada %d (aplazado)" % [nombre_comp(id), int(p[2]) + 1], dia)
	l.pendientes = quedan


## Fin de la liga: arma los play-offs (3º contra 6º y 4º contra 5º).
func _terminar_liga(id: String) -> void:
	if not C.PLAYOFFS.has(id):
		return
	var filas: Array = J.tabla_ordenada(id)
	if filas.size() < 6:
		return
	var n := filas.map(func(f): return f.nombre)
	ligas[id].playoff = {"llaves": [[n[5], n[2]], [n[4], n[3]]], "ida": [], "finalistas": [], "ganador": "",
		"final": []}
	if J.nombre_club in n.slice(2, 6):
		avisos.append("¡Jugarás los play-offs de ascenso!")


func _jugar_playoff(id: String, etapa: int, dia: int) -> void:
	var p: Dictionary = ligas.get(id, {}).get("playoff", {})
	if p.is_empty():
		return
	var ctx := {"ref": id, "stats": J.estadisticas}
	var nombre := "Play-off de %s" % nombre_comp(id)
	if etapa == 0:
		p.ida = []
		for ll in p.llaves:
			var r := _partido(ll[0], ll[1], ctx, id, nombre + " · Semifinal (ida)", dia)
			p.ida.append([r.gl, r.gv])
	elif etapa == 1:
		p.finalistas = []
		for k in p.llaves.size():
			var ll: Array = p.llaves[k]
			var g := _vuelta(ll, p.ida[k], ctx, id, nombre + " · Semifinal (vuelta)", dia, true)
			p.finalistas.append(g)
	elif p.finalistas.size() == 2:
		var a: String = p.finalistas[0]
		var b: String = p.finalistas[1]
		var c2 := ctx.duplicate()
		c2["neutral"] = true
		var r := _partido(a, b, c2, id, nombre + " · Final en Wembley", dia)
		var g := _decidir(r, a, b, c2, true)
		p.ganador = g
		p.final = [a, b, r.gl, r.gv]
		if g == J.nombre_club:
			avisos.append("¡GANASTE LA FINAL DEL PLAY-OFF! Subes de división.")


# ================================================================ ELIMINATORIAS

## Decide el ganador de un partido empatado: alargue (si "alargue") y penales.
## Suma lo que pasó en el texto de tu partido.
func _decidir(r: Dictionary, local: String, visita: String, ctx: Dictionary, alargue: bool,
		previo: Array = [0, 0]) -> String:
	var gl: int = r.gl + previo[0]
	var gv: int = r.gv + previo[1]
	var extra := ""
	if gl == gv and alargue:
		var e: Array = J.alargue(r, ctx)
		gl += e[0]
		gv += e[1]
		r.gl += e[0]
		r.gv += e[1]
		extra = "Alargue: %d-%d." % [e[0], e[1]]
		if J.nombre_club in [local, visita] and not ultimo_partido.is_empty():
			var soy_local: bool = local == J.nombre_club
			ultimo_partido.goles_tuyos = r.gl if soy_local else r.gv
			ultimo_partido.goles_rival = r.gv if soy_local else r.gl
			ultimo_partido.goleadores = r.goleadores_local if soy_local else r.goleadores_visita
			J.resultados[-1].gf = ultimo_partido.goles_tuyos
			J.resultados[-1].gc = ultimo_partido.goles_rival
	var ganador := local if gl > gv else visita
	if gl == gv:
		var pen: Array = J.penales(local, visita)
		ganador = local if pen[0] > pen[1] else visita
		extra += (" " if extra != "" else "") + "Penales: %d-%d." % [pen[0], pen[1]]
	if J.nombre_club in [local, visita] and not ultimo_partido.is_empty() and extra != "":
		var soy_local2: bool = local == J.nombre_club
		ultimo_partido.extra = extra if soy_local2 else _invertir_texto(extra)
	return ganador


## "Penales: 4-3." visto desde el otro club → "Penales: 3-4."
func _invertir_texto(t: String) -> String:
	var rx := RegEx.new()
	rx.compile("(\\d+)-(\\d+)")
	var salida := t
	for m in rx.search_all(t):
		salida = salida.replace(m.get_string(), "%s-%s" % [m.get_string(2), m.get_string(1)])
	return salida


## Partido de vuelta: el que era visitante es local. Devuelve el ganador
## por el global (alargue y penales si hace falta).
func _vuelta(ll: Array, ida: Array, ctx: Dictionary, comp: String, texto: String, dia: int, alargue: bool) -> String:
	var r := _partido(ll[1], ll[0], ctx, comp, texto, dia)
	# Global desde el local de la vuelta: sus goles de ahora + los de visita en la ida.
	var g := _decidir(r, ll[1], ll[0], ctx, alargue, [int(ida[1]), int(ida[0])])
	if J.nombre_club in ll and not ultimo_partido.is_empty():
		var tuyo_ida: int = int(ida[0]) if ll[0] == J.nombre_club else int(ida[1])
		var rival_ida: int = int(ida[1]) if ll[0] == J.nombre_club else int(ida[0])
		ultimo_partido.extra = ("Global: %d-%d. " % [ultimo_partido.goles_tuyos + tuyo_ida,
			ultimo_partido.goles_rival + rival_ida]) + str(ultimo_partido.extra)
	return g


## Rotación de un club de la IA en una copa (probabilidad de que descanse cada titular).
func _rotacion(comp: String, r: int, club: String, rival: String) -> float:
	if J.mercado.es_tu_club(club):
		return 0.0
	var nivel_club := _nivel_liga(club)
	var nivel_rival := _nivel_liga(rival)
	if comp == "copa_liga":
		if r >= 5:
			return 0.0
		var base := C.ROTACION_COPA_LIGA if nivel_club == 1 else C.ROTACION_COPA_LIGA * 0.5
		return base * (0.5 if r == 4 else 1.0)
	if comp == "fa_cup":
		if r >= 6:
			return 0.0
		var p := C.ROTACION_FA_CUP if r < 4 else C.ROTACION_FA_CUP_TARDE
		return p if nivel_club < nivel_rival else p * 0.3
	return 0.0


## 1 Premier, 2 Championship, 3 League One, 4 League Two, 5 amateurs; 0 de afuera.
func _nivel_liga(club: String) -> int:
	var l: String = J.liga_de_club(club)
	match l:
		"premier":
			return 1
		"championship":
			return 2
		"league_one":
			return 3
		LIGA_FONDO:
			return 4
		AMATEURS:
			return 5
	return 0


func _ctx_copa(comp: String, r: int, local: String, visita: String, neutral: bool) -> Dictionary:
	return {"ref": "premier", "stats": est_copas[comp], "neutral": neutral,
		"rotar": [_rotacion(comp, r, local, visita), _rotacion(comp, r, visita, local)]}


## Entran a la copa los clubes de esa ronda y se sortean los cruces.
func _sortear_ronda(comp: String) -> void:
	var c: Dictionary = copas[comp]
	var datos := _datos_copa(comp)
	var r: int = c.ronda
	if r >= datos.rondas.size():
		c.llaves = []
		return
	var bombo: Array = c.vivos.duplicate()
	if comp == "fa_cup":
		if r == 0:
			for l in ["league_one", LIGA_FONDO, AMATEURS]:
				bombo.append_array(J.clubes_de(l))
		elif r == 2:
			for l in ["premier", "championship"]:
				bombo.append_array(J.clubes_de(l))
	elif comp == "copa_liga":
		var en_cl := _ingleses_en_champions()
		if r == 0:
			var efl: Array = J.clubes_de("championship") + J.clubes_de("league_one") + J.clubes_de(LIGA_FONDO)
			var exentos := maxi(0, 16 - 2 * en_cl.size())
			var por_fama: Array = J.clubes_de("championship").duplicate()
			por_fama.sort_custom(func(a, b): return J.mercado.info_club(a).rep > J.mercado.info_club(b).rep)
			c["exentos"] = por_fama.slice(0, exentos)
			bombo = efl.filter(func(x): return not c.exentos.has(x))
		elif r == 1:
			bombo.append_array(c.get("exentos", []))
			for x in J.clubes_de("premier"):
				if not en_cl.has(x):
					bombo.append(x)
		elif r == 2:
			bombo.append_array(en_cl)
	elif comp == "champions":
		return  # la Champions arma sus cruces con la tabla (ver _llaves_champions)
	c.vivos = bombo
	bombo.shuffle()
	c.llaves = []
	var i := 0
	while i + 1 < bombo.size():
		c.llaves.append([bombo[i], bombo[i + 1]])
		i += 2
	if bombo.size() % 2 == 1:
		c["libre"] = bombo[-1]
	else:
		c.erase("libre")
	c.ida = []
	_avisar_sorteo(comp)


func _avisar_sorteo(comp: String) -> void:
	var c: Dictionary = copas[comp]
	if c.ronda >= _datos_copa(comp).rondas.size():
		return
	var ronda: Dictionary = _datos_copa(comp).rondas[c.ronda]
	for ll in c.llaves:
		if J.nombre_club in ll:
			var rival: String = ll[1] if ll[0] == J.nombre_club else ll[0]
			var donde := "en cancha neutral" if ronda.get("neutral", false) else ("de local" if ll[0] == J.nombre_club else "de visita")
			sorteos.append({"comp": nombre_comp(comp), "ronda": str(ronda.nombre), "rival": rival,
				"donde": donde, "fecha": C.texto(_d(ronda.fecha), false)})


func _jugar_ronda_copa(comp: String, r: int, pierna: int, dia: int) -> void:
	var c: Dictionary = copas.get(comp, {})
	if c.is_empty() or int(c.ronda) != r or c.llaves.is_empty():
		return
	var datos := _datos_copa(comp)
	var ronda: Dictionary = datos.rondas[r]
	var neutral: bool = ronda.get("neutral", false)
	var ida_y_vuelta: bool = ronda.has("vuelta")
	var texto := "%s · %s" % [nombre_comp(comp), ronda.nombre]
	var jugaron := []
	if ida_y_vuelta and pierna == 0:
		c.ida = []
		for ll in c.llaves:
			var res := _partido(ll[0], ll[1], _ctx_copa(comp, r, ll[0], ll[1], false), comp, texto + " (ida)", dia)
			c.ida.append([res.gl, res.gv])
			jugaron.append_array(ll)
		_anotar_jugaron(jugaron)
		return
	var ganadores := []
	var resultados := []
	for k in c.llaves.size():
		var ll: Array = c.llaves[k]
		var g: String
		var final_: bool = r == datos.rondas.size() - 1
		# Copa de la Liga: sin alargue (directo a penales), salvo la final.
		var alargue: bool = comp != "copa_liga" or final_
		if ida_y_vuelta:
			g = _vuelta(ll, c.ida[k], _ctx_copa(comp, r, ll[1], ll[0], false), comp, texto + " (vuelta)", dia, true)
			resultados.append([ll[0], ll[1], int(c.ida[k][0]), int(c.ida[k][1]), g])
		else:
			var res := _partido(ll[0], ll[1], _ctx_copa(comp, r, ll[0], ll[1], neutral), comp, texto, dia)
			g = _decidir(res, ll[0], ll[1], _ctx_copa(comp, r, ll[0], ll[1], neutral), alargue)
			resultados.append([ll[0], ll[1], res.gl, res.gv, g])
		ganadores.append(g)
		jugaron.append_array(ll)
		var perdedor: String = ll[1] if g == ll[0] else ll[0]
		c.eliminados[perdedor] = ronda.nombre
		if perdedor == J.nombre_club:
			avisos.append("Quedaste eliminado de la %s (%s)." % [nombre_comp(comp), ronda.nombre])
		# En la Champions el premio es por llegar a la ronda (ver _llaves_champions);
		# solo el campeón cobra un extra al ganar la final.
		if comp != "champions" or final_:
			_premio(g, comp, int(ronda.get("premio", 0)), final_)
		if final_ and int(ronda.get("premio_finalista", 0)) > 0:
			_premio(perdedor, comp, int(ronda.premio_finalista), false)
	_anotar_jugaron(jugaron)
	if c.has("libre"):
		ganadores.append(c.libre)
	c.historial.append({"ronda": ronda.nombre, "partidos": resultados})
	c.ronda = r + 1
	c.vivos = ganadores
	if c.ronda >= datos.rondas.size():
		_coronar(comp, ganadores[0], c.llaves[0][1] if c.llaves[0][0] == ganadores[0] else c.llaves[0][0])
		c.llaves = []
		return
	if comp == "champions":
		_llaves_champions()
	else:
		_sortear_ronda(comp)


func _coronar(comp: String, campeon: String, finalista: String) -> void:
	var c: Dictionary = copas[comp]
	c.campeon = campeon
	c.finalista = finalista
	var bono: float = {"fa_cup": 1.0, "copa_liga": 0.5, "champions": 3.0}.get(comp, 0.0)
	var m = J.mercado
	if not m.es_exterior(campeon):
		m.reputaciones[campeon] = clampf(float(m.info_club(campeon).rep) + bono, 30.0, 99.0)
		m.limpiar_cache()
	if campeon == J.nombre_club:
		avisos.append("¡CAMPEÓN DE LA %s!" % nombre_comp(comp).to_upper())


## Premio de copa: se paga al final de la temporada (se suma por competición).
func _premio(club: String, comp: String, monto: int, campeon: bool) -> void:
	if monto <= 0 or J.mercado.es_exterior(club) or J.liga_de_club(club) == "":
		return
	var concepto := "Premios de la %s" % nombre_comp(comp)
	for p in J.mercado.premios_extra:
		if p.club == club and p.concepto == concepto:
			p.monto = int(p.monto) + monto
			return
	J.mercado.sumar_premio(club, concepto, monto)


# ================================================================ CHAMPIONS

func _ingleses_en_champions() -> Array:
	if champions.is_empty():
		return []
	return champions.equipos.filter(func(c): return champions.pais.get(c, "") == "premier")


## Arma la Champions de esta temporada: quién juega y el sorteo de la fase de liga.
func _empezar_champions() -> void:
	copas["champions"] = _nueva_copa()
	var m = J.mercado
	var equipos := []
	var pais := {}
	# Inglaterra: los clasificados por la tabla (la primera temporada, los más famosos).
	var ingleses: Array = clasificados_cl.filter(func(c): return J.liga_de_club(c) == "premier")
	if ingleses.is_empty():
		var por_fama: Array = J.clubes_de("premier").filter(func(c): return c != J.nombre_club or m.reputaciones.has(c))
		por_fama.sort_custom(func(a, b): return m.info_club(a).rep > m.info_club(b).rep)
		var cupo: int = C.CUPOS_INGLATERRA + (1 if C.CUPO_EXTRA_INICIAL.has("premier") else 0)
		ingleses = por_fama.slice(0, cupo)
	for c in ingleses:
		equipos.append(c)
		pais[c] = "premier"
	var extra: Array = cupo_extra if not cupo_extra.is_empty() or J.temporada > 1 else C.CUPO_EXTRA_INICIAL
	var exteriores: Array = m.clubes_exteriores()
	var puntaje := {}
	for c in exteriores:
		puntaje[c.nombre] = J.media_once(c.nombre) + 0.15 * float(c.rep) + randfn(0.0, 1.5)
	var por_puntaje := func(a, b): return puntaje[a.nombre] > puntaje[b.nombre]
	for l in C.CUPOS_CHAMPIONS:
		var cupo: int = C.CUPOS_CHAMPIONS[l] + (1 if extra.has(l) else 0)
		var del_pais: Array = exteriores.filter(func(c): return c.liga == l)
		del_pais.sort_custom(por_puntaje)
		for c in del_pais.slice(0, cupo):
			equipos.append(c.nombre)
			pais[c.nombre] = l
	# El campeón vigente siempre juega.
	var vigente := str(campeones.get("champions", ""))
	if vigente != "" and not equipos.has(vigente) and (m.es_exterior(vigente) or J.liga_de_club(vigente) == "premier"):
		equipos.append(vigente)
		pais[vigente] = J.liga_de_club(vigente) if not m.es_exterior(vigente) else m.info_club(vigente).liga
	var resto: Array = exteriores.filter(func(c): return c.liga == "ext_otras")
	resto.sort_custom(por_puntaje)
	for c in resto:
		if equipos.size() >= 36:
			break
		equipos.append(c.nombre)
		pais[c.nombre] = c.liga
	if equipos.size() < 36:
		var otros: Array = exteriores.filter(func(c): return not equipos.has(c.nombre) and C.CUPOS_CHAMPIONS.has(c.liga))
		otros.sort_custom(por_puntaje)
		for c in otros.slice(0, 36 - equipos.size()):
			equipos.append(c.nombre)
			pais[c.nombre] = c.liga
	equipos = equipos.slice(0, 36)
	# Bombos por fama (el campeón vigente, en el 1).
	var orden := equipos.duplicate()
	orden.sort_custom(func(a, b):
		if a == vigente or b == vigente:
			return a == vigente
		return m.info_club(a).rep > m.info_club(b).rep)
	var bombo := {}
	for i in orden.size():
		bombo[orden[i]] = int(i / 9)
	var tabla := {}
	for c in equipos:
		tabla[c] = J.fila_vacia()
	champions = {"equipos": equipos, "pais": pais, "bombo": bombo, "md": 0, "tabla": tabla,
		"jornadas": _sorteo_fase_liga(orden, bombo, pais), "puntos_pais": {}}
	for c in equipos:
		_premio(c, "champions", int(C.CHAMPIONS.premio_participar), false)
	if equipos.has(J.nombre_club):
		var rivales := []
		for jornada in champions.jornadas:
			for p in jornada:
				if J.nombre_club in p:
					rivales.append(p[1] if p[0] == J.nombre_club else p[0])
		sorteos.append({"comp": "Liga de Campeones", "ronda": "Fase de liga", "rivales": rivales})


## Sorteo de la fase de liga: 8 jornadas en que todos juegan una vez.
## Se busca que cada club tenga 2 rivales de cada bombo, sin rivales de su
## país y con 4 partidos de local y 4 de visita.
func _sorteo_fase_liga(equipos: Array, bombo: Dictionary, pais: Dictionary) -> Array:
	var n := equipos.size()
	if n < 2 or n % 2 == 1:
		return []
	# Se trabaja con números (más rápido): posición -> equipo.
	var b_de := PackedInt32Array()
	var p_de := PackedInt32Array()
	var paises := {}
	for c in equipos:
		b_de.append(int(bombo[c]))
		var p: String = pais.get(c, "")
		if not paises.has(p):
			paises[p] = paises.size()
		p_de.append(-1 if p == "ext_otras" else int(paises[p]))
	var orden := PackedInt32Array(range(n))
	var mezcla := Array(orden)
	mezcla.shuffle()
	orden = PackedInt32Array(mezcla)
	var todas := range(n - 1)
	todas.shuffle()
	var rondas: Array = todas.slice(0, 8)
	var actual := _puntaje_sorteo(orden, rondas, b_de, p_de)
	for intento in 3000:
		if actual == 0:
			break
		var a := randi() % n
		var b := randi() % n
		if a == b:
			continue
		var x := orden[a]
		orden[a] = orden[b]
		orden[b] = x
		var nuevo := _puntaje_sorteo(orden, rondas, b_de, p_de)
		if nuevo <= actual:
			actual = nuevo
		else:
			orden[b] = orden[a]
			orden[a] = x
	var lista := []
	for i in orden:
		lista.append(equipos[i])
	var jornadas := []
	var locales := {}
	for r in rondas:
		jornadas.append(_ronda_circulo(lista, r))
	# Local y visita: se dan vuelta partidos hasta que todos tengan 4 y 4.
	for j in jornadas:
		for p in j:
			locales[p[0]] = int(locales.get(p[0], 0)) + 1
	for pasada in 6:
		for j in jornadas:
			for p in j:
				var l: int = locales[p[0]]
				var v: int = locales.get(p[1], 0)
				if l > 4 and v < 4:
					locales[p[0]] = l - 1
					locales[p[1]] = v + 1
					var t = p[0]
					p[0] = p[1]
					p[1] = t
	return jornadas


## Qué tan lejos está un sorteo de lo ideal: 2 rivales de cada bombo y
## ninguno del mismo país (0 = perfecto).
func _puntaje_sorteo(orden: PackedInt32Array, rondas: Array, b_de: PackedInt32Array, p_de: PackedInt32Array) -> int:
	var n := orden.size()
	var cuenta := PackedInt32Array()
	cuenta.resize(n * 4)
	var malos := 0
	for r in rondas:
		var pos := PackedInt32Array()
		pos.append(orden[0])
		for i in range(1, n):
			pos.append(orden[1 + (i - 1 + r) % (n - 1)])
		for i in n / 2:
			var a := pos[i]
			var b := pos[n - 1 - i]
			cuenta[a * 4 + b_de[b]] += 1
			cuenta[b * 4 + b_de[a]] += 1
			if p_de[a] >= 0 and p_de[a] == p_de[b]:
				malos += 6
	for k in cuenta.size():
		malos += absi(cuenta[k] - 2)
	return malos


## Una ronda del método del círculo (todos contra todos) con los equipos en ese orden.
func _ronda_circulo(lista: Array, r: int) -> Array:
	var n := lista.size()
	var pos := [lista[0]]
	for i in range(1, n):
		pos.append(lista[1 + (i - 1 + r) % (n - 1)])
	var pares := []
	for i in n / 2:
		var a = pos[i]
		var b = pos[n - 1 - i]
		pares.append([a, b] if (i + r) % 2 == 0 else [b, a])
	return pares


func _jugar_jornada_cl(md: int, dia: int) -> void:
	if champions.is_empty() or int(champions.md) != md or md >= champions.jornadas.size():
		return
	var texto := "%s · Fase de liga, jornada %d" % [nombre_comp("champions"), md + 1]
	var jugaron := []
	for p in champions.jornadas[md]:
		var ctx := {"ref": "premier", "stats": est_copas.champions, "tabla": champions.tabla}
		var r := _partido(p[0], p[1], ctx, "champions", texto, dia)
		jugaron.append_array(p)
		for lado in [[p[0], r.gl, r.gv], [p[1], r.gv, r.gl]]:
			if lado[1] > lado[2]:
				_premio(lado[0], "champions", int(C.CHAMPIONS.premio_victoria), false)
				_sumar_pais(lado[0], 2.0)
			elif lado[1] == lado[2]:
				_premio(lado[0], "champions", int(C.CHAMPIONS.premio_empate), false)
				_sumar_pais(lado[0], 1.0)
	_anotar_jugaron(jugaron)
	champions.md = md + 1
	if champions.md >= champions.jornadas.size():
		_fin_fase_liga()


## Puntos de cada país para el ranking (2 por victoria, 1 por empate, 1 por ronda superada).
func _sumar_pais(club: String, puntos: float) -> void:
	var p: String = champions.pais.get(club, "")
	if p == "":
		return
	champions.puntos_pais[p] = float(champions.puntos_pais.get(p, 0.0)) + puntos


func tabla_champions() -> Array:
	if champions.is_empty():
		return []
	var filas := []
	for c in champions.tabla:
		var f: Dictionary = champions.tabla[c].duplicate()
		f["nombre"] = c
		filas.append(f)
	filas.sort_custom(J.orden_tabla)
	return filas


func _fin_fase_liga() -> void:
	var filas := tabla_champions()
	for i in filas.size():
		_premio(filas[i].nombre, "champions", int(C.CHAMPIONS.premio_por_puesto) * (36 - i), false)
		if i >= 24:
			copas.champions.eliminados[filas[i].nombre] = "Fase de liga (%dº)" % (i + 1)
			if filas[i].nombre == J.nombre_club:
				avisos.append("Quedaste eliminado de la Liga de Campeones en la fase de liga (%dº)." % (i + 1))
	champions["posiciones"] = filas.map(func(f): return f.nombre)
	_llaves_champions()


## Cruces de la Champions según la ronda: repechaje (9º-24º), octavos con los
## 8 primeros y después cuadro fijo.
func _llaves_champions() -> void:
	var c: Dictionary = copas.champions
	var pos: Array = champions.get("posiciones", [])
	var r: int = c.ronda
	var llaves := []
	if r == 0:
		for k in 4:
			var cabezas := [pos[8 + 2 * k], pos[9 + 2 * k]]
			var otros := [pos[22 - 2 * k], pos[23 - 2 * k]]
			cabezas.shuffle()
			otros.shuffle()
			llaves.append([otros[0], cabezas[0]])
			llaves.append([otros[1], cabezas[1]])
	elif r == 1:
		var ganadores: Array = c.vivos.duplicate()
		ganadores.sort_custom(func(a, b): return pos.find(a) > pos.find(b))
		for k in 8:
			llaves.append([ganadores[k], pos[k]])
	else:
		var v: Array = c.vivos
		for k in v.size() / 2:
			var par := [v[k], v[v.size() - 1 - k]]
			par.shuffle()
			llaves.append(par)
	c.llaves = llaves
	c.ida = []
	var ronda: Dictionary = C.CHAMPIONS.rondas[r]
	var premio := int(ronda.premio)
	if r == C.CHAMPIONS.rondas.size() - 1:
		premio = int(C.CHAMPIONS.premio_final)
	for ll in llaves:
		for club in ll:
			_premio(club, "champions", premio, false)
			if r >= 1:
				_sumar_pais(club, 1.0)
	_avisar_sorteo("champions")


# ================================================================ TU PRÓXIMO PARTIDO

## Tus próximos partidos: [{dia, comp, texto, rival, local}] (los de copa,
## solo si ya se sortearon).
## Los otros partidos de tu liga en la fecha de tu próximo partido (si es
## de liga): [[local, visita], ...]. Sin los que se aplazan por la copa.
func otros_partidos_de_tu_fecha() -> Array:
	var yo: String = J.nombre_club
	for k in range(indice, agenda.size()):
		var f: Dictionary = agenda[k]
		for ev in f.eventos:
			if _tu_partido_en(ev, yo).is_empty():
				continue
			if ev[0] != "liga":
				return []
			var l: Dictionary = ligas[ev[1]]
			var ocupados := _ocupados(int(f.dia))
			var lista := []
			for p in l.calendario[ev[2]]:
				if p[0] == "" or p[1] == "" or yo in p or ocupados.has(p[0]) or ocupados.has(p[1]):
					continue
				lista.append([p[0], p[1]])
			return lista
	return []


func proximos_partidos(cuantos: int = 5) -> Array:
	var lista := []
	var yo: String = J.nombre_club
	for k in range(indice, agenda.size()):
		var f: Dictionary = agenda[k]
		for ev in f.eventos:
			var p := _tu_partido_en(ev, yo)
			if not p.is_empty():
				p["dia"] = int(f.dia)
				lista.append(p)
		if lista.size() >= cuantos:
			break
	return lista.slice(0, cuantos)


func _tu_partido_en(ev: Array, yo: String) -> Dictionary:
	match ev[0]:
		"liga":
			var l: Dictionary = ligas.get(ev[1], {})
			if l.is_empty() or ev[1] != J.liga_id or int(ev[2]) < int(l.jornada) - 1:
				return {}
			for p in l.calendario[ev[2]]:
				if yo in p and p[0] != "" and p[1] != "":
					return {"comp": ev[1], "texto": "%s · Jornada %d" % [nombre_comp(ev[1]), int(ev[2]) + 1],
						"rival": p[1] if p[0] == yo else p[0], "local": p[0] == yo, "neutral": false}
		"copa":
			var c: Dictionary = copas.get(ev[1], {})
			if c.is_empty() or int(c.ronda) != int(ev[2]):
				return {}
			var ronda: Dictionary = _datos_copa(ev[1]).rondas[ev[2]]
			for ll in c.llaves:
				if yo in ll:
					var local: bool = (ll[0] == yo) if ev[3] == 0 else (ll[1] == yo)
					var t := "%s · %s" % [nombre_comp(ev[1]), ronda.nombre]
					if ronda.has("vuelta"):
						t += " (ida)" if ev[3] == 0 else " (vuelta)"
					return {"comp": ev[1], "texto": t, "rival": ll[1] if ll[0] == yo else ll[0],
						"local": local, "neutral": ronda.get("neutral", false)}
		"cl":
			if champions.is_empty() or int(champions.md) > int(ev[1]):
				return {}
			for p in champions.jornadas[ev[1]]:
				if yo in p:
					return {"comp": "champions", "texto": "%s · Fase de liga, jornada %d" % [nombre_comp("champions"), int(ev[1]) + 1],
						"rival": p[1] if p[0] == yo else p[0], "local": p[0] == yo, "neutral": false}
		"playoff":
			var po: Dictionary = ligas.get(ev[1], {}).get("playoff", {})
			if po.is_empty():
				return {}
			if ev[2] == 2:
				if yo in po.finalistas:
					return {"comp": ev[1], "texto": "Final del play-off (Wembley)",
						"rival": po.finalistas[1] if po.finalistas[0] == yo else po.finalistas[0], "local": true, "neutral": true}
			else:
				if not po.finalistas.is_empty() and ev[2] == 0:
					return {}
				for ll in po.llaves:
					if yo in ll:
						var local2: bool = (ll[0] == yo) if ev[2] == 0 else (ll[1] == yo)
						if ev[2] == 1 and po.ida.is_empty():
							pass
						return {"comp": ev[1], "texto": "Play-off · Semifinal (%s)" % ("ida" if ev[2] == 0 else "vuelta"),
							"rival": ll[1] if ll[0] == yo else ll[0], "local": local2, "neutral": false}
	return {}


## En qué va tu club en cada copa: comp -> texto.
func estado_copas() -> Dictionary:
	var res := {}
	var yo: String = J.nombre_club
	for comp in COPAS:
		var c: Dictionary = copas.get(comp, {})
		if c.is_empty():
			continue
		if c.campeon == yo:
			res[comp] = "Campeón"
		elif c.eliminados.has(yo):
			res[comp] = "Eliminado en: %s" % c.eliminados[yo]
		elif c.vivos.has(yo) or c.llaves.any(func(ll): return yo in ll):
			res[comp] = "Sigue en carrera: %s" % _datos_copa(comp).rondas[mini(c.ronda, _datos_copa(comp).rondas.size() - 1)].nombre
		elif comp == "champions" and champions.get("equipos", []).has(yo):
			if int(champions.tabla.get(yo, {}).get("pj", 0)) == 0:
				res[comp] = "Fase de liga (8 partidos)"
			else:
				res[comp] = "Fase de liga: vas %dº" % (tabla_champions().map(func(f): return f.nombre).find(yo) + 1)
		elif comp == "copa_liga" and c.get("exentos", []).has(yo):
			res[comp] = "Entra en la 2.ª ronda"
		elif comp == "copa_liga" and _ingleses_en_champions().has(yo) and c.ronda < 2:
			res[comp] = "Entra en la 3.ª ronda"
		elif comp == "fa_cup" and c.ronda < 2 and J.liga_id in ["premier", "championship"]:
			res[comp] = "Entra en la 3.ª ronda (enero)"
	return res


# ================================================================ FIN DE TEMPORADA

## Tablas finales de las ligas: id -> filas ordenadas.
func tablas_finales() -> Dictionary:
	var t := {}
	for id in ligas:
		t[id] = J.tabla_ordenada(id)
	return t


## Ascensos y descensos: [{club, desde, hacia, como}]. Vacío si alguna liga
## no se jugó entera (partidas viejas).
func calcular_movimientos() -> Array:
	var t := tablas_finales()
	for id in LIGAS_INGLESAS:
		if not t.has(id) or t[id].size() < 20 or int(t[id][0].pj) == 0:
			return []
	var mov := []
	var nombres := func(id: String) -> Array: return t[id].map(func(f): return f.nombre)
	var pre: Array = nombres.call("premier")
	var cha: Array = nombres.call("championship")
	var uno: Array = nombres.call("league_one")
	for c in pre.slice(pre.size() - 3):
		mov.append({"club": c, "desde": "premier", "hacia": "championship", "como": "desciende"})
	for c in cha.slice(0, 2):
		mov.append({"club": c, "desde": "championship", "hacia": "premier", "como": "asciende"})
	var g1: String = ligas.championship.playoff.get("ganador", "")
	if g1 == "":
		g1 = cha[2]
	mov.append({"club": g1, "desde": "championship", "hacia": "premier", "como": "asciende por play-off"})
	for c in cha.slice(cha.size() - 3):
		mov.append({"club": c, "desde": "championship", "hacia": "league_one", "como": "desciende"})
	for c in uno.slice(0, 2):
		mov.append({"club": c, "desde": "league_one", "hacia": "championship", "como": "asciende"})
	var g2: String = ligas.league_one.playoff.get("ganador", "")
	if g2 == "":
		g2 = uno[2]
	mov.append({"club": g2, "desde": "league_one", "hacia": "championship", "como": "asciende por play-off"})
	for c in uno.slice(uno.size() - 4):
		mov.append({"club": c, "desde": "league_one", "hacia": LIGA_FONDO, "como": "desciende"})
	# League Two (no se juega): suben los 4 que mejor rinden.
	var dos: Array = J.clubes_de(LIGA_FONDO).duplicate()
	var punt := {}
	for c in dos:
		punt[c] = J.media_once(c) + randfn(0.0, 1.5)
	dos.sort_custom(func(a, b): return punt[a] > punt[b])
	for c in dos.slice(0, 4):
		mov.append({"club": c, "desde": LIGA_FONDO, "hacia": "league_one", "como": "asciende"})
	return mov


## Cierra la temporada de las copas: países con cupo extra, clasificados a
## la próxima Champions y campeones.
func cerrar_copas() -> void:
	campeones = {}
	for comp in COPAS:
		var c: Dictionary = copas.get(comp, {})
		if not c.is_empty() and c.campeon != "":
			campeones[comp] = c.campeon
	# Coeficiente: puntos por club de cada país (solo países con cupos).
	var promedio := {}
	var clubes_pais := {}
	for club in champions.get("pais", {}):
		var p: String = champions.pais[club]
		clubes_pais[p] = int(clubes_pais.get(p, 0)) + 1
	for p in champions.get("puntos_pais", {}):
		if p == "premier" or C.CUPOS_CHAMPIONS.has(p):
			promedio[p] = float(champions.puntos_pais[p]) / maxf(1.0, float(clubes_pais.get(p, 1)))
	var paises := promedio.keys()
	paises.sort_custom(func(a, b): return promedio[a] > promedio[b])
	cupo_extra = paises.slice(0, 2)
	var filas: Array = J.tabla_ordenada("premier")
	var cupo := C.CUPOS_INGLATERRA + (1 if cupo_extra.has("premier") else 0)
	clasificados_cl = filas.slice(0, cupo).map(func(f): return f.nombre)
	var vigente := str(campeones.get("champions", ""))
	if J.liga_de_club(vigente) == "premier" and not clasificados_cl.has(vigente):
		clasificados_cl.append(vigente)


## Cuántos de la Premier van a la Champions esta temporada (4 o 5).
func cupos_premier() -> int:
	return C.CUPOS_INGLATERRA + (1 if (cupo_extra.has("premier") or (J.temporada == 1 and cupo_extra.is_empty()
		and C.CUPO_EXTRA_INICIAL.has("premier"))) else 0)


## Aplica los ascensos y descensos (después de pagar los presupuestos).
func aplicar_movimientos(mov: Array) -> void:
	movimientos = mov
	var m = J.mercado
	for x in mov:
		var club: String = x.club
		J.mover_club(club, x.desde, x.hacia)
		var f_antes: float = m.factor_sueldos(x.desde)
		var f_despues: float = m.factor_sueldos(x.hacia)
		if m.limites.has(club) and f_antes > 0.0:
			var l: Array = m.limites[club]
			var exponente: float = E.LIMITE_SUELDOS_SUBIDA if f_despues > f_antes else E.LIMITE_SUELDOS_BAJADA
			m.limites[club] = [int(float(l[0]) * pow(f_despues / f_antes, exponente)), l[1]]
			# Al subir a la Premier, al menos lo que pagaría un club de su fama ahí.
			if x.hacia == "premier" and f_despues > f_antes:
				var rep: float = m.info_club(club).rep
				var minimo := int(E.LIMITE_SUELDOS_BASE * exp(E.LIMITE_SUELDOS_CURVA * (rep - 60.0)) * f_despues)
				if m.limite_sueldos(club) < minimo:
					m.limites[club] = [minimo, rep]
		if C.ADELANTO_ASCENSO.has(x.hacia) and x.como.begins_with("asciende"):
			var monto: int = C.ADELANTO_ASCENSO[x.hacia]
			m.sumar_dinero(club, monto)
		if x.desde == "premier":
			paracaidas[club] = C.PARACAIDAS.duplicate()
		if x.hacia == "premier":
			paracaidas.erase(club)
	m.recargar_mundo()
	for x in mov:
		if x.desde == "premier" and not str(x.hacia).begins_with("ext_"):
			m.ventas_por_descenso(x.club)


func _pagar_paracaidas() -> void:
	for club in paracaidas.keys():
		var lista: Array = paracaidas[club]
		if lista.is_empty() or J.liga_de_club(club) == "premier":
			paracaidas.erase(club)
			continue
		J.mercado.sumar_premio(club, "Pago de paracaídas (bajó de la Premier)", int(lista.pop_front()))
		if lista.is_empty():
			paracaidas.erase(club)


# ================================================================ GUARDAR

func guardar() -> Dictionary:
	return {"ligas": ligas, "agenda": agenda, "indice": indice, "copas": copas, "champions": champions,
		"est_copas": est_copas, "partidos_club": partidos_club, "paracaidas": paracaidas,
		"cupo_extra": cupo_extra, "clasificados_cl": clasificados_cl, "campeones": campeones,
		"movimientos": movimientos}


static func _enteros(x):
	# JSON guarda los números como decimales: se vuelven a enteros.
	match typeof(x):
		TYPE_FLOAT:
			return int(x) if x == floorf(x) else x
		TYPE_ARRAY:
			return x.map(func(v): return _enteros(v))
		TYPE_DICTIONARY:
			var d := {}
			for k in x:
				d[k] = _enteros(x[k])
			return d
	return x


func cargar(d: Dictionary) -> void:
	ligas = _enteros(d.get("ligas", {}))
	agenda = _enteros(d.get("agenda", []))
	indice = int(d.get("indice", 0))
	copas = _enteros(d.get("copas", {}))
	champions = _enteros(d.get("champions", {}))
	est_copas = {}
	var e: Dictionary = d.get("est_copas", {})
	for comp in COPAS:
		est_copas[comp] = {}
		for id in e.get(comp, {}):
			var f: Dictionary = e[comp][id]
			est_copas[comp][id] = {"club": str(f.get("club", "")), "nombre": str(f.get("nombre", "")),
				"pos": str(f.get("pos", "")), "goles": int(f.get("goles", 0)), "asistencias": int(f.get("asistencias", 0)),
				"pj": int(f.get("pj", 0)), "ent": int(f.get("ent", 0)), "nota_total": float(f.get("nota_total", 0.0))}
	partidos_club = _enteros(d.get("partidos_club", {}))
	paracaidas = _enteros(d.get("paracaidas", {}))
	cupo_extra = d.get("cupo_extra", []).map(func(x): return str(x))
	clasificados_cl = d.get("clasificados_cl", []).map(func(x): return str(x))
	campeones = d.get("campeones", {})
	movimientos = _enteros(d.get("movimientos", []))
	# Las tablas guardan floats para nota_total en otra parte; aquí todo es entero.
	if not champions.is_empty():
		for k in ["md"]:
			champions[k] = int(champions[k])
