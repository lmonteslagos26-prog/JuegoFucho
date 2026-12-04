extends RefCounted
## EL MERCADO DE FICHAJES Y EL DINERO DE LOS CLUBES.
## Lo usa Juego (scripts/juego.gd) como "Juego.mercado". Aquí está:
##  - El resto del mundo: clubes de otras ligas (datos/mundo.gd) con jugadores
##    que se pueden fichar y que fichan a los tuyos.
##  - El valor de cada jugador, su sueldo y su contrato.
##  - Las ventanas de fichajes (verano y enero).
##  - Las negociaciones: ofertas al club, contraofertas y el contrato del jugador.
##  - Lo que hacen los clubes de la IA: comprar lo que les falta, vender lo
##    que les sobra, ceder juveniles, renovar o dejar ir a sus jugadores.
##  - El presupuesto que da la directiva al terminar la temporada.
## Todos los números que se pueden afinar están en datos/economia.gd.

const E = preload("res://datos/economia.gd")
const Mundo = preload("res://datos/mundo.gd")
const A = preload("res://datos/ajustes.gd")
const PUESTOS := ["POR", "DEF", "MED", "DEL"]
const PUESTOS_DETALLE := {"POR": ["POR"], "DEF": ["LD", "LI", "DFC", "DFC"],
	"MED": ["MCD", "MC", "MCO"], "DEL": ["ED", "EI", "DC"]}

var J  # el autoload Juego

# --- Lo que se guarda con la partida ---
## Presupuesto de fichajes de cada club de la IA (el tuyo es Juego.dinero).
var presupuestos: Dictionary = {}
## Reputación (fama) de los clubes de las ligas jugables: nombre -> número.
var reputaciones: Dictionary = {}
## Límite de sueldos por semana de cada club: nombre -> [límite, reputación de ese momento]
var limites: Dictionary = {}
## Ofertas de otros clubes por tus jugadores:
## {id, club, monto, maximo, jornada, contraofertada}
var ofertas: Array = []
## Traspasos y movimientos: {temporada, jornada, tipo, id, nombre, pos, media,
## edad, desde, hacia, monto}. tipo: traspaso, libre, cesion, vuelta, sale_libre
var noticias: Array = []
## Intentos fallidos en esta ventana: "club|id" o "jugador|id" -> número
var negociaciones: Dictionary = {}
## Traspasos ya acordados con el club (falta el contrato): id -> monto
var acuerdos: Dictionary = {}
## Fichajes hechos por cada club en esta ventana.
var fichajes_ventana: Dictionary = {}
## Premios extra (copas, Champions...) que se pagan al final de la temporada:
## {club, concepto, monto}. Ver sumar_premio().
var premios_extra: Array = []
## Tu temporada en el mercado: {gastado, ingresado}
var balance: Dictionary = {"gastado": 0, "ingresado": 0}
## Lo que pasó al terminar la temporada (para el resumen).
var ultimo_cierre: Dictionary = {}
## Sueldos pagados en esta temporada por cada club (se descuentan al cerrarla).
var sueldos_temporada: Dictionary = {}

# --- No se guarda ---
## Avisos para mostrar después de jugar una jornada.
var avisos: Array = []
## Solo para pruebas: la IA también maneja tu club.
var ia_controla_tu_club := false

## Jugadores libres al empezar una carrera.
const LIBRES_INICIALES := 25

var _clubes_ext: Dictionary = {}
var _ligas_ext: Dictionary = {}
var _liga_de_club: Dictionary = {}
var _cache_info: Dictionary = {}
var _por_puesto: Dictionary = {}


func _init(juego) -> void:
	J = juego


# ================================================================ EL MUNDO

## Clubes de otras ligas, desde datos/mundo.gd. La League Two cambia de
## clubes con la League One (ascensos y descensos): ver Juego.miembros.
func _cargar_datos_mundo() -> void:
	if not _clubes_ext.is_empty():
		return
	for l in Mundo.LIGAS:
		_ligas_ext[l.id] = l
		for nombre in J.clubes_de(l.id):
			var d: Dictionary = J.datos_club(nombre)
			var historica := float(d.get("reputacion", 40))
			var nivel := float(d.get("nivel", 0.0)) if str(d.get("liga_original", "")) == l.id else 0.0
			if J.niveles_ext.has(nombre):
				nivel = float(J.niveles_ext[nombre])
			if nivel <= 0.0:
				nivel = 58.0
			_clubes_ext[nombre] = {"nombre": nombre, "corto": str(d.get("corto", nombre.left(3).to_upper())),
				"rep": float(reputaciones.get(nombre, historica)), "nivel": nivel,
				"liga": l.id, "liga_nombre": l.nombre, "exterior": true}


## Después de ascensos y descensos: los clubes de afuera cambiaron.
func recargar_mundo() -> void:
	_clubes_ext = {}
	_ligas_ext = {}
	limpiar_cache()


func _liga_jugable(id_liga: String) -> bool:
	for l in J.ligas():
		if l.id == id_liga:
			return str(l.get("archivo", "")) != "" or l.clubes.any(func(c): return not c.get("jugadores", []).is_empty())
	return false


## Ligas jugables que tienen jugadores (hoy: la Premier) y la tuya.
func ligas_con_clubes() -> Array:
	var lista := []
	for l in J.ligas():
		if _liga_jugable(l.id) or l.id == J.liga_id:
			lista.append(l)
	return lista


## Todos los clubes que maneja la economía: [{liga, club}]
func clubes_de_ligas() -> Array:
	var lista := []
	for l in ligas_con_clubes():
		for n in J.clubes_de(l.id):
			lista.append({"liga": l.id, "club": n})
	return lista


func es_exterior(club: String) -> bool:
	_cargar_datos_mundo()
	return _clubes_ext.has(club)


func clubes_exteriores() -> Array:
	_cargar_datos_mundo()
	return _clubes_ext.values()


func liga_exterior(id_liga: String) -> Dictionary:
	_cargar_datos_mundo()
	return _ligas_ext.get(id_liga, {})


## Datos de un club cualquiera: {nombre, corto, rep, nivel, liga, liga_nombre, exterior}
func info_club(club: String) -> Dictionary:
	if _cache_info.has(club):
		return _cache_info[club]
	_cargar_datos_mundo()
	var info := {}
	if _clubes_ext.has(club):
		info = _clubes_ext[club].duplicate()
	elif club == "":
		info = {"nombre": "Sin club", "corto": "LIB", "rep": 40.0, "nivel": 60.0, "liga": "",
			"liga_nombre": "Libre", "exterior": false}
	else:
		var liga_id: String = J.liga_de_club(club)
		if liga_id == "":
			liga_id = J.liga_id
		var datos_club: Dictionary = J.datos_club(club)
		var liga: Dictionary = J.liga(liga_id)
		var rep_inicial := float(datos_club.get("reputacion", 30 + 10 * (5 - int(liga.get("nivel", 5)))))
		info = {"nombre": club, "corto": str(datos_club.get("corto", club.left(3).to_upper())),
			"rep": float(reputaciones.get(club, rep_inicial)), "nivel": J.media_once(club, liga_id),
			"liga": liga_id, "liga_nombre": str(liga.nombre), "exterior": false}
	_cache_info[club] = info
	return info


func limpiar_cache() -> void:
	_cache_info.clear()
	_cache_media_liga.clear()
	_por_puesto.clear()


func es_tu_club(club: String) -> bool:
	return club == J.nombre_club and not ia_controla_tu_club


# ================================================================ DINERO

func dinero_de(club: String) -> int:
	if club == J.nombre_club:
		return J.dinero
	return int(presupuestos.get(club, 0))


func sumar_dinero(club: String, monto: int) -> void:
	if club == "":
		return
	if club == J.nombre_club:
		J.dinero += monto
	else:
		presupuestos[club] = int(presupuestos.get(club, 0)) + monto


func economia_liga(id_liga: String) -> Dictionary:
	var ext := liga_exterior(id_liga)
	if not ext.is_empty():
		return {"base": 0, "merito": 0, "comercial": 0.0, "sueldos": float(ext.sueldos)}
	return J.liga(id_liga).get("economia", {"base": 0, "merito": 0, "comercial": 0.1, "sueldos": 0.1})


func factor_sueldos(id_liga: String) -> float:
	if id_liga == "":
		return 1.0
	return float(economia_liga(id_liga).get("sueldos", 1.0))


func factor_precio(id_liga: String) -> float:
	var ext := liga_exterior(id_liga)
	return float(ext.get("precio", 1.0)) if not ext.is_empty() else 1.0


## Límite de sueldos por semana que pone la directiva.
func limite_sueldos(club: String) -> int:
	var info := info_club(club)
	if limites.has(club):
		var l: Array = limites[club]
		return int(float(l[0]) * exp(E.LIMITE_SUELDOS_CURVA * (info.rep - float(l[1]))))
	return int(E.LIMITE_SUELDOS_BASE * exp(E.LIMITE_SUELDOS_CURVA * (info.rep - 60.0)) * factor_sueldos(info.liga))


## Al empezar la carrera: el límite de cada club es lo que ya paga + holgura.
func fijar_limites(solo_faltantes: bool = false) -> void:
	if not solo_faltantes:
		limites = {}
	limpiar_cache()
	for par in clubes_de_ligas():
		if limites.has(par.club):
			continue
		var masa := masa_salarial(par.club)
		if masa > 0:
			limites[par.club] = [int(masa * E.LIMITE_SUELDOS_HOLGURA), info_club(par.club).rep]


