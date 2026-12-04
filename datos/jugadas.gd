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
## Segundos que se ve el final de una jugada (texto) antes de seguir, y la
## pausa del reloj después.
const FIN_JUGADA := 1.25
const PAUSA_TRAS_JUGADA := 0.2
## Minutos de partido antes de una jugada clave en que el equipo que ataca ya
## lleva la pelota hacia el arco (en la cancha de fondo).
const MINUTOS_PREVIA := 5.0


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
## Píxeles de más alrededor de la ficha que aún agarran al jugador para el regate.
const REGATE_MARGEN_DEDO := 14.0
## Lo mínimo que hay que deslizar hacia arriba para que cuente como tiro.
const TIRO_MINIMO_PX := 15.0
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


# ============================================================ DEFENSA
## Las ocasiones del rival también se juegan: tu arco es el de arriba, tus
## defensores se mueven solos y tú solo eliges CUÁNDO meter la entrada.
## Cuántos ataques del rival juegas por cada gol esperado del rival.
const ATAQUES_POR_GOL := 2.5
const ATAQUES_MAX := 7
## Segundos de cada ataque rival (si se acaba el tiempo, defendiste).
const DEF_DURACION := 10.0
## Atacantes que trae el rival: 4 + su estilo (defensivo 4 ... ofensivo 6).
const DEF_ATACANTES := 4
## El rival no tira antes de esto.
const DEF_TIRO_MINIMO := 1.6
## Distancia a la que el atacante tira sí o sí, y hasta dónde se anima de lejos.
const DEF_TIRO_SEGURO := 15.0
const DEF_TIRO_LEJANO := 25.0
const DEF_PROB_TIRO_LEJANO := 0.3
## Con un defensor a menos de esto, el atacante puede buscar un pase.
const DEF_PASA_SI_PRESION := 3.6
const DEF_PROB_PASE := 0.4
const DEF_PASE_AVISO := 0.35
## Velocidades (× velocidad del jugador).
const DEF_VEL_CONDUCE := 0.82
const DEF_VEL_DESMARQUE := 0.7
const DEF_VEL_PRESION := 0.8
const DEF_VEL_COMPANEROS := 0.75
## ENTRADA A TIEMPO: con tu defensor a menos de DEF_ALCANCE del que lleva la
## pelota, un anillo se cierra sobre el atacante en DEF_CICLO segundos. La
## parte final (verde) es la ventana buena: dura base + (DEF tuyo − REG
## rival) × factor, entre MIN y MAX. Toca dentro de la ventana: entrada
## (gana según DEF/FIS contra REG/FIS). Fuera de la ventana: te pasa o falta.
## Si no tocas, al cerrarse el anillo el atacante intenta gambetearte.
const DEF_ALCANCE := 3.4
const DEF_CICLO := 1.0
## BARRIDA: deslizas el dedo (al menos DEF_DESLIZ_MIN_PX) y tu defensor se
## barre en esa dirección a DEF_BARRIDA_VEL m/s durante DEF_BARRIDA_DUR s.
## Si la barrida pasa a menos de DEF_BARRIDA_CONTACTO m del atacante (con el
## dedo desviado unos 35° todavía llega; 45° ya no), hay entrada; si
## no, queda DEF_BARRIDA_FALLA s en el piso.
const DEF_DESLIZ_MIN_PX := 24.0
const DEF_BARRIDA_VEL := 11.0
const DEF_BARRIDA_DUR := 0.3
const DEF_BARRIDA_CONTACTO := 0.8
const DEF_BARRIDA_FALLA := 0.9
const DEF_VENTANA_BASE := 0.2
const DEF_VENTANA_POR_PUNTO := 0.006
const DEF_VENTANA_MIN := 0.09
const DEF_VENTANA_MAX := 0.3
const DEF_ENTRADA_BASE := 0.62
const DEF_ENTRADA_POR_PUNTO := 0.018
## Entrar desde atrás (ya te pasó) es más difícil y más falta.
const DEF_DESDE_ATRAS := 0.5
## Entrada fuera de tiempo: falta (base + desde atrás + por defensor malo) o te pasa.
const DEF_FALTA_BASE := 0.35
const DEF_FALTA_ATRAS := 0.3
const DEF_FALTA_POR_PUNTO_MALO := 0.006
const DEF_ATURDIDO := 1.3
## Si no tocas: probabilidad de que te gambetee al cerrarse el anillo.
const DEF_GAMBETA_BASE := 0.55
const DEF_GAMBETA_POR_PUNTO := 0.015
## Tus compañeros meten la pierna (poco) si el atacante pasa pegado.
const DEF_ROBO_COMPANERO := 0.3
const DEF_RADIO_COMPANERO := 1.2
## Cortes de pase automáticos de tus defensores.
const DEF_CORTE_RADIO := 0.7
const DEF_CORTE_MENOS := 0.3
## Tiros tapados por tus defensores.
const DEF_PROB_BLOQUEO := 0.27
## Tiro rival: velocidad (m/s). Tu portero ataja solo (como el rival en tus jugadas).
const DEF_TIRO_VELOCIDAD := 19.0
const DEF_TIRO_VELOCIDAD_CALIDAD := 8.0
## Tu portero ataja seguro si la pelota pasa a menos de alcance × SEGURO, y
## con probabilidad DUDA si llega justo.
const DEF_PORTERO_SEGURO := 0.33
const DEF_PORTERO_DUDA := 0.3
## Penal: probabilidad de atajar (base + calidad del portero).
const DEF_PENAL_ATAJA := 0.18
const DEF_PENAL_ATAJA_CALIDAD := 0.12
## Tiro libre: chance de que la barrera lo tape.
const DEF_BARRERA := 0.15
const DEF_TIRO_LIBRE_MAX := 30.0
