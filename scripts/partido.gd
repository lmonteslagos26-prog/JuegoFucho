extends Control
## PANTALLA DE PARTIDO: el reloj corre y, en cada ocasión de tu equipo, la
## cancha se abre para que juegues la jugada (scripts/jugada_clave.gd).
## Cuántas ocasiones tienes sale de los goles esperados del partido (tu
## plantilla, energía, formación, esfuerzo y estilo contra los del rival).
## Las ocasiones del rival también se juegan: defiendes tú, eligiendo el
## momento de la entrada (scripts/defensa_clave.gd). En tus jugadas la
## defensa rival tiene IA (ver jugada_clave.gd).
## Al final avisa con "terminado": {} si simulaste todo sin jugar, o el
## partido jugado para Juego.partido_jugado.

signal terminado(datos: Dictionary)

const Estilo = preload("res://scripts/estilo.gd")
const JA = preload("res://datos/jugadas.gd")
const JugadaClave = preload("res://scripts/jugada_clave.gd")
const DefensaClave = preload("res://scripts/defensa_clave.gd")
const K = preload("res://datos/carrera.gd")
const Escudo = preload("res://scripts/escudo.gd")
const Dorsales = preload("res://scripts/dorsales.gd")
const A = preload("res://datos/ajustes.gd")
const DORADO := Color(0.961, 0.773, 0.259)
const RELATO_MAX := 2
## Alto de la franja del marcador (arriba) y de la de abajo (relato y botones).
const ALTO_MARCADOR := 46.0
const ALTO_ABAJO := 62.0

var datos: Dictionary = {}
var minuto := 0.0
var goles_tuyos := 0
var goles_rival := 0
var jugadas: Array = []  # tus goles: {goleador, asistente}
var eventos: Array = []  # {min, tipo: "ocasion"/"ataque"}
var jugaste := false
## Lo que hizo cada uno de tus jugadores en las jugadas (id -> puntos de nota).
var acciones := {}
var _ocasiones := 1
var _cerrado := false
var _estado := "corriendo"  # "corriendo", "jugada", "descanso", "final"
## Probabilidad de que una ocasión simulada sea gol (cambia en el descanso).
var _prob_gol := 0.3
## Probabilidad de que un ataque rival simulado sea gol.
var _prob_gol_rival := 0.3
var _descanso_hecho := false
var _charla := ""
var _cambio := "igual"
var _pausa := 0.0
## Una pista corta la primera vez que juegas cada tipo de jugada (por sesión).
static var _pista_vista := false
static var _pista_def_vista := false
var _colores_tuyo: Array = []
var _colores_rival: Array = []

var _goles_a: Label
var _goles_b: Label
var _reloj: Label
var _info: Label
var _lista_relato: VBoxContainer
var _scroll_relato: ScrollContainer
## Las últimas líneas del relato (texto plano, lo usan las pruebas).
var _relato_texto := ""
var _cancha: Control
var _defensa: Control
var _boton_simular: Button
var _boton_seguir: Button
var _boton_pausa: Button


func iniciar(d: Dictionary) -> void:
	datos = d
	_colores_tuyo = _colores(Juego.nombre_club)
	_colores_rival = _colores(str(d.rival))
	# Números de camiseta de los dos equipos (se reparten si faltan).
	Dorsales.asignar(Juego.plantilla_de(Juego.nombre_club))
	Dorsales.asignar(Juego.plantilla_de(str(d.rival)))
	_preparar_cambios()
	var n := clampi(roundi(float(d.xg_tuyo) * JA.OCASIONES_POR_GOL + randfn(0.0, 0.6)), JA.OCASIONES_MIN, JA.OCASIONES_MAX)
	_ocasiones = n
	_prob_gol = clampf(float(d.xg_tuyo) / float(n), 0.05, 0.9)
	for i in n:
		eventos.append({"min": randi_range(3, 88), "tipo": "ocasion"})
	_agregar_ataques(float(d.xg_rival), 2, 90)
	eventos.sort_custom(func(a, b): return a.min < b.min)
	_armar()
	_ambiente()
	_actualizar()


## Los 22 que juegan de fondo mientras corre el reloj (jugada_clave.ambiente).
func _ambiente() -> void:
	_cancha.ambiente(_equipo_jugada(), datos.equipo_rival, _colores_tuyo, _colores_rival)


## Los ataques del rival entre los minutos "desde" y "hasta": cuántos sale de
## sus goles esperados (cada uno lo defiendes en la cancha).
func _agregar_ataques(xg: float, desde: int, hasta: int) -> void:
	var n := clampi(roundi(xg * JA.ATAQUES_POR_GOL + randfn(0.0, 0.5)), 0, JA.ATAQUES_MAX)
	if n == 0 and randf() < xg:
		n = 1
	for i in n:
		eventos.append({"min": randi_range(desde, hasta), "tipo": "ataque"})
	_prob_gol_rival = clampf(xg / maxf(1.0, n), 0.05, 0.9)


func _colores(club: String) -> Array:
	var c: Dictionary = Juego.datos_club(club)
	return [Color(str(c.get("color", "#DDDDDD"))), Color(str(c.get("color2", "#222222")))]


## Toda la pantalla es la cancha. Encima, arriba al centro, el marcador;
## abajo del todo el relato; en las esquinas de abajo "Simular" (izquierda)
## y "Cambios" (derecha), que pausa para meter jugadores.
func _armar() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var fondo := ColorRect.new()
	fondo.color = Estilo.FONDO_PANTALLA
	fondo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(fondo)
	_cancha = JugadaClave.new()
	_defensa = DefensaClave.new()
	for c in [_cancha, _defensa]:
		c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		c.margen_arriba = ALTO_MARCADOR
		c.margen_abajo = ALTO_ABAJO
		add_child(c)
	_lados(true)
	_cancha.terminada.connect(_al_terminar_jugada)
	_defensa.terminada.connect(_al_terminar_defensa)
	_defensa.visible = false
	_armar_marcador()
	_armar_espera()
	# Abajo: Simular | relato | Cambios.
	var abajo := HBoxContainer.new()
	abajo.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	abajo.offset_top = -ALTO_ABAJO + 6.0
	abajo.offset_bottom = -4.0
	abajo.offset_left = 10.0
	abajo.offset_right = -10.0
	abajo.add_theme_constant_override("separation", 10)
	add_child(abajo)
	_boton_simular = Button.new()
	_boton_simular.text = "Simular"
	_boton_simular.custom_minimum_size = Vector2(150, 0)
	_boton_simular.add_theme_font_size_override("font_size", 20)
	_boton_simular.pressed.connect(_simular_resto)
	abajo.add_child(_boton_simular)
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var e := Estilo.caja(Color(Estilo.OSCURO, 0.85), 10)
	e.content_margin_left = 10
	e.content_margin_right = 10
	e.content_margin_top = 3
	e.content_margin_bottom = 3
	panel.add_theme_stylebox_override("panel", e)
	abajo.add_child(panel)
	_scroll_relato = ScrollContainer.new()
	_scroll_relato.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll_relato.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	panel.add_child(_scroll_relato)
	_lista_relato = VBoxContainer.new()
	_lista_relato.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lista_relato.alignment = BoxContainer.ALIGNMENT_END
	_lista_relato.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_lista_relato.add_theme_constant_override("separation", 0)
	_scroll_relato.add_child(_lista_relato)
	_boton_pausa = Button.new()
	_boton_pausa.text = "Cambios"
	_boton_pausa.icon = _icono_pausa()
	_boton_pausa.custom_minimum_size = Vector2(170, 0)
	_boton_pausa.add_theme_font_size_override("font_size", 20)
	_boton_pausa.pressed.connect(_pausar)
	abajo.add_child(_boton_pausa)
	_boton_seguir = Button.new()
	_boton_seguir.text = "Continuar"
	_boton_seguir.theme_type_variation = &"BotonPrincipal"
	_boton_seguir.custom_minimum_size = Vector2(170, 0)
	_boton_seguir.add_theme_font_size_override("font_size", 20)
	_boton_seguir.visible = false
	_boton_seguir.pressed.connect(_continuar)
	abajo.add_child(_boton_seguir)
	for b in [_boton_simular, _boton_pausa, _boton_seguir]:
		_boton_bajo(b)
	_cancha.esperar()


