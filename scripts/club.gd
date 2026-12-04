extends RefCounted
## TU CLUB: el estadio (niveles 1 a 5), el ánimo de la afición y el precio
## de las entradas. Lo usa Juego como "Juego.estadio" y la pantalla Club.
## Solo existe para tu club (los de la IA no lo usan).
## Los números para afinar están en datos/club.gd.

const K = preload("res://datos/club.gd")

var J  # el autoload Juego

## Nivel del estadio (1 a 5).
var nivel: int = 1
## Nivel en obra (0 = ninguna): se inaugura al empezar la temporada siguiente.
var obra: int = 0
## Ánimo de la afición (0 a 100).
var animo: float = K.ANIMO_INICIAL
## "barato", "normal" o "caro".
var precio: String = "normal"
## Gente que iba con el estadio inicial lleno: fija el precio de la entrada
## (así, al empezar, el presupuesto queda igual que antes de existir el estadio).
var asistencia_ref: int = 0
## Esta temporada: dinero de entradas, partidos de local de liga y de todo.
var entradas: int = 0
var locales_liga: int = 0
var ultima_asistencia: int = 0
## Racha: positiva = victorias seguidas, negativa = derrotas seguidas.
var racha: int = 0


func _init(juego) -> void:
	J = juego


# ================================================================ INICIO

func nueva_carrera() -> void:
	llegar_a(J.nombre_club)


## Llegas a un club: su estadio, afición neutra y precio normal.
func llegar_a(club: String) -> void:
	nivel = nivel_inicial(club)
	obra = 0
	animo = K.ANIMO_INICIAL
	precio = "normal"
	asistencia_ref = mini(capacidad(nivel), demanda_base(club))
	entradas = 0
	locales_liga = 0
	ultima_asistencia = 0
	racha = 0


func _rep(club: String) -> float:
	return float(J.mercado.info_club(club).rep)


## Gente que quiere ir (ánimo 50, precio normal).
func demanda_base(club: String = "") -> int:
	if club == "":
		club = J.nombre_club
	return int(K.DEMANDA_BASE * exp(K.DEMANDA_CURVA * (_rep(club) - 50.0)))


## El estadio más grande que esa gente llena.
func nivel_inicial(club: String) -> int:
	var d := demanda_base(club)
	var n := 1
	for i in K.CAPACIDAD.size():
		if K.CAPACIDAD[i] <= d:
			n = i + 1
	return n


static func capacidad(n: int) -> int:
	return int(K.CAPACIDAD[clampi(n, 1, K.CAPACIDAD.size()) - 1])


static func nombre_nivel(n: int) -> String:
	return str(K.NOMBRE_NIVEL[clampi(n, 1, K.NOMBRE_NIVEL.size()) - 1])


# ================================================================ ENTRADAS

## Gente que quiere ir hoy (con el ánimo y el precio actuales).
func demanda() -> int:
	var d := float(demanda_base()) * (1.0 + K.DEMANDA_ANIMO * (animo - 50.0) / 50.0)
	return int(d * float(K.PRECIOS[precio][2]))


## Gente que va a un partido de local.
func asistencia(n: int = -1) -> int:
	return mini(capacidad(nivel if n < 0 else n), demanda())


## Precio de una entrada normal: sale de los ingresos comerciales del club.
func precio_entrada() -> float:
	var comercial: float = J.mercado.ingreso_comercial(J.nombre_club)
	return comercial * K.PARTE_ENTRADAS / (_locales_por_temporada() * maxf(1.0, float(asistencia_ref)))


## Partidos de local de liga en una temporada (19 en la Premier, 23 abajo).
func _locales_por_temporada() -> float:
	return maxf(1.0, J.total_jornadas() / 2.0)


## Dinero de un partido de local (con el estadio "n", por defecto el actual).
func ingreso_partido(n: int = -1) -> int:
	return int(asistencia(n) * precio_entrada() * float(K.PRECIOS[precio][1]))


## Patrocinios (lo comercial sin las entradas).
func patrocinios() -> int:
	return int(J.mercado.ingreso_comercial(J.nombre_club) * (1.0 - K.PARTE_ENTRADAS))


## Entradas de la temporada: lo cobrado más lo que falta de liga (estimado).
func entradas_estimadas() -> int:
	if J.temporada_terminada():
		return entradas
	var faltan := maxi(0, int(_locales_por_temporada()) - locales_liga)
	return entradas + faltan * ingreso_partido()


# ================================================================ ESTADIO

## Lo que cuesta subir al nivel "n" (según la fama y la liga del club).
func costo(n: int) -> int:
	if n < 2 or n > K.CAPACIDAD.size():
		return 0
	var x: float = precio_entrada() * (capacidad(n) - capacidad(n - 1)) * _locales_por_temporada() * K.TEMPORADAS_RECUPERO
	var paso := 10_000.0 if x < 1_000_000 else 100_000.0
	return int(maxf(paso, roundf(x / paso) * paso))


