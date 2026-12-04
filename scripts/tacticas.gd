extends RefCounted
## Tácticas, alineaciones, energía y lesiones de todos los clubes.
## Tu club: la formación, el 11 y los botones de esfuerzo y estilo que
## eliges en Plantilla. Los clubes de la IA eligen solos su formación (la
## que mejor les queda a sus jugadores), rotan a los cansados y deciden
## esfuerzo y estilo según el rival.
## Los números para afinar están en datos/tacticas.gd.

const T = preload("res://datos/tacticas.gd")

var J  # el autoload Juego

## Tu táctica (se guarda con la partida).
##  formacion: id de datos/tacticas.gd
##  once: 11 ids de jugadores, uno por lugar de la formación ("" = vacío)
##  esfuerzo: 0 Bajo, 1 Normal, 2 Alto
##  estilo: 0 Defensivo, 1 Balanceado, 2 Ofensivo
##  auto: true = el 11 lo elige el ayudante antes de cada partido (rota a
##        los cansados); se apaga en cuanto mueves un jugador.
var tactica: Dictionary = {}

## Lesiones y avisos de tu club en la última jornada (para mostrarlos).
var avisos: Array = []

## Lesiones de toda la liga en la temporada (para las pruebas).
var lesiones_temporada := 0

var _formacion_ia: Dictionary = {}  # club -> id de formación
var _por_id: Dictionary = {}


func _init(juego) -> void:
	J = juego
	for f in T.FORMACIONES:
		_por_id[f.id] = f
	tactica = tactica_vacia()


static func tactica_vacia() -> Dictionary:
	return {"formacion": "", "once": [], "esfuerzo": 1, "estilo": 1, "auto": true}


# ================================================================ DATOS

func formaciones() -> Array:
	return T.FORMACIONES


func formacion(id: String) -> Dictionary:
	return _por_id.get(id, _por_id[T.FORMACION_BASE])


func nombre_esfuerzo(n: int) -> String:
	return T.ESFUERZO[clampi(n, 0, 2)].nombre


func nombre_estilo(n: int) -> String:
	return T.ESTILO[clampi(n, 0, 2)].nombre


func datos_puesto(rol: String) -> Dictionary:
	return T.PUESTOS.get(rol, T.PUESTOS.MC)


func grupo(rol: String) -> String:
	return datos_puesto(rol).grupo


## Puntos de media que pierde un jugador (de puesto natural "nat") al
## jugar en el puesto "rol".
func penal_puesto(nat: String, rol: String) -> float:
	if nat == rol:
		return 0.0
	if nat == "POR" or rol == "POR":
		return T.PENAL_PORTERO
	var a: Dictionary = T.PUESTOS.get(nat, T.PUESTOS.MC)
	var b: Dictionary = datos_puesto(rol)
	var p: float = absf(a.prof - b.prof) * T.PENAL_POR_LINEA
	if a.lado != b.lado:
		p += T.PENAL_BANDA_CONTRARIA if (a.lado != 0 and b.lado != 0) else T.PENAL_CENTRO_BANDA
	return minf(p, T.PENAL_MAXIMO)


## Puesto natural de un jugador (los datos viejos sin puesto usan la posición).
func puesto_de(j: Dictionary) -> String:
	var p := str(j.get("puesto", ""))
	if T.PUESTOS.has(p):
		return p
	return {"POR": "POR", "DEF": "DFC", "MED": "MC", "DEL": "DC"}.get(str(j.get("pos", "")), "MC")


# ================================================================ ENERGÍA

func energia(j: Dictionary) -> float:
	return float(j.get("energia", 100.0))


func lesion(j: Dictionary) -> int:
	return int(j.get("lesion", 0))


func lesionado(j: Dictionary) -> bool:
	return lesion(j) > 0


## Energía que gasta un jugador en 90 minutos.
func costo_energia(j: Dictionary, esfuerzo: int, estilo: int, rol: String = "") -> float:
	var c: float = T.ENERGIA_POR_PARTIDO * T.ESFUERZO[esfuerzo].energia * T.ESTILO[estilo].energia
	if (rol if rol != "" else puesto_de(j)) == "POR":
		return c * T.ENERGIA_PORTERO
	if j.get("atributos", []).size() >= 6 and j.pos != "POR":
		c *= clampf(1.0 - (float(j.atributos[5]) - 70.0) * T.ENERGIA_POR_FISICO, 0.8, 1.25)
	c *= 1.0 + maxf(0.0, int(j.edad) - 29) * T.ENERGIA_POR_EDAD
	return c


