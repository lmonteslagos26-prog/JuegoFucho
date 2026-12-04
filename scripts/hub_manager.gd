extends Control
## El "hub" del mánager: la pantalla central de tu carrera.
## En Inicio, arriba ves tu club y tu dinero (en las demás secciones no, para
## dejar más espacio); abajo una barra para moverte entre secciones.
## Secciones: "Inicio", "Plantilla" (tácticas), "Entrenar" (instalaciones y
## lista de jugadores), "Fichajes", "Tabla" y "Club" (estadio, afición,
## entradas, vitrina de trofeos y tu carrera).

const TEXTOS_SECCIONES := {}
const PantallaFichajes = preload("res://scripts/pantalla_fichajes.gd")
var fichajes = PantallaFichajes.new(self)
const PantallaTacticas = preload("res://scripts/pantalla_tacticas.gd")
const FichaTactica = preload("res://scripts/ficha_tactica.gd")
var tacticas_ui = PantallaTacticas.new(self)
const PantallaEntrenamiento = preload("res://scripts/pantalla_entrenamiento.gd")
var entrenamiento = PantallaEntrenamiento.new(self)
const PantallaClub = preload("res://scripts/pantalla_club.gd")
var club_ui = PantallaClub.new(self)
const Bandera = preload("res://scripts/bandera.gd")
const Paises = preload("res://datos/paises.gd")
const Cal = preload("res://datos/calendario.gd")
const IconoTrofeo = preload("res://scripts/icono_trofeo.gd")
const Escudo = preload("res://scripts/escudo.gd")
const EstanteTrofeos = preload("res://scripts/estante_trofeos.gd")
const PantallaPartido = preload("res://scripts/partido.gd")
const PantallaNotas = preload("res://scripts/notas_partido.gd")
const PantallaCarrera = preload("res://scripts/pantalla_carrera.gd")
const IconoManager = preload("res://scripts/icono_manager.gd")
const Estilo = preload("res://scripts/estilo.gd")

@onready var pagina_inicio: Control = %PaginaInicio
@onready var pagina_otra: Control = %PaginaOtra

const DORADO := Color(0.961, 0.773, 0.259)
const NOMBRES_POSICION := {"POR": "Portero", "DEF": "Defensa", "MED": "Medio", "DEL": "Delantero"}
var _seccion_actual: String = "Inicio"
## Qué muestra la sección Tabla: "Tabla", "Goleadores", "Asistencias" o "Mejores"
var _vista_tabla: String = "Tabla"
## Ancho máximo de las listas en pantallas anchas (horizontal).
const ANCHO_LISTAS := 1180


func _ready() -> void:
	_crear_inicio()
	%BotonJugar.pressed.connect(_al_tocar_jugar)
	%BotonMenu.pressed.connect(_al_tocar_menu)
	for boton in %BotonesNav.get_children():
		boton.pressed.connect(_al_elegir_seccion.bind(String(boton.name)))
	_pintar_barras()
	%TituloSeccion.get_parent().add_child(Estilo.marca(VERDE_UI, 40))
	%TituloSeccion.get_parent().move_child(%TituloSeccion.get_parent().get_child(-1), 0)
	_actualizar_datos()
	_al_elegir_seccion("Inicio")
	if Juego.carrera.despedido:
		PantallaCarrera.ofertas(self, _volver_al_hub)


## Color de cada sección en la barra de abajo.
const COLOR_SECCION := {"Inicio": Estilo.VERDE, "Plantilla": Estilo.AZUL, "Entrenar": Estilo.NARANJA,
	"Fichajes": Estilo.DORADO, "Tabla": Estilo.MORADO, "Club": Estilo.ROJO}


## Barras de arriba y abajo con color: arriba más angosta (deja espacio a
## las tarjetas) con una línea verde; abajo cada sección es una pastilla de
## su color, y la elegida queda rellena.
func _pintar_barras() -> void:
	var arriba := Estilo.caja(Color(0.043, 0.078, 0.133), 0)
	arriba.content_margin_left = 24
	arriba.content_margin_right = 20
	arriba.content_margin_top = 8
	arriba.content_margin_bottom = 8
	arriba.border_width_bottom = 3
	arriba.border_color = Color(Estilo.VERDE, 0.7)
	%BarraSuperior.add_theme_stylebox_override("panel", arriba)
	%NombreClub.add_theme_font_size_override("font_size", 28)
	%InfoCarrera.add_theme_font_size_override("font_size", 19)
	%InfoCarrera.add_theme_color_override("font_color", Estilo.TEXTO_CLARO)
	%Dinero.add_theme_font_size_override("font_size", 28)
	Estilo.pintar_boton(%BotonMenu, Estilo.AZUL, false, 20, 12, Vector2(22, 8))
	var abajo := Estilo.caja(Color(0.043, 0.078, 0.133), 0)
	abajo.content_margin_left = 14
	abajo.content_margin_right = 14
	abajo.content_margin_top = 8
	abajo.content_margin_bottom = 4
	abajo.border_width_top = 2
	abajo.border_color = Color(1, 1, 1, 0.08)
	%BotonesNav.get_parent().get_parent().add_theme_stylebox_override("panel", abajo)
	%BotonesNav.add_theme_constant_override("separation", 10)
	for boton in %BotonesNav.get_children():
		Estilo.pintar_boton(boton, COLOR_SECCION.get(String(boton.name), Estilo.AZUL), false, 20, 14, Vector2(6, 9))


func _actualizar_datos() -> void:
	%NombreClub.text = Juego.nombre_club
	var escudo_club = $Columna/BarraSuperior/Margen/Fila/Escudo
	escudo_club.configurar(Juego.datos_club(Juego.nombre_club))
	escudo_club.custom_minimum_size = Vector2(46, 54)
	var jornada_mostrar := mini(Juego.jornada, Juego.total_jornadas())
	%InfoCarrera.text = "%s  ·  Temporada %d  ·  Jornada %d/%d" % [
		Juego.nombre_division(), Juego.temporada, jornada_mostrar, Juego.total_jornadas()]
	%Dinero.text = Juego.dinero_con_formato()
	var terminada: bool = Juego.temporada_terminada()
	var prox: Array = [] if terminada else Juego.temp.proximos_partidos(8)
	_llenar_partido(prox[0] if not prox.is_empty() else {}, terminada)
	_llenar_calendario(prox.slice(1, 8), terminada)
	_llenar_temporada()
	_llenar_tactica()
	_llenar_retos(terminada)
	_llenar_novedades()


# ------------------------------------------------------- Inicio: tarjetas
## Inicio es un tablero de tarjetas en 3 columnas, todas del mismo estilo:
## una franja de título arriba y un panel de contraste debajo para que el
## texto resalte. La última tarjeta de cada columna se estira para que las
## tres columnas terminen a la misma altura.
const VERDE_UI := Estilo.VERDE
const ROJO_UI := Estilo.ROJO
const AZUL_UI := Estilo.AZUL
const AMARILLO_UI := Estilo.AMARILLO
const GRIS_UI := Estilo.GRIS
const TEXTO_CLARO := Estilo.TEXTO_CLARO
const COMP_CORTO := {"fa_cup": ["Copa FA", Color(0.94, 0.42, 0.38)], "copa_liga": ["Copa Liga", Color(0.35, 0.64, 0.98)],
	"champions": ["Campeones", Color(0.68, 0.55, 1.0)]}

var _etiqueta_partido: Label
var _escudos_partido: Array = []
var _chips_partido: Array = []
var _estrellas_partido: Array = []
var _info_partido: Label
var _chip_comp_partido: Label
var _lista_calendario: VBoxContainer
var _caja_temporada: VBoxContainer
var _caja_tactica: VBoxContainer
var _tarjeta_retos: Control
var _lista_retos: VBoxContainer
var _caja_novedades: VBoxContainer


## Estrellas de nivel (0 a 5, de a media estrella), dibujadas.
class Estrellas extends Control:
	var valor := 3.0

	func _estrella(c: Vector2, r: float, mitad: bool) -> PackedVector2Array:
		var pts := PackedVector2Array()
		for i in 10:
			var ang := -PI / 2.0 + i * PI / 5.0
			var rr := r if i % 2 == 0 else r * 0.45
			var p := c + Vector2(cos(ang), sin(ang)) * rr
			if mitad:
				p.x = minf(p.x, c.x)
			pts.append(p)
		return pts

	func _draw() -> void:
		var r := size.y / 2.0
		for i in 5:
			var c := Vector2(r + i * r * 2.2, r)
			draw_colored_polygon(_estrella(c, r, false), Color(1, 1, 1, 0.18))
			if valor >= i + 1:
				draw_colored_polygon(_estrella(c, r, false), Color(0.98, 0.8, 0.25))
			elif valor >= i + 0.5:
				draw_colored_polygon(_estrella(c, r, true), Color(0.98, 0.8, 0.25))


