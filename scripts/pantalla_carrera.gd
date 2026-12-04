extends RefCounted
## Pantallas de tu carrera de mánager (se abren encima del hub o del
## resumen de la temporada): tus estadísticas, los titulares de la prensa y
## las ofertas de trabajo (o el despido).

const Escudo = preload("res://scripts/escudo.gd")
const Cal = preload("res://datos/calendario.gd")
const IconoReto = preload("res://scripts/icono_reto.gd")
const DORADO := Color(0.961, 0.773, 0.259)
const FONDO := Color(0.059, 0.106, 0.176)
const SUAVE := Color(0.75, 0.78, 0.82)
const VERDE := Color(0.45, 0.85, 0.5)
const ROJO := Color(0.95, 0.45, 0.4)
const AMARILLO := Color(0.95, 0.8, 0.35)
const COLOR_TIPO := {"oro": DORADO, "bueno": VERDE, "malo": ROJO, "neutro": Color(0.9, 0.92, 0.95)}


## Barra de 0 a 100 con su título y el número (confianza, fama).
class Barra extends Control:
	var valor := 50.0
	var color := Color.WHITE

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r, Color(1, 1, 1, 0.1))
		var lleno := Rect2(Vector2.ZERO, Vector2(size.x * clampf(valor / 100.0, 0.0, 1.0), size.y))
		draw_rect(lleno, color)
		# Marcas cada 25%.
		for i in range(1, 4):
			var x := size.x * i / 4.0
			draw_line(Vector2(x, 0), Vector2(x, size.y), Color(0, 0, 0, 0.35), 2.0)


static func color_confianza(v: float) -> Color:
	if v < 30.0:
		return ROJO
	if v < 55.0:
		return AMARILLO
	return VERDE


static func barra(titulo: String, valor: float, color: Color, tam: int = 22) -> VBoxContainer:
	var caja := VBoxContainer.new()
	caja.add_theme_constant_override("separation", 6)
	var fila := HBoxContainer.new()
	caja.add_child(fila)
	var t := etiqueta(titulo, tam, SUAVE)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fila.add_child(t)
	var numero := etiqueta("%d%%" % roundi(valor), tam, color)
	numero.autowrap_mode = TextServer.AUTOWRAP_OFF
	fila.add_child(numero)
	var b := Barra.new()
	b.valor = valor
	b.color = color
	b.custom_minimum_size = Vector2(0, 14)
	caja.add_child(b)
	return caja


static func etiqueta(texto: String, tam: int, color: Color = Color.WHITE) -> Label:
	var l := Label.new()
	l.text = texto
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


## Pantalla completa vacía con un título arriba (y "Volver" si se puede).
## Devuelve [pantalla, columna].
static func _pantalla(padre: Node, titulo: String, con_volver: bool = true) -> Array:
	var pantalla := ColorRect.new()
	pantalla.color = FONDO
	pantalla.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pantalla.mouse_filter = Control.MOUSE_FILTER_STOP
	padre.add_child(pantalla)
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
	if con_volver:
		var volver := Button.new()
		volver.text = "Volver"
		volver.custom_minimum_size = Vector2(140, 64)
		volver.pressed.connect(pantalla.queue_free)
		arriba.add_child(volver)
	var t := etiqueta(titulo, 34, DORADO)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if not con_volver:
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	arriba.add_child(t)
	return [pantalla, col]


static func _tarjeta(padre: Control, separacion: int = 10) -> VBoxContainer:
	var panel := PanelContainer.new()
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = Color(0.1, 0.16, 0.25)
	estilo.set_corner_radius_all(16)
	estilo.set_content_margin_all(18)
	panel.add_theme_stylebox_override("panel", estilo)
	padre.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", separacion)
	panel.add_child(col)
	return col


# ================================================================ ESTADÍSTICAS

