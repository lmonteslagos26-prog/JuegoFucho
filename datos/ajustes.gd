extends RefCounted
## AJUSTES DEL JUEGO: todos los números que se pueden "afinar" están aquí.
## Cambiar un número de este archivo cambia cómo se juegan los partidos y
## cómo crecen los jugadores, sin tocar el resto del código.
##
## Orden de los atributos de carta (jugadores de campo):
##   0 RIT ritmo, 1 TIR tiro, 2 PAS pase, 3 REG regate, 4 DEF defensa, 5 FIS físico
## Porteros:
##   0 EST estirada, 1 MAN manejo, 2 SAQ saque, 3 REF reflejos, 4 VEL velocidad, 5 COL colocación


# ============================================================ PARTIDOS

## Goles esperados de un partido entre dos equipos iguales.
## Calibrado con la Premier real: ~2,8 goles por partido,
## 45% gana el local, 25% empate, 30% gana la visita.
const GOLES_BASE_LOCAL := 1.50
const GOLES_BASE_VISITA := 1.19
## Goles "compartidos" por los dos equipos: hace que los marcadores de ambos
## se parezcan un poco (partidos abiertos o cerrados) y sube los empates.
const GOLES_COMPARTIDOS := 0.2
## Cuánto pesa cada punto de diferencia entre ataque y defensa rival.
const SENSIBILIDAD := 0.07
## Por liga: la Championship es más pareja que la Premier (cualquiera le
## gana a cualquiera), así que ahí la diferencia de nivel pesa menos.
## En la Premier pesa más: los grandes ganan más seguido (campeón de 80-95 puntos).
const SENSIBILIDAD_LIGA := {"championship": 0.8, "premier": 1.25}
## Jerarquía de los grandes: un club cuyo 11 ideal está X puntos sobre el
## promedio de su liga juega cada partido con DOMINIO × X² puntos extra
## (aunque rote o llegue cansado: su plantel es profundo). Ej. con 0,1:
## +2 → +0,4 · +5 → +2,5 · +7 → +4,9. Bajo el promedio no cambia nada.
## Así el mejor de la Premier se escapa (campeón de 85-95 puntos) sin
## hundir más a los de abajo.
const DOMINIO_LIGA := {"premier": 0.1}
## Qué tanto cambia un equipo de un día a otro (días buenos y malos).
const VARIACION_DIA := 0.10
## 3 de cada 4 goles tienen asistencia.
const PROB_ASISTENCIA := 0.75

## Cuánto deciden los atributos frente a la media del jugador (0 = solo media,
## 1 = solo atributos). Con 0.6 un buen tirador ataca más que otro de su
## misma media, pero la media sigue contando.
const MEZCLA_ATRIBUTOS := 0.6

## Qué aporta cada puesto al ATAQUE y a la DEFENSA del equipo, quién marca
## y quién asiste según su puesto: ver datos/tacticas.gd (PUESTOS, PESO_GOL).

## Qué atributos usa cada posición para atacar: [RIT, TIR, PAS, REG, DEF, FIS]
const ATRIBUTOS_ATAQUE := {
	"DEF": [0.35, 0.05, 0.40, 0.15, 0.0, 0.05],
	"MED": [0.10, 0.20, 0.40, 0.25, 0.0, 0.05],
	"DEL": [0.20, 0.45, 0.05, 0.20, 0.0, 0.10],
}
## Qué atributos usa cada posición para defender.
## Porteros: [EST, MAN, SAQ, REF, VEL, COL]
const ATRIBUTOS_DEFENSA := {
	"POR": [0.25, 0.15, 0.05, 0.30, 0.0, 0.25],
	"DEF": [0.20, 0.0, 0.05, 0.0, 0.50, 0.25],
	"MED": [0.10, 0.0, 0.20, 0.0, 0.40, 0.30],
	"DEL": [0.20, 0.0, 0.0, 0.0, 0.40, 0.40],
}
## Quién marca: tiro sobre todo, algo de regate y físico (cabezazos).
const ATRIBUTOS_GOL := [0.05, 0.65, 0.0, 0.15, 0.0, 0.15]
## Quién asiste: pase sobre todo, luego regate y ritmo.
const ATRIBUTOS_ASISTENCIA := [0.15, 0.0, 0.55, 0.30, 0.0, 0.0]

## La rotación (quién descansa) ahora depende de la energía de cada
## jugador: ver datos/tacticas.gd.


# ============================================================ DESARROLLO
## Al terminar cada temporada todos los jugadores cambian:
##  - Edad: los jóvenes crecen hacia su potencial; desde los 30 empiezan a bajar.
##  - Minutos: el que juega crece más rápido; el que no juega se estanca.
##  - Rendimiento: una gran temporada sube media y potencial; una mala los baja.
##  - Liga: lo que haces en una liga chica vale menos (ver NIVELES_LIGA).

