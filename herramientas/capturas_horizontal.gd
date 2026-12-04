extends SceneTree
## Capturas de todas las pantallas en horizontal (necesita pantalla: xvfb-run).
## Uso: xvfb-run godot --rendering-driver opengl3 --resolution 1560x720 --path . -s herramientas/capturas_horizontal.gd -- carpeta
var J


func _initialize() -> void:
	_correr.call_deferred()


func _foto(nombre: String) -> void:
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var dir := OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "/tmp"
	root.get_texture().get_image().save_png(dir + "/" + nombre + ".png")
	print("foto ", nombre)


func _escena(ruta: String) -> Node:
	var e = load(ruta).instantiate()
	root.add_child(e)
	return e


func _cerrar_capas(hub: Node) -> void:
	for h in hub.get_children():
		if h is ColorRect and h.name != "Fondo":
			h.queue_free()


func _correr() -> void:
	await process_frame
	J = root.get_node("Juego")
	for r in ["menu_principal", "elegir_modo", "nueva_carrera", "elegir_club"]:
		var e := _escena("res://escenas/%s.tscn" % r)
		await _foto(r)
		e.queue_free()
	J.nueva_carrera("Arsenol", 50000000, "premier")
	var hub := _escena("res://escenas/hub_manager.tscn")
	await _foto("inicio-0")
	for i in 3:
		hub._jugar_y_mostrar()
		for h in hub.get_children():
			if h.has_method("mostrar"):
				h.queue_free()
		_cerrar_capas(hub)
	await _foto("inicio")
	for s in ["Plantilla", "Entrenar", "Fichajes", "Tabla"]:
		hub._al_elegir_seccion(s)
		await _foto(s.to_lower())
	hub._al_elegir_seccion("Inicio")
	hub._mostrar_carta(J.plantilla_de(J.nombre_club)[0])
	await _foto("carta")
	_cerrar_capas(hub)
	hub._abrir_vitrina("club")
	await _foto("vitrina")
	_cerrar_capas(hub)
	hub.PantallaCarrera.estadisticas(hub)
	await _foto("carrera")
	_cerrar_capas(hub)
	# Partido: ataque, defensa, descanso y notas.
	var d: Dictionary = J.preparar_partido()
	var p = load("res://scripts/partido.gd").new()
	hub.add_child(p)
	p.iniciar(d)
	await _foto("partido-inicio")
	p.set_process(false)
	p._estado = "jugada"
	p._mostrar_cancha(p._cancha)
	p._cancha.empezar(d.equipo_tuyo, d.equipo_rival, p._colores_tuyo, p._colores_rival)
	for k in 20:
		await process_frame
	await _foto("partido-ataque")
	p._cancha.set_process(false)
	p._mostrar_cancha(p._defensa)
	p._defensa.empezar(d.equipo_tuyo, d.equipo_rival, p._colores_tuyo, p._colores_rival)
	for k in 20:
		await process_frame
	await _foto("partido-defensa")
	p._defensa.set_process(false)
	p._descanso()
	await _foto("partido-descanso")
	p.queue_free()
	hub._jugar_y_mostrar()
	await _foto("notas")
	for h in hub.get_children():
		if h.has_method("mostrar"):
			h.queue_free()
	hub.PantallaCarrera.noticias(hub)
	await _foto("noticias")
	_cerrar_capas(hub)
	hub.PantallaCarrera.ofertas(hub, func(): pass)
	await _foto("ofertas")
	_cerrar_capas(hub)
	while not J.temporada_terminada():
		hub._jugar_y_mostrar()
		for h in hub.get_children():
			if h.has_method("mostrar"):
				h.queue_free()
		_cerrar_capas(hub)
	hub.queue_free()
	var res := _escena("res://escenas/resumen_temporada.tscn")
	await _foto("resumen")
	quit()