## Botón de la franja de abajo: el del tema pero con menos relleno arriba y
## abajo, para que la cancha tenga más espacio.
func _boton_bajo(b: Button) -> void:
	for estado in ["normal", "hover", "pressed", "disabled", "focus"]:
		var sb := b.get_theme_stylebox(estado)
		if sb == null:
			continue
		sb = sb.duplicate()
		sb.content_margin_top = 6
		sb.content_margin_bottom = 6
		sb.content_margin_left = 16
		sb.content_margin_right = 16
		b.add_theme_stylebox_override(estado, sb)


# ================================================================ ESPERA
## Mientras no hay jugada: "Esperando una ocasión...", la energía de tu 11
## (izquierda), los otros partidos de tu fecha en vivo (derecha) y la
## posesión de los últimos minutos (abajo).

var _capa_espera: Control
var _barra_energia: ProgressBar
var _texto_energia: Label
var _barra_posesion: ProgressBar
var _texto_posesion: Label
var _lista_otros: VBoxContainer
## Otros partidos: {local, visita, gl, gv, goles: [[minuto, 0 local / 1 visita]], filas}
var _otros: Array = []
var _posesion := 0.5
var _posesion_base := 0.5
var _posesion_min := -1


func _armar_espera() -> void:
	_capa_espera = Control.new()
	_capa_espera.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_capa_espera.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_capa_espera)
	var centro := Estilo.texto("Esperando una ocasión...", 34, Color.WHITE, true)
	centro.add_theme_constant_override("outline_size", 10)
	centro.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))
	centro.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	centro.grow_horizontal = Control.GROW_DIRECTION_BOTH
	centro.grow_vertical = Control.GROW_DIRECTION_BOTH
	centro.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_capa_espera.add_child(centro)
	# Energía (arriba a la izquierda).
	var e := _panel_espera(Vector2(14, ALTO_MARCADOR + 12), Vector2(230, 0))
	var fila := HBoxContainer.new()
	e.add_child(fila)
	var titulo := Estilo.texto("ENERGÍA DE TU 11", 14, Estilo.TEXTO_CLARO, true)
	titulo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fila.add_child(titulo)
	_texto_energia = Estilo.texto("100%", 15, Estilo.VERDE, true)
	fila.add_child(_texto_energia)
	_barra_energia = Estilo.barra(100.0, 100.0, Estilo.VERDE, 12)
	e.add_child(_barra_energia)
	# Otros partidos (a la derecha).
	_otros = []
	if datos.has("otros"):
		_otros = datos.otros
	if not _otros.is_empty():
		var o := _panel_espera(Vector2(-14, ALTO_MARCADOR + 12), Vector2(300, 0), true)
		o.add_child(Estilo.texto("OTROS PARTIDOS", 14, Estilo.TEXTO_CLARO, true))
		_lista_otros = VBoxContainer.new()
		_lista_otros.add_theme_constant_override("separation", 1)
		o.add_child(_lista_otros)
		for p in _otros:
			p["goles"] = []
			for k in int(p.gl):
				p.goles.append([randi_range(2, 90), 0])
			for k in int(p.gv):
				p.goles.append([randi_range(2, 90), 1])
			var l := Estilo.texto("", 15, Color.WHITE, true)
			_lista_otros.add_child(l)
			p["fila"] = l
	# Posesión (abajo, arriba del relato).
	var b := _panel_espera(Vector2(0, -ALTO_ABAJO - 8), Vector2(520, 0), false, true)
	var fila_p := HBoxContainer.new()
	b.add_child(fila_p)
	var tp := Estilo.texto("POSESIÓN ÚLTIMOS 5'", 14, Estilo.TEXTO_CLARO, true)
	tp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fila_p.add_child(tp)
	_texto_posesion = Estilo.texto("50% - 50%", 15, Color.WHITE, true)
	fila_p.add_child(_texto_posesion)
	_barra_posesion = ProgressBar.new()
	_barra_posesion.show_percentage = false
	_barra_posesion.max_value = 1.0
	_barra_posesion.custom_minimum_size = Vector2(0, 16)
	# Como el marcador: el local a la izquierda.
	var local: bool = datos.local
	var fondo := Estilo.caja(_color_marcador(str(datos.rival) if local else Juego.nombre_club), 6)
	var lleno := Estilo.caja(_color_marcador(Juego.nombre_club if local else str(datos.rival)), 6)
	_barra_posesion.add_theme_stylebox_override("background", fondo)
	_barra_posesion.add_theme_stylebox_override("fill", lleno)
	b.add_child(_barra_posesion)
	var xt := float(datos.get("xg_tuyo", 1.3))
	var xr := float(datos.get("xg_rival", 1.3))
	_posesion_base = clampf(0.5 + (xt - xr) / maxf(0.5, xt + xr) * 0.35, 0.3, 0.7)
	_posesion = _posesion_base
	_actualizar_espera()


## Panel oscuro chico, anclado arriba a la izquierda (o a la derecha, o
## abajo al centro). Devuelve el VBox de adentro.
func _panel_espera(pos: Vector2, ancho: Vector2, derecha := false, abajo := false) -> VBoxContainer:
	var panel := PanelContainer.new()
	var e := Estilo.caja(Color(Estilo.OSCURO, 0.82), 10)
	for lado in ["left", "right"]:
		e.set("content_margin_" + lado, 12)
	for lado in ["top", "bottom"]:
		e.set("content_margin_" + lado, 7)
	panel.add_theme_stylebox_override("panel", e)
	panel.custom_minimum_size = ancho
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if abajo:
		panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
		panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
		panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
		panel.offset_left = -ancho.x / 2.0
		panel.offset_right = ancho.x / 2.0
		panel.offset_bottom = pos.y
		panel.offset_top = pos.y
	elif derecha:
		panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		panel.offset_right = pos.x
		panel.offset_left = pos.x - ancho.x
		panel.offset_top = pos.y
	else:
		panel.position = pos
	_capa_espera.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	panel.add_child(v)
	return v


