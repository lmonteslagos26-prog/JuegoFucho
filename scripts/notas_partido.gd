extends Control
## PANTALLA DE NOTAS: después de cada partido, los jugadores de los dos
## equipos con su nota (de 3 a 10), una pelota por gol, un botín por
## asistencia y una estrella para la figura del partido.
## Los íconos se dibujan con código (la letra del juego no trae emojis).
## Al tocar en cualquier parte ("Toca para continuar") avisa con "cerrada"
## y se borra sola.

signal cerrada

const Escudo = preload("res://scripts/escudo.gd")
const Cal = preload("res://datos/calendario.gd")
const Estilo = preload("res://scripts/estilo.gd")
const DORADO := Color(0.961, 0.773, 0.259)
const ORDEN := {"POR": 0, "DEF": 1, "MED": 2, "DEL": 3}

var _abierta_t := 0
var _toque_desde := Vector2.ZERO
var _cerrando := false


## r: el resultado de Juego.jugar_partido_rapido() (con notas_local y notas_visita).
func mostrar(r: Dictionary) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var fondo := ColorRect.new()
	fondo.color = Estilo.FONDO_PANTALLA
	fondo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(fondo)
	var margen := MarginContainer.new()
	margen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for lado in ["left", "right", "top", "bottom"]:
		margen.add_theme_constant_override("margin_" + lado, 10 if lado in ["top", "bottom"] else 16)
	add_child(margen)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	margen.add_child(col)

	var local: bool = r.local
	var club_l: String = Juego.nombre_club if local else str(r.rival)
	var club_v: String = str(r.rival) if local else Juego.nombre_club
	var gl: int = r.goles_tuyos if local else r.goles_rival
	var gv: int = r.goles_rival if local else r.goles_tuyos

	var info := str(r.get("competicion", ""))
	if int(r.get("dia", 0)) > 0:
		info += "  ·  " + Cal.texto(int(r.dia), false)
	col.add_child(_etiqueta(info, 20, Color(0.7, 0.74, 0.8), HORIZONTAL_ALIGNMENT_CENTER))
	# Marcador con los dos escudos.
	var fila := HBoxContainer.new()
	fila.alignment = BoxContainer.ALIGNMENT_CENTER
	fila.add_theme_constant_override("separation", 14)
	col.add_child(fila)
	fila.add_child(_escudo(club_l))
	var marcador := _etiqueta("%d - %d" % [gl, gv], 40, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	marcador.custom_minimum_size = Vector2(150, 0)
	fila.add_child(marcador)
	fila.add_child(_escudo(club_v))
	if str(r.get("extra", "")) != "":
		col.add_child(_etiqueta(str(r.extra), 20, Color(0.8, 0.82, 0.86), HORIZONTAL_ALIGNMENT_CENTER))

	var notas_l: Array = r.get("notas_local", [])
	var notas_v: Array = r.get("notas_visita", [])
	# La figura del partido, arriba de todo.
	for n in notas_l + notas_v:
		if n.get("figura", false):
			var banda := HBoxContainer.new()
			banda.alignment = BoxContainer.ALIGNMENT_CENTER
			banda.add_theme_constant_override("separation", 8)
			var estrella := Iconos.new()
			estrella.figura = true
			banda.add_child(estrella)
			banda.add_child(_etiqueta("Figura: %s (%s)" % [n.nombre, club_l if n in notas_l else club_v],
				22, DORADO, HORIZONTAL_ALIGNMENT_CENTER))
			col.add_child(banda)

	# Los dos equipos, uno al lado del otro; cada uno en dos columnas para
	# que se vean todos los jugadores sin desplazar.
	var equipos := HBoxContainer.new()
	equipos.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	equipos.size_flags_vertical = Control.SIZE_EXPAND_FILL
	equipos.add_theme_constant_override("separation", 12)
	col.add_child(equipos)
	equipos.add_child(_equipo(club_l, notas_l))
	equipos.add_child(_equipo(club_v, notas_v))

	col.add_child(_leyenda())
	# "Toca para continuar" parpadeando: se cierra tocando en cualquier parte.
	var seguir := _etiqueta("Toca para continuar", 24, DORADO, HORIZONTAL_ALIGNMENT_CENTER)
	seguir.custom_minimum_size = Vector2(0, 36)
	seguir.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	col.add_child(seguir)
	var parpadeo := create_tween().set_loops()
	parpadeo.tween_property(seguir, "modulate:a", 0.25, 0.6)
	parpadeo.tween_property(seguir, "modulate:a", 1.0, 0.6)
	_abierta_t = Time.get_ticks_msec()


## Un toque (o clic) en cualquier parte cierra; arrastrar para mirar la
## lista no cierra. Los primeros 0,6 s no cuenta (el toque que terminó el
## partido no la cierra de golpe).
func _input(event: InputEvent) -> void:
	var apretado := false
	var pos := Vector2.ZERO
	if event is InputEventScreenTouch:
		apretado = event.pressed
		pos = event.position
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		apretado = event.pressed
		pos = event.position
	else:
		return
	if apretado:
		_toque_desde = pos
		return
	if _cerrando or Time.get_ticks_msec() - _abierta_t < 600 or pos.distance_to(_toque_desde) > 24.0:
		return
	_cerrando = true
	get_viewport().set_input_as_handled()
	cerrada.emit()
	queue_free()


func _escudo(club: String) -> Control:
	var e := Escudo.new()
	e.configurar(Juego.datos_club(club))
	e.custom_minimum_size = Vector2(44, 52)
	return e


func _etiqueta(texto: String, tam: int, color: Color, alinear := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = texto
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = alinear
	return l


## Una columna: el nombre del club, los titulares (portero, defensas, medios,
## delanteros) y los que entraron desde el banco.
func _equipo(club: String, notas: Array) -> Control:
	var color_club := Color(str(Juego.datos_club(club).get("color", "#FFFFFF"))).lightened(0.25)
	var t := Estilo.tarjeta(null, club.to_upper(), Callable(), false, color_club, 18)
	t[0].size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t[2].horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var caja: VBoxContainer = t[1]
	caja.add_theme_constant_override("separation", 4)
	var titulares := []
	var cambios := []
	for i in notas.size():
		(cambios if notas[i].get("suplente", false) else titulares).append([notas[i], i])
	titulares.sort_custom(func(a, b):
		var oa: int = ORDEN.get(a[0].grupo, 4)
		var ob: int = ORDEN.get(b[0].grupo, 4)
		return oa < ob or (oa == ob and a[1] < b[1]))
	caja.add_child(_grilla(titulares))
	if not cambios.is_empty():
		caja.add_child(_etiqueta("Entraron", 15, Color(0.6, 0.64, 0.7), HORIZONTAL_ALIGNMENT_CENTER))
		caja.add_child(_grilla(cambios))
	return t[0]


## Jugadores en dos columnas (llenando de arriba abajo, columna por columna).
func _grilla(lista: Array) -> GridContainer:
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 6)
	g.add_theme_constant_override("v_separation", 3)
	var mitad := ceili(lista.size() / 2.0)
	for k in mitad:
		for c in 2:
			var i := k + c * mitad
			if i < lista.size():
				var f := _fila(lista[i][0])
				f.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				g.add_child(f)
			else:
				g.add_child(Control.new())
	return g


func _fila(n: Dictionary) -> Control:
	var panel := PanelContainer.new()
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = Color(Estilo.DORADO, 0.2) if n.get("figura", false) else Estilo.FONDO_FILA
	estilo.set_corner_radius_all(8)
	estilo.content_margin_left = 6
	estilo.content_margin_right = 6
	estilo.content_margin_top = 2
	estilo.content_margin_bottom = 2
	panel.add_theme_stylebox_override("panel", estilo)
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 8)
	panel.add_child(fila)
	var nota := Nota.new()
	nota.valor = float(n.nota)
	fila.add_child(nota)
	var nombre := _etiqueta(str(n.nombre), 17,
		Color(0.8, 0.83, 0.87) if n.get("suplente", false) else Color(0.95, 0.96, 0.97))
	nombre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nombre.clip_text = true
	nombre.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	nombre.custom_minimum_size = Vector2(60, 0)
	fila.add_child(nombre)
	if int(n.goles) + int(n.asistencias) > 0 or n.get("figura", false):
		var iconos := Iconos.new()
		iconos.goles = int(n.goles)
		iconos.asistencias = int(n.asistencias)
		iconos.figura = n.get("figura", false)
		fila.add_child(iconos)
	return panel


