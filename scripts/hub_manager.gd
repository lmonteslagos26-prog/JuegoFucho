extends Control
## El "hub" del mánager: la pantalla central de tu carrera.
## En Inicio, arriba ves tu club y tu dinero (en las demás secciones no, para
## dejar más espacio); abajo una barra para moverte entre secciones.
## Secciones: "Inicio", "Plantilla" (tácticas), "Entrenar" (instalaciones y
## lista de jugadores), "Fichajes" y "Tabla".

const TEXTOS_SECCIONES := {}
const PantallaFichajes = preload("res://scripts/pantalla_fichajes.gd")
var fichajes = PantallaFichajes.new(self)
const PantallaTacticas = preload("res://scripts/pantalla_tacticas.gd")
const FichaTactica = preload("res://scripts/ficha_tactica.gd")
var tacticas_ui = PantallaTacticas.new(self)
const PantallaEntrenamiento = preload("res://scripts/pantalla_entrenamiento.gd")
var entrenamiento = PantallaEntrenamiento.new(self)
const Bandera = preload("res://scripts/bandera.gd")
const Paises = preload("res://datos/paises.gd")
const Cal = preload("res://datos/calendario.gd")
const IconoTrofeo = preload("res://scripts/icono_trofeo.gd")
const Escudo = preload("res://scripts/escudo.gd")
const EstanteTrofeos = preload("res://scripts/estante_trofeos.gd")
const PantallaPartido = preload("res://scripts/partido.gd")
const PantallaNotas = preload("res://scripts/notas_partido.gd")
const PantallaCarrera = preload("res://scripts/pantalla_carrera.gd")
const IconoManager = preload("res://scripts/icono_manager.gd")

@onready var pagina_inicio: Control = %PaginaInicio
@onready var pagina_otra: Control = %PaginaOtra

const DORADO := Color(0.961, 0.773, 0.259)
const NOMBRES_POSICION := {"POR": "Portero", "DEF": "Defensa", "MED": "Medio", "DEL": "Delantero"}
var _seccion_actual: String = "Inicio"
## Qué muestra la sección Tabla: "Tabla", "Goleadores", "Asistencias" o "Mejores"
var _vista_tabla: String = "Tabla"
## Ancho máximo de las listas en pantallas anchas (horizontal).
const ANCHO_LISTAS := 1180


func _ready() -> void:
	%BotonJugar.pressed.connect(_al_tocar_jugar)
	%BotonMenu.pressed.connect(_al_tocar_menu)
	for boton in %BotonesNav.get_children():
		boton.pressed.connect(_al_elegir_seccion.bind(String(boton.name)))
	%Resultado.visible = false
	_crear_boton_trofeos()
	_crear_tarjetas_carrera()
	_actualizar_datos()
	_al_elegir_seccion("Inicio")
	if Juego.carrera.despedido:
		PantallaCarrera.ofertas(self, _volver_al_hub)


func _actualizar_datos() -> void:
	%NombreClub.text = Juego.nombre_club
	var jornada_mostrar := mini(Juego.jornada, Juego.total_jornadas())
	%InfoCarrera.text = "%s  ·  Temporada %d  ·  Jornada %d/%d" % [
		Juego.nombre_division(), Juego.temporada, jornada_mostrar, Juego.total_jornadas()]
	%Dinero.text = Juego.dinero_con_formato()
	var prox: Array = [] if Juego.temporada_terminada() else Juego.temp.proximos_partidos(3)
	if Juego.temporada_terminada():
		%TuClub.text = "Temporada"
		%Rival.text = "terminada"
		%BotonJugar.text = "Ver resumen de la temporada"
	elif prox.is_empty():
		%TuClub.text = Juego.nombre_club
		%Rival.text = "Sin partidos"
		%BotonJugar.text = "Simular hasta el final"
	else:
		var p: Dictionary = prox[0]
		%TuClub.text = Juego.nombre_club if p.local else p.rival
		%Rival.text = p.rival if p.local else Juego.nombre_club
		%BotonJugar.text = "Jugar: %s\n%s" % [p.texto, Cal.texto(p.dia, false)]
	%Puntos.text = "Vas %dº con %d puntos." % [Juego.posicion_actual(), Juego.puntos]
	var copas: Dictionary = Juego.temp.estado_copas()
	for comp in copas:
		%Puntos.text += "\n%s: %s" % [Juego.temp.nombre_comp(comp), copas[comp]]
	if prox.size() > 1:
		%Puntos.text += "\nPróximos partidos:"
		for p in prox.slice(1, 4):
			var donde: String = "" if str(p.get("comp", "")) == Juego.liga_id else " (%s)" % p.texto.split(" · ")[0]
			%Puntos.text += "\n  %s · %s %s%s" % [Cal.texto(p.dia, false),
				"vs" if p.local else "en", p.rival, donde]
	if Juego.mercado.ventana_abierta():
		%Puntos.text += "\nEl mercado de fichajes está abierto."
		var n: int = Juego.mercado.ofertas_por_tus_jugadores().size()
		if n > 0:
			%Puntos.text += " Tienes %d oferta%s por tus jugadores (Fichajes » Ofertas)." % [n, "" if n == 1 else "s"]
	%Texto.text = Juego.texto_objetivo()
	_actualizar_carrera(prox[0] if not prox.is_empty() else {})
	if Juego.proximo_rival != "" and not Juego.temporada_terminada():
		var tt = Juego.tacticas
		tt.asegurar_tactica()
		var energia := 0.0
		var n := 0
		for j in tt.tu_once():
			if not j.is_empty():
				energia += tt.energia(j)
				n += 1
		%Puntos.text += "\nTáctica: %s · esfuerzo %s · %s · energía del 11: %d%%" % [
			tt.formacion(tt.tactica.formacion).nombre, tt.nombre_esfuerzo(tt.tactica.esfuerzo).to_lower(),
			tt.nombre_estilo(tt.tactica.estilo).to_lower(), roundi(energia / maxi(1, n))]


