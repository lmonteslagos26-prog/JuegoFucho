extends RefCounted
## Números de la carrera del mánager (scripts/carrera.gd) y del descanso
## (scripts/partido.gd). Todo se puede afinar aquí sin tocar el código.

# ------------------------------------------------------------ Directiva
## Confianza de la directiva (0 a 100) al llegar a un club.
const CONFIANZA_INICIAL := 60.0
## Puntos que se esperan de un partido: base, por punto de fama de
## diferencia entre los clubes y por jugar de local o visita.
const PUNTOS_BASE := 1.4
const PUNTOS_POR_FAMA := 0.045
const PUNTOS_LOCALIA := 0.25
## Cuánto cambia la confianza por cada punto sobre (o bajo) lo esperado.
const CONFIANZA_POR_PUNTO := 2.0
## Los derbis pesan más.
const FACTOR_DERBI := 1.6
## Quedar eliminado de una copa contra un club de una división más baja.
const CONFIANZA_BATACAZO := -5.0
## Después de la jornada 6: cada puesto por debajo del objetivo resta esto
## por partido (hasta 6 puestos); estar en el objetivo suma un poco.
const CONFIANZA_POR_PUESTO := -0.2
const CONFIANZA_EN_OBJETIVO := 0.3
## Después de cada partido la confianza vuelve un poco hacia el nivel inicial
## (así una mala racha corta no te hunde para siempre).
const CONFIANZA_REGRESO := 0.05
## Te despiden si la confianza baja de esto (desde la jornada 8 de liga).
const CONFIANZA_DESPIDO := 12.0
const JORNADA_MINIMA_DESPIDO := 10
## En las últimas jornadas no hay despidos (se decide al final).
const JORNADAS_SIN_DESPIDO := 4
## Aviso de la directiva (una vez por temporada).
const CONFIANZA_AVISO := 30.0
## Al terminar la temporada: [cambio de confianza, % del presupuesto base
## que la directiva suma o resta, cambio de fama del mánager].
const NOTA_TEMPORADA := {
	"superado": [22.0, 0.25, 6.0],
	"cumplido": [10.0, 0.10, 3.0],
	"fallado": [-12.0, -0.10, -2.0],
	"fracaso": [-28.0, -0.20, -5.0],
}
## Con menos confianza que esto al terminar la temporada, te despiden.
const CONFIANZA_DESPIDO_FIN := 20.0
## Al empezar la temporada la directiva da algo de margen.
const CONFIANZA_MINIMA_TEMPORADA := 40.0

# ------------------------------------------------------------ Fama del mánager
## Fama inicial: la del club menos esto.
const FAMA_INICIAL_MENOS := 5.0
const FAMA_TITULO := {"premier": 10.0, "championship": 5.0, "league_one": 3.0,
	"fa_cup": 5.0, "copa_liga": 3.0, "champions": 12.0}
const FAMA_ASCENSO := 4.0
const FAMA_DESPIDO := -8.0

# ------------------------------------------------------------ Ofertas de trabajo
## Clubes que pueden llamarte después de una buena temporada: fama entre la
## de tu club + MIN y la tuya + MAX.
const OFERTA_MEJOR_MIN := 2.0
const OFERTA_MEJOR_MAX := 7.0
const PROB_OFERTA := 0.55
## Si te despiden te llaman clubes de menos fama que tú.
const OFERTA_DESPEDIDO_DEBAJO := 7.0

# ------------------------------------------------------------ Descanso
## Charlas: [id, texto del botón, probabilidad de que salga bien si vas
## ganando, empatando, perdiendo, efecto si sale bien, efecto si sale mal].
## El efecto multiplica tus ocasiones del segundo tiempo (0.25 = +25%).
const CHARLAS := [
	["animar", "Animar", 0.55, 0.75, 0.70, 0.18, -0.08],
	["exigir", "Exigir más", 0.35, 0.65, 0.65, 0.25, -0.15],
	["calma", "Pedir calma", 0.80, 0.55, 0.30, 0.15, -0.15],
	["criticar", "Criticar", 0.25, 0.35, 0.55, 0.40, -0.25],
]
## Cambio táctico: [id, texto, factor de tus ocasiones, factor de goles del rival].
const CAMBIOS := [
	["defender", "Cerrarse", 0.7, 0.6],
	["igual", "Igual", 1.0, 1.0],
	["atacar", "Al ataque", 1.35, 1.4],
]
## Puntos de nota para cada titular si la charla sale bien o mal.
const NOTA_CHARLA := 0.12

# ------------------------------------------------------------ Derbis
## Rivalidades de los clubes de las ligas inglesas (nombres del juego).
const DERBIS := [
	["Arsenol", "Tottenhem"], ["Arsenol", "Chelsy"], ["Chelsy", "Tottenhem"],
	["Liverpul", "Everten"], ["Liverpul", "Menchester United"],
	["Menchester City", "Menchester United"], ["Newcastel", "Sunderlund"],
	["Sunderlund", "Middlesbro"], ["Newcastel", "Middlesbro"],
	["Aston Vella", "Birmingam City"], ["Cristal Palace", "Brigthon"],
	["Leds United", "Menchester United"], ["Leds United", "Huddersfeld"], ["Leds United", "Bradfort City"],
	["Notingham Forest", "Derbi County"], ["Notingham Forest", "Nots County"],
	["Notingham Forest", "Leicester Citi"], ["Leicester Citi", "Covintry City"],
	["Sheffield Unitd", "Sheffield Wensday"], ["Barnsli", "Sheffield Wensday"],
	["Southamton", "Portsmouht"], ["Southamton", "Bornemouth"],
	["Norwich Citi", "Ipswitch Town"], ["West Hamm", "Milwall"], ["West Hamm", "Tottenhem"],
	["Wolverhamton", "West Bromich Albion"], ["Cardif City", "Swansea Citi"],
	["Blackburm Rovers", "Burnly"], ["Bolton Wanderes", "Wigan Atletic"],
	["Prestom North End", "Blackpol"], ["Lutom Town", "Watfort"], ["Lutom Town", "Stevenaje"],
	["Fulhem", "Chelsy"], ["Brentfort", "Fulhem"], ["Queens Park Rangerz", "Fulhem"],
	["Bristel City", "Cardif City"], ["Stoke Citi", "Wolverhamton"], ["Hul City", "Leds United"],
	["Charlton Atletic", "Milwall"], ["Cristal Palace", "Milwall"], ["MK Donz", "AFC Wimbeldon"],
	["Cambrige United", "Peterboro United"], ["Mansfeld Town", "Nots County"],
	["Oxfort United", "Redding"], ["Oxfort United", "Wicombe Wanderers"],
	["Doncastr Rovers", "Barnsli"], ["Derbi County", "Burtom Albion"], ["Stockpor County", "Bolton Wanderes"],
	["Wrexam", "Stoke Citi"], ["Plimouth Argyle", "Bristel City"], ["Leiton Orient", "AFC Wimbeldon"],
	["Charlton Atletic", "Leiton Orient"], ["Lincon City", "Mansfeld Town"],
]