func _color_marcador(club: String) -> Color:
	var c := _colores(club)
	return c[0] if c[0].get_luminance() > 0.12 else c[1]


## Pone al día la vista de espera (energía, otros partidos y posesión).
func _actualizar_espera() -> void:
	if not is_instance_valid(_capa_espera):
		return
	_capa_espera.visible = _estado == "corriendo"
	if not _en_cancha.is_empty():
		var suma := 0.0
		for e in _en_cancha:
			suma += clampf(_energia_en(e, minuto), 0.0, 100.0)
		var media := suma / _en_cancha.size()
		_barra_energia.value = media
		_texto_energia.text = "%d%%" % roundi(media)
		var color := Estilo.VERDE if media >= 75.0 else (Estilo.AMARILLO if media >= 55.0 else Estilo.ROJO)
		_texto_energia.add_theme_color_override("font_color", color)
	var m := int(minuto)
	if m != _posesion_min:
		_posesion_min = m
		_posesion = clampf(lerpf(_posesion, _posesion_base + randfn(0.0, 0.1), 0.25), 0.2, 0.8)
		_cancha.amb_posesion = _posesion
		var del_local := _posesion if datos.local else 1.0 - _posesion
		_barra_posesion.value = del_local
		_texto_posesion.text = "%d%% - %d%%" % [roundi(del_local * 100.0), 100 - roundi(del_local * 100.0)]
	for p in _otros:
		var a := 0
		var b := 0
		var reciente := false
		for g in p.goles:
			if int(g[0]) <= m:
				if int(g[1]) == 0:
					a += 1
				else:
					b += 1
				reciente = reciente or m - int(g[0]) < 3
		var l: Label = p.fila
		l.text = "%s  %d - %d  %s" % [_sigla(p.local), a, b, _sigla(p.visita)]
		l.add_theme_color_override("font_color", DORADO if reciente else Color.WHITE)


## De qué lado se juega cada cosa: en el primer tiempo atacas hacia arriba
## (y defiendes tu arco de abajo); en el segundo, al revés.
func _lados(primer_tiempo: bool) -> void:
	_cancha.arco_arriba = primer_tiempo
	_defensa.arco_arriba = not primer_tiempo
	_cancha.queue_redraw()
	_defensa.queue_redraw()


## Marcador compacto arriba al centro: escudo, sigla y goles de cada club,
## y el reloj (y la competición en chico).
func _armar_marcador() -> void:
	var arriba := CenterContainer.new()
	arriba.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	arriba.offset_bottom = ALTO_MARCADOR
	arriba.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(arriba)
	var panel := PanelContainer.new()
	var e := Estilo.caja(Color(Estilo.OSCURO, 0.92), 12)
	e.content_margin_left = 12
	e.content_margin_right = 12
	e.content_margin_top = 2
	e.content_margin_bottom = 2
	e.border_width_bottom = 3
	e.border_color = DORADO
	panel.add_theme_stylebox_override("panel", e)
	arriba.add_child(panel)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	panel.add_child(h)
	var local: bool = datos.local
	var club_a := Juego.nombre_club if local else str(datos.rival)
	var club_b := str(datos.rival) if local else Juego.nombre_club
	_goles_a = _lado_marcador(h, club_a, false)
	var guion := Estilo.texto("-", 26, Estilo.TEXTO_CLARO, true)
	guion.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(guion)
	_goles_b = _lado_marcador(h, club_b, true)
	var chip_reloj := Estilo.chip("0'", Estilo.VERDE, 18, true)
	chip_reloj.custom_minimum_size = Vector2(70, 0)
	chip_reloj.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_reloj = chip_reloj.get_child(0)
	h.add_child(chip_reloj)
	if Juego.carrera.es_derbi(Juego.nombre_club, str(datos.rival)):
		var derbi := Estilo.chip("DERBI", Estilo.ROJO, 14, true)
		derbi.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(derbi)
	_info = Estilo.texto(str(datos.texto), 13, Estilo.TEXTO_CLARO)
	_info.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_info.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_info.custom_minimum_size = Vector2(150, 0)
	h.add_child(_info)


## Un club en el marcador: [escudo SIGLA goles] (al revés el de la derecha).
func _lado_marcador(padre: Control, club: String, derecha: bool) -> Label:
	var escudo := Escudo.new()
	escudo.configurar(Juego.datos_club(club))
	escudo.custom_minimum_size = Vector2(28, 34)
	escudo.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var sigla := Estilo.texto(_sigla(club), 20, DORADO if club == Juego.nombre_club else Color.WHITE, true)
	sigla.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var colores := _colores(club)
	var color: Color = colores[0] if colores[0].get_luminance() > 0.12 else colores[1]
	var marca := ColorRect.new()
	marca.color = color
	marca.custom_minimum_size = Vector2(5, 26)
	marca.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var goles := Estilo.texto("0", 28, Color.WHITE, true)
	goles.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	goles.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	goles.custom_minimum_size = Vector2(24, 0)
	var orden := [marca, escudo, sigla, goles] if not derecha else [goles, sigla, escudo, marca]
	for n in orden:
		padre.add_child(n)
	return goles


## Sigla de 3 letras del club (la del escudo si la tiene).
func _sigla(club: String) -> String:
	var c: Dictionary = Juego.datos_club(club)
	if str(c.get("corto", "")) != "":
		return str(c.corto)
	return club.replace(" ", "").left(3).to_upper()


## Renglón del marcador: color del club, escudo, nombre y goles.
func _renglon_club(padre: Control, club: String) -> Label:
	var panel := PanelContainer.new()
	var e := Estilo.caja(Estilo.FONDO_FILA, 8)
	var colores := _colores(club)
	e.border_width_left = 6
	e.border_color = colores[0] if colores[0].get_luminance() > 0.12 else colores[1]
	e.content_margin_left = 10
	e.content_margin_right = 12
	e.content_margin_top = 4
	e.content_margin_bottom = 4
	panel.add_theme_stylebox_override("panel", e)
	padre.add_child(panel)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	panel.add_child(h)
	var escudo := Escudo.new()
	escudo.configurar(Juego.datos_club(club))
	escudo.custom_minimum_size = Vector2(36, 42)
	h.add_child(escudo)
	var nombre := Estilo.texto(club, 22, Color.WHITE if club != Juego.nombre_club else DORADO, true)
	nombre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nombre.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	nombre.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	h.add_child(nombre)
	var goles := Estilo.texto("0", 34, Color.WHITE, true)
	goles.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	goles.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	goles.custom_minimum_size = Vector2(40, 0)
	h.add_child(goles)
	return goles


