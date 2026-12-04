extends RefCounted
## TÁCTICAS Y ENERGÍA: formaciones, puestos, esfuerzo, estilo de juego,
## energía y lesiones. Todos los números que se pueden "afinar" están aquí.
## La lógica está en scripts/tacticas.gd.


# ============================================================ PUESTOS
## Cada lugar de una formación tiene un puesto. Para cada puesto:
##  grupo: qué atributos usa (POR, DEF, MED o DEL; ver datos/ajustes.gd)
##  prof: qué tan adelante juega (1 defensa ... 4 delantero centro)
##  lado: -1 izquierda, 0 centro, 1 derecha
##  atq / def: cuánto pesa ese jugador en el ataque y la defensa del equipo
##  ofe: qué tan ofensivo es el puesto (0 a 1); da la "forma" de la formación
const PUESTOS := {
	"POR": {"nombre": "Portero", "grupo": "POR", "prof": 0.0, "lado": 0, "atq": 0.0, "def": 0.8, "ofe": 0.0},
	"DFC": {"nombre": "Central", "grupo": "DEF", "prof": 1.0, "lado": 0, "atq": 0.08, "def": 0.6, "ofe": 0.0},
	"LD": {"nombre": "Lateral derecho", "grupo": "DEF", "prof": 1.0, "lado": 1, "atq": 0.25, "def": 0.45, "ofe": 0.3},
	"LI": {"nombre": "Lateral izquierdo", "grupo": "DEF", "prof": 1.0, "lado": -1, "atq": 0.25, "def": 0.45, "ofe": 0.3},
	"CAD": {"nombre": "Carrilero derecho", "grupo": "DEF", "prof": 1.5, "lado": 1, "atq": 0.35, "def": 0.35, "ofe": 0.5},
	"CAI": {"nombre": "Carrilero izquierdo", "grupo": "DEF", "prof": 1.5, "lado": -1, "atq": 0.35, "def": 0.35, "ofe": 0.5},
	"MCD": {"nombre": "Pivote", "grupo": "MED", "prof": 2.0, "lado": 0, "atq": 0.2, "def": 0.45, "ofe": 0.3},
	"MC": {"nombre": "Medio centro", "grupo": "MED", "prof": 2.5, "lado": 0, "atq": 0.35, "def": 0.25, "ofe": 0.5},
	"MD": {"nombre": "Volante derecho", "grupo": "MED", "prof": 2.8, "lado": 1, "atq": 0.45, "def": 0.15, "ofe": 0.65},
	"MI": {"nombre": "Volante izquierdo", "grupo": "MED", "prof": 2.8, "lado": -1, "atq": 0.45, "def": 0.15, "ofe": 0.65},
	"MCO": {"nombre": "Mediapunta", "grupo": "MED", "prof": 3.2, "lado": 0, "atq": 0.5, "def": 0.08, "ofe": 0.75},
	"ED": {"nombre": "Extremo derecho", "grupo": "DEL", "prof": 3.6, "lado": 1, "atq": 0.55, "def": 0.04, "ofe": 0.9},
	"EI": {"nombre": "Extremo izquierdo", "grupo": "DEL", "prof": 3.6, "lado": -1, "atq": 0.55, "def": 0.04, "ofe": 0.9},
	"DC": {"nombre": "Delantero centro", "grupo": "DEL", "prof": 4.0, "lado": 0, "atq": 0.6, "def": 0.02, "ofe": 1.0},
}

## Jugar fuera de tu puesto: puntos de media que se pierden.
## Por cada línea de distancia (de defensa a medio, de medio a delantero...)
## se pierden PENAL_POR_LINEA puntos; cambiar de banda o ir del centro a
## una banda también resta. Un portero en el campo (o al revés) es un desastre.
const PENAL_POR_LINEA := 3.0
const PENAL_CENTRO_BANDA := 1.5
const PENAL_BANDA_CONTRARIA := 2.0
const PENAL_MAXIMO := 18.0
const PENAL_PORTERO := 35.0

## Forma de la formación: cada punto de "ofensividad" por encima del 4-3-3
## suma estos puntos al ataque y los resta de la defensa (y al revés).
const PUNTOS_POR_OFENSIVIDAD := 3.0