func puede_mejorar() -> bool:
	return obra == 0 and nivel < K.CAPACIDAD.size() and J.dinero >= costo(nivel + 1)


## Empieza la obra del nivel siguiente (se paga ya).
func mejorar() -> bool:
	if not puede_mejorar():
		return false
	var c := costo(nivel + 1)
	J.dinero -= c
	J.mercado.balance.gastado = int(J.mercado.balance.gastado) + c
	obra = nivel + 1
	J.guardar_partida()
	return true


func cambiar_precio(p: String) -> void:
	if K.PRECIOS.has(p):
		precio = p
		J.guardar_partida()


# ================================================================ PARTIDOS

## Después de cada partido de tu club (antes que la directiva).
func despues_del_partido(r: Dictionary) -> void:
	var gf := int(r.goles_tuyos)
	var gc := int(r.goles_rival)
	var pts := 3 if gf > gc else (1 if gf == gc else 0)
	if pts == 3:
		racha = maxi(racha, 0) + 1
	elif pts == 0:
		racha = mini(racha, 0) - 1
	else:
		racha = 0
	var cambio: float = (pts - J.carrera.puntos_esperados(str(r.rival), bool(r.local))) * K.ANIMO_POR_PUNTO
	if J.carrera.es_derbi(J.nombre_club, str(r.rival)):
		cambio *= K.ANIMO_FACTOR_DERBI
	if racha <= -3:
		cambio -= K.ANIMO_RACHA_MALA
	elif racha >= 3:
		cambio += K.ANIMO_RACHA_BUENA
	cambio += float(K.PRECIOS[precio][3])
	cambio += (K.ANIMO_INICIAL - animo) * K.ANIMO_REGRESO
	# De local: se cobra la entrada (antes de mover el ánimo: la gente ya compró).
	if bool(r.local) and not bool(r.get("neutral", false)):
		ultima_asistencia = asistencia()
		if str(r.get("comp", "")) == J.liga_id:
			locales_liga += 1
			entradas += ingreso_partido()
		else:
			entradas += int(ingreso_partido() * K.FACTOR_COPA)
	animo = clampf(animo + cambio, 0.0, 100.0)


## Goles esperados de tu club jugando de local: × esto.
func factor_local() -> float:
	return 1.0 + K.LOCAL_MAXIMO * (animo - 50.0) / 50.0


## Cuánto cambia la confianza de la directiva por el ánimo (por partido).
func efecto_directiva() -> float:
	if animo < K.ANIMO_ENOJO:
		return K.CONFIANZA_ENOJO * (K.ANIMO_ENOJO - animo) / K.ANIMO_ENOJO
	if animo > K.ANIMO_FELIZ:
		return K.CONFIANZA_FELIZ
	return 0.0


# ================================================================ TEMPORADA

## Al terminar la temporada (títulos, ascenso o descenso).
func fin_de_temporada(titulos: int, sube: bool, baja: bool) -> void:
	var cambio: float = titulos * K.ANIMO_TITULO
	if sube:
		cambio += K.ANIMO_ASCENSO
	if baja:
		cambio += K.ANIMO_DESCENSO
	animo = clampf(animo + cambio, 0.0, 100.0)


## Al empezar la temporada: se inaugura la obra y se reinician las entradas.
## Devuelve true si se estrenó estadio.
func empezar_temporada() -> bool:
	entradas = 0
	locales_liga = 0
	racha = 0
	if obra > nivel:
		nivel = obra
		obra = 0
		animo = clampf(animo + K.ANIMO_ESTADIO_NUEVO, 0.0, 100.0)
		return true
	obra = 0
	return false


# ================================================================ GUARDAR

func guardar() -> Dictionary:
	return {"nivel": nivel, "obra": obra, "animo": animo, "precio": precio, "asistencia_ref": asistencia_ref,
		"entradas": entradas, "locales_liga": locales_liga, "ultima_asistencia": ultima_asistencia, "racha": racha}


## Partidas de antes del estadio: se arma con el club actual.
func cargar(d) -> void:
	if typeof(d) != TYPE_DICTIONARY or d.is_empty():
		llegar_a(J.nombre_club)
		return
	nivel = clampi(int(d.get("nivel", 1)), 1, K.CAPACIDAD.size())
	obra = int(d.get("obra", 0))
	animo = float(d.get("animo", K.ANIMO_INICIAL))
	precio = str(d.get("precio", "normal"))
	if not K.PRECIOS.has(precio):
		precio = "normal"
	asistencia_ref = int(d.get("asistencia_ref", 0))
	if asistencia_ref <= 0:
		asistencia_ref = mini(capacidad(nivel), demanda_base())
	entradas = int(d.get("entradas", 0))
	locales_liga = int(d.get("locales_liga", 0))
	ultima_asistencia = int(d.get("ultima_asistencia", 0))
	racha = int(d.get("racha", 0))
