extends Control
## El "hub" del mánager: la pantalla central de tu carrera.
## Arriba ves tu club, abajo una barra para moverte entre secciones.
## Por ahora solo "Inicio" tiene contenido; el resto dice "Próximamente".

const TEXTOS_SECCIONES := {
	"Plantilla": "Aquí verás a tus jugadores, sus posiciones y sus estadísticas.",
	"Entrenar": "Aquí podrás entrenar a tus jugadores para que mejoren.",
	"Fichajes": "Aquí podrás comprar y vender jugadores.",
	"Tabla": "Aquí verás la tabla de posiciones de tu liga.",
}

@onready var pagina_inicio: Control = %PaginaInicio
@onready var pagina_otra: Control = %PaginaOtra


func _ready() -> void:
	%BotonJugar.pressed.connect(_al_tocar_jugar)
	%BotonMenu.pressed.connect(_al_tocar_menu)
	for boton in %BotonesNav.get_children():
		boton.pressed.connect(_al_elegir_seccion.bind(String(boton.name)))
	%Resultado.visible = false
	_actualizar_datos()
	_al_elegir_seccion("Inicio")


func _actualizar_datos() -> void:
	%NombreClub.text = Juego.nombre_club
	%InfoCarrera.text = "%s  ·  Temporada %d  ·  Jornada %d" % [
		Juego.nombre_division(), Juego.temporada, Juego.jornada]
	%Dinero.text = Juego.dinero_con_formato()
	%TuClub.text = Juego.nombre_club
	%Rival.text = Juego.proximo_rival
	%Puntos.text = "Llevas %d puntos esta temporada." % Juego.puntos


func _al_elegir_seccion(nombre: String) -> void:
	pagina_inicio.visible = nombre == "Inicio"
	pagina_otra.visible = nombre != "Inicio"
	if nombre != "Inicio":
		%TituloSeccion.text = nombre
		%TextoSeccion.text = TEXTOS_SECCIONES.get(nombre, "") + "\n\nPróximamente."


func _al_tocar_jugar() -> void:
	var r := Juego.jugar_partido_rapido()
	var titulo := "Empate"
	if r.goles_tuyos > r.goles_rival:
		titulo = "¡Victoria!"
	elif r.goles_tuyos < r.goles_rival:
		titulo = "Derrota"
	%Resultado.text = "%s  %s %d - %d %s\nPremio: %s" % [
		titulo, Juego.nombre_club, r.goles_tuyos, r.goles_rival, r.rival,
		Juego.formatear_dinero(r.premio)]
	%Resultado.visible = true
	_actualizar_datos()


func _al_tocar_menu() -> void:
	get_tree().change_scene_to_file("res://escenas/menu_principal.tscn")
