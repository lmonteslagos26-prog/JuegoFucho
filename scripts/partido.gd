extends Control
## PANTALLA DE PARTIDO: el reloj corre y, en cada ocasión de tu equipo, la
## cancha se abre para que juegues la jugada (scripts/jugada_clave.gd).
## Cuántas ocasiones tienes sale de los goles esperados del partido (tu
## plantilla, energía, formación, esfuerzo y estilo contra los del rival).
## Los goles del rival por ahora se simulan; en tus jugadas la defensa
## rival tiene IA (ver jugada_clave.gd).
## Al final avisa con "terminado": {} si simulaste todo sin jugar, o el
## partido jugado para Juego.partido_jugado.

signal terminado(datos: Dictionary)

const JA = preload("res://datos/jugadas.gd")
const JugadaClave = preload("res://scripts/jugada_clave.gd")
const DORADO := Color(0.961, 0.773, 0.259)

var datos: Dictionary = {}
var minuto := 0.0
var goles_tuyos := 0
var goles_rival := 0
var jugadas: Array = []  # tus goles: {goleador, asistente}
var eventos: Array = []  # {min, tipo: "ocasion"/"gol_rival"}
var jugaste := false
## Lo que hizo cada uno de tus jugadores en las jugadas (id -> puntos de nota).
var acciones := {}
var _ocasiones := 1
var _cerrado := false
var _estado := "corriendo"  # "corriendo", "jugada", "final"
var _pausa := 0.0
var _colores_tuyo: Array = []
var _colores_rival: Array = []

var _marcador: Label
var _info: Label
var _relato: Label
var _ayuda: Label
var _cancha: Control
var _boton_simular: Button
var _boton_seguir: Button


func iniciar(d: Dictionary) -> void:
	datos = d
	_colores_tuyo = _colores(Juego.nombre_club)
	_colores_rival = _colores(str(d.rival))
	var n := clampi(roundi(float(d.xg_tuyo) * JA.OCASIONES_POR_GOL + randfn(0.0, 0.6)), JA.OCASIONES_MIN, JA.OCASIONES_MAX)
	_ocasiones = n
	for i in n:
		eventos.append({"min": randi_range(3, 88), "tipo": "ocasion"})
	for i in Juego._poisson(float(d.xg_rival)):
		eventos.append({"min": randi_range(2, 90), "tipo": "gol_rival"})
	eventos.sort_custom(func(a, b): return a.min < b.min)
	_armar()
	_actualizar()


func _colores(club: String) -> Array:
	var c: Dictionary = Juego.datos_club(club)
	return [Color(str(c.get("color", "#DDDDDD"))), Color(str(c.get("color2", "#222222")))]


func _armar() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var fondo := ColorRect.new()
	fondo.color = Color(0.07, 0.09, 0.12)
	fondo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(fondo)
	var margen := MarginContainer.new()
	margen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for lado in ["left", "right", "top", "bottom"]:
		margen.add_theme_constant_override("margin_" + lado, 16)
	add_child(margen)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	margen.add_child(col)
	_info = _etiqueta(22, Color(0.75, 0.78, 0.82))
	col.add_child(_info)
	_marcador = _etiqueta(38, Color.WHITE)
	col.add_child(_marcador)
	col.add_child(_espacio())
	_cancha = JugadaClave.new()
	_cancha.custom_minimum_size = Vector2(0, 560)
	# La cancha nunca más alta que ~55% de la pantalla: en una ventana ancha
	# (computador) no empuja los botones fuera de la pantalla.
	_cancha.resized.connect(func():
		var alto := minf(_cancha.size.x * (_cancha.FONDO + 4.0) / (_cancha.ANCHO + 4.0), get_viewport_rect().size.y * 0.55)
		if absf(_cancha.custom_minimum_size.y - alto) > 1.0:
			_cancha.custom_minimum_size.y = alto)
	_cancha.terminada.connect(_al_terminar_jugada)
	col.add_child(_cancha)
	_ayuda = _etiqueta(20, Color(0.8, 0.82, 0.86))
	_ayuda.text = "Toca a un compañero: pase\nArrastra al que tiene la pelota: regate (sale al lado contrario)\nDesliza hacia el arco: tiro (suave si sale el portero: vaselina)"
	col.add_child(_ayuda)
	_relato = _etiqueta(22, Color(0.9, 0.9, 0.9))
	_relato.custom_minimum_size = Vector2(0, 96)
	col.add_child(_relato)
	col.add_child(_espacio())
	var botones := HBoxContainer.new()
	botones.add_theme_constant_override("separation", 12)
	col.add_child(botones)
	_boton_simular = Button.new()
	_boton_simular.text = "Simular el resto"
	_boton_simular.custom_minimum_size = Vector2(0, 80)
	_boton_simular.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_boton_simular.pressed.connect(_simular_resto)
	botones.add_child(_boton_simular)
	_boton_seguir = Button.new()
	_boton_seguir.text = "Continuar"
	_boton_seguir.theme_type_variation = &"BotonPrincipal"
	_boton_seguir.custom_minimum_size = Vector2(0, 80)
	_boton_seguir.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_boton_seguir.visible = false
	_boton_seguir.pressed.connect(_continuar)
	botones.add_child(_boton_seguir)
	_cancha.esperar()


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


