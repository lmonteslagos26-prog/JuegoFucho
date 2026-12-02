extends RefCounted
## EL RESTO DEL MUNDO: ligas y clubes de fuera de las ligas jugables.
## No se juegan sus partidos, pero sus jugadores existen: se pueden fichar,
## ellos fichan a jugadores tuyos, y sirven para ceder a tus juveniles.
## Así entra talento nuevo a la Premier cada año (como en la vida real).
##
## Los nombres son parodias (una letra cambiada, etc.): NO son marcas oficiales.
##
## Cada liga:
##   "id", "nombre", "pais"
##   "factor": cuánto vale brillar ahí para crecer (como NIVELES_LIGA en ajustes.gd)
##   "precio": multiplica el valor de sus jugadores (en Portugal se compra barato...)
##   "sueldos": cuánto pagan comparado con la Premier (Arabia paga el doble)
##   "riqueza": dinero de sus clubes para fichar por ventana (1 = normal)
##   "si_no_existe": si esa liga jugable ya tiene jugadores (archivo), esta
##       versión inventada se ignora. Así, cuando llegue la Championship de
##       verdad, sus clubes dejan de estar aquí sin tocar nada más.
## Cada club: [nombre, corto, reputación (1-99), nivel (media de sus mejores)]

const JUGADORES_POR_CLUB := 10

const LIGAS := [
	{"id": "ext_espana", "nombre": "La Ligga", "pais": "España", "factor": 0.95, "precio": 1.0,
		"sueldos": 0.75, "riqueza": 1.0, "apellidos": "es",
		"clubes": [["Real Madrit", "RMA", 99, 86], ["Barcelonna", "BAR", 96, 85],
			["Atlético Madrit", "ATM", 86, 81], ["Villareal", "VIL", 74, 77], ["Sevila", "SEV", 74, 75],
			["Real Sociedat", "RSO", 72, 76]]},
	{"id": "ext_alemania", "nombre": "Bundesligga", "pais": "Alemania", "factor": 0.9, "precio": 1.0,
		"sueldos": 0.7, "riqueza": 0.9, "apellidos": "de",
		"clubes": [["Baiern Munich", "BAY", 95, 85], ["Borussia Dortmunt", "BVB", 84, 80],
			["Leverkusem", "LEV", 80, 80], ["RB Leibzig", "RBL", 78, 78], ["Eintracht Frankfort", "SGE", 72, 76]]},
	{"id": "ext_italia", "nombre": "Seria A", "pais": "Italia", "factor": 0.9, "precio": 1.0,
		"sueldos": 0.6, "riqueza": 0.8, "apellidos": "it",
		"clubes": [["Internazional", "INT", 87, 82], ["Juventas", "JUV", 86, 80], ["AC Milano", "MIL", 85, 80],
			["Nápolis", "NAP", 82, 80], ["Rroma", "ROM", 79, 78], ["Atalanda", "ATA", 76, 78]]},
	{"id": "ext_francia", "nombre": "Ligue Un", "pais": "Francia", "factor": 0.85, "precio": 1.0,
		"sueldos": 0.6, "riqueza": 0.8, "apellidos": "fr",
		"clubes": [["Parris SG", "PSG", 92, 84], ["Marsela", "OM", 76, 77], ["Mónako", "MON", 75, 77],
			["Olimpique Lion", "OL", 74, 76], ["Lile", "LIL", 72, 76]]},
	{"id": "ext_portugal", "nombre": "Liga Portugesa", "pais": "Portugal", "factor": 0.75, "precio": 0.9,
		"sueldos": 0.35, "riqueza": 0.5, "apellidos": "pt",
		"clubes": [["Benfika", "BEN", 78, 77], ["Esporting Lisboa", "SCP", 76, 77], ["Oporto FC", "POR", 76, 76],
			["Braga SC", "BRA", 66, 72]]},
	{"id": "ext_holanda", "nombre": "Eredivisi", "pais": "Países Bajos", "factor": 0.7, "precio": 0.9,
		"sueldos": 0.35, "riqueza": 0.5, "apellidos": "nl",
		"clubes": [["Ajacks", "AJA", 77, 75], ["PSV Eindoven", "PSV", 74, 76], ["Feyenort", "FEY", 72, 75],
			["AZ Alkmar", "AZ", 64, 72]]},
	{"id": "ext_otras", "nombre": "Otras ligas de Europa", "pais": "Europa", "factor": 0.65, "precio": 0.8,
		"sueldos": 0.3, "riqueza": 0.4, "apellidos": "mix",
		"clubes": [["Celtik", "CEL", 72, 72], ["Rangerz", "RAN", 70, 71], ["Brujas", "BRU", 68, 74],
			["Red Bul Salsburgo", "SAL", 68, 73], ["Galatasarai", "GAL", 74, 76], ["Fenerbache", "FEN", 72, 75],
			["Shaktar", "SHA", 66, 72], ["Copenhage", "COP", 62, 71]]},
	{"id": "ext_arabia", "nombre": "Liga Árabe", "pais": "Arabia", "factor": 0.45, "precio": 1.0,
		"sueldos": 2.2, "riqueza": 3.0, "apellidos": "mix",
		"clubes": [["Al Hilaal", "HIL", 75, 79], ["Al Nasr", "NAS", 74, 78], ["Al Itihad", "ITT", 72, 77],
			["Al Ahlii", "AHL", 70, 76]]},
	{"id": "ext_usa", "nombre": "Liga USA", "pais": "Estados Unidos", "factor": 0.45, "precio": 0.8,
		"sueldos": 0.5, "riqueza": 0.5, "apellidos": "mix",
		"clubes": [["Inter Miamy", "MIA", 66, 72], ["LA Galaxi", "LAG", 62, 70]]},
	{"id": "championship", "nombre": "Championchip", "pais": "Inglaterra", "factor": 0.6, "precio": 0.6,
		"sueldos": 0.3, "riqueza": 0.35, "apellidos": "en", "si_no_existe": "championship",
		"clubes": [["West Hamm", "WHU", 74, 72], ["Wolverhamton", "WOL", 72, 72], ["Burnly", "BUR", 68, 71],
			["Leicester Citi", "LEI", 72, 71], ["Southamton", "SOU", 68, 70], ["Sheffield Unitd", "SHU", 64, 68],
			["Middlesbro", "MID", 62, 68], ["Norwich Citi", "NOR", 62, 67], ["West Brom", "WBA", 62, 67],
			["Watfort", "WAT", 60, 66], ["Stoke Citi", "STK", 60, 66], ["Swansea Citi", "SWA", 58, 66]]},
	{"id": "league_one", "nombre": "Liga Uno", "pais": "Inglaterra", "factor": 0.35, "precio": 0.5,
		"sueldos": 0.12, "riqueza": 0.15, "apellidos": "en", "si_no_existe": "league_one",
		"clubes": [["Bolton Wanderes", "BOL", 56, 63], ["Huddersfeld", "HUD", 54, 62], ["Wigan Atletic", "WIG", 52, 61],
			["Barnsli", "BAR", 50, 61], ["Charlton Atletic", "CHA", 52, 62], ["Redding", "REA", 50, 60]]},
]

