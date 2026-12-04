extends RefCounted
## La sección "Entrenar" del hub: arriba las instalaciones de entrenamiento
## (nivel, efecto y botón para mejorarlas) y abajo todos tus jugadores con
## su país, puesto, edad, media y potencial.
## Lo que hacen las instalaciones está en scripts/instalaciones.gd y los
## números en datos/instalaciones.gd.

const DORADO := Color(0.961, 0.773, 0.259)
const VERDE := Color(0.18, 0.8, 0.44)
const ROJO := Color(0.91, 0.3, 0.24)
const GRIS := Color(0.75, 0.75, 0.75)
const Bandera = preload("res://scripts/bandera.gd")
const Instalaciones = preload("res://scripts/instalaciones.gd")
const I = preload("res://datos/instalaciones.gd")
const A = preload("res://datos/ajustes.gd")

var hub  # la pantalla hub_manager
## Primer toque en "Mejorar": pide confirmar con un segundo toque.
var _confirmando := false
var _mensaje := ""
var _mensaje_ok := true


func _init(pantalla) -> void:
	hub = pantalla


func mostrar(lista: VBoxContainer, texto: Label) -> void:
	texto.text = "Mejora tus instalaciones y sigue el crecimiento de tus jugadores. Toca un jugador para ver su carta."
	_instalaciones(lista)
	_jugadores(lista)


# ================================================================ INSTALACIONES

func _instalaciones(lista: VBoxContainer) -> void:
	var inst = Juego.instalaciones
	var club: String = Juego.nombre_club
	var n: int = inst.nivel(club)

	var panel := PanelContainer.new()
	panel.theme_type_variation = &"Tarjeta"
	lista.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	panel.add_child(col)

	var titulo := _etiqueta("INSTALACIONES DE ENTRENAMIENTO", 22, DORADO)
	titulo.theme_type_variation = &"TextoEtiqueta"
	col.add_child(titulo)

	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 16)
	col.add_child(fila)
	fila.add_child(_etiqueta("Nivel %d" % n, 44, Color.WHITE))
	var barra := ProgressBar.new()
	barra.min_value = 0
	barra.max_value = I.NIVEL_MAXIMO
	barra.value = n
	barra.show_percentage = false
	barra.custom_minimum_size = Vector2(0, 22)
	barra.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	barra.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var lleno := StyleBoxFlat.new()
	lleno.bg_color = _color_nivel(n)
	lleno.set_corner_radius_all(8)
	barra.add_theme_stylebox_override("fill", lleno)
	var fondo := StyleBoxFlat.new()
	fondo.bg_color = Color(1, 1, 1, 0.12)
	fondo.set_corner_radius_all(8)
	barra.add_theme_stylebox_override("background", fondo)
	fila.add_child(barra)
	fila.add_child(_etiqueta("/ %d" % I.NIVEL_MAXIMO, 26, GRIS))

	col.add_child(_parrafo(_texto_categoria(n), 22, _color_nivel(n)))

	# Comparación con la liga.
	var ranking: Array = inst.ranking_liga()
	var puesto := 1
	for i in ranking.size():
		if ranking[i].club == club:
			puesto = i + 1
	if ranking.size() > 1:
		var mejor: Dictionary = ranking[0] if ranking[0].club != club else ranking[1]
		col.add_child(_parrafo("Puesto %d de %d en %s  ·  %s: nivel %d" % [puesto, ranking.size(),
			Juego.nombre_division(), "Mejor" if ranking[0].club != club else "Siguiente", mejor.nivel], 20, GRIS))

	# Efecto actual.
	col.add_child(_parrafo(_texto_efecto(float(n)), 20, Color.WHITE))
	var efectivo: float = inst.nivel_efectivo(club)
	if inst.jornadas > 0 and absf(efectivo - n) >= 0.05:
		col.add_child(_parrafo("Nivel promedio de esta temporada: %.1f (es el que cuenta al final del año: la mejora vale solo para las jornadas que quedan)." % efectivo, 18, GRIS))

	# Botón de mejora.
	if n >= I.NIVEL_MAXIMO:
		col.add_child(_parrafo("¡Tienes las mejores instalaciones posibles!", 22, VERDE))
	else:
		var precio: int = Instalaciones.costo(n)
		col.add_child(_parrafo("Con el nivel %d: %s" % [n + 1, _texto_efecto_corto(float(n + 1))], 18, GRIS))
		var boton := Button.new()
		boton.custom_minimum_size = Vector2(0, 84)
		boton.add_theme_font_size_override("font_size", 26)
		boton.theme_type_variation = &"BotonPrincipal"
		if Juego.dinero < precio:
			boton.text = "Mejorar al nivel %d · %s" % [n + 1, Juego.dinero_corto(precio)]
			boton.disabled = true
			col.add_child(boton)
			col.add_child(_parrafo("Te faltan %s (tienes %s)." % [Juego.dinero_corto(precio - Juego.dinero),
				Juego.dinero_corto(Juego.dinero)], 20, ROJO))
		else:
			if _confirmando:
				boton.text = "¿Seguro? Toca otra vez para pagar %s" % Juego.dinero_corto(precio)
			else:
				boton.text = "Mejorar al nivel %d · %s" % [n + 1, Juego.dinero_corto(precio)]
			boton.pressed.connect(_al_tocar_mejorar)
			col.add_child(boton)
			col.add_child(_parrafo("Sale de tu presupuesto (tienes %s). Cada nivel cuesta un 16%% más que el anterior." % Juego.dinero_corto(Juego.dinero), 18, GRIS))
			if _confirmando:
				var cancelar := Button.new()
				cancelar.text = "Cancelar"
				cancelar.custom_minimum_size = Vector2(0, 60)
				cancelar.pressed.connect(func():
					_confirmando = false
					hub.refrescar_seccion())
				col.add_child(cancelar)
	if _mensaje != "":
		col.add_child(_parrafo(_mensaje, 22, VERDE if _mensaje_ok else ROJO))
		_mensaje = ""


