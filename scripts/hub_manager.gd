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
## Qué muestra la sección Tabla: "Tabla", "Goleadores", "Asistencias" o "Mejores"
var _vista_tabla: String = "Tabla"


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
	var jornada_mostrar := mini(Juego.jornada, Juego.total_jornadas())
	%InfoCarrera.text = "%s  ·  Temporada %d  ·  Jornada %d/%d" % [
		Juego.nombre_division(), Juego.temporada, jornada_mostrar, Juego.total_jornadas()]
	%Dinero.text = Juego.dinero_con_formato()
	if Juego.temporada_terminada():
		%TuClub.text = "Temporada"
		%Rival.text = "terminada"
		%BotonJugar.text = "Ver resumen de la temporada"
	elif Juego.proximo_rival == "":
		%TuClub.text = Juego.nombre_club
		%Rival.text = "Descanso"
		%BotonJugar.text = "Pasar jornada"
	else:
		var local := Juego.nombre_club if Juego.juegas_de_local else Juego.proximo_rival
		var visita := Juego.proximo_rival if Juego.juegas_de_local else Juego.nombre_club
		%TuClub.text = local
		%Rival.text = visita
		%BotonJugar.text = "Jugar partido"
	%Puntos.text = "Vas %dº con %d puntos." % [Juego.posicion_actual(), Juego.puntos]
	%Texto.text = Juego.texto_objetivo()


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
	var anchos := [70, 0, 80, 50, 50, 70]
	%ListaSeccion.add_child(_fila(["POS", "JUGADOR", "MEDIA", "G", "A", "NOTA"], anchos, true, 20))
	for j in club.jugadores:
		var e := Juego.estadistica_jugador(j)
		var nota: String = ("%.1f" % e.nota) if e.pj > 0 else "-"
		%ListaSeccion.add_child(_fila([j[1], j[0], j[2], e.goles, e.asistencias, nota], anchos, false, 24))


func _mostrar_tabla() -> void:
	%TextoSeccion.text = "%s  ·  Jornada %d de %d" % [Juego.nombre_division(),
		mini(Juego.jornada - 1, Juego.total_jornadas()), Juego.total_jornadas()]
	var botones := HFlowContainer.new()
	botones.add_theme_constant_override("h_separation", 8)
	botones.add_theme_constant_override("v_separation", 8)
	for vista in ["Tabla", "Goleadores", "Asistencias", "Mejores"]:
		var b := Button.new()
		b.text = vista
		b.toggle_mode = true
		b.button_pressed = vista == _vista_tabla
		b.custom_minimum_size = Vector2(0, 60)
		b.add_theme_font_size_override("font_size", 22)
		b.pressed.connect(_cambiar_vista_tabla.bind(vista))
		botones.add_child(b)
	%ListaSeccion.add_child(botones)
	match _vista_tabla:
		"Goleadores":
			_mostrar_ranking("goles", "GOLES")
		"Asistencias":
			_mostrar_ranking("asistencias", "ASIST")
		"Mejores":
			_mostrar_mejores()
		_:
			_mostrar_posiciones()


func _cambiar_vista_tabla(vista: String) -> void:
	_vista_tabla = vista
	_al_elegir_seccion("Tabla")


func _mostrar_posiciones() -> void:
	var anchos := [44, 0, 44, 44, 44, 44, 60, 60]
	%ListaSeccion.add_child(_fila(["#", "CLUB", "PJ", "G", "E", "P", "DG", "PTS"], anchos, true, 20))
	var pos := 1
	for f in Juego.tabla_ordenada():
		var dg: int = f.gf - f.gc
		%ListaSeccion.add_child(_fila(
			[pos, f.nombre, f.pj, f.g, f.e, f.p, ("+%d" % dg) if dg > 0 else str(dg), f.pts],
			anchos, f.nombre == Juego.nombre_club, 20))
		pos += 1


func _mostrar_ranking(campo: String, titulo: String) -> void:
	var lista := Juego.ranking(campo, "", 20)
	if lista.is_empty():
		%ListaSeccion.add_child(_fila(["Todavía no hay datos: juega una jornada."], [0]))
		return
	var anchos := [44, 0, 90, 80]
	%ListaSeccion.add_child(_fila(["#", "JUGADOR", "CLUB", titulo], anchos, true, 20))
	var i := 1
	for f in lista:
		var club_corto := str(Juego.buscar_club(f.club).get("corto", f.club.left(3).to_upper()))
		%ListaSeccion.add_child(_fila([i, f.nombre, club_corto, f[campo]], anchos,
			f.club == Juego.nombre_club, 22))
		i += 1


func _mostrar_mejores() -> void:
	var lista := Juego.mejores_jugadores(20, "")
	if lista.is_empty():
		%ListaSeccion.add_child(_fila(["Todavía no hay datos: juega una jornada."], [0]))
		return
	var anchos := [44, 0, 70, 90, 80]
	%ListaSeccion.add_child(_fila(["#", "JUGADOR", "POS", "CLUB", "NOTA"], anchos, true, 20))
	var i := 1
	for f in lista:
		var club_corto := str(Juego.buscar_club(f.club).get("corto", f.club.left(3).to_upper()))
		%ListaSeccion.add_child(_fila([i, f.nombre, f.pos, club_corto, "%.2f" % f.nota], anchos,
			f.club == Juego.nombre_club, 22))
		i += 1


func _al_tocar_jugar() -> void:
	if Juego.temporada_terminada():
		get_tree().change_scene_to_file("res://escenas/resumen_temporada.tscn")
		return
	var r := Juego.jugar_partido_rapido()
	if r.descanso:
		%Resultado.text = "Jornada de descanso: tu club no jugó."
	else:
		var titulo := "Empate"
		if r.goles_tuyos > r.goles_rival:
			titulo = "¡Victoria!"
		elif r.goles_tuyos < r.goles_rival:
			titulo = "Derrota"
		var marcador := "%s %d - %d %s" % [Juego.nombre_club, r.goles_tuyos, r.goles_rival, r.rival]
		if not r.local:
			marcador = "%s %d - %d %s" % [r.rival, r.goles_rival, r.goles_tuyos, Juego.nombre_club]
		var texto := "%s  %s\nPremio: %s" % [titulo, marcador, Juego.formatear_dinero(r.premio)]
		if not r.goleadores.is_empty():
			texto += "\nGoles: " + ", ".join(r.goleadores)
		%Resultado.text = texto
	if r.fin_temporada:
		%Resultado.text += "\n¡Se terminó la temporada!"
	%Resultado.visible = true
	_actualizar_datos()


func _al_tocar_menu() -> void:
	get_tree().change_scene_to_file("res://escenas/menu_principal.tscn")
