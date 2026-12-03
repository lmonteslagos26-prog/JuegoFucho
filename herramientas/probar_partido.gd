extends SceneTree
## Prueba sin pantalla del partido jugable (jugadas clave):
##  1. Un "bot" juega muchas jugadas con tres estrategias (tirar de una,
##     regatear y tirar, pasar al más adelantado y tirar) y mide cuántas
##     terminan en gol.
##  2. Juega partidos desde el botón Jugar del hub, con jugadas del bot, y
##     revisa que el marcador y los goleadores lleguen a la tabla.
## Uso: godot --headless --path . -s herramientas/probar_partido.gd -- [club] [liga]
func _initialize() -> void:
	_correr.call_deferred()


func _jugar(c, estrategia: String) -> Dictionary:
	var fin := {}
	var cb := func(r): fin.merge(r)
	c.terminada.connect(cb)
	var paso := 0
	while fin.is_empty() and paso < 2000:
		paso += 1
		if c.estado == "listo":
			var yo: Vector2 = c.tuyos[c.con_pelota].pos
			if estrategia == "pase" and c._ultimo_pasador == "" :
				var mejor := -1
				for i in c.tuyos.size():
					if i != c.con_pelota and (mejor < 0 or c.tuyos[i].pos.y < c.tuyos[mejor].pos.y):
						mejor = i
				c._pasar(mejor)
			elif estrategia == "regate" and yo.y > 18.0:
				# Arrastra hacia atrás: sale hacia el arco.
				c._regatear(Vector2((34.0 - yo.x) * 0.1, -5.0))
			else:
				var palo := 31.3 if yo.x > 34.0 else 36.7
				c._tirar((Vector2(palo, 0) - yo).normalized(), 0.7)
		c._process(0.05)
	c.terminada.disconnect(cb)
	return fin


func _correr() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	var club := str(args[0]) if args.size() > 0 else "Arsenol"
	var id_liga := str(args[1]) if args.size() > 1 else "premier"
	var J = root.get_node("Juego")
	J.nueva_carrera(club, 50000000, id_liga)
	var d: Dictionary = J.preparar_partido()
	print("Partido: ", d.texto, " vs ", d.rival, " xg %.2f - %.2f" % [d.xg_tuyo, d.xg_rival])
	var c = load("res://scripts/jugada_clave.gd").new()
	c.size = Vector2(688, 760)
	root.add_child(c)
	for estrategia in ["tiro", "regate", "pase"]:
		var goles := 0
		var textos := {}
		for k in 300:
			c.empezar(d.equipo_tuyo, d.equipo_rival, [Color.RED, Color.WHITE], [Color.BLUE, Color.WHITE])
			var r := _jugar(c, estrategia)
			goles += 1 if r.get("gol", false) else 0
			var t: String = str(r.get("texto", "?")).split(" ")[0]
			textos[t] = int(textos.get(t, 0)) + 1
		print("%-7s gol %.0f%%  %s" % [estrategia, goles * 100.0 / 300.0, textos])
	c.queue_free()
	# Partidos desde el hub
	var hub = load("res://escenas/hub_manager.tscn").instantiate()
	root.add_child(hub)
	await process_frame
	for n in 6:
		hub._al_tocar_jugar()
		var p = hub.get_child(hub.get_child_count() - 1)
		if not p.has_signal("terminado"):
			print("no se abrió la pantalla de partido"); break
		var paso := 0
		while p._estado != "final" and paso < 20000:
			paso += 1
			if p._estado == "jugada":
				_jugar(p._cancha, ["tiro", "regate", "pase"][n % 3])
			else:
				p._process(0.1)
		var marcador: String = p._marcador.text
		p._continuar()
		await process_frame
		print("Pantalla: ", marcador, " | Hub: ", hub.get_node("%Resultado").text.replace("\n", " / ").left(220))
	hub._al_tocar_jugar()
	var p2 = hub.get_child(hub.get_child_count() - 1)
	p2._simular_resto()
	await process_frame
	print("Simulado sin jugar: ", hub.get_node("%Resultado").text.replace("\n", " / ").left(160))
	print("Goleadores: ", J.goleadores(J.nombre_club, 5).map(func(x): return "%s %d" % [x.nombre, x.goles]))
	quit()
