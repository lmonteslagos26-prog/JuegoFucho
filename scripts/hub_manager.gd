extends Control
## El "hub" del mánager: la pantalla central de tu carrera.
## Arriba ves tu club, abajo una barra para moverte entre secciones.
## "Inicio", "Plantilla", "Fichajes" y "Tabla" tienen contenido; "Entrenar" dice "Próximamente".

const TEXTOS_SECCIONES := {
	"Entrenar": "Aquí podrás entrenar a tus jugadores para que mejoren.",
}
const PantallaFichajes = preload("res://scripts/pantalla_fichajes.gd")
var fichajes = PantallaFichajes.new(self)
const PantallaTacticas = preload("res://scripts/pantalla_tacticas.gd")
const FichaTactica = preload("res://scripts/ficha_tactica.gd")
var tacticas_ui = PantallaTacticas.new(self)

@onready var pagina_inicio: Control = %PaginaInicio
@onready var pagina_otra: Control = %PaginaOtra

const DORADO := Color(0.961, 0.773, 0.259)
const NOMBRES_POSICION := {"POR": "Portero", "DEF": "Defensa", "MED": "Medio", "DEL": "Delantero"}
var _seccion_actual: String = "Inicio"
## Qué muestra la sección Tabla: "Tabla", "Goleadores", "Asistencias" o "Mejores"
var _vista_tabla: String = "Tabla"


func _ready() -> void:
	%BotonJugar.pressed.connect(_al_tocar_jugar)
	%BotonMenu.pressed.connect(_al_tocar_menu)
	for boton in %BotonesNav.get_children():
		boton.pressed.connect(_al_elegir_seccion.bind(String(boton.name)))
	%Resultado.visible = false
	_actualizar_datos()
	_al_elegir_seccion("Inicio")


func _actualizar_datos() -> void:
	%NombreClub.text = Juego.nombre_club
	var jornada_mostrar := mini(Juego.jornada, Juego.total_jornadas())
	%InfoCarrera.text = "%s  ·  Temporada %d  ·  Jornada %d/%d" % [
		Juego.nombre_division(), Juego.temporada, jornada_mostrar, Juego.total_jornadas()]
	%Dinero.text = Juego.dinero_con_formato()
	if Juego.temporada_terminada():
		%TuClub.text = "Temporada"
		%Rival.text = "terminada"
		%BotonJugar.text = "Ver resumen de la temporada"
	elif Juego.proximo_rival == "":
		%TuClub.text = Juego.nombre_club
		%Rival.text = "Descanso"
		%BotonJugar.text = "Pasar jornada"
	else:
		var local := Juego.nombre_club if Juego.juegas_de_local else Juego.proximo_rival
		var visita := Juego.proximo_rival if Juego.juegas_de_local else Juego.nombre_club
		%TuClub.text = local
		%Rival.text = visita
		%BotonJugar.text = "Jugar partido"
	%Puntos.text = "Vas %dº con %d puntos." % [Juego.posicion_actual(), Juego.puntos]
	if Juego.mercado.ventana_abierta():
		%Puntos.text += "\nEl mercado de fichajes está abierto."
		var n: int = Juego.mercado.ofertas_por_tus_jugadores().size()
		if n > 0:
			%Puntos.text += " Tienes %d oferta%s por tus jugadores (Fichajes → Ofertas)." % [n, "" if n == 1 else "s"]
	%Texto.text = Juego.texto_objetivo()
	if Juego.proximo_rival != "" and not Juego.temporada_terminada():
		var tt = Juego.tacticas
		tt.asegurar_tactica()
		var energia := 0.0
		var n := 0
		for j in tt.tu_once():
			if not j.is_empty():
				energia += tt.energia(j)
				n += 1
		%Puntos.text += "\nTáctica: %s · esfuerzo %s · %s · energía del 11: %d%%" % [
			tt.formacion(tt.tactica.formacion).nombre, tt.nombre_esfuerzo(tt.tactica.esfuerzo).to_lower(),
			tt.nombre_estilo(tt.tactica.estilo).to_lower(), roundi(energia / maxi(1, n))]


