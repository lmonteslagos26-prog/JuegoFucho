extends RefCounted
## AJUSTES DE LAS INSTALACIONES DE ENTRENAMIENTO (niveles 1 a 50).
## Todos los números que se pueden afinar están aquí.
##
## Cómo funcionan (resumen):
##  - Cada club tiene un nivel de 1 a 50. Nivel 1: una cancha alquilada.
##    Nivel 50: centro de entrenamiento de élite mundial.
##  - Las instalaciones son UNO de los factores del crecimiento, junto con la
##    edad, los minutos y el rendimiento (ver datos/ajustes.gd). Un juvenil
##    que no juega crece poco aunque tengas las mejores instalaciones.
##  - Cuenta el nivel PROMEDIO de la temporada: si mejoras a mitad de año,
##    la mejora cuenta solo para la parte que queda.

const NIVEL_MAXIMO := 50

## Nivel "normal": con él todo crece como antes de existir las instalaciones.
## Es más o menos el promedio de la Premier al empezar.
const NIVEL_NEUTRO := 35

# ============================================================ EFECTO EN LOS JUGADORES

## 1. Crecimiento hacia el potencial (la parte de la edad y los minutos).
## Por cada nivel bajo el neutro se crece un 0,65% menos; por cada nivel
## sobre el neutro, un 1% más. Nivel 1 → ×0,78 · nivel 35 → ×1,00 · nivel 50 → ×1,15
const CRECIMIENTO_BAJO_NEUTRO := 0.0065
const CRECIMIENTO_SOBRE_NEUTRO := 0.01

## 2. Los que casi no juegan: el entrenamiento es lo único que tienen.
## Sin minutos se crece a esta parte del ritmo normal (antes era siempre 0,35).
## Nivel 1 → 0,21 · nivel 35 → 0,35 · nivel 50 → 0,41
const SIN_MINUTOS_POR_NIVEL := 0.004

## 3. Veteranos (30+): ciencia del deporte, recuperación y gimnasio frenan
## la bajada por edad. Nivel 1 → bajan un 20% más · nivel 50 → un 9% menos.
const BAJADA_POR_NIVEL := 0.006

## 4. Potencial de los jóvenes (menores de 24): buenos entrenadores y
## buen trabajo diario suben un poco su techo cada año (y lo bajan si
## entrenan en malas condiciones). Por temporada, a los 16-20 años:
## nivel 1 → −0,7 · nivel 35 → 0 · nivel 50 → +0,3 (menos con la edad).
const POTENCIAL_POR_NIVEL := 0.02

## 5. Cantera: el potencial de los juveniles que suben del club.
## Nivel 1 → −4 · nivel 35 → 0 · nivel 50 → +1,8
const CANTERA_POTENCIAL_POR_NIVEL := 0.12

## Jugadores sin club: entrenan solos (nivel bajo).
const NIVEL_SIN_CLUB := 8

# ============================================================ COSTO

## Costo de pasar del nivel N al N+1 = COSTO_BASE × e^(COSTO_CURVA × (N − 1)).
## Cada nivel cuesta un ~16% más que el anterior (como en la vida real: lo
## básico es barato, la élite carísima).
##   1→2: 50 mil · 10→11: 190 mil · 20→21: 830 mil · 30→31: 3,6 M
##   35→36: 7,6 M · 40→41: 16 M · 45→46: 33 M · 49→50: 59 M
## Subir de 35 a 50 cuesta en total unos 390 M.
const COSTO_BASE := 50_000
const COSTO_CURVA := 0.1477

## Mantenimiento por temporada: esta parte de todo lo que costó llegar al
## nivel actual (se descuenta en el balance de fin de temporada).
## Nivel 20 → ~0,1 M · 35 → ~1,2 M · 45 → ~5,5 M · 50 → ~11 M por año.
const MANTENIMIENTO := 0.025

# ============================================================ NIVEL INICIAL

## Nivel al empezar la carrera de los clubes de la Premier (estimado según
## sus centros de entrenamiento reales: Menchester City, Liverpul, Arsenol,
## Chelsy y Tottenhem tienen los mejores; los recién ascendidos, los peores).
const NIVEL_INICIAL := {
	"Menchester City": 47, "Liverpul": 46, "Arsenol": 45, "Chelsy": 45, "Tottenhem": 45,
	"Menchester United": 43, "Brigthon": 40, "Aston Vella": 37, "Everten": 35,
	"Bornemouth": 35, "Newcastel": 34, "Sunderlund": 33, "Fulhem": 32, "Cristal Palace": 31,
	"Leds United": 31, "Notingham Forest": 29, "Brentfort": 28, "Ipswitch Town": 25,
	"Covintry City": 24, "Hul City": 22,
}
## El resto de los clubes: según su fama (reputación) y su liga.
## nivel = NIVEL_POR_FAMA_BASE + (reputación − 40) × NIVEL_POR_FAMA + ajuste de la liga
## Ej.: fama 99 → 48 (Real Madrit) · 74 → 32 · 60 → 23 · 30 → 4
const NIVEL_POR_FAMA_BASE := 10.0
const NIVEL_POR_FAMA := 0.65
## Ajuste por liga (por id de liga). Las ligas inglesas de abajo tienen
## menos dinero para instalaciones que clubes de fama parecida en Europa.
const AJUSTE_LIGA := {
	"championship": -2, "league_one": -6, "division5": -2,
	"ext_arabia": 4, "ext_usa": 2, "ext_league_two": -10, "ext_national": -14,
}

# ============================================================ LA IA

## Cada club de la IA quiere llegar a su nivel "natural" (el inicial, más
## o menos según cómo cambió su fama) + AMBICION_IA. Gasta en una mejora
## si cuesta como mucho esta parte de su presupuesto de fichajes.
const AMBICION_IA := 3
const IA_PARTE_PRESUPUESTO := 0.15
## Si está muy por debajo de lo que le corresponde, invierte con más ganas.
const IA_PARTE_PRESUPUESTO_URGENTE := 0.3
const IA_MEJORAS_POR_TEMPORADA := 2
## Niveles de instalaciones que se gana por cada punto de fama que sube.
const NIVEL_POR_PUNTO_DE_FAMA := 0.6
## Los clubes de otras ligas (sin presupuesto propio) mejoran con esta
## probabilidad por temporada si están bajo su nivel natural + ambición.
const PROB_MEJORA_EXTERIOR := 0.25
