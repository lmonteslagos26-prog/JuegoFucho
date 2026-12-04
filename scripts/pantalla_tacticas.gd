extends RefCounted
## La sección "Plantilla", toda en una pantalla sin scroll: a la izquierda
## la cancha con tu 11; a la derecha la formación, los botones de estilo y
## esfuerzo (cada toque pasa a la opción siguiente) y el banco de suplentes.
## Lo que pasa en el partido está en scripts/tacticas.gd.

const Estilo = preload("res://scripts/estilo.gd")
const Ficha = preload("res://scripts/ficha_tactica.gd")
const Cancha = preload("res://scripts/cancha_tactica.gd")
const DORADO := Color(0.961, 0.773, 0.259)
const GRIS := Color(0.75, 0.8, 0.86)

const Banco = preload("res://scripts/banco_tactico.gd")

## Color de cada opción de estilo y esfuerzo (0 defensivo/bajo, 1 normal, 2 ofensivo/alto).
const COLOR_NIVEL := [Estilo.AZUL, Estilo.VERDE, Estilo.NARANJA]

## Explicación corta debajo de cada botón (índice: 0 bajo/defensivo, 1, 2).
const TEXTO_ESFUERZO := [
	"Rinden algo menos, pero se cansan 30% menos y se lesionan menos.",
	"El esfuerzo de siempre.",
	"Rinden más, pero gastan 40% más energía y se lesionan más.",
]
const TEXTO_ESTILO := [
	"Se cierran atrás: menos goles en contra, pero también a favor.",
	"Ni muy arriba ni muy atrás.",
	"Salen a atacar: más goles a favor, pero también en contra.",
]

var hub
## La ficha tocada (para cambiar tocando dos fichas).
var elegida: Dictionary = {}


func _init(pantalla) -> void:
	hub = pantalla


func TT():
	return Juego.tacticas


