extends RefCounted
## La parte de arriba de la sección "Plantilla": la cancha con tu 11, la
## formación, el banco de suplentes y los botones de esfuerzo y estilo.
## Lo que pasa en el partido está en scripts/tacticas.gd.

const Ficha = preload("res://scripts/ficha_tactica.gd")
const Cancha = preload("res://scripts/cancha_tactica.gd")
const DORADO := Color(0.961, 0.773, 0.259)
const GRIS := Color(0.75, 0.8, 0.86)

const TEXTO_ESFUERZO := [
	"Bajo: guardan energía. Rinden un poco menos, pero se cansan un 30% menos y se lesionan menos. Úsalo si el equipo llega cansado o el partido es fácil.",
	"Normal: el esfuerzo de siempre.",
	"Alto: presionan todo el partido. Rinden más, pero gastan un 40% más de energía y se lesionan más. Úsalo en partidos clave con el equipo descansado.",
]
const TEXTO_ESTILO := [
	"Defensivo: se cierran atrás. Recibes menos goles pero también marcas menos: partidos cerrados, más empates. Bueno contra un rival más fuerte.",
	"Balanceado: ni muy arriba ni muy atrás.",
	"Ofensivo: salen a atacar. Marcas más pero también recibes más: partidos abiertos. Bueno si eres favorito o necesitas ganar.",
]

var hub
## La ficha tocada (para cambiar tocando dos fichas).
var elegida: Dictionary = {}
var _lista: VBoxContainer


func _init(pantalla) -> void:
	hub = pantalla


func TT():
	return Juego.tacticas


func mostrar(lista: VBoxContainer) -> void:
	_lista = lista
	var tt = TT()
	tt.asegurar_tactica()
	var lugares: Array = tt.formacion(tt.tactica.formacion).lugares

	# Formación y 11 automático
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 10)
	var opciones := OptionButton.new()
	opciones.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	opciones.custom_minimum_size = Vector2(0, 64)
	opciones.add_theme_font_size_override("font_size", 24)
	var k := 0
	for f in tt.formaciones():
		opciones.add_item(f.nombre)
		opciones.set_item_metadata(k, f.id)
		if f.id == tt.tactica.formacion:
			opciones.select(k)
		k += 1
	opciones.get_popup().add_theme_font_size_override("font_size", 28)
	opciones.item_selected.connect(func(i):
		elegida = {}
		tt.cambiar_formacion(str(opciones.get_item_metadata(i)))
		_refrescar())
	fila.add_child(opciones)
	var auto := Button.new()
	auto.text = "11 automático"
	auto.toggle_mode = true
	auto.button_pressed = bool(tt.tactica.auto)
	auto.custom_minimum_size = Vector2(0, 64)
	auto.add_theme_font_size_override("font_size", 22)
	if tt.tactica.auto:
		_marcar(auto)
	auto.toggled.connect(func(si):
		elegida = {}
		if si:
			tt.once_automatico()
		else:
			tt.tactica.auto = false
		_refrescar())
	fila.add_child(auto)
	lista.add_child(fila)

	var cansados := 0
	var lesionados := 0
	for j in tt.tu_once():
		if j.is_empty():
			continue
		if tt.lesionado(j):
			lesionados += 1
		elif tt.energia(j) < 70.0:
			cansados += 1
	var info := "Media del 11: %d" % roundi(tt.media_tu_once())
	if tt.tactica.auto:
		info += "  ·  El ayudante elige el 11 antes de cada partido (descansa a los cansados)."
	else:
		info += "  ·  Arrastra un jugador sobre otro para cambiarlos (o toca uno y luego el otro). Toca dos veces para ver su carta."
	if lesionados > 0:
		info += "\n⚠ Tienes %d lesionado%s en el 11: jugará el mejor suplente." % [lesionados, "" if lesionados == 1 else "s"]
	if cansados > 0:
		info += "\n⚠ %d titular%s con poca energía: rendirán menos y se pueden lesionar." % [cansados, "" if cansados == 1 else "es"]
	lista.add_child(_texto(info, 20, GRIS))

	# Cancha
	var cancha = Cancha.new()
	cancha.custom_minimum_size = Vector2(0, 880)
	cancha.size_flags_horizontal = Control.SIZE_EXPAND_FILL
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
	lista.add_child(cancha)

	# Esfuerzo y estilo
	lista.add_child(_titulo("ESFUERZO"))
	lista.add_child(_tres_botones([tt.nombre_esfuerzo(0), tt.nombre_esfuerzo(1), tt.nombre_esfuerzo(2)],
		int(tt.tactica.esfuerzo), func(i): tt.tactica.esfuerzo = i))
	lista.add_child(_texto(TEXTO_ESFUERZO[int(tt.tactica.esfuerzo)], 20, GRIS))
	lista.add_child(_titulo("ESTILO DE JUEGO"))
	lista.add_child(_tres_botones([tt.nombre_estilo(0), tt.nombre_estilo(1), tt.nombre_estilo(2)],
		int(tt.tactica.estilo), func(i): tt.tactica.estilo = i))
	lista.add_child(_texto(TEXTO_ESTILO[int(tt.tactica.estilo)], 20, GRIS))

	# Banco
	lista.add_child(_titulo("SUPLENTES  (arrástralos a la cancha)"))
	var banco := HFlowContainer.new()
	banco.add_theme_constant_override("h_separation", 8)
	banco.add_theme_constant_override("v_separation", 8)
	for j in tt.tus_suplentes():
		var d := {"tipo": "banco", "i": -1, "id": str(j.id), "j": j, "rol": tt.puesto_de(j), "pen": 0.0,
			"energia": tt.energia(j), "lesion": tt.lesion(j)}
		d["elegida"] = _es_elegida(d)
		var ficha = Ficha.new()
		ficha.configurar(d, self)
		banco.add_child(ficha)
	lista.add_child(banco)
	lista.add_child(_texto("Barra de energía: verde bien, amarilla cansado, roja agotado. Baja después de cada partido (más con esfuerzo alto) y se recupera descansando o entrando pocos minutos. El número es su media en ese puesto: en amarillo o rojo, juega fuera de su puesto.", 18, GRIS))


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


func _tres_botones(textos: Array, actual: int, al_elegir: Callable) -> HBoxContainer:
	var caja := HBoxContainer.new()
	caja.add_theme_constant_override("separation", 8)
	for i in textos.size():
		var b := Button.new()
		b.text = textos[i]
		b.toggle_mode = true
		b.button_pressed = i == actual
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 68)
		b.add_theme_font_size_override("font_size", 24)
		if i == actual:
			_marcar(b)
		b.pressed.connect(func():
			al_elegir.call(i)
			Juego.guardar_partida()
			_refrescar())
		caja.add_child(b)
	return caja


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
	var scroll: ScrollContainer = _lista.get_parent() if _lista and _lista.get_parent() is ScrollContainer else null
	var v := scroll.scroll_vertical if scroll else 0
	hub.refrescar_seccion()
	if scroll:
		await hub.get_tree().process_frame
		scroll.scroll_vertical = v