func _actualizar() -> void:
	var local: bool = datos.local
	var a := Juego.nombre_club if local else str(datos.rival)
	var b := str(datos.rival) if local else Juego.nombre_club
	var ga := goles_tuyos if local else goles_rival
	var gb := goles_rival if local else goles_tuyos
	_marcador.text = "%s  %d - %d  %s" % [a, ga, gb, b]
	var reloj := "Final" if _estado == "final" else "%d'" % mini(90, int(minuto))
	_info.text = "%s  ·  %s" % [str(datos.texto), reloj]


func _contar(texto: String) -> void:
	var lineas := _relato.text.split("\n", false)
	lineas.append(texto)
	_relato.text = "\n".join(lineas.slice(maxi(0, lineas.size() - 3)))


func _process(delta: float) -> void:
	if _estado != "corriendo":
		return
	if _pausa > 0.0:
		_pausa -= delta
		return
	minuto += delta * JA.MINUTOS_POR_SEGUNDO
	while not eventos.is_empty() and eventos[0].min <= minuto:
		var ev: Dictionary = eventos.pop_front()
		minuto = float(ev.min)
		if ev.tipo == "gol_rival":
			goles_rival += 1
			_contar("%d'  Gol de %s." % [ev.min, datos.rival])
			_pausa = 0.8
		else:
			_contar("%d'  ¡Ocasión para tu equipo!" % ev.min)
			_estado = "jugada"
			jugaste = true
			_cancha.empezar(datos.equipo_tuyo, datos.equipo_rival, _colores_tuyo, _colores_rival)
		_actualizar()
		return
	if minuto >= 90.0:
		_final()
	_actualizar()


func _al_terminar_jugada(r: Dictionary) -> void:
	_sumar_acciones(r.get("acciones", {}))
	if r.gol:
		goles_tuyos += 1
		jugadas.append({"goleador": r.goleador, "asistente": r.asistente})
	_contar("%d'  %s" % [int(minuto), r.texto])
	_cancha.esperar()
	_estado = "corriendo"
	_pausa = 0.5
	_actualizar()


## Lo que falta del partido se simula: cada ocasión que queda es gol con la
## probabilidad que le da el modelo (goles esperados / ocasiones).
func _simular_resto() -> void:
	if not jugaste:
		terminado.emit({})
		return
	var p := clampf(float(datos.xg_tuyo) / float(_ocasiones), 0.05, 0.9)
	if _estado == "jugada":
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
		if ev.tipo == "gol_rival":
			goles_rival += 1
		elif randf() < p:
			goles_tuyos += 1
			jugadas.append({"goleador": "", "asistente": ""})
	eventos = []
	_cancha.esperar()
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
	terminado.emit({"rival": datos.rival, "goles_tuyos": goles_tuyos, "goles_rival": goles_rival, "jugadas": jugadas, "acciones": acciones})
