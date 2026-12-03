extends RefCounted
## AJUSTES DEL MERCADO Y DEL DINERO: todos los números que se pueden afinar.
## El dinero funciona como en los juegos de mánager modernos:
##  - "Presupuesto de fichajes": lo que puedes gastar en traspasos. Las ventas
##    suman al momento.
##  - Al terminar la temporada se hace el balance del año:
##      + ingresos (TV, premio por el puesto, patrocinios y estadio)
##      + fondo de sueldos de la directiva (cubre una plantilla normal)
##      − sueldos pagados en la temporada
##      − mantenimiento de las instalaciones
##    Lo que queda se suma al presupuesto. Si el presupuesto pasa del tope de
##    ahorro, la directiva se queda con el exceso (lo usa en el club).
##  - "Límite de sueldos": cuánto puede pagar el club por semana en sueldos.
##    Pagar más que el fondo de sueldos sale de tu presupuesto de fichajes.
##  - No se cobra nada después de cada partido.


# ============================================================ PRESUPUESTO
## Presupuesto que da la directiva al terminar la temporada:
##   base de la liga + mérito por cada puesto ganado + parte comercial (fama)
## Los números de cada liga están en ligas.gd ("economia").
## Parte comercial = COMERCIAL_BASE × e^(COMERCIAL_CURVA × (reputación − 60))
## Ej.: reputación 95 → ~80 M, 80 → ~33 M, 60 → 10 M (en la Premier).
const COMERCIAL_BASE := 10_000_000
const COMERCIAL_CURVA := 0.06

## Límite de sueldos por semana: al empezar la carrera es lo que cada club
## ya paga × LIMITE_SUELDOS_HOLGURA. Después sube o baja con la reputación:
## cada punto de fama lo cambia un LIMITE_SUELDOS_CURVA (5%).
## Para clubes sin jugadores (tu club creado): SUELDOS_BASE × e^(CURVA × (rep − 60)).
const LIMITE_SUELDOS_HOLGURA := 1.25
const LIMITE_SUELDOS_BASE := 600_000
const LIMITE_SUELDOS_CURVA := 0.05
## Al cambiar de liga el límite se ajusta a lo que paga la nueva liga:
## × (sueldos nueva / sueldos vieja) ^ exponente (uno para subir y otro para bajar).
## Ej.: de la Championship (0,3) a la Premier (1,0) → × 2,8; al revés → × 0,46
## (los contratos traen rebaja por descenso, pero no tan grande).
## Al subir a la Premier el límite es al menos el de un club de su fama ahí.
const LIMITE_SUELDOS_SUBIDA := 0.85
const LIMITE_SUELDOS_BAJADA := 0.65

## Jugadores que mira la IA en cada búsqueda (la mitad, los mejores; el
## resto al azar). Menos = más rápido; más = fichajes un poco mejores.
const IA_CANDIDATOS_MAXIMOS := 60

## La IA guarda una parte del presupuesto y no lo gasta todo de una vez.
const IA_RESERVA := 0.1

## Fondo de sueldos: la directiva cubre sueldos hasta esta parte del límite
## (0,8 = lo que pagaba el club al empezar la carrera). Cada peso de sueldo
## por encima sale del presupuesto de fichajes; cada peso por debajo suma.
const FONDO_SUELDOS := 0.8
## Semanas de sueldo que se pagan en una temporada (se reparten entre las jornadas).
const SEMANAS_POR_TEMPORADA := 52.0

## Tope de ahorro: el presupuesto de fichajes no puede pasar de esta parte
## de los ingresos del año (TV + premio + patrocinios). Lo que sobra se lo
## queda la directiva. Así el dinero no se acumula sin fin.
## Ej. en la Premier: un grande (ingresos ~145 M) guarda hasta ~290 M;
## un club chico (~30 M) hasta ~60 M.
const TOPE_AHORRO := 2.0


# ============================================================ REPUTACIÓN
## Cada temporada la fama del club se mueve según lo que se esperaba de él:
## terminar más arriba de lo esperado sube la reputación (y con ella los
## ingresos y los jugadores que quieren venir).
const REPUTACION_POR_PUESTO := 0.35
const REPUTACION_CAMBIO_MAXIMO := 3.0
const REPUTACION_POR_TITULO := 1.0
## Cada temporada la fama vuelve un poco hacia la histórica del club (la de
## ligas.gd): un grande que tiene un mal año sigue siendo un grande.
const REPUTACION_VUELTA_HISTORICA := 0.12