## Parte de la distancia al potencial que se recorre en una temporada (con
## minutos completos). Ej.: 19 años, media 70, potencial 84 → crece ~4.
const CRECIMIENTO_POR_EDAD := {
	16: 0.34, 17: 0.34, 18: 0.32, 19: 0.30, 20: 0.28, 21: 0.25, 22: 0.22,
	23: 0.19, 24: 0.16, 25: 0.13, 26: 0.10, 27: 0.08, 28: 0.05, 29: 0.03,
}
## Bajada de media por edad (en promedio; cada jugador varía).
const BAJADA_POR_EDAD := {
	30: 0.4, 31: 0.9, 32: 1.4, 33: 2.0, 34: 2.6, 35: 3.2, 36: 3.8, 37: 4.5,
}
const BAJADA_MAXIMA := 5.0   # para 38 años o más

## Minutos: proporción de partidos jugados → multiplicador del crecimiento.
## Sin jugar nada se crece al 35% (solo entrenando); desde la mitad de los
## partidos se crece al 100%; titular indiscutido (80%+) al 115%.
const CRECIMIENTO_SIN_MINUTOS := 0.35
const MINUTOS_COMPLETOS := 0.5
const BONO_TITULAR_FIJO := 1.15
## Los veteranos que casi no juegan bajan un poco más rápido.
const BAJADA_EXTRA_SIN_MINUTOS := 1.25
## Hay que jugar al menos esta parte de los partidos para que el
## rendimiento cuente (una buena racha de 3 partidos no dice nada).
const MINUTOS_PARA_RENDIMIENTO := 0.25

## Rendimiento: se compara la nota media del jugador con la que se espera
## de su media. Se mide en "desviaciones": +2 es una temporada enorme
## (de cada 40 jugadores, uno), -2 una temporada muy mala.
const DESVIACION_RENDIMIENTO := 0.325  # 0,31 con las notas viejas (más planas)
const MEDIA_POR_RENDIMIENTO := 0.9       # puntos de media por cada desviación
const POTENCIAL_POR_RENDIMIENTO := 1.8   # puntos de potencial por cada desviación (buena)
## Cuánto puede moverse el potencial según la edad (a los 30 ya no se mueve:
## el potencial pasa a ser igual a la media).
const POTENCIAL_MOVIL_POR_EDAD := {
	16: 1.0, 17: 1.0, 18: 1.0, 19: 1.0, 20: 1.0, 21: 0.9, 22: 0.8, 23: 0.7,
	24: 0.6, 25: 0.5, 26: 0.4, 27: 0.3, 28: 0.2, 29: 0.1,
}
## Cambios ocultos del potencial (actitud, lesiones, entrenamiento) para los
## menores de 24: la cantera nunca es segura.
const RUIDO_POTENCIAL_JOVEN := 0.8
## Los jóvenes (21+) que casi no juegan (menos de esta parte de los partidos)
## pueden perder potencial.
const MINUTOS_MINIMOS_JOVEN := 0.15
const PROB_PERDER_POTENCIAL_SIN_JUGAR := 0.35

## Niveles de liga. "factor" multiplica las SUBIDAS (media y potencial) que
## vienen del rendimiento: brillar en League One vale un tercio que en la
## Premier. Las bajadas por mal rendimiento cuentan igual en todas partes.
## Además, el rendimiento en una liga solo "demuestra" hasta cierto nivel:
## el techo es la media de los titulares de esa liga + MARGEN_TECHO. Lo que
## pase de ese techo sube solo al 25%. Un crack de League One (liga de ~64)
## no llega a 90 de potencial por una gran temporada: tiene que subir de liga.
## "media": la media normal de los titulares de esa liga. El techo usa la
## media real de la liga, pero nunca más que esta (si la liga se llena de
## cracks, el techo no sube sin fin).
const NIVELES_LIGA := {
	1: {"factor": 1.0, "media": 80.0},    # Premier
	2: {"factor": 0.6, "media": 70.0},    # Championship
	3: {"factor": 0.35, "media": 64.0},   # League One
	4: {"factor": 0.25, "media": 58.0},
	5: {"factor": 0.15, "media": 50.0},
}
const MARGEN_TECHO := 12.0
const SUBIDA_SOBRE_TECHO := 0.25

## Límites
const MEDIA_MINIMA := 40
const MEDIA_MAXIMA := 99
const ATRIBUTO_MINIMO := 20
const ATRIBUTO_MAXIMO := 99

