extends SceneTree
## Capturas de la ventana de sorteo y del potencial en rango (xvfb-run).
## Uso: xvfb-run godot --rendering-driver opengl3 --resolution 720x1560 --path . -s herramientas/capturas_sorteo.gd -- carpeta
func _initialize() -> void:
	_correr.call_deferred()


func _foto(nombre: String) -> void:
	await RenderingServer.frame_post_draw
	var dir := OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "/tmp"
	root.get_texture().get_image().save_png(dir + "/" + nombre + ".png")
	print("foto ", nombre)


func _correr() -> void:
	await process_frame
	var J = root.get_node("Juego")
	J.nueva_carrera("Fulhem", 50000000, "premier")
	var hub = load("res://escenas/hub_manager.tscn").instantiate()
	root.add_child(hub)
	await process_frame
	var visto := false
	for i in 30:
		hub._jugar_y_mostrar()
		var hay := false
		for h in hub.get_children():
			if h.has_method("mostrar"):
				h.queue_free()
		for h in hub.get_children():
			if h is ColorRect and not h.has_method("mostrar") and h.get_child_count() > 0 and h.get_child(0) is CenterContainer:
				hay = true
		if hay:
			print("sorteo en partido ", i)
			await process_frame
			await process_frame
			await _foto("sorteo")
			visto = true
			break
	# Pantalla de Entrenar (potencial en rango).
	for h in hub.get_children():
		if h is ColorRect and h.get_child_count() > 0 and h.get_child(0) is CenterContainer:
			h.queue_free()
	hub._al_elegir_seccion("Entrenar")
	for k in 5:
		await process_frame
	await _foto("entrenar-potencial")
	var muestras := []
	for j in J.plantilla_de(J.nombre_club).slice(0, 8):
		muestras.append("%s %d años med %d pot %d -> %s" % [j.nombre, j.edad, j.media, j.potencial, J.texto_potencial(j)])
	print("\n".join(muestras))
	quit()
