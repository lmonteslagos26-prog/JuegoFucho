extends RefCounted
## TU CARRERA COMO MÁNAGER: la confianza de la directiva, los despidos y las
## ofertas de otros clubes, tus estadísticas de toda la carrera y los
## "momentos" de la temporada (derbis, pelea por el título, batacazos de
## copa, jugador del mes y titulares de la prensa).
## Todos los números están en datos/carrera.gd.

const K = preload("res://datos/carrera.gd")
const Cal = preload("res://datos/calendario.gd")
const LIGAS_INGLESAS := ["premier", "championship", "league_one"]
const COPAS_KO := ["fa_cup", "copa_liga"]
const MESES := ["enero", "febrero", "marzo", "abril", "mayo", "junio", "julio", "agosto",
	"septiembre", "octubre", "noviembre", "diciembre"]

var J  # el autoload Juego

## Confianza de la directiva en ti (0 a 100).
var confianza: float = K.CONFIANZA_INICIAL
## Tu fama como mánager (decide qué clubes te llaman).
var fama: float = 50.0
## Clubes que dirigiste: {club, desde, hasta, pj, g, e, p, gf, gc, salida}
var clubes: Array = []
## Récords: {gf, gc, rival, club, temporada}
var mejor_victoria: Dictionary = {}
var peor_derrota: Dictionary = {}
var racha: int = 0
var mejor_racha: int = 0
var racha_derrotas: int = 0
var derbis: Dictionary = {"g": 0, "e": 0, "p": 0}
var jugadores_mes: int = 0
var despidos: int = 0
## Titulares de la prensa (los más nuevos al final): {titular, tipo, dia, temporada}
## tipo: "oro", "bueno", "malo" o "neutro".
var noticias: Array = []
## Ofertas de trabajo: {club, liga, rep, objetivo, dinero}
var ofertas: Array = []
## Te despidieron y tienes que elegir un club nuevo.
var despedido: bool = false
## Lo que dijo la directiva al terminar la temporada: {grado, texto, bono}
var nota_temporada: Dictionary = {}
var _aviso_dado := false
var _titulo_asegurado := false
var _pos_tension := 0
var _despido_fin := false
var _mes := -1
var _foto_mes: Dictionary = {}
var _rondas_vistas: Dictionary = {}


func _init(juego) -> void:
	J = juego


# ================================================================ CLUBES

func nueva_carrera() -> void:
	clubes = []
	mejor_victoria = {}
	peor_derrota = {}
	racha = 0
	mejor_racha = 0
	racha_derrotas = 0
	derbis = {"g": 0, "e": 0, "p": 0}
	jugadores_mes = 0
	despidos = 0
	noticias = []
	ofertas = []
	despedido = false
	nota_temporada = {}
	fama = clampf(_rep(J.nombre_club) - K.FAMA_INICIAL_MENOS, 20.0, 95.0)
	llegar_a(J.nombre_club)


## Empiezas a dirigir un club.
func llegar_a(club: String) -> void:
	# Si llegas al terminar la temporada, empiezas en la siguiente.
	var desde: int = J.temporada + (1 if J.temporada_terminada() else 0)
	clubes.append({"club": club, "desde": desde, "hasta": desde,
		"pj": 0, "g": 0, "e": 0, "p": 0, "gf": 0, "gc": 0, "salida": ""})
	confianza = K.CONFIANZA_INICIAL
	_aviso_dado = false
	_titulo_asegurado = false
	racha = 0
	racha_derrotas = 0


func actual() -> Dictionary:
	if clubes.is_empty() or clubes[-1].club != J.nombre_club:
		llegar_a(J.nombre_club)
	return clubes[-1]


## Si creaste tu propio club, eres el dueño: nadie te despide ni te llama.
func eres_dueno() -> bool:
	return J.datos_club(J.nombre_club).is_empty()


func _rep(club: String) -> float:
	return float(J.mercado.info_club(club).rep)


## Totales de toda la carrera.
func totales() -> Dictionary:
	var t := {"pj": 0, "g": 0, "e": 0, "p": 0, "gf": 0, "gc": 0}
	for c in clubes:
		for k in t:
			t[k] += int(c[k])
	return t