func _al_elegir_seccion(nombre: String) -> void:
	_seccion_actual = nombre
	pagina_inicio.visible = nombre == "Inicio"
	pagina_otra.visible = nombre != "Inicio"
	if nombre == "Inicio":
		return
	%TituloSeccion.text = nombre
	for hijo in %ListaSeccion.get_children():
		hijo.queue_free()
	match nombre:
		"Plantilla":
			_mostrar_plantilla()
		"Tabla":
			_mostrar_tabla()
		"Fichajes":
			fichajes.mostrar(%ListaSeccion, %TextoSeccion)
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
	var jugadores := Juego.plantilla_de(Juego.nombre_club)
	if jugadores.is_empty():
		%TextoSeccion.text = "Tu club todavía no tiene jugadores. Pronto podrás ficharlos."
		return
	%TextoSeccion.text = "Tu formación, tu 11 y cómo juegan. Toca un jugador de la lista para ver su carta."
	tacticas_ui.mostrar(%ListaSeccion)
	var titulo := _etiqueta("TODA LA PLANTILLA", 22, DORADO)
	titulo.theme_type_variation = &"TextoEtiqueta"
	%ListaSeccion.add_child(titulo)
	var tt = Juego.tacticas
	var titulares: Array = tt.tactica.once
	var anchos := [64, 0, 44, 56, 56, 64, 40, 40]
	%ListaSeccion.add_child(_fila(["POS", "JUGADOR", "ED", "MED", "POT", "ENE", "G", "A"], anchos, true, 20))
	for grupo in ["POR", "DEF", "MED", "DEL"]:
		for j in jugadores:
			if j.pos != grupo:
				continue
			var e := Juego.estadistica_jugador(j)
			var es_titular: bool = titulares.has(j.id)
			var ene: String = ("LES %d" % tt.lesion(j)) if tt.lesionado(j) else "%d%%" % roundi(tt.energia(j))
			var fila := _fila([j.puesto, j.nombre, j.edad, j.media, j.potencial, ene, e.goles, e.asistencias],
				anchos, false, 22)
			var etiqueta_ene: Label = fila.get_child(5)
			etiqueta_ene.add_theme_font_size_override("font_size", 18)
			etiqueta_ene.add_theme_color_override("font_color", Color(0.91, 0.3, 0.24) if tt.lesionado(j)
				else FichaTactica.color_energia(tt.energia(j)))
			if not es_titular:
				fila.modulate = Color(1, 1, 1, 0.6)
			var boton := Button.new()
			boton.flat = true
			boton.custom_minimum_size = Vector2(0, 52)
			boton.pressed.connect(_mostrar_carta.bind(j))
			fila.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			fila.mouse_filter = Control.MOUSE_FILTER_IGNORE
			for hijo in fila.get_children():
				hijo.mouse_filter = Control.MOUSE_FILTER_IGNORE
			boton.add_child(fila)
			%ListaSeccion.add_child(boton)
	var nota := Label.new()
	nota.text = "Los jugadores en gris son suplentes. ENE: energía (LES: lesionado, jornadas que le faltan)."
	nota.theme_type_variation = &"TextoSuave"
	nota.add_theme_font_size_override("font_size", 20)
	nota.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	%ListaSeccion.add_child(nota)


## Carta del jugador, estilo cromo: media, puesto, atributos y su temporada.
## "acciones" (opcional) agrega botones: se llama con (columna, cerrar).
func _mostrar_carta(j: Dictionary, acciones: Callable = Callable()) -> void:
	var fondo := ColorRect.new()
	fondo.color = Color(0, 0, 0, 0.75)
	fondo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(fondo)
	var centro := CenterContainer.new()
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fondo.add_child(centro)

	var carta := PanelContainer.new()
	carta.custom_minimum_size = Vector2(520, 0)
	var estilo := StyleBoxFlat.new()
	var color_carta := Color("#C9A227") if j.media >= 80 else (Color("#A8B0B8") if j.media >= 70 else Color("#A0673A"))
	estilo.bg_color = color_carta.darkened(0.55)
	estilo.border_color = color_carta
	estilo.set_border_width_all(6)
	estilo.set_corner_radius_all(28)
	estilo.content_margin_left = 34
	estilo.content_margin_right = 34
	estilo.content_margin_top = 30
	estilo.content_margin_bottom = 30
	carta.add_theme_stylebox_override("panel", estilo)
	centro.add_child(carta)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	carta.add_child(col)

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
	info.add_child(_etiqueta("%d años  ·  Potencial %d" % [j.edad, j.potencial], 24, Color.WHITE))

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
		var color_valor := Color("#2ECC71") if valor >= 80 else (Color("#F1C40F") if valor >= 65 else Color("#E67E22"))
		fila.add_child(_etiqueta(str(valor), 40, color_valor))
		fila.add_child(_etiqueta(nombres[i], 32, Color.WHITE))
		rejilla.add_child(fila)

	var m = Juego.mercado
	var mercado_texto := "Valor: %s" % Juego.dinero_corto(m.valor(j))
	if j.club != "":
		mercado_texto += "  ·  Sueldo: %s/sem  ·  Contrato hasta %d" % [Juego.dinero_corto(int(j.salario)), m.anio_fin_contrato(j)]
	var linea_mercado := _etiqueta(mercado_texto, 22, DORADO)
	linea_mercado.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(linea_mercado)

	var e := Juego.estadistica_jugador(j, j.club)
	var temporada := "Esta temporada: %d partidos" % e.pj
	if e.ent > 0:
		temporada += " (+%d entrando desde el banco)" % e.ent
	temporada += ", %d goles, %d asistencias" % [e.goles, e.asistencias]
	if e.pj > 0:
		temporada += ", nota %.1f" % e.nota
	var linea := _etiqueta(temporada, 22, Color(0.85, 0.85, 0.85))
	linea.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(linea)
	if j.club == Juego.nombre_club:
		var tt = Juego.tacticas
		var estado := "Energía: %d%%" % roundi(tt.energia(j))
		var color_estado: Color = FichaTactica.color_energia(tt.energia(j))
		if tt.lesionado(j):
			estado = "Lesionado: vuelve en %d jornada%s" % [tt.lesion(j), "" if tt.lesion(j) == 1 else "s"]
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
	cerrar.custom_minimum_size = Vector2(0, 80)
	cerrar.pressed.connect(fondo.queue_free)
	col.add_child(cerrar)