func _al_tocar_mejorar() -> void:
	if not _confirmando:
		_confirmando = true
		hub.refrescar_seccion()
		return
	_confirmando = false
	var r: Dictionary = Juego.instalaciones.mejorar()
	_mensaje = r.texto
	_mensaje_ok = r.ok
	hub.refrescar_seccion()


func _texto_categoria(n: int) -> String:
	if n >= 46:
		return "Élite mundial"
	if n >= 40:
		return "De primer nivel"
	if n >= 32:
		return "Buenas (nivel Premier)"
	if n >= 24:
		return "Correctas (nivel Championship)"
	if n >= 14:
		return "Modestas (nivel League One)"
	return "Básicas"


func _color_nivel(n: int) -> Color:
	if n >= 40:
		return VERDE
	if n >= 28:
		return DORADO
	if n >= 15:
		return Color(0.9, 0.55, 0.2)
	return ROJO


## "Tus jugadores crecen al 110% del ritmo normal..."
func _texto_efecto(n: float) -> String:
	var crec := Instalaciones.mult_crecimiento(n)
	var banco := Instalaciones.sin_minutos(n) / A.CRECIMIENTO_SIN_MINUTOS * crec
	var bajada := Instalaciones.mult_bajada(n)
	var texto := "Efecto en tus jugadores: los que juegan crecen al %d%% del ritmo normal; los que casi no juegan, al %d%%. " % [
		roundi(crec * 100.0), roundi(banco * 100.0)]
	if bajada < 1.0:
		texto += "Los veteranos pierden un %d%% menos por la edad." % roundi((1.0 - bajada) * 100.0)
	elif bajada > 1.0:
		texto += "Los veteranos pierden un %d%% más por la edad." % roundi((bajada - 1.0) * 100.0)
	var pot := Instalaciones.extra_cantera(n)
	if absf(pot) >= 0.5:
		texto += " Los juveniles de tu cantera salen con %s%.0f de potencial." % ["+" if pot > 0 else "", pot]
	return texto