## Puntos de rendimiento que se pierden con esta energía media en el partido.
func penal_energia(media: float) -> float:
	var p := maxf(0.0, T.ENERGIA_SIN_PENAL - media) * T.PENAL_ENERGIA
	var critico := maxf(0.0, T.ENERGIA_CRITICA - media)
	return p + critico * critico * T.PENAL_ENERGIA_CRITICA


## Energía de un jugador después de "dias" días de descanso.
static func recuperar(e: float, edad: int, dias: int) -> float:
	var ritmo := 1.1 if edad <= 23 else (0.9 if edad >= 31 else 1.0)
	for d in dias:
		e += (T.RECUPERACION_FIJA_DIA + T.RECUPERACION_PARTE_DIA * (100.0 - e)) * ritmo
	return minf(100.0, e)


## Pasan "dias" días hasta la próxima fecha: todos los jugadores recuperan
## energía (entre semana hay pocos días: los que juegan todo se cansan).
## Las lesiones se cuentan en partidos de su club (ver despues_del_partido).
func recuperar_todos(dias: int) -> void:
	for j in J.jugadores.values():
		if j.has("energia"):
			var e := recuperar(float(j.energia), int(j.edad), dias)
			if e >= 99.5:
				j.erase("energia")
			else:
				j.energia = snappedf(e, 0.1)


## (Partidas y pruebas viejas: una semana.)
func despues_de_jornada(dias: int = T.DIAS_ENTRE_JORNADAS) -> void:
	recuperar_todos(dias)


## Temporada nueva: todos descansaron en verano.
func empezar_temporada() -> void:
	for j in J.jugadores.values():
		j.erase("energia")
		j.erase("lesion")
	_formacion_ia = {}
	avisos = []
	lesiones_temporada = 0


## Un club cambió de jugadores: vuelve a pensar su formación.
func olvidar(club: String) -> void:
	_formacion_ia.erase(club)


# ================================================================ ALINEACIONES

## Nivel de un jugador para la alineación (media + forma de la temporada).
func _nivel(j: Dictionary) -> float:
	return float(j.media) + float(J.formas.get(j.id, 0.0))


## El mejor 11 para una formación: devuelve 11 jugadores (o {} si no hay),
## en el orden de los lugares. Si "cansancio" es true, tiene en cuenta la
## energía (rota a los cansados) y deja afuera a los lesionados.
## "ruido": un poco de azar (el ojo del entrenador).
## "prevision": la IA piensa en los próximos partidos y hace descansar antes
## a los que vienen cansados (si no, la plantilla entera se funde).
func mejor_once(lista: Array, id_formacion: String, cansancio: bool, ruido: float = 0.0,
		fijos: Array = [], prevision: float = 0.0) -> Array:
	var lugares: Array = formacion(id_formacion).lugares
	var once := []
	once.resize(11)
	once.fill({})
	var usados := {}
	for i in mini(fijos.size(), 11):
		if not fijos[i].is_empty():
			once[i] = fijos[i]
			usados[fijos[i].id] = true
	var opciones := []
	for j in lista:
		if usados.has(j.id) or (cansancio and lesionado(j)):
			continue
		var base := _nivel(j) + (randfn(0.0, ruido) if ruido > 0.0 else 0.0)
		if cansancio:
			base -= penal_energia(energia(j) - 0.5 * costo_energia(j, 1, 1))
			base -= prevision * maxf(0.0, T.IA_ENERGIA_ROTAR - energia(j))
		var nat := puesto_de(j)
		for i in 11:
			if once[i].is_empty():
				var rol: String = lugares[i][0]
				opciones.append([base - penal_puesto(nat, rol) * 1.2, i, j])
	opciones.sort_custom(func(a, b): return a[0] > b[0])
	for o in opciones:
		if once[o[1]].is_empty() and not usados.has(o[2].id):
			once[o[1]] = o[2]
			usados[o[2].id] = true
	return once


## Qué tan bien le queda una formación a una plantilla (para la IA).
func puntaje_formacion(lista: Array, id_formacion: String) -> float:
	var once := mejor_once(lista, id_formacion, false)
	var lugares: Array = formacion(id_formacion).lugares
	var total := 0.0
	for i in 11:
		if once[i].is_empty():
			total -= 40.0
		else:
			total += _nivel(once[i]) - penal_puesto(puesto_de(once[i]), lugares[i][0])
	return total