func es_derbi(a: String, b: String) -> bool:
	for d in K.DERBIS:
		if (d[0] == a and d[1] == b) or (d[0] == b and d[1] == a):
			return true
	return false


## Puntos que la directiva espera de un partido contra "rival".
func puntos_esperados(rival: String, local: bool) -> float:
	var x := K.PUNTOS_BASE + K.PUNTOS_POR_FAMA * (_rep(J.nombre_club) - _rep(rival)) \
		+ (K.PUNTOS_LOCALIA if local else -K.PUNTOS_LOCALIA)
	return clampf(x, 0.3, 2.6)


# ================================================================ TEMPORADA

func empezar_temporada() -> void:
	confianza = maxf(confianza, K.CONFIANZA_MINIMA_TEMPORADA)
	_aviso_dado = false
	_titulo_asegurado = false
	_pos_tension = 0
	_despido_fin = false
	nota_temporada = {}
	_rondas_vistas = {}
	_foto_mes = {}
	_mes = int(Cal.fecha(J.temp.dia_actual()).mes)
	actual().hasta = J.temporada


## Después de cada partido de tu club. "r": lo que devuelve
## Juego.jugar_partido_rapido(). Agrega titulares y puede despedirte.
func despues_del_partido(r: Dictionary) -> void:
	var c := actual()
	var gf := int(r.goles_tuyos)
	var gc := int(r.goles_rival)
	var rival := str(r.rival)
	var comp := str(r.get("comp", ""))
	c.pj += 1
	c.gf += gf
	c.gc += gc
	var pts := 1
	if gf > gc:
		c.g += 1
		pts = 3
		racha += 1
		racha_derrotas = 0
		mejor_racha = maxi(mejor_racha, racha)
	elif gf == gc:
		c.e += 1
		racha = 0
		racha_derrotas = 0
	else:
		c.p += 1
		pts = 0
		racha = 0
		racha_derrotas += 1
	var registro := {"gf": gf, "gc": gc, "rival": rival, "club": J.nombre_club, "temporada": J.temporada}
	if gf > gc and (mejor_victoria.is_empty() or gf - gc > int(mejor_victoria.gf) - int(mejor_victoria.gc)
			or (gf - gc == int(mejor_victoria.gf) - int(mejor_victoria.gc) and gf > int(mejor_victoria.gf))):
		mejor_victoria = registro
	if gc > gf and (peor_derrota.is_empty() or gc - gf > int(peor_derrota.gc) - int(peor_derrota.gf)):
		peor_derrota = registro
	var derbi := es_derbi(J.nombre_club, rival)
	if derbi:
		derbis["g" if gf > gc else ("e" if gf == gc else "p")] += 1
	# La directiva compara con lo que esperaba.
	var cambio := (pts - puntos_esperados(rival, bool(r.local))) * K.CONFIANZA_POR_PUNTO
	if derbi:
		cambio *= K.FACTOR_DERBI
	var titular := _titular_partido(r, gf, gc, rival, derbi)
	var copa := _revisar_copas()
	cambio += float(copa.get("confianza", 0.0))
	if copa.has("titular") and (titular.is_empty() or titular[1] != "oro"):
		titular = copa.titular
	if comp == J.liga_id:
		cambio += _cambio_por_tabla()
	if not eres_dueno():
		cambio += (K.CONFIANZA_INICIAL - confianza) * K.CONFIANZA_REGRESO
		# La afición enojada presiona a la directiva (y la feliz la calma).
		cambio += J.estadio.efecto_directiva()
		confianza = clampf(confianza + cambio, 0.0, 100.0)
	if not titular.is_empty():
		_noticia(titular[0], titular[1])
	if comp == J.liga_id:
		_tension()
	_revisar_mes()
	_revisar_directiva()