## Lo que el club paga hoy en sueldos por semana.
func masa_salarial(club: String) -> int:
	var info := info_club(club)
	var total := 0
	for j in J.plantilla(info.liga, club):
		total += int(j.get("salario", 0))
	return total


## Parte comercial del presupuesto anual (patrocinios, estadio, camisetas).
func ingreso_comercial(club: String) -> int:
	var info := info_club(club)
	return int(E.COMERCIAL_BASE * exp(E.COMERCIAL_CURVA * (info.rep - 60.0)) * float(economia_liga(info.liga).get("comercial", 1.0)))


## Para copas y Champions (más adelante): suma un premio que se paga al
## terminar la temporada junto con el presupuesto.
func sumar_premio(club: String, concepto: String, monto: int) -> void:
	premios_extra.append({"club": club, "concepto": concepto, "monto": monto})


## Presupuesto de fichajes que le daría la directiva a un club si termina en
## "puesto" de "total": [{concepto, monto}]
func presupuesto_por_puesto(club: String, puesto: int, total: int) -> Array:
	var info := info_club(club)
	var eco := economia_liga(info.liga)
	var partes := [
		{"concepto": "Derechos de TV", "monto": int(eco.get("base", 0))},
		{"concepto": "Premio por terminar %dº" % puesto, "monto": int(eco.get("merito", 0)) * maxi(0, total - puesto + 1)},
	]
	# Tu club: las entradas de tus partidos de local van aparte (pantalla Club).
	if club == J.nombre_club and not ia_controla_tu_club:
		partes.append({"concepto": "Patrocinios", "monto": J.estadio.patrocinios()})
		partes.append({"concepto": "Entradas del estadio", "monto": J.estadio.entradas_estimadas()})
	else:
		partes.append({"concepto": "Patrocinios y estadio", "monto": ingreso_comercial(club)})
	for p in premios_extra:
		if p.club == club:
			partes.append({"concepto": str(p.concepto), "monto": int(p.monto)})
	return partes


## Lo que paga el club en sueldos en una temporada con la plantilla actual.
func sueldos_anuales(club: String) -> int:
	return int(masa_salarial(club) * E.SEMANAS_POR_TEMPORADA)


## Fondo de sueldos de la directiva por temporada.
func fondo_sueldos(club: String) -> int:
	return int(limite_sueldos(club) * E.FONDO_SUELDOS * E.SEMANAS_POR_TEMPORADA)


## Balance de fin de temporada si el club termina en "puesto":
## ingresos, fondo de sueldos, sueldos, mantenimiento y tope de ahorro.
## "sueldos": los pagados en la temporada (-1 = estimar con la masa actual).
## Devuelve {partes: [{concepto, monto}], neto, retenido, final}.
func cierre_por_puesto(club: String, puesto: int, total: int, sueldos: int = -1) -> Dictionary:
	var partes := presupuesto_por_puesto(club, puesto, total)
	var ingresos := 0
	for p in partes:
		ingresos += int(p.monto)
	if sueldos < 0:
		sueldos = sueldos_anuales(club)
	partes.append({"concepto": "Fondo de sueldos de la directiva", "monto": fondo_sueldos(club)})
	partes.append({"concepto": "Sueldos pagados", "monto": -sueldos})
	var mant: int = J.instalaciones.mantenimiento(club)
	if mant > 0:
		partes.append({"concepto": "Mantenimiento de instalaciones", "monto": -mant})
	var neto := 0
	for p in partes:
		neto += int(p.monto)
	var tope := tope_ahorro(club, ingresos)
	var final_ := dinero_de(club) + neto
	var retenido := maxi(0, final_ - tope)
	if retenido > 0:
		partes.append({"concepto": "La directiva retiene lo que pasa del tope de ahorro", "monto": -retenido})
		neto -= retenido
		final_ -= retenido
	return {"partes": partes, "neto": neto, "retenido": retenido, "final": final_, "tope": tope}


## Máximo que puede tener un club en el presupuesto al cerrar la temporada.
func tope_ahorro(club: String, ingresos: int = -1) -> int:
	if ingresos < 0:
		ingresos = 0
		for p in presupuesto_por_puesto(club, 10, 20):
			ingresos += int(p.monto)
	return int(ingresos * E.TOPE_AHORRO)


static func redondear_dinero(x: float) -> int:
	var paso := 10_000.0
	if x >= 10_000_000:
		paso = 500_000.0
	elif x >= 1_000_000:
		paso = 100_000.0
	elif x >= 100_000:
		paso = 50_000.0
	return int(maxf(paso, roundf(x / paso) * paso))


static func redondear_sueldo(x: float) -> int:
	var paso := 500.0 if x < 20_000 else (1000.0 if x < 100_000 else 5000.0)
	return int(maxf(paso, roundf(x / paso) * paso))


# ================================================================ JUGADORES

func anios_contrato(j: Dictionary) -> int:
	return maxi(0, int(j.get("contrato", J.temporada)) - J.temporada)


## Año en que termina el contrato (la temporada 1 es 2026-27: termina en 2027).
func anio_fin_contrato(j: Dictionary) -> int:
	return J.anio_inicial() + int(j.get("contrato", J.temporada))


## Valor de mercado de un jugador.
func valor(j: Dictionary) -> int:
	var edad: int = j.edad
	var falta := maxf(0.0, float(j.potencial - j.media))
	var media_mercado: float = j.media + falta * float(E.PESO_POTENCIAL.get(edad, 0.6 if edad < 15 else 0.0))
	var v := E.VALOR_80 * exp(E.VALOR_CURVA * (media_mercado - 80.0))
	v *= float(E.FACTOR_EDAD.get(edad, E.FACTOR_EDAD_MINIMO if edad > 35 else 1.0))
	if j.pos == "POR":
		v *= E.FACTOR_PORTERO
	if str(j.get("club", "")) != "":
		var anios := anios_contrato(j)
		var fc: float = E.FACTOR_CONTRATO[clampi(anios, 0, E.FACTOR_CONTRATO.size() - 1)]
		if anios == 0 and es_enero():
			fc = E.FACTOR_CONTRATO_ENERO
		v *= fc * factor_precio(str(j.liga))
	return redondear_dinero(maxf(v, E.VALOR_MINIMO))


## Sueldo semanal normal de un jugador en un club (sin regatear).
func sueldo_base(j: Dictionary, club: String) -> int:
	var info := info_club(club)
	var s := E.SUELDO_70 * exp(E.SUELDO_CURVA * (j.media - 70.0))
	s *= float(E.FACTOR_SUELDO_EDAD.get(int(j.edad), 0.3 if j.edad < 16 else 1.0))
	s *= maxf(0.5, 0.8 + E.SUELDO_POR_REPUTACION * (info.rep - 60.0))
	s *= factor_sueldos(info.liga)
	return redondear_sueldo(maxf(s, E.SUELDO_MINIMO * factor_sueldos(info.liga)))


## Contratos y sueldos para todos al empezar una carrera.
func dar_contratos_iniciales() -> void:
	for j in J.jugadores.values():
		dar_contrato_inicial(j)


func dar_contrato_inicial(j: Dictionary) -> void:
	if true:
		if str(j.club) == "":
			j.salario = 0
			j.contrato = J.temporada
			return
		j.salario = redondear_sueldo(sueldo_base(j, j.club) * randf_range(0.85, 1.15))
		var anios := 0
		if j.edad <= 21:
			anios = randi_range(2, 4)
		elif j.edad <= 27:
			anios = randi_range(1, 4)
		elif j.edad <= 31:
			anios = randi_range(0, 3)
		else:
			anios = randi_range(0, 1)
		j.contrato = J.temporada + anios


func anios_por_edad(edad: int) -> int:
	for limite in E.ANIOS_CONTRATO:
		if edad <= limite:
			return E.ANIOS_CONTRATO[limite]
	return 2


## Número al azar fijo para un jugador durante una ventana (0 a 1): así el
## precio que pide un club no cambia cada vez que preguntas.
func _azar(j: Dictionary, sal: String) -> float:
	return float(hash("%s|%s|%s" % [j.id, ventana_id(), sal]) % 10007) / 10007.0


# ================================================================ VENTANAS

## Las ventanas siguen las fechas reales: verano hasta el 1 de septiembre
## y enero (del 1 de enero al 1 de febrero). Se cuentan en jornadas de tu liga.
func _fechas_tu_liga() -> Array:
	return J.temp.ligas.get(J.liga_id, {}).get("fechas", [])


func _dia_del_anio(mes: int, dia: int, anio_siguiente: bool) -> int:
	var C = J.Cal
	return C.dia([C.ANIO_BASE + (1 if anio_siguiente else 0), mes, dia]) + C.corrimiento(J.temporada)


## Última jornada de tu liga que se juega con el mercado de verano abierto.
func verano_hasta() -> int:
	var fechas := _fechas_tu_liga()
	if fechas.is_empty():
		return E.VERANO_HASTA_JORNADA
	var limite := _dia_del_anio(E.CIERRE_VERANO[0], E.CIERRE_VERANO[1], false)
	return maxi(1, fechas.filter(func(d): return int(d) <= limite).size())


func inicio_invierno() -> int:
	var fechas := _fechas_tu_liga()
	if fechas.is_empty():
		return int(J.total_jornadas() / 2.0) + 1
	var abre := _dia_del_anio(1, 1, true)
	for i in fechas.size():
		if int(fechas[i]) >= abre:
			return i + 1
	return fechas.size()