## La formación que mejor le queda a una plantilla. Cada club tiene además
## su gusto (fijo por temporada), para que no jueguen todos igual.
func mejor_formacion(club: String, lista: Array) -> String:
	var mejor := T.FORMACION_BASE
	var mejor_puntaje := -INF
	for f in T.FORMACIONES:
		var gusto := float(hash("%s|%s|%d" % [club, f.id, J.temporada]) % 1000) / 1000.0 * 2.5
		var p := puntaje_formacion(lista, f.id) + float(T.PREFERENCIA_IA.get(f.id, 0.0)) + gusto
		if p > mejor_puntaje:
			mejor_puntaje = p
			mejor = f.id
	return mejor


func formacion_de(club: String) -> String:
	if club == J.nombre_club and not J.mercado.ia_controla_tu_club:
		asegurar_tactica()
		return tactica.formacion
	if not _formacion_ia.has(club):
		_formacion_ia[club] = mejor_formacion(club, J.plantilla_de(club))
	return _formacion_ia[club]


# ================================================================ TU TÁCTICA

## Deja tu táctica en orden: formación válida y 11 lugares sin jugadores
## que ya no están en el club.
func asegurar_tactica() -> void:
	if tactica.is_empty():
		tactica = tactica_vacia()
	var lista: Array = J.plantilla_de(J.nombre_club)
	if not _por_id.has(str(tactica.get("formacion", ""))):
		tactica.formacion = mejor_formacion(J.nombre_club, lista) if not lista.is_empty() else T.FORMACION_BASE
		tactica.once = []
	var ids := {}
	for j in lista:
		ids[j.id] = j
	var fijos := []
	var once: Array = tactica.get("once", [])
	var hay_vacios := once.size() != 11
	for i in 11:
		var id := str(once[i]) if i < once.size() else ""
		if ids.has(id) and not fijos.any(func(x): return not x.is_empty() and x.id == id):
			fijos.append(ids[id])
		else:
			fijos.append({})
			hay_vacios = true
	if hay_vacios:
		var nuevo := mejor_once(lista, tactica.formacion, true, 0.0, fijos)
		tactica.once = nuevo.map(func(x): return "" if x.is_empty() else str(x.id))


## Tus 11 (jugadores o {}), en el orden de los lugares de tu formación.
func tu_once() -> Array:
	asegurar_tactica()
	var lista := []
	for id in tactica.once:
		lista.append(J.jugadores.get(id, {}))
	return lista


## Tus suplentes (todos los que no están en el 11), del mejor al peor.
func tus_suplentes() -> Array:
	var en_once := {}
	for id in tactica.once:
		en_once[id] = true
	var lista: Array = J.plantilla_de(J.nombre_club).filter(func(j): return not en_once.has(j.id))
	lista.sort_custom(func(a, b):
		if a.pos != b.pos:
			return ["POR", "DEF", "MED", "DEL"].find(a.pos) < ["POR", "DEF", "MED", "DEL"].find(b.pos)
		return a.media > b.media)
	return lista


## Cambia la formación: los jugadores se reacomodan en los lugares nuevos
## que mejor les quedan.
func cambiar_formacion(id: String) -> void:
	var jugadores_once := tu_once().filter(func(j): return not j.is_empty())
	tactica.formacion = id
	var once := mejor_once(jugadores_once, id, false)
	tactica.once = once.map(func(x): return "" if x.is_empty() else str(x.id))
	asegurar_tactica()


## Intercambia dos lugares del 11 (0-10), o un lugar con un suplente (id).
func intercambiar(lugar: int, otro_lugar: int, id_suplente: String = "") -> void:
	asegurar_tactica()
	if id_suplente != "":
		tactica.once[lugar] = id_suplente
	elif otro_lugar >= 0:
		var x: String = tactica.once[lugar]
		tactica.once[lugar] = tactica.once[otro_lugar]
		tactica.once[otro_lugar] = x
	tactica.auto = false


## El ayudante arma el mejor 11 para el próximo partido (con energía).
func once_automatico() -> void:
	asegurar_tactica()
	tactica.auto = true
	var once := mejor_once(J.plantilla_de(J.nombre_club), tactica.formacion, true)
	tactica.once = once.map(func(x): return "" if x.is_empty() else str(x.id))


## Media del 11 contando lo que pierden los que juegan fuera de su puesto.
func media_tu_once() -> float:
	var once := tu_once()
	var lugares: Array = formacion(tactica.formacion).lugares
	var total := 0.0
	for i in 11:
		if once[i].is_empty():
			continue
		total += float(once[i].media) - penal_puesto(puesto_de(once[i]), lugares[i][0])
	return total / 11.0