func _etiqueta(texto: String, tam: int, color: Color) -> Label:
	var l := Label.new()
	l.text = texto
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", color)
	return l


func _mostrar_tabla() -> void:
	%TextoSeccion.text = "%s  ·  Jornada %d de %d" % [Juego.nombre_division(),
		mini(Juego.jornada - 1, Juego.total_jornadas()), Juego.total_jornadas()]
	var botones := HFlowContainer.new()
	botones.add_theme_constant_override("h_separation", 8)
	botones.add_theme_constant_override("v_separation", 8)
	for vista in ["Tabla", "Goleadores", "Asistencias", "Mejores"]:
		var b := Button.new()
		b.text = vista
		b.toggle_mode = true
		b.button_pressed = vista == _vista_tabla
		b.custom_minimum_size = Vector2(0, 60)
		b.add_theme_font_size_override("font_size", 22)
		b.pressed.connect(_cambiar_vista_tabla.bind(vista))
		botones.add_child(b)
	%ListaSeccion.add_child(botones)
	match _vista_tabla:
		"Goleadores":
			_mostrar_ranking("goles", "GOLES")
		"Asistencias":
			_mostrar_ranking("asistencias", "ASIST")
		"Mejores":
			_mostrar_mejores()
		_:
			_mostrar_posiciones()


func _cambiar_vista_tabla(vista: String) -> void:
	_vista_tabla = vista
	_al_elegir_seccion("Tabla")


func _mostrar_posiciones() -> void:
	var anchos := [44, 0, 44, 44, 44, 44, 60, 60]
	%ListaSeccion.add_child(_fila(["#", "CLUB", "PJ", "G", "E", "P", "DG", "PTS"], anchos, true, 20))
	var pos := 1
	for f in Juego.tabla_ordenada():
		var dg: int = f.gf - f.gc
		%ListaSeccion.add_child(_fila(
			[pos, f.nombre, f.pj, f.g, f.e, f.p, ("+%d" % dg) if dg > 0 else str(dg), f.pts],
			anchos, f.nombre == Juego.nombre_club, 20))
		pos += 1


func _mostrar_ranking(campo: String, titulo: String) -> void:
	var lista := Juego.ranking(campo, "", 20)
	if lista.is_empty():
		%ListaSeccion.add_child(_fila(["Todavía no hay datos: juega una jornada."], [0]))
		return
	var anchos := [44, 0, 90, 80]
	%ListaSeccion.add_child(_fila(["#", "JUGADOR", "CLUB", titulo], anchos, true, 20))
	var i := 1
	for f in lista:
		var club_corto := str(Juego.buscar_club(f.club).get("corto", f.club.left(3).to_upper()))
		%ListaSeccion.add_child(_fila([i, f.nombre, club_corto, f[campo]], anchos,
			f.club == Juego.nombre_club, 22))
		i += 1


func _mostrar_mejores() -> void:
	var lista := Juego.mejores_jugadores(20, "")
	if lista.is_empty():
		%ListaSeccion.add_child(_fila(["Todavía no hay datos: juega una jornada."], [0]))
		return
	var anchos := [44, 0, 70, 90, 80]
	%ListaSeccion.add_child(_fila(["#", "JUGADOR", "POS", "CLUB", "NOTA"], anchos, true, 20))
	var i := 1
	for f in lista:
		var club_corto := str(Juego.buscar_club(f.club).get("corto", f.club.left(3).to_upper()))
		%ListaSeccion.add_child(_fila([i, f.nombre, f.pos, club_corto, "%.2f" % f.nota], anchos,
			f.club == Juego.nombre_club, 22))
		i += 1


func _al_tocar_jugar() -> void:
	if Juego.temporada_terminada():
		get_tree().change_scene_to_file("res://escenas/resumen_temporada.tscn")
		return
	var r := Juego.jugar_partido_rapido()
	if r.descanso:
		%Resultado.text = "Jornada de descanso: tu club no jugó."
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
		if not r.goleadores.is_empty():
			texto += "\nGoles: " + ", ".join(r.goleadores)
		%Resultado.text = texto
	for aviso in r.get("avisos", []):
		%Resultado.text += "\n" + aviso
	if r.fin_temporada:
		%Resultado.text += "\n¡Se terminó la temporada!"
	%Resultado.visible = true
	_actualizar_datos()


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