static func estadisticas(padre: Node) -> void:
	var c = Juego.carrera
	var p := _pantalla(padre, "Tu carrera")
	var col: VBoxContainer = p[1]
	col.add_child(etiqueta("Mánager de %s  ·  Temporada %d" % [Juego.nombre_club, Juego.temporada], 24, Color.WHITE))
	var barras := HBoxContainer.new()
	barras.add_theme_constant_override("separation", 24)
	col.add_child(barras)
	var b1 := barra("Fama", c.fama, DORADO, 20)
	b1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	barras.add_child(b1)
	var b2 := barra("Directiva" if not c.eres_dueno() else "Eres el dueño", c.confianza if not c.eres_dueno() else 100.0,
		color_confianza(c.confianza) if not c.eres_dueno() else VERDE, 20)
	b2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	barras.add_child(b2)

	var t: Dictionary = c.totales()
	var titulos := 0
	for x in Juego.trofeos_manager():
		titulos += int(x[1])
	var ascensos := Juego.palmares.filter(func(x): return str(x.get("titulo", "")).begins_with("Ascenso")).size()
	var porcentaje := roundi(100.0 * t.g / t.pj) if t.pj > 0 else 0
	var dg: int = t.gf - t.gc
	var datos := [[t.pj, "Partidos"], [t.g, "Ganados"], [t.e, "Empatados"],
		[t.p, "Perdidos"], ["%d%%" % porcentaje, "Victorias"], [titulos, "Títulos"],
		[t.gf, "Goles a favor"], [t.gc, "Goles en contra"], [("+%d" % dg) if dg > 0 else str(dg), "Diferencia"],
		[Juego.temporada, "Temporadas"], [ascensos, "Ascensos"], [c.despidos, "Despidos"]]
	var rejilla := GridContainer.new()
	rejilla.columns = 6
	rejilla.add_theme_constant_override("h_separation", 10)
	rejilla.add_theme_constant_override("v_separation", 10)
	col.add_child(rejilla)
	for i in datos.size():
		var caja := _tarjeta(rejilla, 0)
		caja.get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var color := Color.WHITE
		if datos[i][1] == "Títulos" and int(datos[i][0]) > 0:
			color = DORADO
		var n := etiqueta(str(datos[i][0]), 34, color)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caja.add_child(n)
		var e := etiqueta(datos[i][1], 18, SUAVE)
		e.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caja.add_child(e)

	var desplazar := ScrollContainer.new()
	desplazar.size_flags_vertical = Control.SIZE_EXPAND_FILL
	desplazar.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(desplazar)
	var lista := VBoxContainer.new()
	lista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lista.add_theme_constant_override("separation", 16)
	desplazar.add_child(lista)

	var rec := _tarjeta(lista, 6)
	rec.add_child(etiqueta("RÉCORDS", 20, DORADO))
	var mv: Dictionary = c.mejor_victoria
	rec.add_child(etiqueta("Mejor victoria: " + ("%d-%d a %s (%s)" % [mv.gf, mv.gc, mv.rival, _temp(int(mv.temporada))]
		if not mv.is_empty() else "todavía ninguna"), 21))
	var pd: Dictionary = c.peor_derrota
	rec.add_child(etiqueta("Peor derrota: " + ("%d-%d con %s (%s)" % [pd.gf, pd.gc, pd.rival, _temp(int(pd.temporada))]
		if not pd.is_empty() else "ninguna"), 21))
	rec.add_child(etiqueta("Mejor racha: %d victoria%s seguida%s" % [c.mejor_racha, "" if c.mejor_racha == 1 else "s",
		"" if c.mejor_racha == 1 else "s"], 21))
	rec.add_child(etiqueta("Derbis: %d ganados, %d empatados, %d perdidos" % [c.derbis.g, c.derbis.e, c.derbis.p], 21))
	rec.add_child(etiqueta("Jugadores del mes de tus equipos: %d" % c.jugadores_mes, 21))
	rec.add_child(etiqueta("Retos de temporada cumplidos: %d" % Juego.retos.cumplidos.size(), 21))

	var cl := _tarjeta(lista, 6)
	cl.add_child(etiqueta("CLUBES DIRIGIDOS", 20, DORADO))
	var anchos := [0, 150, 52, 44, 44, 44]
	cl.add_child(_fila(["CLUB", "AÑOS", "PJ", "G", "E", "P"], anchos, SUAVE, 18))
	var orden: Array = c.clubes.duplicate()
	orden.reverse()
	for x in orden:
		var anios := _temp(int(x.desde)) if int(x.desde) >= int(x.hasta) else "%d-%02d" % [
			Juego.anio_fin_temporada(int(x.desde)) - 1, Juego.anio_fin_temporada(int(x.hasta)) % 100]
		var actual: bool = x == c.clubes[-1] and x.club == Juego.nombre_club and not c.despedido
		cl.add_child(_fila([x.club, anios, x.pj, x.g, x.e, x.p], anchos, DORADO if actual else Color.WHITE, 21))
		if str(x.salida) != "":
			cl.add_child(etiqueta("   " + str(x.salida), 18, ROJO if str(x.salida) == "Despedido" else SUAVE))


static func _temp(t: int) -> String:
	var fin: int = Juego.anio_fin_temporada(t)
	return "%d-%02d" % [fin - 1, fin % 100]


static func _fila(textos: Array, anchos: Array, color: Color, tam: int) -> HBoxContainer:
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 6)
	for i in textos.size():
		var l := Label.new()
		l.text = str(textos[i])
		l.add_theme_font_size_override("font_size", tam)
		l.add_theme_color_override("font_color", color)
		if anchos[i] == 0:
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			l.clip_text = true
			l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		else:
			l.custom_minimum_size = Vector2(anchos[i], 0)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		fila.add_child(l)
	return fila


# ================================================================ TITULARES

static func noticias(padre: Node) -> void:
	var p := _pantalla(padre, "Titulares")
	var col: VBoxContainer = p[1]
	var desplazar := ScrollContainer.new()
	desplazar.size_flags_vertical = Control.SIZE_EXPAND_FILL
	desplazar.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(desplazar)
	var lista := VBoxContainer.new()
	lista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lista.add_theme_constant_override("separation", 12)
	desplazar.add_child(lista)
	var todas: Array = Juego.carrera.noticias.duplicate()
	todas.reverse()
	if todas.is_empty():
		lista.add_child(etiqueta("Todavía no hay noticias. ¡Juega un partido!", 24, SUAVE))
	for n in todas:
		lista.add_child(titular(n, 24))