func _titular_partido(r: Dictionary, gf: int, gc: int, rival: String, derbi: bool) -> Array:
	var yo: String = J.nombre_club
	var comp := str(r.get("comp", ""))
	var c: Dictionary = J.temp.copas.get(comp, {})
	if not c.is_empty() and str(c.get("campeon", "")) == yo:
		return ["¡%s, CAMPEÓN DE LA %s!" % [yo.to_upper(), J.temp.nombre_comp(comp).to_upper()], "oro"]
	if derbi:
		if gf > gc:
			return [_uno(["¡El derbi es nuestro! %s %d-%d %s", "Fiesta en la ciudad: %s gana el derbi %d-%d ante %s"]) % [yo, gf, gc, rival], "bueno"]
		if gf < gc:
			return [_uno(["Derbi perdido: %s cae %d-%d ante %s", "Noche negra: %s pierde el derbi %d-%d con %s"]) % [yo, gf, gc, rival], "malo"]
		return ["Derbi sin ganador: %s %d-%d %s" % [yo, gf, gc, rival], "neutro"]
	if gf - gc >= 4:
		return [_uno(["¡Goleada! %s aplasta %d-%d a %s", "Exhibición de %s: %d-%d a %s"]) % [yo, gf, gc, rival], "bueno"]
	if gc - gf >= 4:
		return [_uno(["Humillación: %s pierde %d-%d con %s", "Noche para olvidar: %s cae %d-%d ante %s"]) % [yo, gf, gc, rival], "malo"]
	if racha in [5, 8, 12]:
		return ["Imparables: %s suma %d victorias seguidas" % [yo, racha], "bueno"]
	if racha_derrotas in [4, 6]:
		return ["Crisis en %s: %d derrotas seguidas" % [yo, racha_derrotas], "malo"]
	return []


func nombre_liga(id: String) -> String:
	match id:
		"ext_league_two":
			return "Liga Dos"
		"ext_national":
			return "Liga Nacional"
	return str(J.liga(id).nombre)


func _uno(opciones: Array) -> String:
	return str(opciones[randi() % opciones.size()])


## Copas (FA y Copa de la Liga): tus eliminatorias contra clubes de otra
## división y los batacazos de los demás. Devuelve {titular, confianza}.
func _revisar_copas() -> Dictionary:
	var yo: String = J.nombre_club
	var res := {}
	for comp in COPAS_KO:
		var c: Dictionary = J.temp.copas.get(comp, {})
		if c.is_empty():
			continue
		var hist: Array = c.get("historial", [])
		var desde := int(_rondas_vistas.get(comp, 0))
		_rondas_vistas[comp] = hist.size()
		for i in range(desde, hist.size()):
			var mejor := []
			var mayor := 1
			for p in hist[i].partidos:
				var g := str(p[4])
				var perdedor := str(p[1]) if g == str(p[0]) else str(p[0])
				var salto: int = J.temp._nivel_liga(g) - J.temp._nivel_liga(perdedor)
				if g == yo and salto >= 1:
					res = {"titular": ["¡Matagigantes! %s elimina a %s de la %s" % [yo, perdedor, J.temp.nombre_comp(comp)], "bueno"],
						"confianza": 3.0}
				elif perdedor == yo and salto >= 1:
					res = {"titular": ["Batacazo: %s queda fuera de la %s ante %s" % [yo, J.temp.nombre_comp(comp), g], "malo"],
						"confianza": K.CONFIANZA_BATACAZO}
				elif salto > mayor and J.temp._nivel_liga(perdedor) > 0:
					mayor = salto
					mejor = [g, perdedor]
			if not mejor.is_empty():
				_noticia("Sorpresa en la %s: %s (%s) elimina a %s" % [J.temp.nombre_comp(comp), mejor[0],
					nombre_liga(J.liga_de_club(mejor[0])), mejor[1]], "neutro")
	return res


## Cada partido de liga desde la jornada 6: la directiva mira la tabla.
func _cambio_por_tabla() -> float:
	var fila: Dictionary = J.tabla.get(J.nombre_club, {})
	if int(fila.get("pj", 0)) < 6:
		return 0.0
	var dif: int = J.posicion_actual() - int(J.objetivo().puesto)
	if dif > 0:
		return K.CONFIANZA_POR_PUESTO * mini(dif, 6)
	return K.CONFIANZA_EN_OBJETIVO