static func _estilo_caja(color: Color, radio: int, arriba := true, abajo := true) -> StyleBoxFlat:
	return Estilo.caja(color, radio, arriba, abajo)


func _texto(texto: String, tam: int, color: Color = Color.WHITE, negrita := false) -> Label:
	return Estilo.texto(texto, tam, color, negrita)


## Una pastilla de color con texto (L/V, competición, DEF 78...).
func _chip(texto: String, color: Color, tam: int = 15, relleno := false) -> PanelContainer:
	return Estilo.chip(texto, color, tam, relleno)


## Tarjeta con franja de título (ver scripts/estilo.gd). Devuelve [tarjeta, cuerpo, etiqueta].
func _tarjeta_inicio(padre: Control, titulo: String, al_tocar: Callable = Callable(), estirar := false) -> Array:
	return Estilo.tarjeta(padre, titulo, al_tocar, estirar)


var _por_nombrar: Array = []


## Nombre único (%BotonJugar, %Resultado...) para nodos creados con código:
## se aplica al final de _crear_inicio, cuando ya están en el árbol.
func _unico(nodo: Node, nombre: String) -> void:
	nodo.name = nombre
	_por_nombrar.append(nodo)


func _crear_inicio() -> void:
	var columnas := []
	for ancho in [1.2, 1.0, 1.0]:
		var c := VBoxContainer.new()
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c.size_flags_stretch_ratio = ancho
		c.add_theme_constant_override("separation", 12)
		pagina_inicio.add_child(c)
		columnas.append(c)
	# --- Próximo partido
	var t := _tarjeta_inicio(columnas[0], "PRÓXIMO PARTIDO")
	_etiqueta_partido = t[2]
	_chip_comp_partido = _texto("", 15, VERDE_UI, true)
	t[2].get_parent().add_child(_chip_comp_partido)
	var cuerpo: VBoxContainer = t[1]
	cuerpo.add_theme_constant_override("separation", 8)
	var equipos := HBoxContainer.new()
	equipos.add_theme_constant_override("separation", 10)
	cuerpo.add_child(equipos)
	for lado in 2:
		var bloque := HBoxContainer.new()
		bloque.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bloque.add_theme_constant_override("separation", 10)
		var escudo := Escudo.new()
		escudo.custom_minimum_size = Vector2(46, 54)
		escudo.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_escudos_partido.append(escudo)
		var datos := VBoxContainer.new()
		datos.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		datos.add_theme_constant_override("separation", 3)
		var nombre := _texto("", 20, Color.WHITE, true)
		nombre.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_unico(nombre, "TuClub" if lado == 0 else "Rival")
		var estrellas := Estrellas.new()
		estrellas.custom_minimum_size = Vector2(76, 14)
		_estrellas_partido.append(estrellas)
		var chips := HBoxContainer.new()
		chips.add_theme_constant_override("separation", 4)
		_chips_partido.append(chips)
		datos.add_child(nombre)
		datos.add_child(estrellas)
		datos.add_child(chips)
		if lado == 1:
			nombre.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			estrellas.size_flags_horizontal = Control.SIZE_SHRINK_END
			chips.alignment = BoxContainer.ALIGNMENT_END
			bloque.add_child(datos)
			bloque.add_child(escudo)
		else:
			bloque.add_child(escudo)
			bloque.add_child(datos)
		equipos.add_child(bloque)
		if lado == 0:
			var vs := _texto("vs", 18, GRIS_UI, true)
			vs.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			equipos.add_child(vs)
	var abajo := HBoxContainer.new()
	abajo.add_theme_constant_override("separation", 12)
	cuerpo.add_child(abajo)
	_info_partido = _texto("", 16, TEXTO_CLARO)
	_info_partido.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_info_partido.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_info_partido.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	abajo.add_child(_info_partido)
	var jugar := Button.new()
	jugar.theme_type_variation = &"BotonPrincipal"
	jugar.add_theme_font_size_override("font_size", 22)
	jugar.custom_minimum_size = Vector2(190, 50)
	_unico(jugar, "BotonJugar")
	abajo.add_child(jugar)
	# --- Calendario
	t = _tarjeta_inicio(columnas[0], "CALENDARIO", _al_elegir_seccion.bind("Tabla"), true)
	_lista_calendario = t[1]
	_lista_calendario.add_theme_constant_override("separation", 3)
	# --- Tu temporada (objetivo, confianza, posición, copas y racha)
	t = _tarjeta_inicio(columnas[1], "OBJETIVO DE LA DIRECTIVA", PantallaCarrera.estadisticas.bind(self))
	_caja_temporada = t[1]
	var texto := _texto("", 17, Color.WHITE)
	texto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_unico(texto, "Texto")
	_caja_temporada.add_child(texto)
	var puntos := _texto("", 17, Color.WHITE, true)
	_unico(puntos, "Puntos")
	puntos.visible = false
	_caja_temporada.add_child(puntos)
	# --- Táctica
	t = _tarjeta_inicio(columnas[1], "TÁCTICA", _al_elegir_seccion.bind("Plantilla"), true)
	_caja_tactica = t[1]
	# --- Retos
	t = _tarjeta_inicio(columnas[2], "RETOS DE LA TEMPORADA")
	_tarjeta_retos = t[0]
	_lista_retos = t[1]
	_lista_retos.add_theme_constant_override("separation", 6)
	# --- Novedades (último resultado, mercado y titulares)
	t = _tarjeta_inicio(columnas[2], "NOVEDADES", func(): PantallaCarrera.noticias(self), true)
	_caja_novedades = t[1]
	var resultado := _texto("", 16, Color.WHITE)
	resultado.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	resultado.max_lines_visible = 4
	_unico(resultado, "Resultado")
	_caja_novedades.add_child(resultado)
	for nodo in _por_nombrar:
		nodo.owner = self
		nodo.unique_name_in_owner = true


func _vaciar(caja: Node, desde: int = 0) -> void:
	for i in range(caja.get_child_count() - 1, desde - 1, -1):
		var h := caja.get_child(i)
		caja.remove_child(h)
		h.queue_free()


## Media de cada línea (DEF, MED, DEL) de un once.
func _lineas(once: Array) -> Dictionary:
	var suma := {"DEF": 0.0, "MED": 0.0, "DEL": 0.0}
	var n := {"DEF": 0, "MED": 0, "DEL": 0}
	for j in once:
		if j.is_empty() or not suma.has(str(j.pos)):
			continue
		suma[j.pos] += float(j.media)
		n[j.pos] += 1
	var res := {}
	for k in suma:
		res[k] = roundi(suma[k] / maxi(1, n[k]))
	return res