func fin_invierno() -> int:
	var fechas := _fechas_tu_liga()
	if fechas.is_empty():
		return inicio_invierno() + E.INVIERNO_DURACION - 1
	var cierra := _dia_del_anio(E.CIERRE_INVIERNO[0], E.CIERRE_INVIERNO[1], true)
	return maxi(inicio_invierno(), fechas.filter(func(d): return int(d) <= cierra).size())


## ¿Esa jornada (la próxima a jugar) cae dentro de una ventana?
func _jornada_en_ventana(jornada: int) -> bool:
	return jornada <= verano_hasta() or (jornada >= inicio_invierno() and jornada <= fin_invierno())


func ventana_abierta() -> bool:
	return not J.temporada_terminada() and _jornada_en_ventana(J.jornada)


func es_enero() -> bool:
	return J.jornada >= inicio_invierno()


func ventana_id() -> String:
	return "%d%s" % [J.temporada, "i" if es_enero() else "v"]


## Versión corta para el título de la sección Fichajes.
func texto_ventana_corto() -> String:
	if ventana_abierta():
		return "Mercado ABIERTO hasta la jornada %d" % (fin_invierno() if es_enero() else verano_hasta())
	if J.temporada_terminada() or J.jornada > fin_invierno():
		return "Mercado cerrado hasta el verano"
	return "Mercado cerrado: abre en la jornada %d" % inicio_invierno()


func texto_ventana() -> String:
	if J.temporada_terminada():
		return "Mercado cerrado: abre al empezar la próxima temporada."
	if ventana_abierta():
		if es_enero():
			return "Mercado de invierno ABIERTO: cierra después de la jornada %d." % fin_invierno()
		return "Mercado de verano ABIERTO: cierra después de la jornada %d." % verano_hasta()
	if J.jornada < inicio_invierno():
		return "Mercado cerrado: abre en enero (jornada %d). Los libres se pueden fichar siempre." % inicio_invierno()
	return "Mercado cerrado hasta el verano. Los libres se pueden fichar siempre."


# ================================================================ CARRERA

## Clubes nuevos en una partida vieja: su reputación y su dinero.
func nueva_carrera_clubes() -> void:
	recargar_mundo()
	_iniciar_clubes()


## Carrera nueva: presupuestos de la IA y reputaciones desde ligas.gd.
func nueva_carrera() -> void:
	# Los clubes de afuera de la carrera anterior (los que bajaron a la
	# League Two) no sirven para la nueva.
	recargar_mundo()
	presupuestos = {}
	reputaciones = {}
	limites = {}
	ofertas = []
	noticias = []
	negociaciones = {}
	acuerdos = {}
	fichajes_ventana = {}
	premios_extra = []
	balance = {"gastado": 0, "ingresado": 0}
	ultimo_cierre = {}
	sueldos_temporada = {}
	_iniciar_clubes()


func _iniciar_clubes() -> void:
	limpiar_cache()
	for l in J.ligas():
		for c in l.clubes:
			if not reputaciones.has(c.nombre):
				reputaciones[c.nombre] = float(c.get("reputacion", 30 + 10 * (5 - int(l.get("nivel", 5)))))
			if not presupuestos.has(c.nombre) and c.nombre != J.nombre_club:
				presupuestos[c.nombre] = int(c.get("dinero", 0))
	if not reputaciones.has(J.nombre_club):
		reputaciones[J.nombre_club] = 30.0
	_presupuestos_exteriores(1.0)
	limpiar_cache()


## Dinero de los clubes de afuera para esta ventana.
func _presupuestos_exteriores(parte: float) -> void:
	for c in clubes_exteriores():
		var liga := liga_exterior(c.liga)
		presupuestos[c.nombre] = int(1_500_000 * exp((c.rep - 55.0) * 0.09) * float(liga.riqueza) * parte)


## Puestos de los clubes de afuera (16 jugadores).
const META_EXTERIOR := {"POR": 2, "DEF": 5, "MED": 5, "DEL": 4}


## Crea los jugadores de los clubes de afuera (al empezar una carrera).
func crear_resto_del_mundo() -> void:
	_cargar_datos_mundo()
	completar_exteriores()
	# Siempre hay algunos jugadores sin club esperando una oportunidad.
	var clubes := clubes_exteriores()
	for i in LIBRES_INICIALES:
		var c: Dictionary = clubes.pick_random()
		var j := _generar_para_club(c, ["POR", "DEF", "DEF", "MED", "MED", "DEL", "DEL"].pick_random(), randi_range(24, 34))
		J.mover_jugador(j, "", "")
		j.salario = 0
		j.libre_desde = J.temporada


## Cada club de afuera llega a sus 16 jugadores (al empezar una carrera, o
## en partidas viejas que tenían 10).
func completar_exteriores() -> void:
	_cargar_datos_mundo()
	for c in clubes_exteriores():
		var lista: Array = J.plantilla_de(c.nombre)
		var cuantos := {}
		for j in lista:
			cuantos[j.pos] = int(cuantos.get(j.pos, 0)) + 1
		var nuevos := Mundo.JUGADORES_POR_CLUB - lista.size()
		var edades := [randi_range(17, 20), randi_range(17, 20), randi_range(18, 21), randi_range(19, 22),
			randi_range(22, 25), randi_range(22, 26), randi_range(23, 27), randi_range(24, 28),
			randi_range(24, 28), randi_range(25, 28), randi_range(26, 29), randi_range(27, 30),
			randi_range(28, 31), randi_range(29, 31), randi_range(30, 33), randi_range(31, 34)]
		edades.shuffle()
		for i in maxi(0, nuevos):
			var pos := "MED"
			var falta := -99
			for p in META_EXTERIOR:
				var f: int = META_EXTERIOR[p] - int(cuantos.get(p, 0))
				if f > falta:
					falta = f
					pos = p
			cuantos[pos] = int(cuantos.get(pos, 0)) + 1
			_generar_para_club(c, pos, edades[i % edades.size()])
		if nuevos > 0:
			J._indice_sucio = true


## Un jugador nuevo para un club de afuera, acorde a su nivel.
func _generar_para_club(c: Dictionary, pos: String, edad: int) -> Dictionary:
	var media := 0.0
	var potencial := 0.0
	if edad <= 21:
		# La mayoría de los juveniles llega a un poco menos que el nivel del
		# club; uno de cada muchos sale crack.
		media = c.nivel - randf_range(5.0, 13.0) + (edad - 17) * 1.5
		potencial = c.nivel - 3.0 + randfn(0.0, 3.5) + (c.rep - 75.0) * 0.05
		potencial = maxf(potencial, media + 3.0)
	elif edad <= 28:
		media = c.nivel - 1.0 + randfn(0.0, 2.5)
		potencial = media + maxf(0.0, 25.0 - edad) * 1.0 + randf_range(0.0, 1.5)
	else:
		media = c.nivel + randfn(-1.0, 2.0)
		potencial = media
	var m := clampi(roundi(media), A.MEDIA_MINIMA, 92)
	var p := clampi(roundi(potencial), m, 93)
	var liga := liga_exterior(c.liga)
	var j: Dictionary = J.crear_jugador(pos, PUESTOS_DETALLE[pos].pick_random(), edad, m, p,
		str(liga.get("apellidos", "mix")), c.liga, c.nombre)
	j.salario = redondear_sueldo(sueldo_base(j, c.nombre) * randf_range(0.85, 1.15))
	j.contrato = J.temporada + randi_range(0, 4)
	return j


# ================================================================ NEGOCIAR

## Qué tan poco le gusta al jugador ir a ese club (1 = nada en contra).
func reticencia(j: Dictionary, destino: String) -> float:
	var d := info_club(destino)
	var r := 1.0
	if str(j.club) != "":
		var o := info_club(j.club)
		r += maxf(0.0, o.rep - d.rep) / E.RETICENCIA_FAMA
	r += maxf(0.0, j.media - d.nivel - 2.0) / E.RETICENCIA_NIVEL
	# Las ligas que pagan fortunas atraen a los veteranos, no a los jóvenes.
	if factor_sueldos(d.liga) > 1.5:
		r += 0.45 if j.edad < 28 else -0.25
	return r


## Sueldo que pide un jugador para firmar (o renovar) con un club.
func exigencia_sueldo(j: Dictionary, destino: String) -> int:
	var r := reticencia(j, destino)
	var s := sueldo_base(j, destino) * maxf(1.0, r)
	# Lo que cobra hoy pesa, pero sin pasar de un 25% sobre lo normal
	# (si no, los sueldos subirían sin fin con cada traspaso).
	var tope := s * 1.25
	if str(j.club) == "":
		s *= E.EXTRA_SUELDO_LIBRE
	elif j.club == destino:
		# Renovar: los veteranos aceptan cobrar lo que valen hoy.
		if j.edad < 30:
			s = maxf(s, minf(j.salario, tope))
	elif factor_sueldos(info_club(destino).liga) >= factor_sueldos(str(j.liga)):
		# Si se va a una liga que paga igual o más, quiere ganar más que hoy.
		s = maxf(s, minf(j.salario * E.SUBA_AL_CAMBIAR, tope))
	return redondear_sueldo(s)


