extends Control
## Resumen al terminar la temporada: posición final, títulos, récord,
## mejores jugadores y goleadores. Sirve para cualquier liga: todo sale
## de Juego.resumen_final, que se arma al jugar la última jornada.

const DORADO := Color(0.961, 0.773, 0.259)
const VERDE := Color(0.18, 0.8, 0.44)
const ROJO := Color(0.91, 0.3, 0.24)
const PantallaCarrera = preload("res://scripts/pantalla_carrera.gd")
const Estilo = preload("res://scripts/estilo.gd")


func _ready() -> void:
	%BotonSiguiente.pressed.connect(_al_tocar_siguiente)
	%BotonVolver.pressed.connect(_al_tocar_volver)
	var r: Dictionary = Juego.resumen_final
	if r.is_empty():
		_texto(%Contenido, "Todavía no termina la temporada.", 30)
		%BotonSiguiente.visible = false
		return
	%BotonSiguiente.text = "Empezar la temporada %d" % (Juego.temporada + 1)
	_armar(r)


func _armar(r: Dictionary) -> void:
	var c: VBoxContainer = %Contenido
	var arriba := Estilo.encabezado(Juego.nombre_club)
	arriba.add_child(Estilo.chip("FIN DE LA TEMPORADA %d" % int(r.temporada), DORADO, 20, true))
	c.add_child(arriba)

	# Posición final y títulos
	var tarjeta := _tarjeta(c, "POSICIÓN FINAL")
	var pos := int(r.posicion)
	var titulo_pos := "%dº de %d en la %s" % [pos, int(r.total_clubes), r.liga]
	_texto(tarjeta, titulo_pos, 34)
	if r.titulos.is_empty():
		_texto(tarjeta, "Campeón: %s" % r.campeon, 24)
	else:
		for t in r.titulos:
			_texto(tarjeta, "¡CAMPEÓN DE LA %s!" % str(t).to_upper(), 32, DORADO)
	var cumplido: bool = r.objetivo_cumplido
	_texto(tarjeta, ("Objetivo cumplido: " if cumplido else "Objetivo no cumplido: ") + r.objetivo,
		22, VERDE if cumplido else ROJO)

	if r.has("cambio_liga"):
		_texto(tarjeta, r.cambio_liga, 30, VERDE if r.get("ascenso", false) else ROJO)
	if r.has("champions"):
		_texto(tarjeta, r.champions, 24, DORADO)

	# La directiva: su juicio, el bono y si te despide.
	var dir: Dictionary = r.get("directiva", {})
	if not dir.is_empty():
		tarjeta = _tarjeta(c, "LA DIRECTIVA")
		var bien: bool = str(dir.get("grado", "")) in ["superado", "cumplido"]
		_texto(tarjeta, str(dir.texto), 26, VERDE if bien else ROJO)
		var bono := int(dir.get("bono", 0))
		if bono != 0:
			_texto(tarjeta, ("Bono para fichajes: +%s" if bono > 0 else "Recorte del presupuesto: %s") % Juego.dinero_corto(bono), 22,
				DORADO if bono > 0 else ROJO)
		if dir.get("despedido", false):
			_texto(tarjeta, "Te despidieron. Elige tu próximo club al empezar la temporada.", 24, ROJO)
		elif not Juego.carrera.eres_dueno():
			tarjeta.add_child(PantallaCarrera.barra("Confianza de la directiva", Juego.carrera.confianza,
				PantallaCarrera.color_confianza(Juego.carrera.confianza)))
		if not Juego.carrera.ofertas.is_empty() and not Juego.carrera.despedido:
			_texto(tarjeta, "¡Tienes %d oferta%s de otros clubes!" % [Juego.carrera.ofertas.size(),
				"" if Juego.carrera.ofertas.size() == 1 else "s"], 24, DORADO)

	# Retos de la temporada
	if not r.get("retos", []).is_empty():
		tarjeta = _tarjeta(c, "RETOS DE LA TEMPORADA")
		for x in r.retos:
			tarjeta.add_child(PantallaCarrera.fila_reto(x))

	# Copas y Champions
	if not r.get("copas", []).is_empty():
		tarjeta = _tarjeta(c, "COPAS")
		for linea in r.copas:
			_texto(tarjeta, linea, 22, DORADO if "ampeón" in linea or "AMPEÓN" in linea else Color.WHITE)

	# Ascensos y descensos de las ligas inglesas
	if not r.get("movimientos", []).is_empty():
		tarjeta = _tarjeta(c, "ASCENSOS Y DESCENSOS")
		for x in r.movimientos:
			var sube: bool = str(x.get("como", "")).begins_with("asciende")
			_texto(tarjeta, "%s %s: %s » %s" % ["Sube" if sube else "Baja", x.club, _nombre_liga(x.desde), _nombre_liga(x.hacia)],
				20, DORADO if x.club == Juego.nombre_club else (VERDE if sube else ROJO))

	# Récord
	tarjeta = _tarjeta(c, "TU TEMPORADA")
	_texto(tarjeta, "%d puntos  ·  %d G  %d E  %d P" % [int(r.pts), int(r.g), int(r.e), int(r.p)], 28)
	_texto(tarjeta, "Goles: %d a favor, %d en contra" % [int(r.gf), int(r.gc)], 24)
	var mv: Dictionary = r.mejor_victoria
	if not mv.is_empty():
		var donde := "jornada %d" % int(mv.jornada)
		if str(mv.get("comp", "")) in ["fa_cup", "copa_liga", "champions"]:
			donde = Juego.temp.nombre_comp(mv.comp)
		_texto(tarjeta, "Mejor victoria: %d-%d contra %s (%s)" % [
			int(mv.gf), int(mv.gc), mv.rival, donde], 22)

	# Dinero para la próxima temporada (como en los juegos de mánager:
	# la directiva da el presupuesto según el puesto final).
	if r.has("presupuesto"):
		tarjeta = _tarjeta(c, "BALANCE DE LA TEMPORADA")
		for p in r.presupuesto:
			_texto(tarjeta, "%s: %s" % [p.concepto, Juego.dinero_corto(int(p.monto))], 22)
		var neto := int(r.premio_final)
		_texto(tarjeta, ("Balance del año: +%s" if neto >= 0 else "Balance del año: %s") % Juego.dinero_corto(neto), 26, DORADO)
		_texto(tarjeta, "Presupuesto total para fichar: %s" % Juego.dinero_corto(int(r.dinero_total)), 24, DORADO)
		_texto(tarjeta, "Esta temporada gastaste %s en fichajes y vendiste por %s." % [
			Juego.dinero_corto(int(r.get("gastado", 0))), Juego.dinero_corto(int(r.get("ingresado", 0)))], 20)

	# Contratos: se van libres, vuelven cedidos
	if not r.get("se_van", []).is_empty() or not r.get("vuelven", []).is_empty():
		tarjeta = _tarjeta(c, "CONTRATOS Y CESIONES")
		for e in r.get("se_van", []):
			_texto(tarjeta, "Se va libre: %s (%s, %d años, media %d). No le renovaste." % [
				e.nombre, e.pos, int(e.edad), int(e.media)], 20, ROJO)
		for e in r.get("vuelven", []):
			_texto(tarjeta, "Vuelve de su cesión en %s: %s (media %d)" % [
				e.desde, e.nombre, int(e.media)], 20, VERDE)

	# Mercado de la temporada
	if not r.get("tus_fichajes", []).is_empty() or not r.get("tus_ventas", []).is_empty():
		tarjeta = _tarjeta(c, "TUS FICHAJES Y VENTAS")
		for n in r.get("tus_fichajes", []):
			_texto(tarjeta, "Llegó %s (%s, %d) de %s · %s" % [n.nombre, n.pos, int(n.media),
				n.desde if n.desde != "" else "libre", Juego.dinero_corto(int(n.monto))], 20, VERDE)
		for n in r.get("tus_ventas", []):
			_texto(tarjeta, "Se fue %s a %s · %s" % [n.nombre, n.hacia, Juego.dinero_corto(int(n.monto))], 20)
	if not r.get("fichajes_liga", []).is_empty():
		tarjeta = _tarjeta(c, "LOS FICHAJES MÁS CAROS DEL AÑO")
		for n in r.fichajes_liga:
			_texto(tarjeta, "%s (%d) · %s » %s · %s" % [n.nombre, int(n.media), n.desde, n.hacia,
				Juego.dinero_corto(int(n.monto))], 20, DORADO if Juego.nombre_club in [n.desde, n.hacia] else Color.WHITE)

	# Mejores jugadores
	if not r.mejores_jugadores.is_empty():
		tarjeta = _tarjeta(c, "MEJORES JUGADORES")
		var i := 1
		for j in r.mejores_jugadores:
			var linea := "%d. %s (%s)  ·  nota %.1f" % [i, j.nombre, j.pos, float(j.nota)]
			_texto(tarjeta, linea, 24, DORADO if i == 1 else Color.WHITE)
			i += 1

	# Goleadores de tu club
	if not r.goleadores_club.is_empty():
		tarjeta = _tarjeta(c, "GOLEADORES DE TU CLUB")
		for j in r.goleadores_club:
			_texto(tarjeta, "%s  ·  %d goles, %d asistencias" % [j.nombre, int(j.goles), int(j.get("asistencias", 0))], 24)

	# Goleadores de la liga
	if not r.goleadores_liga.is_empty():
		tarjeta = _tarjeta(c, "MÁXIMOS GOLEADORES DE LA LIGA")
		var i := 1
		for j in r.goleadores_liga:
			var es_tuyo: bool = j.club == Juego.nombre_club
			_texto(tarjeta, "%d. %s (%s)  ·  %d" % [i, j.nombre, j.club, int(j.goles)], 22,
				DORADO if es_tuyo else Color.WHITE)
			i += 1

	# Asistencias y mejores de la liga
	if not r.get("asistentes_liga", []).is_empty():
		tarjeta = _tarjeta(c, "MÁXIMOS ASISTENTES DE LA LIGA")
		var i := 1
		for j in r.asistentes_liga:
			_texto(tarjeta, "%d. %s (%s)  ·  %d" % [i, j.nombre, j.club, int(j.asistencias)], 22,
				DORADO if j.club == Juego.nombre_club else Color.WHITE)
			i += 1
	if not r.get("mejores_liga", []).is_empty():
		tarjeta = _tarjeta(c, "MEJORES JUGADORES DE LA LIGA (NOTA)")
		var i := 1
		for j in r.mejores_liga:
			_texto(tarjeta, "%d. %s (%s, %s)  ·  %.2f" % [i, j.nombre, j.pos, j.club, float(j.nota)], 22,
				DORADO if j.club == Juego.nombre_club else Color.WHITE)
			i += 1

	# Cómo cambiaron tus jugadores (media y potencial)
	var evolucion: Array = r.get("evolucion", []).filter(func(c):
		return int(c.media) != int(c.media_antes) or int(c.potencial) != int(c.potencial_antes))
	if not evolucion.is_empty():
		evolucion.sort_custom(func(a, b):
			return int(a.media) - int(a.media_antes) + int(a.potencial) - int(a.potencial_antes) \
				> int(b.media) - int(b.media_antes) + int(b.potencial) - int(b.potencial_antes))
		tarjeta = _tarjeta(c, "EVOLUCIÓN DE TU PLANTILLA")
		_texto(tarjeta, "Media y potencial cambian por edad, minutos y rendimiento.", 18, Color(0.75, 0.75, 0.75))
		for e in evolucion:
			var dm := int(e.media) - int(e.media_antes)
			var dp := int(e.potencial) - int(e.potencial_antes)
			var linea := "%s (%s, %d años)  ·  media %d » %d" % [
				e.nombre, e.pos, int(e.edad), int(e.media_antes), int(e.media)]
			if dp != 0:
				linea += "  ·  su potencial %s" % ("sube" if dp > 0 else "baja")
			_texto(tarjeta, linea, 20, VERDE if dm + dp > 0 else (ROJO if dm + dp < 0 else Color.WHITE))
	if not r.get("revelaciones", []).is_empty():
		tarjeta = _tarjeta(c, "REVELACIONES DE LA LIGA (POTENCIAL)")
		for e in r.revelaciones:
			_texto(tarjeta, "%s (%s, %d años)  ·  su potencial sube" % [e.nombre, e.club, int(e.edad)], 20,
				DORADO if e.club == Juego.nombre_club else Color.WHITE)
	if not r.get("retiros", []).is_empty() or not r.get("canteranos", []).is_empty():
		tarjeta = _tarjeta(c, "RETIROS Y CANTERA")
		for e in r.get("retiros", []):
			_texto(tarjeta, "Se retira: %s (%s, %d años, media %d)" % [e.nombre, e.pos, int(e.edad), int(e.media)], 20)
		for e in r.get("canteranos", []):
			var pot := "%d" % int(e.potencial)
			if e.has("id") and Juego.jugadores.has(str(e.id)):
				pot = Juego.texto_potencial(Juego.jugadores[str(e.id)])
			_texto(tarjeta, "Sube de la cantera: %s (%s, %d años)  ·  media %d, potencial %s" % [
				e.nombre, e.pos, int(e.edad), int(e.media), pot], 20, VERDE)

	# Palmarés de toda la carrera
	if not Juego.palmares.is_empty():
		tarjeta = _tarjeta(c, "TUS TÍTULOS")
		for p in Juego.palmares:
			_texto(tarjeta, "Temporada %d: %s" % [int(p.temporada), p.titulo], 22)


