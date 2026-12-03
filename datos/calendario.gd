extends RefCounted
## FECHAS DE LA TEMPORADA Y DATOS DE LAS COPAS.
## Las fechas son las de la temporada real 2026-27. Para las temporadas
## siguientes se corren 52 semanas (y una más cada 5-6 años), así siempre
## caen en el mismo día de la semana: sábado de liga, martes de Champions...
## Cada fecha es [año, mes, día] de la temporada 2026-27.

const ANIO_BASE := 2026

# ============================================================ LIGAS
## Cada liga juega sus jornadas los sábados entre "inicio" y "fin" (la última
## jornada cae justo en "fin", todos a la misma hora). Si no alcanzan los
## sábados, se agregan jornadas entre semana ("dia_semana": 2 martes, 3 miércoles).
## "sin_fecha": sábados en que esa liga no juega (selecciones, rondas de FA Cup).
const LIGAS := {
	"premier": {"inicio": [2026, 8, 22], "fin": [2027, 5, 30], "dia_semana": 3,
		"sin_fecha": [[2026, 9, 26], [2026, 10, 3], [2026, 11, 14], [2027, 3, 27],
			[2027, 1, 9], [2027, 2, 13], [2027, 3, 6], [2027, 4, 3], [2027, 4, 24], [2027, 5, 22]]},
	"championship": {"inicio": [2026, 8, 15], "fin": [2027, 5, 1], "dia_semana": 2,
		"sin_fecha": [[2026, 9, 26], [2026, 10, 3], [2027, 1, 9], [2027, 2, 13]]},
	"league_one": {"inicio": [2026, 8, 15], "fin": [2027, 5, 1], "dia_semana": 2,
		"sin_fecha": [[2026, 11, 7], [2026, 12, 5], [2027, 1, 9], [2027, 2, 13]]},
}
## Ligas inventadas o nuevas: usan esta.
const LIGA_POR_DEFECTO := {"inicio": [2026, 8, 15], "fin": [2027, 5, 1], "dia_semana": 2, "sin_fecha": []}
## Fechas festivas en que juegan todas las ligas (entre Navidad y Año Nuevo).
const FESTIVOS := [[2026, 12, 29]]
## Semanas sin partidos de liga entre semana (selecciones).
const SEMANAS_SELECCIONES := [[2026, 9, 22], [2026, 9, 29], [2026, 10, 6], [2026, 11, 10], [2027, 3, 23]]

## Play-offs de ascenso (3º contra 6º y 4º contra 5º, ida y vuelta; final en Wembley).
const PLAYOFFS := {
	"championship": {"ida": [2027, 5, 7], "vuelta": [2027, 5, 11], "final": [2027, 5, 31]},
	"league_one": {"ida": [2027, 5, 8], "vuelta": [2027, 5, 12], "final": [2027, 5, 23]},
}

# ============================================================ COPAS
## FA Cup ("Copa FA"): sin partidos de desempate; si hay empate, alargue y penales.
## Ronda 1: League One, League Two y 32 amateurs. Ronda 3: entran Premier y Championship.
const FA_CUP := {
	"nombre": "Copa FA",
	"rondas": [
		{"nombre": "1.ª ronda", "fecha": [2026, 11, 7], "premio": 41000},
		{"nombre": "2.ª ronda", "fecha": [2026, 12, 5], "premio": 67000},
		{"nombre": "3.ª ronda", "fecha": [2027, 1, 9], "premio": 105000},
		{"nombre": "4.ª ronda", "fecha": [2027, 2, 13], "premio": 120000},
		{"nombre": "5.ª ronda", "fecha": [2027, 3, 6], "premio": 225000},
		{"nombre": "Cuartos de final", "fecha": [2027, 4, 3], "premio": 450000},
		{"nombre": "Semifinal", "fecha": [2027, 4, 24], "premio": 1000000, "neutral": true},
		{"nombre": "Final", "fecha": [2027, 5, 22], "premio": 2000000, "neutral": true, "premio_finalista": 1000000},
	],
}

## Copa de la Liga (la de los 92 clubes profesionales). Semis de ida y vuelta.
## Los clubes que juegan la Champions entran en la 3.ª ronda.
const COPA_LIGA := {
	"nombre": "Copa de la Liga",
	"rondas": [
		{"nombre": "1.ª ronda", "fecha": [2026, 8, 11], "premio": 0},
		{"nombre": "2.ª ronda", "fecha": [2026, 8, 25], "premio": 0},
		{"nombre": "3.ª ronda", "fecha": [2026, 9, 15], "premio": 0},
		{"nombre": "4.ª ronda", "fecha": [2026, 10, 27], "premio": 0},
		{"nombre": "Cuartos de final", "fecha": [2026, 12, 15], "premio": 0},
		{"nombre": "Semifinal", "fecha": [2027, 1, 12], "vuelta": [2027, 2, 2], "premio": 0},
		{"nombre": "Final", "fecha": [2027, 3, 21], "premio": 100000, "neutral": true, "premio_finalista": 50000},
	],
}