## Cuánto pide un club por su jugador (si "comprador" se lo quiere llevar).
func precio_pedido(j: Dictionary, comprador: String) -> int:
	if str(j.club) == "":
		return 0
	var base := float(valor(j))
	var v := base
	var vend := _datos_plantilla(j.club)
	var titular: bool = vend.titulares.has(j.id)
	var imp := E.IMPORTANCIA_SUPLENTE
	if vend.estrellas.has(j.id):
		imp = E.IMPORTANCIA_ESTRELLA
	elif titular:
		imp = E.IMPORTANCIA_TITULAR
	if j.get("transferible", false):
		imp = minf(imp, E.IMPORTANCIA_TRANSFERIBLE)
	v *= imp
	if j.edad <= 21 and j.potencial >= vend.nivel + 3:
		v *= E.EXTRA_JOVEN_PROMESA
	if titular and es_enero():
		v *= E.EXTRA_ENERO
	if titular and info_club(comprador).rep < vend.rep - 10.0:
		v *= E.EXTRA_CLUB_MAS_GRANDE
	if not es_exterior(j.club) and int(vend.cuantos.get(j.pos, 0)) <= int(E.MINIMO_POR_PUESTO.get(j.pos, 0)):
		v *= E.EXTRA_SIN_RECAMBIO
	v = minf(v, base * E.PRECIO_MAXIMO)
	v *= 0.95 + 0.15 * _azar(j, "precio")
	return redondear_dinero(v)


## Titulares, estrellas y cantidad por puesto de un club (se guarda un rato).
func _datos_plantilla(club: String) -> Dictionary:
	var clave := "plantilla|" + club
	if _cache_info.has(clave):
		return _cache_info[clave]
	var info := info_club(club)
	var lista: Array = J.plantilla(info.liga, club)
	var titulares := {}
	var estrellas := {}
	var cuantos := {}
	var ordenados := lista.duplicate()
	ordenados.sort_custom(func(a, b): return a.media > b.media)
	if info.exterior:
		for j in ordenados:
			if j.media >= info.nivel - 4:
				titulares[j.id] = true
	else:
		for j in J.titulares(club, info.liga):
			titulares[j.id] = true
	for i in mini(3, ordenados.size()):
		estrellas[ordenados[i].id] = true
	for j in lista:
		cuantos[j.pos] = int(cuantos.get(j.pos, 0)) + 1
	var datos := {"titulares": titulares, "estrellas": estrellas, "cuantos": cuantos,
		"rep": info.rep, "nivel": info.nivel, "cantidad": lista.size()}
	_cache_info[clave] = datos
	return datos


func _paso(x: int) -> int:
	return maxi(10_000, redondear_dinero(x * 0.05))


## Tu oferta a un club por un jugador. Devuelve
## {resultado: "acepta" | "contraoferta" | "rechaza" | "no", monto, texto}
func ofertar_traspaso(j: Dictionary, monto: int) -> Dictionary:
	if not ventana_abierta():
		return {"resultado": "no", "monto": 0, "texto": "El mercado está cerrado."}
	if j.get("cedido_de", "") != "":
		return {"resultado": "no", "monto": 0, "texto": "Está cedido: no se puede fichar ahora."}
	var clave: String = "club|" + j.id
	if int(negociaciones.get(clave, 0)) >= E.PACIENCIA:
		return {"resultado": "no", "monto": 0, "texto": "%s ya no quiere negociar contigo hasta la próxima ventana." % j.club}
	if monto > J.dinero:
		return {"resultado": "no", "monto": 0, "texto": "No tienes presupuesto para esa oferta."}
	if reticencia(j, J.nombre_club) > E.RETICENCIA_MAXIMA:
		return {"resultado": "no", "monto": 0, "texto": "%s no quiere jugar en tu club: le parece poco para su nivel." % j.nombre}
	var pide := precio_pedido(j, J.nombre_club)
	if monto >= pide:
		acuerdos[j.id] = monto
		return {"resultado": "acepta", "monto": monto,
			"texto": "¡%s acepta tu oferta de %s! Ahora negocia el contrato con el jugador." % [j.club, J.dinero_corto(monto)]}
	negociaciones[clave] = int(negociaciones.get(clave, 0)) + 1
	var quedan: int = E.PACIENCIA - int(negociaciones[clave])
	var aviso := "" if quedan > 0 else " Se cansaron: no negociarán más en esta ventana."
	if monto >= pide * E.CONTRAOFERTA_DESDE:
		return {"resultado": "contraoferta", "monto": pide,
			"texto": "%s rechaza, pero lo vende por %s.%s" % [j.club, J.dinero_corto(pide), aviso]}
	return {"resultado": "rechaza", "monto": 0,
		"texto": "%s rechaza: la oferta está muy lejos de lo que pide.%s" % [j.club, aviso]}


## Qué tipo de contrato le puedes ofrecer y qué pide. Devuelve
## {posible, texto, sueldo, anios}
func condiciones_contrato(j: Dictionary, tipo: String) -> Dictionary:
	var r := reticencia(j, J.nombre_club)
	if tipo == "renovacion":
		if r > E.RETICENCIA_MAXIMA + 0.1:
			return {"posible": false, "texto": "%s no quiere renovar: busca un club más grande." % j.nombre}
	elif r > E.RETICENCIA_MAXIMA:
		return {"posible": false, "texto": "%s no quiere jugar en tu club: le parece poco para su nivel." % j.nombre}
	if tipo == "traspaso" and not acuerdos.has(j.id):
		return {"posible": false, "texto": "Primero tienes que llegar a un acuerdo con su club."}
	if int(negociaciones.get("jugador|" + j.id, 0)) >= E.PACIENCIA:
		return {"posible": false, "texto": "%s se cansó de negociar. Prueba en la próxima ventana." % j.nombre}
	return {"posible": true, "texto": "", "sueldo": exigencia_sueldo(j, J.nombre_club), "anios": anios_por_edad(j.edad)}


## Le ofreces un contrato a un jugador. tipo: "traspaso", "libre" o "renovacion".
## Devuelve {resultado: "acepta" | "contraoferta" | "rechaza" | "no", sueldo, texto}
func ofertar_contrato(j: Dictionary, tipo: String, sueldo: int, anios: int) -> Dictionary:
	var c := condiciones_contrato(j, tipo)
	if not c.posible:
		return {"resultado": "no", "sueldo": 0, "texto": c.texto}
	if tipo == "traspaso" and not ventana_abierta():
		return {"resultado": "no", "sueldo": 0, "texto": "El mercado está cerrado."}
	var actual: int = int(j.salario) if j.club == J.nombre_club else 0
	if masa_salarial(J.nombre_club) - actual + sueldo > limite_sueldos(J.nombre_club):
		return {"resultado": "no", "sueldo": 0,
			"texto": "La directiva no lo aprueba: superarías el límite de sueldos (%s por semana)." % J.dinero_corto(limite_sueldos(J.nombre_club))}
	if tipo == "traspaso" and int(acuerdos[j.id]) > J.dinero:
		return {"resultado": "no", "sueldo": 0, "texto": "Ya no te alcanza el presupuesto para el traspaso."}
	var pide := float(c.sueldo)
	if j.edad >= 30 and anios == 1:
		pide *= 1.08
	if j.edad >= 31 and anios >= 3:
		pide *= 0.95
	if j.edad <= 23 and anios <= 2:
		pide *= 1.05
	if sueldo >= pide * (1.0 - E.TOLERANCIA_SUELDO * _azar(j, "sueldo")):
		_firmar(j, tipo, sueldo, anios)
		var texto := ""
		match tipo:
			"renovacion":
				texto = "%s renueva hasta %d." % [j.nombre, anio_fin_contrato(j)]
			_:
				texto = "¡%s es nuevo jugador de %s!" % [j.nombre, J.nombre_club]
		return {"resultado": "acepta", "sueldo": sueldo, "texto": texto}
	var clave: String = "jugador|" + j.id
	negociaciones[clave] = int(negociaciones.get(clave, 0)) + 1
	var aviso := "" if int(negociaciones[clave]) < E.PACIENCIA else " Se cansó: no negociará más por ahora."
	var pide_r := redondear_sueldo(pide)
	if sueldo >= pide * 0.85:
		return {"resultado": "contraoferta", "sueldo": pide_r,
			"texto": "%s quiere %s por semana con %d años de contrato.%s" % [j.nombre, J.dinero_corto(pide_r), anios, aviso]}
	return {"resultado": "rechaza", "sueldo": pide_r,
		"texto": "%s no acepta: esperaba bastante más.%s" % [j.nombre, aviso]}


func _firmar(j: Dictionary, tipo: String, sueldo: int, anios: int) -> void:
	match tipo:
		"renovacion":
			j.salario = sueldo
			j.contrato = J.temporada + anios
			negociaciones.erase("jugador|" + j.id)
		"libre":
			traspasar(j, J.nombre_club, 0, sueldo, anios)
		"traspaso":
			var monto: int = acuerdos[j.id]
			acuerdos.erase(j.id)
			traspasar(j, J.nombre_club, monto, sueldo, anios)


## Pides un jugador joven cedido hasta final de temporada (pagas su sueldo).
func pedir_cesion(j: Dictionary) -> Dictionary:
	if not ventana_abierta():
		return {"ok": false, "texto": "El mercado está cerrado."}
	if j.edad > E.EDAD_MAXIMA_CESION:
		return {"ok": false, "texto": "Solo se ceden jugadores de %d años o menos." % E.EDAD_MAXIMA_CESION}
	if j.get("cedido_de", "") != "" or str(j.club) == "":
		return {"ok": false, "texto": "Este jugador no se puede pedir cedido."}
	var vend := _datos_plantilla(j.club)
	if vend.titulares.has(j.id):
		return {"ok": false, "texto": "%s no cede a un titular." % j.club}
	if reticencia(j, J.nombre_club) > E.RETICENCIA_MAXIMA:
		return {"ok": false, "texto": "%s no quiere ir a tu club." % j.nombre}
	# El club lo cede si va a jugar: tiene que entrar en tu 11.
	var peor := 99
	var mio := _datos_plantilla(J.nombre_club)
	for t in J.titulares(J.nombre_club):
		if t.pos == j.pos:
			peor = mini(peor, int(t.media))
	if mio.titulares.is_empty():
		peor = 0
	if j.media < peor - 1:
		return {"ok": false, "texto": "%s no lo cede: en tu club no sería titular." % j.club}
	if masa_salarial(J.nombre_club) + int(j.salario) > limite_sueldos(J.nombre_club):
		return {"ok": false, "texto": "La directiva no lo aprueba: superarías el límite de sueldos."}
	_ceder(j, J.nombre_club)
	return {"ok": true, "texto": "¡%s llega cedido desde %s hasta final de temporada!" % [j.nombre, j.cedido_de]}