# ------------------------------------------------------ Vitrina de trofeos
## Botón con una copa al lado del nombre del club (solo se ve en Inicio).
func _crear_boton_trofeos() -> void:
	var fila: Node = %BotonMenu.get_parent()
	for datos in [[IconoTrofeo.new(), "Trofeos", _abrir_vitrina.bind("club")],
			[IconoManager.new(), "Tu carrera", func(): PantallaCarrera.estadisticas(self)]]:
		var boton := Button.new()
		boton.flat = true
		boton.custom_minimum_size = Vector2(68, 76)
		boton.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		boton.tooltip_text = datos[1]
		var icono: Control = datos[0]
		icono.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		icono.offset_left = 8
		icono.offset_top = 10
		icono.offset_right = -8
		icono.offset_bottom = -10
		icono.mouse_filter = Control.MOUSE_FILTER_IGNORE
		boton.add_child(icono)
		boton.pressed.connect(datos[2])
		fila.add_child(boton)
		fila.move_child(boton, %BotonMenu.get_index())


# --------------------------------------------- Directiva y titulares (Inicio)
var _etiqueta_partido: Label
var _caja_confianza: VBoxContainer
var _tarjeta_titulares: PanelContainer
var _lista_titulares: VBoxContainer
var _tarjeta_retos: PanelContainer
var _lista_retos: VBoxContainer


## En Inicio: una etiqueta en la tarjeta del partido (derbi, última
## jornada...), la confianza de la directiva y los últimos titulares.
func _crear_tarjetas_carrera() -> void:
	_etiqueta_partido = %BotonJugar.get_parent().get_node("Etiqueta")
	var col_obj: Node = %Texto.get_parent()
	col_obj.get_node("Etiqueta").text = "OBJETIVO DE LA DIRECTIVA"
	_caja_confianza = VBoxContainer.new()
	col_obj.add_child(_caja_confianza)
	col_obj.move_child(_caja_confianza, %Texto.get_index() + 1)
	_tarjeta_titulares = PanelContainer.new()
	_tarjeta_titulares.theme_type_variation = &"Tarjeta"
	%ColDerecha.add_child(_tarjeta_titulares)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	_tarjeta_titulares.add_child(col)
	var arriba := HBoxContainer.new()
	col.add_child(arriba)
	var titulo := Label.new()
	titulo.text = "TITULARES"
	titulo.theme_type_variation = &"TextoEtiqueta"
	titulo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	arriba.add_child(titulo)
	var todos := Button.new()
	todos.text = "Ver todos"
	todos.flat = true
	todos.custom_minimum_size = Vector2(0, 36)
	todos.add_theme_font_size_override("font_size", 20)
	todos.add_theme_color_override("font_color", DORADO)
	todos.pressed.connect(func(): PantallaCarrera.noticias(self))
	arriba.add_child(todos)
	_lista_titulares = VBoxContainer.new()
	_lista_titulares.add_theme_constant_override("separation", 10)
	col.add_child(_lista_titulares)
	# Retos de la temporada (debajo de los titulares).
	_tarjeta_retos = PanelContainer.new()
	_tarjeta_retos.theme_type_variation = &"Tarjeta"
	%ColDerecha.add_child(_tarjeta_retos)
	%ColDerecha.move_child(_tarjeta_retos, 1)
	var col_r := VBoxContainer.new()
	col_r.add_theme_constant_override("separation", 12)
	_tarjeta_retos.add_child(col_r)
	var titulo_r := Label.new()
	titulo_r.text = "RETOS DE LA TEMPORADA"
	titulo_r.theme_type_variation = &"TextoEtiqueta"
	col_r.add_child(titulo_r)
	_lista_retos = VBoxContainer.new()
	_lista_retos.add_theme_constant_override("separation", 14)
	col_r.add_child(_lista_retos)


func _actualizar_carrera(prox: Dictionary) -> void:
	var c = Juego.carrera
	var tag: String = c.etiqueta_partido(prox) if not Juego.temporada_terminada() else ""
	_etiqueta_partido.text = "PRÓXIMO PARTIDO" + ("  ·  " + tag if tag != "" else "")
	if tag != "":
		_etiqueta_partido.add_theme_color_override("font_color", DORADO)
	else:
		_etiqueta_partido.remove_theme_color_override("font_color")
	for h in _caja_confianza.get_children():
		h.queue_free()
	if not c.eres_dueno():
		_caja_confianza.add_child(PantallaCarrera.barra("Confianza de la directiva", c.confianza,
			PantallaCarrera.color_confianza(c.confianza)))
	for h in _lista_titulares.get_children():
		h.queue_free()
	var ultimas: Array = c.noticias.slice(maxi(0, c.noticias.size() - 1))
	_tarjeta_titulares.visible = not ultimas.is_empty()
	for n in ultimas:
		_lista_titulares.add_child(PantallaCarrera.titular(n, 24))
	for h in _lista_retos.get_children():
		h.queue_free()
	var retos: Array = Juego.retos.resumen()
	_tarjeta_retos.visible = not retos.is_empty() and not Juego.temporada_terminada()
	for x in retos:
		_lista_retos.add_child(PantallaCarrera.fila_reto(x))