# ============================================================ FORMACIONES
## Cada formación: id, nombre y 11 lugares [puesto, x, y].
## x: 0 izquierda → 1 derecha. y: 0 arco rival → 1 tu arco.
## El primer lugar siempre es el portero.
const FORMACIONES := [
	{"id": "4-3-3", "nombre": "4-3-3", "lugares": [["POR", 0.5, 0.92], ["LI", 0.12, 0.74], ["DFC", 0.37, 0.78], ["DFC", 0.63, 0.78], ["LD", 0.88, 0.74], ["MC", 0.27, 0.5], ["MCD", 0.5, 0.6], ["MC", 0.73, 0.5], ["EI", 0.15, 0.22], ["DC", 0.5, 0.15], ["ED", 0.85, 0.22]]},
	{"id": "4-3-3a", "nombre": "4-3-3 (ataque)", "lugares": [["POR", 0.5, 0.92], ["LI", 0.12, 0.74], ["DFC", 0.37, 0.78], ["DFC", 0.63, 0.78], ["LD", 0.88, 0.74], ["MC", 0.3, 0.54], ["MCO", 0.5, 0.4], ["MC", 0.7, 0.54], ["EI", 0.15, 0.22], ["DC", 0.5, 0.15], ["ED", 0.85, 0.22]]},
	{"id": "4-3-3d", "nombre": "4-3-3 (defensa)", "lugares": [["POR", 0.5, 0.92], ["LI", 0.12, 0.74], ["DFC", 0.37, 0.78], ["DFC", 0.63, 0.78], ["LD", 0.88, 0.74], ["MCD", 0.33, 0.6], ["MC", 0.5, 0.48], ["MCD", 0.67, 0.6], ["EI", 0.15, 0.22], ["DC", 0.5, 0.15], ["ED", 0.85, 0.22]]},
	{"id": "4-2-3-1", "nombre": "4-2-3-1", "lugares": [["POR", 0.5, 0.92], ["LI", 0.12, 0.74], ["DFC", 0.37, 0.78], ["DFC", 0.63, 0.78], ["LD", 0.88, 0.74], ["MCD", 0.35, 0.6], ["MCD", 0.65, 0.6], ["EI", 0.14, 0.34], ["MCO", 0.5, 0.37], ["ED", 0.86, 0.34], ["DC", 0.5, 0.15]]},
	{"id": "4-4-2", "nombre": "4-4-2", "lugares": [["POR", 0.5, 0.92], ["LI", 0.12, 0.74], ["DFC", 0.37, 0.78], ["DFC", 0.63, 0.78], ["LD", 0.88, 0.74], ["MI", 0.12, 0.46], ["MC", 0.37, 0.52], ["MC", 0.63, 0.52], ["MD", 0.88, 0.46], ["DC", 0.35, 0.16], ["DC", 0.65, 0.16]]},
	{"id": "4-4-2d", "nombre": "4-4-2 (defensa)", "lugares": [["POR", 0.5, 0.92], ["LI", 0.12, 0.74], ["DFC", 0.37, 0.78], ["DFC", 0.63, 0.78], ["LD", 0.88, 0.74], ["MI", 0.12, 0.48], ["MCD", 0.37, 0.58], ["MCD", 0.63, 0.58], ["MD", 0.88, 0.48], ["DC", 0.35, 0.16], ["DC", 0.65, 0.16]]},
	{"id": "4-1-2-1-2", "nombre": "4-1-2-1-2 (rombo)", "lugares": [["POR", 0.5, 0.92], ["LI", 0.12, 0.74], ["DFC", 0.37, 0.78], ["DFC", 0.63, 0.78], ["LD", 0.88, 0.74], ["MCD", 0.5, 0.62], ["MC", 0.27, 0.5], ["MC", 0.73, 0.5], ["MCO", 0.5, 0.36], ["DC", 0.35, 0.16], ["DC", 0.65, 0.16]]},
	{"id": "4-1-4-1", "nombre": "4-1-4-1", "lugares": [["POR", 0.5, 0.92], ["LI", 0.12, 0.74], ["DFC", 0.37, 0.78], ["DFC", 0.63, 0.78], ["LD", 0.88, 0.74], ["MCD", 0.5, 0.62], ["MI", 0.12, 0.44], ["MC", 0.37, 0.46], ["MC", 0.63, 0.46], ["MD", 0.88, 0.44], ["DC", 0.5, 0.15]]},
	{"id": "4-5-1", "nombre": "4-5-1", "lugares": [["POR", 0.5, 0.92], ["LI", 0.12, 0.74], ["DFC", 0.37, 0.78], ["DFC", 0.63, 0.78], ["LD", 0.88, 0.74], ["MI", 0.12, 0.45], ["MC", 0.32, 0.54], ["MCO", 0.5, 0.38], ["MC", 0.68, 0.54], ["MD", 0.88, 0.45], ["DC", 0.5, 0.15]]},
	{"id": "4-3-2-1", "nombre": "4-3-2-1 (árbol)", "lugares": [["POR", 0.5, 0.92], ["LI", 0.12, 0.74], ["DFC", 0.37, 0.78], ["DFC", 0.63, 0.78], ["LD", 0.88, 0.74], ["MC", 0.25, 0.53], ["MCD", 0.5, 0.6], ["MC", 0.75, 0.53], ["MCO", 0.32, 0.33], ["MCO", 0.68, 0.33], ["DC", 0.5, 0.15]]},
	{"id": "4-2-2-2", "nombre": "4-2-2-2", "lugares": [["POR", 0.5, 0.92], ["LI", 0.12, 0.74], ["DFC", 0.37, 0.78], ["DFC", 0.63, 0.78], ["LD", 0.88, 0.74], ["MCD", 0.35, 0.6], ["MCD", 0.65, 0.6], ["MCO", 0.2, 0.36], ["MCO", 0.8, 0.36], ["DC", 0.35, 0.16], ["DC", 0.65, 0.16]]},
	{"id": "4-4-1-1", "nombre": "4-4-1-1", "lugares": [["POR", 0.5, 0.92], ["LI", 0.12, 0.74], ["DFC", 0.37, 0.78], ["DFC", 0.63, 0.78], ["LD", 0.88, 0.74], ["MI", 0.12, 0.46], ["MC", 0.37, 0.52], ["MC", 0.63, 0.52], ["MD", 0.88, 0.46], ["MCO", 0.5, 0.3], ["DC", 0.5, 0.13]]},
	{"id": "4-3-1-2", "nombre": "4-3-1-2", "lugares": [["POR", 0.5, 0.92], ["LI", 0.12, 0.74], ["DFC", 0.37, 0.78], ["DFC", 0.63, 0.78], ["LD", 0.88, 0.74], ["MC", 0.27, 0.53], ["MCD", 0.5, 0.6], ["MC", 0.73, 0.53], ["MCO", 0.5, 0.36], ["DC", 0.35, 0.16], ["DC", 0.65, 0.16]]},
	{"id": "4-2-4", "nombre": "4-2-4", "lugares": [["POR", 0.5, 0.92], ["LI", 0.12, 0.74], ["DFC", 0.37, 0.78], ["DFC", 0.63, 0.78], ["LD", 0.88, 0.74], ["MC", 0.35, 0.52], ["MC", 0.65, 0.52], ["EI", 0.12, 0.24], ["DC", 0.37, 0.15], ["DC", 0.63, 0.15], ["ED", 0.88, 0.24]]},
	{"id": "3-5-2", "nombre": "3-5-2", "lugares": [["POR", 0.5, 0.92], ["DFC", 0.22, 0.77], ["DFC", 0.5, 0.79], ["DFC", 0.78, 0.77], ["CAI", 0.1, 0.5], ["MC", 0.32, 0.5], ["MCD", 0.5, 0.6], ["MC", 0.68, 0.5], ["CAD", 0.9, 0.5], ["DC", 0.35, 0.16], ["DC", 0.65, 0.16]]},
	{"id": "3-4-3", "nombre": "3-4-3", "lugares": [["POR", 0.5, 0.92], ["DFC", 0.22, 0.77], ["DFC", 0.5, 0.79], ["DFC", 0.78, 0.77], ["CAI", 0.12, 0.5], ["MC", 0.37, 0.54], ["MC", 0.63, 0.54], ["CAD", 0.88, 0.5], ["EI", 0.15, 0.22], ["DC", 0.5, 0.15], ["ED", 0.85, 0.22]]},
	{"id": "3-4-1-2", "nombre": "3-4-1-2", "lugares": [["POR", 0.5, 0.92], ["DFC", 0.22, 0.77], ["DFC", 0.5, 0.79], ["DFC", 0.78, 0.77], ["CAI", 0.12, 0.5], ["MC", 0.37, 0.54], ["MC", 0.63, 0.54], ["CAD", 0.88, 0.5], ["MCO", 0.5, 0.35], ["DC", 0.35, 0.16], ["DC", 0.65, 0.16]]},
	{"id": "3-4-2-1", "nombre": "3-4-2-1", "lugares": [["POR", 0.5, 0.92], ["DFC", 0.22, 0.77], ["DFC", 0.5, 0.79], ["DFC", 0.78, 0.77], ["CAI", 0.12, 0.5], ["MC", 0.37, 0.54], ["MC", 0.63, 0.54], ["CAD", 0.88, 0.5], ["MCO", 0.3, 0.33], ["MCO", 0.7, 0.33], ["DC", 0.5, 0.15]]},
	{"id": "3-1-4-2", "nombre": "3-1-4-2", "lugares": [["POR", 0.5, 0.92], ["DFC", 0.22, 0.77], ["DFC", 0.5, 0.79], ["DFC", 0.78, 0.77], ["MCD", 0.5, 0.63], ["MI", 0.12, 0.45], ["MC", 0.37, 0.47], ["MC", 0.63, 0.47], ["MD", 0.88, 0.45], ["DC", 0.35, 0.16], ["DC", 0.65, 0.16]]},
	{"id": "5-3-2", "nombre": "5-3-2", "lugares": [["POR", 0.5, 0.92], ["CAI", 0.08, 0.66], ["DFC", 0.29, 0.77], ["DFC", 0.5, 0.79], ["DFC", 0.71, 0.77], ["CAD", 0.92, 0.66], ["MC", 0.27, 0.5], ["MCD", 0.5, 0.56], ["MC", 0.73, 0.5], ["DC", 0.35, 0.16], ["DC", 0.65, 0.16]]},
	{"id": "5-4-1", "nombre": "5-4-1", "lugares": [["POR", 0.5, 0.92], ["CAI", 0.08, 0.66], ["DFC", 0.29, 0.77], ["DFC", 0.5, 0.79], ["DFC", 0.71, 0.77], ["CAD", 0.92, 0.66], ["MI", 0.14, 0.44], ["MC", 0.38, 0.5], ["MC", 0.62, 0.5], ["MD", 0.86, 0.44], ["DC", 0.5, 0.15]]},
	{"id": "5-2-3", "nombre": "5-2-3", "lugares": [["POR", 0.5, 0.92], ["CAI", 0.08, 0.66], ["DFC", 0.29, 0.77], ["DFC", 0.5, 0.79], ["DFC", 0.71, 0.77], ["CAD", 0.92, 0.66], ["MC", 0.35, 0.52], ["MC", 0.65, 0.52], ["EI", 0.15, 0.22], ["DC", 0.5, 0.15], ["ED", 0.85, 0.22]]},
]
const FORMACION_BASE := "4-3-3"
## Formaciones que la IA prefiere un poco (las más usadas en la Premier):
## se suman estos puntos al elegir.
const PREFERENCIA_IA := {"4-3-3": 1.5, "4-2-3-1": 1.5, "4-4-2": 0.8, "4-1-4-1": 0.5, "3-4-2-1": 0.5, "3-5-2": 0.3}


