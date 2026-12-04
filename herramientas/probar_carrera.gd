extends SceneTree
## Prueba sin pantalla de la carrera del mánager: varias temporadas
## simuladas con la confianza de la directiva, despidos, ofertas, titulares
## y las pantallas nuevas (Tu carrera, Titulares, Ofertas, descanso).
## Uso: godot --headless --path . -s herramientas/probar_carrera.gd -- [club] [liga] [temporadas]
func _initialize() -> void:
	_correr.call_deferred()


func _correr() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	var club := str(args[0]) if args.size() > 0 else "Everten"
	var id_liga := str(args[1]) if args.size() > 1 else "premier"
	var temporadas := int(args[2]) if args.size() > 2 else 3
	var J = root.get_node("Juego")
	J.nueva_carrera(club, 30000000, id_liga)
	J.mercado.ia_controla_tu_club = true
	for t in temporadas:
		var minimo := 100.0
		while not J.temporada_terminada():
			J.jugar_partido_rapido()
			minimo = minf(minimo, J.carrera.confianza)
			if J.carrera.despedido:
				print("  DESPEDIDO en %s (jornada %d). Ofertas: %s" % [J.nombre_club, J.jornada,
					J.carrera.ofertas.map(func(o): return "%s (%s)" % [o.club, o.liga])])
				J.carrera.aceptar_oferta(J.carrera.ofertas[0].club)
		var d: Dictionary = J.resumen_final.get("directiva", {})
		print("T%d %s: %dº · %s · bono %s · confianza %.0f (mín %.0f) · fama %.0f · ofertas %d" % [J.temporada, J.nombre_club,
			int(J.resumen_final.posicion), d.get("grado", "?"), J.dinero_corto(int(d.get("bono", 0))),
			J.carrera.confianza, minimo, J.carrera.fama, J.carrera.ofertas.size()])
		if not J.carrera.ofertas.is_empty():
			print("  Ofertas: ", J.carrera.ofertas.map(func(o): return "%s (%s, %.0f)" % [o.club, o.liga, o.rep]))
			if J.carrera.despedido or randf() < 0.5:
				J.carrera.aceptar_oferta(J.carrera.ofertas[0].club)
				print("  -> ahora dirige ", J.nombre_club, " en ", J.liga_id)
			else:
				J.carrera.rechazar_ofertas()
		for n in J.carrera.noticias.slice(maxi(0, J.carrera.noticias.size() - 12)):
			print("    [%s] %s" % [n.tipo, n.titular])
		J.siguiente_temporada()
	print("Totales: ", J.carrera.totales(), " clubes: ", J.carrera.clubes.map(func(c): return c.club))
	# Guardar y cargar.
	J.guardar_partida()
	var antes: Dictionary = J.carrera.totales()
	J.cargar_partida()
	print("Carga OK: ", antes == J.carrera.totales(), " noticias ", J.carrera.noticias.size())
	# Partida vieja (sin carrera).
	var datos = JSON.parse_string(FileAccess.get_file_as_string(J.RUTA_PARTIDA))
	datos.erase("carrera")
	var f := FileAccess.open(J.RUTA_PARTIDA, FileAccess.WRITE)
	f.store_string(JSON.stringify(datos))
	f.close()
	J.cargar_partida()
	print("Partida vieja OK: ", J.carrera.clubes)
	# Pantallas.
	J.mercado.ia_controla_tu_club = false
	var hub = load("res://escenas/hub_manager.tscn").instantiate()
	root.add_child(hub)
	await process_frame
	hub._jugar_y_mostrar()
	await process_frame
	load("res://scripts/pantalla_carrera.gd").estadisticas(hub)
	load("res://scripts/pantalla_carrera.gd").noticias(hub)
	J.carrera.ofertas = J.carrera._ofertas_despedido()
	load("res://scripts/pantalla_carrera.gd").ofertas(hub, func(): print("oferta elegida"))
	await process_frame
	var d: Dictionary = J.preparar_partido()
	var p = load("res://scripts/partido.gd").new()
	root.add_child(p)
	p.iniciar(d)
	await process_frame
	p.goles_rival = 1
	p._descanso()
	await process_frame
	p._charla = "criticar"
	p._cambio = "atacar"
	p._segundo_tiempo()
	print("Descanso OK: ", p._relato_texto, " · eventos 2º tiempo ", p.eventos.size(), " · prob ", p._prob_gol)
	quit()