func _volver_al_hub() -> void:
	get_tree().change_scene_to_file("res://escenas/hub_manager.tscn")


## Pantalla completa de la vitrina: arriba se elige "Del club" o "Como
## mánager"; abajo, un mueble con un estante por competición ganada y una
## copa dibujada por cada título.
func _abrir_vitrina(tipo: String = "club") -> void:
	var pantalla := ColorRect.new()
	pantalla.name = "Vitrina"
	pantalla.color = Color(0.059, 0.106, 0.176)
	pantalla.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(pantalla)
	var margen := MarginContainer.new()
	margen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for lado in ["margin_left", "margin_right"]:
		margen.add_theme_constant_override(lado, 40)
	margen.add_theme_constant_override("margin_top", 20)
	margen.add_theme_constant_override("margin_bottom", 24)
	pantalla.add_child(margen)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 16)
	margen.add_child(col)

	var arriba := HBoxContainer.new()
	arriba.add_theme_constant_override("separation", 16)
	col.add_child(arriba)
	var volver := Button.new()
	volver.text = "◀ Volver"
	volver.custom_minimum_size = Vector2(150, 64)
	volver.pressed.connect(pantalla.queue_free)
	arriba.add_child(volver)
	var titulo := _etiqueta("Vitrina de trofeos", 34, DORADO)
	titulo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titulo.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	arriba.add_child(titulo)

	var es_club := tipo == "club"
	var opciones := HBoxContainer.new()
	opciones.add_theme_constant_override("separation", 10)
	col.add_child(opciones)
	for op in [["club", "Trofeos del club"], ["manager", "Trofeos como mánager"]]:
		var b := Button.new()
		b.text = op[1]
		b.toggle_mode = true
		b.button_pressed = op[0] == tipo
		b.custom_minimum_size = Vector2(0, 68)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 24)
		if op[0] == tipo:
			b.add_theme_color_override("font_color", DORADO)
			b.add_theme_color_override("font_pressed_color", DORADO)
		else:
			b.pressed.connect(func() -> void:
				pantalla.queue_free()
				_abrir_vitrina(op[0]))
		opciones.add_child(b)

	var lista: Array = (Juego.trofeos_club(Juego.nombre_club) if es_club else Juego.trofeos_manager()).filter(
		func(t): return int(t[1]) > 0)
	var total := 0
	for t in lista:
		total += int(t[1])
	var dueno := _etiqueta("%s  ·  %d título%s" % [Juego.nombre_club if es_club else "Tú como mánager",
		total, "" if total == 1 else "s"], 24, Color.WHITE)
	dueno.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dueno.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	col.add_child(dueno)

	# El mueble: marco de madera y fondo de vidrio.
	var mueble := PanelContainer.new()
	mueble.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = Color(0.13, 0.19, 0.27)
	estilo.border_color = Color(0.45, 0.27, 0.13)
	estilo.set_border_width_all(14)
	estilo.set_corner_radius_all(14)
	estilo.content_margin_left = 22
	estilo.content_margin_right = 22
	estilo.content_margin_top = 16
	estilo.content_margin_bottom = 16
	mueble.add_theme_stylebox_override("panel", estilo)
	col.add_child(mueble)
	var estantes := VBoxContainer.new()
	estantes.add_theme_constant_override("separation", 10)
	mueble.add_child(estantes)
	if lista.is_empty():
		var vacia := _etiqueta("La vitrina está vacía.\n¡Gana tu primer título para estrenarla!" if not es_club
			else "Este club todavía no ganó títulos.\n¡Puedes ser el primero en dárselos!", 26, Color(0.75, 0.78, 0.82))
		vacia.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vacia.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		vacia.size_flags_vertical = Control.SIZE_EXPAND_FILL
		vacia.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		estantes.add_child(vacia)
		return
	# Siempre al menos 5 estantes: los que sobran quedan vacíos, como un mueble real.
	for i in range(lista.size(), 5):
		lista.append(["", 0, "", []])
	for t in lista:
		var nombre := _etiqueta("%s  ×%d" % [t[0], t[1]] if int(t[1]) > 0 else " ", 22, DORADO)
		estantes.add_child(nombre)
		var estante := EstanteTrofeos.new()
		estante.comp = str(t[2])
		estante.cantidad = int(t[1])
		estante.etiquetas = t[3]
		estante.custom_minimum_size = Vector2(0, 70)
		estante.size_flags_vertical = Control.SIZE_EXPAND_FILL
		estantes.add_child(estante)


## Márgenes del contenido. En horizontal, las listas (Tabla, Fichajes,
## Entrenar) no se estiran de lado a lado: quedan centradas con un ancho
## cómodo de leer.
func _ajustar_margenes() -> void:
	var contenido: MarginContainer = $Columna/Contenido
	var justo := _seccion_actual == "Plantilla"
	var lado := 10 if justo else 28
	if _seccion_actual != "Inicio" and not justo:
		lado = maxi(lado, int((size.x - ANCHO_LISTAS) / 2.0))
	contenido.add_theme_constant_override("margin_top", 10 if justo else 20)
	contenido.add_theme_constant_override("margin_bottom", 10 if justo else 16)
	contenido.add_theme_constant_override("margin_left", lado)
	contenido.add_theme_constant_override("margin_right", lado)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and is_node_ready():
		_ajustar_margenes()


