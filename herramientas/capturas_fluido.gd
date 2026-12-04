extends SceneTree
## Capturas del partido "fluido": los 22 jugando de fondo mientras corre el
## reloj, la previa de una jugada (el que ataca lleva la pelota al área), y
## la barrida que sigue al dedo (flecha verde desde tu defensor).
## Uso: xvfb-run godot --rendering-driver opengl3 --resolution 1560x720 --path . -s herramientas/capturas_fluido.gd -- carpeta
var _dir := "/tmp"


func _initialize() -> void:
	_correr.call_deferred()


func _foto(nombre: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_dir + "/" + nombre + ".png")
	print("foto ", nombre)


func _cuadros(n: int) -> void:
	for k in n:
		await process_frame


func _correr() -> void:
	if OS.get_cmdline_user_args().size() > 0:
		_dir = OS.get_cmdline_user_args()[0]
	await process_frame
	var J = root.get_node("Juego")
	J.nueva_carrera("Arsenol", 50000000, "premier")
	var hub = load("res://escenas/hub_manager.tscn").instantiate()
	root.add_child(hub)
	await process_frame
	hub._al_tocar_jugar()
	var p = hub.get_child(hub.get_child_count() - 1)
	p.eventos = [{"min": 30, "tipo": "ocasion"}, {"min": 60, "tipo": "ataque"}]
	p._descanso_hecho = true
	if is_instance_valid(p._panel_descanso):
		p._panel_descanso.queue_free()
	# Espera: los 22 juegan de fondo.
	for n in 4:
		await _cuadros(45)
		await _foto("espera-%d" % n)
	print("minuto ", int(p.minuto), "  pelota ", p._cancha.pelota, "  dueño ", p._cancha._amb_dueno)
	# Previa de tu ocasión y la jugada.
	p.minuto = 26.5
	var k := 0
	while p._estado == "corriendo" and k < 400:
		k += 1
		await process_frame
	await _foto("previa-ocasion")
	await _cuadros(20)
	await _foto("ocasion")
	p._cancha._terminar(false, "Prueba")
	await _cuadros(120)
	print("tras la jugada: ", p._estado, " cancha ", p._cancha.estado)
	await _foto("vuelve-espera")
	# Defensa: barrida apuntada con el dedo.
	p.minuto = 56.0
	k = 0
	while p._estado == "corriendo" and k < 600:
		k += 1
		await process_frame
	var d = p._defensa
	k = 0
	while d._anillo_t < 0.0 and k < 400:
		k += 1
		await process_frame
	d.set_process(false)
	var desde: Vector2 = d._a_pantalla(d.defensores[d.activo].pos)
	var hacia: Vector2 = d._a_pantalla(d.atacantes[d.lleva].pos)
	d._tocando = true
	d._toque_inicio = Vector2(700, 400)
	d._toque_ahora = d._toque_inicio + (hacia - desde).normalized().rotated(-0.25) * 90.0
	d.queue_redraw()
	await _cuadros(2)
	await _foto("barrida-apunta")
	d._tocando = false
	d.deslizar(d._dir_cancha(d._toque_ahora - d._toque_inicio))
	d.set_process(true)
	await _cuadros(8)
	d.set_process(false)
	await _foto("barrida")
	quit()
