extends SceneTree
## Capturas de Inicio, Plantilla y Fichajes (pulido de estilo).
## Uso: xvfb-run godot --rendering-driver opengl3 --resolution 1560x720 --path . -s herramientas/capturas_estilo.gd -- carpeta
var J


func _initialize() -> void:
	_correr.call_deferred()


func _foto(nombre: String) -> void:
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var dir := OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "/tmp"
	root.get_texture().get_image().save_png(dir + "/" + nombre + ".png")
	print("foto ", nombre)


func _correr() -> void:
	await process_frame
	J = root.get_node("Juego")
	J.nueva_carrera("Everten", 60000000, "premier")
	var hub0 = load("res://escenas/hub_manager.tscn").instantiate()
	root.add_child(hub0)
	await _foto("inicio-comienzo")
	hub0.queue_free()
	for i in 6:
		J.jugar_partido_rapido()
	var hub = load("res://escenas/hub_manager.tscn").instantiate()
	root.add_child(hub)
	await _foto("inicio")
	for s in ["Plantilla", "Tabla", "Club", "Fichajes"]:
		hub.get_node("%BotonesNav/" + s).button_pressed = true
		hub._al_elegir_seccion(s)
		await _foto(s.to_lower())
	hub.fichajes.vista = "Mi club"
	hub.refrescar_seccion()
	await _foto("fichajes-miclub")
	quit()