## Cedes a un jugador tuyo joven a un club de una liga menor para que juegue.
func ceder_tuyo(j: Dictionary) -> Dictionary:
	if not ventana_abierta():
		return {"ok": false, "texto": "El mercado está cerrado."}
	if j.edad > E.EDAD_MAXIMA_CESION:
		return {"ok": false, "texto": "Solo se ceden jugadores de %d años o menos." % E.EDAD_MAXIMA_CESION}
	var destino := _club_para_ceder(j)
	if destino.is_empty():
		return {"ok": false, "texto": "Ningún club lo quiere cedido ahora."}
	_ceder(j, destino.nombre)
	return {"ok": true, "texto": "%s se va cedido a %s (%s) hasta final de temporada. Allí jugará casi siempre." % [
		j.nombre, destino.nombre, destino.liga_nombre]}


## El club de afuera donde mejor jugaría (un nivel parecido al suyo).
func _club_para_ceder(j: Dictionary) -> Dictionary:
	var mejor := {}
	var mejor_dif := 99.0
	for c in clubes_exteriores():
		var dif := absf(c.nivel - (j.media + 1.5)) + randf() * 1.5
		if c.rep > 90:
			continue
		if dif < mejor_dif:
			mejor_dif = dif
			mejor = c
	return mejor


func _ceder(j: Dictionary, destino: String) -> void:
	var origen := str(j.club)
	j.cedido_de = origen
	j.cedido_liga = str(j.liga)
	var info := info_club(destino)
	J.mover_jugador(j, info.liga, destino)
	j.transferible = false
	_noticia("cesion", j, origen, destino, 0)
	olvidar_clubes([origen, destino])


func poner_en_venta(j: Dictionary, en_venta: bool) -> void:
	j.transferible = en_venta
	olvidar_clubes([str(j.club)])


## Costo de rescindir el contrato: la mitad de lo que le queda por cobrar.
func costo_rescision(j: Dictionary) -> int:
	return redondear_dinero(j.salario * 52.0 * (anios_contrato(j) + 0.5) * 0.5)


func rescindir(j: Dictionary) -> Dictionary:
	var costo := costo_rescision(j)
	if costo > J.dinero:
		return {"ok": false, "texto": "No tienes presupuesto para pagar la rescisión (%s)." % J.dinero_corto(costo)}
	J.dinero -= costo
	balance.gastado = int(balance.gastado) + costo
	_dejar_libre(j)
	return {"ok": true, "texto": "%s queda libre. Pagaste %s." % [j.nombre, J.dinero_corto(costo)]}


## Responde a una oferta por un jugador tuyo: "aceptar", "rechazar" o "pedir_mas".
func responder_oferta(oferta: Dictionary, accion: String) -> String:
	var j: Dictionary = J.jugadores.get(oferta.id, {})
	if j.is_empty() or j.club != J.nombre_club:
		ofertas.erase(oferta)
		return "Esa oferta ya no es válida."
	match accion:
		"aceptar":
			ofertas.erase(oferta)
			var sueldo := exigencia_sueldo(j, oferta.club)
			traspasar(j, oferta.club, int(oferta.monto), sueldo, anios_por_edad(j.edad))
			return "%s se va a %s por %s." % [j.nombre, oferta.club, J.dinero_corto(int(oferta.monto))]
		"rechazar":
			ofertas.erase(oferta)
			return "Rechazaste la oferta de %s." % oferta.club
		"pedir_mas":
			if oferta.get("contraofertada", false):
				return "%s ya dijo que no pagará más." % oferta.club
			oferta.contraofertada = true
			var pedido := redondear_dinero(oferta.monto * 1.2)
			if pedido <= int(oferta.maximo):
				oferta.monto = pedido
				return "%s acepta pagar %s. Ahora puedes aceptar la oferta." % [oferta.club, J.dinero_corto(pedido)]
			return "%s no sube su oferta: es lo máximo que pagará." % oferta.club
	return ""


## Ofertas por tus jugadores que siguen en pie.
func ofertas_por_tus_jugadores() -> Array:
	return ofertas.filter(func(o): return J.jugadores.has(o.id) and J.jugadores[o.id].club == J.nombre_club)


# ================================================================ MOVER JUGADORES

## Traspaso (o fichaje de un libre si el jugador no tiene club).
func traspasar(j: Dictionary, destino: String, monto: int, sueldo: int, anios: int) -> void:
	var origen := str(j.club)
	sumar_dinero(destino, -monto)
	sumar_dinero(origen, monto)
	if destino == J.nombre_club:
		balance.gastado = int(balance.gastado) + monto
	if origen == J.nombre_club:
		balance.ingresado = int(balance.ingresado) + monto
	var info := info_club(destino)
	J.mover_jugador(j, info.liga, destino)
	j.salario = sueldo
	# Un contrato de 1 año firmado durante la temporada termina al final de esta.
	j.contrato = J.temporada + anios - (0 if J.temporada_terminada() else 1)
	j.transferible = false
	j.ventana = ventana_id()
	j.llegada = J.temporada
	j.erase("libre_desde")
	if not info.exterior and not J.formas.has(j.id):
		J.formas[j.id] = randfn(0.0, A.FORMA_TEMPORADA)
	if origen != "":
		fichajes_ventana[destino] = int(fichajes_ventana.get(destino, 0)) + 1
	ofertas = ofertas.filter(func(o): return o.id != j.id)
	acuerdos.erase(j.id)
	_noticia("libre" if origen == "" else "traspaso", j, origen, destino, monto)
	olvidar_clubes([origen, destino])


func _dejar_libre(j: Dictionary) -> void:
	var origen := str(j.club)
	J.mover_jugador(j, "", "")
	j.salario = 0
	j.transferible = false
	j.cedido_de = ""
	j.libre_desde = J.temporada
	ofertas = ofertas.filter(func(o): return o.id != j.id)
	_noticia("sale_libre", j, origen, "", 0)
	olvidar_clubes([origen])


func _noticia(tipo: String, j: Dictionary, desde: String, hacia: String, monto: int) -> void:
	noticias.append({"temporada": J.temporada, "jornada": mini(J.jornada, J.total_jornadas()),
		"tipo": tipo, "id": j.id, "nombre": j.nombre, "pos": j.pos, "media": j.media, "edad": j.edad,
		"desde": desde, "hacia": hacia, "monto": monto})


func _invalidar() -> void:
	limpiar_cache()
	J._limpiar_caches()


## Después de un traspaso: solo cambian los datos de esos clubes.
func olvidar_clubes(clubes: Array) -> void:
	for c in clubes:
		_cache_info.erase(c)
		_cache_info.erase("plantilla|" + str(c))
	J._cache_promedios.clear()


# ================================================================ LA IA

## Clubes de las ligas jugables que maneja la IA.
func _clubes_ia() -> Array:
	return clubes_de_ligas().filter(func(c): return not es_tu_club(c.club))


## Nivel (media del 11) que un club quiere tener según su fama.
func nivel_objetivo(club: String) -> float:
	var info := info_club(club)
	var por_fama: float = E.NIVEL_OBJETIVO_BASE + (info.rep - 60.0) * E.NIVEL_OBJETIVO_POR_FAMA
	# Nadie quiere ser el más débil de su liga: un recién ascendido busca
	# acercarse al nivel de su nueva división aunque todavía sea poco famoso.
	if info.exterior or str(info.liga) == "":
		return por_fama
	return maxf(por_fama, media_liga(str(info.liga)) + E.NIVEL_OBJETIVO_LIGA)


var _cache_media_liga: Dictionary = {}


## Media del 11 de los clubes de una liga (se guarda un rato).
func media_liga(id_liga: String) -> float:
	if not _cache_media_liga.has(id_liga):
		_cache_media_liga[id_liga] = J.media_de_la_liga(id_liga)
	return _cache_media_liga[id_liga]


## Al bajar de división los mejores jugadores no se quedan: tienen cláusulas
## de descenso y se van a clubes de su nivel. El club se queda con la plata.
func ventas_por_descenso(club: String) -> void:
	if es_tu_club(club) or es_exterior(club):
		return
	var info := info_club(club)
	var tope: float = media_liga(str(info.liga)) + E.DESCENSO_MEDIA_SOBRE_LIGA
	var lista: Array = J.plantilla(info.liga, club).duplicate()
	lista.sort_custom(func(a, b): return a.media > b.media)
	var vendidos := 0
	for j in lista:
		if vendidos >= E.DESCENSO_VENTAS_MAXIMAS or j.media < tope:
			break
		if str(j.get("cedido_de", "")) != "" or not _puede_salir(club, j) or randf() > E.DESCENSO_PROB_VENTA:
			continue
		var antes: String = str(j.club)
		_vender_afuera(j)
		if str(j.club) != antes:
			vendidos += 1
		else:
			j.transferible = true
	_invalidar()


