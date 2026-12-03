extends RefCounted
## Títulos históricos reales (aproximados, hasta la temporada 2025-26) de los
## clubes ingleses del juego. Los nombres son las parodias del juego.
##
## Orden de cada lista: [1.ª división, 2.ª división, 3.ª división, Copa FA,
## Copa de la Liga, Liga de Campeones]
##   1.ª = First Division + Premier League
##   2.ª = Second Division / First Division (1992-2004) / Championship
##   3.ª = Third Division (Norte y Sur) / Second Division (1992-2004) / League One
## Los clubes que no aparecen empiezan con todo en 0.

## Clave de cada posición de la lista (igual a la que usa el juego).
const COMPETICIONES := ["premier", "championship", "league_one", "fa_cup", "copa_liga", "champions"]

const TITULOS := {
	# Premier
	"Arsenol": [14, 0, 0, 14, 2, 0],
	"Aston Vella": [7, 2, 1, 7, 5, 1],
	"Bornemouth": [0, 1, 1, 0, 0, 0],
	"Brentfort": [0, 1, 2, 0, 0, 0],
	"Brigthon": [0, 0, 3, 0, 0, 0],
	"Chelsy": [6, 2, 0, 8, 5, 2],
	"Covintry City": [0, 2, 3, 1, 0, 0],
	"Cristal Palace": [0, 2, 1, 1, 0, 0],
	"Everten": [9, 1, 0, 5, 0, 0],
	"Fulhem": [0, 3, 2, 0, 0, 0],
	"Hul City": [0, 0, 3, 0, 0, 0],
	"Ipswitch Town": [1, 3, 2, 1, 0, 0],
	"Leds United": [3, 5, 0, 1, 1, 0],
	"Liverpul": [20, 4, 0, 8, 10, 6],
	"Menchester City": [10, 7, 0, 8, 9, 1],
	"Menchester United": [20, 2, 0, 13, 6, 3],
	"Newcastel": [4, 3, 0, 6, 1, 0],
	"Notingham Forest": [1, 3, 1, 2, 4, 2],
	"Sunderlund": [6, 5, 1, 2, 0, 0],
	"Tottenhem": [2, 2, 0, 8, 4, 0],
	# Championship
	"Birmingam City": [0, 4, 2, 0, 2, 0],
	"Blackburm Rovers": [3, 1, 1, 6, 1, 0],
	"Bolton Wanderes": [0, 3, 1, 4, 0, 0],
	"Bristel City": [0, 1, 4, 0, 0, 0],
	"Burnly": [2, 4, 1, 1, 0, 0],
	"Cardif City": [0, 1, 0, 1, 0, 0],
	"Charlton Atletic": [0, 1, 3, 1, 0, 0],
	"Derbi County": [2, 4, 1, 1, 0, 0],
	"Lincon City": [0, 0, 3, 0, 0, 0],
	"Middlesbro": [0, 4, 0, 0, 1, 0],
	"Milwall": [0, 1, 3, 0, 0, 0],
	"Norwich Citi": [0, 5, 2, 0, 2, 0],
	"Portsmouht": [2, 1, 4, 2, 0, 0],
	"Prestom North End": [2, 3, 2, 2, 0, 0],
	"Queens Park Rangerz": [0, 2, 2, 0, 1, 0],
	"Sheffield Unitd": [1, 1, 1, 4, 0, 0],
	"Southamton": [0, 0, 2, 1, 0, 0],
	"Stoke Citi": [0, 2, 2, 0, 1, 0],
	"Swansea Citi": [0, 0, 3, 0, 1, 0],
	"Watfort": [0, 0, 2, 0, 0, 0],
	"West Bromich Albion": [1, 3, 0, 5, 1, 0],
	"West Hamm": [0, 2, 0, 3, 0, 0],
	"Wolverhamton": [3, 4, 3, 4, 2, 0],
	"Wrexam": [0, 0, 1, 0, 0, 0],
	# League One
	"Barnsli": [0, 0, 3, 1, 0, 0],
	"Blackpol": [0, 1, 0, 1, 0, 0],
	"Bradfort City": [0, 1, 2, 1, 0, 0],
	"Cambrige United": [0, 0, 1, 0, 0, 0],
	"Doncastr Rovers": [0, 0, 4, 0, 0, 0],
	"Huddersfeld": [3, 1, 0, 1, 0, 0],
	"Leicester Citi": [1, 8, 1, 0, 3, 0],
	"Leiton Orient": [0, 0, 2, 0, 0, 0],
	"Lutom Town": [0, 1, 2, 0, 1, 0],
	"Mansfeld Town": [0, 0, 1, 0, 0, 0],
	"Nots County": [0, 3, 2, 1, 0, 0],
	"Oxfort United": [0, 1, 2, 0, 1, 0],
	"Plimouth Argyle": [0, 0, 5, 0, 0, 0],
	"Redding": [0, 2, 3, 0, 0, 0],
	"Sheffield Wensday": [4, 5, 0, 3, 1, 0],
	"Stockpor County": [0, 0, 2, 0, 0, 0],
	"Wigan Atletic": [0, 0, 3, 1, 0, 0],
}


## {comp: cantidad} de los títulos históricos de un club.
static func de(club: String) -> Dictionary:
	var r := {}
	var lista: Array = TITULOS.get(club, [])
	for i in COMPETICIONES.size():
		r[COMPETICIONES[i]] = int(lista[i]) if i < lista.size() else 0
	return r