# ============================================================ VALOR DE LOS JUGADORES
## Valor de un jugador de 80 en su mejor edad, con contrato largo.
## Cada punto de media multiplica el valor por e^VALOR_CURVA (~16% por punto):
## 90 → ~135 M, 85 → ~63 M, 80 → 30 M, 75 → ~14 M, 70 → ~6,7 M, 65 → ~3,2 M.
const VALOR_80 := 30_000_000
const VALOR_CURVA := 0.15
## Los porteros valen menos que los jugadores de campo de la misma media.
const FACTOR_PORTERO := 0.65
const VALOR_MINIMO := 100_000

## Los jóvenes valen por lo que pueden llegar a ser: su "media de mercado"
## suma esta parte de lo que les falta para llegar al potencial.
const PESO_POTENCIAL := {
	15: 0.6, 16: 0.6, 17: 0.55, 18: 0.5, 19: 0.45, 20: 0.4, 21: 0.34, 22: 0.27,
	23: 0.2, 24: 0.14, 25: 0.08, 26: 0.04,
}
## Desde los 29 años el valor baja.
const FACTOR_EDAD := {29: 0.9, 30: 0.75, 31: 0.6, 32: 0.45, 33: 0.33, 34: 0.22, 35: 0.14}
const FACTOR_EDAD_MINIMO := 0.08
## Años de contrato que le quedan → parte del valor que se paga.
## Con 0 (termina esta temporada) se puede ir gratis: vale poco.
const FACTOR_CONTRATO := [0.4, 0.8, 0.93, 1.0]
## En enero, un jugador en su último año vale todavía menos.
const FACTOR_CONTRATO_ENERO := 0.28


# ============================================================ SUELDOS
## Sueldo semanal en la Premier de un jugador de 70 en un club medio.
## Cada punto de media sube el sueldo ~12%: 90 → ~275 mil, 85 → ~150 mil,
## 80 → ~83 mil, 75 → ~45 mil, 70 → 25 mil, 65 → ~14 mil.
const SUELDO_70 := 25_000
const SUELDO_CURVA := 0.12
const SUELDO_MINIMO := 1_000
## Los muy jóvenes cobran menos.
const FACTOR_SUELDO_EDAD := {16: 0.3, 17: 0.35, 18: 0.45, 19: 0.55, 20: 0.65, 21: 0.75, 22: 0.85, 23: 0.93}
## Los clubes famosos pagan más: ×0.8 con reputación 60, ×1.2 con 100.
const SUELDO_POR_REPUTACION := 0.01


# ============================================================ NEGOCIACIÓN
## Lo que pide un club por su jugador = valor × importancia × ...
const IMPORTANCIA_ESTRELLA := 1.5      # uno de los 3 mejores del club
const IMPORTANCIA_TITULAR := 1.25
const IMPORTANCIA_SUPLENTE := 0.9
const IMPORTANCIA_TRANSFERIBLE := 0.8  # el club lo puso en venta
const EXTRA_JOVEN_PROMESA := 1.2       # 21 años o menos con gran potencial
const EXTRA_ENERO := 1.15              # en enero cuesta más sacar a un titular
const EXTRA_CLUB_MAS_GRANDE := 1.2     # un club grande no le vende barato a uno chico
const EXTRA_SIN_RECAMBIO := 1.3        # si se queda sin jugadores en ese puesto
## Todo lo anterior junto nunca pasa de esto (× el valor).
const PRECIO_MAXIMO := 1.8
## Ofertas: desde esta parte de lo pedido el club hace una contraoferta.
const CONTRAOFERTA_DESDE := 0.75
## Ofertas fallidas por jugador y ventana antes de que el club corte la negociación.
const PACIENCIA := 3