## Jugadores que se pueden fichar, por puesto (incluye libres).
func _candidatos(pos: String) -> Array:
	if _por_puesto.is_empty():
		for p in PUESTOS:
			_por_puesto[p] = []
		for j in J.jugadores.values():
			if j.get("cedido_de", "") == "" and _por_puesto.has(j.pos):
				_por_puesto[j.pos].append(j)
	return _por_puesto.get(pos, [])


## Lo que le falta a un club: [{pos, minimo (media mínima), prioridad}]
func _necesidades(club: String) -> Array:
	var info := info_club(club)
	var datos := _datos_plantilla(club)
	var objetivo := nivel_objetivo(club)
	var lista := []
	var once: Array = J.titulares(club, info.liga)
	for pos in PUESTOS:
		var cuantos := int(datos.cuantos.get(pos, 0))
		var faltan := int(E.MINIMO_POR_PUESTO[pos]) - cuantos
		if faltan > 0:
			lista.append({"pos": pos, "minimo": minf(objetivo - 9.0, info.nivel - 7.0), "prioridad": 10.0 + faltan})
		var peor := {}
		for t in once:
			if t.pos == pos and (peor.is_empty() or t.media < peor.media):
				peor = t
		if peor.is_empty():
			continue
		if peor.media < objetivo - 1.0 and datos.cantidad < E.PLANTILLA_MAXIMA:
			lista.append({"pos": pos, "minimo": peor.media + 3.0, "prioridad": objetivo - peor.media})
		elif peor.edad >= 32 and datos.cantidad < E.PLANTILLA_MAXIMA:
			lista.append({"pos": pos, "minimo": peor.media - 1.0, "prioridad": 1.5, "joven": true})
	# Plantilla corta: un suplente para el puesto con menos gente.
	if datos.cantidad < E.PLANTILLA_IDEAL and lista.is_empty():
		var pos_corta := "MED"
		var holgura := 99.0
		for pos in PUESTOS:
			var h := float(datos.cuantos.get(pos, 0)) / float(E.MINIMO_POR_PUESTO[pos])
			if h < holgura:
				holgura = h
				pos_corta = pos
		lista.append({"pos": pos_corta, "minimo": info.nivel - 7.0, "prioridad": 1.0})
	lista.sort_custom(func(a, b): return a.prioridad > b.prioridad)
	return lista


## Un club de la IA intenta fichar para su necesidad más urgente.
## Devuelve true si fichó (o hizo una oferta por un jugador tuyo).
func _ia_fichar(club: String, solo_urgente: bool = false) -> bool:
	var necesidades := _necesidades(club)
	if solo_urgente:
		necesidades = necesidades.filter(func(n): return n.prioridad >= 10.0)
	for nec in necesidades.slice(0, 2):
		var j := _buscar_candidato(club, nec)
		if j.is_empty():
			continue
		_ia_cerrar(club, j)
		return true
	return false


func _buscar_candidato(club: String, nec: Dictionary) -> Dictionary:
	var presupuesto := dinero_de(club) * (1.0 - E.IA_RESERVA)
	var hueco := limite_sueldos(club) - masa_salarial(club)
	# Si faltan jugadores, se guarda sueldo para completar la plantilla.
	var datos := _datos_plantilla(club)
	var faltan := maxi(0, E.PLANTILLA_IDEAL - 1 - int(datos.cantidad))
	if faltan > 0 and nec.prioridad < 10.0:
		var suplente := {"media": datos.nivel - 7.0, "edad": 24}
		hueco -= sueldo_base(suplente, club) * faltan
	# Con la plantilla corta siempre se puede traer un suplente barato,
	# aunque el club esté pasado del límite de sueldos (p. ej. al descender).
	if nec.prioridad >= 10.0 or int(datos.cantidad) < E.PLANTILLA_MINIMA:
		hueco = maxi(hueco, sueldo_base({"media": float(datos.nivel) - 6.0, "edad": 24}, club))
	var opciones := []
	var posibles := []
	for j in _candidatos(nec.pos):
		if j.club == club or j.media < nec.minimo or j.edad > 32 or str(j.get("cedido_de", "")) != "":
			continue
		# Muy por encima del nivel del club: no vendría (y así se busca rápido).
		if j.media > datos.nivel + 12.0:
			continue
		if nec.get("joven", false) and j.edad > 27:
			continue
		# Nadie revende en la misma temporada a un jugador que acaba de llegar.
		if int(j.get("llegada", -1)) == J.temporada:
			continue
		posibles.append(j)
	# Los ojeadores no ven a todos: con muchas opciones se mira una parte
	# (siempre los mejores y otros al azar).
	if posibles.size() > E.IA_CANDIDATOS_MAXIMOS:
		posibles.sort_custom(func(a, b): return a.media > b.media)
		var mejores := posibles.slice(0, E.IA_CANDIDATOS_MAXIMOS / 2)
		var resto := posibles.slice(E.IA_CANDIDATOS_MAXIMOS / 2)
		resto.shuffle()
		posibles = mejores + resto.slice(0, E.IA_CANDIDATOS_MAXIMOS / 2)
	for j in posibles:
		var de_tu_club := es_tu_club(str(j.club))
		if E.PROTEGER_ESTRELLAS and not de_tu_club and str(j.liga) == info_club(club).liga \
				and _datos_plantilla(j.club).estrellas.has(j.id) and anios_contrato(j) > 1:
			continue
		if de_tu_club and ofertas.any(func(o): return o.id == j.id):
			continue
		if reticencia(j, club) > E.RETICENCIA_MAXIMA:
			continue
		var precio := precio_pedido(j, club)
		if precio > presupuesto:
			continue
		var sueldo := exigencia_sueldo(j, club)
		if sueldo > hueco:
			continue
		var puntos: float = (j.media - nec.minimo) - float(precio) / maxf(presupuesto, 1.0) * 5.0 \
			- float(sueldo) / maxf(float(hueco), 1.0) * 2.0 - maxf(0.0, j.edad - 30.0) * 1.2
		if j.edad <= 23:
			puntos += maxf(0.0, j.potencial - j.media) * 0.25
		if str(j.club) == "":
			puntos += 1.0
		opciones.append([puntos, j, precio, sueldo])
	if opciones.is_empty():
		return {}
	opciones.sort_custom(func(a, b): return a[0] > b[0])
	var elegido: Array = opciones[randi() % mini(3, opciones.size())]
	return {"jugador": elegido[1], "precio": elegido[2], "sueldo": elegido[3]}


## Cierra el fichaje (o le hace la oferta a tu club).
func _ia_cerrar(club: String, c: Dictionary) -> void:
	var j: Dictionary = c.jugador
	var precio: int = c.precio
	if es_tu_club(str(j.club)):
		var maximo := mini(int(dinero_de(club) * (1.0 - E.IA_RESERVA)), redondear_dinero(precio * randf_range(1.05, 1.35)))
		var monto := redondear_dinero(precio * randf_range(0.85, 1.0))
		ofertas.append({"id": j.id, "club": club, "monto": monto, "maximo": maxi(monto, maximo),
			"jornada": J.jornada, "contraofertada": false})
		avisos.append("%s ofrece %s por %s." % [club, J.dinero_corto(monto), j.nombre])
		return
	var monto := redondear_dinero(precio * randf_range(1.0, 1.06)) if precio > 0 else 0
	traspasar(j, club, mini(monto, dinero_de(club)) if monto > 0 else 0, c.sueldo, anios_por_edad(j.edad))


## Los clubes de la IA se interesan por tus jugadores: los que les mejoran
## un puesto, y sobre todo los que pusiste en venta.
func _ofertas_por_tus_jugadores(clubes: Array, prob: float) -> void:
	if ia_controla_tu_club or ofertas.size() >= E.OFERTAS_MAXIMAS:
		return
	var mios: Array = J.plantilla_de(J.nombre_club).filter(func(j):
		return j.get("cedido_de", "") == "" and int(j.get("llegada", -1)) != J.temporada \
			and not ofertas.any(func(o): return o.id == j.id))
	if mios.is_empty():
		return
	for c in clubes:
		if ofertas.size() >= E.OFERTAS_MAXIMAS:
			return
		if randf() > prob * E.PROB_INTERES_TUS_JUGADORES:
			continue
		var info := info_club(c.club)
		var presupuesto := dinero_de(c.club) * (1.0 - E.IA_RESERVA)
		var hueco := limite_sueldos(c.club) - masa_salarial(c.club)
		var mejor := {}
		var mejor_puntos := -99.0
		for j in mios:
			var en_venta: bool = j.get("transferible", false)
			# Sirve si mejora a su peor titular en ese puesto (o si está en venta y es de su nivel).
			var peor := 99.0
			for t in J.titulares(c.club, info.liga):
				if t.pos == j.pos:
					peor = minf(peor, t.media)
			var mejora: float = j.media - peor
			if mejora < 1.0 and not (en_venta and j.media >= info.nivel - 5):
				continue
			if reticencia(j, c.club) > E.RETICENCIA_MAXIMA:
				continue
			var precio := precio_pedido(j, c.club)
			if precio > presupuesto or exigencia_sueldo(j, c.club) > hueco:
				continue
			var puntos := mejora + (3.0 if en_venta else 0.0) + randf() * 2.0
			if puntos > mejor_puntos:
				mejor_puntos = puntos
				mejor = {"jugador": j, "precio": precio, "sueldo": 0}
		if not mejor.is_empty():
			_ia_cerrar(c.club, mejor)
			mios.erase(mejor.jugador)