## Icono de pausa dibujado (dos barras): la letra no trae el símbolo.
func _icono_pausa() -> ImageTexture:
	var img := Image.create(26, 28, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	img.fill_rect(Rect2i(2, 1, 8, 26), Color.WHITE)
	img.fill_rect(Rect2i(16, 1, 8, 26), Color.WHITE)
	return ImageTexture.create_from_image(img)


func _espacio() -> Control:
	var c := Control.new()
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return c


func _etiqueta(tam: int, color: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


## "Arsenol 1 - 0 Chelsy" (local primero).
func texto_marcador() -> String:
	var local: bool = datos.local
	var a := Juego.nombre_club if local else str(datos.rival)
	var b := str(datos.rival) if local else Juego.nombre_club
	var ga := goles_tuyos if local else goles_rival
	var gb := goles_rival if local else goles_tuyos
	return "%s  %d - %d  %s" % [a, ga, gb, b]


func _actualizar() -> void:
	var local: bool = datos.local
	_goles_a.text = str(goles_tuyos if local else goles_rival)
	_goles_b.text = str(goles_rival if local else goles_tuyos)
	var reloj := "Final" if _estado == "final" else ("Desc." if _estado == "descanso" else "%d'" % mini(90, int(minuto)))
	_reloj.text = reloj
	_boton_pausa.disabled = _estado in ["final", "descanso", "pausa", "festejo"]
	_boton_pausa.visible = _estado != "final"
	_actualizar_espera()


## Agrega una línea al relato. Si empieza con el minuto ("23'  ..."), el
## minuto va en una pastilla del color dado.
func _contar(texto: String, color: Color = Estilo.AZUL) -> void:
	var lineas := _relato_texto.split("\n", false)
	lineas.append(texto)
	_relato_texto = "\n".join(lineas.slice(maxi(0, lineas.size() - 3)))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	var resto := texto
	var corte := texto.find("'")
	if corte > 0 and corte <= 3 and texto.left(corte).is_valid_int():
		var ch := Estilo.chip(texto.left(corte + 1), color, 13, true)
		ch.custom_minimum_size = Vector2(44, 0)
		ch.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		h.add_child(ch)
		resto = texto.substr(corte + 1).strip_edges()
	var l := Estilo.texto(resto, 16, Estilo.TEXTO_CLARO)
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	_lista_relato.add_child(h)
	while _lista_relato.get_child_count() > RELATO_MAX:
		var viejo := _lista_relato.get_child(0)
		_lista_relato.remove_child(viejo)
		viejo.queue_free()
	# Siempre a la vista la última línea.
	_bajar_relato.call_deferred()


func _bajar_relato() -> void:
	if is_instance_valid(_scroll_relato):
		_scroll_relato.scroll_vertical = int(_scroll_relato.get_v_scroll_bar().max_value)


func _process(delta: float) -> void:
	if _estado == "festejo":
		_festejo_t -= delta
		if _festejo_t <= 0.0:
			_fin_festejo()
		return
	if _estado != "corriendo":
		return
	if _pausa > 0.0:
		_pausa -= delta
		return
	minuto += delta * JA.MINUTOS_POR_SEGUNDO
	if not _descanso_hecho and minuto > 45.0:
		minuto = 45.0
	_actualizar_espera()
	_cambios_automaticos()
	# Un poco antes de la jugada, el que ataca ya va con la pelota hacia el arco.
	if not eventos.is_empty() and eventos[0].min - minuto < JA.MINUTOS_PREVIA:
		_cancha.preparar_ataque(eventos[0].tipo == "ocasion")
	while not eventos.is_empty() and eventos[0].min <= minuto:
		var ev: Dictionary = eventos.pop_front()
		minuto = float(ev.min)
		if ev.tipo == "ataque":
			_contar("%d'  ¡Ataca %s!" % [ev.min, datos.rival], Estilo.ROJO)
			if not _pista_def_vista:
				_pista_def_vista = true
				_contar("Desliza el dedo hacia el atacante con el anillo en verde: barrida")
			_estado = "jugada"
			jugaste = true
			_mostrar_cancha(_defensa)
			_defensa.camara_desde(JugadaClave.LARGO - _cancha._camara)
			_defensa.empezar(_equipo_jugada(), datos.equipo_rival, _colores_tuyo, _colores_rival)
		else:
			_contar("%d'  ¡Ocasión para tu equipo!" % ev.min, Estilo.VERDE)
			if not _pista_vista:
				_pista_vista = true
				_contar("Toca: pase · arrastra: regate · desliza al arco: tiro")
			_estado = "jugada"
			jugaste = true
			_mostrar_cancha(_cancha)
			_cancha.empezar(_equipo_jugada(), datos.equipo_rival, _colores_tuyo, _colores_rival)
		_actualizar()
		return
	if not _descanso_hecho and minuto >= 45.0:
		_descanso()
		return
	if minuto >= 90.0:
		_final()
	_actualizar()


func _mostrar_cancha(c: Control) -> void:
	_cancha.visible = c == _cancha
	_defensa.visible = c == _defensa


func _al_terminar_defensa(r: Dictionary) -> void:
	_sumar_acciones(r.get("acciones", {}))
	if r.gol:
		goles_rival += 1
	_contar("%d'  %s" % [int(minuto), r.texto], Estilo.ROJO if r.gol else Estilo.AZUL)
	_defensa.esperar()
	_cancha.reanudar_ambiente("centro" if r.gol else "tu_arquero")
	_cancha.camara_desde(JugadaClave.LARGO - _defensa._camara)
	_mostrar_cancha(_cancha)
	_estado = "corriendo"
	_pausa = JA.PAUSA_TRAS_JUGADA
	_actualizar()


func _al_terminar_jugada(r: Dictionary) -> void:
	_sumar_acciones(r.get("acciones", {}))
	if r.gol:
		goles_tuyos += 1
		jugadas.append({"goleador": r.goleador, "asistente": r.asistente})
	_contar("%d'  %s" % [int(minuto), r.texto], DORADO if r.gol else Estilo.AZUL)
	if r.gol:
		_festejar(r)
		return
	_cancha.esperar()
	_cancha.reanudar_ambiente("su_arquero")
	_estado = "corriendo"
	_pausa = JA.PAUSA_TRAS_JUGADA
	_actualizar()


# ================================================================ GOL
## Festejo: "¡GOL!" con papelitos sobre la cancha quieta (los jugadores
## festejando) y un botón con una cámara: si lo tocas ves la repetición;
## si no, el partido sigue solo en FESTEJO_SEGUNDOS.

const FestejoGol = preload("res://scripts/festejo_gol.gd")
const FESTEJO_SEGUNDOS := 3.0
var _capa_gol: Control
var _festejo_t := 0.0


func _festejar(r: Dictionary) -> void:
	_estado = "festejo"
	_cancha.festejar()
	_capa_gol = FestejoGol.new()
	_capa_gol.goleador = _nombre_de(str(r.get("goleador", "")))
	_capa_gol.colores = _colores_tuyo
	add_child(_capa_gol)
	_capa_gol.repeticion.connect(_ver_repeticion)
	_festejo_t = FESTEJO_SEGUNDOS
	_actualizar()


func _ver_repeticion() -> void:
	_festejo_t = INF
	if not _cancha.repeticion_terminada.is_connected(_fin_festejo):
		_cancha.repeticion_terminada.connect(_fin_festejo, CONNECT_ONE_SHOT)
	_cancha.repetir()


## Termina el festejo (o la repetición) y el reloj sigue.
func _fin_festejo() -> void:
	if is_instance_valid(_capa_gol):
		_capa_gol.queue_free()
	_capa_gol = null
	if _estado != "festejo":
		return
	_cancha.esperar()
	_cancha.reanudar_ambiente("centro")
	_estado = "corriendo"
	_pausa = JA.PAUSA_TRAS_JUGADA
	_actualizar()


func _nombre_de(id: String) -> String:
	for e in _en_cancha:
		if str(e.j.id) == id:
			return str(e.j.nombre)
	return ""


## Lo que falta del partido se simula: cada ocasión que queda es gol con la
## probabilidad que le da el modelo (goles esperados / ocasiones).
func _simular_resto() -> void:
	if not jugaste and _cambios_hechos == 0:
		terminado.emit({})
		return
	_cerrar_pausa()
	if is_instance_valid(_capa_gol):
		_capa_gol.queue_free()
	# Los cambios que hace solo el cuerpo técnico (si no hiciste ninguno).
	if not _cambios_manuales and not _auto_hecho:
		_cambios_automaticos(true)
	var p := _prob_gol
	if _estado == "jugada" and _defensa.visible:
		if _defensa.estado == "fin":
			_sumar_acciones(_defensa._resultado.get("acciones", {}))
			if _defensa._resultado.get("gol", false):
				goles_rival += 1
		elif randf() < _prob_gol_rival:
			goles_rival += 1
	elif _estado == "jugada":
		# La jugada que estabas jugando: si ya terminó cuenta, si no se simula.
		if _cancha.estado == "fin":
			_sumar_acciones(_cancha._resultado.get("acciones", {}))
			if _cancha._resultado.get("gol", false):
				goles_tuyos += 1
				jugadas.append({"goleador": _cancha._resultado.goleador, "asistente": _cancha._resultado.asistente})
		elif randf() < p:
			goles_tuyos += 1
			jugadas.append({"goleador": "", "asistente": ""})
	for ev in eventos:
		if ev.tipo == "ataque":
			if randf() < _prob_gol_rival:
				goles_rival += 1
		elif randf() < p:
			goles_tuyos += 1
			jugadas.append({"goleador": "", "asistente": ""})
	eventos = []
	_cancha.esperar()
	_defensa.esperar()
	_mostrar_cancha(_cancha)
	_final()


func _sumar_acciones(a: Dictionary) -> void:
	for id in a:
		acciones[id] = float(acciones.get(id, 0.0)) + float(a[id])


func _final() -> void:
	_estado = "final"
	minuto = 90.0
	_boton_simular.visible = false
	_boton_seguir.visible = true
	_contar("Final del partido.")
	_actualizar()
	# Después de mirar el marcador un momento, pasa solo a las notas.
	get_tree().create_timer(JA.PAUSA_FINAL).timeout.connect(_continuar)


func _continuar() -> void:
	if _cerrado:
		return
	_cerrado = true
	terminado.emit({"rival": datos.rival, "goles_tuyos": goles_tuyos, "goles_rival": goles_rival, "jugadas": jugadas,
		"acciones": acciones, "equipo": equipo_final()})


# ================================================================ DESCANSO
## En el entretiempo eliges una charla y un cambio táctico: cambian cuántas
## ocasiones tienes en el segundo tiempo y cuántos goles te pueden hacer.

const TEXTO_CHARLA := {
	"animar": "Funciona casi siempre, con un efecto moderado.",
	"exigir": "Bueno si vas empatando o perdiendo. Si vas ganando, puede poner nervioso al equipo.",
	"calma": "Ideal para cuidar una ventaja. Si vas perdiendo, el equipo puede dormirse.",
	"criticar": "Todo o nada: puede despertar al equipo o hundirlo.",
}
const TEXTO_CAMBIO := {
	"defender": "Menos ocasiones para ti y menos para el rival.",
	"igual": "Sigues con el mismo plan.",
	"atacar": "Más ocasiones para ti, pero el rival también llega más.",
}
const REACCION_BIEN := {
	"animar": "¡Los jugadores salen enchufados!",
	"exigir": "El equipo responde: salen a morder.",
	"calma": "El equipo sale tranquilo y concentrado.",
	"criticar": "¡Funcionó! Salen furiosos a buscar el partido.",
}
const REACCION_MAL := {
	"animar": "Los jugadores no parecen convencidos.",
	"exigir": "La presión les pesa: salen nerviosos.",
	"calma": "Demasiada calma: el equipo sale dormido.",
	"criticar": "Se te fue la mano: el vestuario está molesto.",
}

var _panel_descanso: Control
var _ayuda_descanso: Label


func _descanso() -> void:
	_estado = "descanso"
	_descanso_hecho = true
	_contar("45'  Descanso.")
	_actualizar()
	_cancha.esperar()
	_mostrar_cancha(_cancha)
	_panel_descanso = ColorRect.new()
	(_panel_descanso as ColorRect).color = Color(Estilo.FONDO_PANTALLA, 0.96)
	_panel_descanso.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel_descanso.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_panel_descanso)
	# Si no cabe, se desplaza (nunca se corta).
	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_panel_descanso.add_child(scroll)
	var margen := MarginContainer.new()
	margen.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margen.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for lado in ["left", "right"]:
		margen.add_theme_constant_override("margin_" + lado, 48)
	margen.add_theme_constant_override("margin_top", 28)
	margen.add_theme_constant_override("margin_bottom", 28)
	scroll.add_child(margen)
	# En horizontal: a la izquierda el marcador y la explicación; a la
	# derecha las opciones y el botón.
	var dos := HBoxContainer.new()
	dos.add_theme_constant_override("separation", 40)
	margen.add_child(dos)
	var izq := VBoxContainer.new()
	izq.alignment = BoxContainer.ALIGNMENT_CENTER
	izq.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	izq.size_flags_stretch_ratio = 0.8
	dos.add_child(izq)
	var td := Estilo.tarjeta(izq, "DESCANSO", Callable(), false, DORADO, 20)
	td[2].horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	td[2].add_theme_color_override("font_color", DORADO)
	var col: VBoxContainer = td[1]
	col.add_theme_constant_override("separation", 14)
	var marcador := _etiqueta(30, Color.WHITE)
	marcador.text = texto_marcador()
	col.add_child(marcador)
	var dif := goles_tuyos - goles_rival
	var estado := _etiqueta(22, Estilo.VERDE if dif > 0 else (Estilo.AMARILLO if dif == 0 else Estilo.ROJO))
	estado.text = "Vas ganando: cuida la ventaja." if dif > 0 else ("Vas empatando: todo por jugar." if dif == 0 else "Vas perdiendo: hay que reaccionar.")
	col.add_child(estado)
	_ayuda_descanso = _etiqueta(22, Estilo.TEXTO_CLARO)
	_ayuda_descanso.custom_minimum_size = Vector2(0, 92)
	col.add_child(_ayuda_descanso)
	var der := VBoxContainer.new()
	der.add_theme_constant_override("separation", 14)
	der.alignment = BoxContainer.ALIGNMENT_CENTER
	der.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dos.add_child(der)
	col = Estilo.tarjeta(der, "CHARLA AL EQUIPO")[1]
	var rejilla := GridContainer.new()
	rejilla.columns = 2
	rejilla.add_theme_constant_override("h_separation", 12)
	rejilla.add_theme_constant_override("v_separation", 12)
	col.add_child(rejilla)
	var grupo_charla := ButtonGroup.new()
	for ch in K.CHARLAS:
		rejilla.add_child(_opcion(str(ch[1]), grupo_charla, false, func():
			_charla = str(ch[0])
			_mostrar_ayuda()))
	col = Estilo.tarjeta(der, "CAMBIO TÁCTICO", Callable(), false, Estilo.AZUL)[1]
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 12)
	col.add_child(fila)
	var grupo_cambio := ButtonGroup.new()
	for c in K.CAMBIOS:
		fila.add_child(_opcion(str(c[1]), grupo_cambio, c[0] == "igual", func():
			_cambio = str(c[0])
			_mostrar_ayuda()))
	_mostrar_ayuda()
	var hacer_cambios := Button.new()
	hacer_cambios.text = "Hacer cambios"
	hacer_cambios.custom_minimum_size = Vector2(0, 70)
	hacer_cambios.pressed.connect(_abrir_cambios)
	der.add_child(hacer_cambios)
	var seguir := Button.new()
	seguir.text = "Segundo tiempo"
	seguir.theme_type_variation = &"BotonPrincipal"
	seguir.custom_minimum_size = Vector2(0, 88)
	seguir.pressed.connect(_segundo_tiempo)
	der.add_child(seguir)


