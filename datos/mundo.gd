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
##   "copas": sus clubes juegan las copas inglesas (FA Cup, y la League Two también la Copa de la Liga).
## Cada club: [nombre, corto, reputación (1-99), nivel (media de sus mejores)]

## (16: alcanza para jugar partidos de copa y Champions con suplentes.)
const JUGADORES_POR_CLUB := 16

const LIGAS := [
	{"id": "ext_espana", "nombre": "La Ligga", "pais": "España", "factor": 0.95, "precio": 1.0,
		"sueldos": 0.75, "riqueza": 1.0, "apellidos": "es",
		"clubes": [["Real Madrit", "RMA", 99, 86], ["Barcelonna", "BAR", 96, 85],
			["Atlético Madrit", "ATM", 86, 81], ["Villareal", "VIL", 74, 77], ["Sevila", "SEV", 74, 75],
			["Real Sociedat", "RSO", 72, 76],
			["Atletic Bilbao", "ATH", 78, 78], ["Real Betiz", "BET", 74, 76]]},
	{"id": "ext_alemania", "nombre": "Bundesligga", "pais": "Alemania", "factor": 0.9, "precio": 1.0,
		"sueldos": 0.7, "riqueza": 0.9, "apellidos": "de",
		"clubes": [["Baiern Munich", "BAY", 95, 85], ["Borussia Dortmunt", "BVB", 84, 80],
			["Leverkusem", "LEV", 80, 80], ["RB Leibzig", "RBL", 78, 78], ["Eintracht Frankfort", "SGE", 72, 76],
			["Stutgart", "VFB", 72, 77]]},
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
			["Shaktar", "SHA", 66, 72], ["Copenhage", "COP", 62, 71],
			["Olimpiakos", "OLY", 70, 73], ["Slavia Praga", "SLA", 64, 72], ["Bodo Glimt", "BOD", 60, 71],
			["Union Saint-Giloise", "USG", 60, 71], ["Estrella Roja", "ZVE", 64, 70], ["Dinamo Zagreb", "DZG", 62, 70],
			["Young Bois", "YB", 60, 70], ["Sparta Praga", "SPA", 62, 70], ["Karabag", "QAR", 56, 69], ["Ferencvaros", "FTC", 58, 69]]},
	{"id": "ext_arabia", "nombre": "Liga Árabe", "pais": "Arabia", "factor": 0.45, "precio": 1.0,
		"sueldos": 2.2, "riqueza": 3.0, "apellidos": "mix",
		"clubes": [["Al Hilaal", "HIL", 75, 79], ["Al Nasr", "NAS", 74, 78], ["Al Itihad", "ITT", 72, 77],
			["Al Ahlii", "AHL", 70, 76]]},
	{"id": "ext_usa", "nombre": "Liga USA", "pais": "Estados Unidos", "factor": 0.45, "precio": 0.8,
		"sueldos": 0.5, "riqueza": 0.5, "apellidos": "mix",
		"clubes": [["Inter Miamy", "MIA", 66, 72], ["LA Galaxi", "LAG", 62, 70]]},
	## Inglaterra de fondo: la League Two cambia clubes con la League One
	## (ascensos y descensos) y los amateurs juegan la FA Cup desde la 1.ª ronda.
	{"id": "ext_league_two", "nombre": "Liga Dos", "pais": "Inglaterra", "factor": 0.25, "precio": 0.4,
		"sueldos": 0.06, "riqueza": 0.08, "apellidos": "en", "copas": true,
		"clubes": [["Acrington Stanley", "ACC", 34, 56], ["Barnett", "BAN", 36, 57], ["Bristol Roverz", "BRR", 44, 59], ["Cheltenam Town", "CHT", 36, 56], ["Chesterfeld", "CHF", 40, 58], ["Colchestr United", "COL", 36, 55], ["Crawly Town", "CRA", 36, 55], ["Crew Alexandra", "CRE", 38, 57], ["Exter City", "EXE", 42, 58], ["Fletwood Town", "FLE", 36, 56], ["Gilingham", "GIL", 40, 57], ["Grimbsy Town", "GRI", 40, 58], ["Newpor County", "NPT", 34, 55], ["Northamton Town", "NTN", 40, 58], ["Oldam Athletic", "OLD", 40, 57], ["Port Vail", "PVA", 40, 58], ["Rochdail", "ROC", 36, 56], ["Rotheram United", "ROT", 46, 59], ["Salfort City", "SLF", 42, 59], ["Shrewsbery Town", "SHR", 38, 56], ["Swindom Town", "SWI", 40, 58], ["Tranmer Rovers", "TRA", 38, 57], ["Walsal", "WAL", 38, 58], ["Yorck City", "YOR", 40, 57]]},
	{"id": "ext_national", "nombre": "Liga Nacional (amateur)", "pais": "Inglaterra", "factor": 0.15, "precio": 0.3,
		"sueldos": 0.03, "riqueza": 0.04, "apellidos": "en", "copas": true,
		"clubes": [["Southend Unitd", "SOE", 36, 54], ["Forest Gren Rovers", "FGR", 34, 54], ["Hartlepol United", "HAR", 34, 53], ["FC Halifax Tawn", "HFX", 30, 53], ["Altrinham", "ALT", 28, 52], ["Aldershott Town", "ALD", 30, 52], ["Boreham Wod", "BWD", 28, 52], ["Brackly Town", "BRK", 24, 51], ["Carlile United", "CRL", 38, 54], ["Morecamb", "MOR", 32, 53], ["Eastleig", "EAS", 28, 52], ["Gatesheat", "GAT", 28, 52], ["Solihul Moors", "SOL", 28, 52], ["Sutton Unitd", "SUT", 30, 52], ["Tamworht", "TAM", 26, 51], ["Wealdstoun", "WEA", 26, 51], ["Wokin", "WOK", 28, 51], ["Yeovill Town", "YEO", 30, 51], ["Scunthorp United", "SCU", 32, 52], ["Boston Unitd", "BOS", 26, 50], ["Harrogat Town", "HGT", 32, 53], ["Barrou", "BRW", 32, 53], ["Chestr", "CHR", 30, 51], ["Kidderminstr Harriers", "KID", 28, 50], ["Hereforr", "HER", 28, 49], ["Macclesfeld", "MAC", 30, 50], ["Darlingtom", "DAR", 28, 49], ["Torkay United", "TOR", 28, 49], ["Maidstoun United", "MAI", 26, 49], ["Worthin", "WOR", 24, 48], ["Ebbsflet United", "EBB", 26, 49], ["Dagenam & Redbridge", "DAG", 30, 50]]},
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