## El jugador: cuánto le importa bajar de club.
## Reticencia = 1 + (fama de su club − fama del nuevo) / RETICENCIA_FAMA
##              + (su media − nivel del nuevo club − 2) / RETICENCIA_NIVEL
## Con reticencia mayor que RETICENCIA_MAXIMA no quiere ni hablar.
const RETICENCIA_FAMA := 45.0
const RETICENCIA_NIVEL := 22.0
const RETICENCIA_MAXIMA := 1.65
## Al cambiar de club pide al menos su sueldo actual × esto.
const SUBA_AL_CAMBIAR := 1.1
## Margen secreto que acepta por debajo de lo que pide (0 a 4%).
const TOLERANCIA_SUELDO := 0.04


# ============================================================ VENTANAS
## Verano: desde la pretemporada hasta el 1 de septiembre.
## Invierno: del 1 de enero al 1 de febrero (como en Inglaterra).
## Se cuentan las jornadas de tu liga que caen en esas fechas.
const CIERRE_VERANO := [9, 1]
const CIERRE_INVIERNO := [2, 1]
## (Solo si una liga no tiene fechas.)
const VERANO_HASTA_JORNADA := 3
const INVIERNO_DURACION := 3

## Cuántos fichajes hace como máximo un club de la IA por ventana.
## (Los libres no cuentan.)
const IA_FICHAJES_VERANO := 5
const IA_FICHAJES_INVIERNO := 2
## Rondas de fichajes de la IA en la pretemporada (antes de la jornada 1).
const IA_RONDAS_PRETEMPORADA := 5
## Probabilidad de que un club de la IA se mueva en cada jornada de la ventana.
const IA_PROB_JORNADA_VERANO := 0.5
const IA_PROB_JORNADA_INVIERNO := 0.3

## Ofertas por tus jugadores: probabilidad de que cada club de la IA mire tu
## plantilla en cada ronda, y cuántas ofertas puede haber a la vez.
const PROB_INTERES_TUS_JUGADORES := 0.12
const OFERTAS_MAXIMAS := 4

## Plantilla: mínimos por puesto y tamaño ideal.
const MINIMO_POR_PUESTO := {"POR": 2, "DEF": 7, "MED": 6, "DEL": 4}
const PLANTILLA_IDEAL := 23
const PLANTILLA_MAXIMA := 26
const PLANTILLA_MINIMA := 20

## Nivel (media del 11) que la IA busca según su reputación:
## nivel = NIVEL_OBJETIVO_BASE + (reputación − 60) × NIVEL_OBJETIVO_POR_FAMA
## Ej.: 95 → ~86, 80 → ~81, 60 → 74.
const NIVEL_OBJETIVO_BASE := 74.0
const NIVEL_OBJETIVO_POR_FAMA := 0.34
## Pero nunca menos que la media de su liga + esto (negativo = un poco por
## debajo). Así los recién ascendidos se refuerzan para competir.
const NIVEL_OBJETIVO_LIGA := -2.0

## Al descender, los jugadores que están muy por encima de la nueva liga
## (media de la liga + DESCENSO_MEDIA_SOBRE_LIGA) se van con esta
## probabilidad, hasta DESCENSO_VENTAS_MAXIMAS por club.
const DESCENSO_MEDIA_SOBRE_LIGA := 5.0
const DESCENSO_PROB_VENTA := 0.85
const DESCENSO_VENTAS_MAXIMAS := 5

## Los grandes no le venden sus estrellas a un rival de su liga
## (salvo que les quede 1 año o menos de contrato).
const PROTEGER_ESTRELLAS := true

## Contratos al fichar (años) según la edad.
const ANIOS_CONTRATO := {23: 5, 27: 4, 30: 3, 99: 2}


# ============================================================ CESIONES Y LIBRES
## Juveniles que sube cada club por año como máximo (si le faltan jugadores).
const CANTERA_MAXIMA := 2
## Si la media de la liga pasa de su media normal (ajustes.gd, NIVELES_LIGA),
## todos los jugadores bajan esta parte del exceso al final de la temporada.
const NORMALIZAR_EXCESO := 0.35

## Edad máxima para ceder a un jugador.
const EDAD_MAXIMA_CESION := 23
## Los libres que nadie ficha: probabilidad de retirarse (31+) o de irse al extranjero.
const PROB_RETIRO_LIBRE := 0.6
const PROB_LIBRE_AL_EXTRANJERO := 0.7
## Los libres piden más sueldo (no se paga traspaso).
const EXTRA_SUELDO_LIBRE := 1.15