func _titulo_bloque(texto: String) -> Label:
	var l := _etiqueta(22, DORADO)
	l.text = texto
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	return l


func _opcion(texto: String, grupo: ButtonGroup, marcado: bool, al_tocar: Callable) -> Button:
	var b := Button.new()
	b.text = texto
	b.toggle_mode = true
	b.button_group = grupo
	b.button_pressed = marcado
	b.custom_minimum_size = Vector2(0, 62)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size", 22)
	b.pressed.connect(al_tocar)
	return b


func _mostrar_ayuda() -> void:
	var t := "Elige una charla para el vestuario." if _charla == "" else str(TEXTO_CHARLA[_charla])
	_ayuda_descanso.text = t + "\n" + str(TEXTO_CAMBIO[_cambio])


## Aplica la charla y el cambio y arma el segundo tiempo de nuevo.
func _segundo_tiempo() -> void:
	var dif := goles_tuyos - goles_rival
	var i := 2 if dif > 0 else (3 if dif == 0 else 4)
	var f_tuyo := 1.0
	var f_rival := 1.0
	var relato := []
	for ch in K.CHARLAS:
		if ch[0] != _charla:
			continue
		var bien := randf() < float(ch[i])
		var efecto := float(ch[5]) if bien else float(ch[6])
		f_tuyo *= 1.0 + efecto
		f_rival *= 1.0 - 0.3 * efecto
		relato.append(REACCION_BIEN[_charla] if bien else REACCION_MAL[_charla])
		for e in datos.equipo_tuyo.get("jugaron", []):
			var id := str(e.j.id)
			acciones[id] = float(acciones.get(id, 0.0)) + (K.NOTA_CHARLA if bien else -K.NOTA_CHARLA)
	for c in K.CAMBIOS:
		if c[0] == _cambio:
			f_tuyo *= float(c[2])
			f_rival *= float(c[3])
			if c[0] != "igual":
				relato.append("Cambio táctico: %s." % str(c[1]).to_lower())
	# El segundo tiempo se sortea de nuevo con los cambios.
	eventos = eventos.filter(func(e): return int(e.min) <= 45)
	var xg := float(datos.xg_tuyo) * 0.5 * f_tuyo * _factor_tuyo
	var n := clampi(roundi(xg * JA.OCASIONES_POR_GOL + randfn(0.0, 0.4)), 0, JA.OCASIONES_MAX - 1)
	for k in n:
		eventos.append({"min": randi_range(47, 88), "tipo": "ocasion"})
	_agregar_ataques(float(datos.xg_rival) * 0.5 * f_rival * _factor_rival, 46, 89)
	eventos.sort_custom(func(a, b): return a.min < b.min)
	_prob_gol = clampf(xg / maxf(1.0, n), 0.05, 0.9)
	jugaste = true
	_lados(false)
	_ambiente()
	_cancha.reanudar_ambiente("centro")
	_panel_descanso.queue_free()
	_contar("46'  " + (" ".join(relato) if not relato.is_empty() else "Empieza el segundo tiempo."))
	_contar("Cambio de lado: ahora atacas hacia abajo.")
	_estado = "corriendo"
	minuto = 45.5
	_pausa = 0.8
	_actualizar()


