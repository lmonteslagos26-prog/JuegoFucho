extends SceneTree
## Prueba sin pantalla: simula varias temporadas seguidas de la Premier y
## muestra si los números son realistas (goles, local/empate/visita, puntos
## del campeón) y cómo evolucionan los jugadores.
## Uso: godot --headless --path . -s herramientas/probar_simulacion.gd -- 5

func _initialize() -> void:
	var temporadas := 5
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		temporadas = int(args[0])
	var J = load("res://scripts/juego.gd").new()
	root.add_child(J)
	J.nueva_carrera("Arsenol", 1000, "premier")
	var sd := 0.0
	var nz := 0
	for t in temporadas:
		var partidos := 0
		var goles := 0
		var res := [0, 0, 0]
		for jornada in J.calendario:
			for p in jornada:
				var r: Dictionary = J._jugar(p[0], p[1])
				partidos += 1
				goles += r.gl + r.gv
				res[0 if r.gl > r.gv else (1 if r.gl == r.gv else 2)] += 1
		J.jornada = J.calendario.size() + 1
		for z in J._rendimientos().values():
			sd += z * z
			nz += 1
		var filas: Array = J.tabla_ordenada()
		var gol: Array = J.goleadores("", 1)
		J._cerrar_temporada()
		var ev: Array = J.resumen_final.revelaciones
		print("T%d campeón %s %d pts | último %d pts | pichichi %s %d | media liga %.1f | goles %.2f L%.0f E%.0f V%.0f | retiros %d" % [
			t + 1, filas[0].nombre, filas[0].pts, filas[-1].pts, gol[0].nombre, gol[0].goles,
			J.media_de_la_liga(), float(goles) / partidos, 100.0 * res[0] / partidos,
			100.0 * res[1] / partidos, 100.0 * res[2] / partidos, J.ultimos_retiros.size()])
		for c in ev.slice(0, 3):
			print("   ↑ pot %s (%s, %d) media %d→%d pot %d→%d rend %+.1f pj %d" % [c.nombre, c.club,
				c.edad, c.media_antes, c.media, c.potencial_antes, c.potencial, c.rendimiento, c.pj])
		J.siguiente_temporada()
	# Edades y medias al final
	var por_edad := {}
	for club in J.clubes_de_la_liga():
		for j in J.plantilla_de(club):
			var g := "≤21" if j.edad <= 21 else ("22-25" if j.edad <= 25 else ("26-29" if j.edad <= 29 else ("30-33" if j.edad <= 33 else "34+")))
			if not por_edad.has(g):
				por_edad[g] = [0, 0.0, 0.0]
			por_edad[g][0] += 1
			por_edad[g][1] += j.media
			por_edad[g][2] += j.potencial
	for g in ["≤21", "22-25", "26-29", "30-33", "34+"]:
		if por_edad.has(g):
			print("%s: %d jugadores, media %.1f, potencial %.1f" % [g, por_edad[g][0],
				por_edad[g][1] / por_edad[g][0], por_edad[g][2] / por_edad[g][0]])
	probar_niveles(J)
	print("Desviación del rendimiento: %.2f (debería ser ~1)" % sqrt(sd / nz))
	quit()


## Mismo joven (20 años, media 70, potencial 80) con una temporada enorme
## (+2.5) como titular, en cada nivel de liga. Promedio de 2000 pruebas.
static func probar_niveles(J) -> void:
	for nivel in [[1, 80.0], [2, 70.0], [3, 64.0]]:
		var factor: float = J.A.NIVELES_LIGA[nivel[0]].factor
		for z in [2.5, 0.0, -2.0]:
			var m := 0.0
			var p := 0.0
			for i in 2000:
				var j := {"edad": 20, "media": 70, "potencial": 80, "pos": "DEL", "atributos": [70, 70, 70, 70, 40, 70]}
				J._evolucionar_jugador(j, 0.9, z, factor, nivel[1] + J.A.MARGEN_TECHO)
				m += j.media
				p += j.potencial
			print("Nivel %d, rendimiento %+.1f: media 70→%.1f, potencial 80→%.1f" % [nivel[0], z, m / 2000, p / 2000])
