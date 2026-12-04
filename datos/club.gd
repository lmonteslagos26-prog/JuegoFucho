extends RefCounted
## AJUSTES DEL CLUB: estadio, afición y precio de las entradas (scripts/club.gd).
## Todo se puede afinar aquí sin tocar el código.
##
## Cómo funciona (resumen):
##  - La afición tiene un ÁNIMO de 0 a 100. Sube cuando ganas más de lo que
##    se esperaba (los derbis cuentan doble) y baja con las rachas malas.
##  - Ánimo alto: un pequeño plus jugando de local y más gente en el estadio.
##    Ánimo bajo: menos gente y la directiva pierde confianza.
##  - El ESTADIO tiene niveles 1 a 5 (capacidad). Mejorarlo cuesta dinero y
##    la obra termina al empezar la temporada siguiente.
##  - Las ENTRADAS (barato, normal o caro) cambian la plata por partido y el
##    ánimo de la afición.
##  - El dinero de las entradas de TUS partidos de local se suma al balance
##    de fin de temporada (como el resto de los ingresos). Esa parte se saca
##    de "Patrocinios", así que con el estadio que tienes al empezar y precio
##    normal el presupuesto queda igual que antes.

# ============================================================ ESTADIO
## Capacidad de cada nivel (1 a 5).
const CAPACIDAD := [8000, 16000, 28000, 42000, 60000]
const NOMBRE_NIVEL := ["Cancha de barrio", "Estadio chico", "Estadio mediano", "Estadio grande", "Estadio de élite"]

## Costo de ampliar: lo que dejarían los lugares nuevos llenos en esta
## cantidad de temporadas (con el precio normal). Si el estadio nuevo no se
## llena, tarda más en recuperarse.
## Ej. en la Premier: Everten (fama 75) paga ~28 M por pasar de 16 a 28 mil.
const TEMPORADAS_RECUPERO := 4.5

## Gente que quiere ir a tus partidos (con ánimo 50 y precio normal):
##   DEMANDA_BASE × e^(DEMANDA_CURVA × (fama del club − 50))
## Fama 92 → ~61 mil · 80 → ~36 mil · 70 → ~23 mil · 60 → ~14 mil · 45 → ~7 mil
## El estadio inicial es el más grande que esa gente llena (siempre lleno):
## por eso agrandarlo trae más plata enseguida.
const DEMANDA_BASE := 9200.0
const DEMANDA_CURVA := 0.045
## Si la gente que va es menos que esta parte de la capacidad, la pantalla
## Club avisa que sobra lugar (agrandar no traería más plata).
const AVISO_SOBRA := 0.95

# ============================================================ ENTRADAS
## Parte de los ingresos comerciales (fama) que son entradas con el estadio
## inicial lleno y precio normal. Se usa para fijar el precio de la entrada.
const PARTE_ENTRADAS := 0.35
## Los partidos de copa de local dejan esta parte (la taquilla se reparte
## con el rival y no todos van).
const FACTOR_COPA := 0.5
## Precio: [nombre, × precio de la entrada, × gente que quiere ir, ánimo por partido]
const PRECIOS := {
	"barato": ["Barato", 0.8, 1.2, 0.8],
	"normal": ["Normal", 1.0, 1.0, 0.0],
	"caro": ["Caro", 1.3, 0.75, -1.0],
}

# ============================================================ ÁNIMO DE LA AFICIÓN
const ANIMO_INICIAL := 60.0
## Por cada punto sobre (o bajo) lo esperado en un partido (lo mismo que mira
## la directiva: perder con un grande de visita casi no resta).
const ANIMO_POR_PUNTO := 2.5
const ANIMO_FACTOR_DERBI := 2.0
## Desde la 3ª derrota seguida, cada derrota resta esto además.
const ANIMO_RACHA_MALA := 2.0
## Desde la 3ª victoria seguida, cada victoria suma esto además.
const ANIMO_RACHA_BUENA := 1.0
## Después de cada partido el ánimo vuelve un poco hacia el inicial.
const ANIMO_REGRESO := 0.05
## Al terminar la temporada.
const ANIMO_TITULO := 15.0
const ANIMO_ASCENSO := 15.0
const ANIMO_DESCENSO := -20.0
## Estadio nuevo: la gente se ilusiona.
const ANIMO_ESTADIO_NUEVO := 8.0

## Efectos del ánimo (50 = neutro):
## Goles esperados de local: × (1 + LOCAL_MAXIMO × (ánimo − 50) / 50).
## Ánimo 100 → +4% · 75 → +2% · 25 → −2% · 0 → −4%.
const LOCAL_MAXIMO := 0.04
## Gente que quiere ir: × (1 + DEMANDA_ANIMO × (ánimo − 50) / 50).
## Ánimo 100 → +40% · 0 → −40%.
const DEMANDA_ANIMO := 0.4
## Ánimo bajo esto: la directiva pierde confianza en cada partido
## (hasta CONFIANZA_ENOJO con ánimo 0). Sobre ANIMO_FELIZ la gana un poco.
const ANIMO_ENOJO := 35.0
const CONFIANZA_ENOJO := -1.2
const ANIMO_FELIZ := 80.0
const CONFIANZA_FELIZ := 0.3