# ================================================================ CAMBIOS
## Tu 11 en la cancha durante el partido. Puedes pausar y hacer cambios
## (hasta T.CAMBIOS_MAXIMOS; sin lesionados ni los que ya salieron). Si no
## haces ninguno, el cuerpo técnico hace los suyos cerca del minuto 65 (los
## mismos que haría la simulación). El cambio se nota en las jugadas (quién
## aparece en la cancha) y en las ocasiones que quedan: un jugador fresco o
## mejor sube tus ocasiones y baja las del rival.

const TT = preload("res://datos/tacticas.gd")

## Entradas en la cancha: {j, rol, grupo, pen, costo, entro}
var _en_cancha: Array = []
## Los que salieron: {j, rol, grupo, pen, costo, entro, salio}
var _salieron: Array = []
var _cambios_hechos := 0
var _cambios_manuales := false
var _auto_hecho := false
## Cuánto cambiaron tus goles esperados y los del rival por tus cambios.
var _factor_tuyo := 1.0
var _factor_rival := 1.0
var _estado_antes := ""
var _capa_pausa: Control
var _elegido := -1  # índice en _en_cancha del que va a salir


func _preparar_cambios() -> void:
	_en_cancha = []
	for e in datos.equipo_tuyo.a:
		_en_cancha.append({"j": e.j, "rol": e.rol, "grupo": e.grupo, "pen": e.pen, "costo": e.costo, "entro": 0.0})


## Energía de una entrada en el minuto "m".
func _energia_en(e: Dictionary, m: float) -> float:
	return Juego.tacticas.energia(e.j) - float(e.costo) * maxf(0.0, m - float(e.entro)) / 90.0


## Tu equipo para la próxima jugada: los que están en la cancha ahora.
func _equipo_jugada() -> Dictionary:
	var a := []
	for e in _en_cancha:
		var x: Dictionary = e.duplicate()
		x["energia"] = _energia_en(e, minuto)
		x["min"] = 1.0
		a.append(x)
	return {"plan": datos.equipo_tuyo.plan, "a": a, "b": a, "jugaron": a}


## Ataque y defensa de tu 11 para lo que queda del partido.
func _fuerza_resto() -> Array:
	var lista := []
	var falta := maxf(0.0, 90.0 - minuto)
	for e in _en_cancha:
		var x: Dictionary = e.duplicate()
		x["energia"] = _energia_en(e, minuto) - float(e.costo) * falta / 90.0 / 2.0
		lista.append(x)
	return [Juego._fuerza_entradas(lista, "ataque"), Juego._fuerza_entradas(lista, "defensa")]


