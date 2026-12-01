extends Control
## Elige una liga arriba y un club de esa liga abajo.
## Las ligas y clubes vienen de res://datos/ligas.gd: si agregas un club
## o una liga allí, aparece aquí solo.

const Escudo = preload("res://scripts/escudo.gd")
const DORADO := Color(0.961, 0.773, 0.259)
const NOMBRES_POSICION := {"POR": "Portero", "DEF": "Defensa", "MED": "Medio", "DEL": "Delantero"}

var _liga_elegida: String = "premier"


func _ready() -> void:
	%BotonVolver.pressed.connect(_al_tocar_volver)
	%AvisoSobrescribir.visible = Juego.hay_partida_guardada()
	_crear_botones_ligas()
	_mostrar_liga(_liga_elegida)


func _crear_botones_ligas() -> void:
	var grupo := ButtonGroup.new()
	for liga in Juego.ligas():
		var boton := Button.new()
		boton.text = liga.nombre if liga.disponible else "%s (pronto)" % liga.nombre
		boton.toggle_mode = true
		boton.button_group = grupo
		boton.disabled = not liga.disponible
		boton.button_pressed = liga.id == _liga_elegida
		boton.add_theme_font_size_override("font_size", 22)
		boton.custom_minimum_size = Vector2(0, 64)
		boton.pressed.connect(_mostrar_liga.bind(liga.id))
		%Ligas.add_child(boton)


func _mostrar_liga(id_liga: String) -> void:
	_liga_elegida = id_liga
	var liga := Juego.liga(id_liga)
	if liga.nivel == 5:
		%Explicacion.text = "Clubes inventados de la División 5. Con menos dinero, más difícil es subir."
	else:
		%Explicacion.text = "%s de %s, temporada %s. Toca \"Plantilla\" para ver sus jugadores." % [
			liga.nombre, liga.pais, liga.temporada]
	for hijo in %ListaClubes.get_children():
		hijo.queue_free()
	for club in liga.clubes:
		%ListaClubes.add_child(_crear_tarjeta(club, id_liga))


func _crear_tarjeta(club: Dictionary, id_liga: String) -> Control:
	var tarjeta := PanelContainer.new()
	tarjeta.theme_type_variation = &"Tarjeta"

	var columna := VBoxContainer.new()
	columna.add_theme_constant_override("separation", 12)
	tarjeta.add_child(columna)

	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 18)
	columna.add_child(fila)

	var escudo := Escudo.new()
	escudo.configurar(club)
	escudo.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	fila.add_child(escudo)

	var datos := VBoxContainer.new()
	datos.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	datos.add_theme_constant_override("separation", 6)
	fila.add_child(datos)

	var nombre := Label.new()
	nombre.text = club.nombre
	nombre.theme_type_variation = &"TextoTitulo"
	nombre.add_theme_font_size_override("font_size", 30)
	nombre.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	datos.add_child(nombre)

	var descripcion := Label.new()
	descripcion.text = club.descripcion
	descripcion.theme_type_variation = &"TextoSuave"
	descripcion.add_theme_font_size_override("font_size", 21)
	descripcion.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	datos.add_child(descripcion)

	var info := Label.new()
	var texto_info := "Dinero: %s  ·  Dificultad: %s" % [
		Juego.formatear_dinero(club.dinero), Juego.texto_dificultad(club.dificultad)]
	if not club.jugadores.is_empty():
		texto_info += "  ·  Media: %d" % _media_equipo(club)
	info.text = texto_info
	info.add_theme_font_size_override("font_size", 21)
	info.add_theme_color_override("font_color", DORADO)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	datos.add_child(info)

	var botones := HBoxContainer.new()
	botones.add_theme_constant_override("separation", 14)
	columna.add_child(botones)

	var lista_jugadores: Control = null
	if not club.jugadores.is_empty():
		lista_jugadores = _crear_lista_jugadores(club)
		lista_jugadores.visible = false
		var ver := Button.new()
		ver.text = "Plantilla"
		ver.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ver.add_theme_font_size_override("font_size", 24)
		ver.pressed.connect(func(): lista_jugadores.visible = not lista_jugadores.visible)
		botones.add_child(ver)

	var elegir := Button.new()
	elegir.text = "Elegir"
	elegir.theme_type_variation = &"BotonPrincipal"
	elegir.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	elegir.add_theme_font_size_override("font_size", 24)
	elegir.pressed.connect(_al_elegir_club.bind(club, id_liga))
	botones.add_child(elegir)

	if lista_jugadores:
		columna.add_child(lista_jugadores)
	return tarjeta


func _crear_lista_jugadores(club: Dictionary) -> Control:
	var lista := VBoxContainer.new()
	lista.add_theme_constant_override("separation", 4)
	for j in club.jugadores:
		var fila := HBoxContainer.new()
		var pos := Label.new()
		pos.text = j[1]
		pos.tooltip_text = NOMBRES_POSICION.get(j[1], "")
		pos.custom_minimum_size = Vector2(70, 0)
		pos.add_theme_font_size_override("font_size", 22)
		pos.add_theme_color_override("font_color", DORADO)
		fila.add_child(pos)
		var nombre := Label.new()
		nombre.text = j[0]
		nombre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nombre.add_theme_font_size_override("font_size", 22)
		fila.add_child(nombre)
		var media := Label.new()
		media.text = str(j[2])
		media.add_theme_font_size_override("font_size", 22)
		fila.add_child(media)
		lista.add_child(fila)
	return lista


func _media_equipo(club: Dictionary) -> int:
	var total := 0
	for j in club.jugadores:
		total += int(j[2])
	return roundi(float(total) / club.jugadores.size())


func _al_elegir_club(club: Dictionary, id_liga: String) -> void:
	Juego.nueva_carrera(club.nombre, club.dinero, id_liga)
	get_tree().change_scene_to_file("res://escenas/hub_manager.tscn")


func _al_tocar_volver() -> void:
	get_tree().change_scene_to_file("res://escenas/elegir_modo.tscn")