## En las últimas 6 jornadas: pelea por el título, el ascenso o la salvación.
func _tension() -> void:
	var filas: Array = J.tabla_ordenada()
	var total := filas.size()
	if total < 4:
		return
	var yo: String = J.nombre_club
	var pos := filas.map(func(f): return f.nombre).find(yo) + 1
	if pos <= 0:
		return
	var pts := int(filas[pos - 1].pts)
	var quedan: int = J.total_jornadas() - int(filas[pos - 1].pj)
	if quedan > 6 or quedan <= 0:
		return
	# Solo cuando entra la recta final, a 3 del final, el último día o si
	# cambias de puesto (así la prensa no repite lo mismo cada semana).
	if not (quedan in [6, 3, 1] or pos != _pos_tension):
		return
	_pos_tension = pos
	var max_pts := 3 * quedan
	var final_ := "a falta de %d jornadas" % quedan if quedan > 1 else "antes de la ÚLTIMA JORNADA"
	var liga: String = J.liga_id
	# Título
	if pos == 1:
		var ventaja := pts - int(filas[1].pts)
		if ventaja > max_pts:
			if not _titulo_asegurado:
				_titulo_asegurado = true
				_noticia("¡%s ya es campeón de la %s %s!" % [yo, J.nombre_division(), final_], "oro")
			return
		_noticia("Pelea por el título: %s le saca %d punto%s a %s %s" % [yo, ventaja, "" if ventaja == 1 else "s",
			filas[1].nombre, final_], "bueno")
		return
	var al_lider := int(filas[0].pts) - pts
	if al_lider <= max_pts and pos <= 4:
		_noticia("Persecución: %s, a %d del líder %s %s" % [yo, al_lider, filas[0].nombre, final_], "neutro")
		return
	if liga in ["championship", "league_one"] and pos <= 10:
		var meta := 2 if pos > 2 else 6
		var falta := int(filas[meta - 1].pts) - pts
		if pos <= 2:
			_noticia("Ascenso directo a la vista: %s es %dº %s" % [yo, pos, final_], "bueno")
			return
		if falta <= max_pts:
			_noticia("Pelea por el %s: %s, a %d punto%s del %dº %s" % ["ascenso directo" if meta == 2 else "play-off",
				yo, maxi(0, falta), "" if falta == 1 else "s", meta, final_], "neutro")
			return
	var bajan := 4 if liga == "league_one" else 3
	var zona := total - bajan + 1
	if pos >= zona - 3:
		var salvado := int(filas[zona - 2].pts)
		var abajo := int(filas[zona - 1].pts)
		if pos >= zona:
			_noticia("Pelea por no descender: %s está a %d de la salvación %s" % [yo, salvado - pts, final_], "malo")
		else:
			_noticia("Mirando abajo: %s le saca %d al descenso %s" % [yo, pts - abajo, final_], "neutro")


## Jugador del mes de tu liga (cuando cambia el mes).
func _revisar_mes() -> void:
	var mes := int(Cal.fecha(J.temp.dia_actual()).mes)
	if _mes < 0:
		_mes = mes
		_foto_mes = _foto()
		return
	if mes == _mes:
		return
	var de_la_liga := {}
	for club in J.clubes_de_la_liga():
		de_la_liga[club] = true
	var mejor := {}
	var mejor_puntaje := -1.0
	for id in J.estadisticas:
		var f: Dictionary = J.estadisticas[id]
		if not de_la_liga.has(f.club):
			continue
		var antes: Array = _foto_mes.get(id, [0, 0.0, 0, 0])
		var pj := int(f.pj) - int(antes[0])
		if pj < 2:
			continue
		var goles := int(f.goles) - int(antes[2])
		var asist := int(f.asistencias) - int(antes[3])
		var puntaje := (float(f.nota_total) - float(antes[1])) / pj + 0.08 * goles + 0.05 * asist
		if puntaje > mejor_puntaje:
			mejor_puntaje = puntaje
			mejor = {"nombre": f.nombre, "club": f.club, "goles": goles, "nota": (float(f.nota_total) - float(antes[1])) / pj}
	if not mejor.is_empty():
		var tuyo: bool = mejor.club == J.nombre_club
		if tuyo:
			jugadores_mes += 1
		var detalle := "nota %.1f" % float(mejor.nota)
		if int(mejor.goles) > 0:
			detalle += ", %d gol%s" % [mejor.goles, "" if int(mejor.goles) == 1 else "es"]
		_noticia("Jugador del mes de %s: %s (%s), %s" % [MESES[_mes - 1], mejor.nombre, mejor.club, detalle],
			"oro" if tuyo else "neutro")
	_mes = mes
	_foto_mes = _foto()