## Saca al de la cancha (índice) y entra "sup". Ajusta las ocasiones que quedan.
func _cambiar(indice: int, sup: Dictionary, automatico := false) -> void:
	var antes := _fuerza_resto()
	var sale: Dictionary = _en_cancha[indice]
	sale["salio"] = minuto
	_salieron.append(sale)
	var plan: Dictionary = datos.equipo_tuyo.plan
	var tac = Juego.tacticas
	_en_cancha[indice] = {"j": sup, "rol": sale.rol, "grupo": sale.grupo,
		"pen": tac.penal_puesto(tac.puesto_de(sup), sale.rol),
		"costo": tac.costo_energia(sup, int(plan.esfuerzo), int(plan.estilo), sale.rol), "entro": minuto}
	_cambios_hechos += 1
	if not automatico:
		_cambios_manuales = true
	var despues := _fuerza_resto()
	var ref := Juego.liga_de_club(Juego.nombre_club)
	var sens: float = A.SENSIBILIDAD * float(A.SENSIBILIDAD_LIGA.get(ref, 1.0))
	var f_tuyo := exp(sens * (despues[0] - antes[0]))
	var f_rival := exp(-sens * (despues[1] - antes[1]))
	_factor_tuyo *= f_tuyo
	_factor_rival *= f_rival
	_prob_gol = clampf(_prob_gol * f_tuyo, 0.03, 0.9)
	_prob_gol_rival = clampf(_prob_gol_rival * f_rival, 0.03, 0.9)
	_contar("%d'  Cambio: entra %s, sale %s." % [int(minuto), _apellido(sup), _apellido(sale.j)], Estilo.MORADO)
	_ambiente()


func _apellido(j: Dictionary) -> String:
	var partes := str(j.nombre).split(" ")
	return partes[partes.size() - 1] if partes.size() > 0 else str(j.nombre)


## Si no hiciste cambios, los del cuerpo técnico al llegar su minuto
## (o todos de una si simulas el resto).
func _cambios_automaticos(ya := false) -> void:
	if _cambios_manuales or _auto_hecho:
		return
	if not ya and minuto < TT.MINUTO_CAMBIOS * 90.0:
		return
	_auto_hecho = true
	var a: Array = datos.equipo_tuyo.a
	var b: Array = datos.equipo_tuyo.b
	var m := minuto
	minuto = maxf(minuto, roundf(TT.MINUTO_CAMBIOS * 90.0))
	for k in mini(a.size(), b.size()):
		if not b[k].get("suplente", false):
			continue
		for i in _en_cancha.size():
			if _en_cancha[i].j.id == a[k].j.id:
				_cambiar(i, b[k].j, true)
				break
	minuto = m


## Suplentes que pueden entrar: no lesionados, ni en la cancha ni que ya salieron.
func _banco() -> Array:
	var fuera := {}
	for e in _en_cancha + _salieron:
		fuera[e.j.id] = true
	var tac = Juego.tacticas
	var lista: Array = Juego.plantilla_de(Juego.nombre_club).filter(func(j): return not fuera.has(j.id))
	lista.sort_custom(func(x, y):
		if tac.lesionado(x) != tac.lesionado(y):
			return not tac.lesionado(x)
		return int(x.media) > int(y.media))
	return lista


## Lo que jugó cada uno (para Juego.jugar: notas, energía y lesiones).
func equipo_final() -> Dictionary:
	var a := []
	var b := []
	var jugaron := []
	for e in _salieron + _en_cancha:
		var fin := float(e.get("salio", 90.0))
		var t := clampf((fin - float(e.entro)) / 90.0, 0.01, 1.0)
		var x := {"j": e.j, "rol": e.rol, "grupo": e.grupo, "pen": e.pen, "costo": e.costo, "min": t,
			"energia": Juego.tacticas.energia(e.j) - float(e.costo) * t / 2.0}
		if float(e.entro) > 0.0:
			x["suplente"] = true
		else:
			a.append(x)
		if not e.has("salio"):
			b.append(x)
		jugaron.append(x)
	return {"plan": datos.equipo_tuyo.plan, "a": a, "b": b, "jugaron": jugaron}


# ---------------------------------------------------------------- PAUSA

func _pausar() -> void:
	if _estado in ["final", "descanso", "pausa", "festejo"]:
		return
	_estado_antes = _estado
	_estado = "pausa"
	_cancha.set_process(false)
	_defensa.set_process(false)
	_abrir_cambios()
	_actualizar()


func _seguir() -> void:
	_cerrar_pausa()
	if _estado == "pausa":
		_estado = _estado_antes
		_cancha.set_process(true)
		_defensa.set_process(true)
		_pausa = maxf(_pausa, 0.4)
	_actualizar()


func _cerrar_pausa() -> void:
	if is_instance_valid(_capa_pausa):
		_capa_pausa.queue_free()
	_capa_pausa = null
	_elegido = -1
	_ficha_elegida = {}


## Panel de cambios: tu 11 a la izquierda y el banco a la derecha. Toca al
## que sale y después al que entra.
func _abrir_cambios() -> void:
	_cerrar_pausa()
	var c := Estilo.capa(self, 0.92)
	_capa_pausa = c[0]
	_llenar_cambios(c[1])


func _rehacer_cambios() -> void:
	if not is_instance_valid(_capa_pausa):
		return
	var centro: Control = _capa_pausa.get_child(0).get_child(0).get_child(0)
	for h in centro.get_children():
		h.queue_free()
	_llenar_cambios(centro)