# ============================================================ ESFUERZO
## 0 Bajo, 1 Normal, 2 Alto.
##  puntos: se suman al ataque y a la defensa (presión, intensidad)
##  energia: multiplica la energía que gasta cada jugador
##  lesion: multiplica el riesgo de lesión
const ESFUERZO := [
	{"nombre": "Bajo", "puntos": -1.5, "energia": 0.7, "lesion": 0.8},
	{"nombre": "Normal", "puntos": 0.0, "energia": 1.0, "lesion": 1.0},
	{"nombre": "Alto", "puntos": 1.3, "energia": 1.4, "lesion": 1.3},
]

# ============================================================ ESTILO
## 0 Defensivo, 1 Balanceado, 2 Ofensivo.
##  goles_a_favor / goles_en_contra: multiplican los goles esperados
##  energia: un equipo que ataca corre más
## Un equipo que se encierra mete y recibe menos goles: más empates y
## partidos cerrados (útil para el débil). Uno que ataca abre el partido.
const ESTILO := [
	{"nombre": "Defensivo", "goles_a_favor": 0.84, "goles_en_contra": 0.86, "energia": 0.95},
	{"nombre": "Balanceado", "goles_a_favor": 1.0, "goles_en_contra": 1.0, "energia": 1.0},
	{"nombre": "Ofensivo", "goles_a_favor": 1.13, "goles_en_contra": 1.16, "energia": 1.06},
]


