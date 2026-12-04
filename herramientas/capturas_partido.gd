extends SceneTree
## Prueba y capturas de la pantalla de partido (estilo, números y cambios).
## Uso: xvfb-run godot --rendering-driver opengl3 --resolution 1560x720 --path . -s herramientas/capturas_partido.gd -- carpeta
## Sin pantalla (--headless) solo corre las pruebas de los cambios.
var _dir := "/tmp"
var _fotos := true


func _initialize() -> void:
	_correr.call_deferred()


func _foto(nombre: String) -> void:
	await process_frame
	await process_frame
	if not _fotos:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_dir + "/" + nombre + ".png")
	print("foto ", nombre)


func _correr() -> void:
	if OS.get_cmdline_user_args().size() > 0:
		_dir = OS.get_cmdline_user_args()[0]
	_fotos = DisplayServer.get_name() != "headless"
	await process_frame
	var J = root.get_node("Juego")
	J.nueva_carrera("Arsenol", 50000000, "premier")
	var hub = load("res://escenas/hub_manager.tscn").instantiate()
	root.add_child(hub)
	await process_frame
	# Un lesionado en el banco, para ver que no puede entrar.
	var banco: Array = J.tacticas.tus_suplentes()
	banco[0]["lesion"] = 2
	hub._al_tocar_jugar()
	var p = hub.get_child(hub.get_child_count() - 1)
	# Vista de espera (sin jugada): energía, otros partidos y posesión.
	p.set_process(false)
	p.minuto = 38
	for k in 8:
		p._posesion_min = -1
		p._actualizar()
	await _foto("espera")
	# Primeros minutos con relato.
	p.minuto = 12
	p._contar("8'  ¡Ocasión para tu equipo!", p.Estilo.VERDE)
	p._contar("8'  ¡GOL de Sako!", p.DORADO)
	p.goles_tuyos = 1
	p._contar("11'  ¡Ataca %s!" % p.datos.rival, p.Estilo.ROJO)
	p._contar("11'  ¡Entrada limpia de Salibo!", p.Estilo.AZUL)
	p._actualizar()
	p.set_process(false)
	p._estado = "jugada"
	p._mostrar_cancha(p._cancha)
	p._cancha.empezar(p._equipo_jugada(), p.datos.equipo_rival, p._colores_tuyo, p._colores_rival)
	for k in 12:
		await process_frame
	p._cancha.set_process(false)
	await _foto("partido-ataque")
	p._mostrar_cancha(p._defensa)
	p._defensa.empezar(p._equipo_jugada(), p.datos.equipo_rival, p._colores_tuyo, p._colores_rival)
	for k in 12:
		await process_frame
	p._defensa.set_process(false)
	await _foto("partido-defensa")
	p._defensa.esperar()
	p._mostrar_cancha(p._cancha)
	p._cancha.esperar()
	p._estado = "corriendo"
	p.minuto = 58
	# Pausa y cambios.
	p._pausar()
	await _foto("pausa")
	p.tocar({"tipo": "lugar", "i": 9, "id": str(p._en_cancha[9].j.id), "j": p._en_cancha[9].j})
	await _foto("pausa-elegido")
	var prob_antes: float = p._prob_gol
	var lista: Array = p._banco()
	var sanos := lista.filter(func(j): return not J.tacticas.lesionado(j))
	print("Banco: ", lista.size(), " (lesionados ", lista.size() - sanos.size(), ")  ¿lesionado al final? ", J.tacticas.lesionado(lista[-1]) or lista.size() == sanos.size())
	# Uno arrastrando (suplente sobre titular), uno tocando a los dos y uno directo.
	p.soltar({"tipo": "banco", "id": str(sanos[0].id)}, {"tipo": "lugar", "i": 8})
	p.tocar({"tipo": "banco", "i": -1, "id": str(sanos[1].id), "j": sanos[1]})
	p.tocar({"tipo": "lugar", "i": 9, "id": str(p._en_cancha[9].j.id), "j": p._en_cancha[9].j})
	p._cambiar(10, sanos[2])
	print("Cambios hechos: ", p._cambios_hechos, "  prob gol ", snappedf(prob_antes, 0.001), " -> ", snappedf(p._prob_gol, 0.001))
	p._rehacer_cambios()
	await _foto("pausa-sin-cambios")
	p._seguir()
	print("Estado tras seguir: ", p._estado)
	# El cuerpo técnico ya no cambia (hiciste cambios).
	p.minuto = 70
	p._cambios_automaticos()
	print("Cambios tras el 70': ", p._cambios_hechos, " (deben ser 3)")
	var eq: Dictionary = p.equipo_final()
	var mins: Array = eq.jugaron.map(func(e): return "%s %.2f" % [e.j.nombre, e.min])
	print("Jugaron ", eq.jugaron.size(), ": ", mins)
	var energia_antes: float = J.tacticas.energia(sanos[0])
	p._simular_resto()
	p._continuar()
	await process_frame
	print("Resultado: ", hub.get_node("%Resultado").text.replace("\n", " / ").left(200))
	print("Energía del que entró: ", energia_antes, " -> ", J.tacticas.energia(sanos[0]))
	# Partido sin tocar nada: cambios automáticos al 65'.
	await process_frame
	hub._al_tocar_jugar()
	var p2 = hub.get_child(hub.get_child_count() - 1)
	p2.eventos = []
	p2._descanso_hecho = true
	if is_instance_valid(p2._panel_descanso):
		p2._panel_descanso.queue_free()
	p2.minuto = 60
	p2.jugaste = true
	for k in 30:
		p2._process(0.2)
	print("Automáticos al ", int(p2.minuto), "': ", p2._cambios_hechos, " (simulación: ", p2.datos.equipo_tuyo.b.filter(func(e): return e.get("suplente", false)).size(), ")")
	await _foto("partido-cambio-auto")
	# Descanso con el botón de cambios.
	p2.queue_free()
	hub._al_tocar_jugar()
	var p3 = hub.get_child(hub.get_child_count() - 1)
	p3._descanso()
	await _foto("descanso")
	# Segundo tiempo: se cambia de lado (atacas a la izquierda, defiendes a la derecha).
	p3._charla = "animar"
	p3._segundo_tiempo()
	print("Segundo tiempo: ataca hacia arriba = ", p3._cancha.arco_arriba, ", su arco arriba = ", p3._defensa.arco_arriba)
	p3.set_process(false)
	p3._estado = "jugada"
	p3._mostrar_cancha(p3._cancha)
	p3._cancha.empezar(p3._equipo_jugada(), p3.datos.equipo_rival, p3._colores_tuyo, p3._colores_rival)
	for k in 12:
		await process_frame
	p3._cancha.set_process(false)
	await _foto("segundo-tiempo-ataque")
	# Gol: festejo con el botón de la repetición, y la repetición.
	var c = p3._cancha
	c.set_process(true)
	for k in 30:
		await process_frame
	var goleador: String = str(c.tuyos[c.con_pelota].e.j.id)
	c._terminar(true, "¡GOL!", goleador, "")
	var goles_antes: int = p3.goles_tuyos
	for k in 40:
		c._process(0.05)
	print("Gol contado: ", p3.goles_tuyos - goles_antes, "  estado partido: ", p3._estado, "  cancha: ", c.estado)
	for k in 20:
		await process_frame
	await _foto("gol")
	p3._capa_gol._al_tocar_repe()
	for k in 40:
		await process_frame
	print("Repetición: ", c.estado, " foto ", c._repe_i, "/", c._grabacion.size())
	await _foto("repeticion")
	for k in 200:
		c._process(0.05)
	await process_frame
	print("Después de la repe: partido ", p3._estado, "  cancha ", c.estado)
	c.set_process(false)
	p3._mostrar_cancha(p3._defensa)
	p3._defensa.empezar(p3._equipo_jugada(), p3.datos.equipo_rival, p3._colores_tuyo, p3._colores_rival)
	for k in 12:
		await process_frame
	p3._defensa.set_process(false)
	await _foto("segundo-tiempo-defensa")
	quit()