# ================================================================ PARTIDO

## Plan de un club para un partido: formación, 11, esfuerzo y estilo.
## "rotar": en las copas, probabilidad de que descanse cada titular de la IA.
func plan_partido(club: String, rival: String, local: bool, rotar: float = 0.0) -> Dictionary:
	var lista: Array = J.plantilla_de(club)
	var id_form := formacion_de(club)
	var once: Array
	var esfuerzo := 1
	var estilo := 1
	if club == J.nombre_club and not J.mercado.ia_controla_tu_club:
		asegurar_tactica()
		esfuerzo = int(tactica.esfuerzo)
		estilo = int(tactica.estilo)
		if tactica.auto:
			once_automatico()
		# Los lesionados de tu 11 no pueden jugar: entra el mejor suplente.
		var fijos := tu_once().map(func(j): return {} if (j.is_empty() or lesionado(j)) else j)
		once = mejor_once(lista, id_form, true, 0.0, fijos)
	else:
		if rotar > 0.0:
			# Copas: algunos titulares descansan (nunca más de 7; el arquero, a veces).
			var mejores := mejor_once(lista, id_form, true, 0.0)
			var descansan := {}
			for j in mejores:
				if not j.is_empty() and descansan.size() < 7 and randf() < rotar * (0.5 if j.pos == "POR" else 1.0):
					descansan[j.id] = true
			var resto := lista.filter(func(j): return not descansan.has(j.id))
			if resto.size() >= 11:
				lista = resto
		once = mejor_once(lista, id_form, true, 0.6, [], T.IA_PREVISION)
		var e := 0.0
		for j in once:
			e += energia(j) if not j.is_empty() else 100.0
		e /= 11.0
		if e < T.IA_ENERGIA_BAJA:
			esfuerzo = 0
		elif randf() < T.IA_PROB_ESFUERZO_ALTO:
			esfuerzo = 2
		var dif: float = J.media_club(club) - J.media_club(rival) + (1.5 if local else -1.5)
		if dif < -T.IA_DIFERENCIA_ESTILO and randf() < 0.7:
			estilo = 0
		elif dif > T.IA_DIFERENCIA_ESTILO and randf() < 0.6:
			estilo = 2
	return {"club": club, "formacion": id_form, "once": once, "esfuerzo": esfuerzo, "estilo": estilo}


## Arma el equipo de un partido a partir del plan: quién juega cada fase
## (antes y después de los cambios), con su puesto y su energía media.
## Devuelve {plan, a: [entradas], b: [entradas], jugaron: [entradas]}
## Cada entrada: {j, rol, grupo, pen, energia, min}
func equipo_del_partido(plan: Dictionary) -> Dictionary:
	var lugares: Array = formacion(plan.formacion).lugares
	var fase := T.MINUTO_CAMBIOS
	var a := []
	var b := []
	var en_cancha := {}
	for i in 11:
		var j: Dictionary = plan.once[i]
		if j.is_empty():
			continue
		var rol: String = lugares[i][0]
		var c := costo_energia(j, plan.esfuerzo, plan.estilo, rol)
		var e := energia(j)
		en_cancha[j.id] = true
		a.append({"j": j, "rol": rol, "grupo": grupo(rol), "pen": penal_puesto(puesto_de(j), rol),
			"energia": e - c * fase / 2.0, "costo": c, "min": 1.0})
		b.append({"j": j, "rol": rol, "grupo": grupo(rol), "pen": penal_puesto(puesto_de(j), rol),
			"energia": e - c * (fase + (1.0 - fase) / 2.0), "costo": c, "min": 1.0})
	# Cambios: el suplente fresco entra por el titular más cansado si rinde
	# casi igual (o mejor) en ese puesto.
	var banco: Array = J.plantilla_de(plan.club).filter(func(j): return not en_cancha.has(j.id) and not lesionado(j))
	var cambios := 0
	var candidatos := []
	for k in b.size():
		if b[k].rol != "POR":
			candidatos.append(k)
	candidatos.sort_custom(func(x, y): return b[x].energia < b[y].energia)
	for k in candidatos:
		if cambios >= T.CAMBIOS_MAXIMOS or banco.is_empty():
			break
		var titular: Dictionary = b[k]
		var valor_titular: float = _nivel(titular.j) - titular.pen - penal_energia(titular.energia)
		var mejor := -1
		var mejor_valor := -INF
		for s in banco.size():
			var sup: Dictionary = banco[s]
			var c_sup := costo_energia(sup, plan.esfuerzo, plan.estilo, titular.rol)
			var v := _nivel(sup) - penal_puesto(puesto_de(sup), titular.rol) \
				- penal_energia(energia(sup) - c_sup * (1.0 - fase) / 2.0)
			if v > mejor_valor:
				mejor_valor = v
				mejor = s
		if mejor < 0 or mejor_valor < valor_titular - T.CAMBIO_TOLERANCIA:
			continue
		var sup: Dictionary = banco[mejor]
		banco.remove_at(mejor)
		a[k].min = fase
		var c2 := costo_energia(sup, plan.esfuerzo, plan.estilo, titular.rol)
		b[k] = {"j": sup, "rol": titular.rol, "grupo": titular.grupo,
			"pen": penal_puesto(puesto_de(sup), titular.rol),
			"energia": energia(sup) - c2 * (1.0 - fase) / 2.0, "costo": c2, "min": 1.0 - fase,
			"suplente": true}
		cambios += 1
	var jugaron := a.duplicate()
	for e in b:
		if e.get("suplente", false):
			jugaron.append(e)
	return {"plan": plan, "a": a, "b": b, "jugaron": jugaron}


