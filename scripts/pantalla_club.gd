extends RefCounted
## La sección "Club" del hub: todo lo del club en un solo lugar.
##  - Estadio: dibujo, nivel 1 a 5, gente que va y botón para ampliarlo.
##  - Afición: ánimo (barra de color) y qué efecto tiene.
##  - Entradas: barato, normal o caro.
##  - Vitrina de trofeos y Tu carrera (abren su pantalla completa).
## La lógica está en scripts/club.gd y los números en datos/club.gd.

const Estilo = preload("res://scripts/estilo.gd")
const Club = preload("res://scripts/club.gd")
const K = preload("res://datos/club.gd")
const PantallaCarrera = preload("res://scripts/pantalla_carrera.gd")
const IconoTrofeo = preload("res://scripts/icono_trofeo.gd")
const IconoManager = preload("res://scripts/icono_manager.gd")

const COLOR_PRECIO := {"barato": Estilo.VERDE, "normal": Estilo.AZUL, "caro": Estilo.NARANJA}

var hub  # la pantalla hub_manager
## Primer toque en "Ampliar": pide confirmar con un segundo toque.
var _confirmando := false
var _mensaje := ""


func _init(pantalla) -> void:
	hub = pantalla


func mostrar(lista: VBoxContainer, texto: Label) -> void:
	var e = Juego.estadio
	texto.text = "%s  ·  Afición %s" % [Club.nombre_nivel(e.nivel), estado_animo(e.animo)[0].to_lower()]
	var columnas := HBoxContainer.new()
	columnas.add_theme_constant_override("separation", 14)
	lista.add_child(columnas)
	var cols := []
	for ancho in [1.15, 1.0, 0.85]:
		var c := VBoxContainer.new()
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c.size_flags_stretch_ratio = ancho
		c.add_theme_constant_override("separation", 12)
		columnas.add_child(c)
		cols.append(c)
	_estadio(cols[0])
	_aficion(cols[1])
	_entradas(cols[1])
	_vitrina(cols[2])
	_carrera(cols[2])


# ================================================================ ESTADIO