func mostrar(pagina: Control) -> void:
	var tt = TT()
	tt.asegurar_tactica()
	var lugares: Array = tt.formacion(tt.tactica.formacion).lugares

	var filas := HBoxContainer.new()
	filas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	filas.add_theme_constant_override("separation", 10)
	pagina.add_child(filas)

	# Izquierda: la cancha, dentro de una tarjeta como las de Inicio.
	var t_cancha := Estilo.tarjeta(filas, "TU 11", Callable(), true, Estilo.VERDE)
	t_cancha[0].size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var media_once := roundi(tt.media_tu_once())
	t_cancha[3].add_child(Estilo.chip("MEDIA %d" % media_once, Estilo.color_media(media_once), 15, true))
	var cuerpo_cancha: VBoxContainer = t_cancha[1]
	cuerpo_cancha.get_parent().get_theme_stylebox("panel").content_margin_left = 8
	cuerpo_cancha.get_parent().get_theme_stylebox("panel").content_margin_right = 8
	cuerpo_cancha.get_parent().get_theme_stylebox("panel").content_margin_top = 8
	cuerpo_cancha.get_parent().get_theme_stylebox("panel").content_margin_bottom = 8
	var cancha = Cancha.new()
	cancha.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cancha.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cancha.mouse_filter = Control.MOUSE_FILTER_PASS
	var once: Array = tt.tu_once()
	for i in 11:
		var j: Dictionary = once[i]
		var rol: String = lugares[i][0]
		var d := {"tipo": "lugar", "i": i, "id": "" if j.is_empty() else str(j.id), "j": j, "rol": rol,
			"pen": 0.0 if j.is_empty() else tt.penal_puesto(tt.puesto_de(j), rol),
			"energia": tt.energia(j) if not j.is_empty() else 100.0,
			"lesion": tt.lesion(j) if not j.is_empty() else 0}
		d["elegida"] = _es_elegida(d)
		var ficha = Ficha.new()
		ficha.configurar(d, self)
		cancha.add_child(ficha)
		cancha.posiciones.append([lugares[i][1], lugares[i][2]])
	cuerpo_cancha.add_child(cancha)

	# Derecha: opciones y suplentes
	var derecha := VBoxContainer.new()
	derecha.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	derecha.add_theme_constant_override("separation", 10)
	filas.add_child(derecha)
	var col: VBoxContainer = Estilo.tarjeta(derecha, "TÁCTICA", Callable(), false, Estilo.AZUL)[1]
	col.add_theme_constant_override("separation", 10)

	# Formación (flechas para pasar de una a otra) y 11 automático
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 8)
	var lista_f: Array = tt.formaciones()
	var k := 0
	for n in lista_f.size():
		if lista_f[n].id == tt.tactica.formacion:
			k = n
	var cambiar := func(paso: int):
		elegida = {}
		tt.cambiar_formacion(str(lista_f[(k + paso + lista_f.size()) % lista_f.size()].id))
		_refrescar()
	fila.add_child(Estilo.boton_flecha(-1, Estilo.AZUL, cambiar.bind(-1)))
	var caja_f := PanelContainer.new()
	var ef := Estilo.caja(Color(Estilo.AZUL, 0.16), 12)
	ef.set_border_width_all(2)
	ef.border_color = Color(Estilo.AZUL, 0.5)
	caja_f.add_theme_stylebox_override("panel", ef)
	caja_f.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	caja_f.custom_minimum_size = Vector2(0, 48)
	var v_f := VBoxContainer.new()
	v_f.alignment = BoxContainer.ALIGNMENT_CENTER
	v_f.add_theme_constant_override("separation", -4)
	caja_f.add_child(v_f)
	var t_f := Estilo.texto("FORMACIÓN", 11, Estilo.AZUL, true)
	t_f.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v_f.add_child(t_f)
	var nombre_f := Estilo.texto(str(lista_f[k].nombre), 22, Color.WHITE, true)
	nombre_f.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v_f.add_child(nombre_f)
	fila.add_child(caja_f)
	fila.add_child(Estilo.boton_flecha(1, Estilo.AZUL, cambiar.bind(1)))
	var auto := Estilo.boton_casilla("Auto", Estilo.VERDE, bool(tt.tactica.auto), func(si):
		elegida = {}
		if si:
			tt.once_automatico()
		else:
			tt.tactica.auto = false
		Juego.guardar_partida()
		_refrescar(), 17)
	auto.custom_minimum_size = Vector2(118, 48)
	fila.add_child(auto)
	col.add_child(fila)

	# Estilo: Balanceado > Ofensivo > Defensivo; Esfuerzo: Normal > Alto > Bajo
	var botones := HBoxContainer.new()
	botones.add_theme_constant_override("separation", 8)
	var est := int(tt.tactica.estilo)
	var esf := int(tt.tactica.esfuerzo)
	botones.add_child(_boton_ciclico("ESTILO", tt.nombre_estilo(est), TEXTO_ESTILO[est], COLOR_NIVEL[est],
		func(): tt.tactica.estilo = (int(tt.tactica.estilo) + 1) % 3))
	botones.add_child(_boton_ciclico("ESFUERZO", tt.nombre_esfuerzo(esf), TEXTO_ESFUERZO[esf], COLOR_NIVEL[esf],
		func(): tt.tactica.esfuerzo = (int(tt.tactica.esfuerzo) + 1) % 3))
	col.add_child(botones)

	var cansados := 0
	var lesionados := 0
	for j in once:
		if j.is_empty():
			continue
		if tt.lesionado(j):
			lesionados += 1
		elif tt.energia(j) < 70.0:
			cansados += 1
	var avisos := HFlowContainer.new()
	avisos.add_theme_constant_override("h_separation", 6)
	avisos.add_theme_constant_override("v_separation", 4)
	if lesionados > 0:
		avisos.add_child(Estilo.chip("%d LESIONADO%s" % [lesionados, "" if lesionados == 1 else "S"], Estilo.ROJO, 15, true))
	if cansados > 0:
		avisos.add_child(Estilo.chip("%d CON POCA ENERGÍA" % cansados, Estilo.AMARILLO, 15, true))
	if avisos.get_child_count() > 0:
		col.add_child(avisos)

	var t_banco := Estilo.tarjeta(derecha, "SUPLENTES", Callable(), true, Estilo.MORADO)
	var ayuda := Estilo.texto("Toca o arrastra dos fichas para cambiarlas", 14, Estilo.TEXTO_CLARO)
	ayuda.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t_banco[3].add_child(ayuda)
	col = t_banco[1]
	col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var banco = Banco.new()
	banco.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for j in tt.tus_suplentes():
		var d := {"tipo": "banco", "i": -1, "id": str(j.id), "j": j, "rol": tt.puesto_de(j), "pen": 0.0,
			"energia": tt.energia(j), "lesion": tt.lesion(j)}
		d["elegida"] = _es_elegida(d)
		var ficha = Ficha.new()
		ficha.configurar(d, self)
		banco.add_child(ficha)
	col.add_child(banco)


