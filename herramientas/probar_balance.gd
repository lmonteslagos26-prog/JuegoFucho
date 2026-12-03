extends SceneTree
## Prueba de balance a largo plazo: simula N temporadas (la IA maneja todos
## los clubes) y guarda en JSON, por temporada: puntos, goles, media de la
## liga, campeón, dinero y nivel de instalaciones de cada club, fichajes,
## edades, rotaciones (partidos de los 11 mejores) y lesiones. También el
## crecimiento de cada jugador según minutos e instalaciones.
## Uso: godot --headless --path . -s herramientas/probar_balance.gd -- 20 /tmp/balance.json [semilla]
func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var temporadas := int(args[0]) if args.size() > 0 else 20
	var salida := str(args[1]) if args.size() > 1 else "user://reporte.json"
	if args.size() > 2:
		seed(int(args[2]))
	var J = load("res://scripts/juego.gd").new()
	root.add_child(J)
	J.mercado.ia_controla_tu_club = true
	J.nueva_carrera("Arsenol", 180000000, "premier")
	var inst = J.instalaciones
	var datos := {"temporadas": [], "crecimiento": [], "inicio": {}}
	for club in J.clubes_de_la_liga():
		datos.inicio[club] = {"once": J.media_once(club), "nivel": inst.nivel(club), "dinero": J.mercado.dinero_de(club)}
	for t in temporadas:
		var goles := 0
		var partidos := 0
		var res := [0, 0, 0]
		for jornada in J.calendario:
			for p in jornada:
				var r: Dictionary = J._jugar(p[0], p[1])
				partidos += 1
				goles += r.gl + r.gv
				res[0 if r.gl > r.gv else (1 if r.gl == r.gv else 2)] += 1
			J.pasar_jornada()
		var filas: Array = J.tabla_ordenada()
		var clubes := {}
		for i in filas.size():
			var c: String = filas[i].nombre
			clubes[c] = {"pos": i + 1, "pts": filas[i].pts, "once": snappedf(J.media_once(c), 0.1),
				"nivel": inst.nivel(c), "rep": snappedf(float(J.mercado.info_club(c).rep), 0.1)}
		# Jugadores antes de evolucionar: minutos, edad, media, nivel.
		var antes := {}
		var partidos_club := 0
		for f in J.tabla.values():
			partidos_club = maxi(partidos_club, int(f.pj))
		for club in J.clubes_de_la_liga():
			for j in J.plantilla_de(club):
				var e: Dictionary = J.estadistica_jugador(j, club)
				var mins: float = (e.pj + e.ent * J.tacticas.T.MINUTOS_SUPLENTE) / float(maxi(1, partidos_club))
				antes[j.id] = [j.edad, j.media, j.potencial, snappedf(mins, 0.01), inst.nivel_efectivo(club), club]
		var gol: Array = J.goleadores("", 1)
		# Rotación: titularidades de los 11 mejores de cada club.
		var top_pj := 0.0
		var n_top := 0
		var siempre := 0
		var usados := 0
		for club in J.clubes_de_la_liga():
			var l: Array = J.plantilla_de(club).duplicate()
			l.sort_custom(func(a, b): return a.media > b.media)
			for j in l:
				var pj: int = J.estadistica_jugador(j, club).pj
				if pj >= 10:
					usados += 1
			for j in l.slice(0, 11):
				var pj: int = J.estadistica_jugador(j, club).pj
				top_pj += pj
				n_top += 1
				if pj >= 36 and j.pos != "POR":
					siempre += 1
		var rot := {"pj_top11": snappedf(top_pj / n_top, 0.1), "siempre": siempre, "usados_10pj": snappedf(usados / 20.0, 0.1), "lesiones": J.tacticas.lesiones_temporada}
		J._cerrar_temporada()
		for id in antes:
			if J.jugadores.has(id):
				var a: Array = antes[id]
				var j: Dictionary = J.jugadores[id]
				datos.crecimiento.append([t + 1, a[0], a[1], a[2], a[3], a[4], j.media - a[1], j.potencial - a[2]])
		var mercado := {}
		var gastado := 0
		var mayor := 0
		var mayor_txt := ""
		for n in J.mercado.noticias:
			if int(n.temporada) != t + 1:
				continue
			mercado[n.tipo] = int(mercado.get(n.tipo, 0)) + 1
			if n.tipo == "traspaso":
				gastado += int(n.monto)
				if int(n.monto) > mayor:
					mayor = int(n.monto)
					mayor_txt = "%s (%d años, %d) %s → %s" % [n.nombre, n.edad, n.media, n.desde, n.hacia]
		var mejoras := 0
		var gasto_inst := 0
		for m in inst.ultimas_mejoras:
			if J.clubes_de_la_liga().has(m.club):
				mejoras += 1
				gasto_inst += int(m.costo)
		# Después de presupuestos e inversión: dinero y nivel.
		for c in clubes:
			clubes[c]["dinero"] = J.mercado.dinero_de(c)
			clubes[c]["nivel_fin"] = inst.nivel(c)
		var medias := []
		var edades := {"≤21": 0, "22-25": 0, "26-29": 0, "30-33": 0, "34+": 0}
		for club in J.clubes_de_la_liga():
			for j in J.plantilla_de(club):
				medias.append(j.media)
				var g := "≤21" if j.edad <= 21 else ("22-25" if j.edad <= 25 else ("26-29" if j.edad <= 29 else ("30-33" if j.edad <= 33 else "34+")))
				edades[g] += 1
		medias.sort()
		medias.reverse()
		var top85 := medias.filter(func(m): return m >= 85).size()
		datos.temporadas.append({"t": t + 1, "campeon": filas[0].nombre, "pts1": filas[0].pts, "pts2": filas[1].pts,
			"pts4": filas[3].pts, "pts17": filas[16].pts, "pts20": filas[-1].pts,
			"goles": snappedf(float(goles) / partidos, 0.01), "local": snappedf(100.0 * res[0] / partidos, 0.1),
			"empate": snappedf(100.0 * res[1] / partidos, 0.1), "visita": snappedf(100.0 * res[2] / partidos, 0.1),
			"pichichi": "%s %d" % [gol[0].nombre, gol[0].goles],
			"media_liga": snappedf(J.media_de_la_liga(), 0.01), "mejor_jugador": medias[0], "top85": top85,
			"top10": medias.slice(0, 10), "edades": edades, "jugadores": medias.size(),
			"mercado": mercado, "gastado": gastado, "mayor": mayor, "mayor_txt": mayor_txt,
			"rot": rot, "mejoras_inst": mejoras, "gasto_inst": gasto_inst, "clubes": clubes})
		var caja := 0
		var maxc := 0
		for c in clubes:
			caja += int(clubes[c].dinero)
			maxc = maxi(maxc, int(clubes[c].dinero))
		print("T%d %s %d ult %d | media %.1f | traspasos %d gasto %dM mayor %dM | caja %dM max %dM | rot %s" % [t + 1, filas[0].nombre, filas[0].pts, filas[-1].pts, J.media_de_la_liga(), int(mercado.get("traspaso", 0)), gastado / 1000000, mayor / 1000000, caja / 1000000, maxc / 1000000, str(rot)])
		J.siguiente_temporada()
	# Prueba controlada: joven 18 años 65/85 tras 6 temporadas
	var ctrl := []
	for n in [1, 10, 20, 30, 35, 40, 45, 50]:
		var fila := [n]
		for mins in [0.9, 0.5, 0.2, 0.05]:
			var s := 0.0
			for r in 300:
				var j := {"edad": 18, "media": 65, "potencial": 85, "atributos": [], "pos": "MED"}
				for k in 6:
					J._evolucionar_jugador(j, mins, 0.0, 1.0, 92.0, n)
				s += j.media
			fila.append(snappedf(s / 300, 0.1))
		var v := 0.0
		for r in 300:
			var j := {"edad": 30, "media": 84, "potencial": 84, "atributos": [], "pos": "MED"}
			for k in 4:
				J._evolucionar_jugador(j, 0.9, 0.0, 1.0, 92.0, n)
			v += j.media
		fila.append(snappedf(v / 300, 0.1))
		ctrl.append(fila)
	datos["control"] = ctrl
	var costos := []
	for n in range(1, 50):
		costos.append(J.Instalaciones.costo(n))
	datos["costos"] = costos
	var f := FileAccess.open(salida, FileAccess.WRITE)
	f.store_string(JSON.stringify(datos))
	f.close()
	quit()