func _llenar_partido(p: Dictionary, terminada: bool) -> void:
	var tag: String = Juego.carrera.etiqueta_partido(p) if not terminada else ""
	_etiqueta_partido.text = "PRÓXIMO PARTIDO" + ("  ·  " + tag if tag != "" else "")
	_etiqueta_partido.add_theme_color_override("font_color", DORADO if tag != "" else Color.WHITE)
	for c in _chips_partido:
		_vaciar(c)
	if p.is_empty():
		%TuClub.text = Juego.nombre_club
		%Rival.text = "Temporada terminada" if terminada else "Sin partidos"
		_info_partido.text = "Mira cómo te fue y empieza la siguiente." if terminada else ""
		%BotonJugar.text = "Ver resumen" if terminada else "Simular"
		_chip_comp_partido.text = ""
		_escudos_partido[0].configurar(Juego.datos_club(Juego.nombre_club))
		_escudos_partido[1].visible = false
		_estrellas_partido[1].visible = false
		_escudos_partido[0].custom_minimum_size = Vector2(46, 54)
		_estrellas_partido[0].valor = _estrellas(Juego.media_de_once(Juego.tacticas.tu_once()))
		return
	_escudos_partido[1].visible = true
	_estrellas_partido[1].visible = true
	var local: String = Juego.nombre_club if p.local else p.rival
	var visita: String = p.rival if p.local else Juego.nombre_club
	%TuClub.text = local
	%Rival.text = visita
	var tuyo := _lineas(Juego.tacticas.tu_once())
	var suyo := _lineas(Juego.titulares(str(p.rival)))
	var lineas := [tuyo, suyo] if p.local else [suyo, tuyo]
	var clubes := [local, visita]
	for lado in 2:
		_escudos_partido[lado].configurar(Juego.datos_club(clubes[lado]))
		_escudos_partido[lado].custom_minimum_size = Vector2(46, 54)
		var otro: Dictionary = lineas[1 - lado]
		var media := 0.0
		for k in ["DEF", "MED", "DEL"]:
			var v: int = lineas[lado][k]
			media += v
			var dif: int = v - int(otro[k])
			var color := VERDE_UI if dif >= 2 else (ROJO_UI if dif <= -2 else AMARILLO_UI)
			_chips_partido[lado].add_child(_chip("%s %d" % [k, v], color, 14))
		_estrellas_partido[lado].valor = _estrellas(media / 3.0)
		_estrellas_partido[lado].queue_redraw()
	var partes: PackedStringArray = str(p.texto).split(" · ")
	var comp := str(p.get("comp", ""))
	_chip_comp_partido.text = COMP_CORTO.get(comp, ["LIGA"])[0].to_upper()
	_chip_comp_partido.add_theme_color_override("font_color", COMP_CORTO.get(comp, ["", VERDE_UI])[1])
	_info_partido.text = "%s\n%s" % [Cal.texto(int(p.dia), false), partes[partes.size() - 1]]
	%BotonJugar.text = "JUGAR"


func _estrellas(media: float) -> float:
	return clampf(roundf((media - 55.0) / 7.0 * 2.0) / 2.0, 0.5, 5.0)


func _llenar_calendario(lista: Array, terminada: bool) -> void:
	_vaciar(_lista_calendario)
	if lista.is_empty():
		_lista_calendario.add_child(_texto("No quedan más partidos esta temporada." if not terminada
			else "Temporada terminada.", 16, GRIS_UI))
		return
	var i := 0
	for p in lista:
		var fila_panel := PanelContainer.new()
		var e := _estilo_caja(Color(1, 1, 1, 0.05 if i % 2 == 0 else 0.0), 6)
		e.content_margin_left = 6
		e.content_margin_right = 6
		fila_panel.add_theme_stylebox_override("panel", e)
		fila_panel.custom_minimum_size = Vector2(0, 30)
		_lista_calendario.add_child(fila_panel)
		var fila := HBoxContainer.new()
		fila.add_theme_constant_override("separation", 8)
		fila_panel.add_child(fila)
		var f: String = Cal.texto(int(p.dia), false)
		var fecha := _texto(f, 15, TEXTO_CLARO, true)
		fecha.custom_minimum_size = Vector2(92, 0)
		fecha.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		fila.add_child(fecha)
		var escudo := Escudo.new()
		escudo.configurar(Juego.datos_club(str(p.rival)))
		escudo.custom_minimum_size = Vector2(20, 24)
		escudo.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		fila.add_child(escudo)
		var rival := _texto(str(p.rival), 16, Color.WHITE)
		rival.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rival.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		rival.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		fila.add_child(rival)
		var lv := _chip("N" if p.get("neutral", false) else ("L" if p.local else "V"),
			GRIS_UI if p.get("neutral", false) else (VERDE_UI if p.local else AZUL_UI), 13, true)
		lv.custom_minimum_size = Vector2(26, 0)
		fila.add_child(lv)
		var comp := str(p.get("comp", ""))
		var dato: Array = COMP_CORTO.get(comp, ["Liga", VERDE_UI])
		var chip := _chip(dato[0], dato[1], 13)
		chip.custom_minimum_size = Vector2(92, 0)
		fila.add_child(chip)
		i += 1


func _llenar_temporada() -> void:
	var c = Juego.carrera
	%Texto.text = Juego.texto_objetivo()
	_vaciar(_caja_temporada, 2)
	if not c.eres_dueno():
		_caja_temporada.add_child(PantallaCarrera.barra("Confianza de la directiva", c.confianza,
			PantallaCarrera.color_confianza(c.confianza), 15))
	%Puntos.text = "Vas %dº con %d puntos." % [Juego.posicion_actual(), Juego.puntos]
	var filas := [[str(Juego.liga_actual().nombre), "%dº · %d pts" % [Juego.posicion_actual(), Juego.puntos], VERDE_UI]]
	var copas: Dictionary = Juego.temp.estado_copas()
	for comp in copas:
		var estado := str(copas[comp]).replace("Sigue en carrera: ", "").replace("Eliminado en: ", "Fuera en ").replace(" (enero)", "")
		var color: Color = COMP_CORTO.get(comp, ["", VERDE_UI])[1]
		if str(copas[comp]).begins_with("Eliminado"):
			color = GRIS_UI
		elif str(copas[comp]) == "Campeón":
			color = DORADO
		filas.append([COMP_CORTO.get(comp, [comp])[0], estado, color])
	for f in filas:
		var fila := HBoxContainer.new()
		fila.add_theme_constant_override("separation", 8)
		var punto := ColorRect.new()
		punto.color = f[2]
		punto.custom_minimum_size = Vector2(4, 18)
		punto.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		fila.add_child(punto)
		var nombre := _texto(f[0], 15, TEXTO_CLARO)
		nombre.custom_minimum_size = Vector2(96, 0)
		nombre.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		fila.add_child(nombre)
		var estado := _texto(f[1], 15, Color.WHITE, true)
		estado.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		estado.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		estado.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		fila.add_child(estado)
		_caja_temporada.add_child(fila)
	# Racha: los últimos 5 resultados (V verde, E gris, D rojo).
	if not Juego.resultados.is_empty():
		var racha := HBoxContainer.new()
		racha.add_theme_constant_override("separation", 5)
		racha.add_child(_texto("Racha", 15, TEXTO_CLARO))
		var hueco := Control.new()
		hueco.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		racha.add_child(hueco)
		for r in Juego.resultados.slice(maxi(0, Juego.resultados.size() - 5)):
			var gf := int(r.gf)
			var gc := int(r.gc)
			var ch := _chip("V" if gf > gc else ("D" if gf < gc else "E"),
				VERDE_UI if gf > gc else (ROJO_UI if gf < gc else GRIS_UI), 13, true)
			ch.custom_minimum_size = Vector2(24, 0)
			racha.add_child(ch)
		_caja_temporada.add_child(racha)


func _color_energia(v: float) -> Color:
	return VERDE_UI if v >= 75.0 else (AMARILLO_UI if v >= 55.0 else ROJO_UI)


func _llenar_tactica() -> void:
	_vaciar(_caja_tactica)
	var tt = Juego.tacticas
	tt.asegurar_tactica()
	var once: Array = tt.tu_once()
	var energia := 0.0
	var n := 0
	var lesionados := 0
	for j in once:
		if not j.is_empty():
			energia += tt.energia(j)
			n += 1
			if tt.lesionado(j):
				lesionados += 1
	energia /= maxi(1, n)
	var arriba := HBoxContainer.new()
	arriba.add_theme_constant_override("separation", 8)
	_caja_tactica.add_child(arriba)
	arriba.add_child(_chip(tt.formacion(tt.tactica.formacion).nombre, AZUL_UI, 16, true))
	arriba.add_child(_chip(tt.nombre_estilo(tt.tactica.estilo), DORADO, 14))
	arriba.add_child(_chip(tt.nombre_esfuerzo(tt.tactica.esfuerzo), AMARILLO_UI, 14))
	_caja_tactica.add_child(PantallaCarrera.barra("Energía del 11", energia, _color_energia(energia), 15))
	if lesionados > 0:
		_caja_tactica.add_child(_texto("%d lesionado%s en tu 11" % [lesionados, "" if lesionados == 1 else "s"], 15, ROJO_UI, true))
	# Tus figuras de la temporada (goleador y mejor nota).
	var gol: Array = Juego.goleadores(Juego.nombre_club, 1)
	var nota: Array = Juego.mejores_jugadores(1)
	if not gol.is_empty():
		_caja_tactica.add_child(_fila_figura("GOLEADOR", str(gol[0].nombre), str(gol[0].pos),
			"%d gol%s" % [gol[0].goles, "" if gol[0].goles == 1 else "es"], VERDE_UI))
	if gol.is_empty() and nota.is_empty():
		# Antes de jugar: tu mejor jugador y tu mejor joven.
		var plantel: Array = Juego.plantilla_de(Juego.nombre_club).duplicate()
		plantel.sort_custom(func(a, b): return a.media > b.media)
		if not plantel.is_empty():
			_caja_tactica.add_child(_fila_figura("ESTRELLA", str(plantel[0].nombre), str(plantel[0].puesto),
				"media %d" % plantel[0].media, DORADO))
		var jovenes := plantel.filter(func(j): return int(j.edad) <= 21)
		if not jovenes.is_empty():
			_caja_tactica.add_child(_fila_figura("PROMESA", str(jovenes[0].nombre), str(jovenes[0].puesto),
				"%d años" % jovenes[0].edad, AZUL_UI))
	var asis: Array = Juego.ranking("asistencias", Juego.nombre_club, 1)
	if not asis.is_empty():
		_caja_tactica.add_child(_fila_figura("ASISTENTE", str(asis[0].nombre), str(asis[0].pos),
			"%d asist." % asis[0].asistencias, AZUL_UI))
	if not nota.is_empty():
		var nota_media: float = nota[0].nota
		_caja_tactica.add_child(_fila_figura("EN FORMA", str(nota[0].nombre), str(nota[0].pos),
			"nota %.1f" % nota_media, DORADO))