# ============================================================ ENERGÍA
## Energía de 0 a 100. Un partido completo con esfuerzo normal gasta unos
## 28 puntos (menos si tiene buen físico, más si es veterano). Un portero
## gasta mucho menos.
const ENERGIA_POR_PARTIDO := 28.0
const ENERGIA_PORTERO := 0.3
## Físico: por cada punto de FIS sobre 70 gasta un 0,8% menos (y al revés).
const ENERGIA_POR_FISICO := 0.008
## Veteranos: desde los 30 años, un 3% más por cada año.
const ENERGIA_POR_EDAD := 0.03

## Recuperación POR DÍA de descanso: un fijo más una parte de lo que le
## falta. Los jóvenes recuperan más rápido, los veteranos más lento.
## Una semana (7 días) recupera ~5 puntos + 48% de lo que falta.
## Con partidos entre semana (copas, Champions) hay solo 3-4 días entre
## partido y partido: se recupera la mitad y rotar se vuelve obligatorio.
const RECUPERACION_FIJA_DIA := 0.7
const RECUPERACION_PARTE_DIA := 0.09
## Días entre jornadas de liga (fin de semana a fin de semana).
const DIAS_ENTRE_JORNADAS := 7
## Con esto, un titular que juega todos los partidos completos llega así:
##   1º partido 100 · 2º ~89 · 3º ~84 · 4º ~81 ... y se queda en ~78.
## Descansando una jornada vuelve a ~92; dos jornadas, a 100.
## Con una jornada por semana se aguanta; con partidos entre semana (copas,
## Champions) rotar es obligatorio. La IA hace lo mismo (ver IA_PREVISION).
## (Antes se recuperaba menos y los grandes, con Champions, llegaban fundidos
## a mitad de temporada: el campeón de la Premier no pasaba de ~77 puntos.)