func _foto() -> Dictionary:
	var foto := {}
	for id in J.estadisticas:
		var f: Dictionary = J.estadisticas[id]
		foto[id] = [int(f.pj), float(f.nota_total), int(f.goles), int(f.asistencias)]
	return foto


## Aviso de la directiva y despido a mitad de temporada.
func _revisar_directiva() -> void:
	if eres_dueno() or despedido or J.temporada_terminada():
		return
	if confianza < K.CONFIANZA_AVISO and not _aviso_dado:
		_aviso_dado = true
		_noticia("La directiva de %s pierde la paciencia con su mánager" % J.nombre_club, "malo")
	var jugados := int(J.tabla.get(J.nombre_club, {}).get("pj", 0))
	# En las últimas jornadas la directiva espera al final de la temporada.
	if confianza < K.CONFIANZA_DESPIDO and jugados >= K.JORNADA_MINIMA_DESPIDO \
			and jugados <= J.total_jornadas() - K.JORNADAS_SIN_DESPIDO:
		_despedir()


func _despedir() -> void:
	despedido = true
	despidos += 1
	fama = clampf(fama + K.FAMA_DESPIDO, 20.0, 99.0)
	actual().salida = "Despedido"
	actual().hasta = J.temporada
	_noticia("%s despide a su mánager" % J.nombre_club, "malo")
	ofertas = _ofertas_despedido()


# ================================================================ FIN DE TEMPORADA

## Antes de pagar el presupuesto: la directiva juzga la temporada y suma
## (o resta) un bono. "sube"/"baja": si tu club cambia de división.
func evaluar_temporada(pos: int, obj: Dictionary, sube: bool, baja: bool) -> Dictionary:
	var grado := "fracaso"
	var puesto := int(obj.puesto)
	if baja:
		grado = "fracaso"
	elif pos == 1 or (sube and not obj.get("ascenso", false)) or pos <= puesto - 4:
		grado = "superado"
	elif pos <= puesto or sube:
		grado = "cumplido"
	elif pos <= puesto + 3 and not obj.get("ascenso", false):
		grado = "fallado"
	elif obj.get("ascenso", false) and pos <= 6:
		grado = "fallado"
	var v: Array = K.NOTA_TEMPORADA[grado]
	var textos := {"superado": "¡La directiva está encantada: superaste el objetivo!",
		"cumplido": "La directiva está conforme: cumpliste el objetivo.",
		"fallado": "La directiva está decepcionada: no cumpliste el objetivo.",
		"fracaso": "La directiva está furiosa: la temporada fue un fracaso."}
	var bono := 0
	var club: String = J.nombre_club
	if not eres_dueno():
		confianza = clampf(confianza + float(v[0]), 0.0, 100.0)
		var eco: Dictionary = J.mercado.economia_liga(J.liga_id)
		var base := int(eco.get("base", 0)) + int(J.mercado.ingreso_comercial(club))
		bono = int(roundi(base * float(v[1]) / 10000.0) * 10000)
		if bono != 0:
			J.mercado.sumar_premio(club, "Bono de la directiva" if bono > 0 else "Castigo de la directiva", bono)
	fama += float(v[2])
	if pos == 1:
		fama += float(K.FAMA_TITULO.get(J.liga_id, 2.0))
	for comp in ["fa_cup", "copa_liga", "champions"]:
		if str(J.temp.copas.get(comp, {}).get("campeon", "")) == club:
			fama += float(K.FAMA_TITULO[comp])
	if sube:
		fama += K.FAMA_ASCENSO
	fama = clampf(fama, 20.0, 99.0)
	nota_temporada = {"grado": grado, "texto": textos[grado], "bono": bono}
	# Solo despiden al final si la temporada salió mal.
	_despido_fin = not eres_dueno() and confianza < K.CONFIANZA_DESPIDO_FIN and grado in ["fallado", "fracaso"]
	actual().hasta = J.temporada
	return nota_temporada