## Liga de Campeones: fase de liga de 36 clubes (8 partidos cada uno), del 9º
## al 24º juegan un repechaje, los 8 primeros van directo a octavos.
const CHAMPIONS := {
	"nombre": "Liga de Campeones",
	"jornadas": [[2026, 9, 8], [2026, 10, 13], [2026, 10, 20], [2026, 11, 3], [2026, 11, 24],
		[2026, 12, 8], [2027, 1, 19], [2027, 1, 27]],
	"rondas": [
		{"nombre": "Repechaje", "fecha": [2027, 2, 16], "vuelta": [2027, 2, 23], "premio": 1000000},
		{"nombre": "Octavos de final", "fecha": [2027, 3, 9], "vuelta": [2027, 3, 16], "premio": 11000000},
		{"nombre": "Cuartos de final", "fecha": [2027, 4, 6], "vuelta": [2027, 4, 13], "premio": 12500000},
		{"nombre": "Semifinal", "fecha": [2027, 4, 27], "vuelta": [2027, 5, 4], "premio": 15000000},
		{"nombre": "Final", "fecha": [2027, 6, 5], "premio": 6500000, "neutral": true, "premio_finalista": 0},
	],
	# Premios en dólares del juego (parecidos a los reales en euros).
	"premio_participar": 18600000,
	"premio_victoria": 2100000,
	"premio_empate": 700000,
	"premio_por_puesto": 275000,  # × (37 − puesto en la fase de liga)
	"premio_final": 18500000,     # por llegar a la final (el campeón suma "premio" de la Final)
}

## Cupos de la Champions por país (Inglaterra según la tabla de la Premier).
## Los dos países que mejor rinden en la Champions ganan un cupo extra para
## la temporada siguiente (en Inglaterra: el 5º de la Premier).
const CUPOS_CHAMPIONS := {
	"ext_espana": 4, "ext_alemania": 4, "ext_italia": 4, "ext_francia": 3,
	"ext_portugal": 2, "ext_holanda": 2,
}
const CUPOS_INGLATERRA := 4
## Primera temporada: Inglaterra empieza con 5 (como en 2025 y 2026) y España con 5.
const CUPO_EXTRA_INICIAL := ["premier", "ext_espana"]

## Dinero que la directiva adelanta al subir (para fichar en verano) y pagos
## de "paracaídas" a los que bajan de la Premier (dos temporadas).
const ADELANTO_ASCENSO := {"premier": 70000000, "championship": 3000000, "league_one": 400000}
const PARACAIDAS := [40000000, 30000000]

## Cuánto descansan en las copas los clubes de la IA. Probabilidad de que
## cada titular descanse (los grandes rotan contra rivales chicos).
const ROTACION_COPA_LIGA := 0.55
const ROTACION_FA_CUP := 0.35
const ROTACION_FA_CUP_TARDE := 0.12  # desde la 5.ª ronda


## Fecha [año, mes, día] → número de día (días desde 1970).
static func dia(f: Array) -> int:
	return int(Time.get_unix_time_from_datetime_dict({"year": f[0], "month": f[1], "day": f[2],
		"hour": 12, "minute": 0, "second": 0}) / 86400)


## Días que se corre la temporada "t" (1 = 2026-27) respecto de 2026-27:
## siempre un múltiplo de 7 (mismo día de la semana).
static func corrimiento(t: int) -> int:
	var anios := t - 1
	var semanas := roundi(anios * 365.2425 / 7.0)
	return semanas * 7


## Número de día → {anio, mes, dia, semana} (semana: 0 domingo ... 6 sábado).
static func fecha(n: int) -> Dictionary:
	var d := Time.get_datetime_dict_from_unix_time(n * 86400 + 43200)
	return {"anio": d.year, "mes": d.month, "dia": d.day, "semana": d.weekday}


const MESES := ["ene", "feb", "mar", "abr", "may", "jun", "jul", "ago", "sep", "oct", "nov", "dic"]
const DIAS := ["Dom", "Lun", "Mar", "Mié", "Jue", "Vie", "Sáb"]


## "Sáb 22 ago 2026"
static func texto(n: int, con_anio: bool = true) -> String:
	var f := fecha(n)
	var t := "%s %d %s" % [DIAS[f.semana], f.dia, MESES[f.mes - 1]]
	return t + (" %d" % f.anio if con_anio else "")