## Cómo se reparte un cambio de media entre los atributos.
## Al envejecer se pierde sobre todo ritmo y físico; el pase casi no se pierde.
const FORMA_BAJADA := [1.6, 0.8, 0.4, 1.0, 0.7, 1.3]
const FORMA_BAJADA_POR := [1.3, 0.7, 0.4, 1.2, 1.6, 0.6]

## Forma de temporada: cada jugador tiene una forma oculta que dura todo el
## año (en puntos de media). Con 2.0, uno de cada seis juega como si tuviera
## 2 puntos más (o menos). Es lo que hace que haya temporadas "de carrera".
const FORMA_TEMPORADA := 2.0
## Notas de los partidos (escala de las webs de estadísticas, de 3 a 10;
## un partido normal es 6,5-7). Ver Juego._poner_notas().
const NOTA_BASE := 6.65                  # nota de un jugador de media 78 en un partido parejo
const NOTA_POR_MEDIA := 0.03             # por cada punto de media
const NOTA_AZAR := 0.38                  # el día del jugador (desviación)
const NOTA_VICTORIA := 0.3               # ganar suma, perder resta
const NOTA_POR_DIFERENCIA := 0.08        # por gol de diferencia (máx. 0,3)
const NOTA_GOL := {"POR": 1.2, "DEF": 1.0, "MED": 0.95, "DEL": 0.85}
const NOTA_ASISTENCIA := 0.6
const NOTA_GOL_EQUIPO := 0.04            # a los atacantes, por gol del equipo que no hicieron ellos
const NOTA_INVICTO_POR := 0.7
const NOTA_INVICTO_DEF := 0.6
const NOTA_GOL_RECIBIDO_POR := 0.25      # por gol recibido
const NOTA_GOL_RECIBIDO_DEF := 0.18
const NOTA_GOL_RECIBIDO_MED := 0.07
const NOTA_ATAJADAS := 0.3               # portero: por gol menos que los esperados del rival
## Cuánto mueve la forma la nota de cada partido (por punto de forma).
const NOTA_POR_FORMA := 0.06

## Si el rendimiento fue malo, el potencial baja con este número por
## desviación (algo menos que lo que sube: una mala temporada no lo es todo).
const POTENCIAL_POR_MAL_RENDIMIENTO := 1.2


# ============================================================ RETIROS Y CANTERA
## Probabilidad de retirarse al terminar la temporada, según la edad.
const PROB_RETIRO := {32: 0.04, 33: 0.10, 34: 0.20, 35: 0.35, 36: 0.50, 37: 0.70}
const PROB_RETIRO_MAXIMA := 0.9   # 38 años o más
## Por cada retirado sube un juvenil de la cantera del club, del mismo puesto.
## Edad entre 17 y 19. Su media queda por debajo de la media del club, y su
## potencial por encima de su media (algunos salen cracks, otros no).
const CANTERA_MEDIA_BAJO_CLUB := [8.0, 18.0]   # cuántos puntos menos que el club
const CANTERA_POTENCIAL_EXTRA := [3.0, 16.0]   # cuánto puede crecer

## Atributos de un jugador nuevo según su puesto: media + este ajuste.
## [RIT, TIR, PAS, REG, DEF, FIS] (porteros: [EST, MAN, SAQ, REF, VEL, COL])
const ATRIBUTOS_POR_PUESTO := {
	"POR": [0, -3, -12, 2, -35, -1],
	"LD": [4, -24, -5, -3, -3, -4], "LI": [4, -24, -5, -3, -3, -4],
	"DFC": [-12, -40, -16, -20, 2, 0],
	"MCD": [-18, -14, -2, -8, 0, 0], "MC": [-10, -8, 2, -2, -10, -6],
	"MCO": [-2, -1, 4, 4, -32, -12],
	"ED": [2, -4, -4, 2, -45, -14], "EI": [2, -4, -4, 2, -45, -14],
	"DC": [-3, 3, -12, -8, -50, 0],
}


# ------------------------------------------------------------ Potencial a ojo
## El potencial no se ve exacto: se muestra un rango (ej. 70-80) donde está
## el de verdad, en un lugar al azar del rango (no siempre en el medio) y
## nunca por debajo de la media actual. Ancho del rango según la edad
## [edad hasta, ancho]: los jóvenes son una incógnita, los veteranos no.
const POT_ANCHO_POR_EDAD := [[19, 14], [21, 11], [23, 8], [26, 6], [29, 4], [99, 2]]
## Jugadores de otros clubes: los conoces menos.
const POT_FUERA_DEL_CLUB := 4
## Los tuyos: cada temporada en tu club y unas buenas instalaciones (nivel 50)
## achican el rango.
const POT_POR_TEMPORADA_EN_CLUB := 1.5
const POT_POR_INSTALACIONES := 4.0
const POT_ANCHO_MINIMO := 2