## Puntos que suma la forma de la formación (más ofensiva = más ataque y
## menos defensa) y el esfuerzo.
func extra_fuerza(equipo: Dictionary, tarea: String) -> float:
	var ofe := 0.0
	for l in formacion(equipo.plan.formacion).lugares:
		ofe += datos_puesto(l[0]).ofe
	var base := 0.0
	for l in formacion(T.FORMACION_BASE).lugares:
		base += datos_puesto(l[0]).ofe
	var forma: float = (ofe - base) * T.PUNTOS_POR_OFENSIVIDAD
	var esfuerzo: float = T.ESFUERZO[equipo.plan.esfuerzo].puntos
	return esfuerzo + (forma if tarea == "ataque" else -forma)


## Multiplicador de los goles de "equipo" contra "rival" por los estilos.
func factor_estilo(equipo: Dictionary, rival: Dictionary) -> float:
	return T.ESTILO[equipo.plan.estilo].goles_a_favor * T.ESTILO[rival.plan.estilo].goles_en_contra


## Después del partido: cada jugador gasta su energía y puede lesionarse.
## Devuelve los avisos de lesión de ese club.
func despues_del_partido(equipo: Dictionary) -> Array:
	var textos := []
	var club: String = equipo.plan.club
	# Los lesionados de antes están un partido más cerca de volver.
	for j in J.plantilla_de(club):
		if j.has("lesion"):
			j.lesion = int(j.lesion) - 1
			if j.lesion <= 0:
				j.erase("lesion")
				if club == J.nombre_club:
					textos.append("%s ya está recuperado de su lesión." % j.nombre)
	for e in equipo.jugaron:
		var j: Dictionary = e.j
		var gasto: float = e.costo * e.min
		var media_partido: float = energia(j) - gasto / 2.0
		j.energia = snappedf(maxf(0.0, energia(j) - gasto), 0.1)
		var prob: float = T.PROB_LESION * e.min * T.ESFUERZO[equipo.plan.esfuerzo].lesion \
			* (1.0 + maxf(0.0, T.ENERGIA_LESION - media_partido) * T.LESION_POR_CANSANCIO)
		if e.rol == "POR":
			prob *= 0.4
		if randf() < prob:
			var n := _duracion_lesion()
			lesiones_temporada += 1
			j.lesion = n
			if club == J.nombre_club:
				textos.append("%s se lesionó: %s." % [j.nombre,
					"se pierde 1 partido" if n == 1 else "se pierde %d partidos" % n])
	return textos


func _duracion_lesion() -> int:
	var x := randf()
	for d in T.DURACION_LESION:
		if x < d[0]:
			return randi_range(d[1], d[2])
		x -= d[0]
	return 1


# ================================================================ GUARDAR

func guardar() -> Dictionary:
	return tactica.duplicate(true)


func cargar(d) -> void:
	tactica = tactica_vacia()
	if typeof(d) != TYPE_DICTIONARY:
		return
	tactica.formacion = str(d.get("formacion", ""))
	tactica.once = d.get("once", []).map(func(x): return str(x)) if typeof(d.get("once")) == TYPE_ARRAY else []
	tactica.esfuerzo = clampi(int(d.get("esfuerzo", 1)), 0, 2)
	tactica.estilo = clampi(int(d.get("estilo", 1)), 0, 2)
	tactica.auto = bool(d.get("auto", true))
