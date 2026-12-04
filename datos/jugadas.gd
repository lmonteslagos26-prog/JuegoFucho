extends RefCounted
## JUGADAS CLAVE: los números del partido jugable (pantalla de partido).
## La lógica está en scripts/jugada_clave.gd y scripts/partido.gd.
## Distancias en metros, tiempos en segundos.


# ============================================================ PARTIDO
## Cuántas ocasiones te tocan por cada gol esperado de tu equipo (con 2,2 y
## 1,4 goles esperados juegas 3-4 jugadas). Mejor equipo, mejor táctica y más
## energía = más goles esperados = más ocasiones.
const OCASIONES_POR_GOL := 2.8
const OCASIONES_MIN := 1
const OCASIONES_MAX := 7
## Minutos de partido por segundo de reloj entre jugada y jugada.
const MINUTOS_POR_SEGUNDO := 6.0
## Segundos que se ve el marcador final antes de pasar a las notas.
const PAUSA_FINAL := 1.8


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
## Velocidades de la defensa (× su velocidad normal).
const PRESION_VELOCIDAD := 0.72
const ATRACCION_PELOTA := 0.25


# ============================================================ IA RIVAL
## La defensa rival piensa: uno presiona al que tiene la pelota (y un segundo
## lo encierra cerca del área o si el rival juega con esfuerzo alto), otros
## marcan a tus jugadores tapando la línea de pase, y los que sobran cubren
## el camino al arco. Todo depende de sus atributos (DEF = qué tan rápido lee
## la jugada y qué tan pegado marca; RIT = qué tan rápido llega), su energía y
## su táctica. Al principio de cada jugada tienes un respiro para mirar.
const IA_INICIO := 0.8            # segundos en que la defensa recién se acomoda
const IA_INICIO_VELOCIDAD := 0.4
const IA_RECALCULO := 0.3         # cada cuánto se reparten las marcas
## Rapidez con que corrige hacia dónde va (por segundo): defensor malo → bueno.
const IA_REACCION_MALO := 2.2
const IA_REACCION_BUENO := 6.5
## Esfuerzo del rival (Bajo, Normal, Alto): suma a la velocidad de presión.
const PRESION_POR_ESFUERZO := [-0.08, 0.0, 0.07]
## Con la pelota a menos de esto del arco, siempre hay un segundo que encierra.
const DOBLE_PRESION_ZONA := 22.0
const ENCIERRA_DISTANCIA := 2.8
## Marca: distancia al atacante (defensor malo → bueno) y cuánto se corre
## hacia la línea de pase (0 = entre el atacante y el arco).
const MARCA_LEJOS := 3.2
const MARCA_CERCA := 1.5
const MARCA_LINEA := 0.4
const MARCA_VELOCIDAD := 0.7
const COBERTURA_VELOCIDAD := 0.6
## Estilo del rival (Defensivo, Balanceado, Ofensivo): cuánto se mete atrás
## la línea (m) y cuánto se cierra al centro.
const ESTILO_LINEA := [-4.0, 0.0, 3.0]
const ESTILO_CERRADO := [0.15, 0.05, 0.0]
## Durante un pase, un defensor a menos de esto de la trayectoria va a cortarlo.
const ANTICIPA_RADIO := 6.0
## Un defensor al que le ganas por detrás (lo pasaste) quita menos.
const ROBO_DESDE_ATRAS := 0.6
## Defensor que se tiró a cortar y no llegó: queda vendido un momento.
const CORTE_FALLIDO := 0.5

## Portero: se adelanta para achicar (hasta PORTERO_SALIDA_MAX si es bueno),
## sale a tapar en el mano a mano y puede quedar en el piso si lo gambeteas.
const PORTERO_SALIDA_MIN := 0.3
const PORTERO_SALIDA_MAX := 1.8
## Cuánto se corre de lado hacia la pelota (1 = justo en la línea pelota-arco).
const PORTERO_CIERRA := 0.55
const PORTERO_VELOCIDAD := 3.5
const PORTERO_VELOCIDAD_SALIDA := 4.5
const PORTERO_ROBO_BASE := 0.4
const PORTERO_EN_EL_PISO := 1.6
## Pases dentro del área que pasan cerca del portero: los ataja.
const PORTERO_CORTE := 0.6
## Tiro suave (potencia menor a esto) con el portero adelantado: vaselina.
const VASELINA_POTENCIA := 0.45
const VASELINA_ATAJA := 0.3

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
## Un defensor bueno (DEF) se tira mejor a tapar: × (0,7 + 0,6 × calidad).
## Alcance del portero: base + calidad + lo que se mueve mientras viaja la pelota.
const PORTERO_BASE := 0.5
const PORTERO_CALIDAD := 1.0
const PORTERO_REACCION := 1.2
const PORTERO_REACCION_CALIDAD := 1.0
