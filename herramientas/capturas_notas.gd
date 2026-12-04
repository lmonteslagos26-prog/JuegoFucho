extends SceneTree
## Captura de la pantalla de notas tras un partido (todos sin desplazar).
## Uso: xvfb-run godot --rendering-driver opengl3 --resolution 1560x720 --path . -s herramientas/capturas_notas.gd -- carpeta



func _initialize() -> void:
	_correr.call_deferred()


func _correr() -> void:
	await process_frame
	var J = root.get_node("Juego")
	J.nueva_carrera("Everten", 60000000, "premier")
	var r: Dictionary = {}
	for i in 3:
		r = J.jugar_partido_rapido()
		if r.get("notas_local", []).size() + r.get("notas_visita", []).size() >= 32:
			break
	var p = load("res://scripts/notas_partido.gd").new()
	root.add_child(p)
	p.mostrar(r)
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var dir := OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "/tmp"
	root.get_texture().get_image().save_png(dir + "/notas.png")
	print("foto notas ", r.notas_local.size(), " ", r.notas_visita.size(), " alto ", p.get_child(1).get_child(0).get_combined_minimum_size())
	quit()