func _estadio(padre: VBoxContainer) -> void:
	var e = Juego.estadio
	var col: VBoxContainer = Estilo.tarjeta(padre, "ESTADIO", Callable(), true, Estilo.DORADO)[1]
	col.add_theme_constant_override("separation", 8)
	var dibujo := DibujoEstadio.new()
	dibujo.nivel = e.nivel
	dibujo.lleno = clampf(float(e.asistencia()) / Club.capacidad(e.nivel), 0.0, 1.0)
	dibujo.obra = e.obra > 0
	var datos_club: Dictionary = Juego.datos_club(Juego.nombre_club)
	dibujo.color = Color.html(str(datos_club.get("color", "#2E7DD7")))
	dibujo.custom_minimum_size = Vector2(0, 140)
	col.add_child(dibujo)

	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 10)
	col.add_child(fila)
	var nombre := Estilo.texto(Club.nombre_nivel(e.nivel), 24, Color.WHITE, true)
	nombre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fila.add_child(nombre)
	fila.add_child(Estilo.chip("NIVEL %d / %d" % [e.nivel, K.CAPACIDAD.size()], Estilo.DORADO, 16, true))

	var gente: int = e.asistencia()
	var cap: int = Club.capacidad(e.nivel)
	var linea := HBoxContainer.new()
	col.add_child(linea)
	var t := Estilo.texto("Gente por partido", 17, Estilo.TEXTO_CLARO)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	linea.add_child(t)
	linea.add_child(Estilo.texto("%s / %s" % [_miles(gente), _miles(cap)], 17, Color.WHITE, true))
	var lleno := float(gente) / cap
	col.add_child(Estilo.barra(gente, cap, Estilo.VERDE if lleno >= 0.98 else (Estilo.AMARILLO if lleno >= 0.75 else Estilo.NARANJA), 14))
	if e.demanda() > cap:
		col.add_child(_parrafo("¡Lleno! %s personas más querían entrar." % _miles(e.demanda() - cap), 17, Estilo.VERDE))
	elif lleno < K.AVISO_SOBRA:
		col.add_child(_parrafo("Sobran lugares: con más ánimo o entradas más baratas va más gente.", 17, Estilo.AMARILLO))

	var plata := HBoxContainer.new()
	plata.add_theme_constant_override("separation", 8)
	col.add_child(plata)
	plata.add_child(Estilo.dato(Juego.dinero_corto(e.ingreso_partido()), "Entradas por partido", Estilo.DORADO, 22))
	plata.add_child(Estilo.dato(Juego.dinero_corto(e.entradas), "Cobrado (llega al final)", Estilo.VERDE, 22))
	for d in plata.get_children():
		d.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	# Ampliar.
	if e.obra > 0:
		col.add_child(Estilo.chip("EN OBRA: NIVEL %d (%s LUGARES)" % [e.obra, _miles(Club.capacidad(e.obra))], Estilo.AMARILLO, 16, true))
		col.add_child(_parrafo("Se inaugura al empezar la próxima temporada.", 17, Estilo.TEXTO_CLARO))
	elif e.nivel >= K.CAPACIDAD.size():
		col.add_child(_parrafo("¡Tienes el estadio más grande posible!", 19, Estilo.VERDE))
	else:
		var sig: int = e.nivel + 1
		var precio: int = e.costo(sig)
		var extra: int = e.ingreso_partido(sig) - e.ingreso_partido()
		col.add_child(_parrafo("Nivel %d: %s lugares · %s por partido" % [sig, _miles(Club.capacidad(sig)),
			("+" + Juego.dinero_corto(extra)) if extra > 0 else "igual (hoy no se llenaría)"], 17, Estilo.TEXTO_CLARO))
		var boton := Button.new()
		boton.custom_minimum_size = Vector2(0, 58)
		boton.add_theme_font_size_override("font_size", 21)
		boton.theme_type_variation = &"BotonPrincipal"
		boton.text = ("¿Seguro? Toca otra vez · %s" if _confirmando else "Ampliar estadio · %s") % Juego.dinero_corto(precio)
		boton.disabled = Juego.dinero < precio
		boton.pressed.connect(_al_tocar_ampliar)
		col.add_child(boton)
		if Juego.dinero < precio:
			col.add_child(_parrafo("Te faltan %s." % Juego.dinero_corto(precio - Juego.dinero), 17, Estilo.ROJO))
		elif _confirmando:
			var cancelar := Button.new()
			cancelar.text = "Cancelar"
			cancelar.custom_minimum_size = Vector2(0, 50)
			cancelar.pressed.connect(func():
				_confirmando = false
				hub.refrescar_seccion())
			col.add_child(cancelar)
	if _mensaje != "":
		col.add_child(_parrafo(_mensaje, 19, Estilo.VERDE))
		_mensaje = ""


func _al_tocar_ampliar() -> void:
	if not _confirmando:
		_confirmando = true
		hub.refrescar_seccion()
		return
	_confirmando = false
	if Juego.estadio.mejorar():
		_mensaje = "¡Empezó la obra! El estadio nuevo estará listo la próxima temporada."
	hub.refrescar_seccion()


# ================================================================ AFICIÓN

## [nombre, color] del ánimo.
static func estado_animo(v: float) -> Array:
	if v >= K.ANIMO_FELIZ:
		return ["Eufórica", Estilo.DORADO]
	if v >= 60.0:
		return ["Contenta", Estilo.VERDE]
	if v >= 45.0:
		return ["Tranquila", Estilo.AZUL]
	if v >= 25.0:
		return ["Molesta", Estilo.NARANJA]
	return ["Furiosa", Estilo.ROJO]