## Un titular con su fecha y una franja de color a la izquierda.
## Una fila de reto de la temporada: icono dibujado, texto, barra de progreso
## y premio. x: {texto, icono, hecho, progreso, meta, premio}
static func fila_reto(x: Dictionary, tam: int = 22) -> HBoxContainer:
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 14)
	var icono := IconoReto.new()
	icono.tipo = str(x.icono)
	icono.hecho = bool(x.hecho)
	icono.custom_minimum_size = Vector2(52, 52)
	icono.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	fila.add_child(icono)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 4)
	fila.add_child(col)
	col.add_child(etiqueta(str(x.texto), tam, DORADO if x.hecho else Color.WHITE))
	var abajo := HBoxContainer.new()
	abajo.add_theme_constant_override("separation", 10)
	col.add_child(abajo)
	var b := Barra.new()
	b.valor = 100.0 * mini(int(x.progreso), int(x.meta)) / maxf(1.0, float(x.meta))
	b.color = VERDE if x.hecho else DORADO
	b.custom_minimum_size = Vector2(0, 10)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	abajo.add_child(b)
	var detalle := etiqueta(("Cumplido +%s" if x.hecho else "%d/%d · +%s") % ([Juego.dinero_corto(int(x.premio))] if x.hecho
		else [mini(int(x.progreso), int(x.meta)), int(x.meta), Juego.dinero_corto(int(x.premio))]), tam - 4, VERDE if x.hecho else SUAVE)
	detalle.autowrap_mode = TextServer.AUTOWRAP_OFF
	abajo.add_child(detalle)
	return fila


static func titular(n: Dictionary, tam: int = 24) -> HBoxContainer:
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 14)
	var franja := ColorRect.new()
	franja.color = COLOR_TIPO.get(str(n.tipo), Color.WHITE)
	franja.custom_minimum_size = Vector2(6, 0)
	fila.add_child(franja)
	var caja := VBoxContainer.new()
	caja.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	caja.add_theme_constant_override("separation", 2)
	fila.add_child(caja)
	caja.add_child(etiqueta("%s  ·  %s" % [Cal.texto(int(n.dia), false), _temp(int(n.temporada))], tam - 6, SUAVE))
	caja.add_child(etiqueta(str(n.titular), tam, Color.WHITE if str(n.tipo) == "neutro" else COLOR_TIPO.get(str(n.tipo), Color.WHITE)))
	return fila


# ================================================================ OFERTAS

## Ofertas de trabajo (o despido). Al elegir se llama "al_terminar".
static func ofertas(padre: Node, al_terminar: Callable) -> void:
	var c = Juego.carrera
	var despedido: bool = c.despedido
	var p := _pantalla(padre, "¡Te despidieron!" if despedido else "Ofertas de trabajo", false)
	var pantalla: Control = p[0]
	var col: VBoxContainer = p[1]
	var intro := etiqueta(("La directiva de %s perdió la confianza en ti. Estos clubes quieren contratarte:" % Juego.nombre_club)
		if despedido else "Tu temporada llamó la atención. Estos clubes quieren que seas su mánager:", 24, Color.WHITE)
	col.add_child(intro)
	for o in c.ofertas:
		var t := _tarjeta(col, 8)
		var arriba := HBoxContainer.new()
		arriba.add_theme_constant_override("separation", 16)
		t.add_child(arriba)
		var escudo := Escudo.new()
		escudo.configurar(Juego.datos_club(o.club))
		escudo.custom_minimum_size = Vector2(60, 70)
		escudo.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		arriba.add_child(escudo)
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		arriba.add_child(info)
		info.add_child(etiqueta(str(o.club), 30, Color.WHITE))
		info.add_child(etiqueta("%s  ·  Presupuesto %s" % [Juego.liga(o.liga).nombre, Juego.dinero_corto(int(o.dinero))], 20, DORADO))
		t.add_child(etiqueta("Objetivo: " + str(o.objetivo), 20, SUAVE))
		var aceptar := Button.new()
		aceptar.text = "Firmar con %s" % o.club
		aceptar.theme_type_variation = &"BotonPrincipal"
		aceptar.custom_minimum_size = Vector2(0, 72)
		aceptar.pressed.connect(func():
			c.aceptar_oferta(str(o.club))
			pantalla.queue_free()
			al_terminar.call())
		t.add_child(aceptar)
	if not despedido:
		var quedarse := Button.new()
		quedarse.text = "Quedarme en %s" % Juego.nombre_club
		quedarse.custom_minimum_size = Vector2(0, 76)
		quedarse.pressed.connect(func():
			c.rechazar_ofertas()
			pantalla.queue_free()
			al_terminar.call())
		col.add_child(quedarse)