func _leyenda() -> Control:
	var fila := HBoxContainer.new()
	fila.alignment = BoxContainer.ALIGNMENT_CENTER
	fila.add_theme_constant_override("separation", 6)
	for par in [[1, 0, false, "Gol"], [0, 1, false, "Asistencia"], [0, 0, true, "Figura"]]:
		var i := Iconos.new()
		i.goles = par[0]
		i.asistencias = par[1]
		i.figura = par[2]
		fila.add_child(i)
		var l := _etiqueta(par[3] + "   ", 18, Color(0.7, 0.74, 0.8))
		fila.add_child(l)
	return fila


## La nota en un rectángulo de color.
class Nota extends Control:
	var valor := 6.0

	func _init() -> void:
		custom_minimum_size = Vector2(46, 28)

	## Color de la nota, como en las webs de estadísticas.
	static func color_nota(v: float) -> Color:
		if v >= 9.0:
			return Color(0.2, 0.45, 0.95)
		if v >= 8.0:
			return Color(0.1, 0.65, 0.85)
		if v >= 7.0:
			return Color(0.2, 0.68, 0.35)
		if v >= 6.5:
			return Color(0.72, 0.72, 0.18)
		if v >= 6.0:
			return Color(0.93, 0.56, 0.15)
		return Color(0.86, 0.27, 0.23)

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var caja := StyleBoxFlat.new()
		caja.bg_color = color_nota(valor)
		caja.set_corner_radius_all(7)
		draw_style_box(caja, r)
		var fuente := get_theme_default_font()
		var texto := "%.1f" % valor
		var tam := 18
		var ancho := fuente.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x
		var alto := fuente.get_ascent(tam) - fuente.get_descent(tam)
		draw_string(fuente, Vector2((size.x - ancho) / 2.0, (size.y + alto) / 2.0), texto,
			HORIZONTAL_ALIGNMENT_LEFT, -1, tam, Color.WHITE)


