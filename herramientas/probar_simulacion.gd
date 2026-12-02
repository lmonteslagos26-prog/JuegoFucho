extends SceneTree
## Prueba sin pantalla: simula varias temporadas seguidas de la Premier y
## muestra si los números son realistas (goles, local/empate/visita, puntos
## del campeón) y cómo evolucionan los jugadores.
## También muestra el mercado: fichajes de cada temporada, nivel, plantilla,
## dinero y sueldos de cada club (la IA maneja también al club del jugador).
## Uso: godot --headless --path . -s herramientas/probar_simulacion.gd -- 5

func _initialize() -> void:
	var temporadas := 5
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		temporadas = int(args[0])
	var J = load("res://scripts/juego.gd").new()
	root.add_child(J)
	J.mercado.ia_controla_tu_club = true
	J.nueva_carrera("Arsenol", 180000000, "premier")
	_informe_economia(J, "Inicio")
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
			J.jornada += 1
			J.mercado.despues_de_jornada()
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
		_informe_mercado(J, t + 1)
		J.siguiente_temporada()
		_informe_economia(J, "Pretemporada %d" % (t + 2))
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


## Fichajes de la temporada: cuántos, cuánto dinero y los más caros.
static func _informe_mercado(J, t: int) -> void:
	var tipos := {}
	var total := 0
	var caros := []
	for n in J.mercado.noticias:
		if int(n.temporada) != t:
			continue
		tipos[n.tipo] = int(tipos.get(n.tipo, 0)) + 1
		if n.tipo == "traspaso":
			total += int(n.monto)
			caros.append(n)
	caros.sort_custom(func(a, b): return a.monto > b.monto)
	print("   mercado T%d: %s | gastado en traspasos %s" % [t, str(tipos), J.dinero_corto(total)])
	for n in caros.slice(0, 4):
		print("      %s (%d, %d) %s → %s  %s" % [n.nombre, n.edad, n.media, n.desde, n.hacia, J.dinero_corto(n.monto)])


## Nivel, plantilla, dinero y sueldos de cada club.
static func _informe_economia(J, titulo: String) -> void:
	var M = J.mercado
	var filas := []
	var libres: int = J.libres().size()
	var afuera := 0
	for c in M.clubes_exteriores():
		afuera += J.plantilla(c.liga, c.nombre).size()
	for club in J.clubes_de_la_liga():
		var lista: Array = J.plantilla_de(club)
		var edad := 0.0
		for j in lista:
			edad += j.edad
		filas.append([club, J.media_once(club), lista.size(), edad / maxf(1, lista.size()),
			M.dinero_de(club), M.masa_salarial(club), M.limite_sueldos(club), M.info_club(club).rep])
	filas.sort_custom(func(a, b): return a[1] > b[1])
	print("== %s | media liga %.1f | libres %d | jugadores afuera %d | total %d" % [titulo,
		J.media_de_la_liga(), libres, afuera, J.jugadores.size()])
	for f in filas:
		print("   %-18s once %.1f  plantilla %d  edad %.1f  dinero %-9s sueldos %-9s/%-9s rep %.0f" % [
			f[0], f[1], f[2], f[3], J.dinero_corto(f[4]), J.dinero_corto(f[5]), J.dinero_corto(f[6]), f[7]])
