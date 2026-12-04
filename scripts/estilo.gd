extends RefCounted
## Estilo común de todo el juego (el del tablero de Inicio): tarjetas con una
## franja de título arriba y un panel de contraste debajo, texto claro y
## acentos de color (verde/amarillo/rojo, chips de puesto, notas, etc.).
## Todas las pantallas lo usan para que el juego se vea parejo.

const VERDE := Color(0.18, 0.8, 0.443)
const ROJO := Color(0.94, 0.36, 0.33)
const AZUL := Color(0.35, 0.64, 0.98)
const AMARILLO := Color(0.98, 0.8, 0.25)
const NARANJA := Color(0.97, 0.56, 0.22)
const MORADO := Color(0.68, 0.55, 1.0)
const DORADO := Color(0.961, 0.773, 0.259)
const GRIS := Color(0.62, 0.68, 0.76)
const TEXTO_CLARO := Color(0.86, 0.9, 0.95)
const OSCURO := Color(0.05, 0.08, 0.12)
const FONDO_PANTALLA := Color(0.059, 0.106, 0.176)
const FONDO_TARJETA := Color(0.102, 0.165, 0.259)
const FONDO_FRANJA := Color(0.149, 0.235, 0.361)
const FONDO_FILA := Color(1, 1, 1, 0.05)

## Color de cada puesto (chips DEF/MED/DEL como en Inicio).
const COLOR_PUESTO := {"POR": Color(0.98, 0.72, 0.25), "DEF": Color(0.35, 0.64, 0.98),
	"MED": Color(0.18, 0.8, 0.443), "DEL": Color(0.94, 0.42, 0.38)}


static func caja(color: Color, radio: int, arriba := true, abajo := true) -> StyleBoxFlat:
	var e := StyleBoxFlat.new()
	e.bg_color = color
	e.corner_radius_top_left = radio if arriba else 0
	e.corner_radius_top_right = radio if arriba else 0
	e.corner_radius_bottom_left = radio if abajo else 0
	e.corner_radius_bottom_right = radio if abajo else 0
	return e


static func texto(t: String, tam: int, color: Color = Color.WHITE, negrita := false) -> Label:
	var l := Label.new()
	l.text = t
	if negrita:
		l.theme_type_variation = &"TextoTitulo"
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", color)
	return l


## Pastilla de color con texto. "relleno": fondo del color y letra oscura.
static func chip(t: String, color: Color, tam: int = 15, relleno := false) -> PanelContainer:
	var p := PanelContainer.new()
	var e := caja(color if relleno else Color(color, 0.18), 6)
	e.content_margin_left = 7
	e.content_margin_right = 7
	e.content_margin_top = 1
	e.content_margin_bottom = 1
	p.add_theme_stylebox_override("panel", e)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var l := texto(t, tam, OSCURO if relleno else color, true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.add_child(l)
	return p


## Grupo del puesto: "DFC" -> "DEF", "POR" -> "POR"...
static func grupo_puesto(pos: String) -> String:
	if COLOR_PUESTO.has(pos):
		return pos
	match pos:
		"DFC", "LD", "LI", "CAD", "CAI":
			return "DEF"
		"MCD", "MC", "MCO", "MD", "MI":
			return "MED"
	return "DEL"


static func chip_puesto(pos: String, tam: int = 15, ancho := 0) -> PanelContainer:
	var ch := chip(pos, COLOR_PUESTO[grupo_puesto(pos)], tam, true)
	if ancho > 0:
		ch.custom_minimum_size = Vector2(ancho, 0)
	return ch


## Color de una media o atributo (como en las cartas).
static func color_media(v: float) -> Color:
	if v >= 85:
		return Color(0.25, 0.85, 0.95)
	if v >= 80:
		return VERDE
	if v >= 70:
		return AMARILLO
	if v >= 60:
		return NARANJA
	return ROJO


## Media en una pastilla rellena de su color.
static func chip_media(v: int, tam: int = 16, ancho := 40) -> PanelContainer:
	var ch := chip(str(v), color_media(v), tam, true)
	ch.custom_minimum_size = Vector2(ancho, 0)
	return ch


## Tarjeta con franja de título (como las de Inicio). Si "al_tocar" es
## válido, la franja lleva "»" y tocarla lo llama. Devuelve
## [tarjeta, cuerpo, etiqueta, fila_de_la_franja].
static func tarjeta(padre: Control, titulo: String, al_tocar: Callable = Callable(), estirar := false,
		acento: Color = VERDE, tam_titulo := 17) -> Array:
	var t := VBoxContainer.new()
	t.add_theme_constant_override("separation", 0)
	if estirar:
		t.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if padre != null:
		padre.add_child(t)
	var franja := PanelContainer.new()
	var ef := caja(FONDO_FRANJA, 12, true, false)
	ef.content_margin_left = 14
	ef.content_margin_right = 12
	ef.content_margin_top = 5
	ef.content_margin_bottom = 5
	ef.border_width_bottom = 2
	ef.border_color = Color(acento, 0.6)
	franja.add_theme_stylebox_override("panel", ef)
	t.add_child(franja)
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 8)
	franja.add_child(fila)
	var etiqueta := texto(titulo, tam_titulo, Color.WHITE, true)
	etiqueta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	etiqueta.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	fila.add_child(etiqueta)
	if al_tocar.is_valid():
		fila.add_child(texto("»", tam_titulo + 1, acento, true))
		franja.mouse_filter = Control.MOUSE_FILTER_STOP
		franja.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		franja.gui_input.connect(func(ev: InputEvent) -> void:
			if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and not ev.pressed:
				al_tocar.call())
	var cuerpo_panel := PanelContainer.new()
	var ec := caja(FONDO_TARJETA, 12, false, true)
	ec.content_margin_left = 14
	ec.content_margin_right = 14
	ec.content_margin_top = 9
	ec.content_margin_bottom = 10
	cuerpo_panel.add_theme_stylebox_override("panel", ec)
	cuerpo_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cuerpo_panel.clip_contents = true
	t.add_child(cuerpo_panel)
	var cuerpo := VBoxContainer.new()
	cuerpo.add_theme_constant_override("separation", 6)
	cuerpo_panel.add_child(cuerpo)
	return [t, cuerpo, etiqueta, fila]