## Fila de una figura del equipo: título de color, puesto, nombre y su dato.
func _fila_figura(titulo: String, nombre: String, pos: String, dato: String, color: Color) -> Control:
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 8)
	var t := _texto(titulo, 13, color, true)
	t.custom_minimum_size = Vector2(84, 0)
	fila.add_child(t)
	fila.add_child(Estilo.chip_puesto(Estilo.grupo_puesto(pos), 12, 40))
	var n := _texto(nombre, 16, Color.WHITE, true)
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	fila.add_child(n)
	fila.add_child(_texto(dato, 15, color, true))
	return Estilo.fila(fila, 0, false, Callable(), 32)


func _llenar_retos(terminada: bool) -> void:
	_vaciar(_lista_retos)
	var retos: Array = Juego.retos.resumen()
	_tarjeta_retos.visible = not retos.is_empty() and not terminada
	for x in retos:
		var fila: HBoxContainer = PantallaCarrera.fila_reto(x, 15)
		fila.add_theme_constant_override("separation", 10)
		fila.get_child(0).custom_minimum_size = Vector2(32, 32)
		_lista_retos.add_child(fila)


func _llenar_novedades() -> void:
	_vaciar(_caja_novedades, 1)
	%Resultado.visible = %Resultado.text != ""
	var t: String = %Resultado.text
	%Resultado.add_theme_color_override("font_color", VERDE_UI if "¡Victoria!" in t
		else (ROJO_UI if "Derrota" in t else Color.WHITE))
	if Juego.mercado.ventana_abierta():
		var fila := HBoxContainer.new()
		fila.add_theme_constant_override("separation", 8)
		fila.add_child(_chip("MERCADO ABIERTO", VERDE_UI, 13, true))
		var n: int = Juego.mercado.ofertas_por_tus_jugadores().size()
		if n > 0:
			fila.add_child(_chip("%d oferta%s" % [n, "" if n == 1 else "s"], DORADO, 13, true))
		var ir := _texto("Fichajes »", 15, VERDE_UI, true)
		ir.mouse_filter = Control.MOUSE_FILTER_STOP
		ir.gui_input.connect(func(ev: InputEvent) -> void:
			if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and not ev.pressed:
				_al_elegir_seccion("Fichajes"))
		fila.add_child(ir)
		_caja_novedades.add_child(fila)
	var c = Juego.carrera
	if not c.noticias.is_empty():
		var cuantas := 2 if Juego.mercado.ventana_abierta() or %Resultado.visible else 3
		for k in range(c.noticias.size() - 1, maxi(-1, c.noticias.size() - 1 - cuantas), -1):
			_caja_novedades.add_child(PantallaCarrera.titular(c.noticias[k], 15))
	elif %Resultado.text == "":
		_caja_novedades.add_child(_texto("Aquí verás tus resultados y las noticias del club.", 15, TEXTO_CLARO))


func _volver_al_hub() -> void:
	get_tree().change_scene_to_file("res://escenas/hub_manager.tscn")


## Pantalla completa de la vitrina: arriba se elige "Del club" o "Como
## mánager"; abajo, un mueble con un estante por competición ganada y una
## copa dibujada por cada título.
func _abrir_vitrina(tipo: String = "club") -> void:
	var armado := Estilo.pantalla(self, "Vitrina de trofeos", Callable(), "Vitrina")
	var pantalla: Control = armado[0]
	var col: VBoxContainer = armado[1]
	var arriba: HBoxContainer = armado[2]

	var es_club := tipo == "club"
	var opciones := HBoxContainer.new()
	opciones.add_theme_constant_override("separation", 10)
	opciones.custom_minimum_size = Vector2(620, 0)
	arriba.add_child(opciones)
	for op in [["club", "Trofeos del club"], ["manager", "Trofeos como mánager"]]:
		var b := Button.new()
		b.text = op[1]
		b.toggle_mode = true
		b.button_pressed = op[0] == tipo
		b.custom_minimum_size = Vector2(0, 60)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.add_theme_font_size_override("font_size", 22)
		if op[0] != tipo:
			b.pressed.connect(func() -> void:
				pantalla.queue_free()
				_abrir_vitrina(op[0]))
		opciones.add_child(b)

	var lista: Array = (Juego.trofeos_club(Juego.nombre_club) if es_club else Juego.trofeos_manager()).filter(
		func(t): return int(t[1]) > 0)
	var total := 0
	for t in lista:
		total += int(t[1])
	var dueno := Estilo.chip("%s  ·  %d título%s" % [Juego.nombre_club if es_club else "Tú como mánager",
		total, "" if total == 1 else "s"], DORADO, 22)
	dueno.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(dueno)

	# El mueble: marco de madera y fondo de vidrio.
	var mueble := PanelContainer.new()
	mueble.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = Color(0.13, 0.19, 0.27)
	estilo.border_color = Color(0.45, 0.27, 0.13)
	estilo.set_border_width_all(14)
	estilo.set_corner_radius_all(14)
	estilo.content_margin_left = 22
	estilo.content_margin_right = 22
	estilo.content_margin_top = 16
	estilo.content_margin_bottom = 16
	mueble.add_theme_stylebox_override("panel", estilo)
	col.add_child(mueble)
	var estantes := VBoxContainer.new()
	estantes.add_theme_constant_override("separation", 10)
	mueble.add_child(estantes)
	if lista.is_empty():
		var vacia := _etiqueta("La vitrina está vacía.\n¡Gana tu primer título para estrenarla!" if not es_club
			else "Este club todavía no ganó títulos.\n¡Puedes ser el primero en dárselos!", 26, Color(0.75, 0.78, 0.82))
		vacia.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vacia.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		vacia.size_flags_vertical = Control.SIZE_EXPAND_FILL
		vacia.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		estantes.add_child(vacia)
		return
	# Siempre al menos 3 estantes: los que sobran quedan vacíos, como un mueble
	# real. Cada estante tiene su alto fijo: si son muchos, la vitrina se
	# desplaza (nunca se corta).
	for i in range(lista.size(), 3):
		lista.append(["", 0, "", []])
	for t in lista:
		var nombre := _etiqueta("%s  ×%d" % [t[0], t[1]] if int(t[1]) > 0 else " ", 22, DORADO)
		nombre.theme_type_variation = &"TextoTitulo"
		nombre.add_theme_font_size_override("font_size", 22)
		estantes.add_child(nombre)
		var estante := EstanteTrofeos.new()
		estante.comp = str(t[2])
		estante.cantidad = int(t[1])
		estante.etiquetas = t[3]
		estante.custom_minimum_size = Vector2(0, 120)
		estantes.add_child(estante)


