extends Control
## Lista de clubes que ya existen. Las tarjetas se crean con código,
## una por cada club de Juego.CLUBES_EXISTENTES: si agregas un club allí,
## aparece aquí solo.


func _ready() -> void:
	%BotonVolver.pressed.connect(_al_tocar_volver)
	%AvisoSobrescribir.visible = Juego.hay_partida_guardada()
	for club in Juego.CLUBES_EXISTENTES:
		%ListaClubes.add_child(_crear_tarjeta(club))


func _crear_tarjeta(club: Dictionary) -> Control:
	var tarjeta := PanelContainer.new()
	tarjeta.theme_type_variation = &"Tarjeta"

	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 22)
	tarjeta.add_child(fila)

	# Franja con el color del club
	var color := ColorRect.new()
	color.color = club.color
	color.custom_minimum_size = Vector2(14, 0)
	fila.add_child(color)

	var datos := VBoxContainer.new()
	datos.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	datos.add_theme_constant_override("separation", 6)
	fila.add_child(datos)

	var nombre := Label.new()
	nombre.text = club.nombre
	nombre.theme_type_variation = &"TextoTitulo"
	nombre.add_theme_font_size_override("font_size", 32)
	datos.add_child(nombre)

	var descripcion := Label.new()
	descripcion.text = club.descripcion
	descripcion.theme_type_variation = &"TextoSuave"
	descripcion.add_theme_font_size_override("font_size", 22)
	descripcion.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	datos.add_child(descripcion)

	var info := Label.new()
	info.text = "Dinero: %s  ·  Dificultad: %s" % [
		Juego.formatear_dinero(club.dinero), Juego.texto_dificultad(club.dificultad)]
	info.add_theme_font_size_override("font_size", 22)
	info.add_theme_color_override("font_color", Color(0.961, 0.773, 0.259))
	datos.add_child(info)

	var boton := Button.new()
	boton.text = "Elegir"
	boton.theme_type_variation = &"BotonPrincipal"
	boton.add_theme_font_size_override("font_size", 26)
	boton.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	boton.pressed.connect(_al_elegir_club.bind(club))
	fila.add_child(boton)

	return tarjeta


func _al_elegir_club(club: Dictionary) -> void:
	Juego.nueva_carrera(club.nombre, club.dinero)
	get_tree().change_scene_to_file("res://escenas/hub_manager.tscn")


func _al_tocar_volver() -> void:
	get_tree().change_scene_to_file("res://escenas/elegir_modo.tscn")
