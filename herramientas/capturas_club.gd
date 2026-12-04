extends SceneTree
## Capturas de la pantalla Club (estadio, afición, entradas, vitrina y carrera).
## Uso: xvfb-run godot --rendering-driver opengl3 --resolution 1560x720 --path . -s herramientas/capturas_club.gd -- carpeta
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


func _correr() -> void:
	await process_frame
	J = root.get_node("Juego")
	J.nueva_carrera("Everten", 60000000, "premier")
	for i in 6:
		J.jugar_partido_rapido()
	var hub = load("res://escenas/hub_manager.tscn").instantiate()
	root.add_child(hub)
	await _foto("inicio")
	hub.get_node("%BotonesNav/Club").button_pressed = true
	hub._al_elegir_seccion("Club")
	await _foto("club")
	# Afición enojada, entradas caras y estadio en obra.
	J.estadio.animo = 18.0
	J.estadio.precio = "caro"
	J.estadio.racha = -4
	J.estadio.mejorar()
	hub.refrescar_seccion()
	await _foto("club-obra")
	quit()