## Márgenes del contenido. En horizontal, las listas (Tabla, Fichajes,
## Entrenar) no se estiran de lado a lado: quedan centradas con un ancho
## cómodo de leer.
func _ajustar_margenes() -> void:
	var contenido: MarginContainer = $Columna/Contenido
	var justo := _seccion_actual == "Plantilla"
	var inicio := _seccion_actual == "Inicio"
	var lado := 10 if justo else (22 if inicio else 28)
	if _seccion_actual not in ["Inicio", "Club"] and not justo:
		lado = maxi(lado, int((size.x - ANCHO_LISTAS) / 2.0))
	contenido.add_theme_constant_override("margin_top", 10 if justo else (14 if inicio else 20))
	contenido.add_theme_constant_override("margin_bottom", 10 if justo else (14 if inicio else 16))
	contenido.add_theme_constant_override("margin_left", lado)
	contenido.add_theme_constant_override("margin_right", lado)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and is_node_ready():
		_ajustar_margenes()


func _al_elegir_seccion(nombre: String) -> void:
	_seccion_actual = nombre
	pagina_inicio.visible = nombre == "Inicio"
	pagina_otra.visible = nombre != "Inicio" and nombre != "Plantilla"
	%PaginaPlantilla.visible = nombre == "Plantilla"
	%BarraSuperior.visible = nombre == "Inicio"
	_ajustar_margenes()
	for hijo in %PaginaPlantilla.get_children():
		hijo.queue_free()
	if nombre == "Inicio":
		return
	if nombre == "Plantilla":
		_mostrar_plantilla()
		return
	%TituloSeccion.text = nombre
	for hijo in %ListaSeccion.get_children():
		hijo.queue_free()
	match nombre:
		"Tabla":
			_mostrar_tabla()
		"Fichajes":
			fichajes.mostrar(%ListaSeccion, %TextoSeccion)
		"Entrenar":
			entrenamiento.mostrar(%ListaSeccion, %TextoSeccion)
		"Club":
			club_ui.mostrar(%ListaSeccion, %TextoSeccion)
		_:
			%TextoSeccion.text = TEXTOS_SECCIONES.get(nombre, "") + "\n\nPróximamente."


## Vuelve a dibujar la sección abierta (después de fichar, vender...).
func refrescar_seccion() -> void:
	%Dinero.text = Juego.dinero_con_formato()
	_al_elegir_seccion(_seccion_actual)


func _fila(textos: Array, anchos: Array, resaltar: bool = false, tam: int = 22) -> HBoxContainer:
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 6)
	for i in textos.size():
		var l := Label.new()
		l.text = str(textos[i])
		l.add_theme_font_size_override("font_size", tam)
		if anchos[i] == 0:
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			l.clip_text = true
		else:
			l.custom_minimum_size = Vector2(anchos[i], 0)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		if resaltar:
			l.add_theme_color_override("font_color", DORADO)
		fila.add_child(l)
	return fila


func _mostrar_plantilla() -> void:
	if Juego.plantilla_de(Juego.nombre_club).is_empty():
		pagina_otra.visible = true
		%TituloSeccion.text = "Plantilla"
		%TextoSeccion.text = "Tu club todavía no tiene jugadores. Pronto podrás ficharlos."
		return
	tacticas_ui.mostrar(%PaginaPlantilla)


## Carta del jugador, estilo cromo: media, puesto, atributos y su temporada.
## "acciones" (opcional) agrega botones: se llama con (columna, cerrar).
func _mostrar_carta(j: Dictionary, acciones: Callable = Callable()) -> void:
	var capa := Estilo.capa(self, 0.75)
	var fondo: ColorRect = capa[0]
	var centro: CenterContainer = capa[1]

	var carta := PanelContainer.new()
	carta.custom_minimum_size = Vector2(1000, 0)
	var estilo := StyleBoxFlat.new()
	var color_carta := Color("#C9A227") if j.media >= 80 else (Color("#A8B0B8") if j.media >= 70 else Color("#A0673A"))
	estilo.bg_color = Estilo.FONDO_TARJETA.lerp(color_carta, 0.12)
	estilo.border_color = color_carta
	estilo.set_border_width_all(5)
	estilo.set_corner_radius_all(28)
	estilo.content_margin_left = 34
	estilo.content_margin_right = 34
	estilo.content_margin_top = 30
	estilo.content_margin_bottom = 30
	carta.add_theme_stylebox_override("panel", estilo)
	centro.add_child(carta)

	# En horizontal la carta va en dos columnas: a la izquierda el cromo
	# (media, nombre y atributos); a la derecha sus datos y los botones.
	var dos := HBoxContainer.new()
	dos.add_theme_constant_override("separation", 40)
	carta.add_child(dos)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	col.custom_minimum_size = Vector2(470, 0)
	dos.add_child(col)

	var arriba := HBoxContainer.new()
	arriba.add_theme_constant_override("separation", 20)
	col.add_child(arriba)
	var bloque := VBoxContainer.new()
	arriba.add_child(bloque)
	bloque.add_child(_etiqueta(str(j.media), 84, color_carta.lightened(0.3)))
	bloque.add_child(_etiqueta(j.puesto, 34, Color.WHITE))
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	arriba.add_child(info)
	var nombre := _etiqueta(j.nombre, 36, Color.WHITE)
	nombre.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_child(nombre)
	var club_texto: String = j.club if j.club != "" else "Sin club (libre)"
	if str(j.get("cedido_de", "")) != "":
		club_texto += " (cedido por %s)" % j.cedido_de
	var etiqueta_club := _etiqueta(club_texto, 24, DORADO)
	etiqueta_club.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_child(etiqueta_club)
	info.add_child(_etiqueta("%d años  ·  Potencial %s" % [j.edad, Juego.texto_potencial(j)], 24, Color.WHITE))
	var pais := HBoxContainer.new()
	pais.add_theme_constant_override("separation", 10)
	var bandera := Bandera.new()
	bandera.codigo = Juego.nacionalidad(j)
	bandera.custom_minimum_size = Vector2(42, 28)
	bandera.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pais.add_child(bandera)
	pais.add_child(_etiqueta(Paises.nombre(Juego.nacionalidad(j)), 24, Color.WHITE))
	info.add_child(pais)

	var separador := ColorRect.new()
	separador.color = color_carta
	separador.custom_minimum_size = Vector2(0, 3)
	col.add_child(separador)

	var nombres: Array = Juego.NOMBRES_ATRIBUTOS_POR if j.pos == "POR" else Juego.NOMBRES_ATRIBUTOS
	var rejilla := GridContainer.new()
	rejilla.columns = 2
	rejilla.add_theme_constant_override("h_separation", 60)
	rejilla.add_theme_constant_override("v_separation", 8)
	col.add_child(rejilla)
	# Orden de carta: columna izquierda 0,1,2 y derecha 3,4,5
	for i in [0, 3, 1, 4, 2, 5]:
		if i >= j.atributos.size():
			continue
		var valor: int = j.atributos[i]
		var fila := HBoxContainer.new()
		fila.add_theme_constant_override("separation", 14)
		var color_valor := Estilo.color_media(valor)
		fila.add_child(_etiqueta(str(valor), 40, color_valor))
		fila.add_child(_etiqueta(nombres[i], 32, Color.WHITE))
		rejilla.add_child(fila)

	col = VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	dos.add_child(col)
	var m = Juego.mercado
	var mercado_texto := "Valor: %s" % Juego.dinero_corto(m.valor(j))
	if j.club != "":
		mercado_texto += "  ·  Sueldo: %s/sem  ·  Contrato hasta %d" % [Juego.dinero_corto(int(j.salario)), m.anio_fin_contrato(j)]
	var linea_mercado := _etiqueta(mercado_texto, 22, DORADO)
	linea_mercado.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(linea_mercado)

	var e := Juego.estadistica_jugador(j, j.club)
	var temporada := "Liga esta temporada: %d partidos" % e.pj
	if e.ent > 0:
		temporada += " (+%d entrando desde el banco)" % e.ent
	temporada += ", %d goles, %d asistencias" % [e.goles, e.asistencias]
	if e.pj > 0:
		temporada += ", nota %.1f" % e.nota
	var ec := Juego.estadistica_copas(j)
	if ec.pj + ec.ent > 0:
		temporada += "\nCopas y Champions: %d partidos, %d goles, %d asistencias" % [ec.pj + ec.ent, ec.goles, ec.asistencias]
	var linea := _etiqueta(temporada, 22, Color(0.85, 0.85, 0.85))
	linea.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(linea)
	if j.club == Juego.nombre_club:
		var tt = Juego.tacticas
		var estado := "Energía: %d%%" % roundi(tt.energia(j))
		var color_estado: Color = FichaTactica.color_energia(tt.energia(j))
		if tt.lesionado(j):
			estado = "Lesionado: se pierde %d partido%s" % [tt.lesion(j), "" if tt.lesion(j) == 1 else "s"]
			color_estado = Color(0.91, 0.3, 0.24)
		col.add_child(_etiqueta(estado, 24, color_estado))
	var aviso := _etiqueta(_texto_atributos(j), 18,
		Color(0.7, 0.7, 0.7))
	aviso.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(aviso)

	if acciones.is_valid():
		acciones.call(col, fondo.queue_free)

	var cerrar := Button.new()
	cerrar.text = "Cerrar"
	cerrar.theme_type_variation = &"BotonPrincipal"
	cerrar.custom_minimum_size = Vector2(0, 80)
	cerrar.pressed.connect(fondo.queue_free)
	col.add_child(cerrar)