func _aficion(padre: VBoxContainer) -> void:
	var e = Juego.estadio
	var estado := estado_animo(e.animo)
	var col: VBoxContainer = Estilo.tarjeta(padre, "AFICIÓN", Callable(), false, estado[1])[1]
	col.add_theme_constant_override("separation", 8)
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 10)
	col.add_child(fila)
	var cara := Cara.new()
	cara.animo = e.animo
	cara.color = estado[1]
	cara.custom_minimum_size = Vector2(54, 54)
	fila.add_child(cara)
	var textos := VBoxContainer.new()
	textos.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	textos.add_theme_constant_override("separation", 2)
	fila.add_child(textos)
	textos.add_child(Estilo.texto(estado[0], 26, estado[1], true))
	textos.add_child(Estilo.texto("Ánimo %d de 100" % roundi(e.animo), 17, Estilo.TEXTO_CLARO))
	col.add_child(Estilo.barra(e.animo, 100.0, estado[1], 18))
	col.add_child(_parrafo("Sube cuando ganas (los derbis valen doble) y baja con las rachas malas.", 16, Estilo.GRIS))

	var efectos := HFlowContainer.new()
	efectos.add_theme_constant_override("h_separation", 6)
	efectos.add_theme_constant_override("v_separation", 6)
	col.add_child(efectos)
	var local: float = (e.factor_local() - 1.0) * 100.0
	efectos.add_child(Estilo.chip("De local: %s%.1f%%" % ["+" if local >= 0.0 else "", local],
		Estilo.VERDE if local > 0.05 else (Estilo.ROJO if local < -0.05 else Estilo.GRIS), 16))
	var dir: float = e.efecto_directiva()
	if dir < 0.0:
		efectos.add_child(Estilo.chip("Presiona a la directiva", Estilo.ROJO, 16))
	elif dir > 0.0:
		efectos.add_child(Estilo.chip("La directiva, feliz", Estilo.VERDE, 16))
	if e.racha >= 3:
		efectos.add_child(Estilo.chip("%d victorias seguidas" % e.racha, Estilo.DORADO, 16))
	elif e.racha <= -3:
		efectos.add_child(Estilo.chip("%d derrotas seguidas" % -e.racha, Estilo.ROJO, 16))


func _entradas(padre: VBoxContainer) -> void:
	var e = Juego.estadio
	var col: VBoxContainer = Estilo.tarjeta(padre, "PRECIO DE LAS ENTRADAS", Callable(), true, COLOR_PRECIO[e.precio])[1]
	col.add_theme_constant_override("separation", 8)
	var botones := HBoxContainer.new()
	botones.add_theme_constant_override("separation", 8)
	col.add_child(botones)
	for p in ["barato", "normal", "caro"]:
		var b := Button.new()
		b.text = str(K.PRECIOS[p][0])
		b.custom_minimum_size = Vector2(0, 54)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 21)
		var color: Color = COLOR_PRECIO[p]
		var elegido: bool = p == e.precio
		for estado in ["normal", "hover", "pressed", "focus"]:
			var caja := Estilo.caja(color if elegido else Color(color, 0.14), 10)
			caja.set_border_width_all(2)
			caja.border_color = color
			b.add_theme_stylebox_override(estado, caja)
		for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			b.add_theme_color_override(c, Estilo.OSCURO if elegido else color)
		if not elegido:
			b.pressed.connect(func():
				Juego.estadio.cambiar_precio(p)
				hub.refrescar_seccion())
		botones.add_child(b)
	var textos := {
		"barato": "Va más gente y la afición se pone contenta, pero cada entrada deja menos plata.",
		"normal": "Precio de siempre: no cambia el ánimo.",
		"caro": "Cada entrada deja más plata, pero va menos gente y la afición se enoja de a poco.",
	}
	col.add_child(_parrafo(textos[e.precio], 17, Estilo.TEXTO_CLARO))


# ================================================================ VITRINA Y CARRERA