## Panel de una fila de lista: franjas alternadas; la de tu club, dorada.
static func panel_fila(i: int, resaltar := false, alto := 34) -> PanelContainer:
	var p := PanelContainer.new()
	var color := Color(DORADO, 0.16) if resaltar else (FONDO_FILA if i % 2 == 0 else Color(0, 0, 0, 0))
	var e := caja(color, 6)
	e.content_margin_left = 8
	e.content_margin_right = 8
	e.content_margin_top = 2
	e.content_margin_bottom = 2
	if resaltar:
		e.border_width_left = 4
		e.border_color = DORADO
	p.add_theme_stylebox_override("panel", e)
	p.custom_minimum_size = Vector2(0, alto)
	return p


## Barra vertical de color antes de un título de pantalla.
static func marca(color: Color = VERDE, alto := 36) -> ColorRect:
	var r := ColorRect.new()
	r.color = color
	r.custom_minimum_size = Vector2(6, alto)
	r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return r


## Pantalla completa (vitrina, carrera, noticias...): fondo, márgenes y
## encabezado con "Volver" y el título. Devuelve [pantalla, columna, encabezado].
## Sin "al_volver", el botón Volver cierra la pantalla; con con_volver = false no hay botón.
static func pantalla(padre: Node, titulo: String, al_volver: Callable = Callable(), nombre := "", con_volver := true) -> Array:
	var p := ColorRect.new()
	if nombre != "":
		p.name = nombre
	p.color = FONDO_PANTALLA
	p.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	padre.add_child(p)
	var margen := MarginContainer.new()
	margen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margen.add_theme_constant_override("margin_left", 36)
	margen.add_theme_constant_override("margin_right", 36)
	margen.add_theme_constant_override("margin_top", 18)
	margen.add_theme_constant_override("margin_bottom", 20)
	p.add_child(margen)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	margen.add_child(col)
	if con_volver and not al_volver.is_valid():
		al_volver = p.queue_free
	var arriba := encabezado(titulo, al_volver if con_volver else Callable())
	col.add_child(arriba)
	# Todo lo de abajo del encabezado se desplaza si no cabe (nunca se corta).
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	var dentro := VBoxContainer.new()
	dentro.add_theme_constant_override("separation", 14)
	dentro.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dentro.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(dentro)
	return [p, dentro, arriba, scroll]


