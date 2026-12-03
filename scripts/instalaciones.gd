extends RefCounted
## INSTALACIONES DE ENTRENAMIENTO de todos los clubes (niveles 1 a 50).
## Lo usa Juego (scripts/juego.gd) como "Juego.instalaciones".
##  - Cada club empieza con un nivel realista (los grandes, alto).
##  - Tú mejoras las tuyas en Entrenar, pagando con tu presupuesto.
##  - Los clubes de la IA invierten al terminar cada temporada.
##  - Al final de la temporada el nivel ayuda (o frena) el crecimiento de
##    los jugadores: ver Juego._evolucionar_jugador.
## Los números para afinar están en datos/instalaciones.gd.

const I = preload("res://datos/instalaciones.gd")
const A = preload("res://datos/ajustes.gd")

var J  # el autoload Juego

## Nivel de cada club: nombre -> nivel (los que faltan toman su nivel inicial).
var niveles: Dictionary = {}
## Para el nivel promedio de tu club en la temporada.
var acumulado: float = 0.0
var jornadas: int = 0
## Mejoras que hizo la IA al terminar la última temporada: [{club, nivel}]
var ultimas_mejoras: Array = []


func _init(juego) -> void:
	J = juego


func nueva_carrera() -> void:
	niveles = {}
	acumulado = 0.0
	jornadas = 0
	ultimas_mejoras = []


# ================================================================ NIVELES

func nivel(club: String) -> int:
	if club == "":
		return I.NIVEL_SIN_CLUB
	if not niveles.has(club):
		niveles[club] = nivel_inicial(club)
	return int(niveles[club])


## Nivel con que empieza un club la carrera.
func nivel_inicial(club: String) -> int:
	if I.NIVEL_INICIAL.has(club):
		return int(I.NIVEL_INICIAL[club])
	var info: Dictionary = J.mercado.info_club(club)
	return _por_fama(float(info.rep), str(info.liga))


func _por_fama(rep: float, id_liga: String) -> int:
	var n := I.NIVEL_POR_FAMA_BASE + (rep - 40.0) * I.NIVEL_POR_FAMA + float(I.AJUSTE_LIGA.get(id_liga, 0))
	return clampi(roundi(n), 1, I.NIVEL_MAXIMO - 2)


## Nivel que le "corresponde" hoy a un club de la IA: el inicial, más o
## menos según cuánto cambió su fama desde el comienzo.
func nivel_natural(club: String) -> float:
	var info: Dictionary = J.mercado.info_club(club)
	if info.exterior:
		return float(_por_fama(float(info.rep), str(info.liga)))
	var historica: float = J.mercado._reputacion_historica(club)
	var cambio := (float(info.rep) - historica) * I.NIVEL_POR_PUNTO_DE_FAMA if historica > 0.0 else 0.0
	return float(nivel_inicial(club)) + cambio


## Nivel que cuenta para el crecimiento al final de la temporada.
## Tu club: el promedio de las jornadas jugadas (una mejora a mitad de año
## cuenta solo para lo que queda). Los demás: su nivel.
func nivel_efectivo(club: String) -> float:
	if club == J.nombre_club and jornadas > 0:
		return acumulado / jornadas
	return float(nivel(club))


# ================================================================ EFECTO

## Multiplicador del crecimiento hacia el potencial.
static func mult_crecimiento(n: float) -> float:
	if n < I.NIVEL_NEUTRO:
		return 1.0 - (I.NIVEL_NEUTRO - n) * I.CRECIMIENTO_BAJO_NEUTRO
	return 1.0 + (n - I.NIVEL_NEUTRO) * I.CRECIMIENTO_SOBRE_NEUTRO


## Ritmo de crecimiento de un jugador que no juega nada.
static func sin_minutos(n: float) -> float:
	return A.CRECIMIENTO_SIN_MINUTOS + (n - I.NIVEL_NEUTRO) * I.SIN_MINUTOS_POR_NIVEL


## Multiplicador de la bajada por edad de los veteranos.
static func mult_bajada(n: float) -> float:
	return 1.0 - (n - I.NIVEL_NEUTRO) * I.BAJADA_POR_NIVEL


## Cambio de potencial por temporada de un joven (antes de la edad).
static func extra_potencial(n: float) -> float:
	return (n - I.NIVEL_NEUTRO) * I.POTENCIAL_POR_NIVEL


## Potencial extra de los juveniles que suben de la cantera.
static func extra_cantera(n: float) -> float:
	return (n - I.NIVEL_NEUTRO) * I.CANTERA_POTENCIAL_POR_NIVEL