func _etiqueta(texto: String, tam: int, color: Color) -> Label:
	var l := Label.new()
	l.text = texto
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", color)
	return l


## Competiciones que se pueden mirar en la sección Tabla.
const COPAS_TABLA := [["fa_cup", "Copa FA"], ["copa_liga", "Copa Liga"], ["champions", "Champions"]]
const VERDE := Color(0.45, 0.85, 0.5)
const AMARILLO := Color(0.95, 0.85, 0.4)
const ROJO := Color(0.95, 0.45, 0.4)
const AZUL := Color(0.45, 0.7, 1.0)
## Competición que se mira en Tabla ("" = tu liga).
var _comp_tabla: String = ""


func _botonera(opciones: Array, elegida: String, al_tocar: Callable) -> HFlowContainer:
	var botones := HFlowContainer.new()
	botones.add_theme_constant_override("h_separation", 8)
	botones.add_theme_constant_override("v_separation", 8)
	for op in opciones:
		var b := Button.new()
		b.text = op[1]
		b.toggle_mode = true
		b.button_pressed = op[0] == elegida
		b.custom_minimum_size = Vector2(0, 56)
		b.add_theme_font_size_override("font_size", 20)
		b.pressed.connect(al_tocar.bind(op[0]))
		botones.add_child(b)
	return botones


func _mostrar_tabla() -> void:
	var comp := _comp_tabla if _comp_tabla != "" else Juego.liga_id
	var es_copa: bool = comp in ["fa_cup", "copa_liga", "champions"]
	if not Juego.temp.ligas.has(comp) and not es_copa:
		comp = Juego.liga_id
	var arriba := HBoxContainer.new()
	arriba.add_theme_constant_override("separation", 16)
	%ListaSeccion.add_child(arriba)
	var vistas := [["Tabla", "Tabla"], ["Goleadores", "Goleadores"], ["Asistencias", "Asistencias"], ["Mejores", "Mejores"]]
	if comp == "champions":
		vistas = [["Tabla", "Fase de liga"], ["Rondas", "Eliminatorias"], ["Goleadores", "Goleadores"], ["Asistencias", "Asistencias"]]
	elif es_copa:
		vistas = [["Rondas", "Rondas"], ["Goleadores", "Goleadores"], ["Asistencias", "Asistencias"]]
	if not vistas.any(func(v): return v[0] == _vista_tabla):
		_vista_tabla = vistas[0][0]
	var botones := _botonera(vistas, _vista_tabla, _cambiar_vista_tabla)
	botones.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	arriba.add_child(botones)
	arriba.add_child(_selector_comp(comp))
	if es_copa:
		var estado: String = Juego.temp.estado_copas().get(comp, "Tu club no juega esta copa.")
		%TextoSeccion.text = "%s  ·  %s" % [Juego.temp.nombre_comp(comp), estado]
	else:
		var l: Dictionary = Juego.temp.ligas[comp]
		var total: int = l.calendario.size()
		%TextoSeccion.text = "%s  ·  Jornada %d de %d" % [Juego.temp.nombre_comp(comp),
			clampi(int(l.jornada) - 1, 0, total), total]
	match _vista_tabla:
		"Goleadores":
			_mostrar_ranking("goles", "GOLES", comp)
		"Asistencias":
			_mostrar_ranking("asistencias", "ASIST", comp)
		"Mejores":
			_mostrar_mejores(comp)
		"Rondas":
			_mostrar_rondas(comp)
		_:
			if comp == "champions":
				_mostrar_tabla_champions()
			else:
				_mostrar_posiciones(comp)


## Competiciones de la Tabla en orden: las divisiones (D1, D2, D3...) y
## después las copas. Cada una es [id, texto corto].
func _competiciones_tabla() -> Array:
	var lista := []
	var n := 1
	for id in Juego.temp.ligas_jugadas():
		if Juego.temp.ligas.has(id):
			lista.append([id, "D%d" % n])
			n += 1
	for c in COPAS_TABLA:
		lista.append(c)
	return lista


## Selector pequeño "◀ D1 ▶": las flechas pasan a la división de arriba o
## de abajo (y después a las copas).
func _selector_comp(comp: String) -> HBoxContainer:
	var lista := _competiciones_tabla()
	var i := maxi(0, lista.map(func(o): return o[0]).find(comp))
	var fila := HBoxContainer.new()
	fila.alignment = BoxContainer.ALIGNMENT_CENTER
	fila.add_theme_constant_override("separation", 8)
	var caja := StyleBoxFlat.new()
	caja.bg_color = Color(1, 1, 1, 0.06)
	caja.border_color = Color(DORADO, 0.6)
	caja.set_border_width_all(2)
	caja.set_corner_radius_all(10)
	caja.set_content_margin_all(4)
	for paso in [-1, 1]:
		var flecha := Button.new()
		# Triángulo dibujado (la letra del juego no trae el símbolo ◀ ▶).
		flecha.flat = true
		flecha.draw.connect(func():
			var c := flecha.size / 2.0
			var d: float = 10.0 * paso
			flecha.draw_colored_polygon(PackedVector2Array([c + Vector2(d, 0), c + Vector2(-d, -12), c + Vector2(-d, 12)]), DORADO))
		flecha.custom_minimum_size = Vector2(52, 44)
		flecha.add_theme_font_size_override("font_size", 22)
		flecha.add_theme_color_override("font_color", DORADO)
		flecha.pressed.connect(func():
			_cambiar_comp_tabla(lista[(i + paso + lista.size()) % lista.size()][0]))
		fila.add_child(flecha)
		if paso < 0:
			var actual := Label.new()
			actual.text = lista[i][1]
			actual.custom_minimum_size = Vector2(120, 40)
			actual.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			actual.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			actual.add_theme_font_size_override("font_size", 22)
			actual.add_theme_color_override("font_color", DORADO)
			actual.add_theme_stylebox_override("normal", caja)
			fila.add_child(actual)
	return fila


func _cambiar_comp_tabla(comp: String) -> void:
	_comp_tabla = comp
	_al_elegir_seccion("Tabla")


func _cambiar_vista_tabla(vista: String) -> void:
	_vista_tabla = vista
	_al_elegir_seccion("Tabla")


## Color de la zona de la tabla (Champions, ascenso, play-off, descenso).
func _color_zona(comp: String, pos: int, total: int) -> Color:
	match comp:
		"premier":
			if pos <= Juego.temp.cupos_premier():
				return AZUL
			if pos > total - 3:
				return ROJO
		"championship":
			if pos <= 2:
				return VERDE
			if pos <= 6:
				return AMARILLO
			if pos > total - 3:
				return ROJO
		"league_one":
			if pos <= 2:
				return VERDE
			if pos <= 6:
				return AMARILLO
			if pos > total - 4:
				return ROJO
		"champions":
			if pos <= 8:
				return VERDE
			if pos <= 24:
				return AMARILLO
			return ROJO
	return Color(0, 0, 0, 0)


## Lista dentro de una tarjeta: la cabecera de columnas va en la franja.
## Las filas se agregan con _poner().
var _cuerpo_lista: VBoxContainer
var _n_filas := 0


func _abrir_lista(cabecera: Array, anchos: Array, titulo := "", acento: Color = VERDE_UI) -> VBoxContainer:
	var t := Estilo.tarjeta(%ListaSeccion, titulo, Callable(), false, acento)
	if not cabecera.is_empty():
		Estilo.cabecera_en_franja(t, cabecera, anchos)
	_cuerpo_lista = t[1]
	_cuerpo_lista.add_theme_constant_override("separation", 2)
	_n_filas = 0
	return _cuerpo_lista


func _poner(fila: HBoxContainer, resaltar := false) -> void:
	_n_filas += 1
	_cuerpo_lista.add_child(Estilo.fila(fila, _n_filas, resaltar, Callable(), 34))