func _es_elegida(d: Dictionary) -> bool:
	if elegida.is_empty():
		return false
	return elegida.tipo == d.tipo and elegida.get("i", -1) == d.get("i", -1) and elegida.get("id", "") == d.get("id", "")


## Botón elegido: fondo verde y letras doradas.
func _marcar(b: Button) -> void:
	var e := StyleBoxFlat.new()
	e.bg_color = Color(0.1, 0.36, 0.22)
	e.border_color = Color(0.18, 0.8, 0.44)
	e.set_border_width_all(3)
	e.set_corner_radius_all(16)
	for estado in ["normal", "pressed", "hover", "hover_pressed", "focus"]:
		b.add_theme_stylebox_override(estado, e)
	for c in ["font_color", "font_pressed_color", "font_hover_color", "font_hover_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(c, DORADO)


func _titulo(texto: String) -> Label:
	var l := _texto(texto, 22, DORADO)
	l.theme_type_variation = &"TextoEtiqueta"
	return l


func _texto(texto: String, tam: int, color: Color) -> Label:
	var l := Label.new()
	l.text = texto
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


## Botón que pasa a la opción siguiente con cada toque: arriba su nombre
## chico y abajo la opción elegida, del color de la opción (azul = más
## defensivo o menos esfuerzo, verde = normal, naranja = más ofensivo o más
## esfuerzo). Al mantenerlo apretado muestra qué hace la opción.
func _boton_ciclico(nombre: String, valor: String, ayuda: String, color: Color, siguiente: Callable) -> Button:
	var b := Button.new()
	b.tooltip_text = ayuda
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size = Vector2(0, 62)
	Estilo.pintar_boton(b, color, false, 0, 12, Vector2(10, 4))
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.offset_bottom = -3
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", -2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	var t := Estilo.texto(nombre, 12, Color(color.lightened(0.4), 0.95), true)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(t)
	var l := Estilo.texto(valor, 21, Color.WHITE, true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(l)
	b.pressed.connect(func():
		siguiente.call()
		Juego.guardar_partida()
		_refrescar())
	return b


## Una ficha se soltó sobre otra: se cambian.
func soltar(origen: Dictionary, destino: Dictionary) -> void:
	var tt = TT()
	elegida = {}
	if origen.tipo == "lugar" and destino.tipo == "lugar":
		if origen.i != destino.i:
			tt.intercambiar(origen.i, destino.i)
	elif origen.tipo == "banco" and destino.tipo == "lugar":
		tt.intercambiar(destino.i, -1, str(origen.id))
	elif origen.tipo == "lugar" and destino.tipo == "banco":
		tt.intercambiar(origen.i, -1, str(destino.id))
	else:
		_refrescar()
		return
	Juego.guardar_partida()
	_refrescar()


## Toque: elige la ficha; si ya había una elegida, las cambia; si es la
## misma, abre la carta del jugador.
func tocar(d: Dictionary) -> void:
	if elegida.is_empty():
		if d.get("j", {}).is_empty():
			return
		elegida = d
		_refrescar()
	elif _es_elegida(d):
		elegida = {}
		_refrescar()
		hub._mostrar_carta(d.j)
	else:
		soltar(elegida, d)


func _refrescar() -> void:
	hub.refrescar_seccion()