# ================================================================ COSTO Y MEJORA

## Lo que cuesta pasar del nivel n al n + 1.
static func costo(n: int) -> int:
	if n >= I.NIVEL_MAXIMO:
		return 0
	var x := I.COSTO_BASE * exp(I.COSTO_CURVA * (n - 1))
	var paso := 10_000.0 if x < 1_000_000 else 100_000.0
	return int(roundf(x / paso) * paso)


## Lo que cuesta por temporada mantener el nivel actual.
func mantenimiento(club: String) -> int:
	var total := 0
	for n in range(1, nivel(club)):
		total += costo(n)
	return int(roundf(total * I.MANTENIMIENTO / 100_000.0) * 100_000.0)


func costo_mejora(club: String = "") -> int:
	return costo(nivel(club if club != "" else J.nombre_club))


## Mejora tus instalaciones un nivel. Devuelve {ok, texto}.
func mejorar() -> Dictionary:
	var club: String = J.nombre_club
	var n := nivel(club)
	if n >= I.NIVEL_MAXIMO:
		return {"ok": false, "texto": "Tus instalaciones ya están al máximo."}
	var precio := costo(n)
	if J.dinero < precio:
		return {"ok": false, "texto": "No te alcanza: la mejora cuesta %s y tienes %s." % [
			J.dinero_corto(precio), J.dinero_corto(J.dinero)]}
	J.dinero -= precio
	niveles[club] = n + 1
	J.guardar_partida()
	return {"ok": true, "texto": "¡Instalaciones mejoradas al nivel %d!" % (n + 1)}


## Los clubes de tu liga ordenados por nivel: [{club, nivel}]
func ranking_liga() -> Array:
	var lista := []
	for club in J.clubes_de_la_liga():
		lista.append({"club": club, "nivel": nivel(club)})
	lista.sort_custom(func(a, b): return a.nivel > b.nivel)
	return lista


# ================================================================ TEMPORADA

func empezar_temporada() -> void:
	acumulado = 0.0
	jornadas = 0


func despues_de_jornada() -> void:
	acumulado += nivel(J.nombre_club)
	jornadas += 1


## Al terminar la temporada (con el presupuesto nuevo ya dado): los clubes
## de la IA invierten si están por debajo de lo que les corresponde.
func inversion_ia() -> void:
	ultimas_mejoras = []
	var m = J.mercado
	for par in m.clubes_de_ligas():
		var club: String = par.club
		if m.es_tu_club(club):
			continue
		var natural := nivel_natural(club)
		var meta := mini(I.NIVEL_MAXIMO, roundi(natural) + I.AMBICION_IA)
		for i in I.IA_MEJORAS_POR_TEMPORADA:
			var n := nivel(club)
			if n >= meta:
				break
			var parte: float = I.IA_PARTE_PRESUPUESTO_URGENTE if n < natural - 2.0 else I.IA_PARTE_PRESUPUESTO
			var precio := costo(n)
			if precio > m.dinero_de(club) * parte:
				break
			m.sumar_dinero(club, -precio)
			niveles[club] = n + 1
			ultimas_mejoras.append({"club": club, "nivel": n + 1, "costo": precio})
	for c in m.clubes_exteriores():
		var n := nivel(c.nombre)
		if n < mini(I.NIVEL_MAXIMO, roundi(nivel_natural(c.nombre)) + I.AMBICION_IA) \
				and randf() < I.PROB_MEJORA_EXTERIOR:
			niveles[c.nombre] = n + 1


# ================================================================ GUARDAR

func guardar() -> Dictionary:
	return {"niveles": niveles, "acumulado": acumulado, "jornadas": jornadas,
		"ultimas_mejoras": ultimas_mejoras}


## Partidas de antes de las instalaciones: cada club toma su nivel inicial.
func cargar(d) -> void:
	nueva_carrera()
	if typeof(d) != TYPE_DICTIONARY:
		return
	var n = d.get("niveles", {})
	if typeof(n) == TYPE_DICTIONARY:
		for club in n:
			niveles[str(club)] = clampi(int(n[club]), 1, I.NIVEL_MAXIMO)
	acumulado = float(d.get("acumulado", 0.0))
	jornadas = int(d.get("jornadas", 0))
	var u = d.get("ultimas_mejoras", [])
	if typeof(u) == TYPE_ARRAY:
		for x in u:
			ultimas_mejoras.append({"club": str(x.club), "nivel": int(x.nivel), "costo": int(x.get("costo", 0))})
