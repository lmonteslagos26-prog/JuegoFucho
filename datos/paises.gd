extends RefCounted
## PAÍSES Y BANDERAS: nombre de cada país y cómo se dibuja su bandera.
## Las banderas se dibujan con formas simples (scripts/bandera.gd), sin
## imágenes: franjas, cruces, círculos... Los escudos y estrellas se
## simplifican a un círculo o un triángulo.
##
## Cada bandera es una lista de "capas" que se pintan una encima de otra:
##   ["h", [colores]]          franjas horizontales iguales (repetir un color = franja más ancha)
##   ["v", [colores]]          franjas verticales iguales
##   ["cruz", color, grosor]   cruz centrada (Inglaterra)
##   ["nordica", color, grosor] cruz corrida hacia el mástil (Suecia, Noruega...)
##   ["aspa", color, grosor]   cruz en X (Escocia)
##   ["circulo", color, radio, x]  círculo (radio y x en partes del alto/ancho)
##   ["rombo", color]          rombo (Brasil)
##   ["triangulo", color, largo] triángulo desde el mástil
##   ["canton", color]         rectángulo arriba a la izquierda (Estados Unidos)
##   ["cruz_chica", color]     cruz chica centrada (Suiza)

const PAISES := {
	"FIN": ["Finlandia", [["h", ["#FFFFFF"]], ["nordica", "#002F6C", 0.24]]],
	"SVK": ["Eslovaquia", [["h", ["#FFFFFF", "#0B4EA2", "#EE1C25"]], ["circulo", "#EE1C25", 0.22, 0.34]]],
	"ALB": ["Albania", [["h", ["#E41E20"]], ["circulo", "#000000", 0.25, 0.5]]],
	"MNE": ["Montenegro", [["h", ["#C40308"]], ["circulo", "#D3AE3B", 0.25, 0.5]]],
	"LTU": ["Lituania", [["h", ["#FDB913", "#006A44", "#C1272D"]]]],
	"CYP": ["Chipre", [["h", ["#FFFFFF"]], ["circulo", "#D57800", 0.22, 0.5]]],
	"GUI": ["Guinea", [["v", ["#CE1126", "#FCD116", "#009460"]]]],
	"ZAM": ["Zambia", [["h", ["#198A00"]], ["v", ["#198A00", "#198A00", "#198A00", "#DE2010", "#000000", "#EF7D00"]]]],
	"ZIM": ["Zimbabue", [["h", ["#006400", "#FFD200", "#D40000", "#000000", "#D40000", "#FFD200", "#006400"]], ["triangulo", "#FFFFFF", 0.42]]],
	"KEN": ["Kenia", [["h", ["#000000", "#BB0000", "#006600"]], ["circulo", "#BB0000", 0.22, 0.5]]],
	"UGA": ["Uganda", [["h", ["#000000", "#FCDC04", "#D90000", "#000000", "#FCDC04", "#D90000"]], ["circulo", "#FFFFFF", 0.2, 0.5]]],
	"PER": ["Perú", [["v", ["#D91023", "#FFFFFF", "#D91023"]]]],
	"SUR": ["Surinam", [["h", ["#377E3F", "#FFFFFF", "#B40A2D", "#B40A2D", "#FFFFFF", "#377E3F"]], ["circulo", "#ECC81D", 0.16, 0.5]]],
	"BER": ["Bermudas", [["h", ["#C8102E"]], ["canton", "#012169"]]],
	"ENG": ["Inglaterra", [["h", ["#FFFFFF"]], ["cruz", "#CE1124", 0.2]]],
	"SCO": ["Escocia", [["h", ["#005EB8"]], ["aspa", "#FFFFFF", 0.14]]],
	"WAL": ["Gales", [["h", ["#FFFFFF", "#00B140"]], ["circulo", "#C8102E", 0.3, 0.5]]],
	"NIR": ["Irlanda del Norte", [["h", ["#FFFFFF"]], ["cruz", "#CE1124", 0.16], ["circulo", "#CE1124", 0.16, 0.5]]],
	"IRL": ["Irlanda", [["v", ["#169B62", "#FFFFFF", "#FF883E"]]]],
	"ESP": ["España", [["h", ["#AA151B", "#F1BF00", "#F1BF00", "#AA151B"]]]],
	"FRA": ["Francia", [["v", ["#002395", "#FFFFFF", "#ED2939"]]]],
	"ITA": ["Italia", [["v", ["#009246", "#FFFFFF", "#CE2B37"]]]],
	"GER": ["Alemania", [["h", ["#000000", "#DD0000", "#FFCE00"]]]],
	"NED": ["Países Bajos", [["h", ["#AE1C28", "#FFFFFF", "#21468B"]]]],
	"BEL": ["Bélgica", [["v", ["#000000", "#FDDA24", "#EF3340"]]]],
	"POR": ["Portugal", [["v", ["#006600", "#006600", "#FF0000", "#FF0000", "#FF0000"]], ["circulo", "#FFCC00", 0.2, 0.4]]],
	"BRA": ["Brasil", [["h", ["#009C3B"]], ["rombo", "#FFDF00"], ["circulo", "#002776", 0.22, 0.5]]],
	"ARG": ["Argentina", [["h", ["#74ACDF", "#FFFFFF", "#74ACDF"]], ["circulo", "#F6B40E", 0.1, 0.5]]],
	"URU": ["Uruguay", [["h", ["#FFFFFF", "#0038A8", "#FFFFFF", "#0038A8", "#FFFFFF", "#0038A8", "#FFFFFF", "#0038A8", "#FFFFFF"]],
		["canton", "#FFFFFF"], ["circulo", "#FCD116", 0.14, 0.2]]],
	"COL": ["Colombia", [["h", ["#FCD116", "#FCD116", "#003893", "#CE1126"]]]],
	"ECU": ["Ecuador", [["h", ["#FFDD00", "#FFDD00", "#034EA2", "#ED1C24"]], ["circulo", "#7A5C2E", 0.12, 0.5]]],
	"PAR": ["Paraguay", [["h", ["#D52B1E", "#FFFFFF", "#0038A8"]], ["circulo", "#0038A8", 0.1, 0.5]]],
	"CHI": ["Chile", [["h", ["#FFFFFF", "#D52B1E"]], ["canton", "#0039A6"], ["circulo", "#FFFFFF", 0.1, 0.17]]],
	"MEX": ["México", [["v", ["#006847", "#FFFFFF", "#CE1126"]], ["circulo", "#8C5A2B", 0.12, 0.5]]],
	"USA": ["Estados Unidos", [["h", ["#B22234", "#FFFFFF", "#B22234", "#FFFFFF", "#B22234", "#FFFFFF", "#B22234"]], ["canton", "#3C3B6E"]]],
	"CAN": ["Canadá", [["v", ["#FF0000", "#FFFFFF", "#FFFFFF", "#FF0000"]], ["circulo", "#FF0000", 0.2, 0.5]]],
	"JAM": ["Jamaica", [["h", ["#009B3A"]], ["aspa", "#FED100", 0.16]]],
	"NOR": ["Noruega", [["h", ["#BA0C2F"]], ["nordica", "#FFFFFF", 0.3], ["nordica", "#00205B", 0.15]]],
	"SWE": ["Suecia", [["h", ["#006AA7"]], ["nordica", "#FECC00", 0.2]]],
	"DEN": ["Dinamarca", [["h", ["#C8102E"]], ["nordica", "#FFFFFF", 0.18]]],
	"ISL": ["Islandia", [["h", ["#02529C"]], ["nordica", "#FFFFFF", 0.3], ["nordica", "#DC1E35", 0.15]]],
	"POL": ["Polonia", [["h", ["#FFFFFF", "#DC143C"]]]],
	"UKR": ["Ucrania", [["h", ["#0057B7", "#FFD700"]]]],
	"HUN": ["Hungría", [["h", ["#CE2939", "#FFFFFF", "#477050"]]]],
	"AUT": ["Austria", [["h", ["#ED2939", "#FFFFFF", "#ED2939"]]]],
	"SUI": ["Suiza", [["h", ["#DA291C"]], ["cruz_chica", "#FFFFFF"]]],
	"CZE": ["Chequia", [["h", ["#FFFFFF", "#D7141A"]], ["triangulo", "#11457E", 0.5]]],
	"CRO": ["Croacia", [["h", ["#FF0000", "#FFFFFF", "#171796"]], ["circulo", "#FF0000", 0.16, 0.5]]],
	"SRB": ["Serbia", [["h", ["#C6363C", "#0C4076", "#FFFFFF"]], ["circulo", "#C6363C", 0.16, 0.35]]],
	"SVN": ["Eslovenia", [["h", ["#FFFFFF", "#005DA4", "#ED1C24"]], ["circulo", "#005DA4", 0.14, 0.3]]],
	"BIH": ["Bosnia", [["h", ["#002395"]], ["triangulo", "#FECB00", 0.55]]],
	"BUL": ["Bulgaria", [["h", ["#FFFFFF", "#00966E", "#D62612"]]]],
	"ROU": ["Rumania", [["v", ["#002B7F", "#FCD116", "#CE1126"]]]],
	"GRE": ["Grecia", [["h", ["#0D5EAF", "#FFFFFF", "#0D5EAF", "#FFFFFF", "#0D5EAF", "#FFFFFF", "#0D5EAF", "#FFFFFF", "#0D5EAF"]],
		["canton", "#0D5EAF"]]],
	"TUR": ["Turquía", [["h", ["#E30A17"]], ["circulo", "#FFFFFF", 0.26, 0.4], ["circulo", "#E30A17", 0.21, 0.44]]],
	"GEO": ["Georgia", [["h", ["#FFFFFF"]], ["cruz", "#FF0000", 0.18]]],
	"UZB": ["Uzbekistán", [["h", ["#0099B5", "#FFFFFF", "#1EB53A"]]]],
	"JPN": ["Japón", [["h", ["#FFFFFF"]], ["circulo", "#BC002D", 0.3, 0.5]]],
	"KOR": ["Corea del Sur", [["h", ["#FFFFFF"]], ["circulo", "#CD2E3A", 0.25, 0.5]]],
	"AUS": ["Australia", [["h", ["#012169"]], ["canton", "#C8102E"], ["circulo", "#FFFFFF", 0.1, 0.72]]],
	"NZL": ["Nueva Zelanda", [["h", ["#012169"]], ["canton", "#C8102E"], ["circulo", "#C8102E", 0.08, 0.75]]],
	"EGY": ["Egipto", [["h", ["#CE1126", "#FFFFFF", "#000000"]], ["circulo", "#C09300", 0.1, 0.5]]],
	"MAR": ["Marruecos", [["h", ["#C1272D"]], ["circulo", "#006233", 0.16, 0.5]]],
	"SEN": ["Senegal", [["v", ["#00853F", "#FDEF42", "#E31B23"]], ["circulo", "#00853F", 0.1, 0.5]]],
	"CIV": ["Costa de Marfil", [["v", ["#F77F00", "#FFFFFF", "#009E60"]]]],
	"GHA": ["Ghana", [["h", ["#CE1126", "#FCD116", "#006B3F"]], ["circulo", "#000000", 0.1, 0.5]]],
	"NGA": ["Nigeria", [["v", ["#008751", "#FFFFFF", "#008751"]]]],
	"CMR": ["Camerún", [["v", ["#007A5E", "#CE1126", "#FCD116"]], ["circulo", "#FCD116", 0.1, 0.5]]],
	"MLI": ["Malí", [["v", ["#14B53A", "#FCD116", "#CE1126"]]]],
	"BFA": ["Burkina Faso", [["h", ["#EF2B2D", "#009E49"]], ["circulo", "#FCD116", 0.12, 0.5]]],
	"GAM": ["Gambia", [["h", ["#CE1126", "#CE1126", "#FFFFFF", "#0C1C8C", "#FFFFFF", "#3A7728", "#3A7728"]]]],
	"SLE": ["Sierra Leona", [["h", ["#1EB53A", "#FFFFFF", "#0072C6"]]]],
	"COD": ["RD Congo", [["h", ["#007FFF"]], ["aspa", "#CE1021", 0.12], ["circulo", "#F7D618", 0.1, 0.15]]],
	"MOZ": ["Mozambique", [["h", ["#009A44", "#000000", "#FCE100"]], ["triangulo", "#D21034", 0.45]]],
	"ALG": ["Argelia", [["v", ["#006233", "#FFFFFF"]], ["circulo", "#D21034", 0.2, 0.5]]],
	"TUN": ["Túnez", [["h", ["#E70013"]], ["circulo", "#FFFFFF", 0.3, 0.5], ["circulo", "#E70013", 0.16, 0.5]]],
	"LBN": ["Líbano", [["h", ["#ED1C24", "#FFFFFF", "#FFFFFF", "#ED1C24"]], ["circulo", "#00A651", 0.14, 0.5]]],
}

