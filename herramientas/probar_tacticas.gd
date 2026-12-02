extends SceneTree
## Prueba sin pantalla de tácticas, energía y lesiones.
## 1. Una temporada normal: formaciones de la IA, energía media antes de
##    cada partido, rotación, lesiones, cambios y de dónde vienen los goles.
## 2. Experimentos con tu club: la misma temporada con distintas tácticas
##    (esfuerzo, estilo, formación, 11 fijo sin rotar, jugadores fuera de su
##    puesto) y el promedio de puntos de cada una.
## Uso: godot --headless --path . -s herramientas/probar_tacticas.gd -- [repeticiones] [club]

var J


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var reps := int(args[0]) if args.size() > 0 else 6
	var club := args[1] if args.size() > 1 else "Arsenol"
	J = load("res://scripts/juego.gd").new()
	root.add_child(J)
	informe_liga()
	print("\n== Experimentos con %s (%d temporadas cada uno) ==" % [club, reps])
	var experimentos := [
		["Automático, normal, balanceado", {}],
		["Esfuerzo alto siempre", {"esfuerzo": 2}],
		["Esfuerzo bajo siempre", {"esfuerzo": 0}],
		["Ofensivo", {"estilo": 2}],
		["Defensivo", {"estilo": 0}],
		["11 fijo sin rotar (normal)", {"fijo": true}],
		["11 fijo sin rotar + esfuerzo alto", {"fijo": true, "esfuerzo": 2}],
		["5-4-1", {"formacion": "5-4-1"}],
		["3-5-2", {"formacion": "3-5-2"}],
		["Jugadores fuera de su puesto", {"desorden": true}],
	]
	for ex in experimentos:
		var pts := 0.0
		var gf := 0.0
		var gc := 0.0
		var les := 0.0
		var ene := 0.0
		var xg := 0.0
		for r in reps:
			var d := temporada_con(club, ex[1])
			pts += d.pts
			gf += d.gf
			gc += d.gc
			les += d.lesiones
			ene += d.energia
			xg += d.xg
		print("%-36s pts %.1f  gf %.1f  gc %.1f  dif. goles esperados/partido %+.2f  lesiones %.1f  energía %.0f" % [
			ex[0], pts / reps, gf / reps, gc / reps, xg / reps, les / reps, ene / reps])
	quit()


func _nueva() -> void:
	J.nueva_carrera("Arsenol", 180000000, "premier")


## Una temporada entera (sin mercado de tu club) con la táctica "ajustes".
func temporada_con(club: String, ajustes: Dictionary) -> Dictionary:
	J.mercado.ia_controla_tu_club = false
	J.nueva_carrera(club, 100000000, "premier")
	var tt = J.tacticas
	if ajustes.has("formacion"):
		tt.cambiar_formacion(ajustes.formacion)
	tt.tactica.esfuerzo = int(ajustes.get("esfuerzo", 1))
	tt.tactica.estilo = int(ajustes.get("estilo", 1))
	tt.once_automatico()
	if ajustes.get("fijo", false) or ajustes.get("desorden", false):
		tt.tactica.auto = false
	if ajustes.get("desorden", false):
		# Portero de delantero y al revés, centrales de extremos...
		var o: Array = tt.tactica.once
		var x: String = o[0]; o[0] = o[9]; o[9] = x
		x = o[2]; o[2] = o[8]; o[8] = x
		x = o[3]; o[3] = o[10]; o[10] = x
	var lesiones := 0
	var energia := 0.0
	var n := 0
	var xg := 0.0
	var partidos := 0
	while not J.temporada_terminada():
		if J.proximo_rival != "":
			for j in tt.tu_once():
				if not j.is_empty():
					energia += tt.energia(j)
					n += 1
		var r: Dictionary = J.jugar_partido_rapido()
		if r.has("xg"):
			xg += r.xg[0] - r.xg[1]
			partidos += 1
		for a in r.avisos:
			if "se lesionó" in a:
				lesiones += 1
	var f: Dictionary = J.resumen_final
	return {"pts": f.pts, "gf": f.gf, "gc": f.gc, "lesiones": lesiones, "energia": energia / maxi(1, n),
		"xg": xg / maxi(1, partidos)}


## Una temporada de la liga: qué hace la IA.
func informe_liga() -> void:
	_nueva()
	J.mercado.ia_controla_tu_club = true
	var tt = J.tacticas
	var formas := {}
	for c in J.clubes_de_la_liga():
		var f: String = tt.formacion_de(c)
		formas[f] = int(formas.get(f, 0)) + 1
	print("Formaciones de la IA: ", formas)
	var energia := 0.0
	var n := 0
	var lesiones := 0
	var esfuerzos := [0, 0, 0]
	var estilos := [0, 0, 0]
	var goles_por := {"POR": 0, "DEF": 0, "MED": 0, "DEL": 0}
	var cambios := 0
	var partidos := 0
	for jornada in J.calendario:
		for p in jornada:
			var r: Dictionary = J._jugar(p[0], p[1])
			partidos += 1
			for eq in [r.equipo_local, r.equipo_visita]:
				esfuerzos[eq.plan.esfuerzo] += 1
				estilos[eq.plan.estilo] += 1
				cambios += eq.jugaron.size() - eq.a.size()
				for e in eq.a:
					energia += e.energia + e.costo * tt.T.MINUTO_CAMBIOS / 2.0
					n += 1
				for e in eq.jugaron:
					if int(e.j.get("lesion", 0)) > 0 and int(e.j.lesion) > 0:
						pass
		J.pasar_jornada()
	for f in J.estadisticas.values():
		goles_por[f.pos] = int(goles_por.get(f.pos, 0)) + f.goles
	# Titularidades por club: cuántos jugadores fueron titulares 30+ veces
	var fijos := 0.0
	var con_minutos := 0.0
	for c in J.clubes_de_la_liga():
		for j in J.plantilla_de(c):
			var e: Dictionary = J.estadistica_jugador(j, c)
			if e.pj >= 30:
				fijos += 1
			if e.pj + e.ent >= 10:
				con_minutos += 1
	var total_goles := 0
	for g in goles_por.values():
		total_goles += g
	var filas: Array = J.tabla_ordenada()
	print("Campeón %s %d pts, último %d pts" % [filas[0].nombre, filas[0].pts, filas[-1].pts])
	print("Energía media de los titulares al empezar: %.1f" % (energia / n))
	print("Esfuerzo bajo/normal/alto: %s   Estilo def/bal/ofe: %s" % [str(esfuerzos), str(estilos)])
	print("Cambios por equipo y partido: %.2f" % (float(cambios) / (partidos * 2)))
	print("Por club: %.1f titulares en 30+ partidos, %.1f jugadores con 10+ partidos" % [
		fijos / 20.0, con_minutos / 20.0])
	print("Goles: DEF %.0f%%  MED %.0f%%  DEL %.0f%%" % [100.0 * goles_por.DEF / total_goles,
		100.0 * goles_por.MED / total_goles, 100.0 * goles_por.DEL / total_goles])
	var lesionados := 0
	for c in J.clubes_de_la_liga():
		for j in J.plantilla_de(c):
			if int(j.get("lesion", 0)) > 0:
				lesionados += 1
	print("Lesiones en la temporada: %.1f por club" % (tt.lesiones_temporada / 20.0))