func _vitrina(padre: VBoxContainer) -> void:
	var col: VBoxContainer = Estilo.tarjeta(padre, "VITRINA DE TROFEOS", hub._abrir_vitrina.bind("club"), false, Estilo.DORADO)[1]
	var total := 0
	for t in Juego.trofeos_club(Juego.nombre_club):
		total += int(t[1])
	var tuyos := 0
	for t in Juego.trofeos_manager():
		tuyos += int(t[1])
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 12)
	col.add_child(fila)
	var icono := IconoTrofeo.new()
	icono.custom_minimum_size = Vector2(52, 60)
	fila.add_child(icono)
	var textos := VBoxContainer.new()
	textos.add_theme_constant_override("separation", 0)
	fila.add_child(textos)
	textos.add_child(Estilo.texto("%d título%s" % [total, "" if total == 1 else "s"], 26, Estilo.DORADO, true))
	textos.add_child(Estilo.texto("Tuyos como mánager: %d" % tuyos, 16, Estilo.TEXTO_CLARO))
	col.add_child(_boton("Ver la vitrina", hub._abrir_vitrina.bind("club")))


func _carrera(padre: VBoxContainer) -> void:
	var c = Juego.carrera
	var col: VBoxContainer = Estilo.tarjeta(padre, "TU CARRERA", PantallaCarrera.estadisticas.bind(hub), true, Estilo.AZUL)[1]
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 12)
	col.add_child(fila)
	var icono := IconoManager.new()
	icono.custom_minimum_size = Vector2(48, 56)
	fila.add_child(icono)
	var barras := VBoxContainer.new()
	barras.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fila.add_child(barras)
	if c.eres_dueno():
		barras.add_child(Estilo.texto("Eres el dueño del club", 17, Estilo.VERDE, true))
	else:
		barras.add_child(PantallaCarrera.barra("Directiva", c.confianza, PantallaCarrera.color_confianza(c.confianza), 15))
	barras.add_child(PantallaCarrera.barra("Tu fama", c.fama, Estilo.DORADO, 15))
	col.add_child(_boton("Ver tu carrera", PantallaCarrera.estadisticas.bind(hub)))


# ================================================================ AYUDAS

func _boton(texto: String, al_tocar: Callable) -> Button:
	var b := Button.new()
	b.text = texto
	b.custom_minimum_size = Vector2(0, 50)
	b.add_theme_font_size_override("font_size", 20)
	b.pressed.connect(al_tocar)
	return b


