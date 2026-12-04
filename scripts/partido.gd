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
const DORADO := Color(0.961, 0.773, 0.259)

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

var _marcador: Label
var _info: Label
var _relato: Label
var _cancha: Control
var _defensa: Control
var _boton_simular: Button
var _boton_seguir: Button


func iniciar(d: Dictionary) -> void:
	datos = d
	_colores_tuyo = _colores(Juego.nombre_club)
	_colores_rival = _colores(str(d.rival))
	var n := clampi(roundi(float(d.xg_tuyo) * JA.OCASIONES_POR_GOL + randfn(0.0, 0.6)), JA.OCASIONES_MIN, JA.OCASIONES_MAX)
	_ocasiones = n
	_prob_gol = clampf(float(d.xg_tuyo) / float(n), 0.05, 0.9)
	for i in n:
		eventos.append({"min": randi_range(3, 88), "tipo": "ocasion"})
	_agregar_ataques(float(d.xg_rival), 2, 90)
	eventos.sort_custom(func(a, b): return a.min < b.min)
	_armar()
	_actualizar()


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


func _armar() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var fondo := ColorRect.new()
	fondo.color = Estilo.FONDO_PANTALLA
	fondo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(fondo)
	var margen := MarginContainer.new()
	margen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for lado in ["left", "right", "top", "bottom"]:
		margen.add_theme_constant_override("margin_" + lado, 16)
	add_child(margen)
	# En horizontal: la cancha a la izquierda, a toda la altura; a la derecha
	# el marcador, el relato y los botones.
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 20)
	margen.add_child(fila)
	# La cancha ocupa todo el espacio libre (se dibuja a escala, sin estirarse).
	_cancha = JugadaClave.new()
	_defensa = DefensaClave.new()
	for c in [_cancha, _defensa]:
		c.size_flags_vertical = Control.SIZE_EXPAND_FILL
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c.size_flags_stretch_ratio = 1.6
		c.custom_minimum_size = Vector2(300, 300)
		fila.add_child(c)
	_cancha.terminada.connect(_al_terminar_jugada)
	_defensa.terminada.connect(_al_terminar_defensa)
	_defensa.visible = false
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.custom_minimum_size = Vector2(380, 0)
	fila.add_child(col)
	var t := Estilo.tarjeta(col, "", Callable(), true, Estilo.VERDE, 17)
	_info = t[2]
	_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_info.add_theme_color_override("font_color", Estilo.TEXTO_CLARO)
	var cuerpo: VBoxContainer = t[1]
	_marcador = _etiqueta(38, Color.WHITE)
	_marcador.theme_type_variation = &"TextoTitulo"
	_marcador.add_theme_font_size_override("font_size", 36)
	cuerpo.add_child(_marcador)
	_relato = _etiqueta(24, Estilo.TEXTO_CLARO)
	_relato.custom_minimum_size = Vector2(0, 62)
	_relato.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_relato.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cuerpo.add_child(_relato)
	var botones := VBoxContainer.new()
	botones.add_theme_constant_override("separation", 12)
	col.add_child(botones)
	_boton_simular = Button.new()
	_boton_simular.text = "Simular el resto"
	_boton_simular.custom_minimum_size = Vector2(0, 80)
	_boton_simular.pressed.connect(_simular_resto)
	botones.add_child(_boton_simular)
	_boton_seguir = Button.new()
	_boton_seguir.text = "Continuar"
	_boton_seguir.theme_type_variation = &"BotonPrincipal"
	_boton_seguir.custom_minimum_size = Vector2(0, 80)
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
	var reloj := "Final" if _estado == "final" else ("Descanso" if _estado == "descanso" else "%d'" % mini(90, int(minuto)))
	_info.text = "%s  ·  %s" % [str(datos.texto), reloj]
	if Juego.carrera.es_derbi(Juego.nombre_club, str(datos.rival)):
		_info.text = "DERBI  ·  " + _info.text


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
	if not _descanso_hecho and minuto > 45.0:
		minuto = 45.0
	while not eventos.is_empty() and eventos[0].min <= minuto:
		var ev: Dictionary = eventos.pop_front()
		minuto = float(ev.min)
		if ev.tipo == "ataque":
			_contar("%d'  ¡Ataca %s!" % [ev.min, datos.rival])
			if not _pista_def_vista:
				_pista_def_vista = true
				_contar("Toca la pantalla cuando el anillo esté en verde: entrada")
			_estado = "jugada"
			jugaste = true
			_mostrar_cancha(_defensa)
			_defensa.empezar(datos.equipo_tuyo, datos.equipo_rival, _colores_tuyo, _colores_rival)
		else:
			_contar("%d'  ¡Ocasión para tu equipo!" % ev.min)
			if not _pista_vista:
				_pista_vista = true
				_contar("Toca: pase · arrastra: regate · desliza al arco: tiro")
			_estado = "jugada"
			jugaste = true
			_mostrar_cancha(_cancha)
			_cancha.empezar(datos.equipo_tuyo, datos.equipo_rival, _colores_tuyo, _colores_rival)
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
	_contar("%d'  %s" % [int(minuto), r.texto])
	_defensa.esperar()
	_mostrar_cancha(_cancha)
	_estado = "corriendo"
	_pausa = 0.5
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
	terminado.emit({"rival": datos.rival, "goles_tuyos": goles_tuyos, "goles_rival": goles_rival, "jugadas": jugadas, "acciones": acciones})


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
	marcador.text = _marcador.text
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
	var xg := float(datos.xg_tuyo) * 0.5 * f_tuyo
	var n := clampi(roundi(xg * JA.OCASIONES_POR_GOL + randfn(0.0, 0.4)), 0, JA.OCASIONES_MAX - 1)
	for k in n:
		eventos.append({"min": randi_range(47, 88), "tipo": "ocasion"})
	_agregar_ataques(float(datos.xg_rival) * 0.5 * f_rival, 46, 89)
	eventos.sort_custom(func(a, b): return a.min < b.min)
	_prob_gol = clampf(xg / maxf(1.0, n), 0.05, 0.9)
	jugaste = true
	_panel_descanso.queue_free()
	_contar("46'  " + (" ".join(relato) if not relato.is_empty() else "Empieza el segundo tiempo."))
	_estado = "corriendo"
	minuto = 45.5
	_pausa = 0.8
	_actualizar()