func _al_elegir_seccion(nombre: String) -> void:
	_seccion_actual = nombre
	pagina_inicio.visible = nombre == "Inicio"
	pagina_otra.visible = nombre != "Inicio" and nombre != "Plantilla"
	%PaginaPlantilla.visible = nombre == "Plantilla"
	%BarraSuperior.visible = nombre == "Inicio"
	_ajustar_margenes()
	for hijo in %PaginaPlantilla.get_children():
		hijo.queue_free()
	if nombre == "Inicio":
		return
	if nombre == "Plantilla":
		_mostrar_plantilla()
		return
	%TituloSeccion.text = nombre
	for hijo in %ListaSeccion.get_children():
		hijo.queue_free()
	match nombre:
		"Tabla":
			_mostrar_tabla()
		"Fichajes":
			fichajes.mostrar(%ListaSeccion, %TextoSeccion)
		"Entrenar":
			entrenamiento.mostrar(%ListaSeccion, %TextoSeccion)
		_:
			%TextoSeccion.text = TEXTOS_SECCIONES.get(nombre, "") + "\n\nPróximamente."


## Vuelve a dibujar la sección abierta (después de fichar, vender...).
func refrescar_seccion() -> void:
	%Dinero.text = Juego.dinero_con_formato()
	_al_elegir_seccion(_seccion_actual)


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
	if Juego.plantilla_de(Juego.nombre_club).is_empty():
		pagina_otra.visible = true
		%TituloSeccion.text = "Plantilla"
		%TextoSeccion.text = "Tu club todavía no tiene jugadores. Pronto podrás ficharlos."
		return
	tacticas_ui.mostrar(%PaginaPlantilla)


## Carta del jugador, estilo cromo: media, puesto, atributos y su temporada.
## "acciones" (opcional) agrega botones: se llama con (columna, cerrar).
func _mostrar_carta(j: Dictionary, acciones: Callable = Callable()) -> void:
	var fondo := ColorRect.new()
	fondo.color = Color(0, 0, 0, 0.75)
	fondo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(fondo)
	var centro := CenterContainer.new()
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fondo.add_child(centro)

	var carta := PanelContainer.new()
	carta.custom_minimum_size = Vector2(1000, 0)
	var estilo := StyleBoxFlat.new()
	var color_carta := Color("#C9A227") if j.media >= 80 else (Color("#A8B0B8") if j.media >= 70 else Color("#A0673A"))
	estilo.bg_color = color_carta.darkened(0.55)
	estilo.border_color = color_carta
	estilo.set_border_width_all(6)
	estilo.set_corner_radius_all(28)
	estilo.content_margin_left = 34
	estilo.content_margin_right = 34
	estilo.content_margin_top = 30
	estilo.content_margin_bottom = 30
	carta.add_theme_stylebox_override("panel", estilo)
	centro.add_child(carta)

	# En horizontal la carta va en dos columnas: a la izquierda el cromo
	# (media, nombre y atributos); a la derecha sus datos y los botones.
	var dos := HBoxContainer.new()
	dos.add_theme_constant_override("separation", 40)
	carta.add_child(dos)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	col.custom_minimum_size = Vector2(470, 0)
	dos.add_child(col)

	var arriba := HBoxContainer.new()
	arriba.add_theme_constant_override("separation", 20)
	col.add_child(arriba)
	var bloque := VBoxContainer.new()
	arriba.add_child(bloque)
	bloque.add_child(_etiqueta(str(j.media), 84, color_carta.lightened(0.3)))
	bloque.add_child(_etiqueta(j.puesto, 34, Color.WHITE))
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	arriba.add_child(info)
	var nombre := _etiqueta(j.nombre, 36, Color.WHITE)
	nombre.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_child(nombre)
	var club_texto: String = j.club if j.club != "" else "Sin club (libre)"
	if str(j.get("cedido_de", "")) != "":
		club_texto += " (cedido por %s)" % j.cedido_de
	var etiqueta_club := _etiqueta(club_texto, 24, DORADO)
	etiqueta_club.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_child(etiqueta_club)
	info.add_child(_etiqueta("%d años  ·  Potencial %s" % [j.edad, Juego.texto_potencial(j)], 24, Color.WHITE))
	var pais := HBoxContainer.new()
	pais.add_theme_constant_override("separation", 10)
	var bandera := Bandera.new()
	bandera.codigo = Juego.nacionalidad(j)
	bandera.custom_minimum_size = Vector2(42, 28)
	bandera.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pais.add_child(bandera)
	pais.add_child(_etiqueta(Paises.nombre(Juego.nacionalidad(j)), 24, Color.WHITE))
	info.add_child(pais)

	var separador := ColorRect.new()
	separador.color = color_carta
	separador.custom_minimum_size = Vector2(0, 3)
	col.add_child(separador)

	var nombres: Array = Juego.NOMBRES_ATRIBUTOS_POR if j.pos == "POR" else Juego.NOMBRES_ATRIBUTOS
	var rejilla := GridContainer.new()
	rejilla.columns = 2
	rejilla.add_theme_constant_override("h_separation", 60)
	rejilla.add_theme_constant_override("v_separation", 8)
	col.add_child(rejilla)
	# Orden de carta: columna izquierda 0,1,2 y derecha 3,4,5
	for i in [0, 3, 1, 4, 2, 5]:
		if i >= j.atributos.size():
			continue
		var valor: int = j.atributos[i]
		var fila := HBoxContainer.new()
		fila.add_theme_constant_override("separation", 14)
		var color_valor := Color("#2ECC71") if valor >= 80 else (Color("#F1C40F") if valor >= 65 else Color("#E67E22"))
		fila.add_child(_etiqueta(str(valor), 40, color_valor))
		fila.add_child(_etiqueta(nombres[i], 32, Color.WHITE))
		rejilla.add_child(fila)

	col = VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	dos.add_child(col)
	var m = Juego.mercado
	var mercado_texto := "Valor: %s" % Juego.dinero_corto(m.valor(j))
	if j.club != "":
		mercado_texto += "  ·  Sueldo: %s/sem  ·  Contrato hasta %d" % [Juego.dinero_corto(int(j.salario)), m.anio_fin_contrato(j)]
	var linea_mercado := _etiqueta(mercado_texto, 22, DORADO)
	linea_mercado.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(linea_mercado)

	var e := Juego.estadistica_jugador(j, j.club)
	var temporada := "Liga esta temporada: %d partidos" % e.pj
	if e.ent > 0:
		temporada += " (+%d entrando desde el banco)" % e.ent
	temporada += ", %d goles, %d asistencias" % [e.goles, e.asistencias]
	if e.pj > 0:
		temporada += ", nota %.1f" % e.nota
	var ec := Juego.estadistica_copas(j)
	if ec.pj + ec.ent > 0:
		temporada += "\nCopas y Champions: %d partidos, %d goles, %d asistencias" % [ec.pj + ec.ent, ec.goles, ec.asistencias]
	var linea := _etiqueta(temporada, 22, Color(0.85, 0.85, 0.85))
	linea.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(linea)
	if j.club == Juego.nombre_club:
		var tt = Juego.tacticas
		var estado := "Energía: %d%%" % roundi(tt.energia(j))
		var color_estado: Color = FichaTactica.color_energia(tt.energia(j))
		if tt.lesionado(j):
			estado = "Lesionado: se pierde %d partido%s" % [tt.lesion(j), "" if tt.lesion(j) == 1 else "s"]
			color_estado = Color(0.91, 0.3, 0.24)
		col.add_child(_etiqueta(estado, 24, color_estado))
	var aviso := _etiqueta(_texto_atributos(j), 18,
		Color(0.7, 0.7, 0.7))
	aviso.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(aviso)

	if acciones.is_valid():
		acciones.call(col, fondo.queue_free)

	var cerrar := Button.new()
	cerrar.text = "Cerrar"
	cerrar.custom_minimum_size = Vector2(0, 80)
	cerrar.pressed.connect(fondo.queue_free)
	col.add_child(cerrar)


