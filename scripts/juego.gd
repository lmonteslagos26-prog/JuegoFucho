extends Node
## "Juego" es un script global (autoload): existe siempre, en todas las pantallas.
## Aquí viven los datos de la carrera (tu club, la división, el dinero...)
## y las funciones para guardarlos y cargarlos del teléfono.

const RUTA_PARTIDA := "user://partida.json"
const RUTA_OPCIONES := "user://opciones.cfg"

## La división más baja es la 5; la más alta, la 1.
const DIVISION_INICIAL := 5

## Clubes que ya existen en la División 5 (todos inventados).
## Puedes dirigir uno de ellos, y los demás son tus rivales.
## dificultad: 1 = fácil, 2 = media, 3 = difícil
const CLUBES_EXISTENTES := [
	{"nombre": "Atlético Ribera", "color": Color("#E74C3C"), "dinero": 80000, "dificultad": 1,
		"descripcion": "Club de pueblo con buena cantera y una hinchada fiel."},
	{"nombre": "Unión Los Pinos", "color": Color("#27AE60"), "dinero": 65000, "dificultad": 1,
		"descripcion": "Siempre pelea arriba, pero nunca logra subir."},
	{"nombre": "Deportivo Bahía", "color": Color("#3498DB"), "dinero": 55000, "dificultad": 2,
		"descripcion": "Equipo de puerto, ordenado y difícil de ganarle en casa."},
	{"nombre": "Real Molinos", "color": Color("#9B59B6"), "dinero": 50000, "dificultad": 2,
		"descripcion": "Un club histórico que cayó hasta la última división."},
	{"nombre": "Sporting Cerro Alto", "color": Color("#F39C12"), "dinero": 40000, "dificultad": 2,
		"descripcion": "Juega en la montaña: a los rivales les cuesta respirar."},
	{"nombre": "Club Estrella Sur", "color": Color("#F1C40F"), "dinero": 30000, "dificultad": 3,
		"descripcion": "Recién fundado, con pocos socios y muchas ganas."},
	{"nombre": "Racing Valle Verde", "color": Color("#1ABC9C"), "dinero": 25000, "dificultad": 3,
		"descripcion": "Casi en quiebra. Sacarlo adelante es todo un reto."},
	{"nombre": "CD Puerto Viejo", "color": Color("#95A5A6"), "dinero": 20000, "dificultad": 3,
		"descripcion": "El club más modesto de la liga. ¿Lo llevarás a la cima?"},
]

# --- Datos de la carrera ---
var nombre_club: String = ""
var division: int = DIVISION_INICIAL
var temporada: int = 1
var jornada: int = 1
var dinero: int = 50000
var puntos: int = 0
var proximo_rival: String = ""

# --- Opciones ---
var musica_activada: bool = true
var sonido_activado: bool = true


func _ready() -> void:
	cargar_opciones()


func hay_partida_guardada() -> bool:
	return FileAccess.file_exists(RUTA_PARTIDA)


func nueva_carrera(nombre: String, dinero_inicial: int = 50000) -> void:
	nombre_club = nombre
	division = DIVISION_INICIAL
	temporada = 1
	jornada = 1
	dinero = dinero_inicial
	puntos = 0
	proximo_rival = _rival_de_la_jornada()
	guardar_partida()


## Lista de rivales: todos los clubes de la liga menos el tuyo.
func rivales() -> Array:
	var lista := []
	for club in CLUBES_EXISTENTES:
		if club.nombre != nombre_club:
			lista.append(club.nombre)
	return lista


func _rival_de_la_jornada() -> String:
	var lista := rivales()
	return lista[(jornada - 1) % lista.size()]


func texto_dificultad(nivel: int) -> String:
	return ["Fácil", "Media", "Difícil"][clampi(nivel, 1, 3) - 1]


## Partido de prueba: el resultado es al azar. En la Fase 3 del roadmap
## esto se cambia por un partido jugable de verdad.
func jugar_partido_rapido() -> Dictionary:
	var goles_tuyos := randi_range(0, 4)
	var goles_rival := randi_range(0, 3)
	var premio := 0
	if goles_tuyos > goles_rival:
		puntos += 3
		premio = 5000
	elif goles_tuyos == goles_rival:
		puntos += 1
		premio = 2000
	else:
		premio = 500
	dinero += premio
	var resultado := {
		"rival": proximo_rival,
		"goles_tuyos": goles_tuyos,
		"goles_rival": goles_rival,
		"premio": premio,
	}
	jornada += 1
	proximo_rival = _rival_de_la_jornada()
	guardar_partida()
	return resultado


func nombre_division() -> String:
	return "División %d" % division


func dinero_con_formato() -> String:
	return formatear_dinero(dinero)


## Convierte 50000 en "$ 50.000"
func formatear_dinero(cantidad: int) -> String:
	var texto := str(cantidad)
	var con_puntos := ""
	while texto.length() > 3:
		con_puntos = "." + texto.right(3) + con_puntos
		texto = texto.left(texto.length() - 3)
	return "$ " + texto + con_puntos


func guardar_partida() -> void:
	var datos := {
		"nombre_club": nombre_club,
		"division": division,
		"temporada": temporada,
		"jornada": jornada,
		"dinero": dinero,
		"puntos": puntos,
		"proximo_rival": proximo_rival,
	}
	var archivo := FileAccess.open(RUTA_PARTIDA, FileAccess.WRITE)
	if archivo:
		archivo.store_string(JSON.stringify(datos, "\t"))


func cargar_partida() -> bool:
	if not hay_partida_guardada():
		return false
	var datos = JSON.parse_string(FileAccess.get_file_as_string(RUTA_PARTIDA))
	if typeof(datos) != TYPE_DICTIONARY:
		return false
	nombre_club = str(datos.get("nombre_club", "Mi Club"))
	division = int(datos.get("division", DIVISION_INICIAL))
	temporada = int(datos.get("temporada", 1))
	jornada = int(datos.get("jornada", 1))
	dinero = int(datos.get("dinero", 50000))
	puntos = int(datos.get("puntos", 0))
	proximo_rival = str(datos.get("proximo_rival", _rival_de_la_jornada()))
	return true


func guardar_opciones() -> void:
	var config := ConfigFile.new()
	config.set_value("audio", "musica", musica_activada)
	config.set_value("audio", "sonido", sonido_activado)
	config.save(RUTA_OPCIONES)


func cargar_opciones() -> void:
	var config := ConfigFile.new()
	if config.load(RUTA_OPCIONES) == OK:
		musica_activada = config.get_value("audio", "musica", true)
		sonido_activado = config.get_value("audio", "sonido", true)