func _texto_efecto_corto(n: float) -> String:
	var crec := Instalaciones.mult_crecimiento(n)
	var banco := Instalaciones.sin_minutos(n) / A.CRECIMIENTO_SIN_MINUTOS * crec
	return "crecen al %d%% (los que no juegan, al %d%%)" % [roundi(crec * 100.0), roundi(banco * 100.0)]


# ================================================================ JUGADORES

func _jugadores(lista: VBoxContainer) -> void:
	var jugadores: Array = Juego.plantilla_de(Juego.nombre_club)
	var titulo := _etiqueta("TUS JUGADORES (%d)" % jugadores.size(), 22, DORADO)
	titulo.theme_type_variation = &"TextoEtiqueta"
	lista.add_child(titulo)
	if jugadores.is_empty():
		lista.add_child(_parrafo("Tu club todavía no tiene jugadores. Puedes ficharlos en Fichajes.", 22, GRIS))
		return
	var anchos := [64, 0, 48, 60, 92]
	var cabecera: HBoxContainer = hub._fila(["POS", "JUGADOR", "ED", "MED", "POT"], anchos, true, 20)
	var hueco := Control.new()
	hueco.custom_minimum_size = Vector2(40, 0)
	cabecera.add_child(hueco)
	cabecera.move_child(hueco, 0)
	lista.add_child(cabecera)
	for grupo in ["POR", "DEF", "MED", "DEL"]:
		var del_grupo := jugadores.filter(func(j): return j.pos == grupo)
		del_grupo.sort_custom(func(a, b): return a.media > b.media)
		for j in del_grupo:
			lista.add_child(_fila_jugador(j, anchos))
	lista.add_child(_parrafo("MED: media actual. POT: hasta dónde puede llegar, a ojo: el potencial de verdad está en algún lugar de ese rango. Los jóvenes son una incógnita; el rango se achica cuanto más tiempo llevan en tu club y mejores son tus instalaciones. En verde los que pueden crecer mucho. El potencial sube o baja con los minutos y el rendimiento.", 18, GRIS))


func _fila_jugador(j: Dictionary, anchos: Array) -> Button:
	var nombre: String = j.nombre
	if str(j.get("cedido_de", "")) != "":
		nombre += " (cedido)"
	var fila: HBoxContainer = hub._fila([j.puesto, nombre, j.edad, j.media, Juego.texto_potencial(j)], anchos, false, 22)
	var bandera := Bandera.new()
	bandera.codigo = Juego.nacionalidad(j)
	bandera.custom_minimum_size = Vector2(40, 26)
	bandera.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	fila.add_child(bandera)
	fila.move_child(bandera, 0)
	var etiqueta_pot: Label = fila.get_child(5)
	var rango: Array = Juego.rango_potencial(j)
	if int(rango[1]) - int(j.media) >= 8:
		etiqueta_pot.add_theme_color_override("font_color", VERDE)
	elif int(rango[1]) - int(j.media) >= 3:
		etiqueta_pot.add_theme_color_override("font_color", Color(0.75, 0.9, 0.5))
	var etiqueta_media: Label = fila.get_child(4)
	etiqueta_media.add_theme_color_override("font_color", DORADO)
	var boton := Button.new()
	boton.flat = true
	boton.custom_minimum_size = Vector2(0, 52)
	boton.pressed.connect(hub._mostrar_carta.bind(j))
	fila.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fila.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for hijo in fila.get_children():
		hijo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boton.add_child(fila)
	return boton


# ================================================================ AYUDAS

func _etiqueta(texto: String, tam: int, color: Color) -> Label:
	var l := Label.new()
	l.text = texto
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", color)
	return l


func _parrafo(texto: String, tam: int, color: Color) -> Label:
	var l := _etiqueta(texto, tam, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l