## Rendimiento según la energía media durante el partido (en puntos):
## pierde PENAL_ENERGIA por cada punto bajo 95, y cuando baja de 72
## cae mucho más rápido (cuadrático).
##   media del partido 86 (fresco) → -0,8 · 75 → -1,8 · 62 → -5 · 55 → -9,4 · 50 → -13,7
const ENERGIA_SIN_PENAL := 95.0
const PENAL_ENERGIA := 0.09
const ENERGIA_CRITICA := 72.0
const PENAL_ENERGIA_CRITICA := 0.02

## Cambios: a los ~65 minutos cada equipo hace hasta 3 cambios.
const MINUTO_CAMBIOS := 0.72      # parte del partido antes de los cambios
const CAMBIOS_MAXIMOS := 3
## Un cambio se hace si el suplente fresco rinde casi igual o mejor que el
## titular cansado (hasta estos puntos peor).
const CAMBIO_TOLERANCIA := 2.5
## Para el desarrollo, cada partido como suplente cuenta como esta parte de uno.
const MINUTOS_SUPLENTE := 0.3


# ============================================================ LESIONES
## Riesgo de lesión por jugador en un partido completo (~6 por club y
## temporada). Sube si el jugador está cansado y con esfuerzo alto.
const PROB_LESION := 0.013
## Por cada punto de energía media bajo 75, el riesgo sube un 4%.
const LESION_POR_CANSANCIO := 0.04
const ENERGIA_LESION := 75.0
## Duración en jornadas: [probabilidad, mínimo, máximo]
const DURACION_LESION := [[0.55, 1, 2], [0.32, 3, 6], [0.13, 8, 20]]


# ============================================================ IA
## La IA elige su esfuerzo y estilo antes de cada partido.
## Si su 11 llega muy cansado (energía media bajo esto), baja el esfuerzo.
const IA_ENERGIA_BAJA := 64.0
const IA_PROB_ESFUERZO_ALTO := 0.25
## La IA rota pensando en lo que viene: un jugador con menos de
## IA_ENERGIA_ROTAR de energía cuenta IA_PREVISION puntos menos por cada
## punto que le falta. Así los grandes (liga + copas + Champions) no llegan
## fundidos a mitad de temporada y el campeón suma 85-95 puntos.
const IA_ENERGIA_ROTAR := 80.0
const IA_PREVISION := 0.35
## Diferencia de nivel (puntos) para que se encierre o salga a atacar.
const IA_DIFERENCIA_ESTILO := 3.5


# ============================================================ GOLES
## Probabilidad relativa de marcar y de asistir según el puesto en la
## cancha (se multiplica por la calidad del jugador y sus minutos).
## Con un 4-3-3 da ~60% de goles de delanteros, ~30% de medios y ~10% de
## defensas, como en la Premier real.
const PESO_GOL := {"POR": 0.0, "DFC": 0.13, "LD": 0.1, "LI": 0.1, "CAD": 0.15, "CAI": 0.15,
	"MCD": 0.25, "MC": 0.5, "MD": 0.55, "MI": 0.55, "MCO": 0.7, "ED": 0.9, "EI": 0.9, "DC": 1.0}
const PESO_ASISTENCIA := {"POR": 0.02, "DFC": 0.15, "LD": 0.55, "LI": 0.55, "CAD": 0.65, "CAI": 0.65,
	"MCD": 0.6, "MC": 1.0, "MD": 1.0, "MI": 1.0, "MCO": 1.15, "ED": 0.9, "EI": 0.9, "DC": 0.6}