func _etiqueta(texto: String, tam: int, color: Color) -> Label:
	var l := Label.new()
	l.text = texto
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", color)
	return l


## Competiciones que se pueden mirar en la sección Tabla.
const COPAS_TABLA := [["fa_cup", "Copa FA"], ["copa_liga", "Copa Liga"], ["champions", "Champions"]]
const VERDE := Color(0.45, 0.85, 0.5)
const AMARILLO := Color(0.95, 0.85, 0.4)
const ROJO := Color(0.95, 0.45, 0.4)
const AZUL := Color(0.45, 0.7, 1.0)
## Competición que se mira en Tabla ("" = tu liga).
var _comp_tabla: String = ""


func _botonera(opciones: Array, elegida: String, al_tocar: Callable) -> HFlowContainer:
	var botones := HFlowContainer.new()
	botones.add_theme_constant_override("h_separation", 8)
	botones.add_theme_constant_override("v_separation", 8)
	for op in opciones:
		var b := Button.new()
		b.text = op[1]
		b.toggle_mode = true
		b.button_pressed = op[0] == elegida
		b.custom_minimum_size = Vector2(0, 56)
		b.add_theme_font_size_override("font_size", 20)
		b.pressed.connect(al_tocar.bind(op[0]))
		botones.add_child(b)
	return botones


func _mostrar_tabla() -> void:
	var comp := _comp_tabla if _comp_tabla != "" else Juego.liga_id
	var es_copa: bool = comp in ["fa_cup", "copa_liga", "champions"]
	if not Juego.temp.ligas.has(comp) and not es_copa:
		comp = Juego.liga_id
	%ListaSeccion.add_child(_selector_comp(comp))
	var vistas := [["Tabla", "Tabla"], ["Goleadores", "Goleadores"], ["Asistencias", "Asistencias"], ["Mejores", "Mejores"]]
	if comp == "champions":
		vistas = [["Tabla", "Fase de liga"], ["Rondas", "Eliminatorias"], ["Goleadores", "Goleadores"], ["Asistencias", "Asistencias"]]
	elif es_copa:
		vistas = [["Rondas", "Rondas"], ["Goleadores", "Goleadores"], ["Asistencias", "Asistencias"]]
	if not vistas.any(func(v): return v[0] == _vista_tabla):
		_vista_tabla = vistas[0][0]
	%ListaSeccion.add_child(_botonera(vistas, _vista_tabla, _cambiar_vista_tabla))
	if es_copa:
		var estado: String = Juego.temp.estado_copas().get(comp, "Tu club no juega esta copa.")
		%TextoSeccion.text = "%s  ·  %s" % [Juego.temp.nombre_comp(comp), estado]
	else:
		var l: Dictionary = Juego.temp.ligas[comp]
		var total: int = l.calendario.size()
		%TextoSeccion.text = "%s  ·  Jornada %d de %d" % [Juego.temp.nombre_comp(comp),
			clampi(int(l.jornada) - 1, 0, total), total]
	match _vista_tabla:
		"Goleadores":
			_mostrar_ranking("goles", "GOLES", comp)
		"Asistencias":
			_mostrar_ranking("asistencias", "ASIST", comp)
		"Mejores":
			_mostrar_mejores(comp)
		"Rondas":
			_mostrar_rondas(comp)
		_:
			if comp == "champions":
				_mostrar_tabla_champions()
			else:
				_mostrar_posiciones(comp)