## Después de los ascensos y descensos: despido u ofertas de otros clubes.
func despues_de_movimientos() -> void:
	ofertas = []
	if eres_dueno() or despedido:
		return
	if _despido_fin:
		_despedir()
		nota_temporada["despedido"] = true
		return
	if str(nota_temporada.get("grado", "")) in ["superado", "cumplido"]:
		ofertas = _ofertas_mejores(nota_temporada.grado == "superado")
		if not ofertas.is_empty():
			_noticia("%d club%s quiere%s fichar al mánager de %s" % [ofertas.size(), "" if ofertas.size() == 1 else "es",
				"" if ofertas.size() == 1 else "n", J.nombre_club], "bueno")


func _candidatos() -> Array:
	var lista := []
	for id in LIGAS_INGLESAS:
		for club in J.clubes_de(id):
			if club != J.nombre_club and not J.datos_club(club).is_empty():
				lista.append({"club": club, "liga": id, "rep": _rep(club)})
	return lista


func _oferta(c: Dictionary) -> Dictionary:
	return {"club": c.club, "liga": c.liga, "rep": c.rep, "objetivo": str(J.objetivo(c.club).texto),
		"dinero": int(J.mercado.dinero_de(c.club))}


func _ofertas_mejores(superado: bool) -> Array:
	var desde := _rep(J.nombre_club) + K.OFERTA_MEJOR_MIN
	var hasta := fama + K.OFERTA_MEJOR_MAX
	var lista := _candidatos().filter(func(c): return c.rep >= desde and c.rep <= hasta)
	lista.shuffle()
	var maximo := 3 if superado else 2
	var r := []
	for c in lista:
		if r.size() < maximo and randf() < K.PROB_OFERTA:
			r.append(_oferta(c))
	r.sort_custom(func(a, b): return a.rep > b.rep)
	return r


func _ofertas_despedido() -> Array:
	var meta := fama - K.OFERTA_DESPEDIDO_DEBAJO
	var lista := _candidatos().filter(func(c): return c.rep <= fama)
	if lista.size() < 3:
		lista = _candidatos()
	lista.sort_custom(func(a, b): return absf(a.rep - meta) < absf(b.rep - meta))
	lista = lista.slice(0, 8)
	lista.shuffle()
	var r := lista.slice(0, 3).map(func(c): return _oferta(c))
	r.sort_custom(func(a, b): return a.rep > b.rep)
	return r


## Aceptas una oferta: cambias de club.
func aceptar_oferta(club: String) -> void:
	var antes: String = J.nombre_club
	if not despedido:
		actual().salida = "Se fue a %s" % club
	ofertas = []
	despedido = false
	J.cambiar_de_club(club)
	_noticia("%s ficha al ex mánager de %s" % [club, antes], "bueno")


func rechazar_ofertas() -> void:
	ofertas = []


func _noticia(titular: String, tipo: String) -> void:
	noticias.append({"titular": titular, "tipo": tipo, "dia": J.temp.dia_actual(), "temporada": J.temporada})
	if noticias.size() > 40:
		noticias = noticias.slice(noticias.size() - 40)


## Lo que se juega en tu próximo partido (una línea corta, o "").
func etiqueta_partido(p: Dictionary) -> String:
	if p.is_empty():
		return ""
	var rival := str(p.rival)
	if es_derbi(J.nombre_club, rival):
		return "DERBI"
	if str(p.get("comp", "")) in COPAS_KO:
		var salto: int = J.temp._nivel_liga(J.nombre_club) - J.temp._nivel_liga(rival)
		if salto >= 1:
			return "¡A DAR LA SORPRESA!"
		if salto <= -1:
			return "CUIDADO CON EL BATACAZO"
	var fila: Dictionary = J.tabla.get(J.nombre_club, {})
	if str(p.get("comp", "")) == J.liga_id and J.total_jornadas() - int(fila.get("pj", 0)) == 1:
		return "ÚLTIMA JORNADA"
	return ""


# ================================================================ GUARDAR