## Pinta el puesto (columna 0) con el color de su línea y la media en su color.
func colorear_fila(fila: HBoxContainer, col_media := -1) -> void:
	var l0: Label = fila.get_child(0)
	if Estilo.COLOR_PUESTO.has(Estilo.grupo_puesto(l0.text)) and l0.text.length() <= 3 and l0.text != "#":
		l0.add_theme_color_override("font_color", Estilo.COLOR_PUESTO[Estilo.grupo_puesto(l0.text)])
		l0.theme_type_variation = &"TextoTitulo"
	if col_media >= 0 and col_media < fila.get_child_count():
		var lm: Label = fila.get_child(col_media)
		lm.add_theme_color_override("font_color", Estilo.color_media(float(lm.text)))
		lm.theme_type_variation = &"TextoTitulo"


func _escudo_chico(club: String) -> Control:
	var escudo := Escudo.new()
	escudo.configurar(Juego.datos_club(club))
	escudo.custom_minimum_size = Vector2(20, 24)
	escudo.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return escudo


func _fila_tabla(pos: int, f: Dictionary, comp: String, total: int) -> HBoxContainer:
	var anchos := [44, 0, 44, 44, 44, 44, 60, 60]
	var dg: int = f.gf - f.gc
	var fila := _fila([pos, f.nombre, f.pj, f.g, f.e, f.p, ("+%d" % dg) if dg > 0 else str(dg), f.pts],
		anchos, f.nombre == Juego.nombre_club, 20)
	var color := _color_zona(comp, pos, total)
	if color.a > 0:
		var viejo := fila.get_child(0)
		fila.remove_child(viejo)
		viejo.queue_free()
		var ch := Estilo.chip(str(pos), color, 16, true)
		ch.custom_minimum_size = Vector2(36, 0)
		var envoltura := CenterContainer.new()
		envoltura.custom_minimum_size = Vector2(44, 0)
		envoltura.add_child(ch)
		fila.add_child(envoltura)
		fila.move_child(envoltura, 0)
	fila.add_child(_escudo_chico(str(f.nombre)))
	fila.move_child(fila.get_child(-1), 1)
	var pts: Label = fila.get_child(-1)
	pts.theme_type_variation = &"TextoTitulo"
	var l_dg: Label = fila.get_child(-2)
	if dg != 0 and f.nombre != Juego.nombre_club:
		l_dg.add_theme_color_override("font_color", Color(VERDE_UI, 0.9) if dg > 0 else Color(ROJO_UI, 0.9))
	return fila


func _mostrar_posiciones(comp: String) -> void:
	var anchos := [44, 26, 0, 44, 44, 44, 44, 60, 60]
	_abrir_lista(["#", "", "CLUB", "PJ", "G", "E", "P", "DG", "PTS"], anchos)
	var filas: Array = Juego.tabla_ordenada(comp)
	for i in filas.size():
		_poner(_fila_tabla(i + 1, filas[i], comp, filas.size()), filas[i].nombre == Juego.nombre_club)
	var nota := ""
	match comp:
		"premier":
			nota = "Azul: Champions (los %d primeros). Rojo: descienden." % Juego.temp.cupos_premier()
		"championship":
			nota = "Verde: ascenso directo. Amarillo: play-off de ascenso (3º-6º). Rojo: descienden."
		"league_one":
			nota = "Verde: ascenso directo. Amarillo: play-off de ascenso (3º-6º). Rojo: descienden (4)."
	var po: Dictionary = Juego.temp.ligas[comp].get("playoff", {})
	if not po.is_empty() and po.get("ganador", "") != "":
		nota += "\nPlay-off: ganó %s." % po.ganador
	elif not po.is_empty() and not po.get("llaves", []).is_empty():
		nota += "\nPlay-off: " + ", ".join(po.llaves.map(func(ll): return "%s vs %s" % [ll[0], ll[1]]))
	if nota != "":
		%ListaSeccion.add_child(_etiqueta(nota, 18, GRIS_UI))


func _mostrar_tabla_champions() -> void:
	var filas: Array = Juego.temp.tabla_champions()
	if filas.is_empty():
		%ListaSeccion.add_child(_fila(["Esta temporada no hay Champions."], [0]))
		return
	var anchos := [44, 26, 0, 44, 44, 44, 44, 60, 60]
	_abrir_lista(["#", "", "CLUB", "PJ", "G", "E", "P", "DG", "PTS"], anchos)
	for i in filas.size():
		_poner(_fila_tabla(i + 1, filas[i], "champions", filas.size()), filas[i].nombre == Juego.nombre_club)
	%ListaSeccion.add_child(_etiqueta(
		"Verde: a octavos. Amarillo: repechaje (9º-24º). Rojo: eliminados.", 18, GRIS_UI))


## Rondas jugadas de una copa y los cruces de la próxima.
func _mostrar_rondas(comp: String) -> void:
	var c: Dictionary = Juego.temp.copas.get(comp, {})
	if c.is_empty():
		%ListaSeccion.add_child(_fila(["Todavía no empieza."], [0]))
		return
	if c.campeon != "":
		var campeon := HBoxContainer.new()
		campeon.add_theme_constant_override("separation", 12)
		var copa := IconoTrofeo.new()
		copa.custom_minimum_size = Vector2(40, 44)
		campeon.add_child(copa)
		var lc := _texto("Campeón: %s" % c.campeon, 26, DORADO, true)
		lc.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		campeon.add_child(lc)
		%ListaSeccion.add_child(campeon)
	var datos: Dictionary = Juego.temp._datos_copa(comp)
	if not c.llaves.is_empty() and int(c.ronda) < datos.rondas.size():
		var ronda: Dictionary = datos.rondas[c.ronda]
		_abrir_lista([], [], "PRÓXIMA RONDA  ·  %s  ·  %s" % [ronda.nombre, Cal.texto(_dia_de_ronda(ronda))], DORADO)
		_listar_cruces(c.llaves.map(func(ll): return [ll[0], ll[1], "vs"]))
	if c.llaves.is_empty() and c.historial.is_empty() and c.campeon == "":
		var primera: Dictionary = datos.rondas[0]
		var cuerpo := _abrir_lista([], [], "%s  ·  %s" % [primera.nombre, Cal.texto(_dia_de_ronda(primera))], DORADO)
		var aviso := _etiqueta("Todavía no hay cruces: se sortean cuando termina la ronda anterior%s." % [
			" (la fase de liga)" if comp == "champions" else ""], 20, TEXTO_CLARO)
		aviso.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cuerpo.add_child(aviso)
	var historial: Array = c.historial.duplicate()
	historial.reverse()
	for h in historial:
		_abrir_lista([], [], str(h.ronda).to_upper())
		var cruces := []
		for p in h.partidos:
			var marcador := "%d-%d" % [p[2], p[3]]
			cruces.append([p[0], p[1], marcador, p[4]])
		_listar_cruces(cruces)


func _dia_de_ronda(ronda: Dictionary) -> int:
	return Cal.dia(ronda.fecha) + Cal.corrimiento(Juego.temporada)


## Muestra los cruces. Para mostrar todos los de las primeras rondas (hasta
## 80 partidos) se marcan primero los de tu club.
func _listar_cruces(cruces: Array) -> void:
	var anchos := [0, 80, 0]
	var yo := Juego.nombre_club
	cruces.sort_custom(func(a, b): return (yo in [a[0], a[1]]) and not (yo in [b[0], b[1]]))
	var maximo := 16
	for i in mini(cruces.size(), maximo):
		var x: Array = cruces[i]
		var fila := _fila([x[0], x[2], x[1]], anchos, yo in [x[0], x[1]], 19)
		fila.get_child(2).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		fila.get_child(1).theme_type_variation = &"TextoTitulo"
		if x.size() > 3:
			# El que pasa de ronda, en verde.
			fila.get_child(0 if x[3] == x[0] else 2).add_theme_color_override("font_color", VERDE_UI)
		fila.add_child(_escudo_chico(str(x[0])))
		fila.move_child(fila.get_child(-1), 0)
		fila.add_child(_escudo_chico(str(x[1])))
		_poner(fila, yo in [x[0], x[1]])
	if cruces.size() > maximo:
		_cuerpo_lista.add_child(_etiqueta("… y %d partidos más." % (cruces.size() - maximo), 18, GRIS_UI))