## Competiciones de la Tabla en orden: las divisiones (D1, D2, D3...) y
## después las copas. Cada una es [id, texto corto].
func _competiciones_tabla() -> Array:
	var lista := []
	var n := 1
	for id in Juego.temp.ligas_jugadas():
		if Juego.temp.ligas.has(id):
			lista.append([id, "D%d" % n])
			n += 1
	for c in COPAS_TABLA:
		lista.append(c)
	return lista


## Selector pequeño "◀ D1 ▶": las flechas pasan a la división de arriba o
## de abajo (y después a las copas).
func _selector_comp(comp: String) -> HBoxContainer:
	var lista := _competiciones_tabla()
	var i := maxi(0, lista.map(func(o): return o[0]).find(comp))
	var fila := HBoxContainer.new()
	fila.alignment = BoxContainer.ALIGNMENT_CENTER
	fila.add_theme_constant_override("separation", 8)
	var caja := StyleBoxFlat.new()
	caja.bg_color = Color(1, 1, 1, 0.06)
	caja.border_color = Color(DORADO, 0.6)
	caja.set_border_width_all(2)
	caja.set_corner_radius_all(10)
	caja.set_content_margin_all(4)
	for paso in [-1, 1]:
		var flecha := Button.new()
		# Triángulo dibujado (la letra del juego no trae el símbolo ◀ ▶).
		flecha.flat = true
		flecha.draw.connect(func():
			var c := flecha.size / 2.0
			var d: float = 10.0 * paso
			flecha.draw_colored_polygon(PackedVector2Array([c + Vector2(d, 0), c + Vector2(-d, -12), c + Vector2(-d, 12)]), DORADO))
		flecha.custom_minimum_size = Vector2(52, 44)
		flecha.add_theme_font_size_override("font_size", 22)
		flecha.add_theme_color_override("font_color", DORADO)
		flecha.pressed.connect(func():
			_cambiar_comp_tabla(lista[(i + paso + lista.size()) % lista.size()][0]))
		fila.add_child(flecha)
		if paso < 0:
			var actual := Label.new()
			actual.text = lista[i][1]
			actual.custom_minimum_size = Vector2(120, 40)
			actual.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			actual.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			actual.add_theme_font_size_override("font_size", 22)
			actual.add_theme_color_override("font_color", DORADO)
			actual.add_theme_stylebox_override("normal", caja)
			fila.add_child(actual)
	return fila


func _cambiar_comp_tabla(comp: String) -> void:
	_comp_tabla = comp
	_al_elegir_seccion("Tabla")


func _cambiar_vista_tabla(vista: String) -> void:
	_vista_tabla = vista
	_al_elegir_seccion("Tabla")


## Color de la zona de la tabla (Champions, ascenso, play-off, descenso).
func _color_zona(comp: String, pos: int, total: int) -> Color:
	match comp:
		"premier":
			if pos <= Juego.temp.cupos_premier():
				return AZUL
			if pos > total - 3:
				return ROJO
		"championship":
			if pos <= 2:
				return VERDE
			if pos <= 6:
				return AMARILLO
			if pos > total - 3:
				return ROJO
		"league_one":
			if pos <= 2:
				return VERDE
			if pos <= 6:
				return AMARILLO
			if pos > total - 4:
				return ROJO
		"champions":
			if pos <= 8:
				return VERDE
			if pos <= 24:
				return AMARILLO
			return ROJO
	return Color(0, 0, 0, 0)


func _fila_tabla(pos: int, f: Dictionary, comp: String, total: int) -> HBoxContainer:
	var anchos := [44, 0, 44, 44, 44, 44, 60, 60]
	var dg: int = f.gf - f.gc
	var fila := _fila([pos, f.nombre, f.pj, f.g, f.e, f.p, ("+%d" % dg) if dg > 0 else str(dg), f.pts],
		anchos, f.nombre == Juego.nombre_club, 20)
	var color := _color_zona(comp, pos, total)
	if color.a > 0:
		fila.get_child(0).add_theme_color_override("font_color", color)
	return fila


func _mostrar_posiciones(comp: String) -> void:
	var anchos := [44, 0, 44, 44, 44, 44, 60, 60]
	%ListaSeccion.add_child(_fila(["#", "CLUB", "PJ", "G", "E", "P", "DG", "PTS"], anchos, true, 20))
	var filas: Array = Juego.tabla_ordenada(comp)
	for i in filas.size():
		%ListaSeccion.add_child(_fila_tabla(i + 1, filas[i], comp, filas.size()))
	var nota := ""
	match comp:
		"premier":
			nota = "Azul: Champions (los %d primeros). Rojo: descienden." % Juego.temp.cupos_premier()
		"championship":
			nota = "Verde: ascenso directo. Amarillo: play-off de ascenso (3º-6º). Rojo: descienden."
		"league_one":
			nota = "Verde: ascenso directo. Amarillo: play-off de ascenso (3º-6º). Rojo: descienden (4)."
	var po: Dictionary = Juego.temp.ligas[comp].get("playoff", {})
	if not po.is_empty() and po.get("ganador", "") != "":
		nota += "\nPlay-off: ganó %s." % po.ganador
	elif not po.is_empty() and not po.get("llaves", []).is_empty():
		nota += "\nPlay-off: " + ", ".join(po.llaves.map(func(ll): return "%s vs %s" % [ll[0], ll[1]]))
	if nota != "":
		%ListaSeccion.add_child(_etiqueta(nota, 18, Color(0.8, 0.8, 0.8)))


