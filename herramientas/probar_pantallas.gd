extends SceneTree
## Prueba sin pantalla de las pantallas del hub: juega partidos con el botón,
## abre la Tabla de cada liga y copa con todas sus vistas, la carta de un
## jugador y, al final de la temporada, el resumen.
## Uso: godot --headless --path . -s herramientas/probar_pantallas.gd -- [club] [liga]
func _initialize() -> void:
	_correr.call_deferred()


func _correr() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	var club := str(args[0]) if args.size() > 0 else "Arsenol"
	var id_liga := str(args[1]) if args.size() > 1 else "premier"
	var J = root.get_node("Juego")
	J.nueva_carrera(club, 50000000, id_liga)
	var hub = load("res://escenas/hub_manager.tscn").instantiate()
	root.add_child(hub)
	await process_frame
	print(hub.get_node("%BotonJugar").text)
	print(hub.get_node("%Puntos").text)
	var partidos := 0
	while not J.temporada_terminada():
		hub._jugar_y_mostrar()
		partidos += 1
		if partidos in [1, 5, 20, 40]:
			print("--- partido ", partidos, "\n", hub.get_node("%Resultado").text.left(300))
			print(hub.get_node("%BotonJugar").text)
			print(hub.get_node("%Puntos").text)
		if partidos in [20, 45] or J.temporada_terminada():
			hub._al_elegir_seccion("Tabla")
			for comp in ["premier", "championship", "league_one", "fa_cup", "copa_liga", "champions"]:
				hub._comp_tabla = comp
				for v in ["Tabla", "Goleadores", "Asistencias", "Mejores", "Rondas"]:
					hub._vista_tabla = v
					hub.refrescar_seccion()
					await process_frame
				print("Tabla %s: %s · %d filas" % [comp, hub.get_node("%TextoSeccion").text, hub.get_node("%ListaSeccion").get_child_count()])
			hub._al_elegir_seccion("Inicio")
	print("Partidos jugados con el botón: ", partidos)
	var j = J.plantilla_de(club)[0]
	hub._mostrar_carta(j)
	await process_frame
	hub.queue_free()
	var res = load("res://escenas/resumen_temporada.tscn").instantiate()
	root.add_child(res)
	await process_frame
	print("Resumen: ", res.get_node("%Contenido").get_child_count(), " tarjetas")
	print("Copas: ", J.resumen_final.copas)
	print("Cambio de liga: ", J.resumen_final.get("cambio_liga", "-"), " · ", J.resumen_final.get("champions", "-"))
	quit()
