extends SceneTree
## Calibra la directiva: una temporada simulada con muchos clubes (la IA
## dirige tu club, como un mánager "promedio") y cuántos terminan despedidos.
## Uso: godot --headless --path . -s herramientas/probar_directiva.gd -- [cantidad]
func _initialize() -> void:
	_correr.call_deferred()


func _correr() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	var cantidad := int(args[0]) if args.size() > 0 else 12
	var J = root.get_node("Juego")
	var todos := []
	for id in ["premier", "championship", "league_one"]:
		for c in J.liga(id).clubes:
			todos.append([c.nombre, id])
	todos.shuffle()
	var despedidos := 0
	var grados := {}
	var suma_dif := 0.0
	var n_partidos := 0
	for k in cantidad:
		var club: String = todos[k][0]
		J.nueva_carrera(club, 30000000, todos[k][1])
		J.mercado.ia_controla_tu_club = true
		var minimo := 100.0
		var dif := 0.0
		var pj := 0
		var echado := ""
		while not J.temporada_terminada():
			var p: Dictionary = J.proximo_partido()
			var esperado := 1.4
			if not p.is_empty():
				esperado = J.carrera.puntos_esperados(p.rival, p.local)
			var r: Dictionary = J.jugar_partido_rapido()
			if not r.descanso:
				var pts := 3 if r.goles_tuyos > r.goles_rival else (1 if r.goles_tuyos == r.goles_rival else 0)
				dif += pts - esperado
				pj += 1
			minimo = minf(minimo, J.carrera.confianza)
			if J.carrera.despedido:
				echado = "DESPEDIDO j%d" % J.jornada
				break
		suma_dif += dif
		n_partidos += pj
		if echado != "":
			despedidos += 1
			print("%s (%s): %s · dif %.2f/pj · mín %.0f" % [club, todos[k][1], echado, dif / maxi(1, pj), minimo])
			continue
		var d: Dictionary = J.resumen_final.get("directiva", {})
		grados[d.grado] = int(grados.get(d.grado, 0)) + 1
		print("%s (%s): %dº (obj %d) · %s · dif %.2f/pj · mín %.0f · final %.0f%s" % [club, todos[k][1],
			J.resumen_final.posicion, J.objetivo().puesto if false else 0, d.grado, dif / maxi(1, pj), minimo,
			J.carrera.confianza, " · DESPEDIDO AL FINAL" if J.carrera.despedido else ""])
		if J.carrera.despedido:
			despedidos += 1
	print("Despedidos: %d de %d · grados %s · dif media %.3f por partido" % [despedidos, cantidad, grados, suma_dif / maxi(1, n_partidos)])
	quit()
