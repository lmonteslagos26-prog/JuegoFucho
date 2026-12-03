extends RefCounted
## JUGADAS CLAVE: los números del partido jugable (pantalla de partido).
## La lógica está en scripts/jugada_clave.gd y scripts/partido.gd.
## Distancias en metros, tiempos en segundos.


# ============================================================ PARTIDO
## Cuántas ocasiones te tocan por cada gol esperado de tu equipo (con 2,2 y
## 1,4 goles esperados juegas 3-4 jugadas). Mejor equipo, mejor táctica y más
## energía = más goles esperados = más ocasiones.
const OCASIONES_POR_GOL := 2.2
const OCASIONES_MIN := 1
const OCASIONES_MAX := 7
## Minutos de partido por segundo de reloj entre jugada y jugada.
const MINUTOS_POR_SEGUNDO := 6.0


# ============================================================ JUGADA
## Segundos que dura cada jugada antes de que el rival recupere la pelota.
const DURACION := 12.0
## Velocidad al trotar y al regatear: base + ritmo (RIT) × factor.
const VELOCIDAD_BASE := 3.0
const VELOCIDAD_POR_RITMO := 0.03
const VELOCIDAD_REGATE := 4.0
const REGATE_POR_RITMO := 0.04
## Cuánto avanza el regate por cada metro que arrastras (y el máximo).
const REGATE_POR_ARRASTRE := 1.6
const REGATE_MAXIMO := 12.0
## Duelo con un defensor: a esta distancia intenta quitarte la pelota.
## Probabilidad de robo = base + (DEF rival − tu regate) × factor.
const RADIO_ENTRADA := 1.6
const ROBO_BASE := 0.45
const ROBO_POR_PUNTO := 0.02
## Regateando (arrastre) proteges mejor la pelota que parado.
const ROBO_REGATEANDO := 0.6
## Segundos que queda "pasado" un defensor que pierde el duelo.
const ATURDIDO := 1.6
## Los defensores (por ahora sin IA): presiona el más cercano, el resto se
## corre un poco hacia la pelota.
const PRESION_VELOCIDAD := 0.7
const ATRACCION_PELOTA := 0.25

## Pase: el error crece con la distancia y baja con el pase (PAS).
const ERROR_PASE_BASE := 0.3
const ERROR_PASE_POR_METRO := 0.035
## Un compañero controla la pelota si le llega a menos de esto (+ ritmo).
const ALCANCE_CONTROL := 2.0
## Un defensor a menos de esto de la línea del pase puede cortarlo.
const RADIO_CORTE := 1.5
const CORTE_BASE := 0.5
const CORTE_POR_PUNTO := 0.015

## Tiro: el error crece con la distancia y la potencia, baja con el tiro (TIR).
const ERROR_TIRO_BASE := 0.3
const ERROR_TIRO_POR_METRO := 0.05
const ERROR_POR_POTENCIA := 0.5
## Velocidad del tiro (m/s) según la potencia del deslizamiento (0 a 1).
const TIRO_LENTO := 14.0
const TIRO_EXTRA := 18.0
## Un defensor a menos de esto de la línea del tiro puede taparlo.
const RADIO_BLOQUEO := 1.0
const PROB_BLOQUEO := 0.45
## Alcance del portero: base + calidad + lo que se mueve mientras viaja la pelota.
const PORTERO_BASE := 0.5
const PORTERO_CALIDAD := 1.2
const PORTERO_REACCION := 2.0
const PORTERO_REACCION_CALIDAD := 1.4