## Capa oscura encima de todo con el contenido centrado; si el contenido no
## cabe, se desplaza. Devuelve [fondo, centro].
static func capa(padre: Control, oscuridad := 0.78) -> Array:
	var fondo := ColorRect.new()
	fondo.color = Color(0, 0, 0, oscuridad)
	fondo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fondo.mouse_filter = Control.MOUSE_FILTER_STOP
	padre.add_child(fondo)
	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	fondo.add_child(scroll)
	var margen := MarginContainer.new()
	margen.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margen.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for lado in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		margen.add_theme_constant_override(lado, 12)
	scroll.add_child(margen)
	var centro := CenterContainer.new()
	margen.add_child(centro)
	return [fondo, centro]


## Fila de encabezado: botón Volver, marca verde y título grande.
static func encabezado(titulo: String, al_volver: Callable = Callable()) -> HBoxContainer:
	var arriba := HBoxContainer.new()
	arriba.add_theme_constant_override("separation", 14)
	if al_volver.is_valid():
		arriba.add_child(boton_volver(al_volver))
	arriba.add_child(marca(VERDE, 38))
	var t := texto(titulo, 34, Color.WHITE, true)
	t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	arriba.add_child(t)
	return arriba


## Botón "Volver" con una flecha dibujada (la letra no trae ◀).
static func boton_volver(al_tocar: Callable) -> Button:
	var b := Button.new()
	b.text = "     Volver"
	b.custom_minimum_size = Vector2(150, 60)
	b.add_theme_font_size_override("font_size", 24)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(al_tocar)
	b.draw.connect(func():
		var c := Vector2(26, b.size.y / 2.0)
		b.draw_colored_polygon(PackedVector2Array([c + Vector2(-8, 0), c + Vector2(6, -10), c + Vector2(6, 10)]), VERDE))
	return b


## Recuadro de estadística: número grande de color y su nombre abajo.
static func dato(valor: String, nombre: String, color: Color = Color.WHITE, tam := 30) -> PanelContainer:
	var p := PanelContainer.new()
	var e := caja(FONDO_TARJETA, 10)
	e.border_width_top = 3
	e.border_color = Color(color, 0.8) if color != Color.WHITE else Color(VERDE, 0.5)
	e.content_margin_top = 6
	e.content_margin_bottom = 6
	p.add_theme_stylebox_override("panel", e)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	p.add_child(v)
	var n := texto(valor, tam, color, true)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(n)
	var l := texto(nombre, 15, TEXTO_CLARO)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l)
	return p


## Envuelve una fila (HBox) en su panel de franjas; si "al_tocar" es válido
## la fila entera es un botón. Devuelve el nodo para agregar a la lista.
static func fila(contenido: HBoxContainer, i: int, resaltar := false, al_tocar: Callable = Callable(), alto := 36) -> Control:
	var panel := panel_fila(i, resaltar, alto)
	contenido.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	panel.add_child(contenido)
	if not al_tocar.is_valid():
		return panel
	var b := Button.new()
	b.flat = true
	b.custom_minimum_size = Vector2(0, alto)
	b.pressed.connect(al_tocar)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for hijo in contenido.get_children():
		hijo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	contenido.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(panel)
	return b


## Barra de progreso redondeada de un color.
static func barra(valor: float, maximo: float, color: Color, alto := 16) -> ProgressBar:
	var b := ProgressBar.new()
	b.max_value = maximo
	b.value = valor
	b.show_percentage = false
	b.custom_minimum_size = Vector2(0, alto)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var lleno := caja(color, alto / 2)
	b.add_theme_stylebox_override("fill", lleno)
	b.add_theme_stylebox_override("background", caja(Color(1, 1, 1, 0.12), alto / 2))
	return b


## Cabecera de columnas para poner dentro de la franja de una tarjeta
## (reemplaza el título). "anchos": 0 = se estira.
static func cabecera_en_franja(t: Array, textos: Array, anchos: Array, tam := 15) -> HBoxContainer:
	var fila_franja: HBoxContainer = t[3]
	t[2].queue_free()
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for i in textos.size():
		var l := texto(str(textos[i]), tam, TEXTO_CLARO, true)
		if anchos[i] == 0:
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		else:
			l.custom_minimum_size = Vector2(anchos[i], 0)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		h.add_child(l)
	# Huecos para que las columnas calcen con las filas de abajo.
	for lado in [[0, 8], [-1, 10]]:
		var hueco := Control.new()
		hueco.custom_minimum_size = Vector2(lado[1], 0)
		h.add_child(hueco)
		if lado[0] == 0:
			h.move_child(hueco, 0)
	fila_franja.add_child(h)
	fila_franja.move_child(h, 0)
	return h