func _mostrar_tabla_champions() -> void:
	var filas: Array = Juego.temp.tabla_champions()
	if filas.is_empty():
		%ListaSeccion.add_child(_fila(["Esta temporada no hay Champions."], [0]))
		return
	var anchos := [44, 0, 44, 44, 44, 44, 60, 60]
	%ListaSeccion.add_child(_fila(["#", "CLUB", "PJ", "G", "E", "P", "DG", "PTS"], anchos, true, 20))
	for i in filas.size():
		%ListaSeccion.add_child(_fila_tabla(i + 1, filas[i], "champions", filas.size()))
	%ListaSeccion.add_child(_etiqueta(
		"Verde: a octavos. Amarillo: repechaje (9º-24º). Rojo: eliminados.", 18, Color(0.8, 0.8, 0.8)))


## Rondas jugadas de una copa y los cruces de la próxima.
func _mostrar_rondas(comp: String) -> void:
	var c: Dictionary = Juego.temp.copas.get(comp, {})
	if c.is_empty():
		%ListaSeccion.add_child(_fila(["Todavía no empieza."], [0]))
		return
	if c.campeon != "":
		%ListaSeccion.add_child(_etiqueta("Campeón: %s" % c.campeon, 26, DORADO))
	var datos: Dictionary = Juego.temp._datos_copa(comp)
	if not c.llaves.is_empty() and int(c.ronda) < datos.rondas.size():
		var ronda: Dictionary = datos.rondas[c.ronda]
		%ListaSeccion.add_child(_etiqueta("%s · %s" % [ronda.nombre, Cal.texto(_dia_de_ronda(ronda))], 22, DORADO))
		_listar_cruces(c.llaves.map(func(ll): return [ll[0], ll[1], "vs"]))
	if c.llaves.is_empty() and c.historial.is_empty() and c.campeon == "":
		var primera: Dictionary = datos.rondas[0]
		%ListaSeccion.add_child(_etiqueta("%s: %s." % [primera.nombre, Cal.texto(_dia_de_ronda(primera))], 22, DORADO))
		%ListaSeccion.add_child(_etiqueta("Todavía no hay cruces: se sortean cuando termina la ronda anterior%s." % [
			" (la fase de liga)" if comp == "champions" else ""], 20, Color(0.8, 0.8, 0.8)))
	var historial: Array = c.historial.duplicate()
	historial.reverse()
	for h in historial:
		%ListaSeccion.add_child(_etiqueta(h.ronda, 22, DORADO))
		var cruces := []
		for p in h.partidos:
			var marcador := "%d-%d" % [p[2], p[3]]
			cruces.append([p[0], p[1], marcador, p[4]])
		_listar_cruces(cruces)


func _dia_de_ronda(ronda: Dictionary) -> int:
	return Cal.dia(ronda.fecha) + Cal.corrimiento(Juego.temporada)


## Muestra los cruces. Para mostrar todos los de las primeras rondas (hasta
## 80 partidos) se marcan primero los de tu club.
func _listar_cruces(cruces: Array) -> void:
	var anchos := [0, 80, 0]
	var yo := Juego.nombre_club
	cruces.sort_custom(func(a, b): return (yo in [a[0], a[1]]) and not (yo in [b[0], b[1]]))
	var maximo := 16
	for i in mini(cruces.size(), maximo):
		var x: Array = cruces[i]
		var fila := _fila([x[0], x[2], x[1]], anchos, yo in [x[0], x[1]], 19)
		fila.get_child(2).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		if x.size() > 3:
			# El que pasa de ronda, en verde.
			fila.get_child(0 if x[3] == x[0] else 2).add_theme_color_override("font_color", VERDE)
		%ListaSeccion.add_child(fila)
	if cruces.size() > maximo:
		%ListaSeccion.add_child(_etiqueta("… y %d partidos más." % (cruces.size() - maximo), 18, Color(0.7, 0.7, 0.7)))


func _mostrar_ranking(campo: String, titulo: String, comp: String) -> void:
	var lista := Juego.ranking(campo, "", 20, comp)
	if lista.is_empty():
		%ListaSeccion.add_child(_fila(["Todavía no hay datos."], [0]))
		return
	var anchos := [44, 0, 90, 80]
	%ListaSeccion.add_child(_fila(["#", "JUGADOR", "CLUB", titulo], anchos, true, 20))
	var i := 1
	for f in lista:
		var club_corto := _corto(f.club)
		%ListaSeccion.add_child(_fila([i, f.nombre, club_corto, f[campo]], anchos,
			f.club == Juego.nombre_club, 22))
		i += 1


func _corto(club: String) -> String:
	return str(Juego.buscar_club(club).get("corto", club.left(3).to_upper()))


func _mostrar_mejores(comp: String) -> void:
	var lista := Juego.mejores_jugadores(20, "", comp)
	if lista.is_empty():
		%ListaSeccion.add_child(_fila(["Todavía no hay datos: juega una jornada."], [0]))
		return
	var anchos := [44, 0, 70, 90, 80]
	%ListaSeccion.add_child(_fila(["#", "JUGADOR", "POS", "CLUB", "NOTA"], anchos, true, 20))
	var i := 1
	for f in lista:
		%ListaSeccion.add_child(_fila([i, f.nombre, f.pos, _corto(f.club), "%.2f" % f.nota], anchos,
			f.club == Juego.nombre_club, 22))
		i += 1