## País por defecto si un jugador no tiene uno.
const POR_DEFECTO := "ENG"

## Países de los jugadores generados según los apellidos de su liga
## (datos/mundo.gd, "apellidos"): [código, probabilidad].
const PAISES_POR_APELLIDOS := {
	"es": [["ESP", 0.85], ["ARG", 0.05], ["URU", 0.03], ["COL", 0.03], ["MEX", 0.02], ["CHI", 0.02]],
	"de": [["GER", 0.82], ["AUT", 0.1], ["SUI", 0.08]],
	"it": [["ITA", 0.9], ["ARG", 0.05], ["URU", 0.05]],
	"fr": [["FRA", 0.8], ["SEN", 0.05], ["CIV", 0.05], ["MLI", 0.04], ["CMR", 0.03], ["ALG", 0.03]],
	"pt": [["POR", 0.75], ["BRA", 0.25]],
	"nl": [["NED", 0.85], ["BEL", 0.15]],
	"en": [["ENG", 0.82], ["SCO", 0.06], ["WAL", 0.05], ["IRL", 0.04], ["NIR", 0.03]],
}
## En las ligas "mix" el país sale del apellido.
const PAIS_DE_APELLIDO := {
	"Okafor": "NGA", "Mensah": "GHA", "Adeyemi": "NGA", "Boateng": "GHA", "Kowalczyk": "POL",
	"Lindqvist": "SWE", "Novak": "SVN", "Petrović": "SRB", "Yilmaz": "TUR", "Haddad": "LBN",
	"Kovač": "CRO", "Svensson": "SWE", "Andersen": "DEN", "Popescu": "ROU", "Nakamura": "JPN",
	"Silva": "BRA", "Mendoza": "COL", "Rojas": "CHI", "Benali": "ALG", "Ziyech": "MAR",
	"Kamara": "SLE", "Osei": "GHA", "Dragović": "AUT", "Horvat": "CRO",
}


static func nombre(codigo: String) -> String:
	return str(PAISES.get(codigo, [codigo])[0])


## Un país al azar para un jugador generado con estos apellidos.
static func sortear(apellidos: String, apellido: String) -> String:
	if PAIS_DE_APELLIDO.has(apellido):
		return PAIS_DE_APELLIDO[apellido]
	var opciones: Array = PAISES_POR_APELLIDOS.get(apellidos, [])
	var r := randf()
	for o in opciones:
		r -= float(o[1])
		if r <= 0.0:
			return o[0]
	return opciones[0][0] if not opciones.is_empty() else POR_DEFECTO