func guardar() -> Dictionary:
	return {"confianza": confianza, "fama": fama, "clubes": clubes, "mejor_victoria": mejor_victoria,
		"peor_derrota": peor_derrota, "racha": racha, "mejor_racha": mejor_racha, "racha_derrotas": racha_derrotas,
		"derbis": derbis, "jugadores_mes": jugadores_mes, "despidos": despidos, "noticias": noticias,
		"ofertas": ofertas, "despedido": despedido, "nota_temporada": nota_temporada,
		"aviso_dado": _aviso_dado, "titulo_asegurado": _titulo_asegurado, "despido_fin": _despido_fin,
		"mes": _mes, "foto_mes": _foto_mes, "rondas_vistas": _rondas_vistas}


func cargar(d) -> void:
	if typeof(d) != TYPE_DICTIONARY or d.is_empty():
		_desde_partida_vieja()
		return
	confianza = float(d.get("confianza", K.CONFIANZA_INICIAL))
	fama = float(d.get("fama", 50.0))
	clubes = []
	for c in d.get("clubes", []):
		var x := {"club": str(c.club), "salida": str(c.get("salida", ""))}
		for k in ["desde", "hasta", "pj", "g", "e", "p", "gf", "gc"]:
			x[k] = int(c.get(k, 0))
		clubes.append(x)
	mejor_victoria = _registro(d.get("mejor_victoria", {}))
	peor_derrota = _registro(d.get("peor_derrota", {}))
	racha = int(d.get("racha", 0))
	mejor_racha = int(d.get("mejor_racha", 0))
	racha_derrotas = int(d.get("racha_derrotas", 0))
	var de: Dictionary = d.get("derbis", {})
	derbis = {"g": int(de.get("g", 0)), "e": int(de.get("e", 0)), "p": int(de.get("p", 0))}
	jugadores_mes = int(d.get("jugadores_mes", 0))
	despidos = int(d.get("despidos", 0))
	noticias = []
	for n in d.get("noticias", []):
		noticias.append({"titular": str(n.titular), "tipo": str(n.get("tipo", "neutro")),
			"dia": int(n.get("dia", 0)), "temporada": int(n.get("temporada", 1))})
	ofertas = []
	for o in d.get("ofertas", []):
		ofertas.append({"club": str(o.club), "liga": str(o.liga), "rep": float(o.rep),
			"objetivo": str(o.objetivo), "dinero": int(o.dinero)})
	despedido = bool(d.get("despedido", false))
	nota_temporada = d.get("nota_temporada", {}) if typeof(d.get("nota_temporada")) == TYPE_DICTIONARY else {}
	if nota_temporada.has("bono"):
		nota_temporada.bono = int(nota_temporada.bono)
	_aviso_dado = bool(d.get("aviso_dado", false))
	_titulo_asegurado = bool(d.get("titulo_asegurado", false))
	_despido_fin = bool(d.get("despido_fin", false))
	_mes = int(d.get("mes", -1))
	_foto_mes = {}
	var fm = d.get("foto_mes", {})
	if typeof(fm) == TYPE_DICTIONARY:
		for id in fm:
			var a: Array = fm[id]
			_foto_mes[str(id)] = [int(a[0]), float(a[1]), int(a[2]), int(a[3])]
	_rondas_vistas = {}
	for k in d.get("rondas_vistas", {}):
		_rondas_vistas[str(k)] = int(d.rondas_vistas[k])
	if clubes.is_empty():
		llegar_a(J.nombre_club)


func _registro(r) -> Dictionary:
	if typeof(r) != TYPE_DICTIONARY or r.is_empty():
		return {}
	return {"gf": int(r.gf), "gc": int(r.gc), "rival": str(r.rival), "club": str(r.club), "temporada": int(r.temporada)}


## Partidas de antes de esta versión: se arma la carrera con lo que hay
## (tu club desde la temporada 1 y los partidos de esta temporada).
func _desde_partida_vieja() -> void:
	nueva_carrera()
	var c: Dictionary = clubes[-1]
	c.desde = 1
	c.hasta = J.temporada
	for r in J.resultados:
		var gf := int(r.gf)
		var gc := int(r.gc)
		c.pj += 1
		c.gf += gf
		c.gc += gc
		c["g" if gf > gc else ("e" if gf == gc else "p")] += 1
	_mes = -1
	# Las copas ya jugadas no generan titulares viejos.
	for comp in COPAS_KO:
		_rondas_vistas[comp] = J.temp.copas.get(comp, {}).get("historial", []).size()