func _tarjeta(padre: Control, etiqueta: String) -> VBoxContainer:
	var columna: VBoxContainer = Estilo.tarjeta(padre, etiqueta, Callable(), false,
		Estilo.DORADO if etiqueta in ["POSICIÓN FINAL", "TUS TÍTULOS"] else Estilo.VERDE, 18)[1]
	columna.add_theme_constant_override("separation", 8)
	return columna


func _texto(padre: Control, texto: String, tam: int, color: Color = Color.WHITE) -> Label:
	var l := Label.new()
	l.text = texto
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	padre.add_child(l)
	return l


func _al_tocar_siguiente() -> void:
	if not Juego.carrera.ofertas.is_empty():
		PantallaCarrera.ofertas(self, _empezar_siguiente)
		return
	_empezar_siguiente()


func _empezar_siguiente() -> void:
	Juego.siguiente_temporada()
	get_tree().change_scene_to_file("res://escenas/hub_manager.tscn")


func _al_tocar_volver() -> void:
	get_tree().change_scene_to_file("res://escenas/hub_manager.tscn")


func _nombre_liga(id: String) -> String:
	match id:
		"ext_league_two":
			return "Liga Dos"
		"ext_national":
			return "Liga Nacional"
	return str(Juego.liga(id).nombre)