## Apellidos inventados (o muy comunes) por país, para los jugadores que se generan.
const APELLIDOS := {
	"es": ["Garrido", "Lozano", "Pastor", "Montoya", "Cañete", "Arribas", "Esteve", "Ibarra", "Solano",
		"Valverde", "Prieto", "Olmedo", "Bermejo", "Carrasco", "Requena", "Zamora", "Benítez", "Aranda"],
	"de": ["Brandt", "Kessler", "Vogt", "Lindner", "Hartmann", "Krämer", "Seidel", "Ostermann", "Pohl",
		"Weiland", "Scholl", "Reuter", "Falk", "Engel", "Ritter", "Baumann", "Kühne", "Stadler"],
	"it": ["Ferraresi", "Colombo", "Rinaldi", "Gatti", "Monti", "Sartori", "Leoni", "Fabbri", "Bellucci",
		"Marchetti", "Cattaneo", "Galli", "Orsini", "Vitale", "Pellegrini", "Rizzo", "Benedetti", "Testa"],
	"fr": ["Lefèvre", "Moreau", "Girard", "Fontaine", "Chevalier", "Rousseau", "Blanchard", "Mercier",
		"Gauthier", "Lemoine", "Dufour", "Perrin", "Barbier", "Leclerc", "Kouassi", "Diallo", "Traoré", "Camara"],
	"pt": ["Carvalho", "Pereira", "Moutinho", "Teixeira", "Antunes", "Quaresma", "Barros", "Neves",
		"Fonseca", "Macedo", "Pinheiro", "Rebelo", "Vieira", "Tavares", "Gouveia", "Sampaio"],
	"nl": ["de Vries", "van Dijkstra", "Bakker", "Visser", "Smit", "Mulder", "de Boer", "Brouwer",
		"van Leeuwen", "Kuipers", "Dekker", "Verbeek", "Hendriks", "Timmer", "Postma"],
	"en": ["Ashford", "Bramley", "Calloway", "Dunmore", "Ellery", "Fenwick", "Garside", "Hartwell",
		"Ingleby", "Jessop", "Kettering", "Lumley", "Marlowe", "Netherby", "Oakridge", "Pembury",
		"Rowntree", "Stainton", "Thackery", "Varley", "Whitmore", "Yardley", "Cobbold", "Dearden"],
	"mix": ["Okafor", "Mensah", "Adeyemi", "Boateng", "Kowalczyk", "Lindqvist", "Novak", "Petrović",
		"Yilmaz", "Haddad", "Kovač", "Svensson", "Andersen", "Popescu", "Nakamura", "Silva", "Mendoza",
		"Rojas", "Benali", "Ziyech", "Kamara", "Osei", "Dragović", "Horvat"],
}
const INICIALES := ["A.", "B.", "C.", "D.", "E.", "F.", "G.", "H.", "I.", "J.", "K.", "L.", "M.",
	"N.", "O.", "P.", "R.", "S.", "T.", "V.", "W.", "Y.", "Z."]