func _mostrar_ranking(campo: String, titulo: String, comp: String) -> void:
	var lista := Juego.ranking(campo, "", 20, comp)
	if lista.is_empty():
		%ListaSeccion.add_child(_fila(["Todavía no hay datos."], [0]))
		return
	var anchos := [44, 0, 26, 90, 80]
	_abrir_lista(["#", "JUGADOR", "", "CLUB", titulo], anchos)
	var i := 1
	for f in lista:
		var club_corto := _corto(f.club)
		var fila := _fila([i, f.nombre, club_corto, f[campo]], anchos.slice(0, 2) + anchos.slice(3), f.club == Juego.nombre_club, 21)
		fila.add_child(_escudo_chico(str(f.club)))
		fila.move_child(fila.get_child(-1), 2)
		_medalla(fila, i)
		var valor: Label = fila.get_child(-1)
		valor.theme_type_variation = &"TextoTitulo"
		valor.add_theme_color_override("font_color", VERDE_UI)
		_poner(fila, f.club == Juego.nombre_club)
		i += 1


## Los 3 primeros de un ranking llevan su número en oro, plata y bronce.
func _medalla(fila: HBoxContainer, puesto: int) -> void:
	if puesto > 3:
		return
	var l: Label = fila.get_child(0)
	l.theme_type_variation = &"TextoTitulo"
	l.add_theme_color_override("font_color", [DORADO, Color(0.8, 0.84, 0.9), Color(0.85, 0.55, 0.3)][puesto - 1])


func _corto(club: String) -> String:
	return str(Juego.buscar_club(club).get("corto", club.left(3).to_upper()))


func _mostrar_mejores(comp: String) -> void:
	var lista := Juego.mejores_jugadores(20, "", comp)
	if lista.is_empty():
		%ListaSeccion.add_child(_fila(["Todavía no hay datos: juega una jornada."], [0]))
		return
	var anchos := [44, 0, 70, 90, 80]
	_abrir_lista(["#", "JUGADOR", "POS", "CLUB", "NOTA"], anchos)
	var i := 1
	for f in lista:
		var fila := _fila([i, f.nombre, f.pos, _corto(f.club), "%.2f" % f.nota], anchos,
			f.club == Juego.nombre_club, 21)
		var lp: Label = fila.get_child(2)
		lp.add_theme_color_override("font_color", Estilo.COLOR_PUESTO[Estilo.grupo_puesto(str(f.pos))])
		lp.theme_type_variation = &"TextoTitulo"
		_medalla(fila, i)
		var nota: Label = fila.get_child(-1)
		nota.theme_type_variation = &"TextoTitulo"
		nota.add_theme_color_override("font_color", VERDE_UI if float(f.nota) >= 7.0 else AMARILLO_UI)
		_poner(fila, f.club == Juego.nombre_club)
		i += 1


## Jugar: abre la pantalla de partido (jugadas clave). Sin partidos que
## jugar, simula como antes.
func _al_tocar_jugar() -> void:
	if Juego.temporada_terminada():
		get_tree().change_scene_to_file("res://escenas/resumen_temporada.tscn")
		return
	var d := Juego.preparar_partido()
	if d.is_empty():
		_jugar_y_mostrar()
		return
	var pantalla := PantallaPartido.new()
	add_child(pantalla)
	pantalla.iniciar(d)
	pantalla.terminado.connect(func(jugado: Dictionary):
		Juego.partido_jugado = jugado
		pantalla.queue_free()
		_jugar_y_mostrar())


## Juega tu próximo partido (con el marcador de la pantalla de partido, si
## lo jugaste) y muestra el resultado.
func _jugar_y_mostrar() -> void:
	var r := Juego.jugar_partido_rapido()
	if r.descanso:
		%Resultado.text = "No te quedaban partidos: se jugó el resto de la temporada."
	else:
		var titulo := "Empate"
		if r.goles_tuyos > r.goles_rival:
			titulo = "¡Victoria!"
		elif r.goles_tuyos < r.goles_rival:
			titulo = "Derrota"
		var marcador := "%s %d - %d %s" % [Juego.nombre_club, r.goles_tuyos, r.goles_rival, r.rival]
		if not r.local:
			marcador = "%s %d - %d %s" % [r.rival, r.goles_rival, r.goles_tuyos, Juego.nombre_club]
		var texto := "%s  %s" % [titulo, marcador]
		if r.get("competicion", "") != "":
			texto = "%s · %s\n%s" % [r.competicion, Cal.texto(int(r.dia), false), texto]
		if r.get("extra", "") != "":
			texto += "  (%s)" % r.extra
		if not r.goleadores.is_empty():
			texto += "\nGoles: " + ", ".join(r.goleadores)
		%Resultado.text = texto
	for aviso in r.get("avisos", []):
		%Resultado.text += "\n" + aviso
	if r.fin_temporada:
		%Resultado.text += "\n¡Se terminó la temporada!"
	%Resultado.visible = true
	_actualizar_datos()
	# Despedido: la pantalla de ofertas queda debajo de las notas del partido.
	if Juego.carrera.despedido:
		PantallaCarrera.ofertas(self, _volver_al_hub)
	# Sorteos de copa: una ventana cada uno (quedan debajo de las notas).
	var sorteos: Array = r.get("sorteos", [])
	for i in range(sorteos.size() - 1, -1, -1):
		_ventana_sorteo(sorteos[i])
	# Las notas de los jugadores de los dos equipos.
	if not r.descanso and not r.get("notas_local", []).is_empty():
		var notas := PantallaNotas.new()
		add_child(notas)
		notas.mostrar(r)


func _al_tocar_menu() -> void:
	get_tree().change_scene_to_file("res://escenas/menu_principal.tscn")


## Explicación corta de qué hacen los atributos de este jugador en el partido.
func _texto_atributos(j: Dictionary) -> String:
	match j.pos:
		"POR":
			return "En el partido: REF, EST y COL frenan los tiros rivales; MAN evita rebotes."
		"DEF":
			return "En el partido: DEF y FIS frenan al rival; RIT y PAS ayudan a atacar por las bandas."
		"MED":
			return "En el partido: PAS y REG crean ocasiones (y asistencias); DEF y FIS recuperan balones; TIR da goles."
		_:
			return "En el partido: TIR decide cuántos goles marca; REG y RIT crean ocasiones; FIS gana duelos."


## Ventana del sorteo de una copa: "Te tocó X en la Y" con el escudo del
## rival, la ronda, dónde y cuándo se juega. En la Champions, tus 8 rivales.
func _ventana_sorteo(d: Dictionary) -> void:
	var capa := Estilo.capa(self, 0.72)
	var fondo: ColorRect = capa[0]
	var tv := Estilo.tarjeta(capa[1], "SORTEO  ·  %s" % str(d.comp).to_upper(), Callable(), false, DORADO, 20)
	tv[0].custom_minimum_size = Vector2(minf(620.0, get_viewport_rect().size.x - 48.0), 0)
	var col: VBoxContainer = tv[1]
	col.add_theme_constant_override("separation", 14)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	if d.has("rivales"):
		var t := _etiqueta("¡Juegas la Liga de Campeones!\nTus rivales en la fase de liga:", 26, Color.WHITE)
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(t)
		var rejilla := GridContainer.new()
		rejilla.columns = 2
		rejilla.add_theme_constant_override("h_separation", 20)
		col.add_child(rejilla)
		for rival in d.rivales:
			var l := _etiqueta(str(rival), 22, Color(0.85, 0.88, 0.92))
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			rejilla.add_child(l)
	else:
		var escudo := Escudo.new()
		escudo.configurar(Juego.datos_club(str(d.rival)))
		if Juego.datos_club(str(d.rival)).is_empty():
			escudo.siglas = str(d.rival).left(3).to_upper()
		escudo.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		col.add_child(escudo)
		var t := _etiqueta("Te tocó %s" % d.rival, 32, Color.WHITE)
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(t)
		var sub := _etiqueta("en la %s (%s)\n%s · %s" % [d.comp, d.ronda, str(d.donde).left(1).to_upper() + str(d.donde).substr(1), d.fecha], 22, Color(0.8, 0.83, 0.88))
		sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(sub)
	var ok := Button.new()
	ok.text = "Continuar"
	ok.theme_type_variation = &"BotonPrincipal"
	ok.custom_minimum_size = Vector2(0, 76)
	ok.pressed.connect(fondo.queue_free)
	col.add_child(ok)