## Vende o deja ir lo que sobra, cede juveniles y pone en venta a los que no juegan.
func _ia_ordenar_plantilla(club: String) -> void:
	var info := info_club(club)
	var datos := _datos_plantilla(club)
	var lista: Array = J.plantilla(info.liga, club).duplicate()
	# Juveniles que no juegan: a una liga menor para que crezcan.
	for j in lista:
		if J.plantilla(info.liga, club).size() <= E.PLANTILLA_IDEAL - 2:
			break
		if j.edad <= 21 and not datos.titulares.has(j.id) and j.potencial >= j.media + 5 \
				and j.media < info.nivel - 6 and randf() < 0.5:
			var destino := _club_para_ceder(j)
			if not destino.is_empty() and _puede_salir(club, j):
				_ceder(j, destino.nombre)
	# Sobran jugadores: se va el que menos aporta.
	lista = J.plantilla(info.liga, club).duplicate()
	lista.sort_custom(func(a, b): return a.media - maxf(0, a.edad - 29) * 2 < b.media - maxf(0, b.edad - 29) * 2)
	var sobran := lista.size() - E.PLANTILLA_IDEAL
	for j in lista:
		if sobran <= 0:
			break
		if datos.titulares.has(j.id) or not _puede_salir(club, j):
			continue
		if j.edad >= 31:
			_dejar_libre(j)
		else:
			_vender_afuera(j)
		sobran -= 1
	# Por encima del límite de sueldos: sale el suplente que más cobra.
	if masa_salarial(club) > limite_sueldos(club):
		var caros: Array = J.plantilla(info.liga, club).filter(func(j): return not datos.titulares.has(j.id))
		caros.sort_custom(func(a, b): return a.salario > b.salario)
		if not caros.is_empty() and _puede_salir(club, caros[0]):
			_vender_afuera(caros[0])
	# Suplentes veteranos: en venta.
	for j in J.plantilla(info.liga, club):
		if not datos.titulares.has(j.id) and j.edad >= 28 and j.media < info.nivel - 4:
			j.transferible = true


func _puede_salir(club: String, j: Dictionary) -> bool:
	var datos := _datos_plantilla(club)
	return int(datos.cuantos.get(j.pos, 0)) > int(E.MINIMO_POR_PUESTO.get(j.pos, 0))


## Vende un jugador a un club de afuera de su nivel (o queda libre si nadie lo quiere).
func _vender_afuera(j: Dictionary) -> void:
	var mejores := clubes_exteriores().filter(func(c): return c.nivel >= j.media - 3 and c.nivel <= j.media + 4)
	if mejores.is_empty():
		_dejar_libre(j)
		return
	var c: Dictionary = mejores.pick_random()
	var monto := redondear_dinero(valor(j) * randf_range(0.6, 0.9))
	# El club de afuera paga lo que tiene; si no le alcanza ni para un tercio, no hay venta.
	monto = mini(monto, dinero_de(c.nombre))
	if monto < valor(j) * 0.3:
		if j.edad >= 29:
			_dejar_libre(j)
		return
	traspasar(j, c.nombre, monto, sueldo_base(j, c.nombre), anios_por_edad(j.edad))


## Los grandes de Europa y los millonarios de Arabia también compran en tu liga.
func _ia_compras_de_afuera(prob: float) -> void:
	for c in clubes_exteriores():
		var liga := liga_exterior(c.liga)
		var millonario := float(liga.sueldos) > 1.5
		if c.rep < 84.0 and not millonario:
			continue
		if randf() > prob or int(fichajes_ventana.get(c.nombre, 0)) >= 1:
			continue
		var presupuesto := dinero_de(c.nombre)
		var mejor := {}
		var mejor_precio := 0
		for par in clubes_de_ligas():
			for j in J.plantilla(par.liga, par.club):
				if j.get("ventana", "") == ventana_id() or j.get("cedido_de", "") != "":
					continue
				if millonario:
					if j.edad < 29 or j.edad > 33 or j.media < c.nivel + 1:
						continue
				elif j.edad > 28 or j.media < c.nivel + 1:
					continue
				if reticencia(j, c.nombre) > E.RETICENCIA_MAXIMA or (millonario and _azar(j, "arabia") > 0.5):
					continue
				if es_tu_club(par.club) and ofertas.any(func(o): return o.id == j.id):
					continue
				var precio := precio_pedido(j, c.nombre)
				if precio > presupuesto:
					continue
				if mejor.is_empty() or j.media > mejor.media:
					mejor = j
					mejor_precio = precio
		if not mejor.is_empty():
			_ia_cerrar(c.nombre, {"jugador": mejor, "precio": mejor_precio, "sueldo": exigencia_sueldo(mejor, c.nombre)})


## Una ronda de fichajes de toda la IA.
func ronda_ia(prob: float, maximo: int) -> void:
	_invalidar()
	var clubes := _clubes_ia()
	clubes.shuffle()
	for c in clubes:
		if randf() > prob:
			continue
		# Al llegar al máximo de fichajes solo se cubren puestos sin gente.
		var fichó := _ia_fichar(c.club, int(fichajes_ventana.get(c.club, 0)) >= maximo)
		# Con la plantilla corta se sigue fichando en la misma ronda.
		var extra := 0
		while fichó and extra < 4 and int(_datos_plantilla(c.club).cantidad) < E.PLANTILLA_MINIMA:
			fichó = _ia_fichar(c.club, true)
			extra += 1
	for c in clubes:
		_ia_ordenar_plantilla(c.club)
	_ofertas_por_tus_jugadores(clubes, prob)
	if not es_enero():
		_ia_compras_de_afuera(prob * 0.35)
	_invalidar()


# ================================================================ CALENDARIO DEL MERCADO

## Empieza una temporada. Si hay pretemporada, la IA hace sus fichajes de verano.
func empezar_temporada(pretemporada: bool) -> void:
	negociaciones = {}
	acuerdos = {}
	fichajes_ventana = {}
	premios_extra = []
	ofertas = []
	avisos = []
	balance = {"gastado": 0, "ingresado": 0}
	noticias = noticias.filter(func(n): return int(n.temporada) >= J.temporada - 1)
	_presupuestos_exteriores(1.0)
	if pretemporada:
		for i in E.IA_RONDAS_PRETEMPORADA:
			ronda_ia(1.0, E.IA_FICHAJES_VERANO)


## Una jornada de sueldos de cada club de las ligas con clubes (se anotan y
## se descuentan todos juntos en el balance de fin de temporada).
func _pagar_sueldos() -> void:
	var semanas: float = E.SEMANAS_POR_TEMPORADA / maxf(1.0, float(J.total_jornadas()))
	for par in clubes_de_ligas():
		sueldos_temporada[par.club] = int(sueldos_temporada.get(par.club, 0)) + int(masa_salarial(par.club) * semanas)


## Después de cada jornada: la IA se mueve si la ventana estaba abierta,
## vencen las ofertas viejas y se abre o cierra el mercado.
func despues_de_jornada() -> void:
	avisos = []
	_pagar_sueldos()
	var jugada: int = J.jornada - 1
	var vencidas := ofertas.size()
	ofertas = []
	if vencidas == 1:
		avisos.append("Venció una oferta por un jugador tuyo que no respondiste.")
	elif vencidas > 1:
		avisos.append("Vencieron %d ofertas por tus jugadores que no respondiste." % vencidas)
	if _jornada_en_ventana(jugada):
		var enero := jugada >= inicio_invierno()
		if ventana_abierta():
			ronda_ia(E.IA_PROB_JORNADA_INVIERNO if enero else E.IA_PROB_JORNADA_VERANO,
				E.IA_FICHAJES_INVIERNO if enero else E.IA_FICHAJES_VERANO)
		else:
			ronda_ia(1.0, E.IA_FICHAJES_INVIERNO if enero else E.IA_FICHAJES_VERANO)
			ofertas = []
			avisos = avisos.filter(func(t): return not t.contains(" ofrece "))
			avisos.append("Se cerró el mercado de %s." % ("invierno" if enero else "verano"))
	if J.jornada == inicio_invierno() and not J.temporada_terminada():
		_abrir_invierno()


func _abrir_invierno() -> void:
	var terminan: int = J.plantilla_de(J.nombre_club).filter(func(j): return anios_contrato(j) == 0 and j.get("cedido_de", "") == "").size()
	if terminan > 0:
		avisos.append("%d jugador%s termina%s contrato este año: si no renuevan, se van gratis (Fichajes » Mi club)." % [
			terminan, "" if terminan == 1 else "es", "" if terminan == 1 else "n"])
	negociaciones = {}
	acuerdos = {}
	fichajes_ventana = {}
	_presupuestos_exteriores(0.5)
	# Los libres que nadie fichó en verano se van a ligas de afuera.
	for j in J.plantilla("", "").duplicate():
		if j.edad < 31 and randf() < E.PROB_LIBRE_AL_EXTRANJERO * 0.5:
			_libre_al_extranjero(j)
	avisos.append("¡Se abrió el mercado de invierno! Cierra después de la jornada %d." % fin_invierno())


func _libre_al_extranjero(j: Dictionary) -> void:
	var opciones := clubes_exteriores().filter(func(c): return c.nivel >= j.media - 4 and c.nivel <= j.media + 3)
	if opciones.is_empty():
		J.jugadores.erase(j.id)
		J.mover_jugador(j, "", "")
		return
	var c: Dictionary = opciones.pick_random()
	J.mover_jugador(j, c.liga, c.nombre)
	j.salario = sueldo_base(j, c.nombre)
	j.contrato = J.temporada + randi_range(1, 3)
	j.erase("libre_desde")


# ================================================================ FIN DE TEMPORADA