func _parrafo(texto: String, tam: int, color: Color) -> Label:
	var l := Estilo.texto(texto, tam, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


static func _miles(n: int) -> String:
	var s := str(n)
	var r := ""
	while s.length() > 3:
		r = "." + s.substr(s.length() - 3) + r
		s = s.substr(0, s.length() - 3)
	return s + r


## Estadio visto desde arriba: cancha al medio y una tribuna por nivel, con
## la gente (puntos de color) según lo lleno que esté. Con obra, una grúa.
class DibujoEstadio extends Control:
	var nivel := 1
	var lleno := 1.0
	var obra := false
	var color := Color(0.18, 0.49, 0.84)

	func _draw() -> void:
		var alto := size.y
		var ancho := minf(size.x, alto * 2.3)
		var r := Rect2(Vector2((size.x - ancho) / 2.0, 0), Vector2(ancho, alto))
		var gente := color if color.get_luminance() > 0.3 else color.lightened(0.35)
		var semilla := 7
		# La cancha tiene siempre el mismo tamaño; cada nivel suma una tribuna
		# alrededor (el nivel 5 llena todo el dibujo).
		var paso := alto * 0.06
		var cancha := r.grow(-5.0 * paso - 2.0)
		for i in range(nivel, 0, -1):
			var anillo := cancha.grow(i * paso + 2.0)
			var base := Color(0.3, 0.36, 0.46) if i % 2 == 0 else Color(0.37, 0.44, 0.55)
			draw_rect(anillo, base, true)
			if i == nivel:
				draw_rect(anillo, gente.darkened(0.15), false, 3.0)
		# Gente: puntitos del color del club (y blancos) según lo lleno.
		for i in nivel:
			var medio := cancha.grow(i * paso + 2.0 + paso * 0.5)
			var lados := [[medio.position, Vector2(medio.end.x, medio.position.y)], [Vector2(medio.position.x, medio.end.y), medio.end],
				[medio.position, Vector2(medio.position.x, medio.end.y)], [Vector2(medio.end.x, medio.position.y), medio.end]]
			for l in lados:
				var largo: float = (l[1] - l[0]).length()
				var n := int(largo / 6.5)
				for k in n:
					semilla = (semilla * 1103515245 + 12345) % 2147483648
					if float(semilla % 1000) / 1000.0 < lleno:
						var punto: Vector2 = l[0].lerp(l[1], (k + 0.5) / n)
						draw_circle(punto, 2.6, gente if semilla % 4 != 0 else Color(0.97, 0.97, 0.97))
		# Cancha.
		draw_rect(cancha, Color(0.2, 0.6, 0.3), true)
		for k in 6:
			if k % 2 == 1:
				var f := Rect2(cancha.position + Vector2(cancha.size.x * k / 6.0, 0), Vector2(cancha.size.x / 6.0, cancha.size.y))
				draw_rect(f, Color(0.18, 0.55, 0.27), true)
		var blanco := Color(1, 1, 1, 0.85)
		draw_rect(cancha.grow(-3), blanco, false, 1.5)
		var c := cancha.get_center()
		draw_line(Vector2(c.x, cancha.position.y + 3), Vector2(c.x, cancha.end.y - 3), blanco, 1.5)
		draw_arc(c, cancha.size.y * 0.16, 0, TAU, 24, blanco, 1.5)
		var area := Vector2(cancha.size.x * 0.12, cancha.size.y * 0.45)
		draw_rect(Rect2(Vector2(cancha.position.x + 3, c.y - area.y / 2), area), blanco, false, 1.5)
		draw_rect(Rect2(Vector2(cancha.end.x - 3 - area.x, c.y - area.y / 2), area), blanco, false, 1.5)
		if obra:
			# Grúa amarilla en una esquina.
			var a := Color(0.98, 0.8, 0.25)
			var p0 := Vector2(r.end.x - ancho * 0.12, r.end.y - 4)
			var p1 := Vector2(p0.x, r.position.y + 6)
			draw_line(p0, p1, a, 4.0)
			draw_line(p1 + Vector2(-ancho * 0.25, 0), p1 + Vector2(ancho * 0.08, 0), a, 4.0)
			draw_line(p1 + Vector2(-ancho * 0.2, 0), p1 + Vector2(-ancho * 0.2, alto * 0.3), Color(0.9, 0.9, 0.9), 1.5)
			draw_rect(Rect2(p1 + Vector2(-ancho * 0.2 - 6, alto * 0.3), Vector2(12, 9)), a, true)


## Carita de la afición: sonríe o se enoja según el ánimo.
class Cara extends Control:
	var animo := 60.0
	var color := Color.GREEN

	func _draw() -> void:
		var r := minf(size.x, size.y) / 2.0 - 2.0
		var c := size / 2.0
		draw_circle(c, r, color)
		draw_arc(c, r, 0, TAU, 32, color.darkened(0.35), 2.5)
		var oscuro := Color(0.08, 0.1, 0.14)
		draw_circle(c + Vector2(-r * 0.35, -r * 0.2), r * 0.11, oscuro)
		draw_circle(c + Vector2(r * 0.35, -r * 0.2), r * 0.11, oscuro)
		# Boca: curva hacia arriba (feliz) o hacia abajo (enojada).
		var curva := clampf((animo - 45.0) / 40.0, -1.0, 1.0)
		var puntos := PackedVector2Array()
		for i in 13:
			var t := -1.0 + i / 6.0
			puntos.append(c + Vector2(t * r * 0.45, r * 0.35 + curva * r * 0.22 * (1.0 - t * t) - curva * r * 0.08))
		draw_polyline(puntos, oscuro, 3.0, true)
		if animo < K.ANIMO_ENOJO:
			draw_line(c + Vector2(-r * 0.55, -r * 0.5), c + Vector2(-r * 0.18, -r * 0.35), oscuro, 2.5)
			draw_line(c + Vector2(r * 0.55, -r * 0.5), c + Vector2(r * 0.18, -r * 0.35), oscuro, 2.5)
