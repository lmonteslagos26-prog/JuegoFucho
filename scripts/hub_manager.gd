extends Control
## El "hub" del mánager: la pantalla central de tu carrera.
## Arriba ves tu club, abajo una barra para moverte entre secciones.
## "Inicio", "Plantilla" y "Tabla" tienen contenido; el resto dice "Próximamente".

const TEXTOS_SECCIONES := {
	"Entrenar": "Aquí podrás entrenar a tus jugadores para que mejoren.",
	"Fichajes": "Aquí podrás comprar y vender jugadores.",
}

@onready var pagina_inicio: Control = %PaginaInicio
@onready var pagina_otra: Control = %PaginaOtra

const DORADO := Color(0.961, 0.773, 0.259)
const NOMBRES_POSICION := {"POR": "Portero", "DEF": "Defensa", "MED": "Medio", "DEL": "Delantero"}
var _seccion_actual: String = "Inicio"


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
	if Juego.division == 1:
		%Texto.text = "Termina entre los 4 primeros para jugar en Europa."
	else:
		%Texto.text = "Termina entre los 3 primeros para subir a la División %d." % (Juego.division - 1)


func _al_elegir_seccion(nombre: String) -> void:
	_seccion_actual = nombre
	pagina_inicio.visible = nombre == "Inicio"
	pagina_otra.visible = nombre != "Inicio"
	if nombre == "Inicio":
		return
	%TituloSeccion.text = nombre
	for hijo in %ListaSeccion.get_children():
		hijo.queue_free()
	match nombre:
		"Plantilla":
			_mostrar_plantilla()
		"Tabla":
			_mostrar_tabla()
		_:
			%TextoSeccion.text = TEXTOS_SECCIONES.get(nombre, "") + "\n\nPróximamente."


func _fila(textos: Array, anchos: Array, resaltar: bool = false, tam: int = 22) -> HBoxContainer:
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 6)
	for i in textos.size():
		var l := Label.new()
		l.text = str(textos[i])
		l.add_theme_font_size_override("font_size", tam)
		if anchos[i] == 0:
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			l.clip_text = true
		else:
			l.custom_minimum_size = Vector2(anchos[i], 0)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		if resaltar:
			l.add_theme_color_override("font_color", DORADO)
		fila.add_child(l)
	return fila


func _mostrar_plantilla() -> void:
	var club := Juego.club_actual()
	if club.is_empty() or club.jugadores.is_empty():
		%TextoSeccion.text = "Tu club todavía no tiene jugadores. Pronto podrás ficharlos."
		return
	%TextoSeccion.text = "Media del equipo: %d" % roundi(Juego.media_club(Juego.nombre_club))
	%ListaSeccion.add_child(_fila(["POS", "JUGADOR", "MEDIA"], [80, 0, 100], true))
	for j in club.jugadores:
		%ListaSeccion.add_child(_fila([j[1], j[0], j[2]], [80, 0, 100], false, 26))


func _mostrar_tabla() -> void:
	%TextoSeccion.text = "%s  ·  Jornada %d" % [Juego.nombre_division(), Juego.jornada]
	var anchos := [44, 0, 44, 44, 44, 44, 60, 60]
	%ListaSeccion.add_child(_fila(["#", "CLUB", "PJ", "G", "E", "P", "DG", "PTS"], anchos, true, 20))
	var pos := 1
	for f in Juego.tabla_ordenada():
		var dg: int = f.gf - f.gc
		%ListaSeccion.add_child(_fila(
			[pos, f.nombre, f.pj, f.g, f.e, f.p, ("+%d" % dg) if dg > 0 else str(dg), f.pts],
			anchos, f.nombre == Juego.nombre_club, 20))
		pos += 1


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