## Al terminar la temporada (después de que los jugadores evolucionan):
## vuelven los cedidos, terminan contratos, sube la cantera, los clubes de
## afuera se renuevan y la directiva da el presupuesto de la próxima temporada.
## "tablas": id de liga -> filas ordenadas (de cada liga que se jugó).
func fin_de_temporada(tablas: Dictionary) -> Dictionary:
	_invalidar()
	var r := {"vuelven": [], "se_van": [], "renuevan": [], "presupuesto": [], "cantera": [],
		"fichajes_liga": [], "tus_fichajes": [], "tus_ventas": []}
	# Fichajes más caros de la temporada y los tuyos.
	var de_esta := noticias.filter(func(n): return int(n.temporada) == J.temporada and n.tipo in ["traspaso", "libre"])
	var caros := de_esta.filter(func(n): return n.tipo == "traspaso")
	caros.sort_custom(func(a, b): return a.monto > b.monto)
	r.fichajes_liga = caros.slice(0, 5)
	r.tus_fichajes = de_esta.filter(func(n): return n.hacia == J.nombre_club)
	r.tus_ventas = de_esta.filter(func(n): return n.desde == J.nombre_club)
	# 1. Vuelven los cedidos.
	for j in J.jugadores.values():
		if j.get("cedido_de", "") != "":
			var vuelve_a := str(j.cedido_de)
			if vuelve_a == J.nombre_club:
				r.vuelven.append({"nombre": j.nombre, "media": j.media, "potencial": j.potencial, "desde": j.club})
			J.mover_jugador(j, str(j.cedido_liga), vuelve_a)
			j.cedido_de = ""
			j.cedido_liga = ""
	_invalidar()
	# 2. Contratos que terminan.
	for j in J.jugadores.values().duplicate():
		if str(j.club) == "" or int(j.contrato) > J.temporada:
			continue
		if es_exterior(j.club):
			j.contrato = J.temporada + randi_range(1, 4)
			j.salario = sueldo_base(j, j.club)
		elif es_tu_club(j.club):
			r.se_van.append({"nombre": j.nombre, "pos": j.pos, "edad": j.edad, "media": j.media})
			_dejar_libre(j)
		elif _ia_quiere_renovar(j):
			j.salario = exigencia_sueldo(j, j.club)
			j.contrato = J.temporada + anios_por_edad(j.edad)
		else:
			_dejar_libre(j)
	# 3. Libres de hace más de una temporada: se retiran o se van afuera.
	for j in J.plantilla("", "").duplicate():
		if int(j.get("libre_desde", J.temporada)) >= J.temporada:
			continue
		if j.edad >= 31 and randf() < E.PROB_RETIRO_LIBRE:
			J.jugadores.erase(j.id)
		elif randf() < E.PROB_LIBRE_AL_EXTRANJERO:
			_libre_al_extranjero(j)
	J._indice_sucio = true
	_invalidar()
	# 4. Cantera: cada club sube juveniles (al menos uno por año).
	for par in clubes_de_ligas():
		var nuevos: Array = J.subir_canteranos(par.liga, par.club)
		if par.club == J.nombre_club:
			r.cantera = nuevos
	# 5. Los clubes de afuera se renuevan.
	_renovar_afuera()
	# 6. Presupuesto de la directiva y reputación (cada liga con su tabla).
	for id in tablas:
		var tabla: Array = tablas[id]
		var total := tabla.size()
		for i in total:
			var club: String = tabla[i].nombre
			var cierre := cierre_por_puesto(club, i + 1, total, int(sueldos_temporada.get(club, 0)))
			sumar_dinero(club, int(cierre.neto))
			if club == J.nombre_club:
				r.presupuesto = cierre.partes
		_actualizar_reputaciones(tabla)
	premios_extra = []
	sueldos_temporada = {}
	_invalidar()
	ultimo_cierre = r
	return r


func _ia_quiere_renovar(j: Dictionary) -> bool:
	if j.edad >= 34:
		return false
	var club: String = j.club
	var datos := _datos_plantilla(club)
	var util: bool = datos.titulares.has(j.id) or j.media >= datos.nivel - 5 \
		or (j.edad <= 23 and j.potencial >= datos.nivel)
	if not util or reticencia(j, club) > E.RETICENCIA_MAXIMA + 0.1:
		return false
	# A un titular se lo renueva aunque el club quede algo justo de sueldos.
	var margen := 1.12 if datos.titulares.has(j.id) else 1.0
	return masa_salarial(club) - j.salario + exigencia_sueldo(j, club) <= limite_sueldos(club) * margen


## Los clubes de afuera vuelven a tener 10 jugadores de su nivel.
func _renovar_afuera() -> void:
	var meta := META_EXTERIOR
	for c in clubes_exteriores():
		var lista: Array = J.plantilla_de(c.nombre).duplicate()
		# Si tiene de más, los peores se van a ligas menores (desaparecen).
		lista.sort_custom(func(a, b): return valor(a) > valor(b))
		while lista.size() > Mundo.JUGADORES_POR_CLUB + 3:
			var sale: Dictionary = lista.pop_back()
			if sale.get("cedido_de", "") == "":
				J.jugadores.erase(sale.id)
		J._indice_sucio = true
		var cuantos := {}
		var suma := 0.0
		for j in lista:
			cuantos[j.pos] = int(cuantos.get(j.pos, 0)) + 1
			suma += j.media
		var promedio := suma / maxf(1.0, lista.size())
		var n := lista.size()
		while n < Mundo.JUGADORES_POR_CLUB:
			var pos := "MED"
			var falta := -99
			for p in meta:
				var f: int = meta[p] - int(cuantos.get(p, 0))
				if f > falta:
					falta = f
					pos = p
			cuantos[pos] = int(cuantos.get(pos, 0)) + 1
			# Casi siempre sube un juvenil; solo si se quedó con muy poca gente
			# ficha a alguien hecho. Así el talento de afuera no es infinito:
			# si la Premier se lleva a sus mejores, el club tarda años en rehacerse.
			var edad := randi_range(23, 28) if n < 7 or randf() < 0.15 else randi_range(17, 20)
			var nuevo := _generar_para_club(c, pos, edad)
			promedio = (promedio * n + nuevo.media) / (n + 1)
			n += 1
	J._indice_sucio = true


## La fama del club en ligas.gd (0 si es tu club creado: no tiene historia).
func _reputacion_historica(club: String) -> float:
	return float(J.datos_club(club).get("reputacion", 0))


func _actualizar_reputaciones(tabla: Array) -> void:
	var por_fama := tabla.map(func(f): return f.nombre)
	por_fama.sort_custom(func(a, b): return info_club(a).rep > info_club(b).rep)
	for i in tabla.size():
		var club: String = tabla[i].nombre
		var esperado: int = por_fama.find(club)
		var cambio := clampf((esperado - i) * E.REPUTACION_POR_PUESTO, -E.REPUTACION_CAMBIO_MAXIMO, E.REPUTACION_CAMBIO_MAXIMO)
		if i == 0:
			cambio += E.REPUTACION_POR_TITULO
		var rep: float = info_club(club).rep
		var historica := _reputacion_historica(club)
		if historica > 0.0:
			cambio += (historica - rep) * E.REPUTACION_VUELTA_HISTORICA
		reputaciones[club] = clampf(rep + cambio, 30.0, 99.0)
	limpiar_cache()


# ================================================================ GUARDAR

func guardar() -> Dictionary:
	return {"presupuestos": presupuestos, "reputaciones": reputaciones, "limites": limites, "ofertas": ofertas,
		"noticias": noticias, "negociaciones": negociaciones, "acuerdos": acuerdos,
		"fichajes_ventana": fichajes_ventana, "premios_extra": premios_extra, "balance": balance,
		"ultimo_cierre": ultimo_cierre, "sueldos_temporada": sueldos_temporada}


func cargar(d: Dictionary) -> void:
	nueva_carrera()
	if d.is_empty():
		return
	for k in d.get("presupuestos", {}):
		presupuestos[k] = int(d.presupuestos[k])
	for k in d.get("reputaciones", {}):
		reputaciones[k] = float(d.reputaciones[k])
	if d.has("limites"):
		limites = {}
		for k in d.limites:
			limites[k] = [int(d.limites[k][0]), float(d.limites[k][1])]
	else:
		fijar_limites()
	for o in d.get("ofertas", []):
		ofertas.append({"id": str(o.id), "club": str(o.club), "monto": int(o.monto), "maximo": int(o.maximo),
			"jornada": int(o.jornada), "contraofertada": bool(o.get("contraofertada", false))})
	for n in d.get("noticias", []):
		var copia: Dictionary = n.duplicate()
		for k in ["temporada", "jornada", "media", "edad", "monto"]:
			copia[k] = int(n.get(k, 0))
		noticias.append(copia)
	for k in d.get("negociaciones", {}):
		negociaciones[k] = int(d.negociaciones[k])
	for k in d.get("acuerdos", {}):
		acuerdos[k] = int(d.acuerdos[k])
	for k in d.get("fichajes_ventana", {}):
		fichajes_ventana[k] = int(d.fichajes_ventana[k])
	for p in d.get("premios_extra", []):
		premios_extra.append({"club": str(p.club), "concepto": str(p.concepto), "monto": int(p.monto)})
	var b: Dictionary = d.get("balance", {})
	balance = {"gastado": int(b.get("gastado", 0)), "ingresado": int(b.get("ingresado", 0))}
	ultimo_cierre = d.get("ultimo_cierre", {})
	for k in d.get("sueldos_temporada", {}):
		sueldos_temporada[k] = int(d.sueldos_temporada[k])
	limpiar_cache()
