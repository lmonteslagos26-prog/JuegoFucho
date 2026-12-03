extends SceneTree
## Prueba de varias temporadas completas (las 3 ligas, copas y Champions).
## La IA maneja todos los clubes. Muestra por temporada: campeones, ascensos,
## descensos, goles por partido de cada liga, partidos por club, lesiones,
## dinero y el tiempo que tarda.
## Uso: godot --headless --path . -s herramientas/probar_temporadas.gd -- 3 [club] [liga] [semilla] [salida.json]
func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var temporadas := int(args[0]) if args.size() > 0 else 3
	var club := str(args[1]) if args.size() > 1 else "Arsenol"
	var id_liga := str(args[2]) if args.size() > 2 else "premier"
	if args.size() > 3:
		seed(int(args[3]))
	var salida := str(args[4]) if args.size() > 4 else ""
	var J = load("res://scripts/juego.gd").new()
	root.add_child(J)
	J.mercado.ia_controla_tu_club = true
	var t0 := Time.get_ticks_msec()
	J.nueva_carrera(club, 50000000, id_liga)
	print("Carrera creada en %d ms. Jugadores: %d" % [Time.get_ticks_msec() - t0, J.jugadores.size()])
	var reporte := []
	for t in temporadas:
		t0 = Time.get_ticks_msec()
		var T = J.temp
		var goles := {}
		var partidos := {}
		var res_local := {}
		var fechas := 0
		while not T.terminada():
			T.jugar_fecha()
			fechas += 1
		var ms_temporada := Time.get_ticks_msec() - t0
		var linea := {"t": t + 1}
		for id in T.ligas:
			var filas: Array = J.tabla_ordenada(id)
			var g := 0
			var pj := 0
			for f in filas:
				g += f.gf
				pj += f.pj
			linea[id] = {"campeon": filas[0].nombre, "pts1": filas[0].pts, "pts_ult": filas[-1].pts,
				"goles": snappedf(2.0 * g / maxf(1, pj), 0.01), "pj": filas[0].pj,
				"media": snappedf(J.media_de_la_liga(id), 0.1),
				"playoff": T.ligas[id].playoff.get("ganador", "")}
			print("T%d %-12s campeón %s (%d pts) último %d pts · %.2f goles/partido · media %.1f · pendientes %d · play-off: %s" % [
				t + 1, id, filas[0].nombre, filas[0].pts, filas[-1].pts, 2.0 * g / maxf(1, pj), J.media_de_la_liga(id),
				T.ligas[id].pendientes.size(), T.ligas[id].playoff.get("ganador", "-")])
		for comp in ["fa_cup", "copa_liga", "champions"]:
			var c: Dictionary = T.copas[comp]
			print("T%d %s: campeón %s, finalista %s" % [t + 1, comp, c.campeon, c.finalista])
			linea[comp] = [c.campeon, c.finalista]
		var cl: Array = T.tabla_champions()
		print("   Champions fase liga: 1º %s %d pts, 8º %s %d, 24º %s %d; ingleses: %s" % [cl[0].nombre, cl[0].pts,
			cl[7].nombre, cl[7].pts, cl[23].nombre, cl[23].pts, str(T._ingleses_en_champions())])
		var max_pj := 0
		var quien := ""
		for c in T.partidos_club:
			if int(T.partidos_club[c]) > max_pj:
				max_pj = int(T.partidos_club[c])
				quien = c
		print("   Más partidos: %s %d · fechas %d · tiempo %.1f s" % [quien, max_pj, fechas, ms_temporada / 1000.0])
		# Rotación: titularidades de los 11 mejores en clubes de Champions.
		var top := 0.0
		var n := 0
		for c in T._ingleses_en_champions():
			var l: Array = J.plantilla_de(c).duplicate()
			l.sort_custom(func(a, b): return a.media > b.media)
			for j in l.slice(0, 11):
				top += J.estadistica_jugador(j, c).pj + J.estadistica_copas(j).pj
				n += 1
		print("   Titulares de los clubes en Champions: %.1f partidos de %d · lesiones %d" % [top / maxf(1, n),
			int(T.partidos_club.get(T._ingleses_en_champions()[0], 0)), J.tacticas.lesiones_temporada])
		linea["max_pj"] = max_pj
		for id in ["premier", "championship", "league_one"]:
			var fuerza := []
			for c in J.clubes_de(id):
				var l: Array = J.plantilla_de(c).map(func(j): return j.media)
				l.sort()
				l.reverse()
				fuerza.append([snappedf(l.slice(0, 11).reduce(func(a, b): return a + b, 0) / 11.0, 0.1), l.size(), c])
			fuerza.sort()
			print("   %s fuerza (11 mejores): más débil %s · más fuerte %s" % [id, str(fuerza[0]), str(fuerza[-1])])
		t0 = Time.get_ticks_msec()
		J._cerrar_temporada()
		var movs: Array = T.movimientos
		print("   Ascensos/descensos: " + ", ".join(movs.map(func(x): return "%s %s→%s" % [x.club, x.desde, x.hacia])))
		print("   Champions próxima: %s · cupo extra: %s" % [str(T.clasificados_cl), str(T.cupo_extra)])
		var caja := []
		for id in ["premier", "championship", "league_one"]:
			var total := 0
			for c in J.clubes_de(id):
				total += J.mercado.dinero_de(c)
			caja.append("%s %dM" % [id, total / 1000000 / maxi(1, J.clubes_de(id).size())])
		print("   Caja promedio: %s · cierre %.1f s" % [", ".join(caja), (Time.get_ticks_msec() - t0) / 1000.0])
		linea["movimientos"] = movs
		reporte.append(linea)
		t0 = Time.get_ticks_msec()
		J.siguiente_temporada()
		print("   Pretemporada %.1f s · jugadores %d" % [(Time.get_ticks_msec() - t0) / 1000.0, J.jugadores.size()])
	if salida != "":
		var f := FileAccess.open(salida, FileAccess.WRITE)
		f.store_string(JSON.stringify(reporte))
	quit()