## Pelotas (goles), botines (asistencias) y la estrella (figura), dibujados.
class Iconos extends Control:
	const LADO := 24.0
	const SEP := 3.0
	var goles := 0
	var asistencias := 0
	var figura := false

	func _ready() -> void:
		var n := goles + asistencias + (1 if figura else 0)
		custom_minimum_size = Vector2(n * LADO + maxi(0, n - 1) * SEP, LADO)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER

	func _draw() -> void:
		var x := 0.0
		var c := Vector2(LADO / 2.0, size.y / 2.0)
		for i in goles:
			_pelota(Vector2(x, 0) + c, LADO * 0.45)
			x += LADO + SEP
		for i in asistencias:
			_botin(Vector2(x, 0) + c, LADO)
			x += LADO + SEP
		if figura:
			_estrella(Vector2(x, 0) + c, LADO * 0.5)

	func _pelota(c: Vector2, r: float) -> void:
		var negro := Color(0.1, 0.1, 0.12)
		draw_circle(c, r, Color.WHITE)
		var circulo := _poligono(c, r, 32, 0.0)
		# Pentágono del centro, costuras y medios pentágonos en el borde.
		draw_colored_polygon(_poligono(c, r * 0.3, 5, -PI / 2.0), negro)
		for k in 5:
			var a := -PI / 2.0 + k * TAU / 5.0
			var dir := Vector2(cos(a), sin(a))
			draw_line(c + dir * r * 0.3, c + dir * r * 0.8, negro, 1.2, true)
			var borde := _poligono(c + dir * r * 1.02, r * 0.26, 5, a + PI / 2.0)
			for parte in Geometry2D.intersect_polygons(borde, circulo):
				draw_colored_polygon(parte, negro)
		draw_arc(c, r, 0, TAU, 32, negro, 1.4, true)

	func _poligono(c: Vector2, r: float, lados: int, giro: float) -> PackedVector2Array:
		var puntos := PackedVector2Array()
		for k in lados:
			var a := giro + k * TAU / lados
			puntos.append(c + Vector2(cos(a), sin(a)) * r)
		return puntos

	func _botin(c: Vector2, lado: float) -> void:
		# Botín de perfil (punta a la derecha) con tapones.
		var s := lado / 24.0
		var o := c - Vector2(12, 12) * s
		var puntos := PackedVector2Array([Vector2(3, 4), Vector2(10, 4), Vector2(11, 10),
			Vector2(16, 12), Vector2(21, 14), Vector2(23, 17), Vector2(22, 19),
			Vector2(3, 19), Vector2(1.5, 15), Vector2(2.5, 9)])
		for k in puntos.size():
			puntos[k] = o + puntos[k] * s
		draw_colored_polygon(puntos, Color(0.96, 0.6, 0.12))
		var borde := puntos.duplicate()
		borde.append(puntos[0])
		draw_polyline(borde, Color(0.1, 0.1, 0.12), 1.4, true)
		# Raya y cordones.
		draw_line(o + Vector2(6, 17) * s, o + Vector2(13, 12) * s, Color.WHITE, 2.0 * s, true)
		for k in 3:
			var p := o + Vector2(11.5 + k * 2.2, 11 + k * 0.8) * s
			draw_line(p, p + Vector2(0.6, -1.8) * s, Color(0.1, 0.1, 0.12), 1.2, true)
		# Tapones.
		for xt in [4.5, 9.0, 15.0, 20.0]:
			draw_rect(Rect2(o + Vector2(xt - 1.1, 19) * s, Vector2(2.2, 2.6) * s), Color(0.15, 0.15, 0.17))

	func _estrella(c: Vector2, r: float) -> void:
		var puntos := PackedVector2Array()
		for k in 10:
			var a := -PI / 2.0 + k * PI / 5.0
			puntos.append(c + Vector2(cos(a), sin(a)) * (r if k % 2 == 0 else r * 0.45))
		draw_colored_polygon(puntos, Color(0.961, 0.773, 0.259))
		var borde := puntos.duplicate()
		borde.append(puntos[0])
		draw_polyline(borde, Color(0.55, 0.38, 0.05), 1.2, true)