func _llenar_cambios(centro: Control) -> void:
	var caja := VBoxContainer.new()
	caja.add_theme_constant_override("separation", 10)
	var pantalla := get_viewport_rect().size
	caja.custom_minimum_size = Vector2(minf(1240.0, pantalla.x - 30.0), 0)
	centro.add_child(caja)
	# Arriba: título, minuto, marcador, cambios que quedan y el botón para seguir.
	var arriba := HBoxContainer.new()
	arriba.add_theme_constant_override("separation", 14)
	caja.add_child(arriba)
	arriba.add_child(Estilo.marca(DORADO, 36))
	var titulo := Estilo.texto("CAMBIOS", 28, Color.WHITE, true)
	titulo.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	arriba.add_child(titulo)
	arriba.add_child(Estilo.chip(_reloj.text, Estilo.VERDE, 18, true))
	var marcador := Estilo.texto(texto_marcador(), 20, Estilo.TEXTO_CLARO, true)
	marcador.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	marcador.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	marcador.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	arriba.add_child(marcador)
	var quedan := TT.CAMBIOS_MAXIMOS - _cambios_hechos
	arriba.add_child(Estilo.chip("Quedan %d cambios" % quedan if quedan != 1 else "Queda 1 cambio",
		Estilo.MORADO if quedan > 0 else Estilo.ROJO, 17, true))
	var seguir := Button.new()
	seguir.text = "Seguir el partido"
	seguir.theme_type_variation = &"BotonPrincipal"
	seguir.custom_minimum_size = Vector2(230, 58)
	seguir.add_theme_font_size_override("font_size", 22)
	seguir.pressed.connect(_seguir)
	arriba.add_child(seguir)
	var ayuda := "Arrastra un suplente sobre el que sale (o toca a los dos)."
	if quedan <= 0:
		ayuda = "Ya hiciste los %d cambios." % TT.CAMBIOS_MAXIMOS
	elif not _ficha_elegida.is_empty():
		ayuda = "Elegiste a %s: ahora toca al otro." % _apellido(_ficha_elegida.j)
	if not _cambios_manuales and not _auto_hecho and quedan > 0:
		ayuda += " Si no haces cambios, el cuerpo técnico los hace cerca del 65'."
	var l := Estilo.texto(ayuda, 17, DORADO if not _ficha_elegida.is_empty() else Estilo.TEXTO_CLARO)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caja.add_child(l)
	var dos := HBoxContainer.new()
	dos.add_theme_constant_override("separation", 18)
	caja.add_child(dos)
	# Izquierda: tu 11 en la cancha, cada uno en su lugar de la formación.
	var alto := clampf(pantalla.y - 175.0, 380.0, 640.0)
	var cancha := Cancha.new()
	cancha.custom_minimum_size = Vector2(alto * 0.95, alto)
	dos.add_child(cancha)
	var lugares: Array = Juego.tacticas.formacion(datos.equipo_tuyo.plan.formacion).lugares
	for i in _en_cancha.size():
		var e: Dictionary = _en_cancha[i]
		var lugar: Array = _lugar_de(lugares, str(e.rol), i)
		var d := {"tipo": "lugar", "i": i, "id": str(e.j.id), "j": e.j, "rol": e.rol, "pen": e.pen,
			"energia": _energia_en(e, minuto), "lesion": 0}
		d["elegida"] = _es_ficha_elegida(d)
		var f := Ficha.new()
		f.configurar(d, self)
		cancha.add_child(f)
		cancha.posiciones.append([lugar[1], lugar[2]])
	cancha._ubicar.call_deferred()
	# Derecha: el banco, de a 3 por fila (los lesionados, apagados).
	var t := Estilo.tarjeta(dos, "SUPLENTES", Callable(), false, Estilo.AZUL, 16)
	t[0].size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t[0].size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var grilla := GridContainer.new()
	grilla.columns = 4
	grilla.add_theme_constant_override("h_separation", 10)
	grilla.add_theme_constant_override("v_separation", 10)
	t[1].add_child(grilla)
	var banco := _banco()
	for j in banco:
		var lesion: int = maxi(1, Juego.tacticas.lesion(j)) if Juego.tacticas.lesionado(j) else 0
		var d := {"tipo": "banco", "i": -1, "id": str(j.id), "j": j, "rol": Juego.tacticas.puesto_de(j), "pen": 0.0,
			"energia": Juego.tacticas.energia(j), "lesion": lesion}
		d["elegida"] = _es_ficha_elegida(d)
		var f := Ficha.new()
		f.configurar(d, self)
		f.custom_minimum_size = Vector2(140, 92)
		if lesion > 0:
			f.modulate = Color(1, 1, 1, 0.45)
		grilla.add_child(f)
	if banco.is_empty():
		t[1].add_child(Estilo.texto("No quedan suplentes.", 18, Estilo.TEXTO_CLARO))
	# Los que ya salieron (no pueden volver a entrar).
	if not _salieron.is_empty():
		var salidos := " · ".join(_salieron.map(func(e): return "%s %d'" % [_apellido(e.j), int(e.salio)]))
		var ls := Estilo.texto("Salieron: " + salidos, 15, Estilo.GRIS)
		ls.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		t[1].add_child(ls)


const Ficha = preload("res://scripts/ficha_tactica.gd")
const Cancha = preload("res://scripts/cancha_tactica.gd")
## La ficha tocada primero en la pantalla de cambios (toca otra para cambiar).
var _ficha_elegida: Dictionary = {}


func _es_ficha_elegida(d: Dictionary) -> bool:
	return not _ficha_elegida.is_empty() and _ficha_elegida.tipo == d.tipo and str(_ficha_elegida.id) == str(d.id)


func _lugar_de(lugares: Array, rol: String, i: int) -> Array:
	if i < lugares.size() and lugares[i][0] == rol:
		return lugares[i]
	for lg in lugares:
		if lg[0] == rol:
			return lg
	return ["MC", 0.5, 0.5]


## Soltaste una ficha arrastrada sobre otra (lo llama scripts/ficha_tactica.gd).
## Suplente sobre titular (o al revés) = cambio.
func soltar(origen: Dictionary, destino: Dictionary) -> void:
	_ficha_elegida = {}
	var sale := -1
	var entra := ""
	if origen.tipo == "banco" and destino.tipo == "lugar":
		sale = int(destino.i)
		entra = str(origen.id)
	elif origen.tipo == "lugar" and destino.tipo == "banco":
		sale = int(origen.i)
		entra = str(destino.id)
	if sale >= 0 and TT.CAMBIOS_MAXIMOS - _cambios_hechos > 0:
		for j in _banco():
			if str(j.id) == entra and not Juego.tacticas.lesionado(j):
				_cambiar(sale, j)
				_actualizar()
				break
	_rehacer_cambios()


## Toque en una ficha: la elige; tocar después una del otro lado hace el cambio.
func tocar(d: Dictionary) -> void:
	if _ficha_elegida.is_empty() or _es_ficha_elegida(d):
		_ficha_elegida = {} if _es_ficha_elegida(d) else d
		_rehacer_cambios()
	elif _ficha_elegida.tipo == d.tipo:
		_ficha_elegida = d
		_rehacer_cambios()
	else:
		soltar(_ficha_elegida, d)


## Fila de un jugador: número, puesto, nombre, media y energía.
func _fila_jugador(j: Dictionary, rol: String, energia: float, i: int, resaltar: bool,
		al_tocar: Callable, lesionado := false) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	var num := Estilo.texto(str(int(j.get("dorsal", 0))), 18, DORADO, true)
	num.custom_minimum_size = Vector2(30, 0)
	num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h.add_child(num)
	h.add_child(Estilo.chip_puesto(rol if rol != "" else Juego.tacticas.puesto_de(j), 14, 48))
	var nombre := Estilo.texto(str(j.nombre), 18, Color.WHITE if not lesionado else Estilo.GRIS)
	nombre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nombre.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	h.add_child(nombre)
	h.add_child(Estilo.chip_media(int(j.media), 15, 38))
	if lesionado:
		h.add_child(Estilo.chip("LESIONADO", Estilo.ROJO, 13, true))
	else:
		var color := Estilo.VERDE if energia >= 75.0 else (Estilo.AMARILLO if energia >= 55.0 else Estilo.ROJO)
		var barra := Estilo.barra(clampf(energia, 0.0, 100.0), 100.0, color, 10)
		barra.custom_minimum_size = Vector2(70, 10)
		barra.size_flags_horizontal = Control.SIZE_SHRINK_END
		h.add_child(barra)
		var pct := Estilo.texto("%d%%" % roundi(clampf(energia, 0.0, 100.0)), 15, color, true)
		pct.custom_minimum_size = Vector2(44, 0)
		pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		h.add_child(pct)
	return Estilo.fila(h, i, resaltar, al_tocar, 34)