## Jugar: abre la pantalla de partido (jugadas clave). Sin partidos que
## jugar, simula como antes.
func _al_tocar_jugar() -> void:
	if Juego.temporada_terminada():
		get_tree().change_scene_to_file("res://escenas/resumen_temporada.tscn")
		return
	var d := Juego.preparar_partido()
	if d.is_empty():
		_jugar_y_mostrar()
		return
	var pantalla := PantallaPartido.new()
	add_child(pantalla)
	pantalla.iniciar(d)
	pantalla.terminado.connect(func(jugado: Dictionary):
		Juego.partido_jugado = jugado
		pantalla.queue_free()
		_jugar_y_mostrar())


## Juega tu próximo partido (con el marcador de la pantalla de partido, si
## lo jugaste) y muestra el resultado.
func _jugar_y_mostrar() -> void:
	var r := Juego.jugar_partido_rapido()
	if r.descanso:
		%Resultado.text = "No te quedaban partidos: se jugó el resto de la temporada."
	else:
		var titulo := "Empate"
		if r.goles_tuyos > r.goles_rival:
			titulo = "¡Victoria!"
		elif r.goles_tuyos < r.goles_rival:
			titulo = "Derrota"
		var marcador := "%s %d - %d %s" % [Juego.nombre_club, r.goles_tuyos, r.goles_rival, r.rival]
		if not r.local:
			marcador = "%s %d - %d %s" % [r.rival, r.goles_rival, r.goles_tuyos, Juego.nombre_club]
		var texto := "%s  %s" % [titulo, marcador]
		if r.get("competicion", "") != "":
			texto = "%s · %s\n%s" % [r.competicion, Cal.texto(int(r.dia), false), texto]
		if r.get("extra", "") != "":
			texto += "  (%s)" % r.extra
		if not r.goleadores.is_empty():
			texto += "\nGoles: " + ", ".join(r.goleadores)
		%Resultado.text = texto
	for aviso in r.get("avisos", []):
		%Resultado.text += "\n" + aviso
	if r.fin_temporada:
		%Resultado.text += "\n¡Se terminó la temporada!"
	%Resultado.visible = true
	_actualizar_datos()
	# Despedido: la pantalla de ofertas queda debajo de las notas del partido.
	if Juego.carrera.despedido:
		PantallaCarrera.ofertas(self, _volver_al_hub)
	# Sorteos de copa: una ventana cada uno (quedan debajo de las notas).
	var sorteos: Array = r.get("sorteos", [])
	for i in range(sorteos.size() - 1, -1, -1):
		_ventana_sorteo(sorteos[i])
	# Las notas de los jugadores de los dos equipos.
	if not r.descanso and not r.get("notas_local", []).is_empty():
		var notas := PantallaNotas.new()
		add_child(notas)
		notas.mostrar(r)


func _al_tocar_menu() -> void:
	get_tree().change_scene_to_file("res://escenas/menu_principal.tscn")


## Explicación corta de qué hacen los atributos de este jugador en el partido.
func _texto_atributos(j: Dictionary) -> String:
	match j.pos:
		"POR":
			return "En el partido: REF, EST y COL frenan los tiros rivales; MAN evita rebotes."
		"DEF":
			return "En el partido: DEF y FIS frenan al rival; RIT y PAS ayudan a atacar por las bandas."
		"MED":
			return "En el partido: PAS y REG crean ocasiones (y asistencias); DEF y FIS recuperan balones; TIR da goles."
		_:
			return "En el partido: TIR decide cuántos goles marca; REG y RIT crean ocasiones; FIS gana duelos."


## Ventana del sorteo de una copa: "Te tocó X en la Y" con el escudo del
## rival, la ronda, dónde y cuándo se juega. En la Champions, tus 8 rivales.
func _ventana_sorteo(d: Dictionary) -> void:
	var fondo := ColorRect.new()
	fondo.color = Color(0, 0, 0, 0.72)
	fondo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fondo.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(fondo)
	var centro := CenterContainer.new()
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fondo.add_child(centro)
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"Tarjeta"
	panel.custom_minimum_size = Vector2(minf(560.0, get_viewport_rect().size.x - 48.0), 0)
	centro.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(col)
	var titulo := _etiqueta("SORTEO  ·  %s" % str(d.comp).to_upper(), 22, DORADO)
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	titulo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(titulo)
	if d.has("rivales"):
		var t := _etiqueta("¡Juegas la Liga de Campeones!\nTus rivales en la fase de liga:", 26, Color.WHITE)
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(t)
		var rejilla := GridContainer.new()
		rejilla.columns = 2
		rejilla.add_theme_constant_override("h_separation", 20)
		col.add_child(rejilla)
		for rival in d.rivales:
			var l := _etiqueta(str(rival), 22, Color(0.85, 0.88, 0.92))
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			rejilla.add_child(l)
	else:
		var escudo := Escudo.new()
		escudo.configurar(Juego.datos_club(str(d.rival)))
		if Juego.datos_club(str(d.rival)).is_empty():
			escudo.siglas = str(d.rival).left(3).to_upper()
		escudo.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		col.add_child(escudo)
		var t := _etiqueta("Te tocó %s" % d.rival, 32, Color.WHITE)
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(t)
		var sub := _etiqueta("en la %s (%s)\n%s · %s" % [d.comp, d.ronda, str(d.donde).left(1).to_upper() + str(d.donde).substr(1), d.fecha], 22, Color(0.8, 0.83, 0.88))
		sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(sub)
	var ok := Button.new()
	ok.text = "Continuar"
	ok.theme_type_variation = &"BotonPrincipal"
	ok.custom_minimum_size = Vector2(0, 76)
	ok.pressed.connect(fondo.queue_free)
	col.add_child(ok)
