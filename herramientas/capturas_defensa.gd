extends SceneTree
## Capturas para el PR de defensa y retos (necesita pantalla: xvfb-run).
## Uso: xvfb-run godot --rendering-driver opengl3 --resolution 720x1560 --path . -s herramientas/capturas_defensa.gd -- carpeta
func _initialize() -> void:
	_correr.call_deferred()


func _foto(nombre: String) -> void:
	await RenderingServer.frame_post_draw
	var dir := OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "/tmp"
	root.get_texture().get_image().save_png(dir + "/" + nombre + ".png")
	print("foto ", nombre)


func _esperar(n: int) -> void:
	for i in n:
		await process_frame


func _correr() -> void:
	await process_frame
	var J = root.get_node("Juego")
	J.nueva_carrera("Arsenol", 50000000, "premier")
	var hub = load("res://escenas/hub_manager.tscn").instantiate()
	root.add_child(hub)
	await _esperar(2)
	for i in 4:
		hub._jugar_y_mostrar()
		for h in hub.get_children():
			if h.has_method("mostrar"):
				h.queue_free()
	await _esperar(3)
	await _foto("inicio-retos")
	# Partido: una defensa y un ataque.
	var d: Dictionary = J.preparar_partido()
	var p = load("res://scripts/partido.gd").new()
	hub.add_child(p)
	p.iniciar(d)
	p.set_process(false)
	p._estado = "jugada"
	p._mostrar_cancha(p._defensa)
	p._contar("23'  ¡Ataca %s!" % d.rival)
	p._contar("Toca la pantalla cuando el anillo esté en verde: entrada")
	p._defensa.empezar(d.equipo_tuyo, d.equipo_rival, p._colores_tuyo, p._colores_rival)
	var foto_lista := false
	for k in 400:
		p._defensa._process(0.02)
		if p._defensa.estado == "listo" and p._defensa._anillo_t > 0.55:
			p._defensa.set_process(false)
			foto_lista = true
			break
		if p._defensa.estado != "listo":
			p._defensa.empezar(d.equipo_tuyo, d.equipo_rival, p._colores_tuyo, p._colores_rival)
	p._defensa.queue_redraw()
	await _esperar(2)
	await _foto("defensa-anillo")
	p._defensa.set_process(true)
	p._defensa.esperar()
	p._mostrar_cancha(p._cancha)
	p._cancha.empezar(d.equipo_tuyo, d.equipo_rival, p._colores_tuyo, p._colores_rival)
	await _esperar(20)
	await _foto("ataque-cancha-grande")
	p.queue_free()
	# Vitrina de la carrera: los retos en el resumen se ven al final de temporada.
	quit()
