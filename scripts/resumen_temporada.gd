extends Control
## Resumen al terminar la temporada: posición final, títulos, récord,
## mejores jugadores y goleadores. Sirve para cualquier liga: todo sale
## de Juego.resumen_final, que se arma al jugar la última jornada.

const DORADO := Color(0.961, 0.773, 0.259)
const VERDE := Color(0.18, 0.8, 0.44)
const ROJO := Color(0.91, 0.3, 0.24)


func _ready() -> void:
	%BotonSiguiente.pressed.connect(_al_tocar_siguiente)
	%BotonVolver.pressed.connect(_al_tocar_volver)
	var r: Dictionary = Juego.resumen_final
	if r.is_empty():
		_texto(%Contenido, "Todavía no termina la temporada.", 30)
		%BotonSiguiente.visible = false
		return
	%BotonSiguiente.text = "Empezar la temporada %d" % (Juego.temporada + 1)
	_armar(r)


func _armar(r: Dictionary) -> void:
	var c: VBoxContainer = %Contenido
	_texto(c, "FIN DE LA TEMPORADA %d" % int(r.temporada), 24, DORADO)
	_texto(c, Juego.nombre_club, 48)

	# Posición final y títulos
	var tarjeta := _tarjeta(c, "POSICIÓN FINAL")
	var pos := int(r.posicion)
	var titulo_pos := "%dº de %d en la %s" % [pos, int(r.total_clubes), r.liga]
	_texto(tarjeta, titulo_pos, 34)
	if r.titulos.is_empty():
		_texto(tarjeta, "Campeón: %s" % r.campeon, 24)
	else:
		for t in r.titulos:
			_texto(tarjeta, "🏆 ¡CAMPEÓN DE LA %s!" % str(t).to_upper(), 32, DORADO)
	var cumplido: bool = r.objetivo_cumplido
	_texto(tarjeta, ("✔ Objetivo cumplido: " if cumplido else "✘ Objetivo no cumplido: ") + r.objetivo,
		22, VERDE if cumplido else ROJO)
	_texto(tarjeta, "Premio por la posición: %s" % Juego.formatear_dinero(int(r.premio_final)), 22, DORADO)

	# Récord
	tarjeta = _tarjeta(c, "TU TEMPORADA")
	_texto(tarjeta, "%d puntos  ·  %d G  %d E  %d P" % [int(r.pts), int(r.g), int(r.e), int(r.p)], 28)
	_texto(tarjeta, "Goles: %d a favor, %d en contra" % [int(r.gf), int(r.gc)], 24)
	var mv: Dictionary = r.mejor_victoria
	if not mv.is_empty():
		_texto(tarjeta, "Mejor victoria: %d-%d contra %s (jornada %d)" % [
			int(mv.gf), int(mv.gc), mv.rival, int(mv.jornada)], 22)

	# Mejores jugadores
	if not r.mejores_jugadores.is_empty():
		tarjeta = _tarjeta(c, "MEJORES JUGADORES")
		var i := 1
		for j in r.mejores_jugadores:
			var linea := "%d. %s (%s)  ·  nota %.1f" % [i, j.nombre, j.pos, float(j.nota)]
			_texto(tarjeta, linea, 24, DORADO if i == 1 else Color.WHITE)
			i += 1

	# Goleadores de tu club
	if not r.goleadores_club.is_empty():
		tarjeta = _tarjeta(c, "GOLEADORES DE TU CLUB")
		for j in r.goleadores_club:
			_texto(tarjeta, "%s  ·  %d goles, %d asistencias" % [j.nombre, int(j.goles), int(j.get("asistencias", 0))], 24)

	# Goleadores de la liga
	if not r.goleadores_liga.is_empty():
		tarjeta = _tarjeta(c, "MÁXIMOS GOLEADORES DE LA LIGA")
		var i := 1
		for j in r.goleadores_liga:
			var es_tuyo: bool = j.club == Juego.nombre_club
			_texto(tarjeta, "%d. %s (%s)  ·  %d" % [i, j.nombre, j.club, int(j.goles)], 22,
				DORADO if es_tuyo else Color.WHITE)
			i += 1

	# Asistencias y mejores de la liga
	if not r.get("asistentes_liga", []).is_empty():
		tarjeta = _tarjeta(c, "MÁXIMOS ASISTENTES DE LA LIGA")
		var i := 1
		for j in r.asistentes_liga:
			_texto(tarjeta, "%d. %s (%s)  ·  %d" % [i, j.nombre, j.club, int(j.asistencias)], 22,
				DORADO if j.club == Juego.nombre_club else Color.WHITE)
			i += 1
	if not r.get("mejores_liga", []).is_empty():
		tarjeta = _tarjeta(c, "MEJORES JUGADORES DE LA LIGA (NOTA)")
		var i := 1
		for j in r.mejores_liga:
			_texto(tarjeta, "%d. %s (%s, %s)  ·  %.2f" % [i, j.nombre, j.pos, j.club, float(j.nota)], 22,
				DORADO if j.club == Juego.nombre_club else Color.WHITE)
			i += 1

	# Palmarés de toda la carrera
	if not Juego.palmares.is_empty():
		tarjeta = _tarjeta(c, "TUS TÍTULOS")
		for p in Juego.palmares:
			_texto(tarjeta, "Temporada %d: %s" % [int(p.temporada), p.titulo], 22)


func _tarjeta(padre: Control, etiqueta: String) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"Tarjeta"
	padre.add_child(panel)
	var columna := VBoxContainer.new()
	columna.add_theme_constant_override("separation", 8)
	panel.add_child(columna)
	var l := Label.new()
	l.text = etiqueta
	l.theme_type_variation = &"TextoEtiqueta"
	columna.add_child(l)
	return columna


func _texto(padre: Control, texto: String, tam: int, color: Color = Color.WHITE) -> Label:
	var l := Label.new()
	l.text = texto
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	padre.add_child(l)
	return l


func _al_tocar_siguiente() -> void:
	Juego.siguiente_temporada()
	get_tree().change_scene_to_file("res://escenas/hub_manager.tscn")


func _al_tocar_volver() -> void:
	get_tree().change_scene_to_file("res://escenas/hub_manager.tscn")
